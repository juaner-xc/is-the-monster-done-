extends Control
## Optional exploration only; the original quest tracker remains untouched.
const NAMES := ["洞窟里的宝藏", "企鹅的三个礼物", "冰湖里的奶鱼", "风雪中的旋律", "雪原温泉体验"]
const Book := preload("res://scripts/book_ui.gd")
const TEXT_FONT := preload("res://assets/ui/arcane_ui_font.tres")
var host
var tracker: Control
var expanded := true
var journal: Control
var _panel: PanelContainer
var _backing: ColorRect
var _heading: Label
var _rows: Array[Label] = []
var _direction: Label
var _journal_rows: Array[Button] = []
var _journal_details: Array[Label] = []
var _journal_title: Label
var _fold: Button
var _prior_mouse := Input.MOUSE_MODE_CAPTURED
var _update_left := 0.0

func setup(game, main_tracker: Control) -> void:
	host = game
	tracker = main_tracker

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_backing = ColorRect.new()
	_backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var feather := Shader.new()
	feather.code = """
shader_type canvas_item;
void fragment() {
	float horizontal = smoothstep(0.0, 0.04, UV.x) * (1.0 - smoothstep(0.50, 1.0, UV.x));
	float vertical = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.78, 1.0, UV.y));
	COLOR = vec4(0.12, 0.17, 0.22, 0.56 * horizontal * vertical);
}
"""
	var feather_material := ShaderMaterial.new()
	feather_material.shader = feather
	_backing.material = feather_material
	add_child(_backing)
	_backing.hide()
	add_child(_panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 1)
	_panel.add_child(column)
	_heading = _hud_label("雪原探索", 14, Color("ddc89b"))
	column.add_child(_heading)
	for title in NAMES:
		var row := _hud_label(title, 12, Color("f7f2e8"))
		column.add_child(row)
		_rows.append(row)
	_direction = _hud_label("", 12, Color("dfcda6"))
	column.add_child(_direction)
	_panel.hide()

func _style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("15252edb")
	s.border_color = Color("8caebc")
	s.set_border_width_all(1)
	s.set_corner_radius_all(7)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	return s

func _label(value: String, px: int, color: Color) -> Label:
	var item := Book.label(value, px, color)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item

func _hud_label(value: String, px: int, color: Color) -> Label:
	var item := _label(value, px, color)
	item.add_theme_font_override("font", TEXT_FONT)
	item.add_theme_color_override("font_outline_color", Color("1a252dc2"))
	item.add_theme_constant_override("outline_size", 3)
	item.add_theme_color_override("font_shadow_color", Color("10191ed4"))
	item.add_theme_constant_override("shadow_offset_x", 0)
	item.add_theme_constant_override("shadow_offset_y", 1)
	item.add_theme_constant_override("shadow_outline_size", 1)
	return item

func _process(delta: float) -> void:
	if not is_instance_valid(host) or not is_instance_valid(tracker): return
	var open := RunState.snow_exploration_open
	_panel.visible = open and not host.startup_initializing and not host.is_snow_objective_obscured()
	_backing.visible = _panel.visible
	if not open: return
	if _panel.visible:
		var objective := tracker.get("_objective") as Label
		var bottom := 3.0
		if tracker.visible:
			bottom = 54.0
			if is_instance_valid(objective): bottom = maxf(bottom, objective.position.y + objective.size.y + 6.0)
		_panel.position = tracker.position + Vector2(24, bottom)
		_backing.position = _panel.position - Vector2(10, 5)
		_backing.size = Vector2(maxf(230.0, _panel.size.x + 48.0), _panel.size.y + 15.0)
	_update_left -= delta
	if _update_left > 0.0: return
	_update_left = 0.2
	if not get_tree().paused:
		RunState.settle_snow_exploration()
	_refresh()

func _refresh() -> void:
	var count := 0
	for i in NAMES.size():
		var id: String = RunState.SNOW_EXPLORATION_IDS[i]
		var done := RunState.snow_exploration_done(id)
		if done: count += 1
		var tracked: bool = RunState.snow_exploration_tracking == id
		var prefix := "✓ " if done else ("◆ " if tracked else "· ")
		_rows[i].text = prefix + NAMES[i] + _suffix(id)
		_rows[i].modulate = Color("a6d4b1") if done else (Color("f6dca3") if tracked else Color("e0ddd6"))
		_rows[i].visible = expanded
		if is_instance_valid(journal):
			_journal_rows[i].text = prefix + NAMES[i] + _suffix(id)
			_journal_rows[i].disabled = done
			_journal_details[i].text = _detail(id)
	_heading.text = "%s 雪原探索  %d/5  · J 日志 / K 折叠" % ["▾" if expanded else "▸", count]
	_direction.text = _tracking_hint()
	_direction.visible = expanded and not _direction.text.is_empty()
	_panel.reset_size()
	if is_instance_valid(journal):
		_journal_title.text = "雪原探索  ·  %d / 5" % count
		_fold.text = "收起任务栏" if expanded else "展开任务栏"

func _suffix(id: String) -> String:
	match id:
		"penguins": return "  %d/3" % RunState.snow_penguin_count()
		"spring": return "  %s/%d HP" % [str(snappedf(RunState.snow_exploration_heart, 0.1)), int(RunState.SNOW_SPRING_HEAL_GOAL)]
	return ""

func _detail(id: String) -> String:
	if RunState.snow_exploration_done(id): return "已完成 · 奖励只可领取一次"
	match id:
		"cave": return "探索冰洞后打开宝箱。" if not RunState.snow_exploration_cave_entered else "已发现冰洞 · 打开宝箱"
		"penguins": return "前往冰湖、树林和温泉，领取三份企鹅礼物。"
		"milkfish": return "前往冰湖西岸，与奶鱼相遇并收下祝福。"
		"music": return "前往圣诞小镇演奏场，听完乐队演奏或完成钢琴演奏。"
		"spring": return "在温泉中实际累计恢复生命值。"
	return ""

func _tracking_hint() -> String:
	var id: String = RunState.snow_exploration_tracking
	if id.is_empty() or RunState.snow_exploration_done(id) or not is_instance_valid(host.player): return ""
	var target: Variant = null
	match id:
		"cave":
			var cave := host.get_node_or_null("SnowWorld/IceCave") as Node3D
			if cave != null: target = cave.to_global(Vector3(0, 0, 3.6)) if not RunState.snow_exploration_cave_entered else cave.get_node("TreasureChest").global_position
		"penguins":
			if is_instance_valid(host.snow_gift_penguins):
				var closest := INF
				for key in RunState.SNOW_PENGUIN_IDS:
					if RunState.snow_side_rewards.has(key): continue
					var bird := host.snow_gift_penguins.get_node_or_null(key) as Node3D
					if bird == null: continue
					var distance: float = host.player.global_position.distance_to(bird.global_position)
					if distance < closest:
						closest = distance
						target = bird.global_position
		"milkfish":
			var fish := host.get_node_or_null("SnowWorld/LuckyMilkfish") as Node3D
			if fish != null: target = fish.global_position
		"music":
			var stage := get_tree().get_first_node_in_group("snow_exploration_stage") as Node3D
			if stage != null: target = stage.to_global(Vector3(0, 0, 6))
		"spring":
			if is_instance_valid(host.snow_hot_spring): target = host.snow_hot_spring.healing_target()
	if target == null: return "追踪 · 前往目标区域"
	var diff: Vector3 = target - host.player.global_position
	var distance := Vector2(diff.x, diff.z).length()
	if distance < 4.0: return "◆ 支线目标就在附近"
	var cam := get_viewport().get_camera_3d()
	var local := cam.global_basis.inverse() * diff if cam != null else diff
	var index := posmod(roundi(atan2(local.x, -local.z) / (PI / 4.0)), 8)
	var arrows := ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
	return "◆ 支线 %s  %d m" % [arrows[index], roundi(distance)]

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if is_instance_valid(journal):
		if key in [KEY_J, KEY_ESCAPE]:
			get_viewport().set_input_as_handled()
			_close_journal()
		return
	if not RunState.snow_exploration_open or not is_instance_valid(host) or host.startup_initializing or not host.can_use_snow_side_activity() or not host.player.is_physics_processing() or host.player.has_meta("steam_pan_trial") or host.player.has_meta("dounai_flight") or DeathRespawn.active: return
	if key == KEY_J:
		get_viewport().set_input_as_handled()
		_open_journal()
	elif key == KEY_K:
		get_viewport().set_input_as_handled()
		_toggle_fold()

func _toggle_fold() -> void:
	expanded = not expanded
	_refresh()

func _open_journal() -> void:
	_prior_mouse = Input.mouse_mode
	host.shelter_dialogue_active = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	journal = ColorRect.new()
	journal.color = Color("101b23d9")
	add_child(journal)
	journal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	journal.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(620, 0)
	frame.add_theme_stylebox_override("panel", _style())
	center.add_child(frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	frame.add_child(col)
	_journal_title = _label("", 25, Color("f6dca3"))
	col.add_child(_journal_title)
	col.add_child(_label("可自由探索，不影响主线进度。点击任务追踪或取消追踪。", 16, Color("c2d6dd")))
	_journal_rows.clear()
	_journal_details.clear()
	for i in NAMES.size():
		var id: String = RunState.SNOW_EXPLORATION_IDS[i]
		var button := Book.button(NAMES[i], false)
		button.pressed.connect(_select.bind(id))
		col.add_child(button)
		_journal_rows.append(button)
		var detail := _label("", 16, Color("b7dce9"))
		col.add_child(detail)
		_journal_details.append(detail)
	var footer := HBoxContainer.new()
	col.add_child(footer)
	_fold = Book.button("", false)
	_fold.pressed.connect(_toggle_fold)
	footer.add_child(_fold)
	var clear := Book.button("取消追踪", false)
	clear.pressed.connect(_select.bind(""))
	footer.add_child(clear)
	var close := Book.button("关闭  J / Esc", true)
	close.pressed.connect(_close_journal)
	footer.add_child(close)
	_refresh()

func _select(id: String) -> void:
	RunState.track_snow_exploration("" if id == RunState.snow_exploration_tracking else id)
	_refresh()

func _close_journal() -> void:
	if not is_instance_valid(journal): return
	journal.queue_free()
	journal = null
	host.shelter_dialogue_active = false
	get_tree().paused = false
	Input.mouse_mode = _prior_mouse

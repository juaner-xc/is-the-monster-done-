extends CanvasLayer
## Session-local checkpoints; never reload a chapter or rewind permanent progress.
## 死亡界面：整层透明背景（无烘焙底图），由「渐暗遮罩 + 飘雪 + 无底色金框卡片」三层叠加而成，
## 触发后画面先渐渐变暗，再让金框卡片与文字浮现在压暗的场景之上。
const BELL = preload("res://assets/Audio/achievements/sfxmint-gem-collect-03.mp3")
const DEATH_SOUND = preload("res://assets/Audio/mixkit-ominous-drums-227.wav")
const SERIF := preload("res://assets/ui/fonts/SourceHanSerifCN-Regular.otf")
const HAND := preload("res://assets/ui/fonts/LXGWWenKaiScreen.ttf")
const MEDALLION := preload("res://assets/ui/death/death_medallion.png")

const GOLD := Color("c9a568")
const GOLD_BRIGHT := Color("d6b47a")
const GOLD_TEXT := Color("f4d898")
const CREAM := Color("f8eed6")
const MUTED := Color("c8b798")
const SHADOW := Color(0, 0, 0, 0.6)

const CARD_W := 640.0
const CARD_PAD_X := 48.0
const CARD_PAD_TOP := 86.0
const CARD_PAD_BOTTOM := 40.0
const CARD_CENTER_DROP := 14.0

# 入场时间线（秒）：亮场 → 压暗 → 卡片浮现 → 徽章落定 → 提示
const T_DIM := 1.4
const T_DIM_DELAY := 0.05
const T_SNOW_DELAY := 0.25
const T_CARD_DELAY := 0.85
const T_CARD_FADE := 0.6
const T_CARD_RISE := 0.72
const T_MEDAL_DELAY := 0.95
const T_HINT_DELAY := 1.5

var _death_audio: AudioStreamPlayer
var hero: CharacterBody3D
var host: Node
var active := false
var checkpoint := Vector3.ZERO
var checkpoint_name := ""
var points: Array[Dictionary] = []
var _sample := 0.0
var _host_mode: int
var _visual_rotation := Vector3.ZERO

var _shade: Control
var _snow: SnowLayer
var _scrim: TextureRect
var _holder: Control
var _card: FrameControl
var _content: VBoxContainer
var _medallion: TextureRect
var _zzz: Array[Label] = []
var _zzz_base_y: Array[float] = []
var _zzz_tweens: Array[Tween] = []
var _checkpoint_label: Label
var _note: Label
var _hint: Label
var _retry: Button
var _menu: Button
var _intro_tween: Tween
var _toast: Label
var _toast_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 120
	_death_audio = AudioStreamPlayer.new()
	_death_audio.stream = DEATH_SOUND
	_death_audio.volume_db = -8.0
	if AudioServer.get_bus_index("SFX") >= 0:
		_death_audio.bus = &"SFX"
	add_child(_death_audio)
	_build_ui()
	_hide_screen()

func _build_ui() -> void:
	# ---------- 压暗层：独立透明图层，modulate.a 0 → 1 让画面渐渐变暗 ----------
	_shade = Control.new()
	_shade.name = "DeathShade"
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	var vignette := TextureRect.new()
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.texture = _radial_texture(
		[0.0, 0.55, 1.0],
		[Color(0.024, 0.039, 0.055, 0.38), Color(0.02, 0.031, 0.047, 0.74), Color(0.012, 0.02, 0.03, 0.95)])
	_shade.add_child(vignette)

	# ---------- 飘雪 ----------
	_snow = SnowLayer.new()
	_snow.name = "DeathSnow"
	add_child(_snow)

	# ---------- 舞台：卡片背后的柔和暗晕 + 无底色金框卡片 ----------
	_holder = Control.new()
	_holder.name = "DeathStage"
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_holder)

	_scrim = TextureRect.new()
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	_scrim.texture = _radial_texture(
		[0.0, 0.52, 0.78, 1.0],
		[Color(0.016, 0.027, 0.039, 0.5), Color(0.016, 0.027, 0.039, 0.34), Color(0.016, 0.027, 0.039, 0.0), Color(0.016, 0.027, 0.039, 0.0)])
	_scrim.anchor_left = 0.5
	_scrim.anchor_right = 0.5
	_scrim.anchor_top = 0.5
	_scrim.anchor_bottom = 0.5
	_scrim.offset_left = -392.0
	_scrim.offset_right = 392.0
	_scrim.offset_top = -270.0
	_scrim.offset_bottom = 298.0
	_holder.add_child(_scrim)

	_card = FrameControl.new()
	_card.name = "DeathCard"
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.anchor_top = 0.5
	_card.anchor_bottom = 0.5
	_holder.add_child(_card)

	_content = VBoxContainer.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_theme_constant_override("separation", 0)
	_card.add_child(_content)

	# 眉题
	_content.add_child(_label("旅 途 暂 歇", SERIF, 13, Color(GOLD, 0.88), 4, Color(0, 0, 0, 0.5), Vector2(0, 1)))
	_content.add_child(_gap(12.0))

	# 标题
	_content.add_child(_label("哎呀，奶蛙晕过去了……", HAND, 40, CREAM, 8, Color(0, 0, 0, 0.55), Vector2(0, 2)))
	_content.add_child(_gap(20.0))

	# 分隔线
	var divider := OrnamentDivider.new()
	divider.custom_minimum_size = Vector2(300.0, 8.0)
	divider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.add_child(divider)
	_content.add_child(_gap(22.0))

	# 将回到
	_content.add_child(_label("将回到", SERIF, 13, Color("bdac8e"), 4, Color(0, 0, 0, 0.55), Vector2(0, 1)))
	_content.add_child(_gap(8.0))

	var cp_row := HBoxContainer.new()
	cp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cp_row.add_theme_constant_override("separation", 10)
	_content.add_child(cp_row)
	cp_row.add_child(_rule_line(26.0, Color(GOLD, 0.5)))
	cp_row.add_child(PinIcon.new())
	_checkpoint_label = _label("湖边灶台", SERIF, 29, GOLD_TEXT, 7, Color(0, 0, 0, 0.6), Vector2(0, 2))
	cp_row.add_child(_checkpoint_label)
	cp_row.add_child(_rule_line(26.0, Color(GOLD, 0.5)))
	_content.add_child(_gap(13.0))

	var safe_row := HBoxContainer.new()
	safe_row.alignment = BoxContainer.ALIGNMENT_CENTER
	safe_row.add_theme_constant_override("separation", 7)
	_content.add_child(safe_row)
	safe_row.add_child(ShieldCheck.new())
	_note = _label("旅途进度不会丢失", SERIF, 15, MUTED, 4, Color(0, 0, 0, 0.55), Vector2(0, 1))
	safe_row.add_child(_note)
	_content.add_child(_gap(30.0))

	# 按钮
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	_content.add_child(actions)
	_retry = _action_button("重新站起来", true, 58.0)
	_retry.pressed.connect(revive)
	_add_gem(_retry, false)
	_add_gem(_retry, true)
	actions.add_child(_retry)
	_menu = _action_button("返回主菜单", false, 46.0)
	_menu.pressed.connect(_return_to_menu)
	actions.add_child(_menu)

	# 徽章（居中压在卡片上缘）
	_medallion = TextureRect.new()
	_medallion.texture = MEDALLION
	_medallion.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_medallion.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_medallion.size = Vector2(160.0, 160.0)
	_medallion.position = Vector2(CARD_W * 0.5 - 80.0, -80.0)
	_medallion.pivot_offset = Vector2(80.0, 80.0)
	_medallion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_medallion)

	# Zzz
	_add_zzz("z", 15, Vector2(366.0, -78.0))
	_add_zzz("z", 19, Vector2(379.0, -93.0))
	_add_zzz("Z", 24, Vector2(395.0, -114.0))

	# 底部快捷键提示
	_hint = _label("Enter 重新站起来　·　Esc 返回主菜单", SERIF, 13, Color(0.937, 0.878, 0.737, 0.5), 4, Color(0, 0, 0, 0.5), Vector2(0, 1))
	_hint.anchor_left = 0.0
	_hint.anchor_right = 1.0
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = 0.0
	_hint.offset_right = 0.0
	_hint.offset_top = -52.0
	_hint.offset_bottom = -30.0
	_hint.modulate.a = 0.0
	_holder.add_child(_hint)

	# 顶部的存档点提示（沿用原样式）
	_toast = Label.new()
	add_child(_toast)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -300.0
	_toast.offset_right = 300.0
	_toast.offset_top = 110.0
	_toast.offset_bottom = 150.0
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_color_override("font_color", Color("ffe4a9"))
	_toast.add_theme_color_override("font_outline_color", Color("35261c"))
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.add_theme_font_size_override("font_size", 22)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.hide()

	_layout_card()

func _layout_card() -> void:
	# 卡片高度由内容决定，整体居中（略向下偏一点，给上缘徽章留出视觉重心）
	var min_size := _content.get_combined_minimum_size()
	var content_w := CARD_W - CARD_PAD_X * 2.0
	_content.size = Vector2(content_w, min_size.y)
	_content.position = Vector2(CARD_PAD_X, CARD_PAD_TOP)
	var card_h := CARD_PAD_TOP + min_size.y + CARD_PAD_BOTTOM
	_card.offset_left = -CARD_W * 0.5
	_card.offset_right = CARD_W * 0.5
	_card.offset_top = -card_h * 0.5 + CARD_CENTER_DROP
	_card.offset_bottom = card_h * 0.5 + CARD_CENTER_DROP

# ---------------------------------------------------------------- helpers
func _radial_texture(offsets: Array, colors: Array) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(offsets)
	gradient.colors = PackedColorArray(colors)
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex

func _label(text: String, font: Font, font_size: int, color: Color, shadow_size := 5, shadow_color := SHADOW, shadow_offset := Vector2(0, 2)) -> Label:
	var settings := LabelSettings.new()
	settings.font = font
	settings.font_size = font_size
	settings.font_color = color
	settings.shadow_color = shadow_color
	settings.shadow_size = shadow_size
	settings.shadow_offset = shadow_offset
	var node := Label.new()
	node.text = text
	node.label_settings = settings
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

func _gap(height: float) -> Control:
	var node := Control.new()
	node.custom_minimum_size = Vector2(0.0, height)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

func _rule_line(width: float, color: Color) -> ColorRect:
	var line := ColorRect.new()
	line.color = color
	line.custom_minimum_size = Vector2(width, 1.0)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line

func _flat_style(bg: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	return style

func _add_gem(button: Button, right_side: bool) -> void:
	var gem := ColorRect.new()
	gem.color = Color(0.906, 0.784, 0.525, 0.78)
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gem.anchor_top = 0.5
	gem.anchor_bottom = 0.5
	if right_side:
		gem.anchor_left = 1.0
		gem.anchor_right = 1.0
		gem.offset_left = -23.0
		gem.offset_right = -18.0
	else:
		gem.anchor_left = 0.0
		gem.anchor_right = 0.0
		gem.offset_left = 18.0
		gem.offset_right = 23.0
	gem.offset_top = -2.5
	gem.offset_bottom = 2.5
	gem.pivot_offset = Vector2(2.5, 2.5)
	gem.rotation = PI * 0.25
	button.add_child(gem)

func _add_zzz(text: String, font_size: int, at: Vector2) -> void:
	var z := _label(text, HAND, font_size, Color(0.94, 0.88, 0.74, 0.86), 5, Color(0, 0, 0, 0.5), Vector2(0, 1))
	z.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	z.position = at
	z.modulate.a = 0.0
	_card.add_child(z)
	_zzz.append(z)
	_zzz_base_y.append(at.y)

func _action_button(text: String, primary: bool, height: float) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(348.0, height)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_override("font", HAND)
	button.add_theme_font_size_override("font_size", 23 if primary else 19)

	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	var pressed: StyleBoxFlat
	var disabled: StyleBoxFlat
	if primary:
		normal = _flat_style(Color("7e3c2f"), Color("d9b878"), 1, 4)
		normal.shadow_color = Color(0, 0, 0, 0.42)
		normal.shadow_size = 10
		normal.shadow_offset = Vector2(0, 4)
		hover = _flat_style(Color("964b39"), Color("f3dfb2"), 1, 4)
		hover.shadow_color = Color(0.88, 0.66, 0.43, 0.22)
		hover.shadow_size = 16
		hover.shadow_offset = Vector2(0, 5)
		pressed = _flat_style(Color("5f2a20"), Color("d9b878"), 1, 4)
		disabled = _flat_style(Color(0.24, 0.19, 0.16, 0.82), Color(0.78, 0.65, 0.42, 0.35), 1, 4)
	else:
		normal = _flat_style(Color(0.79, 0.65, 0.41, 0.05), Color(0.79, 0.65, 0.41, 0.42), 1, 4)
		hover = _flat_style(Color(0.79, 0.65, 0.41, 0.14), Color(0.9, 0.78, 0.52, 0.92), 1, 4)
		pressed = _flat_style(Color(0.79, 0.65, 0.41, 0.09), Color(0.79, 0.65, 0.41, 0.6), 1, 4)
		disabled = _flat_style(Color(0.79, 0.65, 0.41, 0.03), Color(0.79, 0.65, 0.41, 0.2), 1, 4)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)

	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(0, 0, 0, 0)
	focus.border_color = Color("f3dfb2")
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(7)
	focus.expand_margin_left = 3.0
	focus.expand_margin_right = 3.0
	focus.expand_margin_top = 3.0
	focus.expand_margin_bottom = 3.0
	button.add_theme_stylebox_override("focus", focus)

	button.add_theme_color_override("font_color", Color("fdf1d6") if primary else Color("d6c39d"))
	button.add_theme_color_override("font_focus_color", Color("fdf1d6") if primary else Color("d6c39d"))
	button.add_theme_color_override("font_hover_color", Color("fff7e4") if primary else Color("f6ead0"))
	button.add_theme_color_override("font_pressed_color", Color("fdf1d6") if primary else Color("f6ead0"))
	button.add_theme_color_override("font_hover_pressed_color", Color("fdf1d6") if primary else Color("f6ead0"))
	button.add_theme_color_override("font_disabled_color", Color(0.86, 0.79, 0.66, 0.5))
	return button

# ---------------------------------------------------------------- show / hide
func _hide_screen() -> void:
	if _intro_tween != null and _intro_tween.is_valid():
		_intro_tween.kill()
	_stop_zzz()
	_shade.hide()
	_snow.hide()
	_holder.hide()
	_shade.modulate.a = 0.0
	_snow.modulate.a = 0.0
	_holder.modulate.a = 0.0
	_hint.modulate.a = 0.0
	_toast.hide()

func _reset_stage() -> void:
	_shade.modulate.a = 0.0
	_snow.modulate.a = 0.0
	_holder.modulate.a = 0.0
	_holder.position = Vector2(0.0, 16.0)
	_hint.modulate.a = 0.0
	_medallion.rotation = deg_to_rad(-26.0)
	_medallion.scale = Vector2(0.86, 0.86)
	_checkpoint_label.text = checkpoint_name
	_note.text = "旅途进度不会丢失"
	_retry.disabled = true
	_menu.disabled = true
	for i in _zzz.size():
		_zzz[i].modulate.a = 0.0
		_zzz[i].position.y = _zzz_base_y[i]
	_shade.show()
	_snow.show()
	_holder.show()

func _start_zzz() -> void:
	_stop_zzz()
	for i in _zzz.size():
		var lbl := _zzz[i]
		var base_y: float = _zzz_base_y[i]
		lbl.modulate.a = 0.0
		lbl.position.y = base_y
		var tw := create_tween()
		tw.tween_interval(1.7 + 0.45 * i)
		tw.tween_property(lbl, "modulate:a", 1.0, 0.45)
		tw.parallel().tween_property(lbl, "position:y", base_y - 12.0, 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(lbl, "modulate:a", 0.0, 1.0)
		tw.tween_callback(func() -> void: lbl.position.y = base_y)
		tw.set_loops()
		_zzz_tweens.append(tw)

func _stop_zzz() -> void:
	for tw in _zzz_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_zzz_tweens.clear()
	for i in _zzz.size():
		_zzz[i].modulate.a = 0.0
		_zzz[i].position.y = _zzz_base_y[i]

# ---------------------------------------------------------------- checkpoint bookkeeping
func bind(scene: Node, player: CharacterBody3D, start: Vector3, title: String) -> void:
	_death_audio.stop()
	host = scene
	hero = player
	checkpoint = start
	checkpoint_name = title
	points.clear()
	active = false
	_hide_screen()

func add_checkpoint(title: String, center: Vector3, radius := 7.0) -> void:
	points.append({"name": title, "center": center, "radius": radius})

func activate(player: CharacterBody3D, title: String, at: Vector3, notify := true) -> void:
	if player != hero or active or checkpoint_name == title:
		return
	checkpoint_name = title
	checkpoint = at
	if RunState.chapter_id == "second" and host.scene_file_path == "res://scenes/chapter2/volcano_cave.tscn":
		RunState.second_checkpoint = {"name": title, "position": at}
	var saved := RunState.save_progress()
	if notify:
		_toast.text = ("旅途记录已更新 · " if saved == OK else "存档失败 · ") + title
		_toast.modulate.a = 1
		_toast.show()
		if _toast_tween != null and _toast_tween.is_valid():
			_toast_tween.kill()
		_toast_tween = create_tween()
		_toast_tween.tween_interval(2.0)
		_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.45)
		_toast_tween.tween_callback(_toast.hide)
		var audio := AudioStreamPlayer.new()
		audio.stream = BELL
		audio.volume_db = -12
		add_child(audio)
		audio.finished.connect(audio.queue_free)
		audio.play()

func _physics_process(delta: float) -> void:
	if active or get_tree().paused or not is_instance_valid(hero) or not is_instance_valid(host):
		return
	_sample -= delta
	if _sample > 0:
		return
	_sample = 0.25
	if not hero.is_on_floor() or hero.health <= 0 or hero.cooking or hero.has_meta("steam_pan_trial"):
		return
	if hero.invulnerable_time > 0 or hero.dodge_time > 0 or hero.get_parent() != host:
		return
	var nearest: Dictionary = {}
	var best := INF
	for p in points:
		var distance := hero.global_position.distance_to(p.center)
		if distance <= p.radius and distance < best:
			best = distance
			nearest = p
	if nearest.is_empty() or checkpoint_name == nearest.name:
		return
	var safe: Vector3 = hero.unstuck._grounded_landing(hero, hero.global_position, 0.65)
	if safe != Vector3.INF and not _enemy_near(safe):
		activate(hero, nearest.name, safe)


func _enemy_near(at: Vector3) -> bool:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node3D and enemy.global_position.distance_to(at) < 5.0:
			return true
	return false

func fail(player: CharacterBody3D) -> void:
	if active or player != hero or not is_instance_valid(host):
		return
	active = true
	var trial := get_tree().get_first_node_in_group("steam_pan_trial")
	if is_instance_valid(trial):
		trial.reset_flight()
	player.health = 0.0
	player.velocity = Vector3.ZERO
	_begin.call_deferred()

func _begin() -> void:
	if not is_instance_valid(hero) or not is_instance_valid(host):
		active = false
		return
	_host_mode = host.process_mode
	host.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = true
	_death_audio.play()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_visual_rotation = hero.visual_root.rotation
	_toast.hide()
	if _intro_tween != null and _intro_tween.is_valid():
		_intro_tween.kill()
	_reset_stage()

	# 奶蛙倒地
	var fall := create_tween().set_parallel()
	fall.tween_property(hero.visual_root, "rotation:z", _visual_rotation.z + 1.3, 0.45).set_ease(Tween.EASE_IN)

	# 时间线：画面渐渐变暗 → 卡片浮现 → 徽章落定 → 快捷键提示；Zzz 随后循环飘起
	_intro_tween = create_tween().set_parallel()
	_intro_tween.tween_property(_shade, "modulate:a", 1.0, T_DIM).set_delay(T_DIM_DELAY).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(_snow, "modulate:a", 1.0, 1.3).set_delay(T_SNOW_DELAY).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(_holder, "modulate:a", 1.0, T_CARD_FADE).set_delay(T_CARD_DELAY)
	_intro_tween.tween_property(_holder, "position:y", 0.0, T_CARD_RISE).set_delay(T_CARD_DELAY).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(_medallion, "rotation", 0.0, 1.0).set_delay(T_MEDAL_DELAY).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(_medallion, "scale", Vector2.ONE, 1.0).set_delay(T_MEDAL_DELAY).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(_hint, "modulate:a", 1.0, 0.7).set_delay(T_HINT_DELAY)
	_start_zzz()

	await fall.finished
	if not active or not is_instance_valid(hero):
		return
	# 卡片基本显现后再放开按钮，避免看不见时被误触
	await get_tree().create_timer(T_CARD_DELAY + 0.4 - 0.45).timeout
	if not active or not is_instance_valid(hero):
		return
	_retry.disabled = false
	_menu.disabled = false
	_retry.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if not active or _retry.disabled:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_return_to_menu()

func revive() -> void:
	if not active or not is_instance_valid(hero) or not is_instance_valid(host):
		return
	_death_audio.stop()
	_retry.disabled = true
	_menu.disabled = true
	if _intro_tween != null and _intro_tween.is_valid():
		_intro_tween.kill()
	_stop_zzz()
	hero.visual_root.rotation = _visual_rotation
	if host.has_method("prepare_checkpoint_respawn"):
		host.prepare_checkpoint_respawn()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.has_method("reset_after_player_death"):
			enemy.reset_after_player_death()
	for group in ["boss_projectiles", "death_clear_projectiles", "furnace_hazards"]:
		for shot in get_tree().get_nodes_in_group(group):
			shot.queue_free()
	hero.restore_checkpoint(checkpoint)
	RunState.save_progress()
	# 反向：卡片先淡出，压暗层缓慢退去，恢复明亮
	var tween := create_tween().set_parallel()
	tween.tween_property(_holder, "modulate:a", 0.0, 0.42)
	tween.tween_property(_holder, "position:y", -8.0, 0.42)
	tween.tween_property(_hint, "modulate:a", 0.0, 0.25)
	tween.tween_property(_snow, "modulate:a", 0.0, 0.8).set_delay(0.1)
	tween.tween_property(_shade, "modulate:a", 0.0, 1.0).set_delay(0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	if not active:
		return
	_holder.hide()
	_shade.hide()
	_snow.hide()
	host.process_mode = _host_mode
	active = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if host.has_method("after_checkpoint_respawn"):
		host.after_checkpoint_respawn()

func _return_to_menu() -> void:
	if not active:
		return
	_death_audio.stop()
	RunState.save_progress()
	if _intro_tween != null and _intro_tween.is_valid():
		_intro_tween.kill()
	_stop_zzz()
	_shade.hide()
	_snow.hide()
	_holder.hide()
	active = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var error := get_tree().change_scene_to_file("res://scenes/front_end.tscn")
	if error != OK:
		active = true
		get_tree().paused = true
		_shade.modulate.a = 1.0
		_snow.modulate.a = 1.0
		_holder.modulate.a = 1.0
		_holder.position = Vector2.ZERO
		_hint.modulate.a = 1.0
		_shade.show()
		_snow.show()
		_holder.show()
		_note.text = "主菜单打开失败，请重新站起来或重试。"
		_retry.disabled = false
		_menu.disabled = false
		_retry.grab_focus()

# ---------------------------------------------------------------- vector decorations
class FrameControl extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 2.0 or h <= 2.0:
			return
		var gold := Color("d6b47a")
		var line := Color(0.788, 0.647, 0.408)
		# 外框 + 内嵌两层细线
		draw_rect(Rect2(-0.5, -0.5, w + 1.0, h + 1.0), Color(0, 0, 0, 0.2), false, 1.0)
		draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), Color(gold, 0.92), false, 1.0)
		draw_rect(Rect2(8.5, 8.5, w - 17.0, h - 17.0), Color(line, 0.34), false, 1.0)
		draw_rect(Rect2(12.5, 12.5, w - 25.0, h - 25.0), Color(line, 0.12), false, 1.0)
		# 四角铜角
		var bar_len := 20.0
		var bar_w := 2.0
		var corners: Array[Vector2] = [Vector2(0, 0), Vector2(w, 0), Vector2(0, h), Vector2(w, h)]
		for c in corners:
			var sx: float = 1.0 if c.x == 0.0 else -1.0
			var sy: float = 1.0 if c.y == 0.0 else -1.0
			var hx: float = c.x if sx > 0.0 else c.x - bar_len
			var hy: float = c.y if sy > 0.0 else c.y - bar_w
			draw_rect(Rect2(hx, hy, bar_len, bar_w), Color(gold, 0.95))
			var vx: float = c.x if sx > 0.0 else c.x - bar_w
			var vy: float = c.y if sy > 0.0 else c.y - bar_len
			draw_rect(Rect2(vx, vy, bar_w, bar_len), Color(gold, 0.95))

class OrnamentDivider extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var cy := size.y * 0.5
		var cx := size.x * 0.5
		var alphas := [0.62, 0.36, 0.12]
		for side in [-1.0, 1.0]:
			for i in 3:
				var a: float = 16.0 + float(i) * 34.0
				draw_line(Vector2(cx + side * a, cy), Vector2(cx + side * (a + 34.0), cy), Color(0.788, 0.647, 0.408, alphas[i]), 1.0, true)
		_diamond(Vector2(cx, cy), 4.6, Color("c9a568"))
		_diamond(Vector2(cx - 12.0, cy), 2.6, Color(0.788, 0.647, 0.408, 0.55))
		_diamond(Vector2(cx + 12.0, cy), 2.6, Color(0.788, 0.647, 0.408, 0.55))

	func _diamond(pos: Vector2, radius: float, color: Color) -> void:
		draw_colored_polygon(PackedVector2Array([
			pos + Vector2(0, -radius), pos + Vector2(radius, 0), pos + Vector2(0, radius), pos + Vector2(-radius, 0)]), color)

class PinIcon extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(17, 17)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var k := size.x / 24.0
		if k <= 0.0:
			return
		var tint := Color("f2d592")
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		draw_arc(Vector2(12, 9.8), 4.7, 0.0, TAU, 24, tint, 1.8, true)
		draw_polyline(PackedVector2Array([Vector2(8.5, 13.4), Vector2(12, 20.8), Vector2(15.5, 13.4)]), tint, 1.8, true)
		draw_circle(Vector2(12, 9.8), 1.4, tint)

class ShieldCheck extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(15, 15)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var k := size.x / 24.0
		if k <= 0.0:
			return
		var tint := Color("c8b798")
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		draw_polyline(PackedVector2Array([
			Vector2(12, 3), Vector2(5, 6), Vector2(5, 12), Vector2(8, 16.6), Vector2(12, 21),
			Vector2(16, 16.6), Vector2(19, 12), Vector2(19, 6), Vector2(12, 3)]), tint, 1.7, true)
		draw_polyline(PackedVector2Array([Vector2(8.8, 12.2), Vector2(11.0, 14.4), Vector2(15.4, 9.6)]), tint, 1.7, true)

class SnowLayer extends Control:
	var flakes: Array[Dictionary] = []
	var _last_msec := 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261220
		for i in 46:
			flakes.append({
				"x": rng.randf() * 1280.0,
				"y": rng.randf() * 720.0,
				"r": 0.6 + rng.randf() * 1.8,
				"s": 6.0 + rng.randf() * 16.0,
				"d": rng.randf() * TAU,
				"o": 0.10 + rng.randf() * 0.30,
			})
		_last_msec = Time.get_ticks_msec()

	func _process(_delta: float) -> void:
		if not visible:
			return
		var now := Time.get_ticks_msec()
		var dt := minf(0.05, float(now - _last_msec) / 1000.0)
		_last_msec = now
		for f in flakes:
			f.y += float(f.s) * dt
			f.d += dt * 0.7
			f.x += sin(float(f.d)) * 9.0 * dt
			if float(f.y) > 724.0:
				f.y = -4.0
				f.x = fmod(float(f.x) * 1.37 + 97.0, 1280.0)
		queue_redraw()

	func _draw() -> void:
		for f in flakes:
			draw_circle(Vector2(float(f.x), float(f.y)), float(f.r), Color(0.91, 0.94, 0.97, float(f.o)))

extends Node3D
## 圣诞小镇的扭蛋机：靠近按 F 抽取，球罩内部胶囊会晃动。

const MODEL_PATH := "res://assets/models/gacha_machine.glb"
const MODEL_SCALE := 0.58
const INTERACT_RANGE := 3.0
const BALL_CENTER := Vector3(0.0, 2.38, 0.0)
const Codex := preload("res://scripts/codex_data.gd")
const Book := preload("res://scripts/book_ui.gd")
const ICON_DIR := "res://assets/ui/gacha/"

var _model: Node3D
var _pivot: Node3D
var _knob: Node3D
var _knob_start_rot := 0.0
var _prompt: Label3D
var _player_near := false
var _busy := false
var _draw_count := 0
var _shake_tween: Tween
var _knob_tween: Tween
var _note_layer: CanvasLayer
var _note_tween: Tween
var _pending_note: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("gacha_machine")
	_build_model()
	_build_collision()
	_build_prompt()
	var area := Area3D.new()
	area.name = "InteractArea"
	area.position.y = 0.9
	var cs := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = INTERACT_RANGE
	cs.shape = shape
	area.add_child(cs)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	add_child(area)


func _build_model() -> void:
	var res := load(MODEL_PATH)
	if not (res is PackedScene):
		return
	_model = (res as PackedScene).instantiate() as Node3D
	if _model == null:
		return
	_model.name = "GachaModel"
	_model.scale = Vector3.ONE * MODEL_SCALE
	add_child(_model)

	_pivot = Node3D.new()
	_pivot.name = "BallShakePivot"
	_pivot.position = BALL_CENTER
	_model.add_child(_pivot)

	for n in _model.find_children("Capsule_*", "", true, false):
		n.reparent(_pivot, true)
	# 托盘小玩具的脸在底部，不能跟着球罩里的胶囊一起被 reparent。
	for n in _model.find_children("Face*", "", true, false):
		if n is Node3D and (n as Node3D).position.y > 1.2:
			n.reparent(_pivot, true)

	_knob = _model.get_node_or_null("Knob") as Node3D
	if _knob != null:
		_knob_start_rot = _knob.rotation.y


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "MachineCollision"
	body.position.y = 1.20
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.72
	shape.height = 2.40
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _build_prompt() -> void:
	_prompt = Label3D.new()
	_prompt.name = "InteractPrompt"
	_prompt.text = "按 F 抽取扭蛋"
	_prompt.font_size = 38
	_prompt.pixel_size = 0.009
	_prompt.position = Vector3(0.0, 2.65, 0.0)
	_prompt.modulate = Color(1.0, 0.92, 0.72)
	_prompt.visible = false
	add_child(_prompt)


func _on_body_entered(b: Node3D) -> void:
	if b != null and b.is_in_group("Player"):
		_player_near = true


func _on_body_exited(b: Node3D) -> void:
	if b != null and b.is_in_group("Player"):
		_player_near = false


func _process(_delta: float) -> void:
	if _prompt != null:
		_prompt.visible = _player_near and not _busy and not get_tree().paused and not Engine.is_editor_hint()
		_prompt.text = "按 F 抽取扭蛋（扭蛋币 ×%d）" % RunState.quest_items.get("gacha_coin", 0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if Engine.is_editor_hint() or not _player_near or get_tree().paused:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_draw()


func _draw() -> void:
	if _busy or _pivot == null:
		return
	if not RunState.spend_item("gacha_coin", 1):
		var game := get_tree().current_scene
		if game != null:
			var hud := game.get("hud") as Object
			if hud != null and hud.has_method("show_notice"):
				hud.show_notice("扭蛋币不足：打倒敌人有 50% 概率掉落", "扭蛋机")
		return
	_busy = true
	_draw_count += 1
	_pending_note = _pick_resident_note()
	_show_notice()
	_start_shake()


func _show_notice() -> void:
	var game := get_tree().current_scene
	if game == null:
		return
	var hud: Object = game.get("hud") as Object
	if hud != null and hud.has_method("show_notice"):
		hud.show_notice("扭蛋 ×%d · 里面的球咕噜咕噜晃了起来" % _draw_count, "扭蛋机")


func _start_shake() -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	if _knob_tween != null and _knob_tween.is_valid():
		_knob_tween.kill()

	_shake_tween = create_tween()
	_shake_tween.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_shake_tween.tween_method(_apply_shake, 0.0, 1.0, 1.05)
	_shake_tween.tween_callback(_finish_shake)

	if _knob != null:
		_knob.rotation.y = _knob_start_rot
		_knob_tween = create_tween()
		_knob_tween.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
		_knob_tween.tween_property(_knob, "rotation:y", _knob_start_rot + TAU * 1.5, 0.9)
		_knob_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _apply_shake(t: float) -> void:
	var decay := 1.0 - t
	_pivot.rotation.z = sin(t * TAU * 6.0) * 0.20 * decay
	_pivot.rotation.x = sin(t * TAU * 5.0 + 0.7) * 0.075 * decay
	_pivot.rotation.y = sin(t * TAU * 2.0) * 0.035 * decay
	_pivot.position.x = BALL_CENTER.x + sin(t * TAU * 6.0) * 0.06 * decay
	_pivot.position.z = BALL_CENTER.z + cos(t * TAU * 4.0) * 0.04 * decay


func _finish_shake() -> void:
	if _pivot != null:
		_pivot.position = BALL_CENTER
		_pivot.rotation = Vector3.ZERO
	if _knob != null:
		_knob.rotation.y = _knob_start_rot
	if not _pending_note.is_empty():
		var reward_item := String(_pending_note.get("reward_item", ""))
		if reward_item != "":
			RunState.give_item(reward_item)
		RunState.save_progress()
		_show_resident_note(_pending_note)
		_pending_note = {}
	_busy = false


func _item_reward(id: String) -> Dictionary:
	if id == "reins":
		return {
			"reward_item": "reins",
			"chapter": "道具",
			"name": "驯鹿缰绳",
			"kind": "载具解锁道具",
			"icon": ICON_DIR + "reins_缰绳.png",
			"desc": "一圈晒得发亮的旧皮缰绳，扣环上还留着雪橇铃铛磨出的痕迹。收进背包后，就能拉住驯鹿车出发了。",
			"attack": "已放入背包，按 Tab 查看。",
		}
	if id == "fuel":
		return {
			"reward_item": "fuel",
			"chapter": "道具",
			"name": "热气球燃油",
			"kind": "载具解锁道具",
			"icon": ICON_DIR + "fuel_燃油.png",
			"desc": "一桶给燃烧器用的备用燃油，罐身上还印着运输站的旧标记。有了它，湖边的热气球才能点火升空。",
			"attack": "已放入背包，按 Tab 查看。",
		}
	if id == "ferris_ticket":
		return {
			"reward_item": "ferris_ticket",
			"chapter": "道具",
			"name": "摩天轮门票",
			"kind": "乘坐解锁道具",
			"icon": ICON_DIR + "ferris_ticket_摩天轮门票.png",
			"desc": "一张盖着雪花印章的旧门票，边角磨得发亮。收进背包后，雪原摩天轮就会为你开放。",
			"attack": "已放入背包，按 Tab 查看。",
		}
	return {
		"reward_item": "protective_gear",
		"chapter": "道具",
		"name": "滑雪护具",
		"kind": "滑行解锁道具",
		"icon": ICON_DIR + "protective_gear_护具.png",
		"desc": "一顶带紫色护目镜的厚实护具，内衬还带着雪场的冷气。戴上它，就能踩着初始木屋旁的滑板出发。",
		"attack": "已放入背包，按 Tab 查看。",
	}


func _pick_resident_note() -> Dictionary:
	# 四种载具解锁道具各 10%，其余 60% 为居民手册纸条。
	var roll := randf()
	if roll < 0.10:
		return _item_reward("reins")
	if roll < 0.20:
		return _item_reward("fuel")
	if roll < 0.30:
		return _item_reward("ferris_ticket")
	if roll < 0.40:
		return _item_reward("protective_gear")
	var pool: Array[Dictionary] = []
	for chapter in Codex.CHAPTERS:
		var cid := String((chapter as Dictionary)["id"])
		for source in Codex.enemies_of(cid):
			if not (source is Dictionary):
				continue
			var entry: Dictionary = (source as Dictionary).duplicate()
			entry["chapter"] = cid
			pool.append(entry)
	if pool.is_empty():
		return {}
	return pool.pick_random()


func _show_resident_note(entry: Dictionary) -> void:
	if _note_tween != null and _note_tween.is_valid():
		_note_tween.kill()
	if _note_layer != null and is_instance_valid(_note_layer):
		_clear_note_layer(_note_layer)

	var layer := CanvasLayer.new()
	layer.name = "GachaResidentNote"
	layer.layer = 28
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_note_layer = layer

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var paper := PanelContainer.new()
	paper.name = "PaperNote"
	paper.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	paper.offset_left = -245.0
	paper.offset_right = 245.0
	paper.offset_top = -300.0
	paper.offset_bottom = -40.0
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := Book.style(Color("f6eaca"), Color("c5ad7f"), 18)
	style.set_corner_radius_all(10)
	paper.add_theme_stylebox_override("panel", style)
	root.add_child(paper)
	Book.paper_texture(paper)

	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["KaiTi", "STKaiti", "Microsoft YaHei", "SimSun"])
	theme.default_font = font
	theme.default_font_size = 16
	paper.theme = theme

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	paper.add_child(row)

	var icon_path := String(entry.get("icon", ""))
	if icon_path != "" and ResourceLoader.exists(icon_path, "Texture2D"):
		var tex := load(icon_path) as Texture2D
		if tex != null:
			var pic := TextureRect.new()
			pic.texture = tex
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.custom_minimum_size = Vector2(150, 180)
			row.add_child(pic)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 5)
	row.add_child(col)

	var chapter_name := Codex.chapter_name(String(entry.get("chapter", "")))
	col.add_child(Book.label("扭蛋纸条 · 第 %d 枚 · %s" % [_draw_count, chapter_name], 14, Color("8a6f4e")))
	col.add_child(Book.label(String(entry.get("name", "未知居民")), 26, Color("493a2c")))
	col.add_child(Book.label(String(entry.get("kind", "")), 16, Color("7d7056")))
	col.add_child(Book.rule())
	var body := Book.paragraph(String(entry.get("desc", "")), 17, Color("493a2c"))
	body.custom_minimum_size = Vector2(240, 92)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	col.add_child(Book.label("线索：" + String(entry.get("attack", "")), 14, Color("7d7056")))

	paper.modulate.a = 0.0
	paper.scale = Vector2(0.92, 0.92)
	_note_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_note_tween.set_parallel(true)
	_note_tween.tween_property(paper, "modulate:a", 1.0, 0.18)
	_note_tween.tween_property(paper, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_note_tween.chain().tween_interval(5.0)
	_note_tween.chain().tween_property(paper, "modulate:a", 0.0, 0.5)
	_note_tween.chain().tween_callback(_clear_note_layer.bind(layer))


func _clear_note_layer(layer: CanvasLayer) -> void:
	if _note_layer == layer:
		_note_layer = null
	if is_instance_valid(layer):
		layer.queue_free()

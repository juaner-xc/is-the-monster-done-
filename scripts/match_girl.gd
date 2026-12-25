extends Node3D
## 圣诞小镇广场的卖火柴姑娘。

const INTERACT_RANGE := 3.2
const MODEL_PATH := "res://assets/models/match_girl_nailong.glb"
## 身高约 1.58 米，略矮于 1.70 米的奶蛙。
const MODEL_SCALE := 0.35
const MODEL_FLOOR_LIFT := 0.028

var _player_near := false
var _prompt: Label3D
var _body: Node3D

var _overlay: CanvasLayer
var _panel: PanelContainer
var _name_label: Label
var _text_label: Label
var _hint_label: Label
var _lines: PackedStringArray = PackedStringArray()
var _speakers: PackedStringArray = PackedStringArray()
var _index := 0
var _open := false
var _saved_mouse := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("match_girl")
	var res := load(MODEL_PATH)
	if res is PackedScene:
		_body = (res as PackedScene).instantiate() as Node3D
		if _body != null:
			_body.scale = Vector3.ONE * MODEL_SCALE
			_body.position.y = MODEL_FLOOR_LIFT
			add_child(_body)
	_build_prompt()
	_build_ui()
	# 实体碰撞：玩家不能从卖火柴姑娘身上穿过。
	var solid := StaticBody3D.new()
	solid.name = "BodyCollider"
	var solid_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30
	capsule.height = 1.6
	solid_shape.shape = capsule
	solid_shape.position.y = 0.8
	solid.add_child(solid_shape)
	add_child(solid)
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = INTERACT_RANGE
	cs.shape = shape
	area.add_child(cs)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	add_child(area)


func _build_prompt() -> void:
	_prompt = Label3D.new()
	_prompt.text = "按 F 与卖火柴的小姑娘交谈"
	_prompt.font_size = 38
	_prompt.pixel_size = 0.009
	_prompt.position = Vector3(0, 1.86, 0)
	_prompt.modulate = Color(1.0, 0.92, 0.78)
	_prompt.visible = false
	add_child(_prompt)


func _build_ui() -> void:
	_overlay = CanvasLayer.new()
	_overlay.name = "MatchGirlConversation"
	_overlay.layer = 28
	add_child(_overlay)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(root)
	var skin := Theme.new()
	skin.default_font_size = 18
	root.theme = skin
	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_label.position = Vector2(-210, -115)
	_hint_label.size = Vector2(420, 42)
	_hint_label.add_theme_font_size_override("font_size", 15)
	_hint_label.add_theme_color_override("font_color", Color("b5d6e4"))
	_hint_label.add_theme_color_override("font_outline_color", Color("302b25"))
	_hint_label.add_theme_constant_override("outline_size", 4)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The hint is placed in the dialogue column below.
	_hint_label.hide()
	_panel = preload("res://scripts/snow_dialogue_panel.gd").new()
	root.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	_panel.add_child(column)
	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 24)
	_name_label.add_theme_color_override("font_color", Color("efd9a8"))
	preload("res://scripts/snow_dialogue_panel.gd").decorate_name(_name_label)
	column.add_child(_name_label)
	_text_label = Label.new()
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.add_theme_font_size_override("font_size", 21)
	_text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preload("res://scripts/snow_dialogue_panel.gd").decorate_text(_text_label)
	column.add_child(_text_label)
	_hint_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_label.add_theme_constant_override("outline_size", 0)
	_hint_label.add_theme_color_override("font_color", Color("b5d6e4"))
	column.add_child(_hint_label)
	_panel.minimum_size_changed.connect(_fit_snow_dialogue)
	root.resized.connect(_fit_snow_dialogue)
	_fit_snow_dialogue()
	_panel.hide()


func _on_body_entered(b: Node3D) -> void:
	if b.is_in_group("Player"):
		_player_near = true


func _on_body_exited(b: Node3D) -> void:
	if b.is_in_group("Player"):
		_player_near = false


func _process(_delta: float) -> void:
	if _prompt != null:
		_prompt.visible = _player_near and not _open and not get_tree().paused and not Engine.is_editor_hint()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if _open:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_index = _lines.size() - 1
			_advance()
			return
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			get_viewport().set_input_as_handled()
			_advance()
		return

func _unhandled_input(event: InputEvent) -> void:
	if _open or event.is_echo():
		return
	if Engine.is_editor_hint() or not _player_near or get_tree().paused:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_on_interact()


func _on_interact() -> void:
	match RunState.match_girl_stage:
		1:
			_lines = PackedStringArray([
				"给礼堂的豆奶带的？",
				"小姑娘从围裙兜里掏出一盒干燥的火柴，递给奶蛙。",
				"她的炉子很久没亮了。告诉她，广场今晚有灯，也有热汤。",
				"你走灶台后面那条巷子。看见摩天轮，就到她门口了。",
			])
			_speakers = PackedStringArray(["小女孩", "旁白", "小女孩", "小女孩"])
		2:
			_lines = PackedStringArray(["走灶台后面那条巷子。看见摩天轮，就到豆奶门口了。"])
			_speakers = PackedStringArray(["小女孩"])
		_:
			_lines = PackedStringArray(["要买火柴吗？这一盒还是干的。"])
			_speakers = PackedStringArray(["小女孩"])
	_begin_dialogue()


func _begin_dialogue() -> void:
	CharacterVoiceManager.begin_dialogue(self)
	_index = 0
	_open = true
	_saved_mouse = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_line()


func _update_line() -> void:
	_text_label.text = _lines[_index]
	var sp: String = _speakers[_index] if _index < _speakers.size() else ""
	CharacterVoiceManager.speak_line(self, sp)
	if sp.is_empty():
		_name_label.text = "旁白"
		_name_label.add_theme_color_override("font_color", Color("cfd9e0"))
	else:
		_name_label.text = sp
		_name_label.add_theme_color_override("font_color", Color("efd9a8"))
	_hint_label.text = "Space / 左键 · 下一句    ESC · 跳过" if _index < _lines.size() - 1 else "Space / 左键 · 结束    ESC · 跳过"
	_hint_label.show()
	_panel.show()
	_fit_snow_dialogue()


func _advance() -> void:
	_index += 1
	if _index >= _lines.size():
		_close()
	else:
		_update_line()


func _close() -> void:
	CharacterVoiceManager.end_dialogue(self)
	_open = false
	_panel.hide()
	_hint_label.hide()
	get_tree().paused = false
	Input.mouse_mode = _saved_mouse
	if RunState.match_girl_stage == 1 and RunState.spend_item("coins", 3):
		RunState.give_item("matches")
		RunState.match_girl_stage = 2
		RunState.save_progress()
		var game := get_tree().current_scene
		if game != null and game.get("hud") != null:
			game.hud.show_notice("火柴 ×1 · 从灶台后的小路回礼堂门房")


func _exit_tree() -> void:
	CharacterVoiceManager.end_dialogue(self)
	if _open:
		get_tree().paused = false


func _fit_snow_dialogue() -> void:
	if not is_instance_valid(_panel):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	_panel.size = Vector2(minf(640.0, viewport_size.x * 0.84), 0.0)
	_panel.position = Vector2(
		(viewport_size.x - _panel.size.x) * 0.5,
		viewport_size.y - _panel.size.y - 24.0
	).round()
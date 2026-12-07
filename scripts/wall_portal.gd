extends Node3D
## 复活点木屋外墙的传送阵：走进触发盒，在圣诞小镇 / 冰堡之间选择。

const PORTAL_FX := preload("res://scenes/portal_fx.tscn")
const INTERACT_RANGE := 3.4
const TOWN_POINT := Vector3(13.5, 0.35, 56.0)
const CASTLE_POINT := Vector3(110.0, 0.35, -130.0)

var _fx: Node3D
var _prompt: Label3D
var _player: CharacterBody3D
var _near := false
var _menu_layer: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("wall_portal")
	_build_fx()
	_build_prompt()
	_build_area()


func _build_fx() -> void:
	_fx = PORTAL_FX.instantiate() as Node3D
	if _fx == null:
		return
	_fx.name = "WallPortalFX"
	_fx.set("radius", 1.18)
	_fx.set("intensity", 3.0)
	_fx.set("core_color", Color(0.10, 0.55, 1.0))
	_fx.set("edge_color", Color(0.0, 0.18, 1.0))
	add_child(_fx)
	# 白色粒子在雪墙前太抢眼，隐藏后保留清晰的蓝色环和水面。
	for node_name in ["MistParticles", "SparkParticles"]:
		var particles := _fx.get_node_or_null(node_name)
		if particles != null:
			particles.visible = false


func _build_prompt() -> void:
	_prompt = Label3D.new()
	_prompt.name = "WallPortalPrompt"
	_prompt.text = "走进传送阵选择目的地"
	_prompt.font_size = 34
	_prompt.pixel_size = 0.010
	_prompt.position = Vector3(0.0, 1.55, 0.35)
	_prompt.modulate = Color(0.72, 0.92, 1.0)
	_prompt.visible = false
	add_child(_prompt)


func _build_area() -> void:
	# 只在传送阵正前方留一个穿过用的触发盒，出生点不会误触。
	var area := Area3D.new()
	area.name = "WallPortalArea"
	area.position = Vector3(0.0, 0.0, 0.55)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	# 厚度收窄到 0.28：前缘离出生点约 0.76m，大于角色胶囊半径 0.56m。
	shape.size = Vector3(1.9, 2.0, 0.28)
	cs.shape = shape
	area.add_child(cs)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	add_child(area)


func _on_body_entered(body: Node3D) -> void:
	if body == null or not body.is_in_group("Player"):
		return
	_player = body as CharacterBody3D
	_near = true
	# 走进传送阵直接弹选项，不再需要按 F。
	if _menu_layer != null and is_instance_valid(_menu_layer):
		return
	if _player == null or not is_instance_valid(_player):
		return
	var game := _get_game()
	if game == null or _player.get_parent() != game or _player.has_meta("render_driven_motion"):
		_show_notice("请先从载具上下来")
		return
	_open_menu()


func _on_body_exited(body: Node3D) -> void:
	if body != null and body.is_in_group("Player"):
		_near = false


func _process(_delta: float) -> void:
	if _prompt == null:
		return
	_prompt.visible = not Engine.is_editor_hint() and not get_tree().paused and _near and _menu_layer == null


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if _menu_layer == null or not is_instance_valid(_menu_layer):
		return
	# 只保留 Esc 关闭；打开完全由走进传送阵触发。
	if event is InputEventKey and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close_menu()


func _get_game() -> Node:
	var scene := get_tree().current_scene
	if scene != null and scene.get_node_or_null("Player") != null:
		return scene
	var node: Node = self
	while node != null:
		if node.get_node_or_null("Player") != null:
			return node
		node = node.get_parent()
	return scene


func _open_menu() -> void:
	if _menu_layer != null and is_instance_valid(_menu_layer):
		return
	var layer := CanvasLayer.new()
	layer.name = "WallPortalMenu"
	layer.layer = 30
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_menu_layer = layer

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.05, 0.10, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(shade)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(420, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("142033")
	style.border_color = Color("6fc8ff")
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var title := Label.new()
	title.text = "传送阵 · 选择目的地"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("d9f2ff"))
	box.add_child(title)

	var hint := Label.new()
	hint.text = "选择后会被送到目的地附近"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color("9fc4d8"))
	box.add_child(hint)

	var first := _add_choice(box, "圣诞小镇", _teleport_to_town)
	_add_choice(box, "冰堡", _teleport_to_castle)
	_add_choice(box, "取消", _close_menu, true)
	if first != null:
		first.grab_focus()

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


func _add_choice(box: VBoxContainer, text: String, callback: Callable, muted := false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(384, 52)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color("a9b7c6") if muted else Color("d9f2ff"))
	button.add_theme_stylebox_override(
		"normal",
		_portal_button_style(Color("1a2638") if muted else Color("173a5c"), Color("3b4a5e") if muted else Color("4f9ed8"))
	)
	button.add_theme_stylebox_override(
		"hover",
		_portal_button_style(Color("29384f") if muted else Color("1f5684"), Color("7890aa") if muted else Color("8fd8ff"), 2)
	)
	button.add_theme_stylebox_override(
		"pressed",
		_portal_button_style(Color("34465f") if muted else Color("2a6fa8"), Color("a8bfd8") if muted else Color("c8efff"), 2)
	)
	button.add_theme_stylebox_override(
		"focus",
		_portal_button_style(Color("29384f") if muted else Color("1f5684"), Color("7890aa") if muted else Color("8fd8ff"), 2)
	)
	button.pressed.connect(callback)
	box.add_child(button)
	return button


func _portal_button_style(bg: Color, border: Color, border_width := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


func _close_menu() -> void:
	if _menu_layer != null and is_instance_valid(_menu_layer):
		_menu_layer.queue_free()
	_menu_layer = null
	get_tree().paused = false


func _teleport_to_town() -> void:
	_teleport(TOWN_POINT, "圣诞小镇")


func _teleport_to_castle() -> void:
	_teleport(CASTLE_POINT, "冰堡")


func _teleport(point: Vector3, label: String) -> void:
	if _player == null or not is_instance_valid(_player):
		_close_menu()
		return
	var game := _get_game()
	if game == null or _player.get_parent() != game or _player.has_meta("render_driven_motion"):
		_close_menu()
		_show_notice("请先从载具上下来")
		return
	_close_menu()
	_player.velocity = Vector3.ZERO
	_player.global_position = point
	_player.reset_physics_interpolation()
	_reset_camera()
	_near = false
	_show_notice("已传送到" + label)


func _reset_camera() -> void:
	if _player == null:
		return
	var cam = get_viewport().get_camera_3d()
	if cam == null:
		return
	cam.yaw = 0.0
	cam.pitch = -0.22
	cam.initialized = false
	if cam.has_method("follow"):
		cam.call("follow", _player, 1.0, Vector3.ZERO)


func _show_notice(text: String) -> void:
	var game := _get_game()
	if game == null:
		return
	var hud := game.get("hud") as Object
	if hud != null and hud.has_method("show_notice"):
		hud.show_notice(text, "传送阵")

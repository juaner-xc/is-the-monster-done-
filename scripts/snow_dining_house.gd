extends Node3D
## A walk-in lodge with an intact ground floor and cutaway upper-floor views.
const Book := preload("res://scripts/book_ui.gd")
const GROUND_CAMERA_MIN := Vector3(-5.65, 0.22, -4.6)
const GROUND_CAMERA_MAX := Vector3(5.65, 3.86, 4.57)
var player: CharacterBody3D
var game: Node
var inside := false
var cutaway := false
var dialogue_open := false
var dialogue_name: Label
var dialogue_index := 0
var _voice_line_revision := 0
var elapsed := 0.0
var saved_mouse := Input.MOUSE_MODE_CAPTURED
var saved_camera_lock := false
var overlay: CanvasLayer
var dialogue_panel: PanelContainer
var dialogue_text: Label
var continue_button: Button
var lines: Array[String] = []
var choice_row: HBoxContainer
var warmth_blend := 0.0
var opening: Node
@onready var upper: Node3D = $UpperFloors
@onready var gift_display: Node3D = $UpperFloors/SecondFloor/KnightRoomFurnishings/SnowleafEquipmentRack/GiftPieces
@onready var elder: Node3D = $Kendeqi
@onready var supply_chest: Node3D = $Interior/SupplyChest
@onready var loft_rafters := (
	$InnCraft/DispatchLoft.find_children("ExposedPrincipalRafter*", "MeshInstance3D", false, false)
	+ $InnCraft/DispatchLoft.find_children("KingPost*", "MeshInstance3D", false, false)
)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("snow_dining_house")
	var ancestor: Node = get_parent()
	while ancestor != null:
		if ancestor.has_method("_spawn_furnace"):
			game = ancestor
			break
		ancestor = ancestor.get_parent()
	_build_ui()
	# Keep the character at its authored size inside the wider house.
	elder.global_basis = Basis.IDENTITY
	if RunState.snow_opening_seen:
		supply_chest.get_node("Lid").rotation_degrees.x = -105.0

func contains_point(point: Vector3) -> bool:
	var p := to_local(point)
	var in_bay := p.y > 4.0 and p.y < 7.10 and p.x > -4.56 and p.x < -2.65 and p.z >= 4.75 and p.z < 5.88
	return in_bay or (absf(p.x) < 5.72 and p.z > -4.7 and p.z < 4.85 and p.y > -0.4 and p.y < 12.45)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if not is_instance_valid(player):
		return
	if get_tree().paused:
		return
	elapsed += delta
	var rack_already_taken: bool = opening_active() and opening.stage in [opening.WEAPON_GUIDE, opening.WEAPON_GUIDE_TALK, opening.SUPPLY_CHEST]
	gift_display.visible = not rack_already_taken and (opening_active() or not RunState.has_gear("snowleaf"))
	inside = contains_point(player.global_position)
	if inside:
		player.set_meta("snow_shelter", self)
	elif player.has_meta("snow_shelter") and player.get_meta("snow_shelter") == self:
		player.remove_meta("snow_shelter")
	if game != null:
		game.shelter_active = inside
	cutaway = inside and to_local(player.global_position).y >= 4.0
	if game == null or not game.cinematic_entry:
		update_cutaway(cutaway)
	$Interior/RoomGlow.light_energy = 0.48 if inside else 0.3
	var warm_target := 1.0 if RunState.snow_dining_restored else 0.0
	warmth_blend = move_toward(warmth_blend, warm_target, delta * 0.8)
	$Interior/Hearth/FireLight.light_energy = lerpf(0.16, 1.65, warmth_blend) + sin(elapsed * 3.1) * 0.04
	$Interior/Hearth/CozyFlame.scale = Vector3.ONE * lerpf(0.25, 1.0, warmth_blend)
	$Interior/RoomGlow.light_energy = lerpf(0.24, 0.66, warmth_blend)
	if opening_active():
		$Kendeqi/Nameplate.hide()
		opening.tick()
		return
	$Kendeqi/Nameplate.visible = inside

func constrain_ground_camera(point: Vector3, focus: Vector3) -> Vector3:
	var local_focus := to_local(focus)
	if local_focus.y >= GROUND_CAMERA_MAX.y:
		return point
	return to_global(to_local(point).clamp(GROUND_CAMERA_MIN, GROUND_CAMERA_MAX))


func update_cutaway(enabled: bool) -> void:
	# Keep the second-floor window visible when the camera is inside the room.
	var camera := get_viewport().get_camera_3d()
	var view := to_local(camera.global_position) if camera != null else Vector3(0,0,20)
	var in_front := view.z > 4.95
	var in_loft := absf(view.x) < 5.7 and absf(view.z) < 4.65 and view.y > 8.4 and view.y < 12.15
	var front_cutaway := enabled and in_front
	$Roof.visible = not enabled or in_loft
	$LodgeProfile/Roofline.visible = not enabled or front_cutaway
	$LodgeProfile/GableInfill.visible = not enabled
	$LodgeProfile/SectionBacking.visible = front_cutaway
	# 只要切入室内剖面就收起门廊与木构外立面（含门廊山墙上的积雪），
	# 否则当镜头在屋子北侧时 front_cutaway 为假，它们会留在场景里穿进二楼卧室。
	$InnCraft/Entrance.visible = not enabled
	$InnCraft/HalfTimberedFacade.visible = not enabled
	$InnCraft/BayWindow/FrontGlazing.visible = not (enabled and view.z > 6.0)
	$InnCraft/BayWindow/RightPlasterSill.visible = not front_cutaway
	# 飘窗小顶上的积雪也属于室外装饰，切入室内后同样收起，避免从天花/窗边透进屋里。
	$InnCraft/BayWindow/EaveSnow.visible = not enabled
	$InnCraft/BayWindow/EaveSnow2.visible = not enabled
	$InnCraft/BayWindow/SmallSlateGable.visible = not enabled
	$UpperFloors/SecondFloor/FrontWall.visible = not front_cutaway
	$UpperFloors/ThirdFloor/FrontWall.visible = not front_cutaway
	for rafter: MeshInstance3D in loft_rafters:
		rafter.visible = not front_cutaway

func _busy() -> bool:
	return dialogue_open or (game != null and (game.finished or game.cinematic_entry or game.recipe_arrival_active or game.aftermath_active or game.hud.is_upgrade_open() or game.recipe_book.is_open()))

func can_talk() -> bool:
	return inside and is_instance_valid(player) and absf(player.global_position.y - elder.global_position.y) < 1.6 and Vector2(player.global_position.x - elder.global_position.x, player.global_position.z - elder.global_position.z).length() < 3.25

func _input(event: InputEvent) -> void:
	if game != null and is_instance_valid(game.kitchen):
		if game.kitchen.page != "":
			return
		if dialogue_open and event.is_action_pressed("pause"):
			game.kitchen.show_page("设置")
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.echo:
		return
	if dialogue_open:
		if is_instance_valid(choice_row):
			if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
				var focused := get_viewport().gui_get_focus_owner() as Button
				if focused == null or focused.get_parent() != choice_row:
					focused = choice_row.get_child(0) as Button
				get_viewport().set_input_as_handled()
				_answer(focused.text)
			return
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			advance_dialogue()
	elif opening_active():
		if not get_tree().paused and not _busy() and not game.map_open and event.is_action_pressed("interact"):
			if opening.interact():
				get_viewport().set_input_as_handled()
	elif is_instance_valid(opening) and not opening_active() and can_talk() and not get_tree().paused and not _busy() and not game.map_open and event.is_action_pressed("interact"):
		if opening.interact():
			get_viewport().set_input_as_handled()

func begin_opening(host: Node) -> void:
	opening = preload("res://scripts/snow_opening.gd").new()
	add_child(opening)
	player = host.player
	opening.setup(self, host)

func opening_active() -> bool:
	return is_instance_valid(opening) and opening.stage != 0

func _show_dialogue() -> void:
	if not opening_active() and not opening.ice_hint_pending:
		return
	dialogue_index = 0
	dialogue_open = true
	CharacterVoiceManager.begin_dialogue(self)
	elder.listening = true
	saved_mouse = Input.mouse_mode
	if game != null:
		game.shelter_dialogue_active = true
		saved_camera_lock = game.game_camera.cinematic_locked
		game.game_camera.cinematic_locked = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_line()

func advance_dialogue() -> void:
	if is_instance_valid(choice_row): return
	dialogue_index += 1
	if dialogue_index >= lines.size():
		close_dialogue()
		opening.next_after_dialogue()
	else:
		_update_line()

func _is_wake_dialogue() -> bool:
	return dialogue_open and opening_active() and opening.stage == opening.WAKE


func _update_line() -> void:
	dialogue_text.text = lines[dialogue_index]
	var speaker := String(opening.speaker_names[dialogue_index])
	var voice_id := ""
	if _is_wake_dialogue():
		if dialogue_index == 0:
			voice_id = "kendzi_wake"
		elif dialogue_index == 1:
			voice_id = "naiwa_wake"
	_voice_line_revision += 1
	var voice_revision := _voice_line_revision
	if dialogue_index == opening.choice_line:
		choice_row = HBoxContainer.new()
		choice_row.add_theme_constant_override("separation", 8)
		dialogue_panel.get_child(0).add_child(choice_row)
		dialogue_panel.show()
		dialogue_name.text="肯德齐"
		continue_button.hide()
		for answer in ["隐瞒","说实话"]:
			var option := Button.new()
			option.text=answer
			choice_row.add_child(option)
			option.pressed.connect(_answer.bind(answer))
		var confirm_hint := Book.label("F · 确认", 14, Color("e5ce9e"))
		confirm_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		confirm_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		choice_row.add_child(confirm_hint)
		choice_row.get_child(0).grab_focus()
		_play_visible_line_voice(voice_revision, speaker, voice_id)
		return
	if dialogue_index == opening.lull_line:
		opening.snow_lull = true
	if opening.wok_preview_line >= 0:
		opening.set_wok_lesson_preview(dialogue_index == opening.wok_preview_line)
	dialogue_name.text = opening.speaker_names[dialogue_index]
	continue_button.show()
	var action := "继续"
	if dialogue_index == lines.size() - 1:
		if _is_wake_dialogue():
			action = "起身"
		elif opening.stage in [opening.ROUTE, opening.AFTER]:
			action = "接过热汤"
	continue_button.text = "F · " + action
	dialogue_panel.show()
	_play_visible_line_voice(voice_revision, speaker, voice_id)


func _play_visible_line_voice(revision: int, speaker: String, voice_id: String) -> void:
	# Wait for the actual dialogue panel to be drawn, not merely assigned text.
	# Loading can block the renderer while the audio thread is already running.
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	if not is_inside_tree() or not dialogue_open or revision != _voice_line_revision:
		return
	if not dialogue_panel.is_visible_in_tree() or (game != null and (game.startup_initializing or game.cinematic_entry)):
		return
	CharacterVoiceManager.speak_line(self, speaker, voice_id)

func _answer(answer: String) -> void:
	choice_row.get_parent().remove_child(choice_row)
	choice_row.queue_free()
	choice_row = null
	lines.insert(dialogue_index+1,"其实我是个魔法厨师，我做饭的时候往锅里加了太多魔力。锅一响，就突然出现了裂隙，我就掉进来了。" if answer=="说实话" else "我也没看清。只记得眼前一亮，再睁眼就躺在这里了。")
	opening.speaker_names.insert(dialogue_index+1,"奶蛙")
	opening.choice_line = -1
	opening.lull_line += 1
	advance_dialogue()

func close_dialogue() -> void:
	if not dialogue_open:
		return
	if opening.wok_preview_line >= 0:
		opening.set_wok_lesson_preview(false)
	_voice_line_revision += 1
	CharacterVoiceManager.end_dialogue(self)
	dialogue_open = false
	elder.listening = false
	dialogue_panel.hide()
	if game != null:
		game.shelter_dialogue_active = false
		game.game_camera.cinematic_locked = saved_camera_lock
	get_tree().paused = false
	Input.mouse_mode = saved_mouse

func _exit_tree() -> void:
	CharacterVoiceManager.end_dialogue(self)
	if is_instance_valid(player) and player.has_meta("snow_shelter") and player.get_meta("snow_shelter") == self:
		player.remove_meta("snow_shelter")
	if dialogue_open:
		get_tree().paused = false

func _fit_dialogue() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	dialogue_panel.size = Vector2(minf(620.0, viewport_size.x * 0.76), 0.0)
	dialogue_panel.position = Vector2(
		(viewport_size.x - dialogue_panel.size.x) * 0.5,
		viewport_size.y - dialogue_panel.size.y - 30.0
	).round()


func _build_ui() -> void:
	overlay = CanvasLayer.new()
	overlay.name = "CookConversation"
	overlay.layer = 28
	add_child(overlay)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(root)

	var skin := Theme.new()
	skin.default_font_size = 14
	skin.set_color("font_color", "Button", Color("e5ce9e"))
	skin.set_color("font_hover_color", "Button", Color("fff1d5"))
	skin.set_color("font_pressed_color", "Button", Color("fff1d5"))
	skin.set_color("font_focus_color", "Button", Color("fff1d5"))
	var button_style := StyleBoxFlat.new()
	button_style.bg_color = Color("334b58")
	button_style.set_corner_radius_all(4)
	button_style.content_margin_left = 10
	button_style.content_margin_right = 10
	button_style.content_margin_top = 3
	button_style.content_margin_bottom = 3
	var button_hover := button_style.duplicate() as StyleBoxFlat
	button_hover.bg_color = Color("45616f")
	var button_focus := button_style.duplicate() as StyleBoxFlat
	button_focus.draw_center = false
	button_focus.set_border_width_all(1)
	button_focus.border_color = Color("d8bb84")
	skin.set_stylebox("normal", "Button", button_style)
	skin.set_stylebox("hover", "Button", button_hover)
	skin.set_stylebox("pressed", "Button", button_hover)
	skin.set_stylebox("focus", "Button", button_focus)
	root.theme = skin

	dialogue_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("172931ed")
	style.border_color = Color("a7c8d67a")
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 17
	style.content_margin_right = 17
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	style.shadow_color = Color("08151c48")
	style.shadow_size = 7
	style.shadow_offset = Vector2(0, 2)
	dialogue_panel.add_theme_stylebox_override("panel", style)
	root.add_child(dialogue_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	dialogue_panel.add_child(column)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 7)
	column.add_child(heading)
	heading.add_child(Book.label("❄", 14, Color("b6dae8")))
	dialogue_name = Book.label("", 16, Color("efd9a8"))
	heading.add_child(dialogue_name)

	dialogue_text = Book.paragraph("", 19, Color("f4f2e9"))
	dialogue_text.add_theme_constant_override("line_spacing", 3)
	column.add_child(dialogue_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(row)
	continue_button = Button.new()
	continue_button.focus_mode = Control.FOCUS_NONE
	continue_button.pressed.connect(advance_dialogue)
	row.add_child(continue_button)

	dialogue_panel.minimum_size_changed.connect(_fit_dialogue)
	root.resized.connect(_fit_dialogue)
	_fit_dialogue()
	dialogue_panel.hide()

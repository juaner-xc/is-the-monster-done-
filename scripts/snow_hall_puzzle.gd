extends Node3D
## 礼堂档案调查：半张货签、旧照片、运输索引与线路图。
const Book := preload("res://scripts/book_ui.gd")
const PHOTO_AT := Vector3(-7.4, 2.27, 0.30)
const RECORD_AT := Vector3(8.15, 2.27, 3.35)
const REACH := 2.8
var _game
var _link
var _photo: Node3D
var _records: Node3D
var _tag: MeshInstance3D
var _photo_prompt: Label3D
var _record_prompt: Label3D
var _modal: CanvasLayer
var _feedback: Label
var _choosing := false
var _matched := false
var _route_buttons: Array[Button] = []
var _close_button: Button
var _mouse_before := Input.MOUSE_MODE_CAPTURED

func setup(game, link, at: Vector3) -> void:
	_game = game
	_link = link
	position = at
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_photo()
	_build_records()

func _box(parent: Node3D, at: Vector3, dims: Vector3, color: String, angle := 0.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dims
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = 0.88
	part.mesh = mesh
	part.material_override = mat
	part.position = at
	part.rotation.y = angle
	parent.add_child(part)
	return part

func _label(parent: Node3D, at: Vector3, title: String) -> Label3D:
	var text := Label3D.new()
	text.text = title
	text.position = at
	text.font_size = 48
	text.pixel_size = 0.0075
	text.outline_size = 7
	text.modulate = Color("fff0cf")
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(text)
	text.hide()
	return text

func _build_photo() -> void:
	_photo = Node3D.new()
	_photo.name = "ArchivePortraitFrame"
	_photo.position = PHOTO_AT
	add_child(_photo)
	# 放在现有左侧冰桌上，不再新增落地柜与原有桌椅穿模。
	_box(_photo, Vector3(0,0.045,0), Vector3(1.58,0.09,0.55), "987750")
	_box(_photo, Vector3(0,0.82,-0.15), Vector3(1.48,1.6,0.11), "573d29")
	for x in [-0.68,0.68]:
		_box(_photo, Vector3(x,0.82,-0.07), Vector3(0.14,1.60,0.12), "a77d48")
	for y in [0.08,1.56]:
		_box(_photo, Vector3(0,y,-0.07), Vector3(1.42,0.14,0.12), "a77d48")
	var picture := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.23,1.34)
	picture.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/portraits/snow_hall_ancestor_photo.png")
	mat.roughness = 0.9
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	picture.material_override = mat
	picture.position = Vector3(0,0.82,0.001)
	_photo.add_child(picture)
	# 藏在相框底部的半截羊皮纸，略微露出。
	_tag = _box(_photo, Vector3(0.34,0.07,0.07), Vector3(0.38,0.16,0.018), "e4c990")
	_tag.rotation.z = -0.12
	_tag.visible = not RunState.has_item("snow_hall_half_tag")
	# 两道相交的弧形旧印记。
	for x in [-0.08,0.08]:
		var arc := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.095
		ring.outer_radius = 0.115
		ring.rings = 16
		ring.ring_segments = 6
		arc.mesh = ring
		var ink := StandardMaterial3D.new()
		ink.albedo_color = Color("6d3f29")
		arc.material_override = ink
		arc.position = Vector3(x,0.11,0.007)
		arc.rotation.x = PI * 0.5
		_photo.add_child(arc)
	_photo_prompt = _label(_photo, Vector3(0,1.85,0), "F · 查看旧照片")

func _build_records() -> void:
	_records = Node3D.new()
	_records.name = "ScatteredFreightRecords"
	_records.position = RECORD_AT
	add_child(_records)
	# 运输记录散落在现有右侧冰桌上，留出中央通道。
	for i in 5:
		var sheet := _box(_records, Vector3(-0.38+i*0.18,0.015+i*0.006,0.14*sin(i*1.7)), Vector3(0.38,0.025,0.42), "e8d5ab", 0.25*sin(i*2.0))
		for line in 4:
			_box(sheet, Vector3(0,0.017,-0.13+line*0.07), Vector3(0.26,0.007,0.013), "a99878")
	_box(_records, Vector3(0.28,0.06,-0.24), Vector3(0.43,0.08,0.26), "745034")
	_record_prompt = _label(_records, Vector3(0,0.85,0), "F · 翻看运输记录")

func _near(p: Vector3, node: Node3D) -> bool:
	return absf(p.y-node.global_position.y) < 2.4 and Vector2(p.x-node.global_position.x,p.z-node.global_position.z).length() < REACH

func _process(_delta: float) -> void:
	if not is_instance_valid(_game) or not is_instance_valid(_game.get("player")) or _photo_prompt == null: return
	var enabled: bool = RunState.magic_recipe_received \
		and not _game.is_snow_objective_obscured()
	var p: Vector3 = _game.player.global_position
	_photo_prompt.visible = enabled and _near(p,_photo)
	_record_prompt.visible = enabled and _near(p,_records)
	_photo_prompt.text = "F · 检查相框下沿" if not RunState.has_item("snow_hall_half_tag") else "F · 查看旧照片"

func task_target() -> Vector3:
	if not RunState.has_item("snow_hall_half_tag") or not RunState.has_item("_snow_puzzle_photo_seen"): return _photo.global_position + Vector3(2.1,-1.07,0)
	if not RunState.has_item("_snow_puzzle_records_seen"): return _records.global_position + Vector3(-2.75,-1.07,0)
	return _link.route_board_position() + Vector3(-2.7,-1.3,0)

func interact(p: Vector3) -> bool:
	if not RunState.magic_recipe_received: return false
	if _near(p,_photo):
		if not RunState.has_item("snow_hall_half_tag"):
			RunState.give_item("snow_hall_half_tag")
			_tag.hide()
			_open_card("获得半张货签", "相框下压着半张断裂的货签。边缘画着两道相交的弧线，编号只剩「…07」。翻看相框里的照片，也许能认出它的来处。")
		else:
			if not RunState.has_item("_snow_puzzle_photo_seen"):
				RunState.give_item("_snow_puzzle_photo_seen")
			_open_card("旧照片", "留影上，一位厨师站在一辆翻修过的运输车旁。车厢木板上刻着两道相交的弧线，与半张货签上的印记吻合。")
		RunState.save_progress()
		return true
	if _near(p,_records):
		if not RunState.has_item("_snow_puzzle_records_seen"):
			RunState.give_item("_snow_puzzle_records_seen")
			RunState.save_progress()
		_open_card("礼堂旧索引", "03　雪原补给线\n07　山口旧运输道\n11　镇外货棚\n\n旧索引只留下支线路标，通往山口的接驳段要从随车记录确认。")
		return true
	return false

func compare() -> void:
	if RunState.has_item("_snow_hall_route_matched"):
		open_journal()
		return
	if not RunState.has_item("snow_hall_half_tag") or not RunState.has_item("_snow_puzzle_photo_seen"):
		_open_card("旧运输路线图", "图上画着几条旧运输线。去检查礼堂的相框，把半张货签与照片对照一下。")
		return
	if not RunState.has_item("_snow_puzzle_records_seen"):
		_open_card("旧运输路线图", "图上只留着编号。看看旁边的旧索引，查出哪条线路经过山口。")
		return
	_open_card("比对运输线路", "相框内的半张货签留下「…07」。旧照片上的车厢与货签有同样的交弧印记。对照礼堂旧索引，选出这辆车走过的线路。", true)

func open_journal() -> void:
	var entries: PackedStringArray = []
	if RunState.has_item("snow_hall_half_tag"):
		entries.append("半张货签　相框下发现，留有「…07」与交弧印记。")
	if RunState.has_item("_snow_puzzle_photo_seen"):
		entries.append("旧照片　车厢刻着同样的交弧印记。")
	if RunState.has_item("_snow_puzzle_records_seen"):
		entries.append("礼堂旧索引　03 雪原补给 · 07 山口旧运输道 · 11 镇外货棚。")
	if RunState.has_snow_hall_route_clue():
		entries.append("第 07 线　旧索引里的「山口旧运输道」。沿线先经过雪埋货车，再到山口。")
	if RunState.has_item("snow_transport_manifest"):
		entries.append("随车货单　第 07 线，终点名称被涂去了。")
	if RunState.has_item("snow_transport_record"):
		entries.append("随车运输记录　山口有一条旧接驳道，沿它可以继续向前。")
	if RunState.has_item(RunState.FROST_RECIPE_FRAGMENT):
		entries.append("黄金食谱残页（雪原温泉）\n" + RunState.FROST_RECIPE_INSCRIPTION)
	var body := "查到的运输线索会记在这里。" if entries.is_empty() else "\n\n".join(entries)
	_open_card("雪原线索手记", body)

func _open_card(title: String, body: String, choose := false) -> void:
	if is_instance_valid(_modal): return
	_choosing = choose
	_matched = false
	_route_buttons.clear()
	_mouse_before = Input.mouse_mode
	_game.recipe_arrival_active = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_modal = CanvasLayer.new()
	_modal.layer = 107
	add_child(_modal)
	var shade := ColorRect.new()
	shade.color = Color(0.025,0.04,0.05,0.82)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640,0)
	panel.add_theme_stylebox_override("panel", Book.style(Color("293b3b"), Color("c9a568"),28))
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",16)
	panel.add_child(col)
	var head := Book.label(title,30,Book.GOLD)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	var info_col := col
	if choose:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",18)
		col.add_child(row)
		var map_preview: Control = load("res://scripts/snow_map_view.gd").new()
		map_preview.game = _game
		map_preview.board_display = true
		map_preview.custom_minimum_size = Vector2(410,435)
		row.add_child(map_preview)
		info_col = VBoxContainer.new()
		info_col.add_theme_constant_override("separation",10)
		row.add_child(info_col)
	var text := Book.paragraph(body,22,Book.CREAM)
	text.custom_minimum_size.x = 455 if choose else 570
	info_col.add_child(text)
	_feedback = Book.paragraph("",18,Color("eaa487"))
	info_col.add_child(_feedback)
	if choose:
		for code in ["03","07","11"]:
			var button := Book.button("比对第 " + code + " 线",false)
			button.pressed.connect(_select_route.bind(code))
			info_col.add_child(button)
			_route_buttons.append(button)
	var close := Book.button("暂时合上",false) if choose else Book.button("收起线索 · F / Enter")
	close.pressed.connect(_close_card)
	col.add_child(close)
	_close_button = close
	close.grab_focus()

func _select_route(code: String) -> void:
	if _matched: return
	if code != "07":
		_feedback.text = "这一条线路与半张货签的编号不符，请重新核对。"
		return
	_matched = true
	_choosing = false
	_feedback.add_theme_color_override("font_color",Color("ead3a0"))
	_feedback.text = "第 07 线就是旧索引里的「山口旧运输道」。图上的交弧标记对应那辆翻倒的货车，去看看车上是否还留着随车记录。"
	for button in _route_buttons: button.disabled = true
	_close_button.text = "记下第 07 线 · F / Enter"
	_close_button.grab_focus()

func _close_card() -> void:
	if not is_instance_valid(_modal): return
	var should_unlock := _matched
	_modal.queue_free()
	_modal = null
	_choosing = false
	_matched = false
	_game.recipe_arrival_active = false
	get_tree().paused = false
	Input.mouse_mode = _mouse_before
	if should_unlock and not RunState.has_item("_snow_hall_route_matched"):
		RunState.give_item("_snow_hall_route_matched")
		if RunState.save_progress() != OK:
			RunState.take_item("_snow_hall_route_matched")
			_game.hud.show_notice("线索未保存 · 再按 F 比对")
			return
		_game.refresh_snow_minimap()
		_game.hud.show_notice("已标出雪埋货车 · 按 M 查看地图 · 按 J 查看手记")

func _input(event: InputEvent) -> void:
	if not is_instance_valid(_modal) or event.is_echo(): return
	if event.is_action_pressed("ui_cancel") or (not _choosing and
			(event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or event.is_action_pressed("snow_journal"))):
		get_viewport().set_input_as_handled()
		_close_card()

func _exit_tree() -> void:
	if is_instance_valid(_modal):
		get_tree().paused = false

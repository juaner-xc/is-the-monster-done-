class_name Ch02Rift
extends Node3D
## 升降台后方那道岩缝（第二章真正的出口）。
##
## 流程（新流程文档「七、你打开裂隙」）：
##   1. 按 F 检查岩壁 → 在旧线尽头读到路线图与最后的手稿
##   2. 再按 F 穿过岩缝 → 淡出 → 进入第三章
## 旗标：ch02.rift_checked / ch02.rift_crossed

const LINES := preload("res://scripts/chapter2/ch02_lines.gd")
const DIALOGUE_SCRIPT := preload("res://scripts/chapter2/ch02_dialogue.gd")
const CHAPTER3_SCENE := "res://scenes/final_banquet_hall.tscn"
const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")

@export var interact_range := 2.6

var _crack: MeshInstance3D
var _glow: OmniLight3D
var _dialogue: CanvasLayer
var _crossing := false


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("ch02_rift")
	_build()
	Ch02State.flag_changed.connect(func(key: String, _value: Variant):
		if key == "ch02.boss_down": _update_rift())
	_update_rift()


func _update_rift() -> void:
	if not is_instance_valid(_crack):
		return
	var active := Ch02State.has("ch02.boss_down")
	_crack.scale.x = 5.0 if active else 1.0
	var mat := _crack.material_override as StandardMaterial3D
	mat.emission_energy_multiplier = 5.0 if active else 0.5
	_glow.light_energy = 5.0 if active else 0.35
	_glow.omni_range = 10.0 if active else 5.0

func _build() -> void:
	var rock := Ch02Materials.stone(Color("5c4a44"))
	rock.roughness = 0.98

	# 岩壁本体：一块宽 7 高 6 的板，裂隙就在它中间
	var wall := MeshInstance3D.new()
	wall.name = "RiftWall"
	var wall_mesh := BoxMesh.new()
	wall_mesh.size = Vector3(7.0, 6.0, 0.9)
	wall.mesh = wall_mesh
	wall.position = Vector3(0, 3.0, 0)
	wall.material_override = rock
	add_child(wall)

	var wall_body := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(7.0, 6.0, 0.9)
	wall_shape.shape = wall_box
	wall_body.position = Vector3(0, 3.0, 0)
	wall_body.add_child(wall_shape)
	add_child(wall_body)

	# 沿断面张开的魔力细缝。上下收尖，中段沿岩层错开。
	_crack = MeshInstance3D.new()
	_crack.name = "RiftCrack"
	var crack_mesh := SurfaceTool.new()
	crack_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fracture := [
		Vector3(0.035, 0.17, 0.005), Vector3(0.07, 0.45, 0.037),
		Vector3(-0.09, 0.74, 0.063), Vector3(-0.02, 1.08, 0.038),
		Vector3(0.11, 1.36, 0.053), Vector3(0.02, 1.61, 0.08),
		Vector3(-0.13, 1.98, 0.056), Vector3(-0.08, 2.21, 0.04),
		Vector3(0.03, 2.47, 0.024), Vector3(-0.03, 2.83, 0.005),
	]
	for i in fracture.size() - 1:
		var a: Vector3 = fracture[i]
		var b: Vector3 = fracture[i + 1]
		var left_a := Vector3(a.x - a.z, a.y, 0.467)
		var right_a := Vector3(a.x + a.z, a.y, 0.467)
		var left_b := Vector3(b.x - b.z, b.y, 0.467)
		var right_b := Vector3(b.x + b.z, b.y, 0.467)
		for vertex in [left_a, left_b, right_a, right_a, left_b, right_b]:
			crack_mesh.add_vertex(vertex)
	crack_mesh.generate_normals()
	_crack.mesh = crack_mesh.commit()
	var crack_mat := StandardMaterial3D.new()
	crack_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	crack_mat.albedo_color = Color(1.0, 0.86, 0.68)
	crack_mat.emission_enabled = true
	crack_mat.emission = Color(1.0, 0.82, 0.6)
	crack_mat.emission_energy_multiplier = 0.5
	_crack.material_override = crack_mat
	add_child(_crack)

	# 从缝里漏出来的暖光
	_glow = OmniLight3D.new()
	_glow.name = "RiftGlow"
	_glow.position = Vector3(0, 1.6, 0.9)
	_glow.light_color = Color(1.0, 0.85, 0.62)
	_glow.light_energy = 0.35
	_glow.omni_range = 5.0
	add_child(_glow)

	# 两道错落的擦痕沿轮距分布，旧线正对断面。
	var gear := preload("res://scripts/chapter2/ch02_return_line.gd")
	var rut_mat := Ch02Materials.floor_stone(Color("a19b8a"))
	var marks := Node3D.new()
	marks.name = "RiftRut"
	add_child(marks)
	for side in [-1.0, 1.0]:
		for i in 4:
			var mark := gear.box(marks, Vector3(0.055 + (i % 2) * 0.025, 0.008, 0.45),
				Vector3(side * 0.57 + i * 0.012, 0.099, 0.68 + i * 0.53), rut_mat)
			mark.rotation.y = side * (0.06 - i * 0.017)


func get_prompt() -> String:
	if not Ch02State.has("ch02.boss_down"):
		return "千席宴炉仍在吸收魔力"
	if not Ch02State.has("ch02.farewell_done"):
		return "先与陶陶告别"
	if not Ch02State.has("ch02.elevator_used") and not Ch02State.has("ch02.rift_checked"):
		return "先乘升降台"
	return "按 [F] 穿过魔力裂隙" if Ch02State.has("ch02.rift_checked") else "按 [F] 调查魔力裂隙"

func interact(_who: Node) -> void:
	if _crossing or Ch02State.has("ch02.rift_crossed"):
		return
	if not Ch02State.has("ch02.boss_down") or not Ch02State.has("ch02.farewell_done"):
		_announce("主炉停止后，与陶陶告别再出发。")
		return
	if not Ch02State.has("ch02.elevator_used") and not Ch02State.has("ch02.rift_checked"):
		_announce("先乘旁边的升降台。")
		return
	if is_instance_valid(_dialogue) and _dialogue.call("is_playing"):
		return
	if not Ch02State.has("ch02.rift_checked"):
		_check()
		return
	_cross()

func _check() -> void:
	if not bool(Ch02State.get_flag("ch02.boss_down", false)):
		_announce("千席宴炉还在这儿抽热。等它停下来，岩壁上的光才稳得住。")
		return
	var dialogue := _ensure_dialogue()
	if dialogue == null:
		return
	# 台词第二句就是「里面盖不严的锅盖响，磕了两下，在左边」——
	# 让声音先出来，玩家才信这堵墙后面真有人在做饭
	AUDIO.play_3d(self, "lid_knock", _crack.global_position, -6.0, 22.0)
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		player.set("movement_locked", true)
	dialogue.connect("finished", _on_checked, CONNECT_ONE_SHOT)
	dialogue.call("play", LINES.rift_check())


func _on_checked() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		player.set("movement_locked", false)
	if not RunState.has_item("ch02_rift_manuscript"):
		RunState.give_item("ch02_rift_manuscript")
	Ch02State.set_flag("ch02.rift_checked", true)
	RunState.save_progress()
	_announce("获得：末席路线图与手稿。再按一次 F 穿过裂隙。")
	var tween := create_tween()
	tween.tween_property(_glow, "light_energy", 1.5, 1.2)
	var mat := _crack.material_override as StandardMaterial3D
	if mat != null:
		mat.emission_energy_multiplier = 1.8


func _cross() -> void:
	_crossing = true
	add_to_group("ch02_transition_active")
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		player.set("movement_locked", true)
	var layer := CanvasLayer.new()
	layer.layer = 30
	get_tree().current_scene.add_child(layer)
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade)
	var dialogue := _ensure_dialogue()
	if dialogue != null:
		dialogue.call("play", LINES.rift_crossed())
		await dialogue.finished
		var tween := create_tween()
		tween.tween_property(fade, "color:a", 1.0, 1.2)
		await tween.finished
	else:
		var tween2 := create_tween()
		tween2.tween_property(fade, "color:a", 1.0, 1.2)
		await tween2.finished
	if ResourceLoader.exists(CHAPTER3_SCENE):
		await _show_chapter_card()
		if not RunState.completed_chapters.has("second"):
			RunState.completed_chapters.append("second")
		RunState.select_chapter("third")
		Ch02State.set_flag("ch02.rift_crossed", true)
		RunState.save_progress()
		get_tree().change_scene_to_file(CHAPTER3_SCENE)
	else:
		_announce("第三章的场景还没做好。")
		_crossing = false
		remove_from_group("ch02_transition_active")
		layer.queue_free()
		if player != null:
			player.set("movement_locked", false)


## 穿裂隙前先把「第二章 完」的卡放出来，和其他章节的收尾保持一致
func _show_chapter_card() -> void:
	var layer := CanvasLayer.new()
	layer.name = "RiftChapterCard"
	layer.layer = 31
	var scene := get_tree().current_scene
	if scene == null:
		return
	scene.add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -280.0
	panel.offset_right = 280.0
	panel.offset_top = -80.0
	panel.offset_bottom = 80.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.modulate.a = 0.0
	var card := StyleBoxFlat.new()
	card.bg_color = Color(0.08, 0.05, 0.03, 0.95)
	card.border_color = Color(0.95, 0.55, 0.20)
	card.set_border_width_all(2)
	card.set_corner_radius_all(18)
	panel.add_theme_stylebox_override("panel", card)
	root.add_child(panel)
	var label := Label.new()
	label.text = "第二章 · 火山工坊\n最后半格的炉火 · 完"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("color", Color(0.96, 0.94, 0.88))
	panel.add_child(label)
	var tween := create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.8)
	await get_tree().create_timer(2.8).timeout
	if is_instance_valid(layer):
		layer.queue_free()


func _ensure_dialogue() -> CanvasLayer:
	if _dialogue != null and is_instance_valid(_dialogue):
		return _dialogue
	_dialogue = DIALOGUE_SCRIPT.new()
	_dialogue.name = "RiftDialogue"
	add_child(_dialogue)
	return _dialogue


func _announce(text: String) -> void:
	var host := get_parent()
	while host != null:
		if host.has_method("_notice"):
			host.call("_notice", text)
			return
		host = host.get_parent()

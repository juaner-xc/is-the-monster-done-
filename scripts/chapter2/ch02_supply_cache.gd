class_name Ch02SupplyCache
extends Node3D
## 第二章的可探索补给容器：把食材和成品菜藏进「需要先做点什么」的箱柜里。
##
## 三种解锁方式对应三条战斗/探索线：
##   · guard_group 非空  → 清掉守卫才开（仓库配给柜，把战斗和配给故事接上）
##   · burn_to_open 为真 → 空锅爆炒火圈烤开（备用小灶陶坛，把战斗料理用于探索）
##   · required_flag 非空 → 故事旗标满足才开（运输站货运箱，先对上运输手记）
##
## 食材不是新生成的：调用方仍把原来的 CaveIngredient 节点交给本容器保管，
## 只是先藏起来，开箱后再放回原位置。这样食材总量、分布与各站的原设计都不变。

signal opened

const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")
const DIALOGUE := preload("res://scripts/chapter2/ch02_dialogue.gd")
const HEAT_GROUP := "ch02_terrain_heat_targets"

@export var cache_id := "ch02.cache"
@export var title := "补给箱"
@export_enum("crate", "cabinet", "jar") var visual_kind := "crate"
@export var interact_range := 2.5
## 开过一次就写这枚旗标；读档时直接按「已开」恢复
@export var opened_flag := ""
## 需要先拿到的剧情旗标（例如运输手记对照成功）
@export var required_flag := ""
## 需要先清空的敌人组（例如仓库守卫）
@export var guard_group := ""
## 需要用空锅的爆炒火圈烤开
@export var burn_to_open := false
@export var prompt_open := ""
@export var prompt_locked := ""
@export var fire_prompt := ""

var open_lines: Array = []
var locked_lines: Array = []
var reward_dishes: Dictionary = {}
var notice_text := ""

var _opened := false
var _items: Array[CaveIngredient] = []
var _root: Node3D
var _lid: Node3D
var _left_door: Node3D
var _right_door: Node3D
var _tag_label: Label3D
var _ring_mat: StandardMaterial3D


func _ready() -> void:
	_build_visual()
	if not opened_flag.is_empty() and Ch02State.has(opened_flag):
		_opened = true
		remove_from_group("interactable")
		_apply_open_visual(true)
		_reveal_items.call_deferred()
		return
	add_to_group("interactable")
	if burn_to_open:
		add_to_group(HEAT_GROUP)
	_conceal_items.call_deferred()


func get_prompt() -> String:
	if _opened or is_queued_for_deletion():
		return ""
	if guard_group != "" and _living_guards() > 0:
		return prompt_locked if prompt_locked != "" else "先清掉守卫"
	if burn_to_open:
		return fire_prompt if fire_prompt != "" else "空锅爆炒 · 烤开坛口"
	if required_flag != "" and not Ch02State.has(required_flag):
		return prompt_locked if prompt_locked != "" else "缺少线索"
	if prompt_open != "":
		return prompt_open
	return "按 [F] 打开 %s" % title


func interact(_who: Node) -> void:
	if _opened or is_queued_for_deletion():
		return
	if guard_group != "" and _living_guards() > 0:
		_speak_locked(locked_lines, "lid_knock")
		return
	if burn_to_open:
		_speak_locked(locked_lines, "lid_knock")
		return
	if required_flag != "" and not Ch02State.has(required_flag):
		_speak_locked(locked_lines, "paper_take")
		return
	_open()


## 玩家的空锅爆炒火圈扫到本节点时由 cave_player 调用
func receive_fire_ring() -> void:
	if not burn_to_open or _opened or is_queued_for_deletion():
		return
	remove_from_group(HEAT_GROUP)
	AUDIO.play_3d(self, "ice_crack", global_position + Vector3(0.0, 0.8, 0.0))
	_open()


## 把原站点的一只食材交给本容器保管。reveal_pos 用「容器父节点」的坐标，
## 开箱后食材会回到这个位置，原先的 12m 站点分布不变。
func add_ingredient(id: String, flag: String, reveal_pos: Vector3) -> void:
	var item := CaveIngredient.new()
	item.name = "Ingredient_%s" % id
	item.ingredient_id = id
	item.flag_key = flag
	item.drop_to_ground = false
	item.visible = false
	item.monitoring = false
	item.set_meta("reveal_pos", reveal_pos)
	add_child(item)
	_items.append(item)
	item.global_position = _world_of(reveal_pos)
	item.visible = false
	item.monitoring = false
	item.remove_from_group("interactable")
	if item.is_queued_for_deletion():
		_items.erase(item)
	_conceal_items.call_deferred()


# ------------------------------------------------------------------ 解锁判定
func _living_guards() -> int:
	if guard_group.is_empty() or not is_inside_tree():
		return 0
	var alive := 0
	for node in get_tree().get_nodes_in_group(guard_group):
		if node == null or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var hp_value: Variant = node.get("hp")
		if hp_value != null and float(hp_value) <= 0.0:
			continue
		alive += 1
	return alive


func _open() -> void:
	if _opened or is_queued_for_deletion():
		return
	_opened = true
	remove_from_group("interactable")
	remove_from_group(HEAT_GROUP)
	_apply_open_visual(false)

	if not opened_flag.is_empty():
		Ch02State.set_flag(opened_flag, true)
	for raw_id in reward_dishes.keys():
		var dish_id := String(raw_id)
		var count := int(reward_dishes[raw_id])
		if count > 0:
			RunState.cooking_inventory.add_dish(dish_id, count)
	RunState.save_progress()

	_reveal_items()
	AUDIO.play_3d(self, "clank", global_position + Vector3(0.0, 0.8, 0.0))
	opened.emit()
	_notice(notice_text)
	_speak(open_lines)


func _speak_locked(lines: Array, sfx: String) -> void:
	AUDIO.play_3d(self, sfx, global_position + Vector3(0.0, 0.9, 0.0))
	_speak(lines)


func _speak(lines: Array) -> void:
	if lines.is_empty():
		return
	var player := _player()
	if player == null:
		return
	player.set("movement_locked", true)
	var dialogue := DIALOGUE.new()
	dialogue.name = "SupplyCacheDialogue"
	add_child(dialogue)
	dialogue.connect("finished", func() -> void:
		if is_instance_valid(player):
			player.set("movement_locked", false)
		if is_instance_valid(dialogue):
			dialogue.queue_free()
	)
	dialogue.call("play", lines)


func _player() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("player")


func _notice(text: String) -> void:
	if text.is_empty():
		return
	var node := get_parent()
	while node != null:
		if node.has_method("_notice"):
			node.call("_notice", text)
			return
		node = node.get_parent()


# ------------------------------------------------------------------ 食材藏/放
func _world_of(local_pos: Vector3) -> Vector3:
	var parent := get_parent()
	if parent is Node3D:
		return (parent as Node3D).to_global(local_pos)
	return local_pos


func _conceal_items() -> void:
	if _opened or is_queued_for_deletion():
		return
	for item in _items:
		if not is_instance_valid(item) or item.is_queued_for_deletion():
			continue
		var reveal: Vector3 = item.get_meta("reveal_pos", Vector3.ZERO)
		item.global_position = _world_of(reveal)
		item.visible = false
		item.monitoring = false
		item.remove_from_group("interactable")


func _reveal_items() -> void:
	for item in _items:
		if not is_instance_valid(item) or item.is_queued_for_deletion():
			continue
		var reveal: Vector3 = item.get_meta("reveal_pos", Vector3.ZERO)
		item.global_position = _world_of(reveal)
		# 藏起来时关掉了自动落地，开箱后补一次射线落地，接上原来各站的台面高度
		item.call("_drop_to_ground")
		item.visible = true
		item.monitoring = true
		item.add_to_group("interactable")


# ------------------------------------------------------------------ 外观
func _build_visual() -> void:
	_root = Node3D.new()
	_root.name = "CacheVisual"
	add_child(_root)
	match visual_kind:
		"cabinet":
			_build_cabinet()
		"jar":
			_build_jar()
		_:
			_build_crate()
	_build_ring()
	_build_label()


func _build_crate() -> void:
	var body_mat := Ch02Materials.dark_wood(Color(0.34, 0.20, 0.10))
	var slat_mat := Ch02Materials.wood(Color(0.50, 0.32, 0.15))
	_mesh_box(_root, Vector3(0.86, 0.58, 0.66), Vector3(0.0, 0.29, 0.0), body_mat)
	for y in [0.12, 0.30, 0.48]:
		_mesh_box(_root, Vector3(0.90, 0.055, 0.03), Vector3(0.0, float(y), 0.335), slat_mat)
	for x in [-0.34, 0.34]:
		_mesh_box(_root, Vector3(0.055, 0.54, 0.03), Vector3(float(x), 0.30, 0.335), slat_mat)
	_mesh_box(_root, Vector3(0.07, 0.56, 0.70), Vector3(-0.40, 0.30, 0.0), Ch02Materials.iron(Color(0.22, 0.20, 0.17)))
	_mesh_box(_root, Vector3(0.07, 0.56, 0.70), Vector3(0.40, 0.30, 0.0), Ch02Materials.iron(Color(0.22, 0.20, 0.17)))

	_lid = Node3D.new()
	_lid.name = "LidPivot"
	_lid.position = Vector3(0.0, 0.60, -0.33)
	_root.add_child(_lid)
	_mesh_box(_lid, Vector3(0.92, 0.075, 0.70), Vector3(0.0, 0.035, 0.35), slat_mat)
	_mesh_box(_lid, Vector3(0.12, 0.05, 0.06), Vector3(0.0, 0.035, 0.70), Ch02Materials.brass())
	_mesh_box(_root, Vector3(0.10, 0.12, 0.05), Vector3(0.0, 0.54, 0.355), Ch02Materials.brass())


func _build_cabinet() -> void:
	var body_mat := Ch02Materials.dark_wood(Color(0.26, 0.16, 0.09))
	var door_mat := Ch02Materials.wood(Color(0.42, 0.27, 0.13))
	_mesh_box(_root, Vector3(0.96, 1.46, 0.50), Vector3(0.0, 0.77, 0.0), body_mat)
	_mesh_box(_root, Vector3(1.04, 0.10, 0.58), Vector3(0.0, 1.53, 0.0), body_mat)
	_mesh_box(_root, Vector3(1.04, 0.12, 0.58), Vector3(0.0, 0.06, 0.0), body_mat)
	_mesh_box(_root, Vector3(0.86, 0.10, 0.03), Vector3(0.0, 1.12, 0.265), Ch02Materials.brass())
	_mesh_box(_root, Vector3(0.86, 0.035, 0.03), Vector3(0.0, 0.44, 0.265), Ch02Materials.brass())

	_left_door = Node3D.new()
	_left_door.name = "LeftDoor"
	_left_door.position = Vector3(-0.46, 0.78, 0.27)
	_root.add_child(_left_door)
	_mesh_box(_left_door, Vector3(0.44, 1.26, 0.055), Vector3(0.22, 0.0, 0.0), door_mat)
	_mesh_box(_left_door, Vector3(0.05, 0.18, 0.035), Vector3(0.38, 0.0, 0.045), Ch02Materials.brass())

	_right_door = Node3D.new()
	_right_door.name = "RightDoor"
	_right_door.position = Vector3(0.46, 0.78, 0.27)
	_root.add_child(_right_door)
	_mesh_box(_right_door, Vector3(0.44, 1.26, 0.055), Vector3(-0.22, 0.0, 0.0), door_mat)
	_mesh_box(_right_door, Vector3(0.05, 0.18, 0.035), Vector3(-0.38, 0.0, 0.045), Ch02Materials.brass())


func _build_jar() -> void:
	var clay := _mat(Color(0.44, 0.24, 0.14), 0.86)
	var clay_dark := _mat(Color(0.30, 0.16, 0.09), 0.9)
	_mesh_cyl(_root, 0.24, 0.30, 0.62, Vector3(0.0, 0.31, 0.0), clay)
	_mesh_cyl(_root, 0.30, 0.27, 0.10, Vector3(0.0, 0.62, 0.0), clay_dark)
	_mesh_cyl(_root, 0.31, 0.31, 0.045, Vector3(0.0, 0.50, 0.0), Ch02Materials.brass())
	for i in 3:
		_mesh_box(_root, Vector3(0.035, 0.42, 0.02),
				Vector3(-0.12 + 0.12 * float(i), 0.32, 0.285), clay_dark)

	_lid = Node3D.new()
	_lid.name = "LidPivot"
	_lid.position = Vector3(0.0, 0.66, 0.0)
	_root.add_child(_lid)
	_mesh_cyl(_lid, 0.27, 0.31, 0.13, Vector3(0.0, 0.065, 0.0), clay_dark)
	_mesh_cyl(_lid, 0.09, 0.09, 0.06, Vector3(0.0, 0.16, 0.0), Ch02Materials.brass())
	_mesh_box(_lid, Vector3(0.16, 0.05, 0.05), Vector3(0.0, 0.18, 0.0), Ch02Materials.brass())


func _build_ring() -> void:
	var ring := MeshInstance3D.new()
	ring.name = "GroundGlow"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.58
	torus.outer_radius = 0.70
	torus.rings = 24
	torus.ring_segments = 8
	ring.mesh = torus
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(1.0, 0.66, 0.28, 0.50)
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(1.0, 0.55, 0.20)
	_ring_mat.emission_energy_multiplier = 0.8
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = _ring_mat
	ring.scale = Vector3(1.0, 0.05, 1.0)
	ring.position = Vector3(0.0, 0.025, 0.0)
	_root.add_child(ring)


func _build_label() -> void:
	_tag_label = Label3D.new()
	_tag_label.name = "CacheTag"
	_tag_label.text = title
	_tag_label.font_size = 34
	_tag_label.pixel_size = 0.0046
	_tag_label.modulate = Color(1.0, 0.90, 0.70)
	_tag_label.outline_size = 9
	_tag_label.outline_modulate = Color(0.10, 0.06, 0.03, 0.95)
	_tag_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag_label.position = Vector3(0.0, 1.30 if visual_kind != "cabinet" else 1.86, 0.0)
	_root.add_child(_tag_label)


func _apply_open_visual(instant: bool) -> void:
	if _tag_label != null:
		_tag_label.text = "%s · 已开" % title
	if _ring_mat != null:
		_ring_mat.albedo_color = Color(1.0, 0.80, 0.48, 0.16)
		_ring_mat.emission_energy_multiplier = 0.18

	if _lid != null:
		var lid_rot := _lid.rotation
		var lid_pos := _lid.position
		if visual_kind == "jar":
			lid_rot += Vector3(0.16, 0.0, 0.92)
			lid_pos += Vector3(0.0, 0.34, 0.0)
		else:
			lid_rot += Vector3(-1.95, 0.0, 0.0)
		if instant:
			_lid.rotation = lid_rot
			_lid.position = lid_pos
		else:
			var tween := create_tween()
			tween.set_parallel(true)
			tween.tween_property(_lid, "rotation", lid_rot, 0.45)
			tween.tween_property(_lid, "position", lid_pos, 0.45)
	if _left_door != null and _right_door != null:
		var left_rot := _left_door.rotation + Vector3(0.0, -1.55, 0.0)
		var right_rot := _right_door.rotation + Vector3(0.0, 1.55, 0.0)
		if instant:
			_left_door.rotation = left_rot
			_right_door.rotation = right_rot
		else:
			var tween := create_tween()
			tween.set_parallel(true)
			tween.tween_property(_left_door, "rotation", left_rot, 0.55)
			tween.tween_property(_right_door, "rotation", right_rot, 0.55)


func _mat(color: Color, roughness := 0.7) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat


func _mesh_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	parent.add_child(instance)
	return instance


func _mesh_cyl(parent: Node3D, top_radius: float, bottom_radius: float, height: float,
		pos: Vector3, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 20
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	parent.add_child(instance)
	return instance

extends Node3D

const Syrup := preload("res://scripts/cooking_syrup.gd")
const REACH := 2.5
var _hero: Node3D
var _flag := ""
var _note := ""
var _notice: Callable
var _available: Callable
var _prompt := Label3D.new()


func setup(hero: Node3D, flag: String, note: String, notice: Callable, available: Callable) -> void:
	_hero = hero
	_flag = flag
	_note = note
	_notice = notice
	_available = available
	_jar(0.09, 0.25, 0.22, 0.27, Color("ba6d26"), 0.32)
	_jar(0.235, 0.048, 0.156, 0.164, Color("584232"), 0.0)
	_jar(0.115, 0.052, 0.251, 0.255, Color("dfba78"), 0.0)
	_prompt.text = "F  查看糖罐"
	_prompt.font_size = 32
	_prompt.pixel_size = 0.006
	_prompt.outline_size = 6
	_prompt.modulate = Color("f0d6a2")
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.position.y = 0.85
	_prompt.hide()
	add_child(_prompt)


func _jar(height: float, thickness: float, top: float, bottom: float, color: Color, glow: float) -> void:
	var jar := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.height = thickness
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.radial_segments = 20
	jar.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.36
	material.emission_enabled = glow > 0.0
	material.emission = color
	material.emission_energy_multiplier = glow
	jar.material_override = material
	jar.position.y = height
	add_child(jar)


func _within_reach() -> bool:
	return is_instance_valid(_hero) and _available.call() and global_position.distance_to(_hero.global_position) < REACH


func _process(_delta: float) -> void:
	_prompt.visible = _within_reach() and (not RunState.has_item(_flag) or RunState.cooking_inventory.dish_count(Syrup.SYRUP_DISH) == 0)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_echo() and event.is_action_pressed("interact") and try_collect():
		get_viewport().set_input_as_handled()


func try_collect() -> bool:
	if not _within_reach() or (RunState.has_item(_flag) and RunState.cooking_inventory.dish_count(Syrup.SYRUP_DISH) > 0):
		return false
	_collect()
	return true


func _collect() -> void:
	var inventory := RunState.cooking_inventory
	var first := not RunState.has_item(_flag)
	RunState.give_item(_flag)
	inventory.add_dish(Syrup.SYRUP_DISH, 3)
	if first:
		inventory.add_dish("ice_shot", maxi(0, 3 - inventory.dish_count("ice_shot")))
		inventory.add_dish("fire_ring", maxi(0, 2 - inventory.dish_count("fire_ring")))
	RunState.save_progress()
	_notice.call(_note if first else "机关糖浆已补充 ×3")

extends RigidBody3D
## 可被不同热源解冻的通用物件。
## 温泉、熔岩池、蒸汽管道只需要在物件进入/离开时调用 set_in_hot_spring()。

signal thaw_completed(object: ThawableObject)

@export_range(1.0, 120.0, 0.5) var thaw_time: float = 12.0
@export var thaw_result: String = "golden_recipe_frost_fragment"
@export var result_display_name: String = "黄金食谱残页"
@export_multiline var clue_text: String = ""

var thaw_progress: float = 0.0 # 0.0～1.0
var is_in_hot_spring: bool = false
var is_thawed: bool = false
var is_carried: bool = false
var is_collected: bool = false

var _carried_by: Node3D
var _ice_material: ShaderMaterial
var _ice_visual: Node3D
var _relic_visual: Node3D
var _progress_label: Label3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	gravity_scale = 0.0
	freeze = true
	collision_layer = 1
	collision_mask = 1

	_ice_visual = get_node_or_null("IceVisual") as Node3D
	_relic_visual = get_node_or_null("RelicVisual") as Node3D
	if _relic_visual == null:
		_relic_visual = Node3D.new()
		_relic_visual.name = "RelicVisual"
		add_child(_relic_visual)
	_build_relic_visual()
	_relic_visual.hide()

	if _ice_visual != null:
		_ice_material = ShaderMaterial.new()
		_ice_material.shader = preload("res://assets/shaders/ice_freeze_shell.gdshader")
		_ice_material.set_shader_parameter("melt", 0.0)
		var meshes := _ice_visual.find_children("*", "MeshInstance3D", true, false)
		for mesh_node in meshes:
			(mesh_node as MeshInstance3D).material_override = _ice_material

	_progress_label = Label3D.new()
	_progress_label.name = "ThawProgressLabel"
	_progress_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_progress_label.font_size = 30
	_progress_label.outline_size = 7
	_progress_label.pixel_size = 0.006
	_progress_label.modulate = Color("fff3d6")
	_progress_label.outline_modulate = Color("263844")
	_progress_label.position = Vector3(0.0, 1.75, 0.0)
	_progress_label.hide()
	add_child(_progress_label)

	# 同一线索已经被收集时，不重复生成。
	if RunState.has_item(thaw_result):
		queue_free()


func _physics_process(delta: float) -> void:
	if not is_carried:
		return
	if not is_instance_valid(_carried_by):
		is_carried = false
		collision_layer = 1
		collision_mask = 1
		return

	var forward := -_carried_by.global_basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.001:
		forward = Vector3.FORWARD
	forward = forward.normalized()
	var target := _carried_by.global_position + forward * 1.25 + Vector3.UP * 0.95
	global_position = global_position.lerp(target, 1.0 - exp(-12.0 * delta))
	global_rotation.y = lerp_angle(global_rotation.y, _carried_by.global_rotation.y, 1.0 - exp(-10.0 * delta))


func _process(delta: float) -> void:
	if is_in_hot_spring and not is_thawed and not is_collected:
		thaw_progress = minf(1.0, thaw_progress + delta / maxf(thaw_time, 0.1))
		if _ice_material != null:
			_ice_material.set_shader_parameter("melt", thaw_progress)
		if _progress_label != null:
			_progress_label.text = "解冻中  %d%%" % roundi(thaw_progress * 100.0)
			_progress_label.show()
		if thaw_progress >= 1.0:
			_finish_thaw()
	elif _progress_label != null and not is_thawed:
		_progress_label.hide()


func pick_up(carrier: Node3D) -> bool:
	if is_thawed or is_collected or is_carried or not is_instance_valid(carrier):
		return false
	_carried_by = carrier
	is_carried = true
	is_in_hot_spring = false
	freeze = true
	collision_layer = 0
	collision_mask = 0
	return true


func drop_at(world_position: Vector3) -> void:
	_carried_by = null
	is_carried = false
	freeze = true
	collision_layer = 1
	collision_mask = 1
	global_position = world_position


func set_in_hot_spring(active: bool) -> void:
	if is_thawed or is_collected or is_carried:
		is_in_hot_spring = false
		return
	is_in_hot_spring = active


func _finish_thaw() -> void:
	if is_thawed:
		return
	is_thawed = true
	is_in_hot_spring = false
	if _ice_visual != null:
		_ice_visual.hide()
	if _relic_visual != null:
		_relic_visual.show()
	if _progress_label != null:
		_progress_label.text = "发现旧时代遗物  ·  按 F 查看"
		_progress_label.show()
	collision_layer = 0
	collision_mask = 0
	_emit_steam_burst()
	thaw_completed.emit(self)


func collect_result() -> bool:
	if not is_thawed or is_collected or thaw_result.is_empty():
		return false
	var already_had_item := RunState.has_item(thaw_result)
	var already_had_relic := RunState.relics.has(result_display_name)
	if not already_had_item:
		RunState.give_item(thaw_result)
	if not already_had_relic:
		RunState.relics.append(result_display_name)
	var error := RunState.save_progress()
	if error != OK:
		if not already_had_item:
			RunState.take_item(thaw_result)
		if not already_had_relic:
			RunState.relics.erase(result_display_name)
		return false
	is_collected = true
	return true


func _build_relic_visual() -> void:
	# 先用项目内置几何体做可运行占位，后续可直接替换成正式提灯/卷轴 GLB。
	var parchment_material := StandardMaterial3D.new()
	parchment_material.albedo_color = Color("d9c28e")
	parchment_material.roughness = 0.92

	var paper_mesh := BoxMesh.new()
	paper_mesh.size = Vector3(0.72, 0.43, 0.055)
	var paper := MeshInstance3D.new()
	paper.name = "GoldenRecipeFragment"
	paper.mesh = paper_mesh
	paper.material_override = parchment_material
	paper.position = Vector3(0.0, 0.05, 0.0)
	paper.rotation.z = -0.12
	_relic_visual.add_child(paper)

	var rod_material := StandardMaterial3D.new()
	rod_material.albedo_color = Color("a87537")
	rod_material.metallic = 0.62
	rod_material.roughness = 0.3
	var rod_mesh := CylinderMesh.new()
	rod_mesh.top_radius = 0.035
	rod_mesh.bottom_radius = 0.035
	rod_mesh.height = 0.5
	rod_mesh.radial_segments = 10
	for side in [-1.0, 1.0]:
		var rod := MeshInstance3D.new()
		rod.mesh = rod_mesh
		rod.material_override = rod_material
		rod.position = Vector3(side * 0.37, 0.05, 0.0)
		rod.rotation.z = PI * 0.5
		_relic_visual.add_child(rod)

	var crystal_material := StandardMaterial3D.new()
	crystal_material.albedo_color = Color("f6d77d")
	crystal_material.emission_enabled = true
	crystal_material.emission = Color("f2b94b") * 1.8
	crystal_material.metallic = 0.35
	crystal_material.roughness = 0.18
	var crystal_mesh := SphereMesh.new()
	crystal_mesh.radius = 0.105
	crystal_mesh.height = 0.21
	crystal_mesh.radial_segments = 12
	crystal_mesh.rings = 6
	var crystal := MeshInstance3D.new()
	crystal.mesh = crystal_mesh
	crystal.material_override = crystal_material
	crystal.position = Vector3(0.0, 0.12, -0.09)
	_relic_visual.add_child(crystal)

	var title := Label3D.new()
	title.text = "黄金食谱"
	title.font_size = 28
	title.outline_size = 5
	title.modulate = Color("fff0c3")
	title.outline_modulate = Color("49351e")
	title.position = Vector3(0.0, 0.38, -0.11)
	_relic_visual.add_child(title)


func _emit_steam_burst() -> void:
	var particles := GPUParticles3D.new()
	particles.name = "ThawSteamBurst"
	particles.amount = 28
	particles.lifetime = 0.9
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.emitting = false

	var process_material := ParticleProcessMaterial.new()
	process_material.direction = Vector3.UP
	process_material.spread = 34.0
	process_material.initial_velocity_min = 0.55
	process_material.initial_velocity_max = 1.8
	process_material.gravity = Vector3(0.0, -0.25, 0.0)
	process_material.scale_min = 0.55
	process_material.scale_max = 1.15
	particles.process_material = process_material

	var droplet_material := StandardMaterial3D.new()
	droplet_material.albedo_color = Color(0.82, 0.96, 1.0, 0.72)
	droplet_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	droplet_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var droplet_mesh := SphereMesh.new()
	droplet_mesh.radius = 0.035
	droplet_mesh.height = 0.07
	droplet_mesh.material = droplet_material
	particles.draw_pass_1 = droplet_mesh
	add_child(particles)
	particles.emitting = true
	_cleanup_particles.call_deferred(particles)


func _cleanup_particles(particles: GPUParticles3D) -> void:
	await get_tree().create_timer(1.6).timeout
	if is_instance_valid(particles):
		particles.queue_free()

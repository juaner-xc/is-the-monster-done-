extends Node3D
## 雪松独立预览（tools 下，不进主场景）：浅色背景 + 自动取景相机 + 灯光。

var _camera: Camera3D


func _ready() -> void:
	_setup_world()
	_setup_camera()
	_setup_lights()
	_setup_ground()
	await get_tree().process_frame
	_frame_tree()


func _setup_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.94, 0.95, 0.96)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.82, 0.84)
	env.ambient_light_energy = 0.85
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "PreviewCamera"
	_camera.fov = 46.0
	_camera.far = 200.0
	_camera.current = true
	add_child(_camera)
	_camera.look_at_from_position(Vector3(7.0, 6.0, 9.0), Vector3(0.0, 3.8, 0.0), Vector3.UP)


func _setup_lights() -> void:
	var key := DirectionalLight3D.new()
	key.name = "KeyLight"
	key.rotation_degrees = Vector3(-42, -35, 0)
	key.light_energy = 1.25
	key.light_color = Color(1.0, 0.97, 0.92)
	add_child(key)

	var fill := DirectionalLight3D.new()
	fill.name = "FillLight"
	fill.rotation_degrees = Vector3(-18, 145, 0)
	fill.light_energy = 0.55
	fill.light_color = Color(0.80, 0.88, 0.96)
	add_child(fill)


func _setup_ground() -> void:
	var ground := MeshInstance3D.new()
	ground.name = "LightGround"
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	ground.mesh = plane
	ground.position.y = -0.015
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.91, 0.92, 0.93)
	mat.roughness = 1.0
	ground.material_override = mat
	add_child(ground)


func _frame_tree() -> void:
	var tree := get_node_or_null("Tree")
	if tree == null or _camera == null:
		return
	var aabb := AABB()
	var found := false
	for node in tree.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var box: AABB = mesh_instance.global_transform * mesh_instance.mesh.get_aabb()
		if not found:
			aabb = box
			found = true
		else:
			aabb = aabb.merge(box)
	if not found:
		return
	var center: Vector3 = aabb.get_center()
	var viewport: Vector2 = get_viewport().size
	var aspect: float = viewport.x / maxf(viewport.y, 1.0)
	var v_tan: float = tan(deg_to_rad(_camera.fov * 0.5))
	var h_tan: float = v_tan * aspect
	var fit_h: float = (aabb.size.x * 0.5) / h_tan
	var fit_v: float = (aabb.size.y * 0.5) / v_tan
	var distance: float = (maxf(fit_h, fit_v) + aabb.size.z * 0.25) * 1.12
	var offset: Vector3 = Vector3(0.95, 0.30, 1.0).normalized() * distance
	_camera.look_at_from_position(
		center + offset,
		center + Vector3(0.0, -0.05 * aabb.size.y, 0.0),
		Vector3.UP
	)

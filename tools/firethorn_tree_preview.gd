extends Node3D
## 火棘树独立预览（tools 下，不进主场景）：深色背景 + 自动取景相机 + 灯光。

var _camera: Camera3D


func _ready() -> void:
	_setup_world()
	_setup_camera()
	_setup_lights()
	await get_tree().process_frame
	_frame_tree()


func _setup_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.046, 0.055)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.40, 0.45, 0.48)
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
	_camera.look_at_from_position(Vector3(6.0, 5.0, 9.0), Vector3(0.0, 2.0, 0.0), Vector3.UP)


func _setup_lights() -> void:
	var key := DirectionalLight3D.new()
	key.name = "KeyLight"
	key.rotation_degrees = Vector3(-42, -35, 0)
	key.light_energy = 1.45
	key.light_color = Color(1.0, 0.94, 0.86)
	add_child(key)

	var fill := DirectionalLight3D.new()
	fill.name = "FillLight"
	fill.rotation_degrees = Vector3(-18, 145, 0)
	fill.light_energy = 0.55
	fill.light_color = Color(0.68, 0.78, 0.95)
	add_child(fill)

	var rim := DirectionalLight3D.new()
	rim.name = "RimLight"
	rim.rotation_degrees = Vector3(-64, 105, 0)
	rim.light_energy = 0.35
	rim.light_color = Color(1.0, 0.58, 0.42)
	add_child(rim)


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
	var distance: float = (maxf(fit_h, fit_v) + aabb.size.z * 0.25) * 1.08
	var offset: Vector3 = Vector3(1.0, 0.38, 0.85).normalized() * distance
	_camera.look_at_from_position(
		center + offset,
		center + Vector3(0.0, -0.06 * aabb.size.y, 0.0),
		Vector3.UP
	)

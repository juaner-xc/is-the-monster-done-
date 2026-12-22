extends Node3D
## 南天竺独立预览（tools 下，不进主场景）：深色背景 + 相机 + 灯光 + 地面。

func _ready() -> void:
	_setup_world()
	_setup_camera()
	_setup_lights()
	_setup_ground()


func _setup_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.08, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.55, 0.58)
	env.ambient_light_energy = 0.75
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func _setup_camera() -> void:
	var cam := Camera3D.new()
	cam.look_at_from_position(Vector3(0.0, 1.80, 4.90), Vector3(0.0, 1.42, 0.0), Vector3.UP)
	cam.fov = 45.0
	cam.current = true
	add_child(cam)


func _setup_lights() -> void:
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, -32, 0)
	key.light_energy = 1.10
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_energy = 0.45
	add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 205, 0)
	rim.light_color = Color(1.0, 0.78, 0.60)
	rim.light_energy = 0.30
	add_child(rim)


func _setup_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	ground.mesh = plane
	ground.position.y = -0.02
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.09, 0.10)
	mat.roughness = 0.95
	ground.material_override = mat

extends Node3D
## 冬青树独立预览（tools 下，不进主场景）：白底 + 相机 + 灯光。

func _ready() -> void:
	_setup_world()
	_setup_camera()
	_setup_lights()
	_setup_ground()


func _setup_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.96, 0.96, 0.96)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.79, 0.80)
	env.ambient_light_energy = 0.7
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func _setup_camera() -> void:
	var cam := Camera3D.new()
	cam.look_at_from_position(Vector3(0.0, 5.0, 15.0), Vector3(0.0, 5.0, 0.0), Vector3.UP)
	cam.fov = 50.0
	cam.current = true
	add_child(cam)


func _setup_lights() -> void:
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, -32, 0)
	key.light_energy = 1.15
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_energy = 0.45
	add_child(fill)


func _setup_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(16, 16)
	ground.mesh = plane
	ground.position.y = -0.02
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.96, 0.96)
	mat.roughness = 0.95
	ground.material_override = mat
	add_child(ground)

extends Node3D
## 梅树独立预览（tools 下，不进正式流程）：相机 + 灯光 + 地面。

func _ready() -> void:
	_setup_world()
	_setup_camera()
	_setup_lights()
	_setup_ground()


func _setup_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.93, 0.94, 0.96)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.76, 0.80)
	env.ambient_light_energy = 0.65
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func _setup_camera() -> void:
	var cam := Camera3D.new()
	cam.look_at_from_position(Vector3(0.0, 2.3, 8.6), Vector3(0.0, 2.0, 0.0), Vector3.UP)
	cam.fov = 50.0
	cam.current = true
	add_child(cam)


func _setup_lights() -> void:
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, -32, 0)
	key.light_energy = 1.2
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_energy = 0.5
	add_child(fill)


func _setup_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(24, 24)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.86, 0.86)
	mat.roughness = 0.95
	ground.material_override = mat
	add_child(ground)

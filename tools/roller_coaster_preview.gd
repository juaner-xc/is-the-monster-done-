extends Node3D

func _ready() -> void:
	var coaster: Node = (load("res://scenes/roller_coaster/roller_coaster_scene.tscn") as PackedScene).instantiate()
	add_child(coaster)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(110.0, 110.0)
	ground.mesh = plane
	ground.position.y = -0.03
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.78, 0.84, 0.88)
	ground_mat.roughness = 0.95
	ground.material_override = ground_mat
	add_child(ground)

	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.68, 0.76, 0.84)
	env.ambient_light_color = Color(0.72, 0.79, 0.86)
	env.ambient_light_energy = 0.45
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -38.0, 0.0)
	sun.light_energy = 1.35
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20.0, 145.0, 0.0)
	fill.light_color = Color(0.72, 0.82, 1.0)
	fill.light_energy = 0.45
	add_child(fill)

	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(42.0, 25.0, 50.0), Vector3(0.0, 5.0, -4.0), Vector3.UP)
	cam.fov = 45.0

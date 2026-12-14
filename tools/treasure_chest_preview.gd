extends Node3D

func _ready() -> void:
	var chest: Node = (load("res://assets/models/treasure_chest/treasure_chest_model.tscn") as PackedScene).instantiate()
	add_child(chest)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30.0, 30.0)
	ground.mesh = plane
	ground.position.y = -0.02
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.30, 0.33, 0.38)
	ground_mat.roughness = 0.9
	ground.material_override = ground_mat
	add_child(ground)

	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.25, 0.27, 0.31)
	env.ambient_light_color = Color(0.68, 0.72, 0.80)
	env.ambient_light_energy = 0.75
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	sun.light_energy = 1.8
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20.0, 145.0, 0.0)
	fill.light_color = Color(0.75, 0.85, 1.0)
	fill.light_energy = 0.6
	add_child(fill)

	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(7.5, 4.4, 9.5), Vector3(-0.3, 2.0, 0.15), Vector3.UP)
	cam.fov = 42.0

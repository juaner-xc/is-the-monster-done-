extends Node3D

func _ready() -> void:
	var tree: Node = (load("res://assets/models/rime_tree/rime_tree_model.tscn") as PackedScene).instantiate()
	add_child(tree)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40.0, 40.0)
	ground.mesh = plane
	ground.position.y = -0.02
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.86, 0.91, 0.95)
	ground_mat.roughness = 0.95
	ground.material_override = ground_mat
	add_child(ground)

	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.25, 0.47, 0.76)
	env.ambient_light_color = Color(0.90, 0.94, 1.0)
	env.ambient_light_energy = 0.55
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	sun.light_energy = 1.5
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18.0, 145.0, 0.0)
	fill.light_color = Color(0.92, 0.96, 1.0)
	fill.light_energy = 0.55
	add_child(fill)

	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(13.0, 6.5, 18.0), Vector3(0.0, 3.6, 0.0), Vector3.UP)
	cam.fov = 50.0

extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var detail = load("res://scripts/megakit_winter_ground_detail.gd").new()
	world.add_child(detail)
	for i in detail.MODELS.size():
		var model: Array = detail.MODELS[i]
		var scene := (load(detail.ASSET_DIR + model[0] + ".gltf") as PackedScene).instantiate()
		var mesh_node: MeshInstance3D
		if scene is MeshInstance3D:
			mesh_node = scene
		else:
			mesh_node = scene.find_children("*", "MeshInstance3D", true, false)[0]
		var mesh := mesh_node.mesh
		detail._meshes.append(mesh)
		scene.free()
		var b := mesh.get_aabb()
		var size := 0.95 if i < 4 else 0.35
		var factor := size / b.size.y
		var basis := Basis(Vector3.UP, 0.4).scaled(Vector3.ONE * factor)
		var p := Vector3(float(i % 4) * 2.6 - 3.9, 0, float(i / 4) * 2.4)
		detail._batches.append([Transform3D(basis, p - basis * Vector3(b.get_center().x,b.position.y,b.get_center().z))])
		detail._make_batch(i)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40,40)
	ground.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#cbdce9")
	ground.material_override = material
	world.add_child(ground)
	ground.position.y = -0.04
	var light := DirectionalLight3D.new()
	world.add_child(light)
	light.rotation_degrees = Vector3(-55,-25,0)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#a9c8df")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#d0e5ff")
	env.environment.ambient_light_energy = 0.7
	world.add_child(env)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.position = Vector3(0,6,9)
	camera.look_at(Vector3(0,0.45,0.8))
	camera.fov = 53
	camera.current = true
	for i in 8:
		await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tools/megakit_winter_preview.png")
	print("MEGAKIT_RENDER_DONE")
	quit()

extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var world=Node3D.new()
	root.add_child(world)
	var upgrade=load("res://scripts/winter_forest_upgrade.gd").new()
	world.add_child(upgrade)
	var ground=MeshInstance3D.new()
	ground.mesh=PlaneMesh.new()
	ground.mesh.size=Vector2(35,35)
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color("#dbeaf8")
	ground.material_override=mat
	world.add_child(ground)
	for i in 6:
		upgrade._meshes.append(upgrade.WINTER_MODELS[i])
		var visual=upgrade._make_visual(i,4.4+float(i)*0.3 if i<4 else 0.9,2.6 if i<4 else 1.8)
		world.add_child(visual)
		visual.position.x=float(i)*3.0-7.5
		print("MODEL ",i," surfaces=",visual.mesh.get_surface_count()," bounds=",visual.mesh.get_aabb())
	var light=DirectionalLight3D.new()
	world.add_child(light)
	light.rotation_degrees=Vector3(-50,-30,0)
	light.shadow_enabled=true
	var env=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#adcbe0")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("#c4e0ff")
	env.environment.ambient_light_energy=0.65
	world.add_child(env)
	var cam=Camera3D.new()
	world.add_child(cam)
	cam.position=Vector3(0,6.8,22)
	cam.look_at(Vector3(0,2.4,0))
	cam.fov=42
	cam.current=true
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://backups/ch01_forest_pack_20261218/forest_preview.png")
	quit()
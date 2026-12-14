extends SceneTree
func _initialize() -> void:
	call_deferred("_verify")
func _verify() -> void:
	var center := Vector3(-9.78, 0, 92.43)
	var basis := Basis(Vector3.UP, deg_to_rad(-71.0))
	var bonfire := Vector3(13.5, 0, 56)
	var town := load("res://scenes/town_level.tscn").instantiate() as Node3D
	town.position = center
	root.add_child(town)
	var walk: Array[Vector3] = [Vector3(3.1, 0, 55)-bonfire, Vector3(1.2, 0, 65)-bonfire, Vector3(-2,0,73)-bonfire]
	town.build(load("res://preview_asset/model.glb").instantiate(), Transform3D(basis.inverse(), basis.inverse()*(bonfire-center)), walk)
	town.basis = basis
	# The real game places its SnowWorld surface below the separate town model.
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(480,480)
	ground.mesh = plane
	ground.position = Vector3(0,-0.035,110)
	var snow := ShaderMaterial.new()
	snow.shader = preload("res://assets/shaders/snow_surface.gdshader")
	snow.set_shader_parameter("surface_texture",preload("res://assets/Textures/Snow/7/7_diffuseOriginal.bmp"))
	ground.material_override = snow
	root.add_child(ground)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("91a5ba")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("fff3d8")
	env.ambient_light_energy=0.78
	env_node.environment=env
	root.add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-48,-32,0)
	sun.light_color=Color("fff4d1");sun.light_energy=1.15;sun.shadow_enabled=true
	sun.directional_shadow_max_distance=120
	root.add_child(sun)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current=true;cam.fov=62;cam.far=360
	var stage: Node3D=town.get_node("ChristmasPerformanceStage")
	var shop: Node3D=town.get_node("SnowNightCurioShop")
	var flat := shop.global_position-stage.global_position
	flat.y=0
	var dir := flat.normalized()
	cam.global_position=stage.global_position+dir*7+Vector3.UP*2.55
	cam.look_at(shop.global_position+Vector3.UP*3.45)
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var screen := root.get_texture().get_image()
	if screen != null and not screen.is_empty():
		screen.save_png("res://assets/town_props/curio/curio_in_town_view.png")
		print("CURIO_TOWN_VIEW_SAVED")
	else:
		printerr("NO_SCREEN")
		cam.global_position=shop.global_position-dir*18+Vector3.UP*2.7
	cam.look_at(shop.global_position+Vector3.UP*3.25)
	cam.reset_physics_interpolation()
	for j in 8:
		await physics_frame
		await process_frame
	await RenderingServer.frame_post_draw
	var close := root.get_texture().get_image()
	if close != null and not close.is_empty():
		close.save_png("res://assets/town_props/curio/curio_close_view.png")
	print("CURIO_NEW_TOWN_LOCATION ",shop.global_position," stage distance ",stage.global_position.distance_to(shop.global_position))
	quit()

extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var world:=Node3D.new()
	root.add_child(world)
	var ground:=MeshInstance3D.new()
	ground.mesh=PlaneMesh.new()
	ground.mesh.size=Vector2(100,100)
	var snow:=StandardMaterial3D.new()
	snow.albedo_color=Color("#dceaf4")
	ground.material_override=snow
	world.add_child(ground)
	var mesh:=load("res://assets/models/tevy_snowy_pine/snowy_pine.res") as ArrayMesh
	for i in 3:
		var tree:=MeshInstance3D.new()
		tree.mesh=mesh
		tree.position=Vector3((i-1)*9,0,0)
		tree.rotation.y=float(i)*1.9
		world.add_child(tree)
	var light:=DirectionalLight3D.new()
	world.add_child(light)
	light.rotation_degrees=Vector3(-42,-30,0)
	light.shadow_enabled=true
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#91abc5")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("#c4def5")
	env.environment.ambient_light_energy=0.65
	world.add_child(env)
	var cam:=Camera3D.new()
	world.add_child(cam)
	cam.position=Vector3(2,9,33)
	cam.look_at(Vector3(0,6,0))
	cam.fov=48
	cam.current=true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://backups/ch01_tevy_pines_20261218/pine_preview.png")
	quit()
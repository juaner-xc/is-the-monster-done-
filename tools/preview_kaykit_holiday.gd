extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var world:=Node3D.new()
	root.add_child(world)
	var ground:=MeshInstance3D.new()
	ground.mesh=PlaneMesh.new()
	ground.mesh.size=Vector2(80,80)
	var snow:=StandardMaterial3D.new()
	snow.albedo_color=Color("#dceaf4")
	ground.material_override=snow
	world.add_child(ground)
	for i in 2:
		var tree:=MeshInstance3D.new()
		tree.mesh=load("res://assets/models/kaykit_holiday/"+("christmas_tree_decorated" if i==0 else "christmas_tree")+".res")
		tree.scale=Vector3.ONE*2.05
		tree.position=Vector3(-4.5+i*9.0,0,0)
		world.add_child(tree)
	var names=["present_A_red","present_B_green","present_C_yellow","lantern_decorated"]
	for i in names.size():
		var prop:=MeshInstance3D.new()
		prop.mesh=load("res://assets/models/kaykit_holiday/"+names[i]+".res")
		prop.position=Vector3(-5.5+i*1.3,0,2.5)
		world.add_child(prop)
	var light:=DirectionalLight3D.new()
	world.add_child(light)
	light.rotation_degrees=Vector3(-42,-30,0)
	light.shadow_enabled=true
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#91abc5")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("#cee2f7")
	env.environment.ambient_light_energy=0.6
	world.add_child(env)
	var cam:=Camera3D.new()
	world.add_child(cam)
	cam.position=Vector3(0,6,25)
	cam.look_at(Vector3(0,4,0))
	cam.fov=48
	cam.current=true
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://backups/ch01_kaykit_holiday_20261218/preview.png")
	quit()
extends SceneTree
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(640,640)
	root.transparent_bg = true
	var model = load("res://assets/models/taotao/taotao_model.tscn").instantiate()
	root.add_child(model)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0,0,0,0)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("f8d6b0")
	env.environment.ambient_light_energy = 0.45
	root.add_child(env)
	for specs in [[Vector3(-3,4,5),Color("ffe2b4"),0.9],[Vector3(3,2.2,2.8),Color("f4d7b4"),0.32],[Vector3(0,4,-3),Color("edaa58"),0.6]]:
		var light := DirectionalLight3D.new()
		root.add_child(light)
		light.position = specs[0]
		light.look_at(Vector3(0,1.3,0))
		light.light_color = specs[1]
		light.light_energy = specs[2]
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0.15,1.55,5)
	camera.look_at(Vector3(0,1.38,0))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.9
	camera.current = true
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	print("PORTRAIT ", image.get_size()," ", image.save_png("res://assets/chapter2/portraits/taotao_magic_call.png"))
	quit()

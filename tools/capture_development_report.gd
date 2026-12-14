extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var display := Node3D.new()
	root.add_child(display)
	current_scene=display
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("202b36")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e5e2d9")
	env.ambient_light_energy=0.53
	env_node.environment=env
	display.add_child(env_node)
	var light := DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-50,-35,0)
	light.light_energy=0.95
	light.shadow_enabled=true
	display.add_child(light)
	var paths: Array[String]=[]
	var folder := DirAccess.open("res://assets/chapter3/food_revised/models")
	for f in folder.get_files():
		if f.ends_with(".glb"): paths.append(f)
	paths.sort()
	for i in paths.size():
		var model := load("res://assets/chapter3/food_revised/models/"+paths[i]).instantiate() as Node3D
		display.add_child(model)
		model.scale=Vector3.ONE*1.52
		model.position=Vector3((i%7-3)*2.3,0,(i/7.0 if false else floorf(i/7.0))*2.7-1.35)
		var label := Label3D.new()
		label.text="%02d" % (i+1)
		label.font_size=64
		label.pixel_size=.008
		label.position=model.position+Vector3(0,.01,1.1)
		label.rotation.x=-PI/2
		label.modulate=Color("f6dac2")
		display.add_child(label)
	var camera := Camera3D.new()
	display.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=9.9
	camera.position=Vector3(0,14,9.2)
	camera.look_at(Vector3(0,0,0))
	camera.current=true
	for i in 10:
		await physics_frame
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tools/report_ch03_dishes.png")
	print("DISH_CAPTURED ",paths.size())
	quit()

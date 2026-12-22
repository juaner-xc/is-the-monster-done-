extends Node3D
func _ready() -> void:
	call_deferred("capture")
func capture() -> void:
	RunState.chapter_mode = false
	if not RunState.gear.has("snowleaf"):
		RunState.gear.append("snowleaf")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("263a51")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("e0ecff")
	env.environment.ambient_light_energy = 0.65
	add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35,-30,0)
	light.light_energy = 1.35
	add_child(light)
	var camera := Camera3D.new()
	camera.position = Vector3(2.7, 1.8, 4.5)
	camera.fov = 35.0
	add_child(camera)
	camera.look_at(Vector3(0,0.95,0))
	camera.current = true
	var model = load("res://assets/models/nailong_adventure.glb").instantiate()
	add_child(model)
	model.scale = Vector3.ONE * 2.7
	var motion = load("res://scripts/hero_motion.gd").new()
	motion.setup(model)
	motion.wardrobe.combat_mode = "staff"
	motion.wardrobe.update(&"Idle", false)
	for i in 20:
		motion.wardrobe.update_staff_ammo("ice_shot", 0.05)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://tools/staff_load_preview.png")
	print("STAFF_LOAD_PREVIEW_OK")
	get_tree().quit()
extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 12:
		await physics_frame
		await process_frame
	var weather = game.find_child("SnowWeatherController",true,false)
	var player = get_first_node_in_group("player")
	var camera = Camera3D.new()
	game.add_child(camera)
	camera.far = 420.0
	camera.fov = 65.0
	camera.current = true
	weather.automatic_blizzards = false
	for scenario in [["Lake",Vector3(61,0,13),Vector3(88,5,-34)],["Town",Vector3(10,0,58),Vector3(-10,5,93)]]:
		player.global_position = scenario[1]
		camera.global_position = scenario[1]+Vector3(0,3,6)
		camera.look_at(scenario[2])
		weather.start_blizzard(30.0)
		for j in 30:
			await process_frame
		var start = Time.get_ticks_usec()
		var frames = 60
		var max_frame := 0.0
		for j in frames:
			var t := Time.get_ticks_usec()
			await process_frame
			max_frame = maxf(max_frame,(Time.get_ticks_usec()-t)/1000.0)
		var elapsed = (Time.get_ticks_usec()-start)/1000000.0
		print("BENCH ",scenario[0]," fps=",frames/elapsed," max_ms=",max_frame," draw=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var sun = game.get_node("SnowWorld/DirectionalLight3D")
	print("SHADOW distance=",sun.directional_shadow_max_distance," mode=",sun.directional_shadow_mode)
	var pine_count = 0
	var invalid_lods = 0
	var colliders = 0
	for t in get_nodes_in_group("ch01_winter_strike_tree"):
		if t.get_node_or_null("TrunkCollider") != null:
			colliders += 1
		if String(t.name).begins_with("TevySnowPine_"):
			pine_count += 1
			var visual = t.get_node("WinterFirVisual")
			if visual.get_node_or_null("TevyMidLOD") == null or visual.get_node_or_null("TevyFarLOD") == null:
				invalid_lods += 1
	print("CHECK trees=",pine_count," invalid=",invalid_lods," colliders=",colliders," snow_layers=",weather._layers.size()," shelters=",weather._shelters.size()," fog=",weather._fog_density," toolkit=",is_instance_valid(weather._toolkit))
	print("BENCH_DONE")
	quit()

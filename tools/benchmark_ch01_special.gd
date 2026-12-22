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
	var forest = get_first_node_in_group("snow_forest_batcher")
	if forest == null or weather == null:
		print("SPECIAL_FAIL missing controller/batcher")
		quit(2)
		return
	weather.set_graphics_settings(1,false)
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
		var timings: Array[float] = []
		for j in frames:
			var t := Time.get_ticks_usec()
			await process_frame
			var ms := (Time.get_ticks_usec()-t)/1000.0
			timings.append(ms)
			max_frame = maxf(max_frame,ms)
		var elapsed = (Time.get_ticks_usec()-start)/1000000.0
		timings.sort()
		print("BENCH ",scenario[0]," fps=",frames/elapsed," max_ms=",max_frame," draw=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," p95_ms=",timings[56]," process_ms=",Performance.get_monitor(Performance.TIME_PROCESS)*1000.0," batched=",forest.batched_trees," batches=",forest.active_batches)
	# Simultaneous storm + three enhanced visual-only rings and 12 hits.
	var ring_scene := load("res://scenes/fire_ring_effect.tscn") as PackedScene
	var impact = load("res://scripts/impact_ring_3d.gd")
	for trial in 2:
		weather._effective_storm = 1.0
		var battle_start := Time.get_ticks_usec()
		for j in 3:
			var ring = ring_scene.instantiate()
			game.add_child(ring)
			ring.configure(player.global_position + Vector3(j * 2.0, 0, -3), 0.0, 6.5, 0.45, true, [null], false)
			ring._intensify()
		for j in 12:
			impact.spawn_fire_hit(game, player.global_position + Vector3((j % 4) * 1.2-2, 1, -4-j/4.0))
		var battle_times: Array[float] = []
		var last_tick := battle_start
		var battle_scale := 1.0
		for j in 60:
			await process_frame
			var now := Time.get_ticks_usec()
			battle_times.append((now-last_tick)/1000.0)
			last_tick = now
			battle_scale = minf(battle_scale, weather._combat_weather_scale)
		battle_times.sort()
		print("BATTLE run=",trial," p95_ms=",battle_times[56]," max_ms=",battle_times[-1]," fps=",60.0*1000000.0/(last_tick-battle_start)," pool=",weather._hit_pool.size()," min_weather_scale=",battle_scale)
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
	var mist = game.get_node("SnowWorld/BoundaryMist")
	var glass = game.get_node("SnowWorld/BoundaryGlass")
	print("CLEAR_SNOW fog=",weather._environment.fog_enabled," volumetric=",weather._environment.volumetric_fog_enabled," drift=",is_instance_valid(weather._drift)," toolkit=",is_instance_valid(weather._toolkit)," far=",camera.far," boundary_visible=",mist.visible," glass_visible=",glass.visible)
	var good: bool = forest.candidate_count >= 80 and forest.batched_trees > forest.active_batches and not mist.visible and not glass.visible and not weather._environment.fog_enabled and not weather._environment.volumetric_fog_enabled and not is_instance_valid(weather._drift) and not is_instance_valid(weather._toolkit) and is_equal_approx(camera.far,420.0) and weather._layers.size() == 3 and is_instance_valid(weather._footprints) and colliders == 111 and invalid_lods == 0
	var previously_batched = forest.batched_trees
	weather.set_graphics_settings(0,false)
	forest._refresh(true)
	print("LOW count=",weather._layers[0].amount," sun=",sun.directional_shadow_max_distance," batch=",forest.batched_trees)
	good = good and sun.directional_shadow_max_distance == 25.0 and weather._layers[0].amount == 180
	weather.set_graphics_settings(2,true)
	forest._refresh(true)
	print("HIGH count=",weather._layers[0].amount," sun=",sun.directional_shadow_max_distance," scale=", root.scaling_3d_scale)
	good = good and sun.directional_shadow_max_distance == 70.0 and is_equal_approx(root.scaling_3d_scale,1.0)
	weather.set_graphics_settings(1,false)
	forest._refresh(true)
	# Validate actual UI in the existing Esc menu without saving any user preference.
	game.kitchen.show_page("设置")
	var option = game.kitchen.body.find_children("*","OptionButton",true,false)
	var check = game.kitchen.body.find_children("*","CheckButton",true,false)
	print("MENU quality_options=",option.size()," resolution_toggle=",check.size())
	good = good and option.size() == 1 and check.size() == 1
	game.kitchen.close()
	print("SPECIAL_TEST=",good)
	quit(0 if good else 3)

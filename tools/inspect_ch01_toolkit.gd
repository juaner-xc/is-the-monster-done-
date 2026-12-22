extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 12:
		await physics_frame
		await process_frame
	var weather = game.find_child("SnowWeatherController", true, false)
	var player = get_first_node_in_group("player")
	if weather == null or player == null or not is_instance_valid(weather._toolkit):
		print("FAIL missing weather controller/player/toolkit")
		quit(1)
		return
	var toolkit = weather._toolkit
	print("ACTUAL_TOOLKIT=", toolkit.get_script().resource_path)
	weather.automatic_blizzards = false
	weather.clear_blizzard()
	var original_position = player.global_position
	var scenarios = [
		["Christmas Town", Vector3(-9.78,0,92.43), false],
		["Snowfield Forest", Vector3(91,0,25), false],
		["Snow Pass", Vector3(-39,0,-138), false],
		["Blizzard", Vector3(-39,0,-138), true],
		["Town Snow Squall", Vector3(-9.78,0,92.43), true],
	]
	var good = true
	var storm_rate = 0.0
	for scenario in scenarios:
		player.global_position = scenario[1]
		if scenario[2]:
			weather.start_blizzard(30.0)
		else:
			weather.clear_blizzard()
		weather._process(4.0)
		toolkit._process(3.0)
		weather._process(0.1)
		var state = toolkit.get_effective_state()
		var label = toolkit.get_target_profile().display_name
		print("PROFILE=", label, " snow=",state.snow_intensity," wind=",state.wind_speed," fog=",state.fog_density," burial=",weather._footprints.coverage_rate)
		good = good and label == scenario[0] and is_equal_approx(weather._layers[0].amount_ratio, float(state.snow_intensity))
		if label == "Blizzard":
			storm_rate = weather._footprints.coverage_rate
	weather.clear_blizzard()
	player.global_position = weather._shelters[0].global_position - Vector3.UP
	weather._process(4.0)
	toolkit._process(3.0)
	weather._process(2.0)
	print("INDOOR=",weather._indoor_blend," FOG=",weather._fog_density)
	good = good and weather._indoor_blend > 0.95 and weather._fog_density < 0.001
	weather.quality = 0
	weather._process(0.2)
	print("LOW=",toolkit.quality," amount=",weather._layers[0].amount," DRIFT=",weather._drift.emitting)
	good = good and toolkit.quality == 0 and weather._layers[0].amount == 260 and not weather._drift.emitting
	weather.use_weather_toolkit = false
	weather._process(0.2)
	var fallback_ok = weather._toolkit_state.is_empty()
	print("NATIVE_FALLBACK=",fallback_ok," LAYERS=",weather._layers.size()," SHELTERS=",weather._shelters.size()," TREES=",weather._tree_visuals.size())
	good = good and fallback_ok and weather._layers.size() == 3 and weather._shelters.size() >= 14 and storm_rate > 2.5
	player.global_position = original_position
	print("TOOLKIT_TEST=",good)
	quit(0 if good else 2)

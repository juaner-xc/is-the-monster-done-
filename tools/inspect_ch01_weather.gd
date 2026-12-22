extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 10:
		await physics_frame
		await process_frame
	var weather = game.find_child("SnowWeatherController", true, false)
	if weather == null:
		print("WEATHER_FAIL missing controller")
		quit(2)
		return
	weather.automatic_blizzards = false
	weather.story_lull = false
	weather._update_regions(Vector3(-9.78,0,92.43), Vector3(-9.78,3,92.43), 4.0)
	print("TOWN ", weather._town_blend, " SHELTERS ", weather._shelters.size())
	weather._update_regions(Vector3(-39,0,-138), Vector3(-39,3,-138), 4.0)
	print("PASS ", weather._pass_blend)
	weather.start_blizzard(12.0)
	weather._process(3.0)
	print("STORM ", weather._storm_blend, " effective=", weather._effective_storm, " footprints=", weather._footprints.coverage_rate, " fog=", weather._fog_density, " trees=", weather._tree_visuals.size())
	weather.clear_blizzard()
	weather._process(3.0)
	print("CLEAR ", weather._storm_blend, " LAYERS ",weather._layers.size()," DRIFT ", weather._drift.name)
	quit(0 if weather._layers.size() == 3 and is_instance_valid(weather._drift) and weather._shelters.size() >= 4 and is_instance_valid(weather._footprints) and weather._tree_visuals.size() > 0 else 3)

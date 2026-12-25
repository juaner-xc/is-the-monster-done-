extends Node

func _ready() -> void:
	RunState.reset_run()
	RunState.chapter_mode = true
	RunState.snow_opening_seen = true
	var game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	while game.startup_initializing:
		await get_tree().process_frame
	game.set_process(false)
	game.spawn_timer.stop()
	game.player.set_physics_process(false)
	game.player.remove_meta("opening_combat")
	game.player.remove_meta("snow_shelter")
	game.shelter_active = false
	get_tree().paused = false
	RunState.snow_route_unlocked = false
	for pack in game.SNOW_ROAD_PACKS:
		game.player.global_position = pack[1] + Vector3.UP * 0.5
		game._update_story_encounters()
		if pack[4]:
			assert(not game._chapter_encounters.has(pack[0]), "locked pass pack spawned")
		else:
			assert(game._chapter_encounters.get(pack[0], 0) == pack[2].size(), "missing road pack " + pack[0])
			print("PASS ", pack[0], " count=", pack[2].size())
	RunState.snow_route_unlocked = true
	for pack in game.SNOW_ROAD_PACKS:
		game.player.global_position = pack[1] + Vector3.UP * 0.5
		game._update_story_encounters()
		assert(game._chapter_encounters.get(pack[0], 0) == pack[2].size())
		if pack[4]: print("PASS ", pack[0], " count=", pack[2].size())
	var before := get_tree().get_nodes_in_group("enemies").size()
	game._update_story_encounters()
	assert(get_tree().get_nodes_in_group("enemies").size() == before, "duplicate spawning")
	assert(not game._snow_wild_spawn_allowed(Vector3(10.65, 0, 0)))
	assert(not game._snow_wild_spawn_allowed(Vector3(110, 0, -137)))
	assert(not game._snow_wild_spawn_allowed(Vector3(129.5, 0, -49.7)))
	game.player.set_meta("dounai_flight", true)
	assert(not game._can_spawn_wilderness_enemies())
	game.player.remove_meta("dounai_flight")
	print("PASS 18 road monsters, route gates, no duplicates, protected sites and shuttle")
	get_tree().quit()

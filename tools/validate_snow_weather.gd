extends SceneTree

var failed := false

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	print("SNOW_CHECK ", label, "=", condition)
	failed = failed or not condition

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	var state = root.get_node("RunState")
	state.progress_path = "user://snow_weather_test.cfg"
	state.select_chapter("snow")
	state.snow_opening_seen = true
	state.snowleaf_rack_claimed = true
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frames(10)
	var weather = game.get_node("SnowWorld/SnowWeatherController")
	var house = game.get_node("SnowWorld/House")
	var prints = weather.get_node("SnowFootprints")
	game.spawn_timer.stop()
	game.player.global_position = Vector3(-15, 0.05, -10)
	game.player.reset_physics_interpolation()
	weather.automatic_blizzards = false
	weather.weather_transition = 0.25
	prints.lifetime = 4.0
	await frames(18)

	check(weather._layers.size() == 3 and weather._layers.all(func(p): return p is GPUParticles3D and p.emitting), "three GPU emitters")
	check(weather._shelters.size() == 14, "lodge, castle and ten village rooms have shelter")
	check(not prints._is_snow_surface({
		"position": house.to_global(Vector3(0, 1.0, 0)), "collider": prints.snow_floor, "shape": 0,
	}), "sheltered surfaces reject footprints")
	check(prints._track >= 0 and prints._run.track_get_key_count(prints._track) == 2, "two animation events")
	var start = game.player.global_position
	Input.action_press("move_forward")
	await frames(95)
	Input.action_release("move_forward")
	await frames(6)
	check(game.player.global_position.distance_to(start) > 3.0, "movement")
	var count: int = prints.multimesh.visible_instance_count
	var left := false
	var right := false
	for i in count:
		left = left or prints._sides[i] == 0
		right = right or prints._sides[i] == 1
	print("SNOW_STAMPS ", count, " active at ", game.player.global_position)
	check(count >= 4 and left and right, "left and right snow stamps from movement")

	var outside_ratio: float = weather._layers[0].amount_ratio
	weather.start_blizzard(2.0)
	await frames(28)
	check(weather._layers[0].amount_ratio > outside_ratio + 0.2 and weather._storm_blend > 0.9, "manual blizzard rises")
	game.player.global_position = house.to_global(Vector3(0.0, 0.26, 2.0))
	game.player.reset_physics_interpolation()
	await frames(16)
	check(house.inside and game.shelter_active and game.player.has_meta("snow_shelter"), "existing lodge shelter state")
	check(weather._layers.all(func(p): return p.visible and p.emitting), "outdoor snow continues inside")
	check(weather.get_node("LodgeShelter").global_position.distance_to(house.to_global(Vector3(0, 6.025, 0.075))) < 0.05, "lodge collider fitted to room")
	await frames(150)
	check(is_zero_approx(weather._storm_blend), "manual blizzard expires")
	check(prints._born.count(-1.0) == prints.capacity, "snow fills old footprints")

	weather.blizzard_interval = Vector2(0.2, 0.2)
	weather.blizzard_duration = Vector2(0.7, 0.7)
	weather.clear_blizzard()
	weather.automatic_blizzards = true
	await frames(30)
	check(weather._blizzard_left > 0.0 and weather._storm_blend > 0.5, "automatic blizzard")
	weather.automatic_blizzards = false
	weather.clear_blizzard()
	house.begin_opening(game)
	house.opening._route_dialogue()
	house.advance_dialogue()
	house._answer("说实话")
	house.advance_dialogue()
	await frames(42)
	check(paused and weather.story_lull and is_zero_approx(weather._story_visibility), "window dialogue stops snow while paused")
	house.close_dialogue()
	house.opening.stage = house.opening.DELIVERY
	game.player.set_physics_process(false)
	game.player.global_position = house.opening.lamp_position
	await frames(3)
	check(house.opening.stage == house.opening.FIGHT, "soup delivery starts the existing encounter")
	await frames(42)
	check(not weather.story_lull and weather._story_visibility > 0.95, "opening snowfall resumes")
	print("SNOW_RESULT ", not failed)
	quit(1 if failed else 0)

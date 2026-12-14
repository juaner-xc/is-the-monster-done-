extends SceneTree
var failures := 0
func _initialize():
	call_deferred("run")

func check(ok: bool, message: String):
	print(("PASS " if ok else "FAIL ") + message)
	if not ok: failures += 1

func run():
	var rs = root.get_node("RunState")
	rs.chapter_mode = true
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	game.spawn_timer.stop()
	paused = false
	game.player.set_physics_process(false)
	game.player.remove_meta("opening_combat")
	game.player.remove_meta("snow_shelter")
	game.shelter_active = false
	game.cinematic_entry = false
	rs.ice_castle_keys_returned = false
	game.player.global_position = Vector3(22, 0.5, -30)
	game._update_story_encounters()
	check(game.chapter_key_guard_active(), "key encounter starts along route")
	var guards = game.get_tree().get_nodes_in_group("enemies").filter(func(e): return e.enemy_type in ["swelling_dough", "mushroom"])
	check(guards.size() >= 2, "two existing enemy models are spawned")
	# Exercise the real damage/death signals; suppress only the upgrade modal for this test.
	game.player.level_up_requested.disconnect(game._on_level_up_requested)
	for guard in guards:
		guard.take_damage(9999.0)
	await create_timer(1.6).timeout
	check(not game.chapter_key_guard_active(), "key unlocks after real enemy death signals")
	game._update_story_encounters()
	check(not game.chapter_key_guard_active(), "completed battle is not repeated")
	var phase = load("res://scripts/furnace_phase_two.gd").new()
	phase.active = true
	phase.cool_with_ice()
	check(is_equal_approx(phase.cooling_left, 3.0), "ice shot grants 3-second cooling")
	phase.free()
	var curio = game.snow_town._curio_caches
	check(curio.size() == 3, "three curio rewards are registered")
	var entry = curio[0]
	rs.curio_owned["spring_boots"] = true
	game.player.set("_curio_mode", "spring_boots")
	var chest = entry.node
	game.snow_town._update_curio_caches(chest.global_position)
	check(rs.has_item("curio_cache_spring_boots"), "boot cache can be claimed")
	check(not chest.visible, "claimed cache disappears")
	check(game.snow_curio_allowed("clockwork_deer"), "deer is allowed outside town")
	check(not game.snow_curio_allowed("flying_pan"), "flying pan cannot leave town")
	quit(failures)

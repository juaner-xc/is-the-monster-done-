extends SceneTree
# Integration smoke using isolated adventure data.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var run = root.get_node("RunState")
	var book = root.get_node("AchievementBook")
	var cb := Callable(book, "_sync_adventure").bind(true)
	if run.progress_changed.is_connected(cb): run.progress_changed.disconnect(cb)
	run.progress_path = "res://tools/.snow_explore_integration_%s.cfg" % Time.get_ticks_usec()
	run.begin_new_adventure("探索场景测试")
	run.chapter_mode = true
	run.snow_opening_seen = true
	run.snowleaf_rack_claimed = true
	run.spring_story_stage = run.SpringStory.COMPLETE
	run.windward_stage = 0
	run.give_item("_luck_milkfish_met")
	assert(change_scene_to_file("res://scenes/main.tscn") == OK)
	await scene_changed
	var game = current_scene
	while game.startup_initializing:
		await process_frame
	game.spawn_timer.stop()
	var hero = game.player
	var trial = get_first_node_in_group("steam_pan_trial")
	assert(trial != null)
	var panel = game.hud.snow_exploration
	assert(panel != null and run.snow_exploration_open and run.windward_stage == 0)
	game._update_quest_hint()
	await process_frame
	assert(panel._panel.visible)
	game.hud.show_snow_objective("", "")
	panel._process(0.01)
	assert(panel._panel.visible)
	game._update_quest_hint()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_K
	key.pressed = true
	panel._input(key)
	assert(not panel.expanded)
	key.physical_keycode = KEY_J
	panel._input(key)
	assert(is_instance_valid(panel.journal) and paused)
	panel._select("cave")
	assert(run.snow_exploration_tracking == "cave")
	key.physical_keycode = KEY_ESCAPE
	panel._input(key)
	assert(not paused and not is_instance_valid(panel.journal))
	run.magic_recipe_received = true
	run.windward_stage = 2
	hero.global_position = trial.to_global(trial._dock)
	trial._physics_process(0.01)
	assert(run.snow_exploration_open)
	var cave = game.get_node("IceCaveChest")
	hero.global_position = cave._chest.global_position + Vector3(0,0,1.9)
	cave._process(0.1)
	assert(run.snow_exploration_cave_entered and cave._locked())
	cave.receive_fire_ring()
	assert(not cave._locked())
	cave._open_chest()
	assert(run.snow_exploration_done("cave"))
	var coins: int = run.coins
	cave._open_chest()
	assert(run.coins == coins)
	assert(cave._chest.has_node("Lid"))
	print("PASS chapter-start HUD, no main objective HUD, K/J/Esc, tracking, cave thaw/open, no repeat")
	# Existing gift interaction, not a side-quest-only mock.
	var penguins = game.snow_gift_penguins
	for id in run.SNOW_PENGUIN_IDS:
		var bird = penguins.get_node(id)
		hero.global_position = bird.global_position + Vector3(0,0,0.7)
		game.snow_town.in_town = false
		assert(penguins.interact())
		while penguins._busy:
			await process_frame
	assert(run.snow_exploration_done("penguins"))
	run.settle_snow_exploration()
	assert(run.has_item("penguin_keepsake"))
	print("PASS three existing penguin interactions")
	var spring = game.snow_hot_spring
	for foe in get_nodes_in_group("enemies"): foe.queue_free()
	await process_frame
	hero.global_position = spring.healing_target() - Vector3.UP * 0.45
	hero.health = hero.max_health - 25
	hero.spring_combat_lock = 0.0
	spring._tick_healing(hero, 4.0)
	assert(run.snow_exploration_done("spring"))
	print("PASS actual spring healing increments")
	var stage = get_first_node_in_group("snow_exploration_stage")
	var band = stage.get_node("WindsOfTheCoast")
	band._listener = hero
	hero.global_position = band.to_global(Vector3(0,0,7.5))
	band._update_side_music()
	assert(band._side_prompt.visible)
	var interact := InputEventAction.new()
	interact.action = "interact"
	interact.pressed = true
	band._unhandled_input(interact)
	assert(band._side_listening and not run.town_first_performance_done)
	band._finish_side_music()
	assert(run.snow_exploration_done("music"))
	run.settle_snow_exploration()
	assert(run.has_item("snow_music_keepsake"))
	print("PASS stage F interaction and finished callback (simulated end)")
	for suffix in ["", ".bak", ".tmp"]:
		var path: String = ProjectSettings.globalize_path(run.progress_path + suffix)
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	run.progress_path = "res://tools/.snow_explore_test_finished.cfg"
	run.player_name = ""
	quit()

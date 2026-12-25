extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var run = root.get_node("RunState")
	var book = root.get_node("AchievementBook")
	var cb := Callable(book, "_sync_adventure").bind(true)
	if run.progress_changed.is_connected(cb): run.progress_changed.disconnect(cb)
	run.progress_path = "res://tools/.snow_explore_test_%s.cfg" % Time.get_ticks_usec()
	run.begin_new_adventure("支线测试")
	run.chapter_mode = true
	assert(run.snow_exploration_open and run.windward_stage == 0)
	run.track_snow_exploration("spring")
	run.record_snow_spring_heal(5)
	run.record_snow_spring_heal(0)
	assert(run.snow_exploration_heart == 5 and run.snow_exploration_tracking == "spring")
	var legacy := ConfigFile.new()
	assert(legacy.load(run.progress_path) == OK)
	legacy.set_value("snow_exploration", "open", false)
	assert(legacy.save(run.progress_path) == OK)
	run.load_progress()
	assert(run.snow_exploration_open and run.windward_stage == 0)
	assert(run.snow_exploration_heart == 5 and run.snow_exploration_tracking == "spring")
	run.record_snow_spring_heal(15)
	run.settle_snow_exploration()
	assert(run.snow_exploration_done("spring") and run.snow_exploration_tracking == "")
	assert(run.coins == 10)
	run.settle_snow_exploration()
	assert(run.coins == 10)
	run.mark_snow_cave_entered()
	assert(run.claim_snow_side_reward("snow_cave_treasure", 30, "caramel", 2))
	assert(not run.claim_snow_side_reward("snow_cave_treasure", 30, "caramel", 2))
	for id in run.SNOW_PENGUIN_IDS:
		assert(run.claim_snow_side_reward(id, 0, "ice", 1))
	assert(run.claim_lucky_milkfish())
	assert(run.record_town_performance())
	run.settle_snow_exploration()
	for id in run.SNOW_EXPLORATION_IDS:
		assert(run.snow_exploration_done(id))
	assert(run.has_item("penguin_keepsake") and run.has_item("milkfish_keepsake") and run.has_item("snow_music_keepsake"))
	var coins: int = run.coins
	run.load_progress()
	run.settle_snow_exploration()
	assert(run.coins == coins and run.snow_exploration_cave_entered)
	for id in run.SNOW_EXPLORATION_IDS:
		assert(run.snow_exploration_done(id))
	print("PASS side quest unlock, tracking, 5 completion flags, persistence, unique rewards")
	for path in ["res://scripts/game.gd", "res://scripts/hud.gd", "res://scripts/snow_exploration_hud.gd", "res://scripts/winds_of_the_coast.gd", "res://scripts/ice_cave_chest.gd", "res://scripts/steam_pan_trial.gd"]:
		var script = load(path)
		assert(script != null and script.can_instantiate(), path)
	print("PASS linked scripts compile")
	run.begin_new_adventure("新测试")
	assert(not run.snow_exploration_open and run.snow_exploration_heart == 0 and run.snow_penguin_count() == 0)
	run.chapter_mode = true
	assert(run.snow_exploration_open)
	run.windward_stage = 1
	run.coins = 100
	assert(run.buy_heat_shot_pack() and run.windward_stage == 2)
	assert(run.advance_windward(3) and run.advance_windward(4) and run.snow_route_unlocked)
	for id in run.SNOW_EXPLORATION_IDS: assert(not run.snow_exploration_done(id))
	run.complete_selected()
	assert(run.select_chapter("second"))
	assert(not run.snow_exploration_open)
	print("PASS original heat shot purchase, flying-pan unlock and chapter selection without side quests")
	for suffix in ["", ".bak", ".tmp"]:
		var path: String = ProjectSettings.globalize_path(run.progress_path + suffix)
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	print("PASS new adventure reset")
	run.player_name = ""
	quit()

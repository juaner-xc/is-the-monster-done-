extends Node

func _ready() -> void:
	RunState.progress_path = "res://tools/.spring_test_%s.cfg" % Time.get_ticks_usec()
	RunState.begin_new_adventure("温泉测试")
	RunState.chapter_mode = true
	RunState.snow_opening_seen = true
	RunState.snowleaf_rack_claimed = true
	var game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	while game.startup_initializing:
		await get_tree().process_frame
	game.set_process(false)
	game.spawn_timer.stop()
	var hero = game.player
	hero.set_physics_process(false)
	var house = game.get_node("SnowWorld/House")
	var spring = game.snow_hot_spring
	spring.set_physics_process(false)
	for foe in get_tree().get_nodes_in_group("enemies"):
		foe.queue_free()
	await get_tree().process_frame
	hero.global_position = house.elder.global_position + Vector3(0.5, 0, 0)
	house.inside = true
	assert(house.opening != null and house.opening.ice_hint_pending)
	assert(house.opening.interact())
	assert(house.lines.size() == 4 and house.lines[2].contains("温泉"))
	for i in 4:
		house.advance_dialogue()
	assert(RunState.spring_story_stage == RunState.SpringStory.SPRING)
	assert(not house.dialogue_open)
	game._update_quest_hint()
	print("PASS spring objective UI refreshed")
	RunState.load_progress()
	assert(RunState.spring_story_stage == RunState.SpringStory.SPRING)
	game.snow_guide._player = hero
	assert(game.snow_guide._current_target().is_equal_approx(spring.healing_target()))
	print("PASS Kendeqi appended dialogue, saved stage, spring guide")
	var sock = game.holiday_presents.coin_stocking
	assert(not game.holiday_presents._nearest_gift(sock.global_position) == sock)
	hero.remove_meta("snow_shelter")
	hero.global_position = spring.healing_target() - Vector3.UP * 0.45
	hero.health = hero.max_health
	spring._tick_healing(hero, 2.0)
	assert(RunState.spring_story_stage == RunState.SpringStory.SPRING)
	hero.health = 65.0
	spring._tick_healing(hero, 0.4)
	spring._tick_healing(hero, 0.59)
	assert(is_equal_approx(hero.health, 65.0))
	spring._tick_healing(hero, 0.01)
	assert(is_equal_approx(hero.health, 70.0))
	assert(RunState.spring_story_stage == RunState.SpringStory.REST)
	RunState.load_progress()
	assert(RunState.spring_story_stage == RunState.SpringStory.REST)
	print("PASS full HP does not advance, exact +5 HP, saved first heal")
	hero.global_position = spring.healing_target() + Vector3(20,0,0)
	spring._tick_healing(hero, 4.0)
	assert(is_equal_approx(hero.health, 70.0))
	hero.global_position = spring.healing_target() - Vector3.UP * 0.45
	hero.take_damage(5.0)
	assert(hero.spring_combat_lock == 4.0)
	var wounded: float = hero.health
	spring._tick_healing(hero, 4.0)
	assert(is_equal_approx(hero.health, wounded))
	hero.health = 70.0
	hero.spring_combat_lock = 0.0
	var foe = load("res://scenes/enemy.tscn").instantiate()
	add_child(foe)
	foe.global_position = hero.global_position + Vector3(3,0,0)
	foe.setup(hero, 25, 2.5, "toast")
	foe.set_physics_process(false)
	assert(foe.threatens_spring_rest(hero))
	spring._tick_healing(hero, 2.0)
	assert(is_equal_approx(hero.health, 70.0))
	foe.queue_free()
	await get_tree().process_frame
	hero.health = 0.0
	spring._tick_healing(hero, 3.0)
	assert(hero.health == 0.0)
	hero.health = 98.0
	spring._tick_healing(hero, 1.0)
	assert(hero.health == hero.max_health)
	print("PASS leave water, combat, hit lock, death, max HP clamp")
	game._update_spring_rest_dialogue(0.1)
	assert(RunState.spring_rest_line == 1)
	RunState.load_progress()
	assert(RunState.spring_rest_line == 1)
	game._update_spring_rest_dialogue(3.0)
	assert(RunState.spring_rest_line == 2)
	game._update_spring_rest_dialogue(3.0)
	assert(RunState.spring_story_stage == RunState.SpringStory.TREE)
	RunState.load_progress()
	assert(RunState.spring_story_stage == RunState.SpringStory.TREE)
	assert(game.snow_guide._current_target().is_equal_approx(sock.global_position))
	game._update_quest_hint()
	print("PASS tree objective UI refreshed")
	assert(not RunState.holiday_coins_claimed)
	hero.global_position = sock.global_position
	var before = RunState.coins
	var interact := InputEventAction.new()
	interact.action = "interact"
	interact.pressed = true
	# Exercise the actual game input handler, not just the reward helper.
	game._unhandled_input(interact)
	assert(RunState.holiday_coins_claimed and RunState.coins == before + 100)
	assert(RunState.spring_story_stage == RunState.SpringStory.COMPLETE)
	await get_tree().create_timer(0.6).timeout
	assert(is_equal_approx(sock.get_node("Flap").rotation.x, -1.35))
	assert(not sock.get_node("Coins").visible)
	RunState.load_progress()
	assert(RunState.spring_story_stage == RunState.SpringStory.COMPLETE and RunState.holiday_coins_claimed)
	assert(not RunState.claim_holiday_coins() and RunState.coins == before + 100)
	assert(not game.snow_guide._current_target().is_equal_approx(sock.global_position))
	game._update_quest_hint()
	hero.health = 50.0
	hero.global_position = spring.healing_target() - Vector3.UP * 0.45
	spring._tick_healing(hero, 1.0)
	assert(hero.health == 55.0)
	print("PASS rest dialogue resumes, tree guide, F interaction, original reward, lid, reload, no duplicate, permanent healing")
	for suffix in ["", ".bak", ".tmp"]:
		var path = ProjectSettings.globalize_path(RunState.progress_path + suffix)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	get_tree().quit(0)

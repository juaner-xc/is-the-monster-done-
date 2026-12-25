extends SceneTree

class FakeHero extends CharacterBody3D:
	var health := 100.0
	var climbing := false
	var cooking := false
	var dodge_time := 0.0
	var in_water := false
	var _curio_mode := ""
	var hero_motion = null
	func _physics_process(_delta: float) -> void:
		pass

class FakeGame extends Node3D:
	var player: CharacterBody3D
	var hud = null
	var game_camera = null
	func can_use_snow_side_activity() -> bool:
		return true

func _initialize() -> void:
	call_deferred("run")

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1
		return
	print("PASS: ", message)

func run() -> void:
	var state = root.get_node("RunState")
	state.progress_path = "res://tools/.ride_test_%s.cfg" % Time.get_ticks_usec()
	state.begin_new_adventure("Ride regression")
	state.select_chapter("snow")
	state.windward_stage = 1
	state.give_item("_dounai_town_invited")
	check(state.needs_dounai_town_shuttle(), "initial task points to shuttle")
	check(load("res://scripts/game.gd").can_instantiate(), "game script compiles")
	check(load("res://scripts/ice_castle_master.gd").can_instantiate(), "dounai dialogue compiles")
	var game := FakeGame.new()
	root.add_child(game)
	current_scene = game
	var hero := FakeHero.new()
	game.add_child(hero)
	game.player = hero
	hero.add_to_group("Player")
	var ride = load("res://scripts/sleigh_ride.gd").new()
	ride.position = Vector3(110, 0, -128.8)
	ride.rotation.y = PI
	game.add_child(ride)
	hero.position = Vector3(112, 0, -128.8)
	state.magic_recipe_received = false
	check(not ride.can_offer_shuttle(), "shuttle locked before recipe")
	state.magic_recipe_received = true
	check(ride.can_offer_shuttle(), "free shuttle after recipe")
	ride._mount()
	check(ride.is_flying_to_town() and hero.has_meta("dounai_flight"), "mounted, flight begins")
	ride._physics_process(0.5)
	check(is_zero_approx(ride._flight_time), "physics tick does not step scripted flight")
	ride._process(2.4)
	check(ride.global_position.y > 36.0, "lift reaches flight altitude")
	ride._process(5.0)
	check(ride.global_position.z > -100.0 and ride.global_position.y > 36.0, "flies across snowfield")
	ride._process(7.6)
	check(not ride.is_flying_to_town() and ride.global_position.is_equal_approx(ride.town_landing), "lands at town entrance")
	check(hero.get_parent() == game and hero.is_physics_processing() and not hero.has_meta("dounai_flight"), "automatically dismounts and restores player")
	check(ride.collision_layer == 1 and ride.collision_mask == 3, "restores sleigh collision")
	check(not ride.can_offer_shuttle(), "keeps arrived state without repeat auto-flight")
	check(state.has_reached_dounai_town() and not state.needs_dounai_town_shuttle(), "arrival advances objective permanently")
	state.load_progress()
	check(state.has_reached_dounai_town(), "arrival survives reload")
	state.quest_items.erase("_dounai_shuttle_done")
	state.quest_items.erase("_dounai_town_arrived")
	state.mark_dounai_town_arrived()
	check(state.has_reached_dounai_town() and not state.has_item("_dounai_shuttle_done"), "ground arrival also advances town objective")
	for file in ["res://scripts/hud.gd", "res://scripts/third_person_camera.gd", "res://scripts/day_night_cycle.gd", "res://scripts/snow_weather_controller.gd", "res://scripts/winter_forest_batcher.gd", "res://scripts/town_curio_shop.gd", "res://scripts/snow_town_link.gd", "res://scripts/ground_arrows.gd"]:
		var script = load(file)
		check(script != null and script.can_instantiate(), file + " compiles")
	state.coins = 100
	check(state.buy_heat_shot_pack() and state.windward_stage == 2, "heat shot purchase advances to windward station")
	var hud = load("res://scripts/hud.gd").new()
	game.add_child(hud)
	hud.show_snow_action(["WASD", "Move   Space Jump   X Dismount"])
	check(hud._snow_action_panel.visible and hud._snow_action_text.text.contains("X"), "ride hotkey panel displays")
	hud.show_snow_action([])
	check(not hud._snow_action_panel.visible, "ride hotkey panel clears")
	var path: String = ProjectSettings.globalize_path(state.progress_path)
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	quit(failures)

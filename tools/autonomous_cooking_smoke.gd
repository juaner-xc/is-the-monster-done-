extends Node3D
const Session = preload("res://scripts/cooking_session.gd")
const Kitchen = preload("res://scripts/travel_kitchen.gd")
const Heat = preload("res://scripts/pan_heat.gd")
var hud = self
var player
var shelter_active := false
var fails := 0
func show_notice(message: String) -> void:
	print("NOTICE ", message)
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: fails += 1
func _ready() -> void:
	call_deferred("run")
func run() -> void:
	# Isolated test scene does not run the chapter input setup.
	for action in ["move_left", "move_right", "move_forward", "move_back", "dodge", "jump"]:
		if not InputMap.has_action(action): InputMap.add_action(action)
	RunState.reset_run()
	RunState.chapter_mode = false
	var inv := RunState.cooking_inventory
	for id in ["fruit", "ice", "chili", "oil"]:
		inv.add_ingredient(id, 4)
	player = preload("res://scenes/player.tscn").instantiate()
	add_child(player)
	player.set_physics_process(false)
	if player.hero_motion != null: player.hero_motion.wardrobe.pan_received = true
	var kitchen := Kitchen.new()
	add_child(kitchen)
	kitchen.hero = player
	kitchen.host = self
	kitchen.set_process(false)
	kitchen.set_process_input(false)
	kitchen.set_physics_process(false)
	check(not player.pan_heat._cooking_box.visible, "meter hidden before recipe unlock")
	check(is_equal_approx(player.pan_heat.damage_scale(), 0.8), "cold damage boosted")
	player.pan_heat.value = 25.0
	check(is_equal_approx(player.pan_heat.damage_scale(), 1.15), "warm damage boosted")
	player.pan_heat.value = 60.0
	check(is_equal_approx(player.pan_heat.damage_scale(), 1.5), "wok damage boosted")
	player.pan_heat.value = 0.0
	player.pan_heat.stir(1)
	check(is_equal_approx(player.pan_heat.value, 17.0), "single target heat gain")
	player.pan_heat.value = 0.0
	player.pan_heat.stir(10)
	check(is_equal_approx(player.pan_heat.value, 23.0), "multi-hit heat cap")
	player.pan_heat.value = 0.0
	RunState.magic_recipe_received = true
	kitchen._sync_cooking_meter_unlock()
	check(player.pan_heat._cooking_box.visible and not player.pan_heat._cooking_active, "recipe unlock reveals idle meter")
	var ice := Session.match_pair("fruit", "ice")
	check(ice.size() == 4, "original ice recipe")
	check(Session.match_pair("oil", "chili")[1] == "fire_ring", "unordered original fire recipe")
	for pair in [["frost_spore","cream"],["mushroom","cream"],["snow_cream","winter_honey"],["chocolate","cream"],["butter","sugar"],["chocolate","sugar"],["cream","butter"],["chocolate","butter"],["cream","sugar"]]:
		check(Session.match_pair(pair[0],pair[1]).is_empty() and FoodData.find_recipe(pair[0],pair[1]).is_empty(), "removed recipe " + str(pair))
	check(FoodData.dish_name(FoodData.SYRUP_TOOL) == "机关糖浆", "separate syrup tool")
	check(Session.match_pair("black_salt","fruit")[1] == "dark_dish", "black salt combination")
	kitchen.start(ice)
	check(player.cooking and kitchen.pot_fx.get_child_count() == 3, "physical ingredients attached")
	check(inv.ingredient_count("fruit") == 4, "no deduction before serving")
	check(player.pan_heat._cooking_box.visible, "cooking meter shown beside heat")
	var left := InputEventMouseButton.new()
	left.button_index = MOUSE_BUTTON_LEFT
	left.pressed = true
	kitchen._input(left)
	check(kitchen.has_stirred and player.pan_heat.value == Heat.SWING_HEAT, "real left-click input uses actual heat")
	Input.action_press("move_forward")
	kitchen._physics_process(0.10)
	Input.action_release("move_forward")
	check(player.cooking and not kitchen.job.is_empty() and player.pan_heat._cooking_active, "movement after left click preserves cooking")
	Input.action_press("dodge")
	kitchen._physics_process(0.0)
	Input.action_release("dodge")
	check(player.cooking and not kitchen.job.is_empty(), "dodge input does not discard recipe")
	var saved_progress: float = kitchen.cook_progress
	get_tree().paused = true
	kitchen._physics_process(2.0)
	kitchen._input(left)
	get_tree().paused = false
	check(player.cooking and kitchen.cook_progress == saved_progress, "temporary pause freezes and preserves cooking")
	check(inv.ingredient_count("fruit") == 4, "left click never consumes ingredients")
	check(not Session.ready_to_serve("ice_shot", Heat.SWING_HEAT, kitchen.cook_progress), "early serving not normal")
	kitchen._physics_process(3.5)
	check(Session.ready_to_serve("ice_shot", Heat.SWING_HEAT, kitchen.cook_progress), "one stir plus cooking time can reach success")
	check(not Session.ready_to_serve("ice_shot", 30, kitchen.cook_progress), "wrong heat fails in green band")
	check(not Session.ready_to_serve("ice_shot", Heat.SWING_HEAT, 71), "overdone serving not normal")
	check(Session.ready_to_serve("ice_shot", Heat.SWING_HEAT, 45) and Session.ready_to_serve("ice_shot", Heat.SWING_HEAT, 70), "green band boundaries")
	check(Session.advance_progress("fire_ring", 30, 0, 3.0, true) == 0, "hot recipe needs heat")
	kitchen._serve()
	check(player.pan_heat._cooking_box.visible and not player.pan_heat._cooking_active, "cooking meter returns to idle after serving")
	check(not player.cooking and inv.dish_count("ice_shot") == 3 and inv.ingredient_count("fruit") == 3, "successful cold cooking")
	check(RunState.cooking_consumed.get("fruit") == 1 and player.pan_heat.value == 0, "consumption recorded and heat spent")
	check(player.staff_ammo_available("ice_shot"), "usable staff ammo")
	kitchen.start(ice)
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	kitchen._input(cancel)
	check(not player.cooking and inv.ingredient_count("fruit") == 3 and player.pan_heat._cooking_box.visible and not player.pan_heat._cooking_active, "explicit Esc cancel preserves ingredients and restores idle meter")
	kitchen.start(ice)
	kitchen._stir()
	kitchen._serve()
	check(inv.dish_count("ice_shot") == 3 and inv.ingredient_count(FoodData.BURNT) == 1, "serving too early yields a failed dish")
	kitchen.start(ice)
	kitchen._stir()
	kitchen._physics_process(6.0)
	kitchen._serve()
	check(inv.dish_count("ice_shot") == 3 and inv.ingredient_count(FoodData.BURNT) == 2, "serving overdone yields a failed dish")
	kitchen.start(Session.match_pair("chili","oil"))
	player.pan_heat.adjust(100)
	kitchen._physics_process(0.0)
	check(inv.ingredient_count("chili") == 3 and inv.ingredient_count(FoodData.BURNT) == 3 and player.pan_heat.wash_left > 0, "actual burn penalty and burnt product")
	player.pan_heat.wash_left = 0.0
	player.pan_heat.value = 0.0
	kitchen.start(Session.match_pair("chili","oil"))
	kitchen._input(left)
	kitchen._physics_process(1.0)
	kitchen._input(left)
	check(player.cooking and not kitchen.job.is_empty() and player.pan_heat._cooking_active, "multiple real left clicks keep recipe and meter active")
	player.invulnerable_time = 0.0
	player.respawn_grace = 0.0
	var before_hp: float = player.health
	player.take_damage(1.0)
	kitchen._physics_process(0.0)
	check(player.health < before_hp and player.cooking and not kitchen.job.is_empty(), "non-lethal damage still applies but keeps cooking")
	kitchen._input(cancel)
	print("Failures: ", fails)
	get_tree().quit(fails)

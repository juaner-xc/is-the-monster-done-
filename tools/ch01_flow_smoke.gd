extends Node
func _ready() -> void:
	for name in ["run_state", "ice_castle_master", "town_curio_shop", "sleigh_ride", "steam_pan_trial", "game", "ground_arrows", "recipe_cook_ui", "travel_kitchen", "snow_opening", "snow_dining_house", "town_resident", "match_girl", "milkfish_hint", "lucky_milkfish", "furnace_aftermath", "furnace_encounter", "furnace_combat", "furnace_rage_form", "enemy", "chapter2/cave_player", "chapter2/dish_combat"]:
		var script = load("res://scripts/" + name + ".gd")
		if script == null or not script.can_instantiate():
			push_error("FAIL " + name)
			get_tree().quit(1)
			return
		print("PASS " + name)
	# State transitions are isolated in this headless process; production saving is disabled.
	RunState.reset_run()
	RunState.magic_recipe_received = true
	RunState.give_item("_dounai_cook_pending")
	var sleigh = load("res://scripts/sleigh_ride.gd").new()
	assert(not sleigh.can_offer_shuttle(), "first cooking gates the shuttle")
	var cook = load("res://scripts/recipe_cook_ui.gd").new()
	cook.dounai_first_cook = true
	RunState.cooking_inventory.add_ingredient("fruit")
	RunState.cooking_inventory.add_ingredient("ice")
	assert(preload("res://scripts/cooking_session.gd").settle(["ice_shot", "ice_shot", "fruit", "ice"], false, "测试", true).ok)
	assert(RunState.has_item("_dounai_first_cooked"), "successful first cooking")
	RunState.take_item("_dounai_cook_pending")
	RunState.windward_stage = 1
	assert(sleigh.can_offer_shuttle(), "invitation unlocks shuttle")
	RunState.give_item("_dounai_shuttle_done")
	assert(not sleigh.can_offer_shuttle(), "shuttle does not replay")
	RunState.coins = 100
	assert(RunState.buy_heat_shot_pack() and RunState.windward_stage == 2)
	assert(RunState.advance_windward(3))
	assert(RunState.advance_windward(4) and RunState.snow_route_unlocked)
	RunState.snow_core_found = true
	assert(RunState.equip_snow_core("staff"))
	assert(is_equal_approx(RunState.snow_core_damage_scale("staff"), 1.2))
	assert(is_equal_approx(RunState.snow_core_damage_scale("pot"), 1.0))
	assert(not RunState.equip_snow_core("pot"), "core cannot be duplicated")
	cook.free()
	sleigh.free()
	print("PASS cooking, shuttle, heat shot, trial, pass, core upgrade")
	get_tree().quit()

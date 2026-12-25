extends "res://scripts/player.gd"


func _final_hall() -> Node:
	if not has_meta("final_hall"):
		return null
	var hall = get_meta("final_hall")
	return hall if is_instance_valid(hall) else null


func _defense_hall() -> Node:
	var hall := _final_hall()
	if hall != null and hall.has_method("is_defense_active") and hall.is_defense_active():
		return hall
	return null


func _pan_cooling_rate() -> float:
	return 7.0


func _uses_ember_charge() -> bool:
	return false


func staff_ammo_available(id: String) -> bool:
	var hall := _defense_hall()
	if hall != null:
		if not (id in ["ice_shot", FoodData.HEAT_SHOT] or DishRules.is_ammo(id)):
			return false
		if hall.battle_dish_count(id) > 0:
			return true
		if id == "ice_shot" and has_meta("final_acts"):
			var controller = get_meta("final_acts")
			return is_instance_valid(controller) and controller.allow_reserve(id)
		return false
	if DishRules.is_ammo(id):
		return super.staff_ammo_available(id)
	if id != "ice_shot":
		return false
	if super.staff_ammo_available(id):
		return true
	if not has_meta("final_acts"):
		return false
	var controller = get_meta("final_acts")
	return is_instance_valid(controller) and controller.allow_reserve(id)


func kitchen_status() -> String:
	var hall := _defense_hall()
	if hall == null:
		return super.kitchen_status()
	if cooking:
		return "备餐中…"
	var id := staff_ammo if staff_mode else (pan_dish if not pan_dish.is_empty() else "fire_ring")
	if id.is_empty():
		return "法杖未装填 · Tab"
	if staff_mode and staff_ammo == "ice_shot" and hall.battle_dish_count("ice_shot") == 0 and staff_ammo_available("ice_shot"):
		return "冰沙弹 · 终宴备用"
	return "%s  × %d" % [FoodData.dish_name(id), hall.battle_dish_count(id)]


func spend_dish(id: String) -> bool:
	var hall := _defense_hall()
	if hall != null:
		if hall.spend_battle_dish(id):
			return true
		if not has_meta("final_acts"):
			return false
		var controller = get_meta("final_acts")
		return is_instance_valid(controller) and controller.allow_reserve(id)
	return super.spend_dish(id)


func _try_steam_pan_heat_shot() -> bool:
	if super._try_steam_pan_heat_shot():
		return true
	if not has_meta("final_acts"):
		return false
	var controller = get_meta("final_acts")
	if is_instance_valid(controller) and controller.try_heat_shot(self, camera):
		_staff_ammo_fired()
		return true
	return false

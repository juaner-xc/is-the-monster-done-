extends "res://scripts/player.gd"


func _pan_cooling_rate() -> float:
	return 7.0


func _uses_ember_charge() -> bool:
	return false

func staff_ammo_available(id: String) -> bool:
	if id != "ice_shot":
		return false
	if super.staff_ammo_available(id):
		return true
	if not has_meta("final_acts"):
		return false
	var controller = get_meta("final_acts")
	return is_instance_valid(controller) and controller.allow_reserve(id)


func kitchen_status() -> String:
	if staff_mode and staff_ammo == "ice_shot" and RunState.cooking_inventory.dish_count("ice_shot") == 0 and staff_ammo_available("ice_shot"):
		return "冰沙弹 · 终宴备用"
	return super.kitchen_status()


func spend_dish(id: String) -> bool:
	if super.spend_dish(id):
		return true
	if not has_meta("final_acts"):
		return false
	var controller = get_meta("final_acts")
	return is_instance_valid(controller) and controller.allow_reserve(id)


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

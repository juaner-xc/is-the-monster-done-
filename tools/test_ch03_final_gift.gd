extends SceneTree
## 临时自检：终宴后不再进后厨，改为从背包随机拿一样东西递给末席。

var hall
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func press() -> void:
	var buttons: Array = hall.actions.get_children().filter(func(n): return n is Button and not n.disabled)
	if not buttons.is_empty():
		buttons[0].pressed.emit()
	await process_frame

func run() -> void:
	var state = root.get_node("RunState")
	var story = root.get_node("Ch02State")
	state.progress_path = "user://tmp_final_gift_test.cfg"
	hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene = hall
	await process_frame
	await process_frame
	hall._finish_cinematic()

	hall._restore_aftermath()
	hall.proof_matched = true
	hall.evidence_step = 3
	hall.core_stable = true
	hall.life_supply_on = true
	story.set_flag("ch03.after_battle_unlocked", true)
	hall._set_phase(hall.Phase.REVEAL)
	check(hall.points.final_boss.visible, "boss point visible in reveal")
	hall.interact("final_boss")
	for i in 3:
		await press()
	check(hall.phase == hall.Phase.FINALE, "truth leads straight to finale: " + str(hall.phase))
	check(hall.points.last_seat.visible, "last seat visible in finale")
	check(not hall.points.has("kitchen"), "kitchen interaction removed")

	state.cooking_inventory.clear()
	state.cooking_inventory.add_ingredient("bread")
	state.cooking_inventory.add_ingredient("cheese")
	state.cooking_inventory.add_dish("dish_pizza")
	var total_before: int = state.cooking_inventory.total_ingredients() + state.cooking_inventory.total_dishes()
	seed(7)
	hall.interact("last_seat")
	await process_frame
	check(hall.seated, "sits at the last seat")
	check(is_instance_valid(hall.gift_item), "gift visual appears")
	var total_after: int = state.cooking_inventory.total_ingredients() + state.cooking_inventory.total_dishes()
	check(total_after == total_before - 1, "one random backpack item taken")
	check(hall.panel_body.text.contains("给。包里翻出来的"), "dialogue names the gift: " + hall.panel_body.text)
	for i in 6:
		await press()
	check(hall.final_resolved, "tasting resolves the ending")
	check(hall.pending_ending == "upright", "ending upright: " + hall.pending_ending)
	check(hall.phase == hall.Phase.FAREWELL, "farewell cinematic starts")

	state.cooking_inventory.clear()
	var fallback: Dictionary = hall._take_random_gift()
	check(String(fallback.name) in ["焦面包边", "雪水"], "empty backpack falls back to pantry: " + String(fallback.name))

	state.cooking_inventory.clear()
	state.cooking_inventory.add_ingredient("bread")
	state.cooking_inventory.add_ingredient("cheese")
	state.cooking_inventory.add_dish("dish_pizza")
	var serverd_names: Array[String] = []
	var pool_ok := true
	for i in 12:
		var ids: Array = state.cooking_inventory.ingredient_ids() + state.cooking_inventory.dish_ids()
		if ids.is_empty():
			state.cooking_inventory.add_ingredient("cheese")
			state.cooking_inventory.add_dish("dish_pizza")
		var before: int = state.cooking_inventory.total_ingredients() + state.cooking_inventory.total_dishes()
		var gift: Dictionary = hall._take_random_gift()
		var after: int = state.cooking_inventory.total_ingredients() + state.cooking_inventory.total_dishes()
		serverd_names.append(String(gift.name))
		if after != before - 1 or not (gift.id in ["bread", "cheese", "dish_pizza"]):
			check(false, "pick out of pool or not consumed: " + str(gift))
			pool_ok = false
			break
	if pool_ok:
		check(true, "repeated picks stay inside the backpack pool: " + "、".join(serverd_names))

	print("FINAL_GIFT failures=", failures)
	quit(failures)

extends Node
const UI = preload("res://scripts/recipe_cook_ui.gd")
var failures := 0
func check(ok: bool, desc: String) -> void:
	if not ok:
		failures += 1
		push_error(desc)
	else:
		print("PASS ", desc)
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var inv := RunState.cooking_inventory
	inv.clear()
	RunState.chapter_mode = true
	RunState.snow_route_unlocked = false
	for id in ["fruit", "ice", "oil"]:
		inv.add_ingredient(id, 3)
	var ui := UI.new()
	add_child(ui)
	ui.open()
	ui._select("fruit")
	ui._select("ice")
	check(inv.ingredient_count("fruit") == 3 and inv.dish_count("ice_shot") == 0, "selection does not consume")
	check(ui._matching_recipe()[1] == "ice_shot", "preview correct")
	await get_tree().process_frame
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://tools/stove_book_preview.png")
	ui._remove_slot(1)
	check(ui._second == "" and inv.ingredient_count("ice") == 3, "remove slot")
	ui._select("ice")
	ui._confirm_cook()
	check(inv.ingredient_count("fruit") == 2 and inv.ingredient_count("ice") == 2 and inv.dish_count("ice_shot") >= 1, "confirm deducts and produces")
	ui.close()
	check(not get_tree().paused, "restores pause")
	await get_tree().process_frame
	var tutorial := UI.new()
	tutorial.dounai_first_cook = true
	add_child(tutorial)
	tutorial.open()
	tutorial._select("fruit")
	tutorial._select("ice")
	tutorial._confirm_cook()
	check(RunState.has_item("_dounai_first_cooked"), "first cooking flag")
	tutorial.close()
	await get_tree().process_frame
	var lake := UI.new()
	lake.choose_dish_directly = true
	add_child(lake)
	lake.open()
	lake._select("oil")
	lake._select("fruit")
	lake._confirm_cook()
	check(inv.ingredient_count("oil") == 3, "lake rejects invalid pair")
	lake.close()
	await get_tree().process_frame
	print("Failures: ", failures)
	get_tree().quit(failures)

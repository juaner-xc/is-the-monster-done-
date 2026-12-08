extends Node
## 临时截图：看第二章 Tab 背包（料理页）与备餐页的排版。用完可删。
## 运行：Godot --path . res://tools/shot_ch02_bag.tscn

const OUT_DIR := "res://ch02_shots"

var scene: Node


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		print("[shot] headless")
		get_tree().quit(1)
		return
	var packed: PackedScene = load("res://scenes/chapter2/volcano_cave.tscn")
	scene = packed.instantiate()
	add_child(scene)
	await get_tree().create_timer(5.0).timeout

	var inv = RunState.cooking_inventory
	for id in ["corn", "mutton", "egg", "potato", "tomato", "rice", "cheese",
			"sausage", "curry", "bread", "berry", "noodle"]:
		inv.add_ingredient(id, 3)
	for id in ["dish_kebab", "dish_curry_rice", "dish_pizza", "dish_corn_tortilla",
			"dish_potato_stew", "dish_corn_soup", "dish_burger", "dish_claypot_rice",
			"dish_tomato_egg", "dish_egg_fried_rice", "dish_borscht", "dish_jam_bread",
			"dish_cold_noodle", "dish_eight_treasure"]:
		inv.add_dish(id, 2)

	var bag = scene.get("travel_backpack")
	if bag == null:
		print("[shot] 没找到 travel_backpack")
		get_tree().quit(1)
		return
	bag.set("chapter", 2)
	bag.call("show_page", "背包", 2)
	await get_tree().create_timer(1.2).timeout
	await _capture("bag_meal")
	bag.call("show_page", "背包", 0)
	await get_tree().create_timer(1.0).timeout
	await _capture("bag_food")
	bag.call("show_page", "备餐")
	await get_tree().create_timer(1.0).timeout
	await _capture("bag_prep")
	get_tree().paused = false
	get_tree().quit(0)


func _capture(shot_name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null:
		print("[shot] 截图失败：", shot_name)
		return
	var path := "%s/%s.png" % [OUT_DIR, shot_name]
	image.save_png(path)
	print("[shot] ", ProjectSettings.globalize_path(path))

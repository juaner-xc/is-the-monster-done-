extends Node
class Closed:
	extends Node
	func is_open() -> bool: return false
	func is_upgrade_open() -> bool: return false
class Hero:
	extends Node
	signal attack_dish_missing
	var travel_combat := false
	var camera = preload("res://scripts/third_person_camera.gd").new()
	var cooking := false
	var health := 100.0
	var staff_mode := false
	var input_latch := false
	var pan_heat: Node
class Host:
	extends Node
	var player := Hero.new()
	var finished := false
	var map_open := false
	var hud := Closed.new()
	var recipe_book := Closed.new()
	var recipe_compose_active := false
	var shelter_dialogue_active := false
	var cinematic_entry := false
	var recipe_arrival_active := false
	func is_snow_objective_obscured() -> bool: return shelter_dialogue_active or cinematic_entry or recipe_arrival_active
func _ready() -> void:
	for path in ["game", "travel_kitchen", "third_person_camera", "snow_dining_house", "player", "chapter2/volcano_cave", "chapter2/cave_player", "final_banquet_hall"]:
		var script := load("res://scripts/"+path+".gd") as Script
		if script == null or not script.can_instantiate():
			push_error("COMPILE FAIL "+path)
			get_tree().quit(1)
			return
		print("COMPILE PASS "+path)
	var host := Host.new()
	add_child(host)
	host.add_child(host.player)
	host.player.add_child(host.player.camera)
	host.add_child(host.hud)
	host.add_child(host.recipe_book)
	var menu = load("res://scripts/travel_kitchen.gd").new()
	host.add_child(menu)
	menu.setup(host, 1)
	var escape := InputEventKey.new()
	escape.pressed = true
	escape.keycode = KEY_ESCAPE
	assert(not menu.handle(escape), "Raw Esc must leave first chance to story input")
	assert(menu.settings_corner != null)
	menu.settings_corner.pressed.emit()
	assert(menu.page == "设置" and get_tree().paused and host.player.process_mode == Node.PROCESS_MODE_PAUSABLE)
	assert(menu.handle(escape))
	assert(menu.page.is_empty() and not get_tree().paused and host.player.process_mode == Node.PROCESS_MODE_INHERIT)
	menu._unhandled_input(escape)
	assert(menu.page == "设置", "Unhandled gameplay Esc opens settings")
	menu._input(escape)
	assert(menu.page.is_empty())
	host.shelter_dialogue_active = true
	menu._unhandled_input(escape)
	assert(menu.page.is_empty(), "Esc during dialogue does not open settings")
	host.shelter_dialogue_active = false
	host.cinematic_entry = true
	menu._unhandled_input(escape)
	assert(menu.page.is_empty(), "Esc during cinematic does not open settings")
	host.cinematic_entry = false
	host.map_open = true
	menu._unhandled_input(escape)
	assert(menu.page.is_empty(), "Esc during map does not open settings")
	print("PASS settings corner, Esc, dialogue, cinematic and map guard")
	get_tree().quit()
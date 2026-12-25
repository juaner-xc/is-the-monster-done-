extends Node

const SLASH_PATH := "res://addons/edgeflux_fx/nodes_3d/edgeflux_slash_3d.gd"

var scene: Node
var player
var frames := 0
var done := false


func _ready() -> void:
	var state := get_node_or_null("/root/Ch02State")
	if state != null:
		state.call("reset")
	RunState.guards = []
	var packed: PackedScene = load("res://scenes/chapter2/volcano_cave.tscn")
	scene = packed.instantiate()
	add_child(scene)
	player = scene.get("player")


func _process(_d: float) -> void:
	if done:
		return
	frames += 1
	if frames <= 6:
		print("DBG startup frame ", frames, " paused=", get_tree().paused)
	if frames < 30:
		return
	done = true
	await _run()
	get_tree().quit(0)


func _fx_nodes(path: String) -> Array:
	var out: Array = []
	for node in get_tree().root.find_children("*", "Node", true, false):
		if node != null and node.get_script() != null and String((node.get_script() as Script).resource_path) == path:
			out.append(node)
	return out


func _run() -> void:
	scene.set("riding", false)
	print("DBG a paused=", get_tree().paused)
	player.movement_locked = false
	player.pan_heat.value = 50.0
	player.basic_damage = 18.0
	player.damage_multiplier = 1.0
	for i in 3:
		await get_tree().physics_frame
		print("DBG b", i, " paused=", get_tree().paused)
	player.load_pan_dish("dish_kebab")
	RunState.cooking_inventory.add_dish("dish_kebab", 2)
	print("DBG c paused=", get_tree().paused)
	player.attack_cooldown = 0.0
	player.skill_cooldown = 0.0
	player.staff_mode = false
	for i in 2:
		await get_tree().physics_frame
		print("DBG d", i, " paused=", get_tree().paused)
	print("DBG pan_dish=", player.pan_dish, " slots=", player.pan_slots, " staff_mode=", player.staff_mode,
		" cooking=", player.cooking, " latch=", player.input_latch, " wash=", player.pan_heat.wash_left,
		" locked=", player.movement_locked, " health=", player.health, " dodge=", player.dodge_time,
		" story=", player.call("_story_holds_fire"), " count=", RunState.cooking_inventory.dish_count("dish_kebab"))
	print("DBG paused=", get_tree().paused, " phys=", player.is_physics_processing(), " mode=", player.process_mode,
		" action=", InputMap.has_action("main_skill"), " icon=", Input.is_action_pressed("main_skill"))
	var ab = get_node_or_null("/root/AchievementBook")
	if ab != null:
		print("DBG achievement open=", ab.call("is_open"))
	var dr = get_node_or_null("/root/DeathRespawn")
	if dr != null:
		print("DBG death active=", dr.get("active"))
	print("DBG map_open=", scene.call("_ch02_map_open"))
	var hub = scene.get("workshop_hub")
	if hub != null:
		print("DBG hub story_ui=", hub.call("is_story_ui_open"))
	var mjh = scene.get("magic_hud")
	print("DBG mjh=", mjh)
	for ch2 in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var scr2 = ch2.get_script()
		if scr2 != null and String(scr2.resource_path).ends_with("hud.gd"):
			print("DBG hud layer ", ch2.get_path(), " visible=", ch2.get("visible"), " is_open=", ch2.call("is_open") if ch2.has_method("is_open") else "?" )
			for c3 in ch2.get_children():
				if c3 is Control:
					print("DBG   hud child ", c3.name, " vis=", c3.visible, " ", c3.get_class())
	var tk = scene.get("travel_backpack")
	if tk != null:
		print("DBG travel_kitchen page='", tk.get("page"), "' paused_before=", tk.get("paused_before"), " shell_vis=", tk.get("shell").visible if tk.get("shell") != null else null)
	for ch in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var scr = ch.get_script()
		print("DBG layer ", ch.get_path(), " script=", scr.resource_path if scr != null else "-", " mode=", ch.process_mode, " visible=", ch.get("visible"))
	for ch in scene.get_children():
		if ch is CanvasLayer:
			var scr = ch.get_script()
			print("DBG canvas ", ch.name, " script=", scr.resource_path if scr != null else "-", " mode=", ch.process_mode)
			for c2 in ch.get_children():
				print("DBG   -> ", c2.name, " ", c2.get_class(), " mode=", c2.process_mode)
	print("DBG before slashes=", _fx_nodes(SLASH_PATH).size())
	player.skill_cooldown = 0.0
	player.attack_cooldown = 0.0
	Input.action_press("main_skill")
	for i in 4:
		await get_tree().physics_frame
		print("DBG frame", i, " slashes=", _fx_nodes(SLASH_PATH).size(), " pan_dish=", player.pan_dish,
			" skill_cd=", player.skill_cooldown, " count=", RunState.cooking_inventory.dish_count("dish_kebab"),
			" held=", player.get("_skill_held"), " wash=", player.pan_heat.wash_left, " latch=", player.input_latch)
	Input.action_release("main_skill")
	await get_tree().physics_frame

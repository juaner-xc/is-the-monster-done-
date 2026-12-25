extends Node

var failures := 0

func check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: ", message)
	else:
		failures += 1
		push_error(message)

func stage(expected: String) -> void:
	check(Ch02Objective.stage().id == expected, "stage " + expected)

func _ready() -> void:
	Ch02State.reset()
	stage("meet")
	var level: Node = load("res://scenes/chapter2/volcano_cave.tscn").instantiate()
	add_child(level)
	await get_tree().process_frame
	var hub: Node = level.get("workshop_hub")
	var blocks: Node = hub.get("_blocks")
	var kitchen: Node = level.get("terrace_b")
	var tent: Node = level.get("tent_marker")
	check(is_instance_valid(kitchen) and is_instance_valid(tent) and is_instance_valid(blocks), "scene initializes")
	Ch02State.set_flag("met_taotao", true)
	Ch02State.set_flag("ch02.crash", true)
	stage("clear")
	check(not blocks.call("_terraces_cleared"), "console locked before repairs")
	Ch02State.set_flag("ch02.area_transport", true)
	stage("station_cart")
	blocks.call("_start_minecart")
	blocks.call("_enable_station_cart")
	check(is_instance_valid(blocks.get("_station_cart_point")), "cart interaction created")
	blocks.call("_check_station_cart")
	check(hub.get("dialogue").call("is_playing"), "return failure dialogue plays")
	hub.get("dialogue").call("stop")
	check(Ch02State.has("ch02.station_cart_checked"), "return failure recorded")
	stage("kitchen")
	kitchen.call("_read_story_record")
	check(hub.get("dialogue").call("is_playing"), "golden recipe discovery dialogue plays")
	hub.get("dialogue").call("stop")
	stage("tent")
	check(RunState.has_item("ch02_wc073_manifest"), "manifest received")
	check(blocks.call("_terraces_cleared"), "no warehouse or energy gate")
	tent.call("_on_door")
	tent.get("_dialogue").call("stop")
	stage("soup")
	tent.call("_on_diary")
	tent.get("_dialogue").call("stop")
	check(Ch02State.has("ch02.diary_read"), "recipe manuscript read")
	tent.call("_on_cook")
	tent.get("_dialogue").call("stop")
	await get_tree().process_frame
	check(tent.get("_soup_stage") == 2, "soup backdraft")
	tent.get("_dialogue").call("stop")
	tent.call("_on_side_valve_turned")
	tent.get("_dialogue").call("stop")
	await get_tree().process_frame
	check(Ch02State.soup_phase == 3, "manual finish after valve")
	tent.call("_on_cook")
	check(tent.get("_dialogue").call("is_playing"), "wish conflict dialogue plays")
	check(not Ch02State.has("ch02.soup_done"), "boss remains locked until dialogue finishes")
	tent.get("_dialogue").call("stop")
	await get_tree().process_frame
	stage("boss")
	check(RunState.has_item("ch02_golden_recipe_page") and RunState.has_item("ch02_magic_research") and RunState.has_item("ch02_warming_lamp"), "three soup rewards")
	check(blocks.call("_tent_ready"), "boss gate unlocked after soup")
	if is_instance_valid(tent.get("_dialogue")): tent.get("_dialogue").call("stop")
	blocks.call("_on_boss_defeated")
	stage("farewell")
	check(not Ch02State.has("ch02.fuel_delivered"), "no fuel task required")
	if hub.get("dialogue").call("is_playing"): hub.get("dialogue").call("stop")
	hub.call("_on_npc_talk", hub.get("_taotao"))
	hub.get("dialogue").call("stop")
	stage("rift")
	check(RunState.has_item("ch02_taotao_farewell_box"), "farewell lunchbox")
	var rift: Node = blocks.get("_rift")
	check(rift.call("get_prompt") == "按 [F] 调查魔力裂隙", "rift manuscript available")
	rift.call("interact", null)
	check(rift.get("_dialogue").call("is_playing"), "rift manuscript dialogue")
	rift.get("_dialogue").call("stop")
	check(rift.call("get_prompt") == "按 [F] 穿过魔力裂隙", "rift accessible after manuscript")
	check(RunState.has_item("ch02_rift_manuscript"), "rift manuscript received")
	check(not Ch02State.has("ch02.return_line_verified"), "no rail task required")
	print("STREAMLINE FAILURES=", failures)
	get_tree().quit(failures)


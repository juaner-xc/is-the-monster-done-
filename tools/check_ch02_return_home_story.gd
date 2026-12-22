extends Node

var fails := 0
func check_stage(expected: String) -> void:
	var actual := String(Ch02Objective.stage().id)
	if expected != actual:
		fails += 1
		push_error("Expected %s, got %s" % [expected, actual])
	else:
		print("PASS stage: ", actual)

func mark(key: String) -> void:
	Ch02State.set_flag(key, true)

func _ready() -> void:
	Ch02State.reset()
	check_stage("meet")
	mark("met_taotao")
	mark("ch02.crash")
	mark("ch02.wrench_taken")
	check_stage("clear")
	mark("ch02.area_transport")
	check_stage("station_cart")
	mark("ch02.station_cart_checked")
	check_stage("warehouse")
	mark("player_has_transport_record")
	check_stage("seekers")
	mark("ch02.golden_learned")
	check_stage("warehouse")
	mark("ch02.has_energy")
	check_stage("kitchen")
	mark("ch02.energy_branch_set")
	check_stage("tent")
	mark("ch02.tent_seen")
	check_stage("soup")
	mark("ch02.diary_read")
	mark("ch02.recipe_found")
	mark("ch02.soup_done")
	check_stage("boss")
	mark("ch02.boss_down")
	check_stage("fuel")
	mark("ch02.fuel_delivered")
	check_stage("farewell")
	mark("ch02.farewell_done")
	check_stage("return_cart")
	mark("player_has_golden_fragment")
	check_stage("return_switch")
	mark("ch02.return_line_verified")
	check_stage("rift")
	mark("ch02.rift_checked")
	check_stage("rift")
	mark("ch02.rift_crossed")
	check_stage("done")
	Ch02State.reset()
	var scene: PackedScene = load("res://scenes/chapter2/volcano_cave.tscn")
	if scene == null:
		fails += 1
	else:
		var level := scene.instantiate()
		add_child(level)
		await get_tree().process_frame
		if level.get("workshop_hub") == null or level.get("objective_hud") == null:
			fails += 1
			push_error("Chapter scene missing hub or HUD")
		else:
			print("PASS chapter scene, hub, and HUD initialized")
			var hub: Node = level.get("workshop_hub")
			var blocks: Node = hub.get("_blocks")
			blocks.call("_start_minecart")
			await get_tree().create_timer(3.2).timeout
			var cart: Node = blocks.get("_minecart")
			var point := cart.get_node_or_null("InspectStationCart") if cart != null else null
			if point == null:
				fails += 1
				push_error("Station cart inspection point missing")
			else:
				mark("ch02.area_transport")
				point.call("interact", null)
				check_stage("warehouse")
				var warehouse: Node = level.get("terrace_c")
				var record := warehouse.get_node_or_null("TransportRecord_0")
				if record == null:
					fails += 1
					push_error("Record interaction missing")
				else:
					record.call("interact", null)
					warehouse.get("_story_dialogue").call("stop")
					check_stage("seekers")
					record.call("interact", null)
					warehouse.get("_story_dialogue").call("stop")
					check_stage("warehouse")
					if not Ch02State.has("ch02.golden_learned"):
						fails += 1
						push_error("Seeker dialogue failed to write flag")
					else:
						print("PASS cart and both real record interactions")
			mark("ch02.boss_down")
			hub.call("_on_boss_defeated")
			hub.get("dialogue").call("stop")
			check_stage("fuel")
			var kitchen: Node = level.get("terrace_b")
			kitchen.call("deliver_fuel")
			check_stage("farewell")
			hub.call("_on_npc_talk", hub.get("_taotao"))
			hub.get("dialogue").call("stop")
			check_stage("return_cart")
			if not RunState.has_item("ch02_taotao_farewell_box"):
				fails += 1
				push_error("Farewell gift missing")
			else:
				print("PASS real rescue and farewell interactions")

	print("CH02 STORY FLOW FAILS=", fails)
	get_tree().quit(fails)

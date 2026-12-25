extends SceneTree

var failures := 0
func _initialize() -> void:
	call_deferred("run")

func check(test: bool, label: String) -> void:
	print("PASS " if test else "FAIL ", label)
	if not test: failures += 1

func run() -> void:
	var rs = root.get_node("RunState")
	var state = root.get_node("Ch02State")
	rs.progress_path = "res://tools/.magic_call_test_%s.cfg" % Time.get_ticks_usec()
	rs.begin_new_adventure("magic-call-test")
	for path in ["res://scripts/chapter2/volcano_cave.gd","res://scripts/final_banquet_hall.gd","res://scripts/magic_call_ui.gd","res://scripts/chapter2/ch02_workshop_hub.gd"]:
		var script = load(path)
		check(script != null and script.can_instantiate(), path)
	var objective = load("res://scripts/chapter2/ch02_objective.gd")
	check(objective.stage().id == "meet", "initial task")
	var milestones = [["met_taotao","clear"],["ch02.area_transport","station_cart"],["ch02.station_cart_checked","warehouse"],["ch02.warehouse_manifest_read","warehouse"],["ch02.warehouse_signature_read","warehouse"],["ch02.ing_warehouse_bread","kitchen"],["ch02.kitchen_record_read","cook"],["ch02.story_cooked","tent"],["ch02.tent_seen","soup"],["ch02.diary_read","soup"],["ch02.soup_done","boss"],["ch02.boss_down","recovery"],["ch02.recovery_checked","farewell"],["ch02.farewell_done","elevator"],["ch02.elevator_used","rift"]]
	for entry in milestones:
		state.set_flag(entry[0],true)
		check(objective.stage().id == entry[1], "task " + entry[0])
	state.queue_magic_call("ch02_call_transport")
	check(state.magic_call_status("ch02_call_transport") == "unseen","locked device no calls")
	state.unlock_magic_communicator()
	state.unlock_magic_communicator()
	check(rs.quest_items.get("ch02_magic_communicator",0)==1,"device granted only once")
	for id in state.MAGIC_CALL_IDS:
		state.queue_magic_call(id)
		check(state.magic_call_status(id)=="pending","pending "+id)
	var packed = load("res://scenes/ui/MagicCallUI.tscn")
	if packed == null:
		quit(1)
		return
	var ui = packed.instantiate()
	root.add_child(ui)
	await process_frame
	var id := "ch02_call_transport"
	var lines = load("res://scripts/taotao_call_lines.gd").get_lines(id)
	ui.call_closed.connect(func(k: String, done: bool):
		if done: state.complete_magic_call(k))
	ui.ring(id)
	check(ui.incoming_id==id and ui.get_node("Incoming").visible,"incoming")
	ui.accept(id,lines)
	await process_frame
	check(ui.is_playing() and paused and ui.get_node("CallWindow").visible,"accept and freeze")
	ui.hang_up()
	check(not paused and state.magic_call_status(id)=="pending","hangup preserves pending")
	ui.accept(id,lines)
	for i in lines.size(): ui._next_line()
	check(not paused and state.magic_call_status(id)=="completed","natural completion and restore")
	state.queue_magic_call(id)
	check(state.magic_call_status(id)=="completed","no repeat")
	rs.save_progress()
	state.flags.clear()
	rs.load_progress()
	state.load_progress()
	check(state.has("magic_communicator_unlocked") and state.magic_call_status(id)=="completed" and state.magic_call_status("ch02_call_evidence")=="pending","save round trip")
	ui.queue_free()
	await process_frame
	# Instantiate the real chapter 2 after clearing the test flags.
	rs.begin_new_adventure("magic-call-scene-test")
	rs.select_chapter("second")
	var cave = load("res://scenes/chapter2/volcano_cave.tscn").instantiate()
	root.add_child(cave)
	current_scene = cave
	for i in 5: await physics_frame
	check(is_instance_valid(cave.find_child("StoryFreightRack",true,false)),"warehouse freight point")
	check(is_instance_valid(cave.find_child("StorySignatureFile",true,false)),"warehouse signature point")
	check(is_instance_valid(cave.find_child("KitchenCookingStation",true,false)),"existing kitchen stove")
	check(is_instance_valid(cave.find_child("TaoTao",true,false)),"existing TaoTao")
	check(cave.workshop_hub._blocks._valves.size()==3 and cave.workshop_hub._blocks._enemies.size()==5,"three original valves and five enemies")
	cave.queue_free()
	await process_frame
	print("MAGIC_CALL_TEST_FAILURES=", failures)
	quit(1 if failures else 0)

extends SceneTree

var hall
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1

func setup() -> void:
	paused = false
	hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene = hall
	await process_frame
	await process_frame
	hall._finish_cinematic()
	hall.new_story.stage = 4
	hall._set_phase(hall.Phase.OFFER)

func press() -> void:
	var buttons: Array = hall.actions.get_children().filter(func(n): return n is Button and not n.disabled)
	if not buttons.is_empty(): buttons[0].pressed.emit()
	await process_frame

func clean() -> void:
	paused = false
	hall.queue_free()
	await process_frame
	await process_frame

func run() -> void:
	root.get_node("RunState").player_name = ""
	root.get_node("Ch02State").flags["magic_communicator_unlocked"] = false
	await setup()
	hall._refuse_transaction()
	for i in 3: await press()
	check(not hall.story_page.visible and hall.life_supply_on,"reject does not show blank page or shut life supply")
	await press()
	check(hall.core_stable and not hall.extraction_on and hall.life_supply_on,"reject isolates extraction")
	hall._finish_cinematic()
	await process_frame
	check(hall.phase == hall.Phase.DEFENSE,"refusal reaches boss")
	hall._finish_defense_story()
	check(hall.phase == hall.Phase.AFTERMATH,"refusal reaches evidence")
	hall.interact("door")
	check(hall.selected_ending == "upright","leaving directly joins the upright ending")
	await clean()
	await setup()
	hall.final_from_shutdown = true
	hall.life_supply_on = false
	hall._start_rebuild()
	hall._process(26.0)
	check(hall.selected_ending == "opening" and not hall.life_supply_on,"repair timeout selects opening")
	await clean()
	await setup()
	hall.final_from_shutdown = false
	hall.core_stable = true
	hall.life_supply_on = true
	hall.extraction_on = false
	hall._restore_aftermath()
	hall.proof_matched = true
	hall.evidence_step = 3
	hall._set_phase(hall.Phase.FINALE)
	hall.interact("last_seat")
	for i in 6: await press()
	check(hall.pending_ending == "upright","refusal plus evidence plus cooking selects upright")
	hall._finish_cinematic()
	await process_frame
	check(hall.selected_ending == "upright","upright credits reached")
	print("CH03 BRANCHES failures=",failures)
	quit(failures)

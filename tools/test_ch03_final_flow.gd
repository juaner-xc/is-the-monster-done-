extends SceneTree

var hall
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1

func press(index := 0) -> void:
	var buttons: Array = hall.actions.get_children().filter(func(n): return n is Button and not n.disabled)
	if index < buttons.size(): buttons[index].pressed.emit()
	await process_frame

func run() -> void:
	# Isolate this smoke test from the player's regular save.
	var state = root.get_node("RunState")
	state.progress_path = "user://ch03_final_smoke.cfg"
	state.player_name = ""
	root.get_node("Ch02State").flags["magic_communicator_unlocked"] = false
	hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene = hall
	await process_frame
	await process_frame
	hall._finish_cinematic()
	hall.interact("final_boss")
	for i in 8: await press()
	check(hall.phase == hall.Phase.INVESTIGATE, "arrival dialogue")
	check(hall.dish_covers.size() == 14, "fourteen dishes retained")
	var previous := 1.0
	for i in [0,2,9,13]:
		var active := 0
		for j in 14:
			if hall.points["banquet_plate_%d" % j].visible: active += 1
		check(active == 1 and hall.points["banquet_plate_%d" % i].visible, "only current key seat %d" % (i+1))
		hall.interact("banquet_plate_%d" % i)
		hall._open_course()
		await create_timer(1.5).timeout
		check(hall.new_story.read_seats.has(i), "opened seat %d" % (i+1))
		check(hall.hall_environment.ambient_light_energy < previous,"light decreases")
		previous = hall.hall_environment.ambient_light_energy
		await press()
		if i == 13:
			await create_timer(1.2).timeout
			check(is_instance_valid(hall.birth_cg_video) and hall.birth_cg_video.is_playing(), "last seat birth CG plays")
			check(hall.cinematic_active and hall.player.process_mode == Node.PROCESS_MODE_DISABLED, "CG locks movement")
			if "--full-cg" in OS.get_cmdline_user_args():
				await create_timer(16.0).timeout
			else:
				hall._finish_last_seat_birth()
				await create_timer(0.9).timeout
			check(not is_instance_valid(hall.birth_cg_layer) and hall.panel.visible, "CG restores dialogue in same scene")
			for j in 3: await press()
	check(hall.new_story.stage == 1 and hall.points.laboratory.visible,"only four seats unlock laboratory")
	check(hall.course_lighting_count == 4,"four lighting steps")
	hall.interact("laboratory")
	await press()
	check(hall.new_story.lab_step == 1,"lab manuscript")
	# Simulate successful result from the existing cooking system, without consuming the player's inventory.
	hall.player.pan_heat.value = 40.0
	await press()
	check(hall.player.cooking and hall.travel_menu.job[1] == "baked_sweet_potato", "shared cooking session starts")
	hall.travel_menu.has_stirred = true
	hall.travel_menu.cook_progress = 55.0
	hall.travel_menu._serve()
	hall.new_story.tick()
	check(hall.new_story.lab_step == 2,"cooking result recognised")
	hall.interact("laboratory")
	await press()
	await press()
	await press()
	await press()
	check(hall.new_story.stage == 2,"experiment finished")
	hall.interact("records")
	await press()
	hall.interact("origin_notes")
	await press()
	await press()
	await press()
	check(hall.new_story.stage == 3 and hall.points.pages.visible,"origin finished")
	# Regression: stand where the old teleport used to put Moxi.
	hall.player.global_position = hall.points.pages.global_position + Vector3(2.8,0.1,1.2)
	hall.player.reset_physics_interpolation()
	var old_host: Vector3 = hall.boss.global_position
	var old_yaw: float = hall.camera.yaw
	hall.interact("pages")
	check(hall.boss.global_position == old_host, "press does not teleport host onto player")
	await press()
	check(hall.boss.global_position == old_host and is_equal_approx(hall.camera.yaw,old_yaw), "press dialogue keeps host and camera in place")
	for i in 6: await press()
	check(hall.phase == hall.Phase.OFFER and hall.points.core.visible,"gold press unlocks core")
	var waiting_position: Vector3 = hall.boss.global_position
	check(waiting_position.distance_to(hall.player.global_position) > 15.0, "host waits far away at core")
	check(waiting_position.distance_to(hall.points.core.global_position) > 7.0, "core host outside interaction range")
	hall.player.global_position = hall.points.core.global_position + Vector3(2.8,0.1,0)
	hall.player.reset_physics_interpolation()
	hall.interact("core")
	check(hall.boss.global_position == waiting_position, "core interaction never teleports host")
	for i in 4: await press()
	await press(0)
	await press()
	await press()
	check(hall.phase == hall.Phase.SHUTDOWN,"accept route requires manual shutdown")
	hall.interact("core")
	for i in 4: await press()
	check(hall.phase == hall.Phase.ENDED and hall.selected_ending == "opening" and not hall.life_supply_on,"accept trade skips repair and reaches greed ending")
	var greed_ending = hall.ending_presentation
	check(is_instance_valid(greed_ending) and greed_ending.ending_id == "opening","greed ending credits start")
	# Cover the boss / evidence / cooking flow through the refusal route.
	if is_instance_valid(greed_ending):
		greed_ending.hide()
		greed_ending.queue_free()
		hall.ending_presentation = null
	hall.selected_ending = ""
	hall._resume_final_choice({})
	await press(1)
	for i in 3: await press()
	await press()
	check(hall.core_stable and not hall.extraction_on and hall.life_supply_on,"refusal keeps life line and isolates extraction")
	hall._finish_cinematic()
	await process_frame
	check(hall.phase == hall.Phase.DEFENSE,"refusal goes to boss")
	hall._on_boss_hit(200.0)
	await process_frame
	await process_frame
	check(hall.pressure_stage == 1 and is_instance_valid(hall.later_acts),"boss phase 2")
	hall._on_boss_hit(200.0)
	await process_frame
	await process_frame
	check(hall.pressure_stage == 2 and is_instance_valid(hall.later_acts),"boss phase 3")
	hall._on_boss_hit(200.0)
	hall.later_acts._tick_act3(3.0)
	await process_frame
	await process_frame
	check(hall.phase == hall.Phase.AFTERMATH and hall.points.memory_box.visible and hall.points.door.visible,"postbattle evidence or leave")
	hall.interact("memory_box")
	await press()
	await press()
	hall.interact("rail")
	await press()
	await press()
	await press()
	check(hall.evidence_step == 2,"two evidence records")
	hall.interact("truth_lamp")
	for child in hall.actions.get_children():
		if child is HSlider: child.value = 50
	await press()
	await press()
	check(hall.phase == hall.Phase.REVEAL and hall.proof_matched,"three evidence records")
	hall.interact("final_boss")
	for i in 3: await press()
	check(hall.phase == hall.Phase.FINALE,"truth leads to the last seat")
	hall.interact("last_seat")
	for i in 6: await press()
	check(hall.final_resolved and hall.pending_ending == "upright","refusal complete ending")
	print("CH03 FINAL FLOW failures=",failures)
	quit(failures)

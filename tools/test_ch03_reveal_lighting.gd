extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1

func run() -> void:
	var hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene = hall
	await process_frame
	await process_frame
	hall._finish_cinematic()
	for cover in hall.dish_covers:
		check(not cover.has_meta("opened") and is_zero_approx(cover.rotation_degrees.x), "lid initially closed")
	hall._set_phase(hall.Phase.INVESTIGATE)
	hall._dim_lights(0)
	await create_timer(1.0).timeout
	var previous: float = hall.hall_environment.ambient_light_energy
	hall.interact("banquet_plate_13")
	hall._open_course()
	check(not hall.dish_covers[13].has_meta("opened"), "final dish cannot be revealed early")
	hall.close_panel()
	for i in hall.COURSES.size():
		hall.interact("banquet_plate_%d" % i)
		check(not hall.dish_covers[i].has_meta("opened") and not hall.panel_photo.visible, "explicit reveal required %d" % i)
		hall._open_course()
		await create_timer(1.45).timeout
		check(hall.new_story.read_seats.has(i) and hall.panel_photo.visible, "memory registered %d" % i)
		check(hall.course_lighting_count == i + 1 and hall.hall_environment.ambient_light_energy < previous, "lighting darker %d" % i)
		check(hall.player.process_mode == Node.PROCESS_MODE_DISABLED, "player locked in reading")
		previous = hall.hall_environment.ambient_light_energy
		hall.close_panel()
		check(hall.player.process_mode != Node.PROCESS_MODE_DISABLED, "player restored")
	hall.interact("banquet_plate_0")
	check(hall.panel_photo.visible and hall.course_lighting_count == 14, "revisit does not dim twice")
	hall.close_panel()
	hall.new_story.read_freight()
	hall.new_story.read_manuscript()
	check(hall.new_story.ready_for_host(), "all memories and evidence unlock host")
	print("REVEAL failures=", failures)
	quit(failures)

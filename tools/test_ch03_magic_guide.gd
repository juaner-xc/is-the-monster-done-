extends SceneTree
var hall
var failures := 0
func _initialize() -> void:
	run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func g() -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_G
	e.pressed = true
	hall._input(e)
	await create_timer(0.40).timeout
func visible_motes() -> int:
	return hall.magic_guide.visible_effect_count()
func run() -> void:
	hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene = hall
	await process_frame
	await process_frame
	hall._finish_cinematic()
	if hall.panel.visible: hall.close_panel()
	hall.player.global_position = Vector3(0,0.14,17)
	await physics_frame
	await g()
	check(hall.guide_target == hall.points.final_boss, "G arrival target")
	check(visible_motes() > 5, "G creates visible trail from foyer")
	print("ARRIVAL PATH ", hall.magic_guide._path)
	hall.map_open = true
	await process_frame
	await process_frame
	check(visible_motes() == 0, "Map hides trail")
	hall.map_open = false
	hall.interact("final_boss")
	for i in 8:
		var buttons: Array = hall.actions.get_children().filter(func(n): return n is Button)
		if buttons.size() > 0: buttons[0].pressed.emit()
	if hall.panel.visible: hall.close_panel()
	hall.player.global_position = Vector3(-4.35,0.14,1)
	await physics_frame
	await g()
	check(hall.guide_target == hall.points[hall.new_story.guide()], "G investigation objective")
	check(visible_motes() > 3, "Investigation trail visible")
	print("INVESTIGATION PATH ", hall.magic_guide._path)
	var path: Array[Vector3] = hall.magic_guide.route_points(Vector3(-4.35,0,1), Vector3(4.35,0,1))
	check(path.size() >= 3, "Routes around long table")
	print("TABLE PATH ", path)
	hall._set_phase(hall.Phase.REVEAL)
	await process_frame
	check(hall.magic_guide.target == null, "Phase change clears guide")
	await g()
	check(hall.guide_target == hall.points.final_boss, "Post-battle guide points to boss, not removed lamp")
	hall._set_phase(hall.Phase.SHUTDOWN)
	hall.player.global_position = Vector3(4.35,0.14,-8.5)
	await physics_frame
	await g()
	check(hall.guide_target == hall.points.core, "Shutdown guide points to main core")
	check(visible_motes() > 3, "Core route trail visible")
	print("CORE PATH ", hall.magic_guide._path)
	print("CH03_GUIDE failures=", failures)
	quit(failures)
extends SceneTree

var hall
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1

func press() -> void:
	var buttons: Array = hall.actions.get_children().filter(func(n): return n is Button)
	if not buttons.is_empty(): buttons[0].pressed.emit()

func run() -> void:
	hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene = hall
	await process_frame
	await process_frame
	hall._finish_cinematic()
	check(hall.opening_seen, "opening returns control")
	hall.interact("final_boss")
	for i in 8: press()
	check(hall.phase == hall.Phase.INVESTIGATE, "arrival leads to investigation")
	check(not hall.points.final_boss.visible, "host locked until clues complete")
	for i in hall.COURSES.size():
		hall.interact("banquet_plate_%d" % i)
		hall._open_course()
		await create_timer(1.4).timeout
		hall.close_panel()
	check(hall.new_story.key_count() == 4, "four key meals registered")
	check(not hall.points.history.visible and not hall.points.laboratory.visible, "old mandatory minigames hidden")
	hall.interact("records")
	hall.close_panel()
	hall.interact("memory_box")
	hall.investigation.compact_menu()
	hall.close_panel()
	check(hall.new_story.menu_found, "optional menu can be found")
	check(hall.new_story.ready_for_host() and hall.points.final_boss.visible, "three evidence groups unlock host")
	hall._start_defense()
	hall._on_boss_hit(200.0)
	await process_frame
	await process_frame
	check(hall.pressure_stage == 1 and is_instance_valid(hall.later_acts), "stage one transitions automatically")
	hall._on_boss_hit(200.0)
	await process_frame
	await process_frame
	check(hall.pressure_stage == 2 and is_instance_valid(hall.later_acts), "stage two transitions automatically")
	hall._on_boss_hit(200.0)
	check(hall.later_acts.ultimate_time >= 0.0, "core defeat triggers awakening")
	hall.later_acts._tick_act3(3.0)
	await process_frame
	await process_frame
	check(hall.phase == hall.Phase.REVEAL and hall.points.final_boss.visible, "battle ends at host, no second investigation")
	hall.interact("final_boss")
	press()
	press()
	press()
	check(hall.menu_delivered, "optional menu delivered to host")
	press()
	press()
	check(hall.phase == hall.Phase.COOKING and hall.points.kitchen.visible, "final dialogue unlocks kitchen")
	hall.interact("kitchen")
	hall._choose_ingredient("bread")
	hall._choose_ingredient("water")
	hall._choose_meal_method()
	hall._begin_meal("煮")
	press()
	check(hall.phase == hall.Phase.FINALE and hall.meal_served and hall.served_meal.get_parent() == hall.player, "free meal carried to table")
	hall.interact("last_seat")
	for i in 6: press()
	check(hall.final_resolved and hall.boss.final_bowl_pose, "last dialogue leads to bowl gesture")
	print("COMPACT_CH03 failures=", failures)
	quit(failures)

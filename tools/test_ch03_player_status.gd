extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	if not ok:
		failures += 1

func settle() -> void:
	for i in 5:
		await process_frame

func run() -> void:
	var hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene = hall
	await settle()
	hall._finish_cinematic()
	hall.close_panel()
	hall._set_phase(hall.Phase.INVESTIGATE)
	await settle()
	hall.objective_hud.refresh()
	await settle()
	check(hall.player_status_frame.visible, "player status visible")
	check(hall.objective_hud.visible, "objective visible")
	var bar: ProgressBar = hall.player_health_bar
	check(is_equal_approx(bar.value, hall.player.health), "initial life matches player")
	hall.player.health = 47.0
	hall.player.health_changed.emit(47.0, hall.player.max_health)
	check(is_equal_approx(bar.value, 47.0) and hall.player_health_label.text.begins_with("47 /"), "life updates")
	var heat = hall.player.pan_heat
	heat.set_cooking_meter_unlocked(true, 45.0, 70.0)
	heat.show_cooking_progress(55.0, 45.0, 70.0, "A longer cooking hint for layout verification", true)
	await settle()
	hall.objective_hud.refresh()
	await settle()
	check(hall.objective_hud.position.y >= hall.player_status_frame.position.y + hall.player_status_frame.size.y + 15.0, "expanded cooking and task do not overlap")
	check(hall.objective_hud._objective.position.x + hall.objective_hud._objective.size.x <= hall.player_status_frame.size.x + 1.0, "task wraps to status width")
	var expanded: float = hall.player_status_frame.size.y
	heat.hide_cooking_progress()
	await settle()
	check(hall.player_status_frame.size.y < expanded, "status shrinks after cooking")
	check(hall.objective_hud.position.y >= hall.player_status_frame.position.y + hall.player_status_frame.size.y + 15.0, "task follows compact status")
	hall.map_open = true
	await settle()
	hall.objective_hud.refresh()
	check(not hall.player_status_frame.visible and not hall.objective_hud.visible, "map hides both")
	print("HUD checks failed: ", failures)
	quit(failures)

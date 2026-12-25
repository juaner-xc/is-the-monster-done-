extends Node
var failures := 0
var player: CavePlayer
var cave: Node
var meter: Control

func _ready() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1

func settle_layout() -> void:
	for i in range(5):
		await get_tree().process_frame

func check_layout(label: String) -> void:
	var last_end := 0.0
	for child in player.status_stack.get_children():
		var control := child as Control
		if not control.visible: continue
		var rect := control.get_global_rect()
		print(control.name, ": ", rect)
		check(rect.position.y >= last_end + 5.0, label + " " + str(control.name) + " spacing")
		last_end = rect.end.y
	check(cave.objective_hud.position.y >= player.status_frame.get_global_rect().end.y + 12.0, label + " task below status")
	check(player.status_stack.get_node_or_null("DishMeter") == null, label + " no separate weapon card")

func run() -> void:
	player = CavePlayer.new()
	add_child(player)
	player.set_physics_process(false)
	meter = preload("res://scripts/magic_meter.gd").new()
	player.status_stack.add_child(meter)
	meter.name = "MagicMeter"
	meter.use_snow_row()
	meter.update_magic(1, 113, 5)
	cave = preload("res://scripts/chapter2/volcano_cave.gd").new()
	cave.player = player
	var objective := Ch02ObjectiveHud.new()
	add_child(objective)
	cave.objective_hud = objective
	player.status_frame.resized.connect(cave._layout_objective_below_status)
	cave._layout_objective_below_status.call_deferred()
	await settle_layout()
	check_layout("locked")
	var y_before := objective.position.y
	player.pan_heat.set_cooking_meter_unlocked(true, 45, 70)
	await settle_layout()
	check_layout("unlocked")
	check(objective.position.y > y_before, "objective shifts on unlock")
	var idle_y := objective.position.y
	player.pan_heat.show_cooking_progress(59, 45, 70, "火候正好 · 右键出餐", true)
	await settle_layout()
	check_layout("cooking")
	check(objective.position.y > idle_y, "objective shifts when active")
	player.pan_heat.hide_cooking_progress()
	await settle_layout()
	check_layout("finished")
	check(is_equal_approx(objective.position.y, idle_y), "objective returns to idle position")
	var root := Control.new()
	add_child(root)
	cave._build_hint_stack(root)
	cave._notice_label.text = "主炉压力正在积累，请靠近任意一侧的阀门并按 F 关闭，防止千席宴炉恢复生命。"
	cave._prompt_label.text = "F 关闭侧阀"
	cave._notice_panel.show()
	cave._prompt_panel.show()
	for resolution in [Vector2(1280, 720), Vector2(780, 650)]:
		root.size = resolution
		await settle_layout()
		var notice_rect: Rect2 = cave._notice_panel.get_global_rect()
		var prompt_rect: Rect2 = cave._prompt_panel.get_global_rect()
		print("Hints ", resolution, " ", notice_rect, " ", prompt_rect)
		check(notice_rect.end.y + 11.0 <= prompt_rect.position.y, "notice above prompt")
		check(prompt_rect.end.y <= resolution.y - 23.0, "bottom safe margin")
		check(notice_rect.position.x >= 0.0 and notice_rect.end.x <= resolution.x, "notice inside view")
	cave._prompt_panel.hide()
	await settle_layout()
	check(cave._notice_panel.get_global_rect().end.y >= root.size.y - 25.0, "notice reflows when prompt hidden")
	cave.free()
	print("HUD_LAYOUT_FAILURES=", failures)
	get_tree().quit(failures)

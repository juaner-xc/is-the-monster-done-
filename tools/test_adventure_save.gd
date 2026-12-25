extends SceneTree
# Isolated persistence test; never writes the player's adventure slot.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var run = root.get_node("RunState")
	var state = root.get_node("Ch02State")
	run.progress_path = "res://tools/.save_test_%s.cfg" % Time.get_ticks_usec()
	run.begin_new_adventure("保存测试")
	run.select_chapter("second")
	run.coins = 37
	run.cooking_inventory.add_ingredient("rice", 4)
	run.completed_chapters.assign(["snow", "second"])
	run.second_checkpoint = {"name": "中央广场", "position": Vector3(1, 2, 3)}
	state.set_flag("ch02.valves_closed", 2)
	state.set_flag("ch02.line_kills", 4)
	run.save_progress()
	run.coins = 0
	run.cooking_inventory.clear()
	run.second_checkpoint.clear()
	state.flags.clear()
	run.load_progress()
	state.load_progress()
	var ok: bool = run.coins == 37 and run.cooking_inventory.ingredient_count("rice") == 4 and state.get_flag("ch02.valves_closed") == 2 and state.get_flag("ch02.line_kills") == 4 and run.chapter_id == "second" and run.completed_chapters.has("second") and run.second_checkpoint.get("position") == Vector3(1, 2, 3)
	print("SAVE_ROUND_TRIP: ", ok)
	run.coins = 99
	run.save_progress()
	var corrupt := FileAccess.open(run.progress_path, FileAccess.WRITE)
	corrupt.store_string("[invalid")
	corrupt.close()
	run.load_progress()
	state.load_progress()
	var backup_ok: bool = run.coins == 37 and state.get_flag("ch02.line_kills") == 4
	print("SAVE_BACKUP_RECOVERY: ", backup_ok)
	var compile_ok := true
	for file in ["res://scripts/chapter2/volcano_cave.gd", "res://scripts/study_front_end.gd", "res://scripts/travel_kitchen.gd", "res://scripts/game.gd"]:
		var script = load(file)
		compile_ok = compile_ok and script != null and script.can_instantiate()
	print("SAVE_DEPENDENCY_PARSE: ", compile_ok)
	run.begin_new_adventure("新旅程")
	var reset_ok: bool = state.flags.is_empty() and run.second_checkpoint.is_empty() and run.completed_chapters.is_empty() and run.coins == 0
	print("SAVE_NEW_GAME_RESET: ", reset_ok)
	run.select_chapter("second")
	state.set_flag("met_taotao", true)
	state.set_flag("ch02.crash", true)
	run.second_checkpoint = {"name": "火山工坊入口", "position": Vector3(-39, 0.7, 30)}
	run.save_progress()
	var load_error := change_scene_to_file("res://scenes/chapter2/volcano_cave.tscn")
	var resume_ok := false
	if load_error == OK:
		await scene_changed
		for i in range(8):
			await physics_frame
		var cave = current_scene
		var hero = cave.get("player")
		resume_ok = hero != null and not cave.get("riding") and hero.global_position.distance_to(Vector3(-39, 0.7, 30)) < 5.0
	print("SAVE_CHECKPOINT_RESUME: ", resume_ok)
	var path: String = ProjectSettings.globalize_path(run.progress_path)
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	quit(0 if ok and reset_ok and backup_ok and compile_ok and resume_ok else 1)


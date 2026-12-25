extends SceneTree

var hall
var failures := 0
var run_state
var flags
var isolated_path: String

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1

func new_hall() -> void:
	hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene = hall
	await process_frame
	await process_frame

func clean() -> void:
	paused = false
	hall.queue_free()
	await process_frame
	await process_frame

func run() -> void:
	run_state = root.get_node("RunState")
	flags = root.get_node("Ch02State")
	# Use a separate temporary adventure, never the player's save.
	isolated_path = OS.get_environment("TEMP").path_join("naiwa_greed_test_%d.cfg" % OS.get_process_id())
	run_state.progress_path = isolated_path
	run_state.player_name = "测试奶蛙"
	flags.flags.clear()
	flags.flags["ch02.recipe_found"] = true
	run_state.completed_chapters.assign(["snow","second"])
	run_state.coins = 77
	await new_hall()
	hall._finish_cinematic()
	hall.new_story.stage = 4
	hall.new_story.read_seats = {0:true,2:true,9:true,13:true}
	hall.new_story.restored_memories = hall.new_story.read_seats.duplicate()
	hall._set_phase(hall.Phase.OFFER)
	hall._offer_choices()
	hall.final_from_shutdown = true
	hall.life_supply_on = false
	hall._start_rebuild()
	hall._process(26.0)
	check(hall.selected_ending == "opening", "Original A triggered")
	var layer = hall.ending_presentation
	check(layer.finished and layer.credits_page.name == "EndingSummary" and not is_instance_valid(layer.greed_screen), "Opening ending card shown first")
	check(layer.get("skip") == null and layer.get("still") == null, "Recap removed")
	layer.credits_page.action.pressed.emit()
	await process_frame
	check(is_instance_valid(layer.greed_screen) and layer.credits_page.name == "EndingSummary", "Ending card jumps straight to greed UI")
	await create_timer(1.8,true).timeout
	check(is_instance_valid(layer.greed_screen) and layer.greed_buttons.size() == 2 and not layer.greed_buttons[1].disabled, "Greed UI and buttons")
	layer.greed_buttons[1].pressed.emit()
	await process_frame
	check(hall.phase == hall.Phase.OFFER and hall.selected_ending.is_empty() and hall.panel_title.text == "最后的交易", "Direct re-selection")
	check(not paused and hall.panel.visible and hall.actions.get_child_count() == 2, "Original choice modal ready")
	check(hall.life_supply_on and hall.extraction_on and not hall.core_stable and hall.repair_left == 0.0 and not hall.story_page.visible, "Branch state reset")
	check(not flags.has("journey.ending") and not run_state.completed_chapters.has("third") and flags.has("ch02.recipe_found") and run_state.coins == 77, "Old ending cleared, earlier progress preserved")
	check(hall.new_story.read_seats.size() == 4 and flags.flags.has(hall.RESELECT_CHECKPOINT), "Third chapter choice checkpoint retained")
	var disk := ConfigFile.new()
	check(disk.load(isolated_path) == OK, "Retry checkpoint written to isolated disk save")
	var stored: Dictionary = disk.get_value("chapter2", "flags", {})
	check(stored.has(hall.RESELECT_CHECKPOINT) and not stored.has("journey.ending"), "Disk save has no old ending")
	await clean()
	run_state.load_progress()
	flags.load_progress()
	await new_hall()
	await process_frame
	check(hall.phase == hall.Phase.OFFER and hall.panel.visible and hall.new_story.read_seats.size() == 4, "Resume choice checkpoint without intro")
	var buttons = hall.actions.get_children()
	buttons[1].pressed.emit()
	for i in 3:
		hall.actions.get_child(0).pressed.emit()
	check(hall.panel_title.text == "主核心记录" and hall.life_supply_on and not hall.final_from_shutdown, "Reject branch remains usable")
	hall._ending("upright")
	layer = hall.ending_presentation
	layer._show_credits()
	check(not layer.reselect_callback.is_valid() and not is_instance_valid(layer.greed_screen), "Other ending has no greed interaction")
	check(not flags.flags.has(hall.RESELECT_CHECKPOINT), "New ending clears retry checkpoint")
	await clean()
	await new_hall()
	hall._finish_cinematic()
	hall._ending("opening")
	layer = hall.ending_presentation
	layer.credits_page.action.pressed.emit()
	await create_timer(1.8,true).timeout
	layer.greed_buttons[0].pressed.emit()
	await process_frame
	await process_frame
	check(run_state.chapter_id == "snow" and run_state.completed_chapters.is_empty() and flags.flags.is_empty() and run_state.coins == 0, "Restart uses original new-adventure reset")
	check(run_state.player_name == "测试奶蛙", "Restart preserves profile name")
	check(is_instance_valid(current_scene) and current_scene.scene_file_path == "res://scenes/entry_prologue.tscn", "Restart opens original prologue")
	check(disk.load(isolated_path) == OK and disk.get_value("journey","chapter") == "snow", "New adventure written to isolated save")
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(isolated_path + suffix): DirAccess.remove_absolute(isolated_path + suffix)
	print("GREED TEST failures=", failures)
	quit(failures)

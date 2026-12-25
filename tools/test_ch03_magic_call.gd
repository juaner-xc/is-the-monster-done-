extends SceneTree

var failures := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	if not ok: failures += 1
func run() -> void:
	var rs = root.get_node("RunState")
	var state = root.get_node("Ch02State")
	rs.progress_path = "res://tools/.magic_hall_test_%s.cfg" % Time.get_ticks_usec()
	rs.begin_new_adventure("chapter3-no-call-test")
	rs.select_chapter("third")
	state.unlock_magic_communicator()
	state.flags["taotao_call_03_boss"] = "pending"
	state.flags["taotao_call_04_ending"] = "pending"
	var hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene = hall
	for i in 5: await process_frame
	if hall.cinematic_active: hall._finish_cinematic()
	for i in 5: await process_frame
	check(get_nodes_in_group("magic_call_active").is_empty() and get_nodes_in_group("magic_call_gate").is_empty(),"no arrival call")
	hall._start_defense()
	check(hall.phase==hall.Phase.DEFENSE and get_nodes_in_group("magic_call_gate").is_empty(),"legacy pending call cannot block battle")
	hall._ending("upright")
	check(is_instance_valid(hall.ending_presentation) and state.get_flag("journey.ending")=="upright","ending begins immediately")
	var ending = hall.ending_presentation
	ending._after_recap()
	check(ending.get("reunion") == null and ending.credits_page != null and ending.credits_page.name == "EndingSummary" and get_nodes_in_group("magic_call_active").is_empty(),"upright lands straight on ending card without epilogue or call")
	check(ending.finished,"upright ending summary is ready")
	print("HALL_MAGIC_CALL_FAILURES=",failures)
	quit(1 if failures else 0)

extends Node3D
const Aftermath = preload("res://scripts/furnace_aftermath.gd")
const Film = preload("res://scripts/icefield_collapse_cutscene.gd")
const Pass = preload("res://scripts/snow_pass_landscape.gd")
var snow_town: Node
var furnace_encounter: Node
var shakes := 0
func _on_camera_shake_requested(_amount: float, _seconds: float) -> void:
	shakes += 1
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")
func run() -> void:
	RunState.reset_run()
	RunState.snow_core_found = true
	var actor := Node3D.new()
	add_child(actor)
	actor.global_position = Pass.PASS + Vector3(0, 0, 8)
	var ui := Aftermath.new()
	ui.configure(actor, null)
	add_child(ui)
	ui._equip_core("pot")
	var film := ui.get_node_or_null("IcefieldCollapseCutscene")
	assert(film != null and get_tree().paused and ui._collapse_cinematic_playing)
	assert(film._demo.sequence.timeline.is_playing() and film._demo.sequence.timeline.current_animation == "collapse")
	var start_position := actor.global_position
	ui._start_ending()
	assert(not ui.ending, "tunnel cannot bypass collapse film")
	film._demo.sequence.timeline.advance(20.1)
	for i in 3: await get_tree().process_frame
	assert(not ui._collapse_cinematic_playing and not get_tree().paused and ui._collapse_started)
	assert(actor.global_position == start_position and RunState.snow_core_use == "pot")
	assert(shakes == 1 and ui.get_node_or_null("IcefieldCollapseCutscene") == null)
	ui._start_collapse()
	assert(ui.get_node_or_null("IcefieldCollapseCutscene") == null, "collapse must not replay")
	var skip_film := Film.new()
	add_child(skip_film)
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	skip_film._input(esc)
	assert(not get_tree().paused and skip_film._done)
	print("COLLAPSE_RECONNECT_OK original timeline, gate, natural finish, preserved player and core, single play, Esc skip")
	get_tree().quit()

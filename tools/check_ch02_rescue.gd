extends Node
const AUDIO = preload("res://scripts/chapter2/ch02_audio.gd")
var fails := 0
func check(ok: bool, description: String) -> void:
	if not ok:
		fails += 1
		push_error(description)
	else:
		print("PASS ", description)

func _ready() -> void:
	Ch02State.reset()
	var level := load("res://scenes/chapter2/volcano_cave.tscn").instantiate() as Node3D
	add_child(level)
	await get_tree().process_frame
	var hub := level.get("workshop_hub") as Node3D
	var wrench := hub.find_child("TrackWrench", true, false) as Node3D
	check(wrench != null and not wrench.visible and not wrench.is_in_group("interactable"), "wrench hidden before incident")
	hub.call("_on_npc_talk", hub.get("_taotao"))
	var dialogue: Node = hub.get("dialogue")
	for i in Ch02Lines.taotao_first().size():
		dialogue.call("_next_line")
	check(Ch02State.has("ch02.crash"), "incident flag")
	check(wrench.visible and wrench.is_in_group("interactable"), "wrench available after incident")
	var voice := hub.get_node_or_null("RescueVoice") as AudioStreamPlayer
	check(voice != null and voice.stream != null and voice.playing, "Chinese voice started by rescue line")
	var impact := AUDIO.stream_for("dock_collapse")
	check(impact != null and impact.get_length() > 2.0, "collapse sound available")
	var player: Node3D = hub.get("player")
	player.global_position = wrench.global_position + Vector3(0, -1.0, 1.0)
	player.call("_update_focus")
	check(player.call("get_focus") == wrench, "wrench takes priority over cart props")
	player.call("_try_interact")
	check(Ch02State.has("ch02.wrench_taken"), "F interaction records wrench")
	check(Ch02Objective.stage().id == "clear", "objective advances to valves")
	await get_tree().process_frame
	check(not is_instance_valid(wrench), "picked wrench removed")
	Ch02State.reset()
	get_tree().quit(fails)

extends SceneTree
class Host extends Node3D:
	var player := Node3D.new()
	func _terrain_height(_x: float, _z: float) -> float:
		return 0.0
	func can_use_snow_side_activity() -> bool:
		return false
func _initialize() -> void:
	call_deferred("_verify")
func _verify() -> void:
	var host := Host.new()
	root.add_child(host)
	host.add_child(host.player)
	var controller = load("res://scripts/snow_gift_penguins.gd").new()
	controller.host = host
	host.add_child(controller)
	if controller._voice_players.size() != 6:
		push_error("Missing voice players")
		quit(1)
		return
	for voice in controller._voice_players:
		if voice.stream == null:
			push_error("Greeting MP3 missing")
			quit(1)
			return
	host.player.global_position = controller._birds[0].global_position + Vector3(3,0,0)
	controller._update_greetings(0.1)
	if not controller._greet_inside[0] or not controller._voice_players[0].playing:
		push_error("Approach did not trigger voice")
		quit(1)
		return
	var remaining: float = controller._greet_cooldowns[0]
	controller._update_greetings(0.2)
	if controller._greet_cooldowns[0] >= remaining:
		push_error("Voice retriggered while nearby")
		quit(1)
		return
	host.player.global_position = controller._birds[0].global_position + Vector3(7,0,0)
	controller._update_greetings(3.5)
	if controller._greet_inside[0]:
		push_error("Voice did not re-arm outside radius")
		quit(1)
		return
	controller._voice_players[0].stop()
	host.player.global_position = controller._birds[0].global_position + Vector3(3,0,0)
	controller._update_greetings(0.1)
	if not controller._voice_players[0].playing:
		push_error("Reapproach did not trigger voice")
		quit(1)
		return
	print("PASS: six voice players, approach, cooldown, exit, reapproach")
	quit(0)

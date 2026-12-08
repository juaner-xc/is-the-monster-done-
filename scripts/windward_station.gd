extends Node3D

@onready var _skiff: Node3D = $Skiff
@onready var _record_prompt: Label3D = $RecordPrompt
@onready var _hover_y: float = _skiff.position.y

var _hover_time := 0.0


func _process(delta: float) -> void:
	_hover_time += delta
	_skiff.position.y = _hover_y + sin(_hover_time * 2.0) * 0.12
	_skiff.rotation.z = sin(_hover_time * 1.3) * 0.035
	_record_prompt.visible = _can_read(get_tree().current_scene)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or event.is_echo():
		return
	var game := get_tree().current_scene
	if not _can_read(game):
		return
	get_viewport().set_input_as_handled()
	game.hud.show_notice("旧试飞记录 · 热汤一遇上雪，锅底便冒白汽。第三次试飞，它终于升离了甲板。")


func _can_read(game: Node) -> bool:
	if game == null or not game.has_method("can_use_snow_side_activity"):
		return false
	var player := game.get("player") as Node3D
	if not is_instance_valid(player):
		return false
	var local_player := to_local(player.global_position)
	return local_player.distance_to(Vector3(1.11, 0.0, 5.0)) < 1.7 \
		and local_player.z > 4.1 and game.can_use_snow_side_activity()

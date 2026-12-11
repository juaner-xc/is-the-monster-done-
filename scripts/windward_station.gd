extends Node3D

@onready var _record_prompt: Label3D = $RecordPrompt


func _process(_delta: float) -> void:
	_record_prompt.visible = _can_read(get_tree().current_scene)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or event.is_echo():
		return
	var game := get_tree().current_scene
	if not _can_read(game):
		return
	get_viewport().set_input_as_handled()
	game.hud.show_notice("旧试飞记录 · 热弹打到雪面会冒白汽。给锅里加干柴，或者加热甲板的三处喷口，就能积起足够的蒸汽。")


func _can_read(game: Node) -> bool:
	if game == null or not game.has_method("can_use_snow_side_activity"):
		return false
	var player := game.get("player") as Node3D
	if not is_instance_valid(player):
		return false
	var local_player := to_local(player.global_position)
	return local_player.distance_to(Vector3(1.11, 0.0, 5.0)) < 1.7 \
		and local_player.z > 4.1 and game.can_use_snow_side_activity()

extends "res://scripts/snow_quest_tracker.gd"
## Third chapter uses the same feathered tracker as Chapter 1 and 2,
## but reads only the banquet state.
signal stage_changed(id: String)
const CH03_OBJECTIVE := preload("res://scripts/ch03_objective.gd")
var hall
var _last_id := ""
var _timer := 0.0

func _ready() -> void:
	name = "Ch03Objective"
	position = Vector2(26, 204)
	warm_theme = true
	super._ready()
	refresh()

func refresh() -> void:
	if not is_instance_valid(hall):
		hide()
		return
	var data: Dictionary = CH03_OBJECTIVE.stage(hall)
	var lines: Array = data.get("lines", [])
	var id := String(data.get("id", ""))
	var action := String(lines[0]) if not lines.is_empty() else ""
	show_objective(String(data.get("title", "")), action)
	visible = not action.is_empty() and hall._show_player_status()
	if visible:
		set_tracker_width(size.x)
	if id != _last_id:
		_last_id = id
		stage_changed.emit(id)

func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.25
		refresh()

func flash_update() -> void:
	refresh()
	if _transition != null and _transition.is_valid():
		_transition.kill()
	_set_marker_color(PULSE)
	_objective.modulate.a = 1.0
	_transition = create_tween()
	_transition.tween_method(_set_marker_color, PULSE, _theme_gold(), 0.58)

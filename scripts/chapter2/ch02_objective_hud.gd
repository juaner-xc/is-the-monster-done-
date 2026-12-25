class_name Ch02ObjectiveHud
extends "res://scripts/snow_quest_tracker.gd"
## 与雪原共用任务提示样式，任务数据仍只读第二章旗标。
signal stage_changed(id: String)
const OBJECTIVE := preload("res://scripts/chapter2/ch02_objective.gd")
var _last_id := ""
var _timer := 0.0
var _last_stage: Dictionary = {}

func _ready() -> void:
	warm_theme = true
	super._ready()
	refresh()

func refresh() -> void:
	var stage: Dictionary = OBJECTIVE.stage()
	if stage == _last_stage:
		return
	_last_stage = stage.duplicate(true)
	var id := String(stage.get("id", ""))
	var lines: Array = stage.get("lines", [])
	# 和第一章相同：任务名 + 一条当前行动，不展示地点副标题或后续任务。
	var action := String(lines[0]) if not lines.is_empty() else ""
	show_objective(String(stage.get("title", "")), action)
	if id != _last_id:
		_last_id = id
		stage_changed.emit(id)

func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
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

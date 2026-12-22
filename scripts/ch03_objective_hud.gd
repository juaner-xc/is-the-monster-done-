extends "res://scripts/chapter2/ch02_objective_hud.gd"
## Same task-card layout and update motion as Chapter 2, recolored for the banquet.
## The parent class is unchanged; this instance reads only the third chapter.

const CH03_OBJECTIVE := preload("res://scripts/ch03_objective.gd")
const BANQUET_GOLD := Color("d6b16c")
const BANQUET_IVORY := Color("fff2d9")
const BANQUET_MUTED := Color("dac5a7")
const FONT := preload("res://assets/ui/arcane_ui_font.tres")

var hall
var _snapshot: Dictionary = {}
var _flash_tween: Tween


func _ready() -> void:
	name = "Ch03Objective"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(26, 204)
	custom_minimum_size = Vector2(330, 0)
	size = Vector2(330, 132)
	_build()
	theme.default_font = FONT
	var skin := _panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	skin.bg_color = Color(0.09, 0.065, 0.045, 0.89)
	skin.border_color = Color("bd965acc")
	skin.set_corner_radius_all(8)
	_panel.add_theme_stylebox_override("panel", skin)
	_title.add_theme_color_override("font_color", BANQUET_IVORY)
	_where.add_theme_color_override("font_color", BANQUET_GOLD)
	_flash.add_theme_color_override("font_color", BANQUET_GOLD)
	_side_box.hide()
	_set_mouse_ignored(self)
	refresh()


func _set_mouse_ignored(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_set_mouse_ignored(child)


func refresh() -> void:
	if not is_instance_valid(hall):
		hide()
		return
	var data: Dictionary = CH03_OBJECTIVE.stage(hall)
	var can_show: bool = not data.is_empty() and not hall.cinematic_active and not hall.map_open and not hall.design_view and not hall.panel.visible and hall.travel_menu.page.is_empty() and not get_tree().paused
	visible = can_show
	if data == _snapshot:
		return
	_snapshot = data.duplicate(true)
	_panel.visible = not data.is_empty()
	if data.is_empty():
		return
	var id := String(data.get("id", ""))
	_title.text = String(data.get("title", ""))
	_where.text = String(data.get("where", ""))
	_where.visible = not _where.text.is_empty()
	for child in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	for row in data.get("lines", []):
		var label := Label.new()
		label.text = "· " + String(row)
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", BANQUET_MUTED)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lines.add_child(label)
	if id != _last_id:
		_last_id = id
		stage_changed.emit(id)
		flash_update()


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.12
	refresh()


func flash_update() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash.modulate.a = 1.0
	_flash_tween = create_tween()
	_flash_tween.tween_interval(1.4)
	_flash_tween.tween_property(_flash, "modulate:a", 0.0, 0.6)

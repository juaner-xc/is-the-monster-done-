class_name Ch02ObjectiveHud
extends Control
## 左上角任务卡：上半区主线（标题 + 目标行，可带计数），下半区支线（缩进、小一号字）。
## 只读 Ch02Objective.stage() / side()，不改任何旗标；阶段变化时闪一下「任务更新」。
## 分两栏是为了「做支线不能把主线顶掉」：陶陶卡阀的时候，
## 「去主炉控制区」仍然在第一位，支阀只是挂在它下面。

signal stage_changed(id: String)

const OBJECTIVE := preload("res://scripts/chapter2/ch02_objective.gd")
const CREAM := Color("fff2cf")
const MUTED := Color("bfa98d")
const SIDE := Color("bfa992")
const ORANGE := Color("f28b2f")

var _panel: PanelContainer
var _title: Label
var _where: Label
var _lines: VBoxContainer
var _side_box: VBoxContainer
var _side_title: Label
var _side_lines: VBoxContainer
var _flash: Label
var _last_id := ""
var _last_side_id := ""
var _timer := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 任务卡排在魔力条和进度提示下方。
	position = Vector2(26.0, 204.0)
	custom_minimum_size = Vector2(330.0, 132.0)
	size = Vector2(330.0, 132.0)
	_build()
	refresh()


func _build() -> void:
	var hud_theme := Theme.new()
	hud_theme.default_font_size = 17
	theme = hud_theme

	_panel = PanelContainer.new()
	_panel.position = Vector2.ZERO
	_panel.custom_minimum_size = Vector2(330.0, 0.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.06, 0.04, 0.88)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.95, 0.55, 0.18, 0.85)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 12.0
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_panel.add_child(box)

	var tag := Label.new()
	tag.text = "任 务"
	tag.add_theme_font_size_override("font_size", 14)
	tag.add_theme_color_override("font_color", Color(0.85, 0.72, 0.55))
	box.add_child(tag)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 19)
	_title.add_theme_color_override("font_color", CREAM)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_title)

	# 方位行：地图是手绘的，不按比例，所以只写「往哪边走」不写距离。
	_where = Label.new()
	_where.add_theme_font_size_override("font_size", 14)
	_where.add_theme_color_override("font_color", Color(0.98, 0.62, 0.30))
	_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_where)

	_lines = VBoxContainer.new()
	_lines.add_theme_constant_override("separation", 2)
	box.add_child(_lines)

	# 支线区：一条细分割线 + 「支 线」小标 + 缩进的小一号字。
	# 不用另起面板，是因为它必须跟着主线卡走：主线换了，支线还在原地。
	_side_box = VBoxContainer.new()
	_side_box.add_theme_constant_override("separation", 3)
	_side_box.visible = false
	box.add_child(_side_box)

	var rule := ColorRect.new()
	rule.color = Color(0.95, 0.55, 0.18, 0.26)
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side_box.add_child(rule)

	var side_tag := Label.new()
	side_tag.text = "支 线"
	side_tag.add_theme_font_size_override("font_size", 13)
	side_tag.add_theme_color_override("font_color", Color(0.82, 0.69, 0.52))
	_side_box.add_child(side_tag)

	_side_title = Label.new()
	_side_title.add_theme_font_size_override("font_size", 16)
	_side_title.add_theme_color_override("font_color", Color(0.93, 0.86, 0.76))
	_side_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side_box.add_child(_side_title)

	_side_lines = VBoxContainer.new()
	_side_lines.add_theme_constant_override("separation", 2)
	_side_box.add_child(_side_lines)

	_flash = Label.new()
	_flash.text = "任务更新"
	_flash.position = Vector2(2.0, -24.0)
	_flash.add_theme_font_size_override("font_size", 16)
	_flash.add_theme_color_override("font_color", ORANGE)
	_flash.modulate.a = 0.0
	add_child(_flash)


func refresh() -> void:
	var stage: Dictionary = OBJECTIVE.stage()
	var id := String(stage.get("id", ""))
	_title.text = String(stage.get("title", ""))
	_where.text = String(stage.get("where", ""))
	_where.visible = _where.text != ""
	for child in _lines.get_children():
		child.queue_free()
	var rows: Array = stage.get("lines", [])
	for row in rows:
		var label := Label.new()
		label.text = "· " + String(row)
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", MUTED)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lines.add_child(label)
	_panel.visible = String(stage.get("title", "")) != ""

	# 支线独立一栏：只换自己那几行，不碰上面的主线
	var side: Dictionary = OBJECTIVE.side()
	var side_id := String(side.get("id", ""))
	for child in _side_lines.get_children():
		child.queue_free()
	_side_box.visible = side_id != ""
	if side_id != "":
		_side_title.text = String(side.get("title", ""))
		for row in side.get("lines", []):
			var label := Label.new()
			label.text = "  · " + String(row)
			label.add_theme_font_size_override("font_size", 15)
			label.add_theme_color_override("font_color", SIDE)
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_side_lines.add_child(label)

	if id != _last_id or side_id != _last_side_id:
		if id != _last_id:
			stage_changed.emit(id)
		_last_id = id
		_last_side_id = side_id
		_flash.modulate.a = 1.0
		var tween := create_tween()
		tween.tween_interval(1.4)
		tween.tween_property(_flash, "modulate:a", 0.0, 0.6)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.25
	refresh()


## 给外部一个「刚发生了什么，看一眼任务卡」的提示口
func flash_update() -> void:
	_flash.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(1.4)
	tween.tween_property(_flash, "modulate:a", 0.0, 0.6)

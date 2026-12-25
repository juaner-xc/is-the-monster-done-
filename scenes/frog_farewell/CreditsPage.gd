extends Control
## A simple text-only page, shared by the independent credits scenes.
signal completed
@export var heading := ""
@export_multiline var body := ""
@export var footer := ""
@export var action_text := "继续"
var action: Button

func _ready() -> void:
	var black := ColorRect.new()
	black.color = Color("0d0b0b")
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = minf(720.0, maxf(100.0, size.x - 64.0))
	column.add_theme_constant_override("separation", 26)
	center.add_child(column)
	resized.connect(func(): column.custom_minimum_size.x = minf(720.0, maxf(100.0, size.x - 64.0)))
	_add_label(column, heading, 36, Color("e8c889"))
	_add_label(column, body, 24, Color("f2e8d6"))
	_add_label(column, footer, 24, Color("e8c889"))
	action = Button.new()
	action.text = action_text
	action.custom_minimum_size = Vector2(240, 46)
	action.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(action)
	action.pressed.connect(func(): completed.emit())

func _add_label(parent: Control, words: String, font_size: int, tint: Color) -> void:
	if words.is_empty():
		return
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)

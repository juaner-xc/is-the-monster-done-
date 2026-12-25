extends Control

const SnowGuide := preload("res://scripts/ground_arrows.gd")
const TEXT_FONT := preload("res://assets/ui/arcane_ui_font.tres")
const GOLD := Color("f6dca3")
const PULSE := Color("fff3d1")
const IVORY := Color("f7f2e8")

var warm_theme := false
var _title: Label
var _objective: Label
var _backing: ColorRect
var _marker_color := GOLD
var _marker_strokes := SnowGuide.snowflake_strokes()
var _transition: Tween

func _theme_gold() -> Color:
	return Color("f3bd79") if warm_theme else GOLD


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(358, 66)
	_marker_color = _theme_gold()
	var shade := ColorRect.new()
	_backing = shade
	var feather := Shader.new()
	feather.code = """
shader_type canvas_item;
uniform vec3 shade_color : source_color = vec3(0.12, 0.17, 0.22);

void fragment() {
	float horizontal = smoothstep(0.0, 0.04, UV.x) * (1.0 - smoothstep(0.52, 1.0, UV.x));
	float vertical = smoothstep(0.0, 0.23, UV.y) * (1.0 - smoothstep(0.69, 1.0, UV.y));
	COLOR = vec4(shade_color, 0.71 * horizontal * vertical);
}
"""
	var backing := ShaderMaterial.new()
	backing.shader = feather
	if warm_theme:
		backing.set_shader_parameter("shade_color", Vector3(0.22, 0.13, 0.08))
	shade.material = backing
	shade.position = Vector2(-12, -10)
	shade.size = Vector2(386, 82)
	shade.show_behind_parent = true
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	_title = _make_label(22, _theme_gold(), Vector2(24, 3))
	_objective = _make_label(16, IVORY, Vector2(24, 33))
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective.size.x = 334
	_objective.resized.connect(func() -> void:
		shade.size.y = maxf(82.0, _objective.position.y + _objective.size.y + 29.0))
	hide()


# Called by chapters which anchor the tracker to a resizable status frame.
func set_tracker_width(width: float) -> void:
	size.x = width
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.size = Vector2(maxf(1.0, width - 24.0), 0)
	_objective.position.y = maxf(33.0, _title.position.y + _title.size.y + 4.0)
	_objective.size = Vector2(maxf(1.0, width - 24.0), 0)
	_backing.size = Vector2(width + 24.0, maxf(82.0, _objective.position.y + _objective.size.y + 29.0))


func _make_label(font_size: int, color: Color, at: Vector2) -> Label:
	var label := Label.new()
	label.position = at
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", TEXT_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("1a252dc2"))
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_shadow_color", Color("10191ed4"))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.add_theme_constant_override("shadow_outline_size", 1)
	add_child(label)
	return label


func show_objective(title: String, objective: String) -> void:
	if objective.is_empty():
		hide()
		return
	show()
	if title == _title.text and objective == _objective.text:
		return
	if _transition != null and _transition.is_valid():
		_transition.kill()
	_title.text = title
	_objective.text = objective
	_objective.modulate.a = 0.42
	_set_marker_color(PULSE)
	_transition = create_tween().set_parallel(true)
	_transition.tween_property(_objective, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_SINE)
	_transition.tween_method(_set_marker_color, PULSE, _theme_gold(), 0.58).set_trans(Tween.TRANS_SINE)


func _set_marker_color(color: Color) -> void:
	_marker_color = color
	queue_redraw()


func _draw() -> void:
	var center := Vector2(8, 19)
	for stroke in _marker_strokes:
		var start := center + stroke[0] * 7.8
		var end := center + stroke[1] * 7.8
		draw_line(start, end, Color("2b3038a0"), 2.5, true)
		draw_line(start, end, _marker_color, 1.3, true)

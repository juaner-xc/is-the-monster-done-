extends PanelContainer
## Chapter 1 NPC dialogue: Kenney panel-018 with an icy frame and snow drifts.
## All drawing is behind regular Container children; no input or gameplay state.
const PANEL := preload("res://assets/ui/snow_dialogue/panel-018.png")
const BORDER := preload("res://assets/ui/snow_dialogue/panel-border-018.png")
const INK := Color("102b3c")
const ICE := Color("9fc6d9")
const SNOW := Color("f1faff")
const CREAM := Color("fff0c8")
const TEXT := Color("eef6fa")
const HINT := Color("b5d6e4")
var _frame: StyleBoxTexture
var _panel_texture: StyleBoxTexture

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel_texture = _texture_box(PANEL, INK)
	var base := StyleBoxFlat.new()
	base.bg_color = INK
	base.set_corner_radius_all(5)
	base.shadow_color = Color("05142355")
	base.shadow_size = 7
	base.shadow_offset = Vector2(0, 3)
	base.set_content_margin(SIDE_LEFT, 32)
	base.set_content_margin(SIDE_RIGHT, 32)
	base.set_content_margin(SIDE_TOP, 15)
	base.set_content_margin(SIDE_BOTTOM, 15)
	add_theme_stylebox_override("panel", base)
	_frame = _texture_box(BORDER, ICE)
	add_theme_color_override("font_color", TEXT)
	resized.connect(queue_redraw)

static func _texture_box(texture: Texture2D, tint: Color) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = texture
	box.modulate_color = tint
	for edge in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(edge, 32)
	return box

func _draw() -> void:
	if size.x < 100 or size.y < 70:
		return
	var area := Rect2(Vector2.ZERO, size)
	# Dark center is solid for legibility against bright snow.
	draw_style_box(_panel_texture, area)
	draw_style_box(_frame, area)
	draw_line(Vector2(32, 43), Vector2(size.x - 32, 43), Color("739bb25e"), 1.0)
	# Snow rests on the upper rim, rather than crossing the actual dialogue.
	_snow_cap(Vector2(6, 6), 87, false)
	_snow_cap(Vector2(size.x - 6, 6), 76, true)
	_flake(Vector2(17, size.y - 17), 4.0)
	_flake(Vector2(size.x - 17, size.y - 17), 4.0)
	# Small frost sparkles stay inside the ornamental corners.
	draw_circle(Vector2(19, 39), 1.4, Color("d8f0ff"))
	draw_circle(Vector2(size.x - 19, 39), 1.4, Color("d8f0ff"))

func _snow_cap(origin: Vector2, width: float, reverse: bool) -> void:
	var sign_x := -1.0 if reverse else 1.0
	var outline := PackedVector2Array()
	for p: Vector2 in [Vector2(0, 6), Vector2(8, 0), Vector2(18, -3), Vector2(28, 0), Vector2(38, -2), Vector2(48, 1), Vector2(57, 0), Vector2(width, 4), Vector2(width - 10, 7), Vector2(54, 8), Vector2(44, 10), Vector2(34, 8), Vector2(25, 13), Vector2(15, 10), Vector2(7, 14), Vector2(0, 10)]:
		outline.append(origin + Vector2(p.x * sign_x, p.y))
	draw_colored_polygon(outline, Color("9ec5d7"))
	var upper := PackedVector2Array()
	for p: Vector2 in [Vector2(0, 6), Vector2(8, 0), Vector2(18, -3), Vector2(28, 0), Vector2(38, -2), Vector2(48, 1), Vector2(57, 0), Vector2(width, 4), Vector2(width - 13, 5), Vector2(47, 6), Vector2(35, 5), Vector2(23, 9), Vector2(12, 6), Vector2(0, 9)]:
		upper.append(origin + Vector2(p.x * sign_x, p.y))
	draw_colored_polygon(upper, SNOW)

func _flake(center: Vector2, radius: float) -> void:
	for i in 3:
		var axis := Vector2.from_angle(float(i) * PI / 3.0) * radius
		draw_line(center - axis, center + axis, Color("c7e7f5"), 1.2, true)

static func decorate_name(label: Label) -> void:
	label.add_theme_color_override("font_color", CREAM)
	label.add_theme_font_size_override("font_size", 20)

static func decorate_text(label: Label) -> void:
	label.add_theme_color_override("font_color", TEXT)
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_constant_override("line_spacing", 3)

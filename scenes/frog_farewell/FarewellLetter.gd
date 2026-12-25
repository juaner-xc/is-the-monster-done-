extends Control
## Final letter to the players. Reuses the per-glyph ink reveal + drift effect
## of the earlier farewell page (parchment, warm ink, independently floating glyphs).
signal completed

const FONT := preload("res://assets/ui/fonts/LXGWWenKaiScreen.ttf")
const INK := preload("res://scenes/frog_farewell/InkText.gdshader")
const LETTER := [
	{"text": "致每一位玩家:", "size": 26, "bold": true, "gap": 0},
	{"text": "感谢你愿意走进这个并不完美的小小世界。", "size": 22, "gap": 18},
	{"text": "我们花了很多时间，为它搭建场景、编写故事、设计料理，也曾为一个小小的细节反复修改。", "size": 22, "gap": 16},
	{"text": "或许有些地方还不够好，有些故事也没有讲得那么完整。但我们还是希望，你能在这段旅途中，找到一些值得记住的东西。", "size": 22, "gap": 16},
	{"text": "也许是一场雪，也许是一道料理，也许只是某个不经意的相遇。", "size": 22, "gap": 16},
	{"text": "谢谢你，把时间留给了这个故事。", "size": 24, "bold": true, "gap": 22},
]
# 制作组署名：英文名一行，下一行「制作组」。
const SIGNATURE := ["—— Is the Monster Done?", "制作组"]
const INK_COLOR := Color("65482f")
const INK_EMPHASIS := Color("4f3622")
const STAGE := Vector2(1280.0, 720.0)
const COLUMN_WIDTH := 964.0
const LINE_RATIO := 1.62
const BACKGROUND_TIME := 1.1
const REVEAL_START := 0.85
const REVEAL_SPAN := 2.0
const REVEAL_FADE := 0.55
const BUTTON_DELAY := 0.35
const BUTTON_FADE := 0.6
const FADE_OUT_TIME := 0.8
const CLOSING_PUNCT := "，。、；：？！）》」』”’…"

@export var action_text := "继续"
@onready var characters: Control = $Characters
@onready var fade: ColorRect = $Fade

var glyphs: Array[Label] = []
var origins: Array[Vector2] = []
var delays: Array[float] = []
var elapsed := 0.0
var leaving := false
var reveal_done := 0.0
var motion_scale := 1.0
var stage_scale := 1.0
var stage_origin := Vector2.ZERO
var action: Button
var _bold_font: FontVariation

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_button()
	resized.connect(_layout)
	_layout()
	fade.color.a = 1.0

func _font(bold: bool) -> Font:
	if not bold:
		return FONT
	if _bold_font == null:
		_bold_font = FontVariation.new()
		_bold_font.base_font = FONT
		_bold_font.variation_embolden = 0.62
	return _bold_font

func _build_button() -> void:
	action = Button.new()
	action.name = "Continue"
	action.text = action_text
	action.focus_mode = Control.FOCUS_NONE
	action.disabled = true
	action.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action.modulate.a = 0.0
	action.add_theme_font_override("font", FONT)
	action.add_theme_color_override("font_color", INK_COLOR)
	action.add_theme_color_override("font_hover_color", Color("3a2818"))
	action.add_theme_color_override("font_pressed_color", Color("2b1d11"))
	action.add_theme_color_override("font_disabled_color", Color(INK_COLOR, 0.4))
	action.add_theme_stylebox_override("normal", _ink_box(Color(INK_COLOR, 0.0), Color(INK_COLOR, 0.55)))
	action.add_theme_stylebox_override("hover", _ink_box(Color(INK_COLOR, 0.10), Color(INK_COLOR, 0.85)))
	action.add_theme_stylebox_override("pressed", _ink_box(Color(INK_COLOR, 0.18), Color(INK_COLOR, 0.95)))
	action.add_theme_stylebox_override("disabled", _ink_box(Color(INK_COLOR, 0.0), Color(INK_COLOR, 0.2)))
	var focus := _ink_box(Color.TRANSPARENT, Color.TRANSPARENT)
	action.add_theme_stylebox_override("focus", focus)
	add_child(action)
	move_child(fade, -1)
	action.pressed.connect(continue_farewell)

func _ink_box(bg: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(2)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box

func _tokens(text: String) -> Array:
	# Keep Latin words together; every other character is its own breakable token.
	var out: Array = []
	var i := 0
	while i < text.length():
		var ch := text.substr(i, 1)
		if ch.unicode_at(0) < 128 and ch != " ":
			var j := i + 1
			while j < text.length():
				var next := text.substr(j, 1)
				if next.unicode_at(0) >= 128 or next == " ":
					break
				j += 1
			out.append(text.substr(i, j - i))
			i = j
		else:
			out.append(ch)
			i += 1
	return out

func _is_closing(token: String) -> bool:
	return token.length() == 1 and CLOSING_PUNCT.contains(token)

func _build_lines() -> Array:
	var lines: Array = []
	var col_left := (STAGE.x - COLUMN_WIDTH) * 0.5
	for block in LETTER:
		var block_size := float(block["size"])
		var bold := bool(block.get("bold", false))
		var font := _font(bold)
		var font_px := int(block_size)
		var line_h := roundf(block_size * LINE_RATIO)
		var gap := float(block.get("gap", 16))
		var items: Array = []
		var line_w := 0.0
		var first := true
		for token in _tokens(str(block["text"])):
			var w := font.get_string_size(token, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
			if line_w > 0.0 and line_w + w > COLUMN_WIDTH and not _is_closing(token):
				lines.append({"items": items, "x": col_left, "height": line_h, "gap": gap if first else 0.0})
				first = false
				items = []
				line_w = 0.0
				if token == " ":
					continue
			items.append({"text": token, "width": w, "size": block_size, "bold": bold})
			line_w += w
		if not items.is_empty():
			lines.append({"items": items, "x": col_left, "height": line_h, "gap": gap if first else 0.0})
	var sig_size := 21.0
	var sig_h := roundf(sig_size * LINE_RATIO)
	for si in SIGNATURE.size():
		var text: String = SIGNATURE[si]
		var font := _font(false)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sig_size)).x
		var items: Array = []
		for token in _tokens(text):
			var tw := font.get_string_size(token, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sig_size)).x
			items.append({"text": token, "width": tw, "size": sig_size, "bold": false})
		lines.append({"items": items, "x": col_left + COLUMN_WIDTH - w, "height": sig_h, "gap": 30.0 if si == 0 else 2.0})
	return lines

func _layout() -> void:
	for old in glyphs:
		if is_instance_valid(old):
			characters.remove_child(old)
			old.queue_free()
	glyphs.clear()
	origins.clear()
	delays.clear()
	if size.x < 8.0 or size.y < 8.0:
		return
	stage_scale = minf(size.x / STAGE.x, size.y / STAGE.y)
	stage_origin = (size - STAGE * stage_scale) * 0.5
	motion_scale = stage_scale * 2.0 / 3.0
	var lines := _build_lines()
	var total := 0.0
	for line in lines:
		total += float(line["gap"]) + float(line["height"])
	var cursor_y := (STAGE.y - total) * 0.5
	var material := ShaderMaterial.new()
	material.shader = INK
	for line in lines:
		cursor_y += float(line["gap"])
		var x := float(line["x"])
		var line_h := float(line["height"])
		for item in line["items"]:
			var glyph := Label.new()
			glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
			glyph.text = item["text"]
			var bold := bool(item["bold"])
			glyph.add_theme_font_override("font", _font(bold))
			glyph.add_theme_font_size_override("font_size", maxi(8, roundi(float(item["size"]) * stage_scale)))
			glyph.add_theme_color_override("font_color", INK_EMPHASIS if bold else INK_COLOR)
			glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			glyph.material = material
			glyph.modulate.a = 0.0
			characters.add_child(glyph)
			var box_w := maxf(float(item["width"]) * stage_scale, glyph.get_minimum_size().x)
			var box_h := maxf(line_h * stage_scale, glyph.get_minimum_size().y)
			glyph.size = Vector2(box_w, box_h)
			glyph.pivot_offset = glyph.size * 0.5
			var origin := stage_origin + Vector2(x, cursor_y) * stage_scale
			glyph.position = origin
			glyphs.append(glyph)
			origins.append(origin)
			x += box_w / stage_scale
		cursor_y += line_h
	reveal_done = REVEAL_START + REVEAL_SPAN + REVEAL_FADE
	var count := maxi(1, glyphs.size() - 1)
	for i in glyphs.size():
		delays.append(float(i) / float(count) * REVEAL_SPAN)
	_layout_button(cursor_y)
	_process(0.0)

func _layout_button(content_bottom: float) -> void:
	if action == null:
		return
	var w := 224.0
	var h := 46.0
	var y := minf(content_bottom + 32.0, STAGE.y - h - 16.0)
	action.add_theme_font_size_override("font_size", maxi(12, roundi(20.0 * stage_scale)))
	action.custom_minimum_size = Vector2(w, h) * stage_scale
	action.size = Vector2(w, h) * stage_scale
	action.position = stage_origin + Vector2((STAGE.x - w) * 0.5, y) * stage_scale

func _process(delta: float) -> void:
	elapsed += delta
	if not leaving:
		fade.color.a = 1.0 - smoothstep(0.0, BACKGROUND_TIME, elapsed)
	for i in glyphs.size():
		var glyph := glyphs[i]
		var start := REVEAL_START + delays[i]
		glyph.modulate.a = smoothstep(start, start + REVEAL_FADE, elapsed)
		# Same independently phased drift as the original farewell line:
		# max motion in 1080p is +/-0.5 x, +/-1.5 y, +/-0.35 degrees.
		var t := maxf(0.0, elapsed - (start + REVEAL_FADE))
		var strength := smoothstep(0.0, 0.7, t)
		var phase := float(i) * 2.399963
		var period := 1.5 + fmod(float(i) * 0.618, 1.0)
		var a := t * TAU / period + phase
		var b := t * TAU / (period * 1.57) + phase * 1.8
		glyph.position = origins[i] + Vector2(0.5 * sin(b), 1.5 * (0.72 * sin(a) + 0.28 * sin(b))) * motion_scale * strength
		glyph.rotation_degrees = 0.35 * sin(a * 0.8 + phase) * strength
	if not leaving and action != null:
		var shown := smoothstep(reveal_done + BUTTON_DELAY, reveal_done + BUTTON_DELAY + BUTTON_FADE, elapsed)
		action.modulate.a = shown
		var ready_now := elapsed >= reveal_done
		action.disabled = not ready_now
		action.mouse_filter = Control.MOUSE_FILTER_STOP if ready_now else Control.MOUSE_FILTER_IGNORE

func _input(event: InputEvent) -> void:
	if leaving:
		get_viewport().set_input_as_handled()
		return
	if elapsed < reveal_done:
		return
	var key: bool = event is InputEventKey and event.pressed and not event.echo
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if key or click:
		get_viewport().set_input_as_handled()
		continue_farewell()

func continue_farewell() -> void:
	if leaving or elapsed < reveal_done:
		return
	leaving = true
	if action != null:
		action.disabled = true
		action.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(fade, "color:a", 1.0, FADE_OUT_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func(): completed.emit())

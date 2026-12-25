extends Control
## Closing credits from the final design: the whole roll enters from below the
## screen, drifts slowly upward and rests on the composed card ending in THE END.
signal completed

const FONT := preload("res://assets/ui/fonts/LXGWWenKaiScreen.ttf")
const STAGE := Vector2(1280.0, 720.0)
const SCROLL_TIME := 12.0
const HOLD_TIME := 2.4
const FADE_IN_TIME := 0.7
const FADE_OUT_TIME := 0.8
const START_BELOW := 24.0
const TITLE := "制作人员名单"
const ROLES := [
	{"role": "游戏策划", "lines": ["王椿婷"], "size": 33.0},
	{"role": "视觉设计", "lines": ["王椿婷 · 陈欣怡 · 练品言"], "size": 33.0},
	{"role": "特别感谢", "lines": ["奶蛙给予的灵感", "以及所有支持我们的朋友"], "size": 27.0, "soft": true},
]
const CLOSING := "THE END"
const INK := Color("463224")
const INK_SOFT := Color("5d4834")
const MUTED := Color("a38c6e")

@onready var roll: Control = $Roll
@onready var fade: ColorRect = $Fade

## Optional hooks supplied by the ending layer: hold_gate keeps the rested card
## on screen until the credits music has finished; on_leave fires when the card
## begins fading out (so music fades with it).
var hold_gate: Callable = Callable()
var on_leave: Callable = Callable()
var labels: Dictionary = {}
var placements: Array = []
var elapsed := 0.0
var leaving := false
var stage_scale := 1.0
var stage_origin := Vector2.ZERO
var content_height := 0.0
var final_top := 0.0
var _bold_font: FontVariation

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	resized.connect(_layout)
	_layout()
	fade.color.a = 1.0

func _font(bold: bool) -> Font:
	if not bold:
		return FONT
	if _bold_font == null:
		_bold_font = FontVariation.new()
		_bold_font.base_font = FONT
		_bold_font.variation_embolden = 0.78
	return _bold_font

func _label(node_name: String, text: String, font_size: float, height_logical: float, bold: bool, tint: Color, y: float) -> void:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _font(bold))
	label.add_theme_color_override("font_color", tint)
	roll.add_child(label)
	labels[node_name] = label
	placements.append({"node": label, "x": 0.0, "y": y, "w": STAGE.x, "h": height_logical, "size": font_size, "kind": "label"})

func _build() -> void:
	var y := 0.0
	_label("Title", TITLE, 48.0, 66.0, true, INK, y)
	y += 66.0 + 44.0
	for i in ROLES.size():
		var group: Dictionary = ROLES[i]
		_label("Role%d" % i, str(group["role"]), 19.0, 28.0, false, MUTED, y)
		y += 28.0 + 2.0
		var lines: Array = group["lines"]
		var soft := bool(group.get("soft", false))
		var line_h := 40.0 if soft else 46.0
		for j in lines.size():
			_label("Name%d_%d" % [i, j], str(lines[j]), float(group["size"]), line_h, true, INK_SOFT if soft else INK, y)
			y += line_h
			if soft and j < lines.size() - 1:
				y += 2.0
		if i < ROLES.size() - 1:
			y += 30.0
	y += 24.0
	var rule := ColorRect.new()
	rule.name = "Rule"
	rule.color = Color(INK, 0.34)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll.add_child(rule)
	placements.append({"node": rule, "x": (STAGE.x - 880.0) * 0.5, "y": y, "w": 880.0, "h": 2.0, "kind": "rule"})
	y += 2.0 + 20.0
	_label("TheEnd", CLOSING, 31.0, 44.0, true, INK, y)
	y += 44.0
	content_height = y

func _layout() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return
	stage_scale = minf(size.x / STAGE.x, size.y / STAGE.y)
	stage_origin = (size - STAGE * stage_scale) * 0.5
	for place in placements:
		var node: Control = place["node"]
		if place["kind"] == "label":
			(node as Label).add_theme_font_size_override("font_size", maxi(8, roundi(float(place["size"]) * stage_scale)))
		node.position = Vector2(float(place["x"]), float(place["y"])) * stage_scale
		node.size = Vector2(float(place["w"]) * stage_scale, maxf(1.0, float(place["h"]) * stage_scale))
	final_top = (STAGE.y - content_height) * 0.5
	_apply_roll()

## Logical y of the roll's top edge for the current elapsed time.
func _roll_top() -> float:
	var progress := clampf(elapsed / SCROLL_TIME, 0.0, 1.0)
	var eased := 0.5 - 0.5 * cos(PI * progress)
	return lerpf(STAGE.y + START_BELOW, final_top, eased)

func _apply_roll() -> void:
	if roll == null:
		return
	roll.position = Vector2(stage_origin.x, stage_origin.y + _roll_top() * stage_scale)

func _process(delta: float) -> void:
	elapsed += delta
	if not leaving:
		fade.color.a = 1.0 - smoothstep(0.0, FADE_IN_TIME, elapsed)
	_apply_roll()
	if not leaving and elapsed >= SCROLL_TIME + HOLD_TIME:
		if not hold_gate.is_valid() or hold_gate.call():
			continue_credits()

## Jump straight to the rested composition (key / click during the roll).
func skip_roll() -> void:
	elapsed = maxf(elapsed, SCROLL_TIME)
	_apply_roll()

func _is_press(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key := event as InputEventKey
		return key.pressed and not key.echo
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		return mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
	return false

func _input(event: InputEvent) -> void:
	if leaving or not _is_press(event):
		return
	get_viewport().set_input_as_handled()
	if elapsed < SCROLL_TIME:
		skip_roll()
		return
	continue_credits()

func continue_credits() -> void:
	if leaving:
		return
	leaving = true
	if on_leave.is_valid():
		on_leave.call()
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(fade, "color:a", 1.0, FADE_OUT_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func(): completed.emit())

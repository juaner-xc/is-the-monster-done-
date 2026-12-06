extends Control

const POT := Vector2(480, 449)
const GOLD := Color("ecc79b")
const MOODS := [Color("a49bf5"), Color("f0a071"), Color("e5b68a")]
var accents: Array[Color] = []
var chapter := 1
var active := -1
var selected := -1
var clock := 0.0
var reveal := 0.0
var exit := 0.0
var _light := GradientTexture2D.new()


func _ready() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.24, 0.58, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.38),
		Color(1, 1, 1, 0.09), Color(1, 1, 1, 0)])
	_light.gradient = gradient
	_light.fill = GradientTexture2D.FILL_RADIAL
	_light.fill_from = Vector2(0.5, 0.5)
	_light.fill_to = Vector2(1, 0.5)
	_light.width = 192
	_light.height = 192


static func slot_x(index: int, count: int) -> float:
	return 480.0 + (index - (count - 1) / 2.0) * 246.0


func arrival(index: int) -> float:
	return smoothstep(0.0, 1.0, clampf(reveal * 1.45 - index * 0.16, 0.0, 1.0))


func _draw() -> void:
	if accents.is_empty():
		return
	var mood: Color = MOODS[clampi(chapter - 1, 0, MOODS.size() - 1)]
	var presence := (1.0 - exit) * smoothstep(0.0, 0.32, reveal)
	_glow(Vector2(480, 282), Vector2(895, 485), mood, 0.22 * presence)
	_draw_seal(mood, presence)
	for index in accents.size():
		_draw_offering(index)
	_draw_brazier(mood, presence)
	if selected >= 0:
		_draw_release(selected)


func _draw_seal(mood: Color, presence: float) -> void:
	var center := Vector2(480, 229)
	var rim := Vector2(418, 69)
	_arc(center, rim, 0, TAU, _tone(mood, 0.32 * presence))
	_arc(center, rim - Vector2(11, 9), 0, TAU, _tone(GOLD, 0.19 * presence))
	for index in 36:
		var angle := TAU * index / 36.0
		var direction := Vector2.from_angle(angle)
		var point := center + direction * rim
		if index % 6 == 0:
			_star(point, 8, _tone(GOLD, 0.60 * presence))
		else:
			draw_line(point, point - direction * Vector2(6, 4), _tone(mood, 0.32 * presence), 1.0, true)
	for side in [-1.0, 1.0]:
		var start := Vector2(480 + side * 123, 61)
		var end := Vector2(480 + side * 268, 61)
		draw_line(start, end, _tone(GOLD, 0.32 * presence), 1.0, true)
		_star(end, 6, _tone(GOLD, 0.78 * presence))
		_arc(end, Vector2(19, 5), 0, TAU, _tone(mood, 0.39 * presence))
		var moon := Vector2(480 + side * 32, 19)
		_arc(moon, Vector2(6, 6), -1.5, 1.5, _tone(GOLD, 0.71 * presence), 0.0 if side > 0 else PI)
		_star(moon + Vector2(side * 15, 0), 2.5, _tone(GOLD, 0.65 * presence))
	_star(Vector2(480, 19), 6, _tone(GOLD, 0.72 * presence))
	for index in 17:
		var angle := index * 2.399 + clock * 0.12
		var point := center + Vector2.from_angle(angle) * (rim + Vector2(16, 19))
		var strength := (0.30 + 0.23 * sin(clock * 1.9 + index)) * presence
		_star(point, 2.5, _tone(mood.lightened(0.45), strength))


func _draw_offering(index: int) -> void:
	var amount := arrival(index)
	var opacity := amount * (1.0 - exit)
	var lit := index == active
	var accent := accents[index]
	var x := slot_x(index, accents.size())
	var center := Vector2(x, 203)
	var dish := Vector2(x, 273)
	var path := _offering_path(dish, index)
	_ribbon(path, accent, opacity)
	_glow(center, Vector2(214, 194), accent, opacity * (0.56 if lit else 0.30))
	_glow(Vector2(x, 342), Vector2(225, 133), Color("0c0b1e"), opacity * 0.92)
	var frame := _tone(accent.lightened(0.38), opacity * (0.88 if lit else 0.37))
	_arc(center + Vector2(0, 3), Vector2(77, 36), 0.12, PI * 0.86, frame, -0.22)
	_arc(center, Vector2(77, 36), PI + 0.04, TAU - 0.1, _tone(frame, frame.a * 0.50), -0.22)
	for mote in 8:
		var angle := clock * (0.47 if lit else 0.33) + mote * TAU / 8.0 + index
		var orbit := Vector2.from_angle(angle) * Vector2(72 + 7 * sin(mote * 2.0), 40)
		_star(center + orbit.rotated(-0.22), 3.0 if mote % 3 == 0 else 1.5,
			_tone(accent.lightened(0.55), opacity * (0.66 if lit else 0.40)))
	_draw_saucer(dish, accent, opacity)
	for side in [-1.0, 1.0]:
		var point := Vector2(x + side * 69, 313)
		_star(point, 4.0, _tone(GOLD, opacity * 0.56))
		draw_line(point + Vector2(side * 7, 0), point + Vector2(side * 29, 0),
			_tone(GOLD, opacity * 0.38), 1.0, true)
	if lit:
		_star(center + Vector2(-70, -43), 8, _tone(accent.lightened(0.62), opacity))


func _offering_path(dish: Vector2, index: int) -> Curve2D:
	var side := signf(dish.x - POT.x)
	var sway := 13.0 * sin(clock * 2.1 + index)
	var path := Curve2D.new()
	path.add_point(POT, Vector2.ZERO, Vector2(-side * 36 + sway, -47))
	path.add_point(dish, Vector2(-side * 127 + sway, 76))
	return path


func _ribbon(path: Curve2D, accent: Color, opacity: float) -> void:
	var points := PackedVector2Array()
	var edge := PackedVector2Array()
	for step in 31:
		var along := step / 30.0
		var point := path.sample(0, along)
		points.append(point)
		edge.append(point + Vector2(sin(along * TAU * 1.5 - clock * 2.2) * sin(along * PI) * 13.0, 0))
	draw_polyline(points, _tone(accent, opacity * 0.10), 18, true)
	draw_polyline(edge, _tone(accent, opacity * 0.23), 4, true)
	draw_polyline(points, _tone(accent.lightened(0.33), opacity * 0.48), 1.3, true)
	for mote in 11:
		var along := fposmod(clock * 0.57 + mote / 11.0, 1.0)
		var point := path.sample(0, along) + Vector2(sin(along * TAU * 2 + mote) * 7, 0)
		var envelope := sin(PI * along)
		_star(point, 1.5 + envelope, _tone(accent.lightened(0.48), opacity * envelope * 0.8))


func _draw_saucer(center: Vector2, accent: Color, opacity: float) -> void:
	_glow(center, Vector2(158, 68), accent, 0.62 * opacity)
	var plate := PackedVector2Array()
	for vertex in 13:
		plate.append(center + Vector2.from_angle(vertex * TAU / 13.0) * Vector2(55, 13))
	draw_colored_polygon(plate, _tone(Color("302b43"), opacity))
	plate.append(plate[0])
	draw_polyline(plate, _tone(accent.lightened(0.3), opacity * 0.75), 1.4, true)
	_arc(center, Vector2(45, 9), 0, TAU, _tone(accent, opacity * 0.34))
	_glow(center - Vector2(0, 4), Vector2(66, 27), accent, opacity * 0.52)
	_star(center + Vector2(0, 17), 5, _tone(accent.lightened(0.48), opacity))


func _draw_brazier(mood: Color, opacity: float) -> void:
	_glow(POT, Vector2(223, 129), mood, opacity * 0.74)
	_glow(POT + Vector2(0, 62), Vector2(179, 30), Color("0a0914"), opacity * 0.82)
	_glow(POT, Vector2(93, 38), mood.lightened(0.33), opacity * (0.60 + sin(clock * 3.0) * 0.13))


func _draw_release(index: int) -> void:
	var origin := Vector2(slot_x(index, accents.size()), 211)
	var target := Vector2(853, 462)
	var accent := accents[index]
	var seal_alpha := sin(PI * exit * 0.82)
	_glow(target, Vector2(85, 85), accent, 0.44 * seal_alpha)
	_arc(target, Vector2(24, 24), 0, TAU, _tone(GOLD, seal_alpha))
	_arc(target + Vector2(0, -10), Vector2(5, 5), PI, TAU, _tone(GOLD, seal_alpha), 0, 1.5)
	var bag := PackedVector2Array([Vector2(-8, -10), Vector2(8, -10), Vector2(11, 1),
		Vector2(9, 10), Vector2(-9, 10), Vector2(-11, 1)])
	for vertex in bag.size():
		bag[vertex] += target
	draw_colored_polygon(bag, _tone(Color("302033"), seal_alpha))
	bag.append(bag[0])
	draw_polyline(bag, _tone(GOLD, seal_alpha), 1.5, true)
	_star(target + Vector2(0, 1), 3.5, _tone(GOLD, seal_alpha))
	var path := Curve2D.new()
	path.add_point(origin, Vector2.ZERO, Vector2(88, -43))
	path.add_point(target, Vector2(-57, -76))
	for mote in 16:
		var progress := clampf(exit - mote * 0.018, 0.0, 1.0)
		var point := path.sample(0, progress)
		var strength := sin(PI * exit) * (1.0 - mote / 16.0)
		_glow(point, Vector2(53, 53), accent, strength * 0.50)
		_star(point, 5.0, _tone(accent.lightened(0.60), strength))


func _glow(center: Vector2, extent: Vector2, tint: Color, strength: float) -> void:
	draw_texture_rect(_light, Rect2(center - extent / 2.0, extent), false, _tone(tint, strength))


func _arc(center: Vector2, radius: Vector2, start: float, end: float, tint: Color,
		rotation_offset := 0.0, width := 1.0) -> void:
	var points := PackedVector2Array()
	for step in 65:
		var angle := lerpf(start, end, step / 64.0)
		points.append(center + (Vector2.from_angle(angle) * radius).rotated(rotation_offset))
	draw_polyline(points, tint, width, true)


func _star(center: Vector2, radius: float, tint: Color) -> void:
	var points := PackedVector2Array()
	for vertex in 8:
		var arm := radius if vertex % 2 == 0 else radius * 0.25
		points.append(center + Vector2.from_angle(TAU * vertex / 8.0) * arm * Vector2(0.72, 1.0))
	draw_colored_polygon(points, tint)


func _tone(tint: Color, alpha: float) -> Color:
	return Color(tint, alpha)

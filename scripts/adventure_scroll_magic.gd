extends Control
## Clock and parchment spell effects, redrawn only while a cast is active.

const INK_GOLD := Color(0.45, 0.26, 0.085, 0.55)
const LEAF_GOLD := Color(0.98, 0.78, 0.39, 0.76)

var _parchment := false
var _phase := 1.0
var _cast: Tween
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _color := Color.WHITE
var _radius := 60.0
var _halo := GradientTexture2D.new()


func _ready() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.32), Color(1, 1, 1, 0.0)])
	_halo.gradient = gradient
	_halo.width = 96
	_halo.height = 96
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1.0, 0.5)


func set_parchment(visible_ink: bool) -> void:
	_parchment = visible_ink
	queue_redraw()


func cast_spell(start: Vector2, finish: Vector2, tint: Color, radius: float, duration: float) -> void:
	if is_instance_valid(_cast):
		_cast.kill()
	_from = start
	_to = finish
	_color = tint
	_radius = radius
	_set_phase(0.0)
	_cast = create_tween()
	_cast.tween_method(_set_phase, 0.0, 1.0, duration)


func reset() -> void:
	if is_instance_valid(_cast):
		_cast.kill()
	_parchment = false
	_set_phase(1.0)


func _set_phase(value: float) -> void:
	_phase = value
	queue_redraw()


func _draw() -> void:
	if _parchment:
		_draw_ink()
	if _phase < 1.0:
		_draw_spell()


func _draw_ink() -> void:
	for x: float in [28.0, 190.0]:
		_draw_star(Vector2(x, 30), 4.0, LEAF_GOLD)
		_draw_star(Vector2(x, 30), 2.4, INK_GOLD)
	for x: float in [5.0, 213.0]:
		draw_line(Vector2(x, 20), Vector2(x, 221), INK_GOLD, 0.8, true)
		_draw_star(Vector2(x, 20), 3.0, LEAF_GOLD)
		_draw_star(Vector2(x, 221), 3.0, LEAF_GOLD)
	for y: float in [49.0, 224.0]:
		draw_line(Vector2(19, y), Vector2(99, y), INK_GOLD, 1.0, true)
		draw_line(Vector2(119, y), Vector2(199, y), INK_GOLD, 1.0, true)
		_draw_star(Vector2(109, y), 4.5, LEAF_GOLD)
		draw_circle(Vector2(109, y), 1.1, INK_GOLD, true, -1.0, true)


func _draw_spell() -> void:
	var fade := 1.0 - smoothstep(0.20, 1.0, _phase)
	var light := Color(_color, fade)
	var pale := Color(Color("fff6dd").lerp(_color, 0.28), fade)
	if not _from.is_equal_approx(_to):
		var path := PackedVector2Array()
		var advance := smoothstep(0.0, 0.68, _phase)
		var first := _from + Vector2(126, -18)
		var last := _to + Vector2(98, 55)
		for sample in 25:
			var u := float(sample) / 24.0
			var t := lerpf(maxf(0.0, advance - 0.52), advance, u)
			path.append(_from.bezier_interpolate(first, last, _to, t))
		draw_polyline(path, Color(light, fade * 0.27), 7.0, true)
		draw_polyline(path, pale, 1.6, true)
		var glow_size := Vector2.ONE * 44.0
		draw_texture_rect(_halo, Rect2(path[-1] - glow_size * 0.5, glow_size), false, Color(light, fade * 0.62))
		_draw_star(path[-1], 6.0 * sqrt(fade), pale)

	var origin := _to if _from.is_equal_approx(_to) else _from.lerp(_to, smoothstep(0.25, 0.76, _phase))
	var ring := lerpf(_radius * 0.30, _radius, ease(_phase, 0.45))
	var halo_size := Vector2.ONE * ring * 2.30
	draw_texture_rect(_halo, Rect2(origin - halo_size * 0.5, halo_size), false, Color(light, fade * 0.23))
	for side in 2:
		var angle := _phase * 2.1 + side * PI
		draw_arc(origin, ring, angle, angle + 2.18, 32, Color(light, fade * 0.32), 5.0, true)
		draw_arc(origin, ring, angle, angle + 2.18, 32, pale, 1.35, true)
		draw_arc(origin, ring * 0.81, -angle, -angle + 1.55, 24, Color(light, fade * 0.67), 0.8, true)
	for index in 22:
		var angle := index * 2.399963 + _phase * 0.36
		var ratio := 0.52 + float((index * 7) % 13) / 19.0
		var ray := Vector2.from_angle(angle)
		var point := origin + ray * ring * ratio + Vector2(0, -18 * _phase)
		var spark := Color(pale, fade * (0.60 + 0.40 * sin(index + _phase * 22.0)))
		if index % 4 == 0:
			_draw_star(point, (3.5 + float(index % 3)) * sqrt(fade), spark)
		else:
			draw_circle(point, 1.2 + float(index % 3) * 0.37, spark, true, -1.0, true)


func _draw_star(at: Vector2, radius: float, tint: Color) -> void:
	if radius < 0.75 or tint.a < 0.025:
		return
	var points := PackedVector2Array()
	for index in 8:
		var length := radius if index % 2 == 0 else radius * 0.25
		points.append(at + Vector2.from_angle(index * PI / 4.0) * length)
	draw_colored_polygon(points, tint)


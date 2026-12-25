extends Control
## 书屋标题界面「锅」的点击引导特效：绕锅盘旋的金色光粒（纯 _draw + 加色混合）。
## 前/后两层实例共享同一条时间轴：椭圆轨道后半圈的粒子由后层画（被锅挡住），
## 前半圈由前层画，粒子看起来就是真的绕着锅转；锅被点过之后由标题界面淡出。
## 减少动态效果（reduced_motion）下停止公转与升腾，只留静态光尘和缓慢呼吸。

const CORE := Color(1.0, 0.95, 0.72)
const BRIGHT := Color(1.0, 0.81, 0.44)
const AMBER := Color(1.0, 0.60, 0.22)
const HALO := Color(1.0, 0.66, 0.28)

@export var layer_front := true
@export var center := Vector2.ZERO
@export var radius := Vector2(196.0, 80.0)
@export var motion_enabled := true

var _time := 0.0
var _breath_time := 0.0
var _dots: Array[Dictionary] = []
var _comets: Array[Dictionary] = []
var _motes: Array[Dictionary] = []
var _ring: Array[Dictionary] = []

static var _glow_tex: Texture2D
static var _star_tex: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	_build()


func _process(delta: float) -> void:
	if not visible:
		return
	_breath_time += delta
	if motion_enabled:
		_time += delta
	queue_redraw()


func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225
	_dots.clear()
	for i in 32:
		var col: Color = BRIGHT.lerp(CORE, rng.randf()) if rng.randf() < 0.62 else BRIGHT.lerp(AMBER, rng.randf() * 0.65)
		_dots.append({
			"a0": rng.randf() * TAU,
			"speed": rng.randf_range(0.58, 0.98),
			"scale": rng.randf_range(0.86, 1.13),
			"dy": rng.randf_range(-12.0, 12.0),
			"size": rng.randf_range(7.5, 16.0),
			"tw": rng.randf_range(1.4, 3.4),
			"ph": rng.randf() * TAU,
			"color": col,
			"star": rng.randf() < 0.42,
		})
	_comets.clear()
	for i in 3:
		_comets.append({
			"a0": float(i) * TAU / 3.0 + rng.randf_range(-0.35, 0.35),
			"speed": rng.randf_range(1.02, 1.28),
			"scale": rng.randf_range(0.97, 1.1),
			"dy": rng.randf_range(-5.0, 5.0),
			"size": rng.randf_range(13.0, 17.0),
			"trail": 13,
			"step": 0.055,
		})
	_ring.clear()
	for i in 46:
		_ring.append({
			"a0": float(i) / 46.0 * TAU,
			"drift": rng.randf_range(0.14, 0.3),
			"scale": 1.0 + rng.randf_range(-0.03, 0.045),
			"dy": rng.randf_range(-4.0, 4.0),
			"size": rng.randf_range(3.0, 5.4),
			"tw": rng.randf_range(0.8, 1.9),
			"ph": rng.randf() * TAU,
		})
	_motes.clear()
	for i in 18:
		var col: Color = BRIGHT.lerp(CORE, rng.randf() * 0.8) if rng.randf() < 0.5 else BRIGHT.lerp(AMBER, rng.randf() * 0.7)
		_motes.append({
			"x": rng.randf_range(-170.0, 170.0),
			"y": rng.randf_range(-26.0, 76.0),
			"cycle": rng.randf_range(3.2, 6.2),
			"phase": rng.randf(),
			"rise": rng.randf_range(70.0, 160.0),
			"sway": rng.randf_range(6.0, 17.0),
			"size": rng.randf_range(4.0, 8.5),
			"color": col,
		})


func _orbit_point(angle: float, scale: float, dy: float) -> Vector2:
	return center + Vector2(cos(angle) * radius.x * scale, sin(angle) * radius.y * scale + dy)


func _owns(angle: float) -> bool:
	# 后半圈（sin < 0，屏幕上方）交给后层，会被锅身挡住；前半圈交给前层。
	var behind := sin(angle) < 0.0
	return behind if not layer_front else not behind


func _depth_tone(angle: float) -> float:
	# 越靠后越暗越小；sin = 0（左右两端）处两层数值一致，切换不跳变。
	return 0.6 + 0.2 * (sin(angle) + 1.0)


func _draw() -> void:
	if _glow_tex == null:
		_glow_tex = _make_glow_texture()
	if _star_tex == null:
		_star_tex = _make_star_texture()
	if not layer_front:
		_draw_halo()
	_draw_ring()
	_draw_dots()
	_draw_comets()
	if layer_front:
		_draw_motes()


func _draw_halo() -> void:
	var breathe := sin(_breath_time * 1.6) * 0.04 if motion_enabled else 0.0
	var half := Vector2(radius.x * 1.95, radius.y * 2.7)
	var col := Color(HALO.r, HALO.g, HALO.b, 0.13 + breathe)
	draw_texture_rect(_glow_tex, Rect2(center - half, half * 2.0), false, col)


func _draw_ring() -> void:
	for speck in _ring:
		var angle: float = speck["a0"] + _time * float(speck["drift"])
		if not _owns(angle):
			continue
		var tone := _depth_tone(angle)
		var twinkle := 0.55 + 0.45 * sin(_time * float(speck["tw"]) + float(speck["ph"]))
		var half: float = float(speck["size"]) * tone
		var pos := _orbit_point(angle, float(speck["scale"]), float(speck["dy"]))
		draw_texture_rect(_glow_tex, Rect2(pos - Vector2(half, half), Vector2(half * 2.0, half * 2.0)), false,
				Color(BRIGHT.r, BRIGHT.g, BRIGHT.b, 0.42 * twinkle * tone))


func _draw_dots() -> void:
	for dot in _dots:
		var angle: float = float(dot["a0"]) + _time * float(dot["speed"])
		if not _owns(angle):
			continue
		var tone := _depth_tone(angle)
		var twinkle := 0.62 + 0.38 * sin(_time * float(dot["tw"]) + float(dot["ph"]))
		var size: float = float(dot["size"]) * (0.86 + 0.14 * tone)
		var half := size * (0.86 + 0.14 * twinkle)
		var pos := _orbit_point(angle, float(dot["scale"]), float(dot["dy"]))
		var col: Color = dot["color"]
		var alpha := 0.86 * twinkle * tone
		var tex := _star_tex if bool(dot["star"]) else _glow_tex
		draw_texture_rect(tex, Rect2(pos - Vector2(half * 1.7, half * 1.7), Vector2(half * 3.4, half * 3.4)), false,
				Color(col.r, col.g, col.b, alpha))
		if bool(dot["star"]):
			# 星芒中间再叠一点柔光，避免星形过锐。
			draw_texture_rect(_glow_tex, Rect2(pos - Vector2(half, half), Vector2(half * 2.0, half * 2.0)), false,
					Color(CORE.r, CORE.g, CORE.b, alpha * 0.55))


func _draw_comets() -> void:
	for comet in _comets:
		var head_angle: float = float(comet["a0"]) + _time * float(comet["speed"])
		var trail := int(comet["trail"])
		var step: float = comet["step"]
		for k in range(trail, -1, -1):
			var angle := head_angle - float(k) * step
			if not _owns(angle):
				continue
			var tone := _depth_tone(angle)
			var fade := 1.0 - float(k) / float(trail + 1)
			var half: float = float(comet["size"]) * (0.35 + 0.65 * fade) * (0.86 + 0.14 * tone)
			var pos := _orbit_point(angle, float(comet["scale"]), float(comet["dy"]))
			var mix := fade * fade
			var col := BRIGHT.lerp(CORE, mix * 0.85)
			var alpha := (0.16 + 0.80 * mix * mix) * tone
			draw_texture_rect(_glow_tex, Rect2(pos - Vector2(half * 1.5, half * 1.5), Vector2(half * 3.0, half * 3.0)), false,
					Color(col.r, col.g, col.b, alpha))
			if k == 0:
				var star_half := half * 2.1
				draw_texture_rect(_star_tex, Rect2(pos - Vector2(star_half, star_half), Vector2(star_half * 2.0, star_half * 2.0)), false,
						Color(CORE.r, CORE.g, CORE.b, 0.8 * tone))


func _draw_motes() -> void:
	for mote in _motes:
		var life := fposmod(_time / float(mote["cycle"]) + float(mote["phase"]), 1.0)
		var sway := sin(life * TAU * 1.25 + float(mote["phase"]) * 9.0) * float(mote["sway"])
		var pos := Vector2(center.x + float(mote["x"]) + sway, center.y + float(mote["y"]) - life * float(mote["rise"]))
		var twinkle := 0.6 + 0.4 * sin(_time * 2.6 + float(mote["phase"]) * 17.0)
		var half: float = float(mote["size"]) * (1.0 - 0.4 * life)
		var col: Color = mote["color"]
		var alpha := sin(life * PI) * 0.72 * twinkle
		draw_texture_rect(_glow_tex, Rect2(pos - Vector2(half * 1.6, half * 1.6), Vector2(half * 3.2, half * 3.2)), false,
				Color(col.r, col.g, col.b, alpha))


static func _make_glow_texture() -> Texture2D:
	const S := 64
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var c := (S - 1) * 0.5
	for y in S:
		for x in S:
			var d := Vector2(x - c, y - c).length() / c
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (0.3 + 0.7 * a)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


static func _make_star_texture() -> Texture2D:
	const S := 64
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var c := (S - 1) * 0.5
	for y in S:
		for x in S:
			var nx := (x - c) / c
			var ny := (y - c) / c
			var d := sqrt(nx * nx + ny * ny)
			var core := clampf(1.0 - d * 1.85, 0.0, 1.0)
			var hx := pow(maxf(0.0, 1.0 - absf(ny) * 13.0), 2.0) * clampf(1.0 - absf(nx), 0.0, 1.0)
			var vy := pow(maxf(0.0, 1.0 - absf(nx) * 13.0), 2.0) * clampf(1.0 - absf(ny), 0.0, 1.0)
			var a := clampf(core * core * 1.05 + (hx + vy) * 0.85, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

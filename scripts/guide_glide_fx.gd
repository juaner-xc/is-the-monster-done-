extends Node3D
## 章节引导滑翔特效（由第一章 ground_arrows.gd 的雪花引导抽取而来）。
## 一枚主粒子沿路径弧线滑翔：billboard 主造型 + 加色光晕 + 双残影 + MultiMesh 拖尾。
## 只负责视觉表现；飞向哪里、何时触发由各章的引导脚本决定。
##
## 用法：
##   var fx := GuideFx.new(); add_child(fx)
##   fx.apply_theme(main_mesh, core_mesh, main_color, core_color, halo_color, trail_colors, trail_weights)
##   fx.play_path(path_points, 2.0, 4.0)
##   fx.advance(delta)   # 每帧推进

const MAX_MOTES := 48
const TRAIL_INTERVAL := 1.0 / 58.0

class Mote:
	var position: Vector3
	var velocity: Vector3
	var lifetime: float
	var size: float
	var color: Color
	var phase: float
	var age := 0.0

# ---- 外观（apply_theme 设置）----
var main_mesh: ArrayMesh
var core_mesh: ArrayMesh
var main_color := Color.WHITE
var core_color := Color("fff3cf")
var halo_color := Color.WHITE
var trail_colors: Array[Color] = [Color.WHITE, Color("#fff6da"), Color("#b9eaff")]
var trail_weights := PackedFloat32Array([0.50, 0.38, 0.12])
var main_scale := 1.0
var core_scale := 0.52
var halo_size := 0.62
var trail_size := 1.0

# ---- 运动（与第一章雪花引导同一套手感）----
var hover_height := 0.48
var arc_height := 0.23
var sway_amp := 0.19
var arrival_snap := 0.85
var echo_enabled := true
var echo_lags := [0.34, 0.60]

# ---- 拖尾 ----
var float_up := Vector2(0.12, 0.38)
var drift_back := Vector2(0.10, 0.38)
var side_scatter := 0.26
var spark_life := Vector2(0.32, 0.66)
var spark_size := Vector2(0.045, 0.14)
var spark_twinkle := 19.0
var emission_peak := 0.74

var _primary: MeshInstance3D
var _core: MeshInstance3D
var _halo: MeshInstance3D
var _primary_mat: StandardMaterial3D
var _core_mat: StandardMaterial3D
var _halo_mat: StandardMaterial3D
var _echoes: Array[MeshInstance3D] = []
var _echo_mats: Array[StandardMaterial3D] = []
var _trail: MultiMeshInstance3D
var _motes: Array[Mote] = []
var _rng := RandomNumberGenerator.new()
var _path: Array[Vector3] = []
var _path_length := 0.0
var _duration := 2.0
var _elapsed := 0.0
var _playing := false
var _previous := Vector3.INF
var _trail_accumulator := 0.0
var _direction := Vector3.FORWARD
var _direction_by_progress := 0.0


func apply_theme(p_main_mesh: ArrayMesh, p_core_mesh: ArrayMesh, p_main_color: Color, p_core_color: Color, p_halo_color: Color, p_trail_colors: Array, p_trail_weights: Array) -> void:
	main_mesh = p_main_mesh
	core_mesh = p_core_mesh
	main_color = p_main_color
	core_color = p_core_color
	halo_color = p_halo_color
	trail_colors.clear()
	for c in p_trail_colors:
		trail_colors.append(c)
	trail_weights = PackedFloat32Array(p_trail_weights)
	if _primary == null:
		build()
		return
	_primary.mesh = main_mesh
	_primary_mat.albedo_color = Color(main_color, 0.0)
	if _core != null:
		_core.mesh = core_mesh
		_core.visible = core_mesh != null
		if core_mesh != null:
			_core_mat.albedo_color = Color(core_color, 0.0)
	_halo_mat.albedo_color = Color(halo_color, 0.0)
	var halo_mesh := _halo.mesh as QuadMesh
	if halo_mesh != null:
		halo_mesh.size = Vector2.ONE * halo_size
	for i in _echoes.size():
		_echoes[i].mesh = main_mesh
		_echo_mats[i].albedo_color = Color(main_color, 0.0)
	_clear_motes()


func build() -> void:
	if _primary != null:
		return
	_rng.randomize()
	var glow := _radial_glow_texture()

	_primary_mat = _sprite_material(main_color, 0.0)
	_primary = MeshInstance3D.new()
	_primary.name = "Primary"
	_primary.mesh = main_mesh
	_primary.material_override = _primary_mat
	_primary.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_primary.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_primary.hide()
	add_child(_primary)

	if core_mesh != null:
		_core_mat = _sprite_material(core_color, 0.0)
		_core = MeshInstance3D.new()
		_core.name = "Core"
		_core.mesh = core_mesh
		_core.material_override = _core_mat
		_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_core.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_core.scale = Vector3.ONE * core_scale
		_primary.add_child(_core)

	var halo_mesh := QuadMesh.new()
	halo_mesh.size = Vector2.ONE * halo_size
	_halo_mat = _additive_billboard(glow)
	_halo_mat.albedo_color = Color(halo_color, 0.0)
	_halo = MeshInstance3D.new()
	_halo.name = "Halo"
	_halo.mesh = halo_mesh
	_halo.material_override = _halo_mat
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_primary.add_child(_halo)

	if echo_enabled:
		for i in echo_lags.size():
			var echo_mat := _sprite_material(main_color, 0.0)
			var echo := MeshInstance3D.new()
			echo.name = "Echo%d" % i
			echo.mesh = main_mesh
			echo.material_override = echo_mat
			echo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			echo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			echo.hide()
			add_child(echo)
			_echoes.append(echo)
			_echo_mats.append(echo_mat)

	# 拖尾沿用第一章：加色光点池，颜色由 MultiMesh 实例色给出。
	var spark_mesh := QuadMesh.new()
	spark_mesh.size = Vector2.ONE
	var spark_material := _additive_billboard(glow)
	spark_material.vertex_color_use_as_albedo = true
	# MultiMesh colors are stored in sRGB on the Compatibility renderer.
	spark_material.vertex_color_is_srgb = true
	spark_mesh.material = spark_material
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = spark_mesh
	instances.instance_count = MAX_MOTES
	instances.visible_instance_count = 0
	_trail = MultiMeshInstance3D.new()
	_trail.name = "Trail"
	_trail.multimesh = instances
	_trail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)


func _radial_glow_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.22, 0.55, 1.0])
	gradient.colors = PackedColorArray([
		Color.WHITE, Color(1, 1, 1, 0.60), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0),
	])
	var glow := GradientTexture2D.new()
	glow.width = 64
	glow.height = 64
	glow.gradient = gradient
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	return glow


func _sprite_material(tint: Color, alpha: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.disable_receive_shadows = true
	material.albedo_color = Color(tint, alpha)
	return material


func _additive_billboard(texture: Texture2D) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.albedo_texture = texture
	material.disable_receive_shadows = true
	return material


# ------------------------------------------------------------------ 播放控制

func play_path(points: Array[Vector3], duration := 2.0, distance := 4.0) -> bool:
	if _primary == null or points.size() < 2:
		return false
	_path.clear()
	_path.append_array(points)
	var total := 0.0
	for i in range(_path.size() - 1):
		total += _path[i].distance_to(_path[i + 1])
	_path_length = minf(distance, total)
	if _path_length < 0.45:
		return false
	_duration = maxf(0.05, duration)
	_elapsed = 0.0
	_playing = true
	_previous = Vector3.INF
	_trail_accumulator = 0.0
	_direction_by_progress = 0.0
	_clear_motes()
	_primary.show()
	return true


func advance(delta: float, opacity := 1.0) -> bool:
	if not _playing or _primary == null or delta <= 0.0:
		return false
	_elapsed += delta
	var progress := clampf(_elapsed / _duration, 0.0, 1.0)
	var finish := _elapsed >= _duration
	var reach := minf(arrival_snap, _path_length)
	var glide := lerpf(reach, _path_length, smoothstep(0.0, 1.0, progress))
	var base := _sample_path(glide)
	_direction = _path_tangent(glide)
	var side := Vector3(-_direction.z, 0.0, _direction.x)
	var lift := hover_height + sin(progress * PI) * arc_height
	var sway := sin(progress * TAU * 1.2) * sin(progress * PI) * sway_amp
	var pos := base + Vector3.UP * lift + side * sway
	_primary.global_position = pos
	var breach := 1.0 + 0.05 * sin(progress * TAU * 1.5)
	_primary.scale = Vector3.ONE * main_scale * breach
	var alpha := smoothstep(0.0, 0.14, progress) * (1.0 - smoothstep(0.58, 1.0, progress)) * opacity
	_primary_mat.albedo_color = Color(main_color, alpha)
	if _core != null and _core_mats_valid():
		_core_mat.albedo_color = Color(core_color, alpha)
	_halo_mat.albedo_color = Color(halo_color, alpha * (0.32 + 0.06 * sin(progress * TAU * 2.0)))
	_update_echoes(glide, progress, alpha, breach, lift, side)
	var trail_opacity := smoothstep(0.0, 0.10, progress) * (1.0 - smoothstep(0.80, 1.0, progress)) * opacity
	_update_trail(delta, progress, trail_opacity)
	if finish:
		hide_all()
		return false
	return true


func hide_all() -> void:
	_playing = false
	_elapsed = 0.0
	if _primary != null:
		_primary.hide()
	for echo in _echoes:
		echo.hide()
	_clear_motes()


func is_playing() -> bool:
	return _playing


func elapsed() -> float:
	return _elapsed


func visible_spark_count() -> int:
	return _motes.size()


func visible_effect_count() -> int:
	var count := _motes.size()
	if _primary != null and _primary.visible:
		count += 1
	for echo in _echoes:
		if echo.visible:
			count += 1
	return count


func primary_position() -> Vector3:
	if _primary == null or not _primary.visible:
		return Vector3.INF
	return _primary.global_position


func _core_mats_valid() -> bool:
	return _core != null and _core_mat != null


func _clear_motes() -> void:
	_motes.clear()
	if _trail != null and _trail.multimesh != null:
		_trail.multimesh.visible_instance_count = 0


# ------------------------------------------------------------------ 路径与动画

func _sample_path(distance: float) -> Vector3:
	if _path.size() < 2 or _path_length <= 0.0:
		return _path[0] if _path.size() > 0 else Vector3.INF
	var remaining := clampf(distance, 0.0, _path_length)
	for i in range(_path.size() - 1):
		var a := _path[i]
		var b := _path[i + 1]
		var segment := a.distance_to(b)
		if segment <= 0.001:
			continue
		if remaining <= segment:
			return a.lerp(b, remaining / segment)
		remaining -= segment
	return _path[_path.size() - 1]


func _path_tangent(distance: float) -> Vector3:
	var a := _sample_path(maxf(0.0, distance - 0.14))
	var b := _sample_path(minf(_path_length, distance + 0.14))
	var tangent := b - a
	tangent.y = 0.0
	if tangent.length() < 0.0005:
		if _path.size() >= 2:
			var full := _path[_path.size() - 1] - _path[0]
			full.y = 0.0
			if full.length() > 0.0005:
				return full.normalized()
		return Vector3.FORWARD
	return tangent.normalized()


func _update_echoes(glide: float, progress: float, alpha: float, breach: float, lift: float, side: Vector3) -> void:
	for i in _echoes.size():
		var echo := _echoes[i]
		var lag: float = echo_lags[i]
		var at := maxf(0.0, glide - lag)
		var base := _sample_path(at)
		var lag_lift := hover_height + sin(clampf(at / maxf(_path_length, 0.001), 0.0, 1.0) * PI) * arc_height
		var offset := side * (0.10 if i == 0 else -0.13)
		echo.global_position = base + Vector3.UP * (lag_lift - 0.05 * float(i)) + offset
		var echo_alpha := alpha * (0.42 - 0.15 * float(i)) * smoothstep(0.04, 0.26, progress)
		_echo_mats[i].albedo_color = Color(main_color, echo_alpha)
		var sc := (0.66 - 0.16 * float(i)) * main_scale * (0.8 + 0.2 * breach)
		echo.scale = Vector3.ONE * sc
		echo.visible = echo_alpha > 0.012 and _playing


func _update_trail(delta: float, progress: float, opacity: float) -> void:
	var current := _primary.global_position
	if _previous != Vector3.INF and progress < emission_peak:
		_trail_accumulator += delta
		var side := Vector3(-_direction.z, 0.0, _direction.x)
		while _trail_accumulator >= TRAIL_INTERVAL and _motes.size() < MAX_MOTES:
			_trail_accumulator -= TRAIL_INTERVAL
			var weight := 1.0 - _trail_accumulator / delta
			var mote := Mote.new()
			mote.position = _previous.lerp(current, clampf(weight, 0.0, 1.0))
			mote.position += side * _rng.randf_range(-0.11, 0.11) + Vector3.UP * _rng.randf_range(-0.06, 0.06)
			mote.velocity = -_direction * _rng.randf_range(drift_back.x, drift_back.y)
			mote.velocity += side * _rng.randf_range(-side_scatter, side_scatter) + Vector3.UP * _rng.randf_range(float_up.x, float_up.y)
			mote.lifetime = _rng.randf_range(spark_life.x, spark_life.y)
			mote.size = _rng.randf_range(spark_size.x, spark_size.y) * trail_size
			var palette_index := _rng.rand_weighted(trail_weights)
			mote.color = trail_colors[clampi(palette_index, 0, trail_colors.size() - 1)]
			mote.phase = _rng.randf_range(0.0, TAU)
			_motes.append(mote)
		_trail_accumulator = fmod(_trail_accumulator, TRAIL_INTERVAL)
	_previous = current

	var instances := _trail.multimesh
	for i in range(_motes.size() - 1, -1, -1):
		var mote := _motes[i]
		mote.age += delta
		if mote.age >= mote.lifetime:
			_motes.remove_at(i)
			continue
		mote.position += mote.velocity * delta
	for i in _motes.size():
		var mote := _motes[i]
		var life := mote.age / mote.lifetime
		var twinkle := 0.72 + 0.28 * sin(mote.age * spark_twinkle + mote.phase)
		var tint := mote.color
		tint.a = smoothstep(0.0, 0.13, life) * (1.0 - smoothstep(0.22, 1.0, life)) * twinkle * opacity
		var size := mote.size * lerpf(1.0, 0.42, life)
		instances.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), _trail.to_local(mote.position)))
		instances.set_instance_color(i, tint)
	instances.visible_instance_count = _motes.size()


# ------------------------------------------------------------------ 平面造型辅助

## 三角形化一个 2D 轮廓并写入 SurfaceTool（billboard 面片，z 用于分层排序）。
static func add_polygon(st: SurfaceTool, outline: PackedVector2Array, z := 0.0) -> void:
	if outline.size() < 3:
		return
	var indices := Geometry2D.triangulate_polygon(outline)
	if indices.is_empty():
		return
	for idx in indices:
		var p := outline[idx]
		st.add_vertex(Vector3(p.x, p.y, z))


## 以 center 为心、dir 为主轴画一枚菱形（星芒/火星的基本单元）。
static func add_diamond(st: SurfaceTool, center: Vector2, dir: Vector2, length: float, width: float, z := 0.0) -> void:
	var d := dir.normalized()
	if d == Vector2.ZERO:
		d = Vector2.UP
	var n := Vector2(-d.y, d.x)
	add_polygon(st, PackedVector2Array([
		center + d * length, center + n * width, center - d * length, center - n * width,
	]), z)


## 缩放 + 旋转 + 平移一组 2D 轮廓点（用于侧火舌等变体）。
static func transform_outline(outline: PackedVector2Array, scale: float, rot: float, offset: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in outline:
		out.append((p * scale).rotated(rot) + offset)
	return out


## 以 center 为心画一圈环带（魔法法阵 / 星环用）。
static func add_ring(st: SurfaceTool, center: Vector2, outer: float, inner: float, segments := 20, z := 0.0) -> void:
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		add_polygon(st, PackedVector2Array([
			center + d0 * outer, center + d1 * outer, center + d1 * inner, center + d0 * inner,
		]), z)


static func regular_polygon(center: Vector2, radius: float, sides: int, rot := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in sides:
		pts.append(center + Vector2.RIGHT.rotated(rot + TAU * float(i) / float(sides)) * radius)
	return pts

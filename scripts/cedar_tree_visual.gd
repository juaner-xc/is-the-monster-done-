extends PlumTreeVisual
class_name CedarTreeVisual

## 雪松：高窄塔形树冠 + 明显中央主干 + 轮生近水平微垂枝条 + 蓝绿针叶簇 + 枝梢积雪。
## 复用 PlumTreeVisual 的 Builder / _add_segment / _commit / 材质写法，独立场景在
## assets/models/cedar_tree/cedar_tree_model.tscn，不进主场景。

@export var whorl_count: int = 14            ## 轮生枝层数
@export var branches_per_whorl: int = 8      ## 每层主枝数量
@export var needle_clusters: int = 7         ## 每条主枝上的针叶簇采样数
@export var needles_per_cluster: int = 7     ## 单个针叶簇的针叶数
@export var needle_length: float = 0.26      ## 单根针叶半长
@export var snow_amount: float = 0.22        ## 枝梢积雪出现概率
@export var snow_size: float = 0.12          ## 枝梢雪片半宽

const CEDAR_BARK := Color(0.21, 0.15, 0.11)
const CEDAR_NEEDLE := Color(0.16, 0.42, 0.40)
const CEDAR_SNOW := Color(0.92, 0.96, 0.98)

var _needle_sites: Array[Dictionary] = []
var _snow_sites: Array[Dictionary] = []


func _build_tree() -> void:
	_needle_sites.clear()
	_snow_sites.clear()
	var branches := _new_builder()
	var needles := _new_builder()
	var snow := _new_builder()

	_build_trunk(branches)
	_build_whorls(branches)
	_scatter_needles(needles)
	_scatter_snow(snow)

	_commit(branches, _trunk_material(), "CedarBranches")
	_commit(needles, _needle_material(), "CedarNeedles")
	_commit(snow, _snow_material(), "CedarSnow")


func _build_collider() -> void:
	var body := StaticBody3D.new()
	body.name = "TrunkCollider"
	add_child(body)
	var height: float = trunk_height + 0.4
	var shape := CylinderShape3D.new()
	shape.radius = trunk_radius * 1.18
	shape.height = height
	var cs := CollisionShape3D.new()
	cs.name = "TrunkShape"
	cs.shape = shape
	cs.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(cs)


func _build_trunk(builder: Dictionary) -> void:
	var segments: int = 7
	var top := Vector3.ZERO
	for i in segments:
		var t0: float = float(i) / float(segments)
		var t1: float = float(i + 1) / float(segments)
		var r0: float = trunk_radius * pow(1.0 - t0, 0.85) + 0.012
		var r1: float = trunk_radius * pow(1.0 - t1, 0.85) + 0.010
		var next: Vector3 = Vector3(0.012 * float(i + 1), trunk_height * t1, -0.008 * float(i + 1))
		_add_segment(builder, top, next, r0, r1, CEDAR_BARK, 7)
		top = next
	# 尖顶：细长锥形梢头
	var tip: Vector3 = Vector3(0.012 * float(segments + 2), trunk_height + 0.46, -0.008 * float(segments + 2))
	_add_segment(builder, top, tip, 0.012, 0.001, CEDAR_BARK, 5)


func _build_whorls(builder: Dictionary) -> void:
	var layers: int = maxi(whorl_count, 1)
	var span: float = maxf(trunk_height - 0.55, 0.5)
	var step: float = span / float(maxi(layers - 1, 1))
	for layer in layers:
		var t: float = float(layer) / float(maxi(layers - 1, 1))
		var y: float = 0.42 + step * float(layer)
		var length: float = lerpf(2.45, 0.30, pow(t, 0.90))
		var radius: float = trunk_radius * lerpf(0.42, 0.10, t)
		var count: int = maxi(branches_per_whorl, 1)
		var phase: float = _rng.randf_range(0.0, TAU)
		for i in count:
			var phi: float = phase + TAU * float(i) / float(count) + _rng.randf_range(-0.08, 0.08)
			var dir := Vector3(cos(phi), 0.0, sin(phi))
			var start: Vector3 = Vector3(0.012 * y / trunk_height, y, -0.008 * y / trunk_height)
			_add_branch(builder, start, dir, length, radius, t)


func _add_branch(builder: Dictionary, start: Vector3, dir: Vector3, length: float, radius: float, level: float) -> void:
	var stops: Array[float] = [0.0, 0.34, 0.68, 1.0]
	var radii: Array[float] = [radius, radius * 0.72, radius * 0.46, radius * 0.16]
	for i in range(stops.size() - 1):
		var p0: Vector3 = _branch_point(start, dir, length, stops[i])
		var p1: Vector3 = _branch_point(start, dir, length, stops[i + 1])
		_add_segment(builder, p0, p1, radii[i], radii[i + 1], CEDAR_BARK, 5)

	# 主枝上的针叶簇：从内到外都有，越靠外越密
	for j in needles_per_cluster:
		var t: float = (float(j) + 0.7) / float(needles_per_cluster + 0.4)
		_needle_sites.append({"pos": _branch_point(start, dir, length, t), "dir": dir, "level": level})

	# 侧生小枝，进一步撑起塔形轮廓
	for k in 3:
		var t: float = 0.30 + 0.25 * float(k)
		var base: Vector3 = _branch_point(start, dir, length, t)
		for side in [-1.0, 1.0]:
			var phi: float = float(side) * _rng.randf_range(0.65, 1.05)
			var twig_dir: Vector3 = (dir.rotated(Vector3.UP, phi) + Vector3.DOWN * _rng.randf_range(0.10, 0.26)).normalized()
			var twig_len: float = length * _rng.randf_range(0.20, 0.30)
			var twig_end: Vector3 = base + twig_dir * twig_len + Vector3.UP * (-0.04 * twig_len)
			_add_segment(builder, base, twig_end, radius * 0.30, radius * 0.07, CEDAR_BARK, 4)
			for j in 3:
				var site_t: float = 0.34 + 0.30 * float(j)
				_needle_sites.append({"pos": base.lerp(twig_end, site_t), "dir": twig_dir, "level": level})
			if _rng.randf() < snow_amount:
				_snow_sites.append({"pos": twig_end, "dir": twig_dir})

	# 枝梢积雪：只覆盖末段，保持“少量积雪”感
	for j in 2:
		var t: float = lerpf(0.84, 1.02, float(j))
		if _rng.randf() < snow_amount:
			_snow_sites.append({"pos": _branch_point(start, dir, length, t), "dir": dir})


func _branch_point(start: Vector3, dir: Vector3, length: float, t: float) -> Vector3:
	# 先微微上扬、再自然下垂，形成雪松特有的近水平微垂枝
	var rise: float = 0.12 * sin(t * PI) - 0.24 * t * t * (length / 2.45)
	return start + dir * (length * t) + Vector3.UP * rise


func _scatter_needles(builder: Dictionary) -> void:
	for site in _needle_sites:
		var pos: Vector3 = site["pos"]
		var dir: Vector3 = site["dir"]
		for j in needles_per_cluster:
			var phi: float = TAU * float(j) / float(needles_per_cluster) + _rng.randf_range(-0.24, 0.24)
			var radial: Vector3 = _perp_axis(dir, phi)
			var needle_dir: Vector3 = (
				dir * _rng.randf_range(0.30, 0.60)
				+ radial * 0.95
				+ Vector3.UP * _rng.randf_range(0.12, 0.50)
			).normalized()
			var base: Vector3 = pos + radial * _rng.randf_range(0.01, 0.07) + Vector3.UP * _rng.randf_range(-0.03, 0.03)
			_add_needle(builder, base, needle_dir)


func _add_needle(builder: Dictionary, base: Vector3, dir: Vector3) -> void:
	var across: Vector3 = _perp_axis(dir, 0.0)
	var w: float = needle_length * _rng.randf_range(0.12, 0.20)
	var mid: Vector3 = base + dir * (needle_length * 0.48)
	var tip: Vector3 = base + dir * needle_length
	var tint: float = _rng.randf_range(-0.035, 0.045)
	var color := Color(
		clampf(CEDAR_NEEDLE.r + tint * 0.25, 0.0, 1.0),
		clampf(CEDAR_NEEDLE.g + tint, 0.0, 1.0),
		clampf(CEDAR_NEEDLE.b + tint * 0.80, 0.0, 1.0)
	)
	var i0: int = _push(builder, base - across * w, color)
	var i1: int = _push(builder, base + across * w, color)
	var i2: int = _push(builder, mid + across * w * 0.65, color)
	var i3: int = _push(builder, tip, color)
	_tri(builder, i0, i1, i2)
	_tri(builder, i1, i3, i2)


func _scatter_snow(builder: Dictionary) -> void:
	for site in _snow_sites:
		var pos: Vector3 = site["pos"]
		var dir: Vector3 = site["dir"]
		var across: Vector3 = Vector3(dir.z, 0.0, -dir.x).normalized()
		if across.length_squared() < 0.001:
			across = Vector3.RIGHT
		for j in 2:
			var center: Vector3 = pos + across * _rng.randf_range(-0.04, 0.04) + Vector3.UP * _rng.randf_range(0.015, 0.05)
			var half_w: float = snow_size * _rng.randf_range(0.7, 1.2)
			_add_quad(builder, center, across, dir, half_w, snow_size * 0.30, CEDAR_SNOW)


func _perp_axis(dir: Vector3, phi: float) -> Vector3:
	var ref := Vector3.UP
	if absf(dir.dot(ref)) > 0.92:
		ref = Vector3.RIGHT
	var right: Vector3 = dir.cross(ref).normalized()
	var forward: Vector3 = dir.cross(right).normalized()
	return (right * cos(phi) + forward * sin(phi)).normalized()


func _needle_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.88
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _snow_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.56
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

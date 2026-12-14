extends PlumTreeVisual
class_name FirethornTreeVisual

## 火棘树：低处多主干、宽圆不规则树冠、深绿小叶与成簇红橙浆果。
## 复用 PlumTreeVisual 的 Builder / _add_segment / _commit / 材质写法；独立场景在
## assets/models/firethorn_tree/firethorn_tree_model.tscn，不进主场景。

@export var stem_count: int = 5              ## 从低处分开的主干数量
@export var leaf_count: int = 22000          ## 叶片总数
@export var leaf_size: float = 0.062         ## 单叶半长
@export var berry_count: int = 900           ## 浆果总数
@export var berry_cluster_count: int = 180   ## 浆果簇数量
@export var berry_radius: float = 0.022      ## 单颗浆果半径

const FIRETHORN_BARK := Color(0.25, 0.18, 0.14)
const FIRETHORN_LEAF := Color(0.16, 0.36, 0.18)
const FIRETHORN_BERRY_RED := Color(0.76, 0.05, 0.04)
const FIRETHORN_BERRY_ORANGE := Color(0.96, 0.34, 0.07)

var _leaf_sites: Array[Dictionary] = []
var _berry_sites: Array[Vector3] = []
var _trunk_segments: Array[Dictionary] = []


func _build_tree() -> void:
	_leaf_sites.clear()
	_berry_sites.clear()
	_trunk_segments.clear()
	_rng.seed = seed

	var branches := _new_builder()
	var leaves := _new_builder()
	var berries := _new_builder()

	# 短共同根桩，主干从低处向外分开
	var root_top := Vector3(0.0, trunk_height * 0.30, 0.0)
	_add_segment(branches, Vector3.ZERO, root_top, trunk_radius * 1.08, trunk_radius * 1.05, FIRETHORN_BARK, 9)
	_trunk_segments.append({"start": Vector3.ZERO, "end": root_top, "radius": trunk_radius * 1.08})

	var actual_stems: int = maxi(2, stem_count)
	for i in actual_stems:
		var phi: float = TAU * float(i) / float(actual_stems) + _rng.randf_range(-0.24, 0.24)
		var lean: float = _rng.randf_range(0.34, 0.62)
		var start: Vector3 = root_top + Vector3(cos(phi), 0.0, sin(phi)) * trunk_radius * 0.65
		var direction := Vector3(cos(phi) * lean, 1.0, sin(phi) * lean).normalized()
		var length: float = trunk_height * _rng.randf_range(0.94, 1.14)
		var radius: float = trunk_radius * _rng.randf_range(0.44, 0.62)
		_grow_firethorn(start, direction, length, radius, branch_depth, branches, true)

	# 中央主枝略高，外围低侧枝拉宽树冠基部
	_grow_firethorn(root_top, Vector3(0.03, 1.0, -0.04).normalized(), trunk_height * 1.05, trunk_radius * 0.50, branch_depth, branches, true)
	for i in 3:
		var phi: float = TAU * float(i) / 3.0 + 0.35 + _rng.randf_range(-0.2, 0.2)
		var start := Vector3(0.0, trunk_height * _rng.randf_range(0.30, 0.52), 0.0)
		var direction := Vector3(cos(phi) * 1.10, 0.86, sin(phi) * 1.10).normalized()
		_grow_firethorn(start, direction, trunk_height * _rng.randf_range(0.72, 0.96), trunk_radius * 0.34, branch_depth - 1, branches, false)

	_scatter_leaves(leaves)
	_scatter_berries(berries)
	_commit(branches, _trunk_material(), "FirethornBranches")
	_commit(leaves, _leaf_material(), "FirethornLeaves")
	_commit(berries, _berry_material(), "FirethornBerries")


func _grow_firethorn(start: Vector3, direction: Vector3, length: float, radius: float, depth: int, builder: Dictionary, is_trunk: bool) -> void:
	var axis: Vector3 = direction.normalized()
	var end: Vector3 = start + axis * length
	var taper: float = radius * 0.78
	_add_segment(builder, start, end, radius, taper, FIRETHORN_BARK, 6 if is_trunk else 5)

	if is_trunk and radius > trunk_radius * 0.30:
		_trunk_segments.append({"start": start, "end": end, "radius": radius})

	# 细枝上挂叶；越靠末梢越密
	if radius < trunk_radius * 0.52:
		for i in 3:
			var t: float = (float(i) + 0.35) / 3.0
			var site: Vector3 = start.lerp(end, t)
			if site.y > trunk_height * 0.55:
				_leaf_sites.append({"pos": site, "dir": axis})

	if depth <= 2:
		_berry_sites.append(start.lerp(end, 0.62))
		_berry_sites.append(end)
	if depth <= 0:
		return

	var ref := Vector3.UP
	if absf(axis.dot(ref)) > 0.95:
		ref = Vector3.RIGHT
	var right: Vector3 = axis.cross(ref).normalized()
	var forward: Vector3 = axis.cross(right).normalized()
	var child_count: int = 3 if depth >= 3 else 2
	for i in child_count:
		var phi: float = TAU * float(i) / float(child_count) + _rng.randf_range(-0.32, 0.32)
		var radial: Vector3 = (right * cos(phi) + forward * sin(phi)).normalized()
		var tilt_axis: Vector3 = axis.cross(radial).normalized()
		var angle_deg: float = _rng.randf_range(26.0, 48.0)
		if depth <= 2:
			angle_deg += _rng.randf_range(4.0, 14.0)
		var child_dir: Vector3 = axis.rotated(tilt_axis, deg_to_rad(angle_deg)).normalized()
		child_dir.y = maxf(child_dir.y, 0.12 if depth <= 2 else 0.22)
		child_dir = (child_dir + radial * 0.10).normalized()
		var child_start: Vector3 = end - axis * radius * 0.12
		_grow_firethorn(
			child_start,
			child_dir,
			length * _rng.randf_range(0.62, 0.78),
			taper * _rng.randf_range(0.62, 0.78),
			depth - 1,
			builder,
			false
		)


func _scatter_leaves(builder: Dictionary) -> void:
	if _leaf_sites.is_empty():
		return
	var total: int = maxi(1, int(float(leaf_count) / float(_leaf_sites.size())))
	for site in _leaf_sites:
		var pos: Vector3 = site["pos"] as Vector3
		var dir: Vector3 = site["dir"] as Vector3
		for j in total:
			var spread: float = leaf_size * 3.2
			var center: Vector3 = pos + Vector3(
				_rng.randf_range(-spread, spread),
				_rng.randf_range(-spread, spread),
				_rng.randf_range(-spread, spread)
			)
			_add_leaf(builder, center, dir)


func _add_leaf(builder: Dictionary, center: Vector3, branch_dir: Vector3) -> void:
	var along: Vector3 = branch_dir.rotated(
		Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)).normalized(),
		_rng.randf_range(-0.65, 0.65)
	).normalized()
	var normal_seed: Vector3 = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.6, 1.0), _rng.randf_range(-1.0, 1.0)).normalized()
	var across: Vector3 = along.cross(normal_seed)
	if across.length_squared() < 0.001:
		across = Vector3.RIGHT.cross(along)
	across = across.normalized()
	var tint: float = _rng.randf_range(-0.035, 0.055)
	var color := Color(
		clampf(FIRETHORN_LEAF.r + tint * 0.4, 0.0, 1.0),
		clampf(FIRETHORN_LEAF.g + tint, 0.0, 1.0),
		clampf(FIRETHORN_LEAF.b + tint * 0.35, 0.0, 1.0)
	)
	var w: float = leaf_size * _rng.randf_range(0.34, 0.54)
	var h: float = leaf_size * _rng.randf_range(0.80, 1.15)
	var base: int = int((builder["verts"] as Array).size())
	_push(builder, center + along * h, color)
	_push(builder, center + across * w, color)
	_push(builder, center - along * h, color)
	_push(builder, center - across * w, color)
	_tri(builder, base, base + 1, base + 2)
	_tri(builder, base, base + 2, base + 3)


func _scatter_berries(builder: Dictionary) -> void:
	if _berry_sites.is_empty():
		return
	var clusters: int = maxi(1, berry_cluster_count)
	var per_cluster: int = maxi(1, int(float(berry_count) / float(clusters)))
	for c in clusters:
		var site: Vector3 = _berry_sites[_rng.randi_range(0, _berry_sites.size() - 1)]
		var cluster_spread: float = berry_radius * _rng.randf_range(3.0, 5.2)
		var center: Vector3 = site + Vector3(
			_rng.randf_range(-cluster_spread, cluster_spread),
			_rng.randf_range(-cluster_spread, cluster_spread),
			_rng.randf_range(-cluster_spread, cluster_spread)
		)
		# 果簇略向外推，挂在小枝末梢外侧，避免被叶片完全遮住
		var outward := Vector3(center.x, 0.0, center.z)
		if outward.length_squared() > 0.02:
			center += outward.normalized() * berry_radius * _rng.randf_range(2.0, 6.0)
		var cluster_tint: float = _rng.randf_range(0.0, 0.35)
		for j in per_cluster:
			var spread: float = berry_radius * _rng.randf_range(1.2, 3.0)
			var berry_center: Vector3 = center + Vector3(
				_rng.randf_range(-spread, spread),
				_rng.randf_range(-spread, spread),
				_rng.randf_range(-spread, spread)
			)
			_add_berry(builder, berry_center, clampf(cluster_tint + _rng.randf_range(-0.14, 0.14), 0.0, 1.0))


func _add_berry(builder: Dictionary, center: Vector3, tint: float) -> void:
	var r: float = berry_radius * _rng.randf_range(0.78, 1.18)
	var color := FIRETHORN_BERRY_RED.lerp(FIRETHORN_BERRY_ORANGE, tint)
	var base: int = int((builder["verts"] as Array).size())
	_push(builder, center + Vector3.UP * r, color)
	_push(builder, center - Vector3.UP * r, color)
	_push(builder, center + Vector3.RIGHT * r, color)
	_push(builder, center - Vector3.RIGHT * r, color)
	_push(builder, center + Vector3.FORWARD * r, color)
	_push(builder, center - Vector3.FORWARD * r, color)
	_tri(builder, base, base + 2, base + 4)
	_tri(builder, base, base + 4, base + 3)
	_tri(builder, base, base + 3, base + 5)
	_tri(builder, base, base + 5, base + 2)
	_tri(builder, base + 1, base + 4, base + 2)
	_tri(builder, base + 1, base + 3, base + 4)
	_tri(builder, base + 1, base + 5, base + 3)
	_tri(builder, base + 1, base + 2, base + 5)


func _build_collider() -> void:
	var body := StaticBody3D.new()
	body.name = "TrunkCollider"
	for segment in _trunk_segments:
		var start: Vector3 = segment["start"] as Vector3
		var end: Vector3 = segment["end"] as Vector3
		var radius: float = float(segment["radius"])
		if (end - start).length_squared() < 0.001:
			continue
		var axis: Vector3 = (end - start).normalized()
		var x_axis: Vector3 = axis.cross(Vector3.UP)
		if x_axis.length_squared() < 0.001:
			x_axis = Vector3.RIGHT
		x_axis = x_axis.normalized()
		var z_axis: Vector3 = x_axis.cross(axis).normalized()
		var shape := CylinderShape3D.new()
		shape.radius = radius * 1.35
		shape.height = (end - start).length() + radius
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.transform = Transform3D(Basis(x_axis, axis, z_axis), (start + end) * 0.5)
		body.add_child(cs)
	add_child(body)


func _leaf_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.88
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _berry_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.42
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

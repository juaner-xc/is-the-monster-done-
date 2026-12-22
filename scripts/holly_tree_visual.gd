extends PlumTreeVisual
class_name HollyTreeVisual

## 冬青树：低分枝宽冠 + 深绿小叶 + 红色浆果。复用 PlumTreeVisual 的网格工具。
## 独立场景在 assets/models/holly_tree/holly_tree_model.tscn，不进主场景。

@export var leaf_count: int = 16000    ## 叶片总数
@export var berry_count: int = 130     ## 红果总数
@export var leaf_size: float = 0.085   ## 单叶半长
@export var berry_radius: float = 0.045 ## 红果半径

const HOLLY_BARK := Color(0.30, 0.27, 0.23)
const HOLLY_LEAF := Color(0.20, 0.34, 0.14)
const HOLLY_BERRY := Color(0.68, 0.04, 0.06)

var _leaf_sites: Array[Dictionary] = []
var _berry_sites: Array[Vector3] = []


func _build_tree() -> void:
	_leaf_sites.clear()
	_berry_sites.clear()
	var branches := _new_builder()
	var leaves := _new_builder()
	var berries := _new_builder()

	var trunk_top: Vector3 = Vector3.ZERO
	var trunk_dir: Vector3 = Vector3(0.02, 1.0, 0.01).normalized()
	for i in 2:
		var seg_len: float = trunk_height * 0.5
		var r0: float = trunk_radius * (1.0 - float(i) * 0.14)
		var r1: float = trunk_radius * (0.86 - float(i) * 0.14)
		var next: Vector3 = trunk_top + trunk_dir * seg_len
		_add_segment(branches, trunk_top, next, r0, r1, HOLLY_BARK, 7)
		trunk_top = next

	var main_count: int = 6
	for i in main_count:
		var phi: float = TAU * float(i) / float(main_count) + _rng.randf_range(-0.18, 0.18)
		var horiz: float = 0.55 if i < 3 else 0.42
		var vert: float = 1.00 if i < 3 else 1.15
		var main_len: float = 2.00 if i < 3 else 2.60
		var d: Vector3 = Vector3(cos(phi) * horiz, vert + _rng.randf_range(-0.08, 0.08), sin(phi) * horiz).normalized()
		_grow_holly(trunk_top - Vector3(0.0, 0.05, 0.0), d, main_len * _rng.randf_range(0.88, 1.12), trunk_radius * 0.42, branch_depth, branches)
	_grow_holly(trunk_top, Vector3(0.02, 1.0, 0.01).normalized(), 2.60, trunk_radius * 0.38, branch_depth, branches)
	for i in 3:
		var phi: float = TAU * float(i) / 3.0 + 0.4
		var d: Vector3 = Vector3(cos(phi) * 0.55, 0.95, sin(phi) * 0.55).normalized()
		_grow_holly(Vector3(0.0, 0.85 + float(i) * 0.36, 0.0), d, 1.60, trunk_radius * 0.32, branch_depth - 1, branches)

	_scatter_leaves(leaves)
	_scatter_berries(berries)
	_commit(branches, _trunk_material(), "HollyBranches")
	_commit(leaves, _leaf_material(), "HollyLeaves")
	_commit(berries, _berry_material(), "HollyBerries")


func _grow_holly(start: Vector3, direction: Vector3, length: float, radius: float, depth: int, builder: Dictionary) -> void:
	var axis: Vector3 = direction.normalized()
	var end: Vector3 = start + axis * length
	var taper: float = radius * 0.80
	_add_segment(builder, start, end, radius, taper, HOLLY_BARK, 6)

	if radius < trunk_radius * 0.62:
		for i in 3:
			var t: float = (float(i) + 0.5) / 3.0
			var leaf_pos: Vector3 = start.lerp(end, t)
			if leaf_pos.y > trunk_height * 0.38:
				_leaf_sites.append({"pos": leaf_pos, "dir": axis})
	if depth <= 1:
		_berry_sites.append(end)
	if depth <= 0:
		return

	var ref := Vector3.UP
	if absf(axis.dot(ref)) > 0.95:
		ref = Vector3.RIGHT
	var right: Vector3 = axis.cross(ref).normalized()
	var forward: Vector3 = axis.cross(right).normalized()
	var child_count: int = 2 if depth >= 3 else 3
	for i in child_count:
		var phi: float = TAU * float(i) / float(child_count) + _rng.randf_range(-0.28, 0.28)
		var radial: Vector3 = (right * cos(phi) + forward * sin(phi)).normalized()
		var tilt_axis: Vector3 = axis.cross(radial).normalized()
		var angle: float = deg_to_rad(_rng.randf_range(20.0, 40.0))
		var child_dir: Vector3 = axis.rotated(tilt_axis, angle).normalized()
		child_dir.y = maxf(child_dir.y, 0.30)
		child_dir = child_dir.normalized()
		var child_start: Vector3 = end - axis * radius * 0.12
		_grow_holly(child_start, child_dir, length * _rng.randf_range(0.66, 0.78), taper * _rng.randf_range(0.60, 0.74), depth - 1, builder)


func _scatter_leaves(builder: Dictionary) -> void:
	if _leaf_sites.is_empty():
		return
	var per_site: int = maxi(1, leaf_count / _leaf_sites.size())
	for site in _leaf_sites:
		var pos: Vector3 = site["pos"] as Vector3
		var dir: Vector3 = site["dir"] as Vector3
		for j in per_site:
			var spread: float = leaf_size * 3.0
			var center: Vector3 = pos + Vector3(
				_rng.randf_range(-spread, spread),
				_rng.randf_range(-spread, spread),
				_rng.randf_range(-spread, spread)
			)
			_add_leaf(builder, center, dir)


func _add_leaf(builder: Dictionary, center: Vector3, branch_dir: Vector3) -> void:
	var along: Vector3 = branch_dir.rotated(
		Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)).normalized(),
		_rng.randf_range(-0.55, 0.55)
	).normalized()
	var normal_seed: Vector3 = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.6, 1.0), _rng.randf_range(-1.0, 1.0)).normalized()
	var across: Vector3 = along.cross(normal_seed)
	if across.length_squared() < 0.001:
		across = Vector3.RIGHT.cross(along)
	across = across.normalized()
	var tint: float = _rng.randf_range(-0.05, 0.08)
	var color := Color(
		clampf(HOLLY_LEAF.r + tint * 0.5, 0.0, 1.0),
		clampf(HOLLY_LEAF.g + tint, 0.0, 1.0),
		clampf(HOLLY_LEAF.b + tint * 0.4, 0.0, 1.0)
	)
	var w: float = leaf_size * _rng.randf_range(0.42, 0.62)
	var h: float = leaf_size * _rng.randf_range(0.85, 1.20)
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
	for j in berry_count:
		var site: Vector3 = _berry_sites[_rng.randi_range(0, _berry_sites.size() - 1)]
		var spread: float = berry_radius * 5.0
		var center: Vector3 = site + Vector3(
			_rng.randf_range(-spread, spread),
			_rng.randf_range(-spread, spread),
			_rng.randf_range(-spread, spread)
		)
		_add_berry(builder, center)


func _add_berry(builder: Dictionary, center: Vector3) -> void:
	var r: float = berry_radius * _rng.randf_range(0.75, 1.15)
	var tint: float = _rng.randf_range(-0.06, 0.06)
	var color := Color(clampf(HOLLY_BERRY.r + tint, 0.0, 1.0), HOLLY_BERRY.g, HOLLY_BERRY.b)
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


func _leaf_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.85
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _berry_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.55
	mat.vertex_color_use_as_albedo = true
	return mat

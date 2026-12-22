extends PlumTreeVisual
class_name SilverTreeVisual

## 细高银叶树：直立主干 + 窄冠递归枝条 + 银蓝色叶片合并网格。
## 复用 PlumTreeVisual 的网格/材质工具，独立场景在 assets/models/silver_tree/silver_tree_model.tscn。

@export var leaf_count: int = 5200      ## 叶片总数
@export var leaf_size: float = 0.085    ## 单叶半长

const SILVER_TRUNK := Color(0.36, 0.33, 0.30)
const SILVER_LEAF := Color(0.76, 0.83, 0.88)

var _leaf_sites: Array[Dictionary] = []


func _build_tree() -> void:
	_leaf_sites.clear()
	var branches := _new_builder()
	var leaves := _new_builder()
	var start_dir: Vector3 = Vector3(0.02, 1.0, 0.01).normalized()
	_grow(Vector3.ZERO, start_dir, trunk_height, trunk_radius, branch_depth, branches)
	# 下部侧枝，填补窄冠下半段
	for i in 4:
		var phi: float = TAU * float(i) / 4.0 + 0.35
		var dir: Vector3 = Vector3(cos(phi) * 0.55, 0.90, sin(phi) * 0.55).normalized()
		_grow(Vector3(0.0, 0.90 + float(i) * 0.45, 0.0), dir, 1.30, trunk_radius * 0.48, branch_depth - 2, branches)
	_scatter_leaves(leaves)
	_commit(branches, _trunk_material(), "SilverBranches")
	_commit(leaves, _leaf_material(), "SilverLeaves")


func _grow(start: Vector3, direction: Vector3, length: float, radius: float, depth: int, builder: Dictionary) -> void:
	var axis: Vector3 = direction.normalized()
	var end: Vector3 = start + axis * length
	var taper: float = radius * 0.78
	_add_segment(builder, start, end, radius, taper, SILVER_TRUNK, 6)

	# 沿枝段布点，让叶片覆盖整棵树而不只挂在末梢
	for i in 3:
		var t: float = (float(i) + 0.5) / 3.0
		var leaf_pos: Vector3 = start.lerp(end, t)
		if leaf_pos.y > trunk_height * 0.55:
			_leaf_sites.append({"pos": leaf_pos, "dir": axis})

	if depth <= 0:
		return

	var child_count: int = 2 if depth >= 4 else 3
	var ref := Vector3.UP
	if absf(axis.dot(ref)) > 0.95:
		ref = Vector3.RIGHT
	var right: Vector3 = axis.cross(ref).normalized()
	var forward: Vector3 = axis.cross(right).normalized()
	for i in child_count:
		var phi: float = TAU * float(i) / float(child_count) + _rng.randf_range(-0.22, 0.22)
		var radial: Vector3 = (right * cos(phi) + forward * sin(phi)).normalized()
		var tilt_axis: Vector3 = axis.cross(radial).normalized()
		var angle: float = deg_to_rad(_rng.randf_range(18.0, 40.0))
		var child_dir: Vector3 = axis.rotated(tilt_axis, angle).normalized()
		child_dir.y = maxf(child_dir.y, 0.35)
		child_dir = child_dir.normalized()
		var child_start: Vector3 = end - axis * radius * 0.12
		_grow(child_start, child_dir, length * _rng.randf_range(0.70, 0.82), taper * _rng.randf_range(0.60, 0.74), depth - 1, builder)


func _scatter_leaves(builder: Dictionary) -> void:
	if _leaf_sites.is_empty():
		return
	var per_site: int = maxi(1, leaf_count / _leaf_sites.size())
	for site in _leaf_sites:
		var pos: Vector3 = site["pos"] as Vector3
		var dir: Vector3 = site["dir"] as Vector3
		for j in per_site:
			var spread: float = leaf_size * 4.5
			var center: Vector3 = pos + Vector3(
				_rng.randf_range(-spread, spread),
				_rng.randf_range(-spread, spread),
				_rng.randf_range(-spread, spread)
			)
			_add_leaf(builder, center, dir)


func _add_leaf(builder: Dictionary, center: Vector3, branch_dir: Vector3) -> void:
	var along: Vector3 = branch_dir.rotated(
		Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)).normalized(),
		_rng.randf_range(-0.45, 0.45)
	).normalized()
	var normal_seed: Vector3 = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.6, 1.0), _rng.randf_range(-1.0, 1.0)).normalized()
	var across: Vector3 = along.cross(normal_seed)
	if across.length_squared() < 0.001:
		across = Vector3.RIGHT.cross(along)
	across = across.normalized()
	var tint: float = _rng.randf_range(-0.06, 0.10)
	var color := Color(
		clampf(SILVER_LEAF.r + tint, 0.0, 1.0),
		clampf(SILVER_LEAF.g + tint, 0.0, 1.0),
		clampf(SILVER_LEAF.b + tint, 0.0, 1.0)
	)
	var w: float = leaf_size * _rng.randf_range(0.26, 0.42)
	var h: float = leaf_size * _rng.randf_range(0.8, 1.2)
	var base: int = int((builder["verts"] as Array).size())
	_push(builder, center + along * h, color)
	_push(builder, center + across * w, color)
	_push(builder, center - along * h, color)
	_push(builder, center - across * w, color)
	_tri(builder, base, base + 1, base + 2)
	_tri(builder, base, base + 2, base + 3)


func _leaf_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.82
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

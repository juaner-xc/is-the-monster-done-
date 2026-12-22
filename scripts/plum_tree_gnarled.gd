extends PlumTreeVisual
class_name PlumTreeGnarled

## 老梅桩：弯曲粗干 + 外露树根 + 稀疏花枝。复用 PlumTreeVisual 的网格与花片工具。
## 独立场景在 assets/models/plum_tree/plum_tree_gnarled.tscn，不进主场景。

@export var root_count: int = 6
@export var branch_count: int = 6


func _build_tree() -> void:
	_tips.clear()
	var branches := _new_builder()
	var blossoms := _new_builder()

	# 扭曲主干：由几段连续锥形圆管组成，整体略向一侧倾斜
	var pts: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.06, 0.45, 0.02),
		Vector3(0.28, 0.95, 0.12),
		Vector3(0.22, 1.48, 0.24),
		Vector3(-0.05, 2.0, 0.18),
	]
	var radii: Array[float] = [
		trunk_radius * 1.8,
		trunk_radius * 1.35,
		trunk_radius * 1.0,
		trunk_radius * 0.68,
		trunk_radius * 0.38,
	]
	_add_polyline(branches, pts, radii, 7)
	_build_roots(branches, pts[0])
	_build_branches(branches, pts)

	_scatter_blossoms(blossoms)
	_commit(branches, _trunk_material(), "GnarledBranches")
	_commit(blossoms, _blossom_material(), "GnarledBlossoms")


func _add_polyline(builder: Dictionary, points: Array[Vector3], radii: Array[float], sides: int) -> void:
	for i in points.size() - 1:
		_add_segment(builder, points[i], points[i + 1], radii[i], radii[i + 1], TRUNK_COLOR, sides)


func _build_roots(builder: Dictionary, origin: Vector3) -> void:
	for i in root_count:
		var a: float = TAU * float(i) / float(root_count) + _rng.randf_range(-0.22, 0.22)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var reach: float = _rng.randf_range(0.75, 1.25)
		var p0: Vector3 = origin + Vector3(0.0, 0.20, 0.0)
		var p1: Vector3 = origin + dir * reach * 0.45 + Vector3(0.0, -0.02, 0.0)
		var p2: Vector3 = origin + dir * reach + Vector3(0.0, -0.12, 0.0)
		var r0: float = trunk_radius * 0.45
		var r1: float = trunk_radius * 0.20
		_add_segment(builder, p0, p1, r0, r1, TRUNK_COLOR, 6)
		_add_segment(builder, p1, p2, r1, 0.008, TRUNK_COLOR, 5)


func _build_branches(builder: Dictionary, trunk: Array[Vector3]) -> void:
	var anchors: Array[Vector3] = [trunk[2], trunk[3], trunk[4]]
	for i in branch_count:
		var anchor: Vector3 = anchors[i % anchors.size()]
		var a: float = TAU * float(i) / float(branch_count) + _rng.randf_range(-0.25, 0.25)
		var dir := Vector3(cos(a) * 0.95, _rng.randf_range(0.35, 0.75), sin(a) * 0.95).normalized()
		var p1: Vector3 = anchor + dir * 0.55
		var p2: Vector3 = p1 + dir * 0.60 + Vector3(_rng.randf_range(-0.12, 0.12), 0.12, _rng.randf_range(-0.12, 0.12))
		var p3: Vector3 = p2 + dir * 0.48 + Vector3(_rng.randf_range(-0.10, 0.10), 0.06, _rng.randf_range(-0.10, 0.10))
		var pts: Array[Vector3] = [anchor, p1, p2, p3]
		var radii: Array[float] = [trunk_radius * 0.32, trunk_radius * 0.20, trunk_radius * 0.11, trunk_radius * 0.045]
		_add_polyline(builder, pts, radii, 6)
		_tips.append(p2)
		_build_twigs(builder, p3, dir)


func _build_twigs(builder: Dictionary, origin: Vector3, parent_dir: Vector3) -> void:
	for i in 5:
		var side := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.2, 0.5), _rng.randf_range(-1.0, 1.0)).normalized()
		var angle: float = deg_to_rad(_rng.randf_range(24.0, 55.0))
		var dir: Vector3 = parent_dir.rotated(side, angle).normalized()
		dir.y = maxf(dir.y, 0.15)
		dir = dir.normalized()
		var p1: Vector3 = origin + dir * 0.22
		var p2: Vector3 = p1 + dir * 0.20
		_add_segment(builder, origin, p1, trunk_radius * 0.035, trunk_radius * 0.018, TRUNK_COLOR, 5)
		_add_segment(builder, p1, p2, trunk_radius * 0.018, 0.005, TRUNK_COLOR, 5)
		_tips.append(p1)
		_tips.append(p2)


func _scatter_blossoms(builder: Dictionary) -> void:
	if _tips.is_empty():
		return
	var per_tip: int = maxi(1, blossom_count / _tips.size())
	for tip in _tips:
		for j in per_tip:
			var spread: float = blossom_size * 9.0
			var center: Vector3 = tip + Vector3(
				_rng.randf_range(-spread, spread),
				_rng.randf_range(-spread, spread),
				_rng.randf_range(-spread, spread)
			)
			_add_blossom(builder, center)

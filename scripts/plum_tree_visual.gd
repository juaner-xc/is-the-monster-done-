extends Node3D
class_name PlumTreeVisual

## 程序化梅树：递归锥形树枝 + 合并花片网格。挂在 assets/models/plum_tree/plum_tree_model.tscn 上即可使用。

@export var trunk_height: float = 1.35      ## 主干长度
@export var trunk_radius: float = 0.20      ## 主干根部半径
@export var branch_depth: int = 5           ## 树枝递归层数
@export var blossom_count: int = 3200       ## 花朵总数
@export var blossom_size: float = 0.034     ## 单朵花尺寸
@export var seed: int = 11                  ## 随机种子

const TRUNK_COLOR := Color(0.12, 0.10, 0.10)
const BLOSSOM_COLOR := Color(0.93, 0.76, 0.84)

var _rng := RandomNumberGenerator.new()
var _tips: Array[Vector3] = []


func _ready() -> void:
	_rng.seed = seed
	_build_tree()
	_build_collider()


func _build_tree() -> void:
	_tips.clear()
	var branches := _new_builder()
	var blossoms := _new_builder()

	# 主干：两段基本竖直，避免整棵树歪斜
	var trunk_top: Vector3 = Vector3.ZERO
	var trunk_dir: Vector3 = Vector3(0.02, 1.0, 0.01).normalized()
	for i in 2:
		var seg_len: float = trunk_height * 0.5
		var r0: float = trunk_radius * (1.0 - float(i) * 0.12)
		var r1: float = trunk_radius * (0.88 - float(i) * 0.12)
		var next: Vector3 = trunk_top + trunk_dir * seg_len
		_add_segment(branches, trunk_top, next, r0, r1, TRUNK_COLOR, 7)
		trunk_top = next

	# 顶端放射主枝，再从主干中段补两根侧枝
	var main_count: int = 5
	for i in main_count:
		var a: float = TAU * float(i) / float(main_count) + _rng.randf_range(-0.18, 0.18)
		var d: Vector3 = Vector3(cos(a) * 0.78, 0.86, sin(a) * 0.78).normalized()
		_grow(trunk_top - Vector3(0.0, 0.06, 0.0), d, trunk_height * 0.72, trunk_radius * 0.62, branch_depth - 1, branches)
	for i in 2:
		var a: float = TAU * float(i) / 2.0 + _rng.randf_range(-0.3, 0.3)
		var d: Vector3 = Vector3(cos(a) * 0.92, 0.48, sin(a) * 0.92).normalized()
		_grow(Vector3(0.0, trunk_height * 0.52, 0.0), d, trunk_height * 0.5, trunk_radius * 0.38, branch_depth - 2, branches)

	_scatter_blossoms(blossoms)
	_commit(branches, _trunk_material(), "PlumBranches")
	_commit(blossoms, _blossom_material(), "PlumBlossoms")


func _build_collider() -> void:
	var body := StaticBody3D.new()
	body.name = "TrunkCollider"
	add_child(body)
	var shape := CylinderShape3D.new()
	shape.radius = trunk_radius * 1.25
	var height: float = trunk_height + 0.8
	shape.height = height
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(cs)


func _new_builder() -> Dictionary:
	return {"verts": [], "colors": [], "indices": []}


func _push(builder: Dictionary, pos: Vector3, color: Color) -> int:
	var verts: Array = builder["verts"]
	var colors: Array = builder["colors"]
	var index: int = verts.size()
	verts.append(pos)
	colors.append(color)
	return index


func _tri(builder: Dictionary, a: int, b: int, c: int) -> void:
	var indices: Array = builder["indices"]
	indices.append(a)
	indices.append(b)
	indices.append(c)


func _grow(start: Vector3, direction: Vector3, length: float, radius: float, depth: int, builder: Dictionary) -> void:
	var axis: Vector3 = direction.normalized()
	var end: Vector3 = start + axis * length
	var taper: float = radius * 0.84
	_add_segment(builder, start, end, radius, taper, TRUNK_COLOR, 6)
	# 中级和末级枝条都挂花，避免粗枝到花团之间出现空档
	if depth <= 1:
		_tips.append(end)
	if depth <= 0:
		return

	var child_count: int = 2 if depth >= 3 else 3
	for i in child_count:
		var side := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.2, 0.6), _rng.randf_range(-1.0, 1.0)).normalized()
		var angle: float = deg_to_rad(_rng.randf_range(26.0, 50.0))
		var child_dir: Vector3 = axis.rotated(side, angle).normalized()
		child_dir.y = maxf(child_dir.y, 0.22)
		child_dir = child_dir.normalized()
		var child_start: Vector3 = end - axis * radius * 0.15
		_grow(child_start, child_dir, length * _rng.randf_range(0.64, 0.78), taper * _rng.randf_range(0.68, 0.82), depth - 1, builder)


func _add_segment(builder: Dictionary, start: Vector3, end: Vector3, r0: float, r1: float, color: Color, sides: int) -> void:
	var dir: Vector3 = (end - start).normalized()
	var up := Vector3.UP
	if absf(dir.dot(up)) > 0.95:
		up = Vector3.RIGHT
	var right: Vector3 = dir.cross(up).normalized()
	var forward: Vector3 = dir.cross(right).normalized()
	var base: int = int((builder["verts"] as Array).size())

	for i in sides:
		var a: float = TAU * float(i) / float(sides)
		var offset: Vector3 = right * cos(a) + forward * sin(a)
		_push(builder, start + offset * r0, color)
	for i in sides:
		var a: float = TAU * float(i) / float(sides)
		var offset: Vector3 = right * cos(a) + forward * sin(a)
		_push(builder, end + offset * r1, color)
	for i in sides:
		var ni: int = (i + 1) % sides
		var b0: int = base + i
		var b1: int = base + ni
		var t0: int = b0 + sides
		var t1: int = b1 + sides
		_tri(builder, b0, t0, b1)
		_tri(builder, b1, t0, t1)


func _scatter_blossoms(builder: Dictionary) -> void:
	if _tips.is_empty():
		return
	var per_tip: int = maxi(1, blossom_count / _tips.size())
	for tip in _tips:
		for j in per_tip:
			var spread: float = blossom_size * 16.0
			var center: Vector3 = tip + Vector3(
				_rng.randf_range(-spread, spread),
				_rng.randf_range(-spread, spread),
				_rng.randf_range(-spread, spread)
			)
			_add_blossom(builder, center)


func _add_blossom(builder: Dictionary, center: Vector3) -> void:
	var normal := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.4, 1.0), _rng.randf_range(-1.0, 1.0)).normalized()
	var right: Vector3 = normal.cross(Vector3.UP)
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	right = right.normalized()
	var up: Vector3 = normal.cross(right).normalized()
	var tint: float = _rng.randf_range(0.0, 1.0)
	var color := Color(BLOSSOM_COLOR.r - tint * 0.03, BLOSSOM_COLOR.g + tint * 0.08, BLOSSOM_COLOR.b + tint * 0.06)
	var center_color := Color(1.0, 0.94, 0.80)
	var phase: float = _rng.randf_range(0.0, TAU)
	for k in 5:
		var a: float = phase + TAU * float(k) / 5.0
		var radial: Vector3 = (right * cos(a) + up * sin(a)).normalized()
		var petal_up: Vector3 = normal.cross(radial).normalized()
		var petal_center: Vector3 = center + radial * blossom_size * 0.55
		_add_quad(builder, petal_center, radial, petal_up, blossom_size * 0.50, blossom_size * 0.34, color)
	_add_quad(builder, center, right, up, blossom_size * 0.22, blossom_size * 0.22, center_color)


func _add_quad(builder: Dictionary, center: Vector3, right: Vector3, up: Vector3, half_w: float, half_h: float, color: Color) -> void:
	var base: int = int((builder["verts"] as Array).size())
	_push(builder, center - right * half_w - up * half_h, color)
	_push(builder, center + right * half_w - up * half_h, color)
	_push(builder, center + right * half_w + up * half_h, color)
	_push(builder, center - right * half_w + up * half_h, color)
	_tri(builder, base, base + 1, base + 2)
	_tri(builder, base, base + 2, base + 3)


func _trunk_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _blossom_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _commit(builder: Dictionary, mat: Material, resource_name: String) -> void:
	var verts: Array = builder["verts"]
	var colors: Array = builder["colors"]
	var indices: Array = builder["indices"]
	if verts.is_empty():
		return
	var pv := PackedVector3Array()
	for v in verts:
		pv.append(v as Vector3)
	var pc := PackedColorArray()
	for c in colors:
		pc.append(c as Color)
	var pi := PackedInt32Array()
	for i in indices:
		pi.append(i as int)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pv
	arrays[Mesh.ARRAY_COLOR] = pc
	arrays[Mesh.ARRAY_INDEX] = pi
	var mesh := ArrayMesh.new()
	mesh.resource_name = resource_name
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = resource_name
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)

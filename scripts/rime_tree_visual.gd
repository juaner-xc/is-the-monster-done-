extends Node3D
class_name RimeTreeVisual

## 雾凇树：深色主干与粗枝保留骨架，递归细枝上覆盖白色冰晶。

@export var trunk_height: float = 2.9
@export var trunk_radius: float = 0.34
@export var branch_depth: int = 5
@export var frost_amount: float = 1.0
@export var seed: int = 41

const BARK_COLOR := Color(0.11, 0.10, 0.09)
const FROST_COLOR := Color(0.98, 0.99, 1.0)
const FROST_BLUE := Color(0.88, 0.94, 1.0)

var _rng := RandomNumberGenerator.new()
var _bark: Dictionary
var _frost: Dictionary


func _ready() -> void:
	_rng.seed = seed
	_bark = _new_builder()
	_frost = _new_builder()
	_build_trunk()
	_build_crown()
	_commit(_bark, _material("RimeBark", 0.15), "Bark")
	_commit(_frost, _material("RimeFrost", 0.05), "Frost")
	_add_collider()


func _build_trunk() -> void:
	var base := Vector3.ZERO
	var top := Vector3(0.10, trunk_height, -0.04)
	var mid1 := Vector3(0.02, trunk_height * 0.35, 0.01)
	var mid2 := Vector3(0.07, trunk_height * 0.70, -0.02)
	_add_prism(_bark, base, mid1, trunk_radius, 9, BARK_COLOR)
	_add_prism(_bark, mid1, mid2, trunk_radius * 0.82, 9, BARK_COLOR)
	_add_prism(_bark, mid2, top, trunk_radius * 0.62, 9, BARK_COLOR)
	for i in 4:
		var phi: float = TAU * float(i) / 4.0 + 0.3
		var root_end := Vector3(cos(phi) * 0.70, -0.08, sin(phi) * 0.70)
		_add_prism(_bark, Vector3(0.0, 0.14, 0.0), root_end, trunk_radius * 0.28, 6, BARK_COLOR)
	for j in 3:
		var phi: float = TAU * float(j) / 3.0 + 0.55 + _rng.randf_range(-0.15, 0.15)
		var t: float = 0.52 + 0.13 * float(j)
		var origin: Vector3 = base.lerp(top, t)
		var dir := Vector3(cos(phi) * 0.95, 0.42, sin(phi) * 0.95).normalized()
		_grow(origin, dir, _rng.randf_range(1.8, 2.4), trunk_radius * 0.20, branch_depth - 2)


func _build_crown() -> void:
	var origin := Vector3(0.10, trunk_height, -0.04)
	for i in 7:
		var phi: float = TAU * float(i) / 7.0 + _rng.randf_range(-0.18, 0.18)
		var dir := Vector3(cos(phi) * _rng.randf_range(0.95, 1.25), _rng.randf_range(0.28, 0.62), sin(phi) * _rng.randf_range(0.95, 1.25)).normalized()
		var start: Vector3 = origin + Vector3(0.0, _rng.randf_range(-0.24, 0.30), 0.0)
		_grow(start, dir, _rng.randf_range(3.1, 4.2), trunk_radius * _rng.randf_range(0.46, 0.58), branch_depth)


func _grow(start: Vector3, dir: Vector3, length: float, radius: float, depth: int) -> void:
	var bend := Vector3(_rng.randf_range(-0.16, 0.16), _rng.randf_range(-0.06, 0.12), _rng.randf_range(-0.16, 0.16))
	var mid: Vector3 = start + dir * length * 0.52 + bend
	var end: Vector3 = mid + (mid - start).normalized() * length * 0.48
	var mid_dir: Vector3 = (mid - start).normalized()
	var end_dir: Vector3 = (end - mid).normalized()
	_add_prism(_bark, start, mid, radius, 7, BARK_COLOR)
	_add_prism(_bark, mid, end, radius * 0.70, 7, BARK_COLOR)
	_add_frost(start, mid, radius, depth)
	_add_frost(mid, end, radius * 0.70, depth)
	if depth <= 0:
		_add_tip(end, end_dir, radius)
		return
	var children: int = 3 if depth >= 3 else 2
	for c in children:
		var t: float = 0.52 + 0.42 * float(c) / float(maxi(1, children - 1))
		var origin: Vector3 = start.lerp(end, t)
		var side: Vector3 = dir.cross(Vector3.UP)
		if side.length_squared() < 0.01:
			side = Vector3.RIGHT
		side = side.normalized()
		var sign: float = 1.0 if c % 2 == 0 else -1.0
		var next_dir: Vector3 = dir.rotated(side, sign * _rng.randf_range(0.40, 0.90))
		next_dir = next_dir.rotated(Vector3.UP, TAU * float(c) / float(children) + _rng.randf_range(-0.35, 0.35))
		next_dir.y = clampf(next_dir.y, 0.02, 0.55)
		_grow(origin, next_dir.normalized(), length * _rng.randf_range(0.68, 0.84), radius * 0.63, depth - 1)


func _add_frost(a: Vector3, b: Vector3, radius: float, depth: int) -> void:
	if depth > 4:
		return
	var length: float = a.distance_to(b)
	var count: int = int((length * 9.0 + 4.0) * frost_amount)
	var axis: Vector3 = (b - a).normalized()
	for i in count:
		var t: float = _rng.randf_range(0.16, 0.96)
		var p: Vector3 = a.lerp(b, t)
		var normal: Vector3 = _random_perpendicular(axis)
		normal = (normal + Vector3.UP * 0.28).normalized()
		var needle_len: float = _rng.randf_range(0.07, 0.19) * (0.75 + 0.08 * float(6 - depth))
		var start: Vector3 = p + normal * radius * 0.55
		var end: Vector3 = start + normal * needle_len
		_add_prism(_frost, start, end, 0.018, 4, FROST_COLOR if _rng.randf() < 0.88 else FROST_BLUE)


func _add_tip(tip: Vector3, dir: Vector3, radius: float) -> void:
	for k in 10:
		var axis: Vector3 = _random_perpendicular(dir)
		var twig_dir: Vector3 = (dir * 0.45 + axis + Vector3.UP * _rng.randf_range(-0.10, 0.30)).normalized()
		var twig_len: float = _rng.randf_range(0.22, 0.55)
		var twig_end: Vector3 = tip + twig_dir * twig_len
		_add_prism(_bark, tip, twig_end, radius * 0.28, 5, BARK_COLOR)
		for i in 4:
			var t: float = 0.30 + 0.18 * float(i)
			var p: Vector3 = tip.lerp(twig_end, t)
			var n: Vector3 = _random_perpendicular(twig_dir)
			n = (n + Vector3.UP * 0.30).normalized()
			var end: Vector3 = p + n * _rng.randf_range(0.07, 0.16)
			_add_prism(_frost, p, end, 0.014, 4, FROST_COLOR if _rng.randf() < 0.92 else FROST_BLUE)


func _random_perpendicular(axis: Vector3) -> Vector3:
	var candidate: Vector3 = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
	var p: Vector3 = candidate - axis * candidate.dot(axis)
	if p.length_squared() < 0.01:
		p = Vector3.RIGHT - axis * axis.dot(Vector3.RIGHT)
	return p.normalized()


func _add_collider() -> void:
	var body := StaticBody3D.new()
	body.name = "TrunkCollider"
	var shape := CylinderShape3D.new()
	shape.radius = trunk_radius * 1.15
	shape.height = trunk_height
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = trunk_height * 0.5
	body.add_child(cs)
	add_child(body)


func _material(resource_name: String, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = resource_name
	mat.albedo_color = Color(1.0, 1.0, 1.0)
	mat.metallic = metallic
	mat.roughness = 0.72
	mat.vertex_color_use_as_albedo = true
	return mat


func _new_builder() -> Dictionary:
	return {"verts": PackedVector3Array(), "normals": PackedVector3Array(), "colors": PackedColorArray(), "indices": PackedInt32Array()}


func _push(builder: Dictionary, point: Vector3, normal: Vector3, color: Color) -> int:
	var verts: PackedVector3Array = builder["verts"]
	var index: int = verts.size()
	verts.append(point)
	var normals: PackedVector3Array = builder["normals"]
	normals.append(normal)
	var colors: PackedColorArray = builder["colors"]
	colors.append(color)
	return index


func _add_prism(builder: Dictionary, start: Vector3, end: Vector3, radius: float, sides: int, color: Color) -> void:
	var direction: Vector3 = end - start
	if direction.length_squared() < 0.000001:
		return
	direction = direction.normalized()
	var reference: Vector3 = Vector3.UP
	if absf(direction.dot(reference)) > 0.95:
		reference = Vector3.FORWARD
	var u: Vector3 = direction.cross(reference).normalized()
	var v: Vector3 = direction.cross(u).normalized()
	var ring_a: Array[Vector3] = []
	var ring_b: Array[Vector3] = []
	for i in sides:
		var angle: float = TAU * float(i) / float(sides)
		var offset: Vector3 = u * (cos(angle) * radius) + v * (sin(angle) * radius)
		ring_a.append(start + offset)
		ring_b.append(end + offset)
	for i in sides:
		var j: int = (i + 1) % sides
		var mid: float = TAU * (float(i) + 0.5) / float(sides)
		var normal: Vector3 = (u * cos(mid) + v * sin(mid)).normalized()
		var a: int = _push(builder, ring_a[i], normal, color)
		var b: int = _push(builder, ring_a[j], normal, color)
		var c: int = _push(builder, ring_b[j], normal, color)
		var d: int = _push(builder, ring_b[i], normal, color)
		_indices(builder, a, b, c, d)


func _indices(builder: Dictionary, a: int, b: int, c: int, d: int) -> void:
	var indices: PackedInt32Array = builder["indices"]
	indices.append(a)
	indices.append(b)
	indices.append(c)
	indices.append(a)
	indices.append(c)
	indices.append(d)


func _commit(builder: Dictionary, material: Material, name_: String) -> void:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = builder["verts"]
	arrays[Mesh.ARRAY_NORMAL] = builder["normals"]
	arrays[Mesh.ARRAY_COLOR] = builder["colors"]
	arrays[Mesh.ARRAY_INDEX] = builder["indices"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = mesh
	mi.material_override = material
	add_child(mi)

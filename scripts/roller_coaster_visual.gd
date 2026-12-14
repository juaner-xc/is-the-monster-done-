extends Node3D
class_name RollerCoasterVisual

## 独立过山车场景：闭合轨道、两处垂直回环、支架、站台和循环小车。

@export var samples_per_segment: int = 20
@export var cart_speed: float = 13.0

const RAIL_HALF := 0.44
const RAIL_RADIUS := 0.055
const TIE_EVERY := 3
const SUPPORT_EVERY := 9

var _path: Array[Vector3] = []
var _sample_sides: Array[Vector3] = []
var _segment_lengths: Array[float] = []
var _total_length: float = 0.0
var _travel: float = 0.0
var _cart: Node3D = null


func _ready() -> void:
	_build_path()
	_build_track()
	_build_supports()
	_build_station()
	_build_cart()


func _process(delta: float) -> void:
	if _cart == null or _path.size() < 2 or _total_length <= 0.0:
		return
	_travel = fmod(_travel + cart_speed * delta, _total_length)
	var index: int = _index_at_distance(_travel)
	var p: Vector3 = _path[index]
	var prev: Vector3 = _path[(index - 1 + _path.size()) % _path.size()]
	var next: Vector3 = _path[(index + 1) % _path.size()]
	var tangent: Vector3 = (next - prev).normalized()
	_cart.global_position = p + Vector3.UP * 0.55
	if absf(tangent.y) < 0.92:
		_cart.look_at(p + tangent, Vector3.UP)


func _build_path() -> void:
	var control := [
		Vector3(0.0, 1.25, 26.0),
		Vector3(14.0, 1.40, 24.0),
		Vector3(26.0, 2.00, 18.0),
		Vector3(31.0, 1.30, 14.0),
		Vector3(34.0, 6.00, 12.0),
		Vector3(31.0, 11.50, 10.0),
		Vector3(26.0, 10.50, 11.0),
		Vector3(23.0, 5.00, 13.0),
		Vector3(27.0, 1.40, 14.0),
		Vector3(33.0, 3.00, 4.0),
		Vector3(36.0, 12.00, -8.0),
		Vector3(34.0, 22.00, -20.0),
		Vector3(26.0, 18.00, -30.0),
		Vector3(18.0, 1.00, -38.0),
		Vector3(22.0, 7.00, -41.0),
		Vector3(18.0, 14.00, -42.0),
		Vector3(11.0, 12.00, -42.0),
		Vector3(8.0, 5.00, -42.0),
		Vector3(13.0, 1.00, -41.0),
		Vector3(2.0, 4.00, -34.0),
		Vector3(-5.0, 9.00, -30.0),
		Vector3(-10.0, 6.00, -24.0),
		Vector3(-6.0, 2.00, -20.0),
		Vector3(2.0, 5.00, -18.0),
		Vector3(8.0, 8.00, -22.0),
		Vector3(4.0, 3.00, -28.0),
		Vector3(-10.0, 1.20, -34.0),
		Vector3(-14.0, 7.00, -36.0),
		Vector3(-20.0, 13.00, -37.0),
		Vector3(-26.0, 10.00, -35.0),
		Vector3(-28.0, 4.00, -32.0),
		Vector3(-24.0, 1.20, -30.0),
		Vector3(-34.0, 7.00, -18.0),
		Vector3(-36.0, 12.00, -6.0),
		Vector3(-30.0, 6.00, 8.0),
		Vector3(-27.0, 1.30, 18.0),
		Vector3(-30.0, 7.00, 20.0),
		Vector3(-26.0, 12.00, 22.0),
		Vector3(-20.0, 10.00, 21.0),
		Vector3(-18.0, 4.00, 18.0),
		Vector3(-22.0, 1.20, 16.0),
		Vector3(-12.0, 2.00, 24.0),
		Vector3(-6.0, 1.20, 26.0),
		Vector3(-9.0, 5.00, 28.0),
		Vector3(-5.0, 9.00, 29.0),
		Vector3(0.0, 7.00, 28.0),
		Vector3(3.0, 3.00, 26.0),
	]
	var count: int = control.size()
	for i in count:
		var p0: Vector3 = control[(i - 1 + count) % count]
		var p1: Vector3 = control[i]
		var p2: Vector3 = control[(i + 1) % count]
		var p3: Vector3 = control[(i + 2) % count]
		for s in samples_per_segment:
			var t: float = float(s) / float(samples_per_segment)
			_path.append(_catmull_rom(p0, p1, p2, p3, t))
	_segment_lengths.clear()
	_total_length = 0.0
	for i in _path.size():
		var a: Vector3 = _path[i]
		var b: Vector3 = _path[(i + 1) % _path.size()]
		var len: float = a.distance_to(b)
		_segment_lengths.append(len)
		_total_length += len
	for i in _path.size():
		var tangent: Vector3 = (_path[(i + 1) % _path.size()] - _path[(i - 1 + _path.size()) % _path.size()]).normalized()
		var side: Vector3 = tangent.cross(Vector3.UP)
		if side.length_squared() < 0.01:
			side = tangent.cross(Vector3.FORWARD)
		_sample_sides.append(side.normalized())


func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


func _build_track() -> void:
	var rails := _new_builder()
	var ties := _new_builder()
	var rail_color := Color(0.62, 0.45, 0.28)
	var tie_color := Color(0.38, 0.25, 0.16)
	for i in _path.size():
		var next: int = (i + 1) % _path.size()
		var a: Vector3 = _path[i]
		var b: Vector3 = _path[next]
		var side: Vector3 = _sample_sides[i]
		_add_prism(rails, a - side * RAIL_HALF, b - side * RAIL_HALF, RAIL_RADIUS, 6, rail_color)
		_add_prism(rails, a + side * RAIL_HALF, b + side * RAIL_HALF, RAIL_RADIUS, 6, rail_color)
		if i % TIE_EVERY == 0:
			_add_prism(ties, a - side * (RAIL_HALF + 0.14), a + side * (RAIL_HALF + 0.14), 0.07, 4, tie_color)
	_commit(rails, _material("Rails", Color(1.0, 1.0, 1.0), 0.65), "Rails")
	_commit(ties, _material("Ties", Color(1.0, 1.0, 1.0), 0.25), "Ties")


func _build_supports() -> void:
	var supports := _new_builder()
	var white := Color(0.82, 0.86, 0.88)
	for i in range(0, _path.size(), SUPPORT_EVERY):
		var p: Vector3 = _path[i]
		var foot := Vector3(p.x, 0.0, p.z)
		_add_prism(supports, foot, p - Vector3.UP * 0.18, 0.16, 6, white)
		_add_box(supports, foot + Vector3.UP * 0.10, Vector3(1.25, 0.20, 1.25), Color(0.66, 0.70, 0.73))
		var ahead: int = (i + SUPPORT_EVERY / 2) % _path.size()
		var q: Vector3 = _path[ahead]
		if q.y > 2.0:
			_add_prism(supports, foot + Vector3.UP * 0.25, q - Vector3.UP * 0.18, 0.07, 4, Color(0.72, 0.76, 0.79))
	_commit(supports, _material("Supports", Color(1.0, 1.0, 1.0), 0.3), "Supports")


func _build_station() -> void:
	var station := _new_builder()
	_add_box(station, Vector3(0.0, 0.22, 24.8), Vector3(8.0, 0.44, 4.0), Color(0.70, 0.74, 0.77))
	for x in [-3.4, 3.4]:
		for z in [23.4, 26.2]:
			_add_prism(station, Vector3(x, 0.44, z), Vector3(x, 3.4, z), 0.10, 6, Color(0.78, 0.82, 0.84))
	_add_box(station, Vector3(0.0, 3.5, 24.8), Vector3(7.8, 0.22, 3.8), Color(0.84, 0.87, 0.89))
	_add_box(station, Vector3(0.0, 0.62, 26.5), Vector3(6.5, 0.34, 0.18), Color(0.50, 0.54, 0.57))
	_commit(station, _material("Station", Color(1.0, 1.0, 1.0), 0.2), "Station")


func _build_cart() -> void:
	_cart = Node3D.new()
	_cart.name = "CoasterCart"
	add_child(_cart)
	var body := _new_builder()
	_add_box(body, Vector3(0.0, 0.55, 0.0), Vector3(0.95, 0.55, 1.35), Color(0.78, 0.18, 0.14))
	_add_box(body, Vector3(0.0, 0.88, -0.12), Vector3(0.86, 0.28, 0.70), Color(0.92, 0.35, 0.20))
	for x in [-0.52, 0.52]:
		for z in [-0.45, 0.45]:
			_add_prism(body, Vector3(x - 0.08, 0.22, z), Vector3(x + 0.08, 0.22, z), 0.18, 8, Color(0.14, 0.15, 0.16))
	_commit_to(body, _cart, _material("Cart", Color(1.0, 1.0, 1.0), 0.4), "CartBody")


func _index_at_distance(distance: float) -> int:
	var acc: float = 0.0
	for i in _segment_lengths.size():
		acc += _segment_lengths[i]
		if distance <= acc:
			return i
	return maxi(0, _segment_lengths.size() - 1)


func _material(resource_name: String, color: Color, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = resource_name
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = 0.62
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


func _add_box(builder: Dictionary, center: Vector3, size: Vector3, color: Color) -> void:
	var h: Vector3 = size * 0.5
	var p: Array[Vector3] = [
		center + Vector3(-h.x, -h.y, -h.z), center + Vector3(h.x, -h.y, -h.z),
		center + Vector3(h.x, -h.y, h.z), center + Vector3(-h.x, -h.y, h.z),
		center + Vector3(-h.x, h.y, -h.z), center + Vector3(h.x, h.y, -h.z),
		center + Vector3(h.x, h.y, h.z), center + Vector3(-h.x, h.y, h.z),
	]
	var faces := [[0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]
	for face in faces:
		var i0: int = face[0]
		var i1: int = face[1]
		var i2: int = face[2]
		var i3: int = face[3]
		var normal: Vector3 = (p[i1] - p[i0]).cross(p[i2] - p[i0]).normalized()
		var a: int = _push(builder, p[i0], normal, color)
		var b: int = _push(builder, p[i1], normal, color)
		var c: int = _push(builder, p[i2], normal, color)
		var d: int = _push(builder, p[i3], normal, color)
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
	_commit_to(builder, self, material, name_)


func _commit_to(builder: Dictionary, parent: Node, material: Material, name_: String) -> void:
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
	parent.add_child(mi)

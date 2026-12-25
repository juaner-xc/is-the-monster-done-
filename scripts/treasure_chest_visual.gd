extends Node3D
class_name TreasureChestVisual

## 参考图宝箱模型：木箱、金边铆钉、王冠、金币与金色法杖。

const WOOD := Color(0.44, 0.25, 0.10)
const WOOD_DARK := Color(0.19, 0.10, 0.045)
const GOLD := Color(1.0, 0.70, 0.14)
const GOLD_LIGHT := Color(1.0, 0.88, 0.32)
const PEARL := Color(0.93, 0.96, 1.0)
const LID_RADIUS := 1.15
const LID_Y := 1.72

var _wood: Dictionary
var _wood_dark: Dictionary
var _gold: Dictionary
var _glow: Dictionary
var _mat_wood: StandardMaterial3D
var _mat_wood_dark: StandardMaterial3D
var _mat_gold: StandardMaterial3D
var _mat_gold_solid: StandardMaterial3D
var _mat_pearl: StandardMaterial3D
var _mat_glow: StandardMaterial3D


func _ready() -> void:
	_wood = _new_builder()
	_wood_dark = _new_builder()
	_gold = _new_builder()
	_glow = _new_builder()
	_mat_wood = _builder_mat("ChestWood", 0.04, 0.72)
	_mat_wood_dark = _builder_mat("ChestWoodDark", 0.02, 0.82)
	_mat_gold = _builder_mat("ChestGold", 0.60, 0.30, GOLD_LIGHT, 0.35)
	_mat_gold_solid = _solid_mat("ChestGoldSolid", GOLD, 0.60, 0.30, GOLD_LIGHT, 0.35)
	_mat_glow = _builder_mat("ChestSparkle", 0.0, 0.4, Color(0.65, 0.85, 1.0), 1.4)
	_mat_pearl = _solid_mat("ChestPearl", PEARL, 0.05, 0.35, Color(0.55, 0.68, 0.9), 0.2)
	_build_body()
	_build_bands()
	_build_latch_and_emblem()
	_build_staff()
	_build_coins()
	_build_sparkles()
	_commit(_wood, _mat_wood, "WoodBody")
	_commit(_wood_dark, _mat_wood_dark, "WoodSeams")
	_commit(_gold, _mat_gold, "GoldTrim")
	_commit(_glow, _mat_glow, "Sparkles")
	# Build the existing lid decorations independently so the original model can hinge.
	_wood = _new_builder()
	_wood_dark = _new_builder()
	_gold = _new_builder()
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, LID_Y, -1.12)
	add_child(lid)
	var first := get_child_count()
	_build_lid()
	_build_lid_bands()
	_build_lid_emblem()
	_build_crown()
	_commit(_wood, _mat_wood, "LidWood")
	_commit(_wood_dark, _mat_wood_dark, "LidSeams")
	_commit(_gold, _mat_gold, "LidGold")
	var moving := get_children().slice(first)
	for child in moving:
		child.reparent(lid, true)
	_add_collider()


func _build_body() -> void:
	_add_box(_wood, Vector3(0.0, 0.88, 0.0), Vector3(3.6, 1.55, 2.2), WOOD)
	for y in [0.48, 0.88, 1.28]:
		_add_box(_wood_dark, Vector3(0.0, y, 1.111), Vector3(3.5, 0.035, 0.025), WOOD_DARK)
		_add_box(_wood_dark, Vector3(0.0, y, -1.111), Vector3(3.5, 0.035, 0.025), WOOD_DARK)
	for x in [-1.25, -0.42, 0.42, 1.25]:
		_add_box(_wood_dark, Vector3(x, 0.88, 1.112), Vector3(0.035, 1.46, 0.025), WOOD_DARK)
		_add_box(_wood_dark, Vector3(x, 0.88, -1.112), Vector3(0.035, 1.46, 0.025), WOOD_DARK)
	for z in [-0.7, 0.0, 0.7]:
		_add_box(_wood_dark, Vector3(1.811, 0.88, z), Vector3(0.025, 1.46, 0.035), WOOD_DARK)
		_add_box(_wood_dark, Vector3(-1.811, 0.88, z), Vector3(0.025, 1.46, 0.035), WOOD_DARK)
	for x in [-1.65, 1.65]:
		for z in [-0.95, 0.95]:
			_add_box(_wood_dark, Vector3(x, 0.12, z), Vector3(0.20, 0.28, 0.20), WOOD_DARK)


func _build_lid() -> void:
	var segments: int = 18
	for i in segments:
		var a0: float = PI * float(i) / float(segments)
		var a1: float = PI * float(i + 1) / float(segments)
		var p0 := Vector3(-1.92, LID_Y + sin(a0) * LID_RADIUS, cos(a0) * 1.12)
		var p1 := Vector3(-1.92, LID_Y + sin(a1) * LID_RADIUS, cos(a1) * 1.12)
		var p2 := Vector3(1.92, LID_Y + sin(a1) * LID_RADIUS, cos(a1) * 1.12)
		var p3 := Vector3(1.92, LID_Y + sin(a0) * LID_RADIUS, cos(a0) * 1.12)
		var mid: float = (a0 + a1) * 0.5
		var normal := Vector3(0.0, sin(mid), cos(mid)).normalized()
		_quad(_wood, p0, p1, p2, p3, normal, WOOD)
		for x in [-1.92, 1.92]:
			var center := Vector3(x, LID_Y, 0.0)
			_triangle(_wood, center, Vector3(x, p1.y, p1.z), Vector3(x, p0.y, p0.z), Vector3(signf(x), 0.0, 0.0), WOOD)
	for angle in [PI * 0.22, PI * 0.40, PI * 0.58, PI * 0.78]:
		var y: float = LID_Y + sin(angle) * (LID_RADIUS + 0.012)
		var z: float = cos(angle) * 1.13
		_add_prism(_wood_dark, Vector3(-1.9, y, z), Vector3(1.9, y, z), 0.022, 4, WOOD_DARK)


func _build_bands() -> void:
	_add_box(_gold, Vector3(0.0, 0.16, 0.0), Vector3(3.78, 0.20, 2.38), GOLD)
	_add_box(_gold, Vector3(0.0, 1.62, 1.13), Vector3(3.78, 0.14, 0.09), GOLD)
	_add_box(_gold, Vector3(0.0, 1.62, -1.13), Vector3(3.78, 0.14, 0.09), GOLD)
	for x in [-1.18, 1.18]:
		_add_box(_gold, Vector3(x, 0.92, 1.135), Vector3(0.34, 1.48, 0.09), GOLD)
		_add_box(_gold, Vector3(x, 0.92, -1.135), Vector3(0.34, 1.48, 0.09), GOLD)
	for x in [-1.62, 1.62]:
		for y in [0.55, 1.18]:
			_add_sphere(Vector3(x, y, 1.20), 0.13, _mat_pearl, "PearlStud")


func _build_lid_bands() -> void:
	for x in [-1.18, 1.18]:
		for i in 12:
			var a0: float = PI * float(i) / 12.0
			var a1: float = PI * float(i + 1) / 12.0
			var p0 := Vector3(x, LID_Y + sin(a0) * (LID_RADIUS + 0.05), cos(a0) * 1.17)
			var p1 := Vector3(x, LID_Y + sin(a1) * (LID_RADIUS + 0.05), cos(a1) * 1.17)
			_add_prism(_gold, p0, p1, 0.13, 4, GOLD)
		for angle in [PI * 0.22, PI * 0.50, PI * 0.78]:
			var stud := Vector3(x, LID_Y + sin(angle) * (LID_RADIUS + 0.15), cos(angle) * 1.27)
			_add_sphere(stud, 0.15, _mat_pearl, "PearlStud")


func _build_latch_and_emblem() -> void:
	_add_box(_gold, Vector3(0.0, 1.34, 1.20), Vector3(0.76, 0.66, 0.10), GOLD_LIGHT)
	_add_box(_wood_dark, Vector3(0.0, 1.42, 1.27), Vector3(0.13, 0.27, 0.035), WOOD_DARK)
	_add_sphere(Vector3(0.0, 1.63, 1.27), 0.075, _mat_gold_solid, "LatchKnob")


func _build_lid_emblem() -> void:
	_add_prism(_gold, Vector3(0.0, 2.02, 1.18), Vector3(0.0, 2.72, 1.18), 0.045, 6, GOLD_LIGHT)
	_add_prism(_gold, Vector3(-0.31, 2.46, 1.18), Vector3(0.31, 2.46, 1.18), 0.04, 6, GOLD_LIGHT)
	_add_prism(_gold, Vector3(-0.24, 2.28, 1.18), Vector3(0.0, 2.16, 1.18), 0.035, 6, GOLD_LIGHT)
	_add_prism(_gold, Vector3(0.0, 2.16, 1.18), Vector3(0.24, 2.28, 1.18), 0.035, 6, GOLD_LIGHT)
	_add_ring_xy(Vector3(0.0, 2.62, 1.18), 0.21, _gold, GOLD_LIGHT)


func _build_crown() -> void:
	_add_cylinder(Vector3(0.0, 2.98, 0.0), 0.54, 0.16, _mat_gold_solid, "CrownBand")
	var radius: float = 0.40
	for i in 5:
		var angle: float = TAU * float(i) / 5.0 - PI * 0.5
		var p := Vector3(cos(angle) * radius, 3.28, sin(angle) * radius)
		_add_cone(p, 0.14, 0.48, _mat_gold_solid, "CrownSpike")
		_add_sphere(p + Vector3.UP * 0.27, 0.075, _mat_gold_solid, "CrownTip")
	_add_ring_xz(Vector3(0.0, 3.08, 0.0), 0.55, _gold, GOLD_LIGHT)


func _build_staff() -> void:
	var x: float = -3.05
	var z: float = 0.35
	_add_prism(_gold, Vector3(x, 0.18, z), Vector3(x, 4.85, z), 0.095, 8, GOLD)
	_add_ring_xy(Vector3(x, 5.05, z), 0.58, _gold, GOLD_LIGHT)
	_add_prism(_gold, Vector3(x, 3.55, z), Vector3(x - 0.86, 4.06, z), 0.075, 6, GOLD)
	_add_prism(_gold, Vector3(x - 0.86, 4.06, z), Vector3(x - 1.02, 3.78, z), 0.06, 6, GOLD)
	_add_prism(_gold, Vector3(x, 3.25, z), Vector3(x + 0.78, 3.62, z), 0.075, 6, GOLD)
	_add_prism(_gold, Vector3(x + 0.78, 3.62, z), Vector3(x + 1.02, 3.40, z), 0.06, 6, GOLD)
	_add_prism(_gold, Vector3(x, 1.05, z), Vector3(x - 0.62, 1.52, z), 0.06, 6, GOLD)
	_add_prism(_gold, Vector3(x, 0.72, z), Vector3(x + 0.52, 1.10, z), 0.06, 6, GOLD)
	_add_sphere(Vector3(x, 4.85, z), 0.13, _mat_gold_solid, "StaffFinial")


func _build_coins() -> void:
	var spots := [
		Vector3(-3.25, 0.06, 1.55), Vector3(-2.85, 0.06, 1.72),
		Vector3(-3.45, 0.06, 1.30), Vector3(2.75, 0.06, 1.55),
	]
	for i in spots.size():
		var count: int = 2 + i % 3
		for j in count:
			_add_cylinder(spots[i] + Vector3.UP * (0.045 * float(j)), 0.30, 0.075, _mat_gold_solid, "Coin")


func _build_sparkles() -> void:
	var points := [
		Vector3(2.55, 3.35, 0.55), Vector3(2.95, 3.72, -0.10),
		Vector3(-2.55, 4.05, 0.60), Vector3(1.85, 3.95, -0.55),
		Vector3(2.20, 2.85, -0.65),
	]
	for p in points:
		_add_prism(_glow, p + Vector3(-0.12, 0.0, 0.0), p + Vector3(0.12, 0.0, 0.0), 0.018, 4, Color.WHITE)
		_add_prism(_glow, p + Vector3(0.0, -0.16, 0.0), p + Vector3(0.0, 0.16, 0.0), 0.018, 4, Color.WHITE)


func _add_collider() -> void:
	var body := StaticBody3D.new()
	body.name = "ChestCollider"
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.4, 3.2, 2.7)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(-0.3, 1.6, 0.0)
	body.add_child(cs)
	add_child(body)


func _builder_mat(resource_name: String, metallic: float, roughness: float, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = resource_name
	mat.albedo_color = Color.WHITE
	mat.metallic = metallic
	mat.roughness = roughness
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	return mat


func _solid_mat(resource_name: String, color: Color, metallic: float, roughness: float, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = resource_name
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	return mat


func _add_mesh(mesh: Mesh, material: Material, position: Vector3, name_: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = mesh
	mi.material_override = material
	mi.position = position
	add_child(mi)
	return mi


func _add_sphere(position: Vector3, radius: float, material: Material, name_: String) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	return _add_mesh(mesh, material, position, name_)


func _add_cylinder(position: Vector3, radius: float, height: float, material: Material, name_: String) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	return _add_mesh(mesh, material, position, name_)


func _add_cone(position: Vector3, radius: float, height: float, material: Material, name_: String) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	return _add_mesh(mesh, material, position, name_)


func _add_ring_xy(center: Vector3, radius: float, builder: Dictionary, color: Color) -> void:
	for i in 14:
		var a0: float = TAU * float(i) / 14.0
		var a1: float = TAU * float(i + 1) / 14.0
		var p0: Vector3 = center + Vector3(cos(a0) * radius, sin(a0) * radius, 0.0)
		var p1: Vector3 = center + Vector3(cos(a1) * radius, sin(a1) * radius, 0.0)
		_add_prism(builder, p0, p1, 0.055, 6, color)


func _add_ring_xz(center: Vector3, radius: float, builder: Dictionary, color: Color) -> void:
	for i in 16:
		var a0: float = TAU * float(i) / 16.0
		var a1: float = TAU * float(i + 1) / 16.0
		var p0: Vector3 = center + Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1: Vector3 = center + Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		_add_prism(builder, p0, p1, 0.055, 6, color)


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


func _quad(builder: Dictionary, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, color: Color) -> void:
	var i0: int = _push(builder, a, normal, color)
	var i1: int = _push(builder, b, normal, color)
	var i2: int = _push(builder, c, normal, color)
	var i3: int = _push(builder, d, normal, color)
	_indices(builder, i0, i1, i2, i3)


func _triangle(builder: Dictionary, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
	var i0: int = _push(builder, a, normal, color)
	var i1: int = _push(builder, b, normal, color)
	var i2: int = _push(builder, c, normal, color)
	var indices: PackedInt32Array = builder["indices"]
	indices.append(i0)
	indices.append(i1)
	indices.append(i2)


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
		_quad(builder, p[i0], p[i1], p[i2], p[i3], normal, color)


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
		_quad(builder, ring_a[i], ring_a[j], ring_b[j], ring_b[i], normal, color)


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

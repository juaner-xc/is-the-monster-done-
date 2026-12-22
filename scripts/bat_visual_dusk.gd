extends BatVisual
class_name BatDuskVisual

## 低多边形紫灰蝙蝠： inherits BatVisual 的挥翅驱动，只替换身体与翅膀造型。
## 挂在 assets/models/bat/bat_model_dusk.tscn 上即可使用。

const DUSK_BODY := Color(0.17, 0.16, 0.24)
const DUSK_WING := Color(0.21, 0.20, 0.29)
const DUSK_RIB := Color(0.12, 0.115, 0.17)
const DUSK_EAR_INNER := Color(0.29, 0.27, 0.37)
const DUSK_EYE := Color(0.78, 0.76, 0.84)


func _make_dusk_material(albedo: Color, two_sided := false) -> StandardMaterial3D:
	return _make_material(albedo, 0.92, Color.BLACK, 0.0, two_sided)


func _build_body() -> void:
	var body_mat := _make_dusk_material(DUSK_BODY)
	var inner_mat := _make_dusk_material(DUSK_EAR_INNER)
	var eye_mat := _make_dusk_material(DUSK_EYE)

	# 低面数、略拉长的躯干
	var sphere := SphereMesh.new()
	sphere.radius = 0.36
	sphere.height = 0.54
	sphere.radial_segments = 7
	sphere.rings = 5
	var body := _add_mesh(sphere, body_mat, model_root)
	body.rotation.x = 0.16
	body.scale = Vector3(1.0, 1.0, 1.25)

	# 尖短吻部
	var snout := CylinderMesh.new()
	snout.top_radius = 0.0
	snout.bottom_radius = 0.09
	snout.height = 0.24
	snout.radial_segments = 5
	snout.rings = 1
	_add_mesh(snout, body_mat, model_root, Vector3(0.0, 0.06, 0.42), Vector3(PI * 0.5, 0, 0))

	# 高而尖的耳朵，带一层深色内耳
	var ear := CylinderMesh.new()
	ear.top_radius = 0.0
	ear.bottom_radius = 0.085
	ear.height = 0.42
	ear.radial_segments = 5
	ear.rings = 1
	var ear_inner := CylinderMesh.new()
	ear_inner.top_radius = 0.0
	ear_inner.bottom_radius = 0.042
	ear_inner.height = 0.27
	ear_inner.radial_segments = 5
	ear_inner.rings = 1
	for side in [-1.0, 1.0]:
		var tilt: float = -side * 0.34
		_add_mesh(ear, body_mat, model_root, Vector3(side * 0.16, 0.40, 0.04), Vector3(0, 0, tilt))
		_add_mesh(ear_inner, inner_mat, model_root, Vector3(side * 0.16, 0.42, 0.075), Vector3(0, 0, tilt))

	# 不抢眼的小眼睛
	var eye := SphereMesh.new()
	eye.radius = 0.032
	eye.height = 0.064
	eye.radial_segments = 6
	eye.rings = 3
	for side in [-1.0, 1.0]:
		_add_mesh(eye, eye_mat, model_root, Vector3(side * 0.105, 0.13, 0.40))


func _build_wings() -> void:
	var membrane_mat := _make_dusk_material(DUSK_WING, true)
	var rib_mat := _make_dusk_material(DUSK_RIB)
	var pts: Array[Vector2] = [
		Vector2(-0.16, 0.09),  # 0 翼根上缘（伸入身体下方）
		Vector2(0.40, 0.24),   # 1 腕部折点
		Vector2(0.94, 0.31),   # 2 肘部折点
		Vector2(1.58, 0.04),   # 3 翼尖
		Vector2(1.30, -0.16),  # 4 凹口
		Vector2(1.08, -0.37),  # 5 第一大扇贝底
		Vector2(0.86, -0.13),  # 6 凹口
		Vector2(0.62, -0.35),  # 7 第二大扇贝底
		Vector2(0.40, -0.11),  # 8 凹口
		Vector2(-0.14, -0.16), # 9 翼根后缘（伸入身体下方）
	]
	var rib_segments: Array = [[0, 1], [1, 2], [2, 3], [1, 8], [2, 7], [2, 5]]

	for side in [-1.0, 1.0]:
		var pivot: Node3D = wing_left if side < 0.0 else wing_right
		_add_mesh(_make_wing_mesh(side, pts), membrane_mat, pivot)
		for seg in rib_segments:
			_add_rib(pivot, side, pts[seg[0]], pts[seg[1]], rib_mat)


func _make_wing_mesh(side: float, pts: Array[Vector2]) -> ArrayMesh:
	var poly := PackedVector2Array(pts)
	var area := 0.0
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		area += a.x * b.y - b.x * a.y
	if area < 0.0:
		poly.reverse()

	# 轻微起伏，让平面三角面在低面数下产生折面感
	var vertices := PackedVector3Array()
	for i in poly.size():
		var p: Vector2 = poly[i]
		vertices.append(Vector3(side * p.x, p.y, 0.012 * sin(float(i) * 2.4)))

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(poly)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_rib(parent: Node3D, side: float, a: Vector2, b: Vector2, mat: Material) -> void:
	var start := Vector3(side * a.x, a.y, 0.020)
	var end := Vector3(side * b.x, b.y, 0.020)
	var dir := end - start
	var length := dir.length()
	if length < 0.001:
		return
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.018
	cyl.bottom_radius = 0.018
	cyl.height = length
	cyl.radial_segments = 4
	cyl.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = (start + end) * 0.5
	mi.quaternion = Quaternion(Vector3.UP, dir.normalized())
	parent.add_child(mi)

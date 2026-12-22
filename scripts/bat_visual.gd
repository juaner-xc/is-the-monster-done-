extends Node3D
class_name BatVisual

## 可复用卡通蝙蝠模型：黑色圆身 + 紫色内耳 + 橙色眼睛 + 两片带指骨的膜翼。
## 挂在 assets/models/bat/bat_model.tscn 上即可使用；翅膀由 WingPivotL/R 驱动挥动。

@export var flap_speed: float = 7.0          ## 挥翅角速度
@export var flap_amplitude: float = 0.62     ## 挥翅幅度（弧度）
@export var auto_flap: bool = true           ## 是否自动挥翅
@export var idle_bob: float = 0.035          ## 身体轻微上下浮动
@export var model_scale: float = 1.0         ## 整体缩放
@export var wing_scale: float = 1.0          ## 翅膀缩放

const BODY_COLOR := Color(0.075, 0.08, 0.095)
const MEMBRANE_COLOR := Color(0.055, 0.06, 0.075)
const RIB_COLOR := Color(0.115, 0.12, 0.14)
const EAR_INNER_COLOR := Color(0.36, 0.19, 0.58)
const EYE_COLOR := Color(1.0, 0.56, 0.12)
const EYE_GLOW_COLOR := Color(1.0, 0.38, 0.05)
const HIGHLIGHT_COLOR := Color(1.0, 0.93, 0.78)

@onready var model_root: Node3D = $ModelRoot
@onready var wing_left: Node3D = $ModelRoot/WingPivotL
@onready var wing_right: Node3D = $ModelRoot/WingPivotR

var _time := 0.0
var _flapping := true


func _ready() -> void:
	model_root.scale = Vector3.ONE * model_scale
	wing_left.scale = Vector3(wing_scale, wing_scale, 1.0)
	wing_right.scale = Vector3(wing_scale, wing_scale, 1.0)
	_build_body()
	_build_wings()
	set_flapping(auto_flap)


func _process(delta: float) -> void:
	if not _flapping:
		return
	_time += delta * flap_speed
	var flap := sin(_time) * flap_amplitude
	# 左右镜像：sin 为正时两翼同时上扬
	wing_left.rotation.z = -flap
	wing_right.rotation.z = flap
	# 轻微前后摆，避免像纸片一样平动
	wing_left.rotation.y = -0.04 - flap * 0.12
	wing_right.rotation.y = 0.04 + flap * 0.12
	model_root.position.y = sin(_time * 0.5) * idle_bob


func set_flapping(active: bool) -> void:
	_flapping = active
	if not active:
		wing_left.rotation = Vector3.ZERO
		wing_right.rotation = Vector3.ZERO
		model_root.position.y = 0.0


func set_flap_speed(speed: float) -> void:
	flap_speed = maxf(speed, 0.0)


func set_flap_amplitude(amplitude: float) -> void:
	flap_amplitude = clampf(amplitude, 0.0, PI * 0.5)


func _make_material(albedo: Color, roughness: float, emission := Color.BLACK, emission_energy := 0.0, two_sided := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = roughness
	if emission != Color.BLACK:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	if two_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _add_mesh(mesh: Mesh, mat: Material, parent: Node3D, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _build_body() -> void:
	var body_mat := _make_material(BODY_COLOR, 0.6)
	var sphere := SphereMesh.new()
	sphere.radius = 0.40
	sphere.height = 0.52
	sphere.radial_segments = 24
	sphere.rings = 14
	_add_mesh(sphere, body_mat, model_root)

	# 耳朵：外壳 + 靠前的紫色内耳
	var ear_mesh := CylinderMesh.new()
	ear_mesh.top_radius = 0.0
	ear_mesh.bottom_radius = 0.115
	ear_mesh.height = 0.34
	ear_mesh.radial_segments = 12
	ear_mesh.rings = 1
	var inner_mesh := CylinderMesh.new()
	inner_mesh.top_radius = 0.0
	inner_mesh.bottom_radius = 0.062
	inner_mesh.height = 0.22
	inner_mesh.radial_segments = 10
	inner_mesh.rings = 1
	var inner_mat := _make_material(EAR_INNER_COLOR, 0.72)
	for side in [-1.0, 1.0]:
		var tilt: float = -side * 0.26
		_add_mesh(ear_mesh, body_mat, model_root, Vector3(side * 0.21, 0.39, 0.0), Vector3(0, 0, tilt))
		_add_mesh(inner_mesh, inner_mat, model_root, Vector3(side * 0.21, 0.405, 0.045), Vector3(0, 0, tilt))

	# 橙色眼睛 + 高光
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.095
	eye_mesh.height = 0.19
	eye_mesh.radial_segments = 16
	eye_mesh.rings = 8
	var eye_mat := _make_material(EYE_COLOR, 0.35, EYE_GLOW_COLOR, 0.45)
	var hi_mesh := SphereMesh.new()
	hi_mesh.radius = 0.026
	hi_mesh.height = 0.052
	hi_mesh.radial_segments = 10
	hi_mesh.rings = 5
	var hi_mat := _make_material(HIGHLIGHT_COLOR, 0.2)
	for side in [-1.0, 1.0]:
		_add_mesh(eye_mesh, eye_mat, model_root, Vector3(side * 0.155, 0.07, 0.365))
		_add_mesh(hi_mesh, hi_mat, model_root, Vector3(side * 0.155 - 0.022, 0.095, 0.44))


func _build_wings() -> void:
	var membrane_mat := _make_material(MEMBRANE_COLOR, 0.72, Color.BLACK, 0.0, true)
	var rib_mat := _make_material(RIB_COLOR, 0.6)
	# 右翼局部坐标（u 向外为正），左侧按 side = -1 镜像
	var pts: Array[Vector2] = [
		Vector2(-0.14, 0.10),  # 0 翼根上缘（伸入身体下方）
		Vector2(0.42, 0.25),   # 1 腕部前缘
		Vector2(0.95, 0.33),   # 2 肘部前缘
		Vector2(1.62, 0.22),   # 3 翼尖
		Vector2(1.40, -0.02),  # 4 凹口
		Vector2(1.22, -0.24),  # 5 第一扇贝底
		Vector2(1.02, -0.05),  # 6 凹口
		Vector2(0.82, -0.30),  # 7 第二扇贝底
		Vector2(0.60, -0.08),  # 8 凹口
		Vector2(0.36, -0.26),  # 9 第三扇贝底
		Vector2(-0.12, -0.08), # 10 翼根后缘（伸入身体下方）
	]
	var rib_segments: Array = [[0, 1], [1, 2], [2, 3], [0, 10], [1, 9], [2, 7], [2, 5]]

	for side in [-1.0, 1.0]:
		var pivot: Node3D = wing_left if side < 0.0 else wing_right
		_add_mesh(_make_wing_mesh(side, pts), membrane_mat, pivot)
		for seg in rib_segments:
			_add_rib(pivot, side, pts[seg[0]], pts[seg[1]], rib_mat)


func _make_wing_mesh(side: float, pts: Array[Vector2]) -> ArrayMesh:
	var poly := PackedVector2Array(pts)
	# 统一逆时针，保证三角化结果稳定
	var area := 0.0
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		area += a.x * b.y - b.x * a.y
	if area < 0.0:
		poly.reverse()

	var vertices := PackedVector3Array()
	for p in poly:
		vertices.append(Vector3(side * p.x, p.y, 0.0))

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(poly)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_rib(parent: Node3D, side: float, a: Vector2, b: Vector2, mat: Material) -> void:
	var start := Vector3(side * a.x, a.y, 0.018)
	var end := Vector3(side * b.x, b.y, 0.018)
	var dir := end - start
	var length := dir.length()
	if length < 0.001:
		return
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.014
	cyl.bottom_radius = 0.014
	cyl.height = length
	cyl.radial_segments = 8
	cyl.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = (start + end) * 0.5
	mi.quaternion = Quaternion(Vector3.UP, dir.normalized())
	parent.add_child(mi)

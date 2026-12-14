extends Node3D
class_name GoldenFlameAura

## 宝箱底部黄色上升特效：细长火焰条 + 地面辉光。

@export var flame_count: int = 30
@export var ring_radius: float = 2.25
@export var flame_height: float = 3.2
@export var rise_speed: float = 0.55

var _flames: Array[MeshInstance3D] = []
var _mats: Array[StandardMaterial3D] = []
var _phases: Array[float] = []
var _speeds: Array[float] = []
var _angles: Array[float] = []
var _radii: Array[float] = []
var _ground_mat: StandardMaterial3D = null
var _time: float = 0.0


func _ready() -> void:
	_build_ground_glow()
	var rng := RandomNumberGenerator.new()
	rng.seed = 771
	for i in flame_count:
		var phase: float = rng.randf()
		var speed: float = rise_speed * rng.randf_range(0.75, 1.35)
		var angle: float = TAU * float(i) / float(maxi(1, flame_count)) + rng.randf_range(-0.12, 0.12)
		var radius: float = ring_radius * rng.randf_range(0.72, 1.08)
		var mat := _flame_material(i, rng)
		var mi := MeshInstance3D.new()
		mi.name = "FlameWisp_%02d" % i
		mi.mesh = _make_ribbon(phase, rng)
		mi.material_override = mat
		mi.rotation.y = -angle
		add_child(mi)
		_flames.append(mi)
		_mats.append(mat)
		_phases.append(phase)
		_speeds.append(speed)
		_angles.append(angle)
		_radii.append(radius)


func _process(delta: float) -> void:
	_time += delta
	for i in _flames.size():
		var t: float = fmod(_time * _speeds[i] + _phases[i], 1.0)
		var fade: float = sin(t * PI)
		var mi: MeshInstance3D = _flames[i]
		var radius: float = _radii[i] - t * 0.35
		var angle: float = _angles[i] + sin(_time * 0.7 + float(i)) * 0.06
		mi.position = Vector3(cos(angle) * radius, 0.03 + t * 0.25, sin(angle) * radius)
		mi.scale = Vector3(0.65 + fade * 0.30, 0.45 + fade * 0.65, 1.0)
		var mat: StandardMaterial3D = _mats[i]
		mat.albedo_color.a = fade * 0.55
		mat.emission_energy_multiplier = 0.25 + fade * 1.15
	if _ground_mat != null:
		_ground_mat.emission_energy_multiplier = 0.30 + sin(_time * 2.0) * 0.08


func _build_ground_glow() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = ring_radius * 0.82
	mesh.bottom_radius = ring_radius * 0.82
	mesh.height = 0.025
	mesh.radial_segments = 28
	var mi := MeshInstance3D.new()
	mi.name = "GroundGlow"
	mi.mesh = mesh
	mi.position.y = 0.015
	_ground_mat = StandardMaterial3D.new()
	_ground_mat.albedo_color = Color(1.0, 0.58, 0.10, 0.14)
	_ground_mat.emission_enabled = true
	_ground_mat.emission = Color(1.0, 0.46, 0.04)
	_ground_mat.emission_energy_multiplier = 0.45
	_ground_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ground_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ground_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ground_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = _ground_mat
	add_child(mi)


func _flame_material(index: int, rng: RandomNumberGenerator) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var warm: bool = index % 5 == 0
	var tint: Color = Color(1.0, 0.84, 0.36) if warm else Color(1.0, 0.58, 0.14)
	mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.0)
	# 顶点色参与着色，火苗根部到尖端才有颜色与透明度的柔和过渡。
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 1.1
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.roughness = 1.0
	return mat


func _make_ribbon(phase: float, rng: RandomNumberGenerator) -> ArrayMesh:
	var segments: int = 10
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var bend_amp: float = rng.randf_range(0.22, 0.58)
	var base_width: float = rng.randf_range(0.10, 0.19)
	var hue_shift: float = rng.randf_range(-0.04, 0.04)
	for i in segments + 1:
		var t: float = float(i) / float(segments)
		var taper: float = 1.0 - pow(t, 0.72)
		var width: float = base_width * taper * rng.randf_range(0.88, 1.12)
		var bend: float = sin(t * PI * 1.25 + phase * TAU) * bend_amp * t
		var y: float = t * flame_height
		var g: float = clampf(lerpf(0.88, 0.40, t) + hue_shift, 0.0, 1.0)
		var b: float = clampf(lerpf(0.34, 0.04, t), 0.0, 1.0)
		var alpha: float = pow(1.0 - t, 1.5)
		vertices.append(Vector3(bend - width, y, 0.0))
		vertices.append(Vector3(bend + width, y, 0.0))
		normals.append(Vector3.FORWARD)
		normals.append(Vector3.FORWARD)
		colors.append(Color(1.0, g, b, alpha))
		colors.append(Color(1.0, g, b, alpha))
	for i in segments:
		var a: int = i * 2
		var b: int = i * 2 + 1
		var c: int = i * 2 + 3
		var d: int = i * 2 + 2
		indices.append(a)
		indices.append(b)
		indices.append(c)
		indices.append(a)
		indices.append(c)
		indices.append(d)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

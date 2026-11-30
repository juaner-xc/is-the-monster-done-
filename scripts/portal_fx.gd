@tool
extends Node3D
## Self-contained blue teleport portal effect: crackling energy ring, electric
## filaments, particle haze/sparks, bright core, horizontal beam and ground pool.
## Instance res://scenes/portal_fx.tscn anywhere; no main-scene changes needed.
## For the glow halo, the project environment should have glow_enabled = true.

const RING_SHADER := "res://shaders/portal_ring.gdshader"
const GLOW_SHADER := "res://shaders/portal_glow.gdshader"
const WATER_SHADER := "res://shaders/portal_water.gdshader"

@export_range(0.4, 4.0, 0.05) var radius: float = 1.08
@export_range(0.2, 6.0, 0.1) var intensity: float = 2.6
@export var core_color: Color = Color(0.80, 0.96, 1.00)
@export var edge_color: Color = Color(0.05, 0.42, 1.00)
@export var auto_animate: bool = true

var _time := 0.0
var _ring_mat: ShaderMaterial
var _glow_mats: Array[ShaderMaterial] = []
var _ring: MeshInstance3D
var _light: OmniLight3D


func _ready() -> void:
	_build()


func _process(delta: float) -> void:
	if not auto_animate:
		return
	_time += delta
	if _ring_mat:
		_ring_mat.set_shader_parameter("u_time", _time)
	for m in _glow_mats:
		m.set_shader_parameter("u_time", _time)
	if Engine.is_editor_hint():
		return  # keep the parent scene clean; only animate in-game
	if _ring:
		_ring.rotate_z(delta * 0.11)
	if _light:
		_light.light_energy = 5.5 + sin(_time * 4.2) * 1.3


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.free()
	_glow_mats.clear()

	_ring_mat = _shader_mat(RING_SHADER, {
		"u_intensity": intensity,
		"u_core_color": core_color,
		"u_edge_color": edge_color,
		"u_ring_radius": 0.36,
	})
	var ring_size := radius / 0.36
	_ring = _quad("EnergyRing", Vector2(ring_size, ring_size),
			_ring_mat, Vector3(0, 0, 0))

	# Opaque animated water disc sealing the ring mouth (circular, fits inside ring).
	var water_mat := _shader_mat(WATER_SHADER, {})
	_quad("WaterSurface", Vector2(radius * 0.92, radius * 0.92),
			water_mat, Vector3(0, 0, -0.08))

	_add_glow("BrightCore", 0, Vector2(radius * 0.42, radius * 0.42),
			Vector3(0, 0, 0.02), 2.2)
	_add_glow("HorizontalBeam", 1, Vector2(radius * 1.7, radius * 0.13),
			Vector3(0, 0, 0.03), 1.5)

	# Soft backlight disk just behind the ring (reads as the portal's glow).
	var pool_mat := _shader_mat(GLOW_SHADER, {
		"u_mode": 2, "u_intensity": intensity, "u_color": edge_color,
	})
	_glow_mats.append(pool_mat)
	var pool := MeshInstance3D.new()
	pool.name = "GroundGlow"
	var plane := PlaneMesh.new()
	plane.size = Vector2(radius * 1.05, radius * 1.05)
	pool.mesh = plane
	pool.material_override = pool_mat
	pool.position = Vector3(0, 0, -0.2)
	add_child(pool)

	_make_particles("MistParticles", 620, 1.5,
			radius * 1.02, radius * 0.82, 0.15, 0.95, 0.022, 0.070,
			[Color(0.16, 0.58, 1.0, 0.0), Color(0.45, 0.88, 1.0, 0.85),
			 Color(0.90, 0.98, 1.0, 0.0)])
	_make_particles("SparkParticles", 180, 0.8,
			radius * 1.06, radius * 1.00, 1.1, 3.6, 0.010, 0.030,
			[Color(0.85, 0.97, 1.0, 1.0), Color(0.30, 0.75, 1.0, 0.9),
			 Color(0.10, 0.40, 1.0, 0.0)])

	_light = OmniLight3D.new()
	_light.name = "PortalLight"
	_light.light_color = Color(0.35, 0.72, 1.0)
	_light.light_energy = 5.5
	_light.omni_range = radius * 4.0
	_light.position = Vector3(0, 0, 0.35)
	add_child(_light)


func _shader_mat(path: String, params: Dictionary) -> ShaderMaterial:
	var sh := load(path) as Shader
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in params.keys():
		m.set_shader_parameter(k, params[k])
	return m


func _quad(node_name: String, size: Vector2, mat: Material,
		pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _add_glow(node_name: String, mode: int, size: Vector2,
		pos: Vector3, power: float) -> void:
	var m := _shader_mat(GLOW_SHADER, {
		"u_mode": mode, "u_intensity": power, "u_color": edge_color,
	})
	_glow_mats.append(m)
	_quad(node_name, size, m, pos)


func _make_particles(node_name: String, amount: int, lifetime: float,
		ring_radius: float, inner_radius: float, vmin: float, vmax: float,
		smin: float, smax: float, ramp: Array) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.amount = amount
	p.lifetime = lifetime
	p.randomness = 0.75
	p.preprocess = lifetime

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = 6  # EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3(0, 0, 1)
	pm.emission_ring_radius = ring_radius
	pm.emission_ring_inner_radius = inner_radius
	pm.emission_ring_height = 0.12
	pm.emission_ring_cone_angle = 90.0
	pm.direction = Vector3(0, 0, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = vmin
	pm.initial_velocity_max = vmax
	pm.gravity = Vector3(0, 0, 0)
	pm.scale_min = smin
	pm.scale_max = smax
	pm.lifetime_randomness = 0.6

	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for i in ramp.size():
		offsets.append(float(i) / float(ramp.size() - 1))
		colors.append(ramp[i])
	g.offsets = offsets
	g.colors = colors
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm

	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 6
	ball.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1, 1)
	ball.material = m
	p.draw_pass_1 = ball
	add_child(p)
	return p

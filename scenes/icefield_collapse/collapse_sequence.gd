extends Node3D
## Visual sequence. The host owns input, cameras, persistence, and scene changes.

signal phase_changed(phase: int)
signal shake_requested(strength: float, duration: float)
signal escape_ready(exit_transform: Transform3D, duration_seconds: float)

enum Phase { ANOMALY, RESONANCE, AVALANCHE, HANDOFF }

const CrystalGeometry = preload("third_party/crystal_geometry.gd")
const IceShader = preload("third_party/ice_crystal.gdshader")
const FrostShader = preload("third_party/frost_ground.gdshader")
const SnowWind = preload("third_party/snow_wind.gd")
const FISSURE := [
	Vector3(-4.5, 0.04, 4), Vector3(-3.8, 0.04, 1), Vector3(-1.8, 0.04, -1),
	Vector3(-2.2, 0.04, -4), Vector3(0.2, 0.04, -6.5), Vector3(-0.7, 0.04, -10),
	Vector3(-2.8, 0.04, -14), Vector3(-2.1, 0.04, -18)
]

@export_range(60.0, 100.0, 1.0) var escape_duration_seconds := 80.0
@export var show_whiteout := true

var wind_level := 0.12
var frost_age := 0.0
var fracture := 0.0
var slide := 0.0
var powder := 0.0
var whiteout := 0.0
var guide := 0.0
var phase := Phase.ANOMALY

var _wind := SnowWind.new()
var _frost: ShaderMaterial
var _frost_patch: MeshInstance3D
var _crack_glow: StandardMaterial3D
var _cracks: Array[MeshInstance3D] = []
var _crystals: Array[MeshInstance3D] = []
var _slabs: Array[MeshInstance3D] = []
var _slab_origins: Array[Vector3] = []
var _clouds: Array[MeshInstance3D] = []
var _powder_material: StandardMaterial3D
var _screen: ColorRect
var _beacon: OmniLight3D
var _active := false

@onready var timeline: AnimationPlayer = $AnimationPlayer
@onready var exit_anchor: Marker3D = $ExitAnchor
@onready var avalanche_origin: Marker3D = $AvalancheOrigin
@onready var snow: CPUParticles3D = $SnowParticles


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 381
	_build_fractures()
	_build_avalanche(rng)
	_build_handoff()
	timeline.animation_finished.connect(_finish)
	reset_sequence()


func start() -> bool:
	if not is_node_ready() or _active:
		return false
	reset_sequence()
	_active = true
	timeline.play(&"collapse")
	timeline.advance(0.0)
	_enter_phase(Phase.ANOMALY)
	return true


func reset_sequence() -> void:
	timeline.stop()
	_active = false
	phase = Phase.ANOMALY
	wind_level = 0.12
	frost_age = 0.0
	fracture = 0.0
	slide = 0.0
	powder = 0.0
	whiteout = 0.0
	guide = 0.0
	_wind.reset()
	snow.use_fixed_seed = true
	snow.seed = 381
	snow.restart(true)
	_apply_visuals(0.0)


func _process(delta: float) -> void:
	_apply_visuals(delta)


func _enter_phase(next: int) -> void:
	phase = next as Phase
	phase_changed.emit(next)


func _request_shake(strength: float, duration: float) -> void:
	shake_requested.emit(strength, duration)


func _finish(animation: StringName) -> void:
	if animation != &"collapse" or not _active:
		return
	_active = false
	_apply_visuals(0.0)
	escape_ready.emit(exit_anchor.global_transform, clampf(escape_duration_seconds, 60.0, 100.0))


func _apply_visuals(delta: float) -> void:
	snow.gravity = _wind.sample(delta, wind_level) + Vector3.DOWN * 3.0
	snow.speed_scale = lerpf(0.65, 1.5, wind_level)
	snow.color = Color(0.9, 0.96, 1.0, lerpf(0.28, 0.95, wind_level))
	_frost_patch.visible = frost_age > 0.0 and frost_age < 1.0
	if _frost_patch.visible:
		_frost.set_shader_parameter(&"effect_age", frost_age)
	_crack_glow.emission_energy_multiplier = 0.65 + fracture * 1.45
	for index in _cracks.size():
		var reveal := fracture * 1.55 - float(index) / _cracks.size() * 0.55
		var crack := _cracks[index]
		crack.visible = reveal > 0.02
		crack.scale.z = clampf(reveal, 0.02, 1.0)
	for index in _crystals.size():
		var crystal := _crystals[index]
		var reveal := clampf(fracture * 1.5 - index * 0.075, 0.0, 1.0)
		crystal.visible = reveal > 0.02
		crystal.scale.y = (1.0 + index % 3 * 0.38) * maxf(reveal, 0.02)
	for index in _slabs.size():
		var slab := _slabs[index]
		var progress := clampf(slide * 1.35 - (index % 5) * 0.07, 0.0, 1.0)
		slab.visible = progress > 0.0
		var origin := _slab_origins[index]
		var landing := origin + Vector3(index * 0.22 - 2.1, 0, 19.0 + index % 4 * 1.4)
		landing.y = 0.45 + index % 4 * 0.30
		slab.position = origin.lerp(landing, progress)
		slab.rotation = Vector3(progress * (2.4 + index * 0.27), index * 0.72, progress * 1.3)
	for index in _clouds.size():
		var cloud := _clouds[index]
		var spread := slide * (10.0 + index % 5 * 2.3)
		cloud.visible = powder > 0.005
		cloud.position = avalanche_origin.position + Vector3(
			(index % 6 - 2.5) * (2.8 + slide * 2.0),
			-9.0 * slide + index % 3 * 1.55,
			spread + index / 6 * 2.8
		)
		cloud.scale = Vector3.ONE * (1.0 + slide * 1.6 + index % 3 * 0.17)
	_powder_material.albedo_color = Color(0.82, 0.9, 1.0, powder * 0.67)
	_screen.color = Color(0.84, 0.92, 1.0, whiteout if show_whiteout else 0.0)
	_screen.visible = show_whiteout and whiteout > 0.001
	_beacon.light_energy = guide * 1.7


func _build_fractures() -> void:
	_frost = ShaderMaterial.new()
	_frost.shader = FrostShader
	_frost.set_shader_parameter(&"seed", 0.21)
	var ground := PlaneMesh.new()
	ground.size = Vector2(15, 24)
	_frost_patch = _add_mesh(ground, _frost, Vector3(-2.0, 0.025, -7.0))
	_crack_glow = StandardMaterial3D.new()
	_crack_glow.albedo_color = Color("73dcff")
	_crack_glow.emission_enabled = true
	_crack_glow.emission = Color("1fa8e9")
	var shadow := StandardMaterial3D.new()
	shadow.albedo_color = Color("182d42")
	var crystals := ShaderMaterial.new()
	crystals.shader = IceShader
	var crystal_mesh := CrystalGeometry.build_crystal(3.2, 5, 0.26)
	for index in range(FISSURE.size() - 1):
		var from: Vector3 = FISSURE[index]
		var to: Vector3 = FISSURE[index + 1]
		var segment := _add_crack(from, to, shadow, 0.13)
		var seam := BoxMesh.new()
		seam.size = Vector3(0.031, 0.022, from.distance_to(to))
		var seam_node := MeshInstance3D.new()
		seam_node.mesh = seam
		seam_node.material_override = _crack_glow
		segment.add_child(seam_node)
		seam_node.position.y = 0.018
		var branch := to + Vector3(1.0 if index % 2 == 0 else -1.45, 0, -0.62)
		_add_crack(to, branch, _crack_glow, 0.043)
		var shard := _add_mesh(crystal_mesh, crystals, to + Vector3(0.34, -0.04, -0.15))
		shard.scale = Vector3(0.60, 1.0, 0.52)
		shard.rotation = Vector3(0.17, index * 1.1, -0.31 + index * 0.095)
		_crystals.append(shard)


func _add_crack(from: Vector3, to: Vector3, material: Material, width: float) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, 0.018, from.distance_to(to))
	var segment := _add_mesh(mesh, material, (from + to) * 0.5)
	segment.look_at(to_global(to))
	_cracks.append(segment)
	return segment


func _build_avalanche(rng: RandomNumberGenerator) -> void:
	var snow_ice := StandardMaterial3D.new()
	snow_ice.albedo_color = Color("b5cfe4")
	snow_ice.roughness = 0.78
	var slab_mesh := CrystalGeometry.build_crystal(5.7, 5, 0.42, 0.15, 0.36)
	for index in 20:
		var origin := avalanche_origin.position + Vector3(
			rng.randf_range(-8.4, 8.4), rng.randf_range(-0.2, 5.7), rng.randf_range(-3.6, 1.0)
		)
		var slab := _add_mesh(slab_mesh, snow_ice, origin)
		slab.scale = Vector3(rng.randf_range(1.4, 2.7), rng.randf_range(1.9, 4.6), 2.2)
		_slabs.append(slab)
		_slab_origins.append(origin)
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_powder_material = StandardMaterial3D.new()
	_powder_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_powder_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_powder_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_powder_material.billboard_keep_scale = true
	_powder_material.albedo_texture = texture
	var cloud_mesh := QuadMesh.new()
	cloud_mesh.size = Vector2(7, 5)
	for index in 18:
		_clouds.append(_add_mesh(cloud_mesh, _powder_material, avalanche_origin.position))


func _build_handoff() -> void:
	_beacon = OmniLight3D.new()
	_beacon.light_color = Color("ffab65")
	_beacon.omni_range = 9.0
	exit_anchor.add_child(_beacon)
	_beacon.position = Vector3(0, 2.8, 0)
	var canvas := CanvasLayer.new()
	canvas.layer = 2
	add_child(canvas)
	_screen = ColorRect.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _add_mesh(mesh: Mesh, material: Material, point: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.position = point
	return node

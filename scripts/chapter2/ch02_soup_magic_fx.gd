extends Node3D
## A small, local golden-magic reveal using the existing chapter guide comet
## and final magic sigil shaders. No damage, quest state, or flying physics.
const SIGIL := preload("res://shaders/final_magic_sigil.gdshader")
const COMET := preload("res://shaders/ch02_guide_comet.gdshader")
const FLARE := preload("res://assets/vfx/projectile02/Flare02.png")
const COUNT := 9
var _rings: Array[MeshInstance3D] = []
var _wisps: Array[MeshInstance3D] = []
var _sparkles: CPUParticles3D
var _light: OmniLight3D
var _age := 0.0
var _fade := 1.0
var _ending := false


func _ready() -> void:
	for i in 2:
		var ring := _quad(Vector2.ONE * (0.83 if i == 0 else 0.64))
		var mat := ShaderMaterial.new()
		mat.shader = SIGIL
		mat.set_shader_parameter("magic_color", Color("ffcf76"))
		mat.set_shader_parameter("spin", 0.35 if i == 0 else -0.48)
		mat.set_shader_parameter("strength", 0.0)
		ring.material_override = mat
		ring.rotation.x = -PI / 2.0
		ring.position.y = 0.09 + float(i) * 0.27
		_rings.append(ring)
	for i in COUNT:
		var wisp := _quad(Vector2.ONE)
		var mat := ShaderMaterial.new()
		mat.shader = COMET
		mat.set_shader_parameter("style", 1)
		mat.set_shader_parameter("mote_scale", 0.55 + float(i % 3) * 0.1)
		mat.set_shader_parameter("opacity", 0.0)
		wisp.material_override = mat
		_wisps.append(wisp)
	_light = OmniLight3D.new()
	_light.position.y = 0.38
	_light.light_color = Color("ffd392")
	_light.omni_range = 2.1
	_light.light_energy = 0.0
	add_child(_light)
	_sparkles = CPUParticles3D.new()
	_sparkles.amount = 24
	_sparkles.lifetime = 1.35
	_sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparkles.emission_sphere_radius = 0.17
	_sparkles.direction = Vector3.UP
	_sparkles.spread = 30.0
	_sparkles.initial_velocity_min = 0.25
	_sparkles.initial_velocity_max = 0.72
	_sparkles.gravity = Vector3(0, 0.08, 0)
	_sparkles.scale_amount_min = 0.4
	_sparkles.scale_amount_max = 1.0
	_sparkles.color = Color("ffe0a6")
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.18, 0.72, 1.0])
	gradient.colors = PackedColorArray([Color(1,1,1,0), Color.WHITE, Color(1,1,1,0.8), Color(1,1,1,0)])
	_sparkles.color_ramp = gradient
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * 0.075
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = FLARE
	mesh.material = material
	_sparkles.mesh = mesh
	_sparkles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparkles.position.y = 0.07
	_sparkles.emitting = true
	add_child(_sparkles)


func _quad(size_: Vector2) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = size_
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _spiral(p: float, index: int) -> Vector3:
	var angle := p * TAU * 1.2 + float(index % 3) * TAU / 3.0
	var radius := 0.15 + 0.27 * sin(p * PI)
	return Vector3(cos(angle) * radius, 0.10 + p * 1.06, sin(angle) * radius)


func _process(delta: float) -> void:
	_age += delta
	if _ending:
		_fade = maxf(0.0, _fade - delta / 1.25)
		if _fade <= 0.0:
			queue_free()
			return
	var reveal := smoothstep(0.25, 1.25, _age) * _fade
	for i in _rings.size():
		var ring := _rings[i]
		var amount := reveal * (0.78 if i == 0 else 0.38)
		ring.material_override.set_shader_parameter("strength", amount)
		ring.scale = Vector3.ONE * (0.86 + 0.14 * reveal)
	for i in _wisps.size():
		var p := fposmod((_age - 0.3) / 2.6 + float(i) / COUNT, 1.0)
		var wisp := _wisps[i]
		var pos := _spiral(p, i)
		wisp.position = pos
		var heading := (_spiral(p + 0.012, i) - pos).normalized()
		wisp.material_override.set_shader_parameter("heading", global_basis * heading)
		wisp.material_override.set_shader_parameter("opacity", reveal * smoothstep(0.0, 0.16, p) * (1.0 - smoothstep(0.72, 1.0, p)))
	_light.light_energy = reveal * (0.63 + 0.10 * sin(_age * 3.0))


func finish() -> void:
	if _ending:
		return
	_ending = true
	# Guaranteed cleanup even when the renderer has a long frame.
	get_tree().create_timer(1.5).timeout.connect(queue_free)
	if is_instance_valid(_sparkles):
		_sparkles.emitting = false

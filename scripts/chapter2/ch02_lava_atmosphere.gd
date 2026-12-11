extends RefCounted

const SMOKE := preload("res://assets/chapter2/textures/smoke_puff.png")
const SPARK := preload("res://assets/chapter2/textures/ash_dot.png")


static func set_pool_rim(surface: MeshInstance3D, radius: float) -> void:
	var material := (surface.material_override as ShaderMaterial).duplicate() as ShaderMaterial
	material.set_shader_parameter("pool_radius", radius)
	surface.material_override = material


static func add_vent(parent: Node3D, at: Vector3, radius: float) -> void:
	var steam := CPUParticles3D.new()
	steam.name = "LavaSteam"
	steam.position = at
	steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	steam.emission_sphere_radius = radius * 0.24
	steam.direction = Vector3(0.23, 1.0, 0.10)
	steam.spread = 23.0
	steam.gravity = Vector3(0.16, 0.01, 0.08)
	steam.initial_velocity_min = 0.5
	steam.initial_velocity_max = 1.05
	steam.scale_amount_min = 0.55
	steam.scale_amount_max = 1.15
	steam.lifetime = 3.2
	steam.preprocess = 1.0
	steam.amount = 9
	var expansion := Curve.new()
	expansion.add_point(Vector2(0.0, 0.45))
	expansion.add_point(Vector2(1.0, 1.0))
	steam.scale_amount_curve = expansion
	steam.color_ramp = _ramp(
			Color(0.78, 0.53, 0.37, 0.16), Color(0.53, 0.56, 0.63, 0.09))
	_prepare(steam, SMOKE, 2.1, false)
	parent.add_child(steam)

	var sparks := CPUParticles3D.new()
	sparks.name = "LavaSparks"
	sparks.position = at
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = radius * 0.42
	sparks.direction = Vector3(0.14, 1.0, 0.1)
	sparks.spread = 28.0
	sparks.gravity = Vector3(0.15, -0.40, 0.10)
	sparks.initial_velocity_min = 1.0
	sparks.initial_velocity_max = 2.7
	sparks.scale_amount_min = 0.45
	sparks.scale_amount_max = 1.0
	sparks.lifetime = 2.2
	sparks.lifetime_randomness = 0.3
	sparks.amount = 12
	sparks.color_ramp = _ramp(
			Color(1.0, 0.72, 0.32, 0.95), Color(0.98, 0.22, 0.042, 0.75))
	_prepare(sparks, SPARK, 0.17, true)
	parent.add_child(sparks)


static func _ramp(hot: Color, cool: Color) -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.14, 0.50, 1.0])
	gradient.colors = PackedColorArray([
		Color(hot, 0.0), hot, cool, Color(cool, 0.0),
	])
	return gradient


static func _prepare(particles: CPUParticles3D, texture: Texture2D, size: float, additive: bool) -> void:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
	if additive:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = material
	particles.mesh = quad
	particles.fixed_fps = 20
	particles.visibility_range_end = 45.0
	particles.visibility_range_end_margin = 7.0
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

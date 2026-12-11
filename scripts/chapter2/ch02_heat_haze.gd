extends MeshInstance3D

const SHADER := preload("res://assets/chapter2/shaders/heat_haze.gdshader")
const STEAM_TEXTURE := preload("res://assets/chapter2/textures/ash_dot.png")

var strength_px: float = 0.0:
	set(value):
		strength_px = value
		(material_override as ShaderMaterial).set_shader_parameter("strength_px", value)
		visible = value > 0.01

var _fade: Tween


static func place(parent: Node3D, at: Vector3, size: Vector2,
		strength: float, distance_limit: float, billboard := true) -> MeshInstance3D:
	var effect := new()
	effect.name = "HeatHaze"
	var quad := QuadMesh.new()
	quad.size = size
	effect.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.render_priority = -20
	material.set_shader_parameter("range_end", distance_limit)
	material.set_shader_parameter("upright_billboard", billboard)
	effect.material_override = material
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.visibility_range_end = distance_limit
	if billboard:
		# The mesh turns in the vertex shader, so its culling bounds must cover any angle.
		effect.custom_aabb = AABB(Vector3(-size.x, -size.y, -size.x) * 0.5,
				Vector3(size.x, size.y, size.x))
	effect.position = at
	effect.strength_px = strength
	parent.add_child(effect)
	return effect


func fade_to(strength: float, duration: float) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "strength_px", strength, duration)


static func style_steam(steam: CPUParticles3D, size: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = STEAM_TEXTURE
	quad.material = material
	steam.mesh = quad

	var opacity := Gradient.new()
	opacity.offsets = PackedFloat32Array([0.0, 0.12, 0.52, 1.0])
	opacity.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0), Color.WHITE,
		Color(0.88, 0.9, 0.94, 0.62), Color(0.88, 0.9, 0.94, 0.0),
	])
	steam.color_ramp = opacity
	var expansion := Curve.new()
	expansion.add_point(Vector2(0.0, 0.22))
	expansion.add_point(Vector2(1.0, 1.0))
	steam.scale_amount_curve = expansion

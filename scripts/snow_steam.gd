extends RefCounted

const BILLBOARD := preload("res://assets/vfx/steam/steam_billboard.tres")
const DECK_SNOW_LAYER := 1 << 22
const HEAT_RAY_MASK := 3 | DECK_SNOW_LAYER


static func is_snow_hit(hit: Dictionary) -> bool:
	if hit.is_empty():
		return false
	var surface := hit.collider as StaticBody3D
	var normal: Vector3 = hit.normal
	# Soft snow piles are heat-only targets, including their exposed sides.
	if surface != null and surface.is_in_group("windward_deck_snow"):
		return true
	if surface == null or normal.y < 0.65 or not surface.is_in_group("heat_reactive_snow"):
		return false
	var shape := surface.shape_owner_get_owner(surface.shape_find_owner(hit.shape)) as CollisionShape3D
	# Ignore the invisible rescue plane below the lake and the snowy terrain.
	return shape != null and not shape.shape is WorldBoundaryShape3D


static func burst_on_snow(parent: Node3D, point: Vector3, normal: Vector3) -> void:
	var steam := make_plume(true)
	steam.name = "SnowImpactSteam"
	steam.direction = normal
	steam.finished.connect(steam.queue_free)
	parent.add_child(steam)
	steam.global_position = point + normal * 0.14
	steam.reset_physics_interpolation()
	steam.emitting = true


static func add_jet(pan: Node3D, outlet: Vector3, direction: Vector3) -> CPUParticles3D:
	var jet := make_plume(false)
	jet.position = outlet
	jet.amount = 20
	jet.lifetime = 1.2
	jet.direction = direction
	jet.spread = 16.0
	jet.gravity = Vector3.UP * 0.9
	jet.initial_velocity_min = 2.1
	jet.initial_velocity_max = 3.6
	pan.add_child(jet)
	return jet


static func make_plume(burst: bool) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.emitting = false
	particles.mesh = BILLBOARD
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.amount = 28 if burst else 24
	particles.lifetime = 1.8 if burst else 1.65
	particles.one_shot = burst
	particles.explosiveness = 0.88 if burst else 0.0
	particles.direction = Vector3.UP
	particles.spread = 55.0 if burst else 16.0
	particles.gravity = Vector3.UP * 0.65
	particles.initial_velocity_min = 0.8
	particles.initial_velocity_max = 2.55 if burst else 1.8
	particles.angle_min = -180.0
	particles.angle_max = 180.0
	particles.angular_velocity_min = -42.0
	particles.angular_velocity_max = 42.0
	particles.scale_amount_min = 0.57
	particles.scale_amount_max = 1.24
	var expansion := Curve.new()
	expansion.add_point(Vector2(0.0, 0.64))
	expansion.add_point(Vector2(1.0, 1.48))
	particles.scale_amount_curve = expansion
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.1, 0.55, 1.0])
	fade.colors = PackedColorArray([
		Color(0.76, 0.86, 0.91, 0.28), Color(0.92, 0.97, 0.99, 0.95),
		Color(0.82, 0.90, 0.95, 0.56), Color(0.84, 0.92, 0.98, 0.0),
	])
	particles.color_ramp = fade
	return particles

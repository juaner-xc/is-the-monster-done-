extends Node3D
## 冰沙弹每第三发的强化版：视觉配方取自 vfx_Projectile02.tscn。
## 蓝白双层弹体、亮/暗悬浮霜粒与双色拖尾。
## 命中时生成碎冰并施加更强减速。

const Syrup := preload("res://scripts/cooking_syrup.gd")
var _caster := RID()

const CombatSfx := preload("res://scripts/combat_sfx.gd")
const CORE_TEX := preload("res://assets/vfx/projectile02/Flare02.png")
const TRAIL_TEX := preload("res://assets/vfx/projectile02/Texture05.png")
const BEAM_TEX := preload("res://assets/vfx/projectile01/Beam01.png")
const SHATTER_PATH := "res://addons/glacilux_fx/presets/3d/impact_shards.tscn"
## 第三发的落点效果：冻住。前两发只是减速，这一发让目标彻底动不了。
const FREEZE_TIME := 2.0

var target: Node3D
var velocity := Vector3.ZERO
var damage := 0.0
var slow := 0.0
var gravity := 30.0
var flight_time := 0.8
var age := 0.0
var _ended := false
var _glow: MeshInstance3D
var _light: OmniLight3D
var _fallback_dir := Vector3.FORWARD
var homing := true


func configure(start: Vector3, target_node: Node3D, amount: float, slow_amount: float, fallback_dir: Vector3, use_homing := true, caster := RID()) -> void:
	_caster = caster
	damage = amount * 1.6
	slow = minf(slow_amount + 0.25, 0.85)
	homing = use_homing
	_fallback_dir = fallback_dir.normalized()
	if not homing:
		# 试炼场的平射模式：严格水平方向，不抬升、不追踪。
		_fallback_dir.y = 0.0
		if _fallback_dir.length_squared() < 0.0001:
			_fallback_dir = Vector3.FORWARD
		_fallback_dir = _fallback_dir.normalized()
	global_position = start
	if not homing or target_node == null or not is_instance_valid(target_node):
		if not homing:
			flight_time = 1.4
			velocity = _fallback_dir * 16.0
		else:
			# 没有目标也要走高抛，不能看起来只是平射的普通弹。
			flight_time = 1.2
			velocity = _fallback_dir * (12.0 / flight_time)
			velocity.y = 0.5 * gravity * flight_time
		_build_visual()
		return
	target = target_node
	var aim := target.global_position + Vector3.UP * maxf(0.55, 0.8 * target.scale.y)
	var flat := aim - global_position
	flat.y = 0.0
	var dist := flat.length()
	if dist < 0.25:
		flat = _fallback_dir * 0.25
		flat.y = 0.0
		if flat.length_squared() < 0.0001:
			flat = Vector3(0.0, 0.0, 0.25)
		dist = flat.length()
	# 与火圈强化同级别的高抛：先升到约 5 米，再落向敌人。
	flight_time = clampf(dist / 3.0, 1.15, 1.6)
	var dy := aim.y - global_position.y
	velocity = flat / flight_time
	velocity.y = (dy + 0.5 * gravity * flight_time * flight_time) / flight_time
	_build_visual()


func _build_visual() -> void:
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.14
	capsule.height = 0.62
	var core := MeshInstance3D.new()
	core.name = "BrightCore"
	core.mesh = capsule
	core.rotation.x = PI * 0.5
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(0.60, 0.88, 1.0)
	core_mat.emission_enabled = true
	core_mat.emission = Color(0.28, 0.72, 1.0)
	core_mat.emission_energy_multiplier = 5.0
	core.material_override = core_mat
	add_child(core)

	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_glow = MeshInstance3D.new()
	_glow.name = "AdditiveGlow"
	_glow.mesh = quad
	_glow.material_override = _sprite_material(CORE_TEX, Color(0.4, 0.8, 1.0), 4.0)
	add_child(_glow)

	add_child(_make_particles("BrightFrost", BEAM_TEX, Color(2.0, 4.0, 7.0, 1.0), 0.10, 0.24, 28, 0.65, 2.0, 28.0))
	add_child(_make_particles("DarkFrost", BEAM_TEX, Color(0.1, 0.3, 0.9, 1.0), 0.14, 0.30, 20, 0.55, 1.4, 36.0))
	add_child(_make_particles("TrailBright", TRAIL_TEX, Color(3.0, 6.0, 8.0, 1.0), 0.20, 0.50, 52, 0.65, 1.2, 12.0))
	add_child(_make_particles("TrailDark", TRAIL_TEX, Color(0.05, 0.2, 0.7, 1.0), 0.16, 0.38, 42, 0.60, 0.9, 18.0))

	_light = OmniLight3D.new()
	_light.name = "IceLight"
	_light.light_color = Color(0.30, 0.70, 1.0)
	_light.light_energy = 4.0
	_light.omni_range = 6.0
	add_child(_light)


func _make_particles(name: String, tex: Texture2D, tint: Color, scale_min: float, scale_max: float, amount: int, lifetime: float, speed: float, spread: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.14
	pm.direction = Vector3(0.0, 0.0, 1.0)
	pm.spread = spread
	pm.initial_velocity_min = speed * 0.6
	pm.initial_velocity_max = speed
	pm.gravity = Vector3.ZERO
	pm.scale_min = scale_min
	pm.scale_max = scale_max
	pm.color = tint
	pm.color_ramp = _make_ramp()
	pm.turbulence_enabled = true
	pm.turbulence_noise_scale = 0.08
	pm.turbulence_noise_speed_random = 0.4

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var particles := GPUParticles3D.new()
	particles.name = name
	particles.amount = amount
	particles.lifetime = lifetime
	particles.randomness = 0.75
	particles.explosiveness = 0.2
	particles.fixed_fps = 60
	particles.local_coords = true
	particles.process_material = pm
	particles.draw_pass_1 = quad
	particles.material_override = _sprite_material(tex, Color(1.0, 1.0, 1.0), 2.6)
	particles.emitting = true
	return particles


func _sprite_material(tex: Texture2D, tint: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = tex
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = energy
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat


func _make_ramp() -> GradientTexture1D:
	var grad := Gradient.new()
	grad.add_point(0.0, Color(1.0, 1.0, 1.0, 1.0))
	grad.add_point(0.32, Color(0.55, 0.82, 1.0, 0.9))
	grad.add_point(1.0, Color(0.05, 0.25, 1.0, 0.0))
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	return tex


func _physics_process(delta: float) -> void:
	if _ended:
		return
	age += delta
	var prev := global_position
	if homing and is_instance_valid(target):
		var remaining := maxf(flight_time - age, 0.06)
		var aim := target.global_position + Vector3.UP * maxf(0.55, 0.8 * target.scale.y)
		var desired := (aim - global_position) / remaining
		desired.y += 0.5 * gravity * remaining
		velocity = velocity.lerp(desired, clampf(delta * 14.0, 0.0, 1.0))
	elif homing:
		velocity.y -= gravity * delta
	var destination := prev + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(prev, destination, 3 | Syrup.ICE_TARGET_LAYER, [_caster])
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var point: Vector3 = hit.position
		var collider := hit.collider as Node3D
		if collider != null and collider.has_method("receive_ice_hit"):
			collider.call("receive_ice_hit", point)
		_impact(collider if collider != null and collider.is_in_group("enemies") else null, point)
		return
	global_position = destination
	if velocity.length_squared() > 0.01:
		var dir := velocity.normalized()
		if absf(dir.dot(Vector3.UP)) > 0.98:
			look_at(global_position + dir, Vector3.FORWARD)
		else:
			look_at(global_position + dir, Vector3.UP)
	if _light != null:
		_light.light_energy = 4.0 + sin(age * 34.0) * 0.8
	if _glow != null:
		var s := 1.0 + sin(age * 30.0) * 0.12
		_glow.scale = Vector3(s, s, s)

	var enemies: Array = get_tree().get_nodes_in_group("enemies")
	if is_instance_valid(target) and not enemies.has(target):
		enemies.append(target)
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var point: Vector3 = enemy.global_position + Vector3.UP * maxf(0.55, 0.8 * enemy.scale.y)
		if _segment_distance(prev, global_position, point) < 0.7:
			_impact(enemy, point)
			return
	if homing and is_instance_valid(target) and age >= flight_time:
		var final_point: Vector3 = target.global_position + Vector3.UP * maxf(0.55, 0.8 * target.scale.y)
		_impact(target, final_point)
		return
	if age > flight_time + 0.5 or global_position.y < -4.0:
		_miss()


func _segment_distance(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.00001:
		return a.distance_to(p)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return (a + ab * t).distance_to(p)


func _impact(enemy: Node3D, point: Vector3) -> void:
	_ended = true
	_spawn_burst(point)
	_spawn_shatter(point)
	if is_instance_valid(enemy):
		var push := enemy.global_position - global_position
		push.y = 0.0
		if push.length_squared() < 0.0001:
			push = _fallback_dir
		var knockback := push.normalized() * 5.0
		if slow > 0.0 and enemy.has_method("take_ice_shot_hit"):
			enemy.take_ice_shot_hit(damage, knockback, slow)
		elif enemy.has_method("take_damage"):
			enemy.take_damage(damage, knockback)
			if slow > 0.0 and enemy.has_method("apply_slow"):
				enemy.apply_slow(slow, 3.0)
		# 第三发的意义不是伤害，是冻住。放在伤害之后：这一发直接打死就不必再冻。
		# freeze() 内部会挡掉 Boss 和已死亡目标，也会自己放冻结音效。
		if enemy.has_method("freeze"):
			enemy.freeze(FREEZE_TIME)
	queue_free()


func _miss() -> void:
	_ended = true
	queue_free()


func _spawn_burst(point: Vector3) -> void:
	var burst := Node3D.new()
	burst.name = "IceBoostBurst"
	get_tree().current_scene.add_child(burst)
	burst.global_position = point
	var quad := QuadMesh.new()
	quad.size = Vector2(0.7, 0.7)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.35
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 75.0
	pm.initial_velocity_min = 2.5
	pm.initial_velocity_max = 6.5
	pm.gravity = Vector3(0.0, -4.0, 0.0)
	pm.scale_min = 0.6
	pm.scale_max = 1.8
	pm.color = Color(3.0, 6.0, 8.0, 1.0)
	pm.color_ramp = _make_ramp()
	var particles := GPUParticles3D.new()
	particles.amount = 48
	particles.lifetime = 0.6
	particles.one_shot = true
	particles.explosiveness = 0.9
	particles.fixed_fps = 60
	particles.local_coords = false
	particles.process_material = pm
	particles.draw_pass_1 = quad
	particles.material_override = _sprite_material(CORE_TEX, Color(0.4, 0.8, 1.0), 3.0)
	particles.emitting = true
	burst.add_child(particles)
	var light := OmniLight3D.new()
	light.light_color = Color(0.3, 0.7, 1.0)
	light.light_energy = 6.0
	light.omni_range = 5.0
	burst.add_child(light)
	var fade := burst.create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.45)
	fade.tween_callback(burst.queue_free)


func _spawn_shatter(point: Vector3) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var scene := load(SHATTER_PATH) as PackedScene
	if scene != null:
		var fx := scene.instantiate()
		fx.set("free_when_done", true)
		root.add_child(fx)
		if fx.has_method("burst_at"):
			fx.call("burst_at", point, Vector3.UP)
	CombatSfx.play_ice_shatter(root, point)

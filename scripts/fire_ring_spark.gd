extends Node3D
## 爆炒火圈每第三次触发的加强版火花。
## 视觉配方取自 vfx_Projectile01.tscn：亮/暗双层弹体、悬浮火星、拖尾与命中爆点；
## 行为改为从施法者斜上抛物线飞出，命中敌人后附加持续 2 秒的火焰包围。

const ImpactRing3D := preload("res://scripts/impact_ring_3d.gd")
const BurningEffect := preload("res://scripts/burning_effect.gd")
const BEAM_TEX := preload("res://assets/vfx/projectile01/Beam01.png")
const FLAME_TEX := preload("res://assets/vfx/projectile01/Flame01.png")
const TRAIL_TEX := preload("res://assets/vfx/projectile01/Texture03.png")

var target: Node3D
var velocity := Vector3.ZERO
var impact_damage := 0.0
var burn_dps := 0.0
var gravity := 30.0
var flight_time := 0.5
var age := 0.0
var _ended := false
var _light: OmniLight3D
var _glow: MeshInstance3D


func configure(from: Vector3, target_node: Node3D, amount: float, burn: float) -> void:
	if target_node == null or not is_instance_valid(target_node):
		return
	target = target_node
	impact_damage = amount
	burn_dps = burn
	var start := from + Vector3.UP * 0.9
	global_position = start
	var aim := target.global_position + Vector3.UP * maxf(0.55, 0.8 * target.scale.y)
	var flat := aim - start
	flat.y = 0.0
	var dist := flat.length()
	# 敌人几乎站在施法者身上时给一点水平位移，避免弹体垂直上升导致 look_at 报错。
	if dist < 0.25:
		flat = Vector3(0.0, 0.0, 0.25)
		dist = 0.25
	# 更长的飞行时间 = 更高抛物线：先升到约 5 米高空，再逐渐落到敌人头顶。
	flight_time = clampf(dist / 3.0, 1.15, 1.6)
	var dy := aim.y - start.y
	velocity = flat / flight_time
	# 抛物线：用飞行时间决定弧高，终点严格落回敌人身上（不要再额外加竖直速度）。
	velocity.y = (dy + 0.5 * gravity * flight_time * flight_time) / flight_time
	_build_visual()


func _build_visual() -> void:
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.18
	capsule.height = 0.85
	var core := MeshInstance3D.new()
	core.name = "BrightCore"
	core.mesh = capsule
	core.rotation.x = PI * 0.5
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.72, 0.25)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.42, 0.08)
	core_mat.emission_energy_multiplier = 6.0
	core.material_override = core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)

	var quad := QuadMesh.new()
	quad.size = Vector2(1.8, 1.8)
	_glow = MeshInstance3D.new()
	_glow.name = "AdditiveGlow"
	_glow.mesh = quad
	_glow.material_override = _sprite_material(BEAM_TEX, Color(1.0, 0.55, 0.12), 4.5)
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glow)

	add_child(_make_particles("BrightSparks", BEAM_TEX, Color(5.0, 3.2, 1.2, 1.0), 0.10, 0.24, 28, 0.75, 2.6, 24.0))
	add_child(_make_particles("DarkSparks", BEAM_TEX, Color(0.9, 0.28, 0.04, 1.0), 0.15, 0.30, 22, 0.60, 1.8, 34.0))
	add_child(_make_particles("Trail", TRAIL_TEX, Color(4.0, 1.6, 0.4, 1.0), 0.18, 0.45, 46, 0.55, 1.2, 12.0))

	var budget := get_tree().get_first_node_in_group("ch01_vfx_budget")
	if is_instance_valid(budget) and not budget.try_combat_light(self):
		return
	_light = OmniLight3D.new()
	_light.name = "SparkLight"
	_light.light_color = Color(1.0, 0.45, 0.1)
	_light.light_energy = 5.0
	_light.omni_range = 7.0
	add_child(_light)


func _make_particles(name: String, tex: Texture2D, tint: Color, scale_min: float, scale_max: float, amount: int, lifetime: float, speed: float, spread: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.16
	pm.direction = Vector3(0.0, 0.0, 1.0)  # 节点 look_at 后 +Z 是弹体后方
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
	pm.turbulence_influence_min = 0.3
	pm.turbulence_influence_max = 0.8

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var particles := GPUParticles3D.new()
	particles.name = name
	particles.amount = amount
	particles.lifetime = lifetime
	particles.randomness = 0.75
	particles.explosiveness = 0.2
	particles.fixed_fps = 60
	var budget := get_tree().get_first_node_in_group("ch01_vfx_budget")
	if is_instance_valid(budget):
		particles.amount = maxi(1, roundi(amount * budget.combat_particle_scale()))
		particles.fixed_fps = 30 if int(budget.quality) < 2 else 60
		particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.local_coords = true
	particles.process_material = pm
	particles.draw_pass_1 = quad
	particles.material_override = _sprite_material(tex, Color(1.0, 1.0, 1.0), 2.4)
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
	grad.add_point(0.35, Color(1.0, 0.78, 0.35, 0.85))
	grad.add_point(1.0, Color(1.0, 0.25, 0.02, 0.0))
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	return tex


func _physics_process(delta: float) -> void:
	if _ended:
		return
	age += delta
	var prev := global_position
	if is_instance_valid(target):
		# 导引：按目标当前位置和剩余飞行时间重算速度，敌人移动也能跟上。
		# 0.5*g*remaining 保留高空抛物线的弧感，不再用发射瞬间的固定弹道。
		var remaining := maxf(flight_time - age, 0.06)
		var aim := target.global_position + Vector3.UP * maxf(0.55, 0.8 * target.scale.y)
		var desired := (aim - global_position) / remaining
		desired.y += 0.5 * gravity * remaining
		velocity = velocity.lerp(desired, clampf(delta * 14.0, 0.0, 1.0))
	else:
		velocity.y -= gravity * delta
	global_position += velocity * delta
	if velocity.length_squared() > 0.01:
		var dir := velocity.normalized()
		if absf(dir.dot(Vector3.UP)) > 0.98:
			# 方向接近竖直时不能用 UP 当 up 向量，否则 Godot 会报错并可能暂停调试。
			look_at(global_position + dir, Vector3.FORWARD)
		else:
			look_at(global_position + dir, Vector3.UP)
	var falling := velocity.y < 0.0
	if _light != null:
		_light.light_energy = (7.0 if falling else 5.0) + sin(age * 38.0) * 0.9
	if _glow != null:
		var s := (1.4 if falling else 1.0) * (1.0 + sin(age * 34.0) * 0.12)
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
	if is_instance_valid(target) and age >= flight_time:
		# 时间到仍没碰到就强制结算到目标当前位置，杜绝“看起来砸空”。
		var final_point: Vector3 = target.global_position + Vector3.UP * maxf(0.55, 0.8 * target.scale.y)
		_impact(target, final_point)
		return
	if age > flight_time + 0.6 or global_position.y < -4.0:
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
	ImpactRing3D.spawn_fire_hit(get_tree().current_scene, point)
	_spawn_burst(point)
	if is_instance_valid(enemy):
		if impact_damage > 0.0 and enemy.has_method("take_damage"):
			enemy.take_damage(impact_damage)
		BurningEffect.apply(enemy, burn_dps, 2.0)
	queue_free()


func _miss() -> void:
	_ended = true
	queue_free()


func _spawn_burst(point: Vector3) -> void:
	var burst := Node3D.new()
	burst.name = "FireSparkBurst"
	get_tree().current_scene.add_child(burst)
	burst.global_position = point

	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.45
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 70.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 8.0
	pm.gravity = Vector3(0.0, -5.0, 0.0)
	pm.scale_min = 0.8
	pm.scale_max = 2.2
	pm.color = Color(7.0, 3.5, 1.0, 1.0)
	pm.color_ramp = _make_ramp()

	var particles := GPUParticles3D.new()
	particles.amount = 60
	var budget := get_tree().get_first_node_in_group("ch01_vfx_budget")
	if is_instance_valid(budget):
		particles.amount = maxi(1, roundi(60 * budget.combat_particle_scale()))
		particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.lifetime = 0.7
	particles.one_shot = true
	particles.explosiveness = 0.9
	particles.fixed_fps = 30 if is_instance_valid(budget) and int(budget.quality) < 2 else 60
	particles.local_coords = false
	particles.process_material = pm
	particles.draw_pass_1 = quad
	particles.material_override = _sprite_material(FLAME_TEX, Color(1.0, 0.5, 0.1), 3.5)
	particles.emitting = true
	burst.add_child(particles)

	if is_instance_valid(budget) and not budget.try_combat_light(burst):
		var cleanup := burst.create_tween()
		cleanup.tween_interval(0.7)
		cleanup.tween_callback(burst.queue_free)
		return
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.1)
	light.light_energy = 8.0
	light.omni_range = 6.0
	burst.add_child(light)

	var fade := burst.create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.5)
	fade.tween_callback(burst.queue_free)

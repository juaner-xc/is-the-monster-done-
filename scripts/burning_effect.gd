extends Node3D
## 爆炒火圈每第三次触发时挂在敌人身上的燃烧效果：2 秒持续伤害 + 火焰/蓝光。
## 通过 host.take_damage() 结算，所以雪原敌人与第二章敌人都能共用。

const CombatSfx := preload("res://scripts/combat_sfx.gd")
const IGNITE_SOUND := preload("res://assets/Audio/sfx-enemy-ignite.mp3")

const DURATION := 2.0
const TICK := 0.2

var host: Node
var burn_dps := 5.0
var burn_left := DURATION
var _tick_acc := 0.0
var _elapsed := 0.0
var _ended := false
var _fade_id := 0
var _flames: GPUParticles3D
var _blue: GPUParticles3D
var _light: OmniLight3D


static func apply(host: Node, dps: float, duration: float = DURATION) -> void:
	if not is_instance_valid(host) or not host.has_method("take_damage"):
		return
	var existing := host.get_node_or_null("BurningEffect")
	if existing != null and existing.has_method("refresh"):
		existing.call("refresh", dps, duration)
		return
	var fx: Node3D = new()
	fx.name = "BurningEffect"
	fx.set("host", host)
	fx.set("burn_dps", maxf(dps, 1.0))
	fx.set("burn_left", maxf(duration, 0.1))
	host.add_child(fx)


func refresh(dps: float, duration: float) -> void:
	if _ended:
		_tick_acc = 0.0
		_play_ignite()
	burn_dps = maxf(burn_dps, dps)
	burn_left = maxf(burn_left, duration)
	_ended = false
	set_physics_process(true)
	if _flames != null:
		_flames.emitting = true
	if _blue != null:
		_blue.emitting = true


func _ready() -> void:
	if not is_instance_valid(host):
		queue_free()
		return
	position = Vector3(0.0, 0.70, 0.0)
	_build_flames()
	_build_blue_base()
	_build_light()
	_play_ignite()


func _play_ignite() -> void:
	CombatSfx.play(host, global_position, IGNITE_SOUND, -6.0, 0.06, 30.0)


func _build_flames() -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.50
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 28.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 3.0
	pm.gravity = Vector3(0.0, -1.2, 0.0)
	pm.scale_min = 1.0
	pm.scale_max = 2.2
	pm.lifetime_randomness = 0.7
	var grad := Gradient.new()
	grad.add_point(0.0, Color(1.0, 0.86, 0.42, 1.0))
	grad.add_point(0.22, Color(1.0, 0.55, 0.10, 1.0))
	grad.add_point(0.58, Color(0.95, 0.16, 0.02, 0.92))
	grad.add_point(1.0, Color(0.42, 0.02, 0.0, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	pm.color_ramp = ramp

	var mesh := SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.42, 0.08)
	mat.emission_energy_multiplier = 1.8

	_flames = GPUParticles3D.new()
	_flames.name = "BurnFlames"
	_flames.amount = 64
	_flames.lifetime = 0.8
	_flames.one_shot = false
	_flames.explosiveness = 0.25
	_flames.randomness = 0.8
	_flames.process_material = pm
	_flames.draw_pass_1 = mesh
	_flames.material_override = mat
	_flames.position = Vector3.ZERO
	add_child(_flames)


func _build_blue_base() -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3(0.0, 1.0, 0.0)
	pm.emission_ring_radius = 0.30
	pm.emission_ring_inner_radius = 0.0
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 30.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 1.0
	pm.gravity = Vector3(0.0, -0.6, 0.0)
	pm.scale_min = 0.4
	pm.scale_max = 1.1
	pm.lifetime_randomness = 0.6
	var grad := Gradient.new()
	grad.add_point(0.0, Color(0.42, 0.75, 1.0, 1.0))
	grad.add_point(0.5, Color(0.18, 0.28, 1.0, 0.85))
	grad.add_point(1.0, Color(0.08, 0.05, 0.4, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	pm.color_ramp = ramp

	var mesh := SphereMesh.new()
	mesh.radius = 0.09
	mesh.height = 0.18
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = Color(0.18, 0.38, 1.0)
	mat.emission_energy_multiplier = 1.6

	_blue = GPUParticles3D.new()
	_blue.name = "BurnBlueBase"
	_blue.amount = 16
	_blue.lifetime = 0.42
	_blue.explosiveness = 0.15
	_blue.randomness = 0.7
	_blue.process_material = pm
	_blue.draw_pass_1 = mesh
	_blue.material_override = mat
	_blue.position = Vector3(0.0, -0.35, 0.0)
	add_child(_blue)


func _build_light() -> void:
	_light = OmniLight3D.new()
	_light.name = "BurnLight"
	_light.light_color = Color(1.0, 0.42, 0.12)
	_light.light_energy = 3.0
	_light.omni_range = 5.0
	_light.position = Vector3(0.0, 0.2, 0.0)
	add_child(_light)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(host):
		queue_free()
		return
	_elapsed += delta
	burn_left = maxf(0.0, burn_left - delta)
	_tick_acc += delta
	while _tick_acc >= TICK and burn_left > 0.0:
		_tick_acc -= TICK
		if is_instance_valid(host) and host.has_method("take_damage"):
			host.take_damage(burn_dps * TICK)
	if _light != null:
		_light.light_energy = 2.5 + sin(_elapsed * 31.0) * 0.8 + randf_range(-0.25, 0.25)
	if burn_left <= 0.0 and not _ended:
		_ended = true
		set_physics_process(false)
		if _flames != null:
			_flames.emitting = false
		if _blue != null:
			_blue.emitting = false
		if _light != null:
			_light.light_energy = 0.0
		_fade_id += 1
		var fade_id := _fade_id
		await get_tree().create_timer(0.6).timeout
		if _ended and fade_id == _fade_id:
			queue_free()

extends Node3D
## 爆炒火圈视觉（独立场景）：从中心向外扩散的环形冲击波（水波感）+ 持续迸射的火花。
## 由 player 在右键发射时生成，自带扩散与伤害判定，结束后自行淡出销毁。

## 火圈波前扫到敌人时发出（player 用它统计命中数 / 搅动锅气）
signal enemy_hit(enemy: Node)

const RING_BASE := 3.2  # 与 fire_ring.tres 主半径一致，用于把缩放映射到世界半径
const ImpactRing3D = preload("res://scripts/impact_ring_3d.gd")
const FireRingSpark = preload("res://scripts/fire_ring_spark.gd")
const HIT_KNOCKBACK := 5.5  ## 命中弹开力度，与玩家近战挥锅一致
const IGNITE_EVERY := 3     ## 每三次真实施放触发一次加强版火花

static var cast_count := 0

@onready var _ring: MeshInstance3D = $Ring

var _max_radius := 6.5
var _duration := 0.45
var _elapsed := 0.0
var _damage := 0.0
var _center := Vector3.ZERO
var _hit: Dictionary = {}
var _mat: StandardMaterial3D
var _finishing := false
var _visual_only := false
var _ignite := false
var _targets: Array = []
var _triggers_cooking := true


func configure(center: Vector3, damage: float, max_radius: float, duration: float, visual_only := false, targets: Array = [], triggers_cooking := true) -> void:
	_center = center
	_damage = damage
	_max_radius = max_radius
	_duration = duration
	_visual_only = visual_only
	_targets = targets.duplicate()
	_triggers_cooking = triggers_cooking
	# 只有真实伤害施放才计数；开场汤锅/洞窟预览不会吃掉“第三次”。
	_ignite = false
	if not visual_only and damage > 0.0:
		cast_count += 1
		_ignite = (cast_count % IGNITE_EVERY == 0)
	position = Vector3(center.x, 0.12, center.z)


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.emission_enabled = true
	_mat.emission = Color(1.0, 0.45, 0.12)
	_mat.emission_energy_multiplier = 2.0
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = _mat
	scale = Vector3(0.02, 1.0, 0.02)  # 起始几乎为零，再向外扩散
	# 火花闪烁：主火环、蓝光外圈和中心灯一起高低抖动，比旧版更跳
	var flicker := create_tween().set_loops(0)
	flicker.tween_property(_mat, "emission_energy_multiplier", 4.6, 0.04)
	flicker.tween_property(_mat, "emission_energy_multiplier", 1.1, 0.04)
	var glow := get_node_or_null("GlowRing") as MeshInstance3D
	if glow != null and glow.material_override is StandardMaterial3D:
		var glow_mat := glow.material_override as StandardMaterial3D
		var gflicker := create_tween().set_loops(0)
		gflicker.tween_property(glow_mat, "emission_energy_multiplier", 3.6, 0.05)
		gflicker.tween_property(glow_mat, "emission_energy_multiplier", 0.9, 0.05)
	var light := get_node_or_null("CoreLight") as OmniLight3D
	if light != null:
		var lflicker := create_tween().set_loops(0)
		lflicker.tween_property(light, "light_energy", 5.5, 0.05)
		lflicker.tween_property(light, "light_energy", 1.8, 0.05)
	var sparks := get_node_or_null("Sparks") as GPUParticles3D
	if sparks != null:
		sparks.emitting = true
	var blue := get_node_or_null("BlueSparks") as GPUParticles3D
	if blue != null:
		blue.emitting = true
	if _ignite:
		_mat.emission = Color(1.0, 0.30, 0.04)
		_mat.emission_energy_multiplier = 3.4
		if sparks != null:
			sparks.amount = 180
		if blue != null:
			blue.amount = 70
		if glow != null:
			glow.scale = Vector3(1.12, 1.0, 1.12)
		if light != null:
			light.light_energy = 6.5


func _spawn_enhanced_spark(enemy: Node3D) -> void:
	var source := Vector3(_center.x, _center.y + 0.9, _center.z)
	var players := get_tree().get_nodes_in_group("Player")
	if not players.is_empty() and is_instance_valid(players[0]):
		source = (players[0] as Node3D).global_position
	var spark := FireRingSpark.new()
	get_tree().current_scene.add_child(spark)
	spark.configure(source, enemy, maxf(_damage * 0.45, 2.0), maxf(_damage * 0.35, 4.0))


func _physics_process(delta: float) -> void:
	if _finishing:
		return
	_elapsed += delta
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var e := 1.0 - (1.0 - t) * (1.0 - t)  # ease-out，波前先快后慢
	var world_radius := _max_radius * e
	scale = Vector3(world_radius / RING_BASE, 1.0, world_radius / RING_BASE)
	# 波前扫过敌人时，按距离逐个结算一次（水波扩散感）：
	# 播冲击环特效 + 弹开；_damage>0 时才扣血（visual_only 兼容旧调用，等价于不扣血）。
	var enemies: Array = get_tree().get_nodes_in_group("enemies") if _targets.is_empty() else _targets
	for enemy in enemies:
		if _hit.has(enemy) or not is_instance_valid(enemy):
			continue
		var d: float = enemy.global_position.distance_to(_center)
		if d <= world_radius:
			_hit[enemy] = true
			var push: Vector3 = enemy.global_position - _center
			push.y = 0.0
			if push.length_squared() < 0.0001:
				push = Vector3(0.0, 0.0, 1.0)
			var hit_point: Vector3 = enemy.global_position + Vector3.UP * (0.7 * enemy.scale.y)
			ImpactRing3D.spawn_fire_hit(get_tree().current_scene, hit_point)
			if not _visual_only and _damage > 0.0:
				var knockback := push.normalized() * HIT_KNOCKBACK
				if _triggers_cooking and enemy.has_method("take_fire_ring_hit"):
					enemy.take_fire_ring_hit(_damage, knockback)
				else:
					enemy.take_damage(_damage, knockback)
			else:
				enemy.take_damage(0.0, push.normalized() * HIT_KNOCKBACK)
			if _ignite:
				_spawn_enhanced_spark(enemy as Node3D)
			enemy_hit.emit(enemy)
	if t >= 1.0:
		_finishing = true
		var fade := create_tween()
		fade.tween_property(_mat, "emission_energy_multiplier", 0.0, 0.25)
		fade.tween_property(self, "scale", Vector3(1.0, 1.0, 1.0) * (_max_radius / RING_BASE) * 1.08, 0.25)
		fade.tween_callback(queue_free)

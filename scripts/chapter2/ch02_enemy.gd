class_name Ch02Enemy
extends CharacterBody3D
## 第二章的杂兵：史莱姆，贴身近战。
##
## 行为照第一章的 `_process_chaser`：
##   距离 > attack_range 就朝玩家走，进了范围就停下，冷却好了就打一下。
## 没有弹幕。并且只在运输站的活动范围内活动，绝不追进生活区。

signal died

enum FoodKind { DEFAULT, PUDDING, POPCORN, FLATBREAD }

const GROUP := "enemies"
## 和 scenes/enemy.tscn 那套保持同一档，玩家不用记两个数。
const AMBER_BREAK_MULT := 1.5
## 被减速的杂兵吃这套倍率（与 Boss 硬直 ×2 的分工：杂兵没硬直，用减速当窗口）
const SLOW_WINDOW_MULT := 1.2
const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")
const CombatSfx := preload("res://scripts/combat_sfx.gd")
const IceFreezeFx := preload("res://scripts/ice_freeze_fx.gd")

const CookingFeedback = preload("res://scripts/enemy_cooking_feedback.gd")
const PUDDING_MODEL := preload("res://assets/story_enemies/lava_pudding.glb")
const POPCORN_MODEL := preload("res://assets/story_enemies/caramel_popcorn.glb")
const FLATBREAD_MODEL := preload("res://assets/story_enemies/volcanic_flatbread.glb")

@export var food_kind: FoodKind = FoodKind.DEFAULT

## 血量与 CH02_TRASH_HP 对齐（combat_balance.gd）。
@export var max_hp := 78.0
@export var move_speed := 3.0
@export var body_color := Color("8a3b2a")

# 数值照第一章的史莱姆
@export var attack_damage := 9.0
@export var attack_range := 1.35
@export var attack_cooldown := 1.0

var hp := 78.0
## 活动范围（世界坐标 xz）。出了这个矩形就回自己的位置。
var bounds := Rect2()
var home := Vector3.ZERO
var is_boss := false

var _player: Node3D
var _base_speed := 3.0
var _melee_timer := 0.0
var _food_visual: Node3D
var _food_scale := 1.0
var _attack_windup := 0.0
var _windup_left := 0.0
var _rush_left := 0.0
var _rush_direction := Vector3.ZERO
var _rush_hit := false
var _hop_phase := 0.0
## 琥珀：被冰封在糖浆里的敌人。下一次受击 ×1.5，然后壳碎。
var _amber_left := 0.0
## 冰封：冰沙弹第三发（强化弹）冻住的效果。不追、不出手，只能等它化开。
var _frozen_left := 0.0
## 冰晶外壳实例：冻着的时候挂在这里，化完自己 queue_free。
var _freeze_fx: Node3D

## 灼烧：烤肉串这类料理挂上来的持续伤害。按 0.5 秒一跳结算，
## 免得每帧刷一次受击音和闪白；两套敌人脚本都要有（见方案 §8.4）。
var _burn_left := 0.0
var _burn_tick := 0.0
var _burn_dps := 0.0
## 减速：咖喱饭泼中之后脚下发黏。自己记时间，不走 await（节点被清时定时器会悬空）
var _slow_left := 0.0
var _slow_strength := 0.0
## 头顶状态图标：只在灼烧/减速时亮，不挂血条（杂兵本来就不显示血量）
var _feedback: Node3D


func _ready() -> void:
	add_to_group(GROUP)
	# 玩家弹丸的 collision_mask 是 2（第一章敌人所在的层）。
	# 只放在层 1 的话，弹丸永远检测不到，会直接穿过去。
	# 层 1 保留给玩家/地形碰撞，层 2 给弹丸识别。
	collision_layer = 3
	_set_food_stats()
	hp = max_hp
	_base_speed = move_speed
	_build()
	_build_feedback()
	_find_player()
	home = global_position


## 头顶状态图标：只显示「灼烧 / 减速」这类玩家自己烤/泼上去的状态，
## 用 compact 模式不要名字和血条（史莱姆本来就不显示血量）。
func _build_feedback() -> void:
	var feedback := CookingFeedback.new()
	feedback.position.y = 1.75
	feedback.configure("", true)
	add_child(feedback)
	_feedback = feedback


func configure_bounds(rect: Rect2) -> void:
	bounds = rect
	home = global_position


func take_damage(amount: float, _knockback := Vector3.ZERO) -> void:
	if hp <= 0.0:
		return
	# 琥珀碎裂这一击自己就是 ×1.5，别再叠减速的 ×1.2：琥珀本来就会挂减速，
	# 两个乘在一起会变成 1.8 倍，玩家读不出「封住再敲」这个意思。
	var window := 1.0 if _amber_left > 0.0 else damage_window_mult()
	if _amber_left > 0.0:
		amount *= AMBER_BREAK_MULT
		_amber_left = 0.0
		_sfx("ice_crack")
	# 减速中的杂兵是「软目标」：咖喱饭泼上去之后整套连段都吃 ×1.2
	amount *= window
	hp -= amount
	_sfx("slime_hit")
	if hp <= 0.0:
		var magic := get_tree().get_first_node_in_group("chapter_two_magic_hud")
		if is_instance_valid(magic):
			magic.award_enemy_magic(12)
		_sfx("slime_die")
		died.emit()
		queue_free()


## 声音挂到父节点：自己随 queue_free 消失时，播放器不能跟着被砍掉
func _sfx(id: String) -> void:
	var host := get_parent()
	if host == null or not is_instance_valid(host):
		return
	AUDIO.play_3d(host, id, global_position, -9.0, 26.0)


## 减速：按时间记状态，不再用 await 定时器（敌人被 queue_free 时定时器会悬空，
## 而且「现在是不是被减速」要有地方查——咖喱饭的 ×1.2 靠它）。
func apply_slow(strength: float, duration: float) -> void:
	if hp <= 0.0:
		return
	_slow_strength = maxf(_slow_strength, clampf(strength, 0.0, 0.9))
	_slow_left = maxf(_slow_left, duration)
	move_speed = maxf(0.6, _base_speed * (1.0 - _slow_strength))


func is_slowed() -> bool:
	return _slow_left > 0.0


func is_burning() -> bool:
	return _burn_left > 0.0


## 这一下能打进去多少倍：减速中的杂兵 ×1.2（方案 §3.6）。
## 灼烧每跳也走 take_damage，所以「先泼咖喱再烤肉」是叠着吃的。
func damage_window_mult() -> float:
	return SLOW_WINDOW_MULT if _slow_left > 0.0 else 1.0


func _tick_slow(delta: float) -> void:
	if _slow_left <= 0.0:
		return
	_slow_left = maxf(0.0, _slow_left - delta)
	if _slow_left <= 0.0:
		_slow_strength = 0.0
		move_speed = _base_speed


## 头顶只报玩家自己造成的那两种状态，优先级：灼烧 > 减速
func _update_feedback() -> void:
	if _feedback == null or not is_instance_valid(_feedback):
		return
	if _burn_left > 0.0:
		_feedback.call("update_status", "灼烧", Color("ffa468"), "burn", -1.0)
	elif _slow_left > 0.0:
		_feedback.call("update_status", "减速", Color("ffcf8a"), "sticky", -1.0)
	else:
		_feedback.call("update_status", "", Color.WHITE)


## 冰沙打在糖浆上：被一起封进琥珀。停手、停脚，下一次受击吃 1.5 倍后碎开。
## 章二的杂兵走的是这套脚本，不是 scenes/enemy.tscn，所以两边都要实现，
## 否则糖浆在仓库和返程线上等于没有对敌效果。
func apply_amber(duration: float, strength := 0.6) -> void:
	if hp <= 0.0:
		return
	_amber_left = maxf(_amber_left, duration)
	_windup_left = 0.0
	_rush_left = 0.0
	apply_slow(strength, duration)
	_sfx("ice_crack")
	_flash_amber()


func amber_active() -> bool:
	return _amber_left > 0.0


## 冰沙弹第三发（强化弹）命中：整个冻住。
## 章二杂兵走的是这套脚本，所以和 enemy.gd 各实现一份——否则火山里第三发等于白攒。
func freeze(duration := 2.0, play_sound := true) -> void:
	if hp <= 0.0 or not is_inside_tree():
		return
	_frozen_left = maxf(_frozen_left, duration)
	_windup_left = 0.0
	_rush_left = 0.0
	_show_freeze_shell(_frozen_left)
	if play_sound:
		CombatSfx.play_ice_freeze(get_parent(), global_position)


## 外壳只做一层：连冻两次时把旧壳重新崩一下、融化计时推回去，而不是叠两只壳。
func _show_freeze_shell(duration: float) -> void:
	if is_instance_valid(_freeze_fx):
		_freeze_fx.call("refresh", duration, true)
		return
	var fx := IceFreezeFx.new()
	fx.name = "IceFreezeFx"
	add_child(fx)
	fx.call("setup", self, duration)
	_freeze_fx = fx

## 灼烧：每秒 dps 点，持续 seconds 秒。重复挂取更高的一档，不叠加层数。
func apply_burn(dps: float, seconds: float) -> void:
	if hp <= 0.0:
		return
	_burn_dps = maxf(_burn_dps, dps)
	_burn_left = maxf(_burn_left, seconds)
	# 第一跳要等半秒：挂上就立刻跳一次会让「这一次挨了多少」变成伤害 + 一跳灼烧
	_burn_tick = maxf(_burn_tick, 0.5)


func _tick_burn(delta: float) -> void:
	if _burn_left <= 0.0:
		return
	_burn_left = maxf(0.0, _burn_left - delta)
	_burn_tick -= delta
	if _burn_left <= 0.0:
		_burn_dps = 0.0
		return
	if _burn_tick > 0.0:
		return
	_burn_tick = 0.5
	take_damage(_burn_dps * 0.5)


func _flash_amber() -> void:
	if not is_instance_valid(_food_visual):
		return
	var tween := create_tween()
	_food_visual.scale = Vector3.ONE * 1.06
	tween.tween_property(_food_visual, "scale", Vector3.ONE, 0.22)


func _physics_process(delta: float) -> void:
	_melee_timer = maxf(0.0, _melee_timer - delta)
	_amber_left = maxf(0.0, _amber_left - delta)
	_tick_burn(delta)
	_tick_slow(delta)
	_update_feedback()
	if hp <= 0.0:
		return
	_frozen_left = maxf(0.0, _frozen_left - delta)
	if _frozen_left > 0.0:
		# 被第三发冰沙冻住：只吃重力，不追、不转、不出手。
		velocity.x = 0.0
		velocity.z = 0.0
		_windup_left = 0.0
		_rush_left = 0.0
		if not is_on_floor():
			velocity.y -= 18.0 * delta
		else:
			velocity.y = 0.0
		move_and_slide()
		_keep_in_bounds()
		return
	if _amber_left > 0.0:
		# 被琥珀封住：只受重力，不追、不转、不出手。交给玩家来敲。
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= 18.0 * delta
		else:
			velocity.y = 0.0
		move_and_slide()
		_keep_in_bounds()
		return
	if _player == null or not is_instance_valid(_player):
		_find_player()
		return

	# 玩家还在运输站里才追；退回走廊或生活区就回自己的位置
	var target_pos := home
	var chasing := _player_in_bounds()
	if chasing:
		target_pos = _player.global_position

	var to := target_pos - global_position
	to.y = 0.0
	var distance := to.length()
	var player_distance := (_player.global_position - global_position).length()

	if not chasing:
		_windup_left = 0.0
		_rush_left = 0.0
	var stopped := chasing and (player_distance <= attack_range or _windup_left > 0.0)
	var rushing := _rush_left > 0.0
	if rushing:
		velocity.x = _rush_direction.x * 8.0
		velocity.z = _rush_direction.z * 8.0
	elif stopped:
		velocity.x = 0.0
		velocity.z = 0.0
		if distance > 0.05 and _windup_left <= 0.0:
			rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-12.0 * delta))
	elif distance > 0.05:
		var direction := to / distance
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-8.0 * delta))
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	_keep_in_bounds()
	if food_kind == FoodKind.DEFAULT:
		_try_melee()
	else:
		_update_food_attack(delta, chasing, rushing)
		_animate_food(delta)


func _set_food_stats() -> void:
	match food_kind:
		FoodKind.PUDDING:
			move_speed = 2.35
			attack_range = 1.6
			attack_cooldown = 1.5
			_attack_windup = 0.65
		FoodKind.POPCORN:
			move_speed = 3.4
			attack_range = 1.4
			attack_cooldown = 1.1
			_attack_windup = 0.34
		FoodKind.FLATBREAD:
			move_speed = 2.6
			attack_range = 3.1
			attack_cooldown = 1.8
			_attack_windup = 0.55


func _update_food_attack(delta: float, chasing: bool, rushing: bool) -> void:
	if not chasing:
		return
	if rushing:
		_rush_left = 0.0 if is_on_wall() else maxf(0.0, _rush_left - delta)
		if not _rush_hit:
			_rush_hit = _damage_player_in_range(1.35)
		return
	if _windup_left > 0.0:
		_windup_left = maxf(0.0, _windup_left - delta)
		if _windup_left > 0.0:
			return
		_melee_timer = attack_cooldown
		if food_kind == FoodKind.FLATBREAD:
			_rush_left = 0.44
			_rush_hit = false
		else:
			_damage_player_in_range(2.0 if food_kind == FoodKind.PUDDING else 1.55)
		return
	if _melee_timer <= 0.0 and is_on_floor() and _player_within(attack_range):
		var aim := _player.global_position - global_position
		aim.y = 0.0
		_rush_direction = aim.normalized() if aim.length_squared() > 0.001 else -basis.z
		rotation.y = atan2(-_rush_direction.x, -_rush_direction.z)
		_windup_left = _attack_windup


func _player_within(radius: float) -> bool:
	var offset := _player.global_position - global_position
	return absf(offset.y) < 1.4 and Vector2(offset.x, offset.z).length_squared() <= radius * radius


func _damage_player_in_range(radius: float) -> bool:
	if not _player_within(radius) or not _player.has_method("take_damage"):
		return false
	_player.take_damage(attack_damage)
	return true


func _animate_food(delta: float) -> void:
	_hop_phase += delta * 12.0
	var lift := 0.0
	var squash := 1.0
	if _windup_left > 0.0:
		var progress := 1.0 - _windup_left / _attack_windup
		squash = 1.0 - 0.24 * sin(progress * PI)
		if food_kind != FoodKind.FLATBREAD:
			lift = sin(progress * PI) * (0.62 if food_kind == FoodKind.PUDDING else 0.38)
	elif food_kind == FoodKind.POPCORN and Vector2(velocity.x, velocity.z).length_squared() > 0.1:
		lift = 0.17 * absf(sin(_hop_phase))
	_food_visual.position.y = lift
	_food_visual.scale = _food_scale * Vector3(1.0 + (1.0 - squash) * 0.4, squash, 1.0 + (1.0 - squash) * 0.4)


func _try_melee() -> void:
	if _player == null or not is_instance_valid(_player) or _melee_timer > 0.0:
		return
	var offset := _player.global_position - global_position
	offset.y = 0.0
	if offset.length() > attack_range:
		return
	_melee_timer = attack_cooldown
	if _player.has_method("take_damage"):
		_player.take_damage(attack_damage)


func _player_in_bounds() -> bool:
	if bounds.size == Vector2.ZERO:
		return true
	var p := _player.global_position
	return bounds.has_point(Vector2(p.x, p.z))


func _keep_in_bounds() -> void:
	if bounds.size == Vector2.ZERO:
		return
	var pos := global_position
	pos.x = clampf(pos.x, bounds.position.x + 0.7, bounds.end.x - 0.7)
	pos.z = clampf(pos.z, bounds.position.y + 0.7, bounds.end.y - 0.7)
	global_position = pos


func _find_player() -> void:
	var scene := get_tree().current_scene
	if scene != null:
		_player = scene.find_child("CavePlayer", true, false) as Node3D


func _build() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.5
	if food_kind == FoodKind.POPCORN:
		capsule.radius = 0.50
		capsule.height = 1.1
	elif food_kind != FoodKind.DEFAULT:
		capsule.radius = 0.70
		capsule.height = 1.45
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = capsule.height * 0.5
	add_child(shape)
	if food_kind != FoodKind.DEFAULT:
		_build_food_visual()
		return

	var mesh := CapsuleMesh.new()
	mesh.radius = 0.45
	mesh.height = 1.5
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.position.y = 0.75
	var material := StandardMaterial3D.new()
	material.albedo_color = body_color
	material.roughness = 0.85
	body.material_override = material
	add_child(body)

	# 一小块暗红自发光：洞里要能一眼看出「那是敌人」
	var eye := SphereMesh.new()
	eye.radius = 0.12
	eye.height = 0.24
	var eye_node := MeshInstance3D.new()
	eye_node.mesh = eye
	eye_node.position = Vector3(0, 1.25, -0.36)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.3, 0.15)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.28, 0.12)
	glow.emission_energy_multiplier = 2.2
	eye_node.material_override = glow
	add_child(eye_node)


func _build_food_visual() -> void:
	var model: PackedScene
	match food_kind:
		FoodKind.PUDDING:
			model = PUDDING_MODEL
			_food_scale = 1.08
		FoodKind.POPCORN:
			model = POPCORN_MODEL
			_food_scale = 0.74
		FoodKind.FLATBREAD:
			model = FLATBREAD_MODEL
			_food_scale = 1.06
	_food_visual = model.instantiate() as Node3D
	_food_visual.name = "FoodModel"
	_food_visual.scale = Vector3.ONE * _food_scale
	add_child(_food_visual)


func reset_after_player_death() -> void:
	if hp <= 0.0:
		return
	hp = max_hp
	global_position = home
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	_melee_timer = 3.0
	_windup_left = 0.0
	_rush_left = 0.0
	_amber_left = 0.0
	_frozen_left = 0.0
	if is_instance_valid(_freeze_fx):
		_freeze_fx.queue_free()
		_freeze_fx = null

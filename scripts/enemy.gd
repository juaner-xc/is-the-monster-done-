extends CharacterBody3D


signal killed(experience_value: int, death_position: Vector3, was_boss: bool)

const ENEMY_PROJECTILE_SCENE: PackedScene = preload("res://scenes/enemy_projectile.tscn")
const FurnaceCombat = preload("res://scripts/furnace_combat.gd")
const FURNACE_SCENE: PackedScene = preload("res://scenes/bosses/gluttonous_oven.tscn")
const CookingFeedback = preload("res://scripts/enemy_cooking_feedback.gd")
const CombatSfx = preload("res://scripts/combat_sfx.gd")
const IceFreezeFx = preload("res://scripts/ice_freeze_fx.gd")
const COOKING_NAMES := {
	"swelling_dough": "膨胀面团怪",
	"mushroom": "喷孢蘑菇",
	"toast": "面包怪",
	"cargo_loader": "失控搬运机",
}
const SPORE_WINDUP := 0.85
const COOKING_UI_RANGE_SQ := 14.0 * 14.0
## 琥珀碎裂的那一记：1.5 倍，和「脆皮碎裂」同一档，玩家不用记两套数。
const AMBER_BREAK_MULT := 1.5
## 减速窗口：被减速的杂兵吃 ×1.2（两套敌人同一档，见方案 §3.6）
const SLOW_WINDOW_MULT := 1.2
# 按当前四个 GLB 的本地网格包围盒实测高度校准，保留状态图标与血条的净空。
const COOKING_HEAD_TOP := {"toast": 1.90, "mushroom": 1.83, "swelling_dough": 1.56, "cargo_loader": 1.04}

const STORY_MODELS := {
	"cargo_loader": ["res://assets/story_enemies/cargo_loader.glb", 0.418],
	"swelling_dough": ["res://assets/story_enemies/swelling_dough.glb", 0.723],
	"mushroom": ["res://assets/story_enemies/spore_mushroom.glb", 0.88],
	"slime": ["res://assets/story_enemies/burnt_rice_bowl.glb", 0.838],
	"toast": ["res://assets/story_enemies/burnt_toast.glb", 0.95],
	"fork_imp": ["res://assets/story_enemies/fork_imp.glb", 0.80],
	"elite_cooker": ["res://assets/story_enemies/pressure_cooker.glb", 0.95],
}
const TYPE_DATA := {
	"cargo_loader": {"color": "b78e48", "damage": 13.0, "range": 1.7, "experience": 16, "scale": 1.7},
	"swelling_dough": {"color": "dbc482", "damage": 11.0, "range": 1.4, "experience": 12, "scale": 1.0},
	"slime": {"color": "82c95b", "damage": 9.0, "range": 1.35, "experience": 10, "scale": 0.7},
	"fork_imp": {"color": "d9685a", "damage": 13.0, "range": 1.25, "experience": 14, "scale": 0.85},
	"toast": {"color": "9a5b35", "damage": 10.0, "range": 8.0, "experience": 16, "scale": 0.62},
	"mushroom": {"color": "8f69b8", "damage": 8.0, "range": 4.2, "experience": 18, "scale": 1.08},
	"elite_cooker": {"color": "627b91", "damage": 19.0, "range": 1.7, "experience": 48, "scale": 0.95},
	"boss_furnace": {"color": "d83b2d", "damage": 20.0, "range": 2.25, "experience": 120, "scale": 3.9},
}

const ALERT_RADIUS := 11.0
const DISENGAGE_RADIUS := 18.0
const HOME_LEASH := 24.0
const HOME_ARRIVE_RADIUS := 0.18

enum HuntState { IDLE, CHASING, RETURNING }

var home_position := Vector3.INF
var _hunt_state := HuntState.IDLE
var target: Node3D
var enemy_type := "slime"
var max_health := 50.0
var health := 50.0
var move_speed := 2.6
var attack_damage := 10.0
var attack_range := 1.35
var attack_cooldown := 0.0
var special_cooldown := 1.5
var experience_value := 12
var is_boss := false
var slow_multiplier := 1.0
var slow_time := 0.0
## 灼烧：章二烤肉串这类料理挂上来的持续伤害，0.5 秒一跳。
## 章二杂兵走 ch02_enemy.gd，仓库搬运机和第三章走这一套，两条都要实现。
var _burn_left := 0.0
var _burn_tick := 0.0
var _burn_dps := 0.0
var knockback_velocity := Vector3.ZERO
var windup_time := 0.0
var _windup_duration := 1.0
var dash_time := 0.0
var dash_direction := Vector3.ZERO
var body_material: StandardMaterial3D
var body_mesh: MeshInstance3D
var telegraph: MeshInstance3D
var gravity := 24.0
var furnace_visual: Node3D
var story_model: Node3D
var story_model_base_y := 0.0
var _wobble_time := 0.0
var dead := false
var tutorial_toast := false
var furnace_collision: CollisionShape3D
var furnace_brain: Node3D
var _cooking_feedback: CookingFeedback
var _frozen_left := 0.0
## 这次冰封原本多长，只用来画状态条（面团 2.5s，第三发 2.0s）。
var _frozen_total := 2.5
## 冰晶外壳实例：冻着的时候挂在这里，化完自己 queue_free。
var _freeze_fx: Node3D
var _stagger_left := 0.0
## 琥珀：踩在糖浆上被冰封住的敌人。不行动、吃亏一记重击，是糖浆唯一的对敌价值。
var _amber_left := 0.0
var _spore_windup_left := 0.0
var _wok_reaction_cooldown := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("enemies")
	collision_layer = 2
	collision_mask = 17 # World plus the player-passable shelter doorway barrier.
	_build_body()


func setup(player_target: Node3D, health_value: float, speed_value: float, kind: String = "slime") -> void:
	target = player_target
	enemy_type = kind if TYPE_DATA.has(kind) else "slime"
	is_boss = enemy_type == "boss_furnace"
	max_health = health_value
	health = max_health
	move_speed = speed_value
	var data: Dictionary = TYPE_DATA[enemy_type]
	attack_damage = float(data["damage"])
	attack_range = float(data["range"])
	experience_value = int(data["experience"])
	scale = Vector3.ONE * float(data["scale"])
	if is_boss and furnace_visual == null:
		_install_furnace_visual()
	if body_material != null:
		body_material.albedo_color = Color(String(data["color"]))
		body_material.emission = body_material.albedo_color * 0.12
	if STORY_MODELS.has(enemy_type):
		_install_story_model(STORY_MODELS[enemy_type])
	if COOKING_NAMES.has(enemy_type):
		_cooking_feedback = CookingFeedback.new()
		# 头顶 UI 的世界高度不随怪物大小改变，状态条也不压住模型。
		_cooking_feedback.position.y = float(COOKING_HEAD_TOP[enemy_type]) + 0.66 / scale.y
		_cooking_feedback.scale = Vector3.ONE / scale.y
		add_child(_cooking_feedback)
		_cooking_feedback.configure(COOKING_NAMES[enemy_type])
		_cooking_feedback.hide()
	if enemy_type == "toast" and body_mesh != null:
		body_mesh.rotation_degrees.z = 90.0
	if enemy_type in ["elite_cooker", "boss_furnace"]:
		body_material.metallic = 0.55
		body_material.roughness = 0.35
	if is_boss:
		furnace_brain = FurnaceCombat.new()
		add_child(furnace_brain)
		furnace_brain.initialize(self, target)


func _process(delta: float) -> void:
	if _cooking_feedback != null and not dead:
		_update_cooking_feedback()
	# The rice bowl has no legs: while moving it scoots on its rounded foot,
	# rocking side to side, bobbing slightly and leaning into its run.
	if enemy_type != "slime" or not is_instance_valid(story_model) or dead:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed > 0.15:
		_wobble_time += delta * (7.0 + speed * 1.6)
		var roll := clampf(0.03 + speed * 0.012, 0.0, 0.085)
		story_model.rotation.z = sin(_wobble_time) * roll
		story_model.rotation.x = -clampf(speed * 0.035, 0.0, 0.09) + sin(_wobble_time * 2.0) * roll * 0.35
		story_model.position.y = story_model_base_y + absf(sin(_wobble_time)) * 0.035
	else:
		story_model.rotation.z = lerpf(story_model.rotation.z, 0.0, delta * 10.0)
		story_model.rotation.x = lerpf(story_model.rotation.x, 0.0, delta * 10.0)
		story_model.position.y = lerpf(story_model.position.y, story_model_base_y, delta * 10.0)


func _physics_process(delta: float) -> void:
	_tick_burn(delta)
	if target == null or not is_instance_valid(target):
		velocity = Vector3.ZERO
		return
	if dead:
		return
	if is_boss and is_instance_valid(furnace_brain):
		furnace_brain.tick(delta)
		_apply_gravity(delta)
		move_and_slide()
		return
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	special_cooldown = maxf(0.0, special_cooldown - delta)
	_frozen_left = maxf(0.0, _frozen_left - delta)
	_stagger_left = maxf(0.0, _stagger_left - delta)
	_amber_left = maxf(0.0, _amber_left - delta)
	_wok_reaction_cooldown = maxf(0.0, _wok_reaction_cooldown - delta)
	if slow_time > 0.0:
		slow_time -= delta
	else:
		slow_multiplier = 1.0

	var to_target := target.global_position - global_position
	to_target.y = 0.0
	var distance := to_target.length()
	var sheltered := target.has_meta("snow_shelter") or target.has_meta("snow_town_safe")
	if _frozen_left > 0.0 or _stagger_left > 0.0:
		velocity.x = knockback_velocity.x
		velocity.z = knockback_velocity.z
		knockback_velocity = knockback_velocity.move_toward(Vector3.ZERO, delta * 12.0)
		_apply_gravity(delta)
		move_and_slide()
		return
	if home_position.is_finite():
		if not _update_hunt(delta, distance, sheltered):
			return
	elif not is_boss and sheltered:
		_spore_windup_left = 0.0
		velocity = Vector3.ZERO
		_apply_gravity(delta)
		move_and_slide()
		return
	if distance > 0.05:
		look_at(global_position + to_target, Vector3.UP)
	if is_instance_valid(furnace_visual):
		var charge := clampf(1.0 - special_cooldown / 0.65, 0.0, 1.0)
		furnace_visual.set_motion(Vector2(velocity.x, velocity.z).length(), charge)

	if _process_dash_state(delta):
		_apply_gravity(delta)
		move_and_slide()
		return

	match enemy_type:
		"fork_imp", "cargo_loader", "swelling_dough":
			_process_fork_imp(to_target, distance)
		"toast":
			if tutorial_toast:
				_process_chaser(to_target, distance)
			else:
				_process_toast(to_target, distance)
		"mushroom":
			_process_mushroom(to_target, distance, delta)
		"elite_cooker":
			_process_elite(to_target, distance)
		"boss_furnace":
			_process_boss(to_target, distance)
		_:
			_process_chaser(to_target, distance)

	_apply_gravity(delta)
	velocity += knockback_velocity
	knockback_velocity = knockback_velocity.move_toward(Vector3.ZERO, delta * 12.0)
	move_and_slide()


func threatens_spring_rest(hero: Node3D) -> bool:
	if dead or target != hero:
		return false
	var distance := Vector2(global_position.x - hero.global_position.x, global_position.z - hero.global_position.z).length()
	if absf(global_position.y - hero.global_position.y) > 2.2:
		return false
	if home_position.is_finite():
		return _hunt_state == HuntState.CHASING and distance <= DISENGAGE_RADIUS
	return distance <= ALERT_RADIUS

func set_home() -> void:
	home_position = global_position


func _update_hunt(delta: float, target_distance: float, sheltered: bool) -> bool:
	var to_home := home_position - global_position
	to_home.y = 0.0
	var home_distance := to_home.length()
	var can_reach_target_floor := absf(global_position.y - target.global_position.y) < 2.2
	if _hunt_state == HuntState.CHASING and (sheltered or not can_reach_target_floor or target_distance > DISENGAGE_RADIUS or home_distance > HOME_LEASH):
		_hunt_state = HuntState.RETURNING
		windup_time = 0.0
		dash_time = 0.0
		_spore_windup_left = 0.0
		knockback_velocity = Vector3.ZERO
		telegraph.hide()

	if _hunt_state == HuntState.IDLE and not sheltered and can_reach_target_floor and target_distance <= ALERT_RADIUS:
		_hunt_state = HuntState.CHASING
	if _hunt_state == HuntState.CHASING:
		return true

	velocity = Vector3.ZERO
	if _hunt_state == HuntState.RETURNING:
		if home_distance <= HOME_ARRIVE_RADIUS:
			_hunt_state = HuntState.IDLE
		else:
			look_at(global_position + to_home, Vector3.UP)
			velocity = to_home.normalized() * minf(move_speed, home_distance / delta)
	_apply_gravity(delta)
	move_and_slide()
	return false


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = -0.8
	else:
		velocity.y -= gravity * delta


func _process_chaser(to_target: Vector3, distance: float) -> void:
	velocity = to_target.normalized() * move_speed * slow_multiplier if distance > attack_range else Vector3.ZERO
	_try_melee_attack(distance, 1.0)


func _process_fork_imp(to_target: Vector3, distance: float) -> void:
	if special_cooldown <= 0.0 and distance < 11.0:
		var charge_time := 0.85 if enemy_type == "cargo_loader" and not target.has_meta("opening_combat") else 0.48
		_begin_dash(to_target, charge_time)
		return
	velocity = to_target.normalized() * move_speed * slow_multiplier if distance > attack_range else Vector3.ZERO
	_try_melee_attack(distance, 1.15)


func _process_toast(to_target: Vector3, distance: float) -> void:
	if distance < 5.5:
		velocity = -to_target.normalized() * move_speed * 0.75 * slow_multiplier
	elif distance > 8.5:
		velocity = to_target.normalized() * move_speed * slow_multiplier
	else:
		velocity = Vector3.ZERO
	if special_cooldown <= 0.0 and distance < 12.0:
		special_cooldown = 1.8
		_fire_projectile(to_target.normalized(), 10.0, Color("e78b45"), 9.5)


func _process_mushroom(to_target: Vector3, distance: float, delta: float) -> void:
	if _spore_windup_left > 0.0:
		velocity = Vector3.ZERO
		_spore_windup_left = maxf(0.0, _spore_windup_left - delta)
		if _spore_windup_left == 0.0:
			special_cooldown = 2.8
			_spawn_pulse(Color(0.62, 0.34, 0.76, 0.55), 4.4)
			if distance <= 4.4 and target.has_method("take_damage"):
				target.take_damage(attack_damage)
		return
	velocity = to_target.normalized() * move_speed * slow_multiplier if distance > 4.0 else Vector3.ZERO
	if special_cooldown <= 0.0 and distance <= 4.2:
		_spore_windup_left = SPORE_WINDUP


func _process_elite(to_target: Vector3, distance: float) -> void:
	if special_cooldown <= 0.0 and distance < 13.0:
		_begin_dash(to_target, 0.75)
		return
	velocity = to_target.normalized() * move_speed * slow_multiplier if distance > attack_range else Vector3.ZERO
	_try_melee_attack(distance, 0.85)


func _process_boss(_to_target: Vector3, _distance: float) -> void:
	# FurnaceCombat owns the fixed-pass cycle; normal enemies keep their behavior.
	pass


func _process_dash_state(delta: float) -> bool:
	if windup_time > 0.0:
		windup_time -= delta
		velocity = Vector3.ZERO
		telegraph.visible = true
		if windup_time <= 0.0:
			telegraph.visible = false
			dash_time = 0.42 if enemy_type == "fork_imp" else 0.62
		return true
	if dash_time > 0.0:
		dash_time -= delta
		velocity = dash_direction * move_speed * (4.2 if enemy_type == "fork_imp" else 4.8)
		if global_position.distance_to(target.global_position) <= attack_range + 0.45 and attack_cooldown <= 0.0:
			attack_cooldown = 1.0
			if target.has_method("take_damage"):
				target.take_damage(attack_damage)
		return true
	return false


func _begin_dash(to_target: Vector3, duration: float) -> void:
	dash_direction = to_target.normalized()
	windup_time = duration
	_windup_duration = duration
	special_cooldown = 3.2 if enemy_type == "fork_imp" else 4.4


func _try_melee_attack(distance: float, cooldown: float) -> void:
	if distance <= attack_range and attack_cooldown <= 0.0:
		attack_cooldown = cooldown
		if is_instance_valid(furnace_visual):
			furnace_visual.attack()
		if target.has_method("take_damage"):
			target.take_damage(attack_damage)


func _fire_projectile(direction: Vector3, damage: float, color: Color, speed: float) -> void:
	var projectile := ENEMY_PROJECTILE_SCENE.instantiate()
	get_tree().current_scene.add_child(projectile)
	projectile.configure(global_position + Vector3.UP * 0.8, direction, damage, speed, color)


var furnace_damage_gate := Callable()


func take_damage(amount: float, knockback: Vector3 = Vector3.ZERO) -> void:
	if dead or (furnace_damage_gate.is_valid() and not furnace_damage_gate.call()):
		return
	# 琥珀只吃不挨：被封住的这一记重击翻倍，然后壳就碎了。
	# 放在这里而不是各个 take_xxx_hit 里，锅、火圈、冰沙、翻炒四条路都吃得到。
	# 琥珀碎裂这一击不再叠减速窗口：琥珀本身就会挂减速，乘起来是 1.8 倍，读不出来。
	var window := 1.0 if _amber_left > 0.0 else damage_window_mult()
	if _amber_left > 0.0:
		amount *= AMBER_BREAK_MULT
		_amber_left = 0.0
		_show_cooking_reaction("琥珀碎裂")
	if is_boss and is_instance_valid(furnace_brain):
		furnace_brain.begin()
		amount *= furnace_brain.damage_multiplier()
	# 减速窗口：泼过咖喱的杂兵这一整套连段都吃 ×1.2（Boss 走上面 furnace_brain 那套）
	amount *= window
	health -= amount
	if _cooking_feedback != null:
		_cooking_feedback.update_health(health / max_health)
	if is_boss and is_instance_valid(furnace_brain) and furnace_brain.phase_two_enabled and not furnace_brain.phase_two_started and health <= max_health * 0.5:
		health = max_health * 0.5
		furnace_brain.start_phase_two()
	elif is_boss and is_instance_valid(furnace_brain) and furnace_brain.phase_two_started and not furnace_brain.phase_three_started and health <= max_health * 0.25:
		health = max_health * 0.25
		furnace_brain.start_phase_three()
	if is_instance_valid(furnace_visual):
		furnace_visual.hit()
	knockback.y = 0.0
	if not is_boss:
		knockback_velocity += knockback
	if body_material != null:
		var tween := create_tween()
		body_material.emission_enabled = true
		body_material.emission = Color.WHITE
		tween.tween_property(body_material, "emission", body_material.albedo_color * 0.12, 0.12)
	if is_instance_valid(story_model):
		# Story models hide the capsule body, so the white flash is invisible; pulse the model instead.
		var model_hit := create_tween()
		story_model.scale = Vector3.ONE * 1.07
		model_hit.tween_property(story_model, "scale", Vector3.ONE, 0.12)
	if health <= 0.0:
		dead = true
		if _cooking_feedback != null:
			_cooking_feedback.finish_defeat()
		if tutorial_toast:
			set_physics_process(false)
			set_deferred("collision_layer", 0)
			remove_from_group("enemies")
			var soften := create_tween()
			soften.tween_property(self, "scale:y", scale.y * 0.22, 0.3)
			soften.tween_callback(func():
				killed.emit(experience_value, global_position, false)
				queue_free())
			return
		if is_instance_valid(furnace_visual):
			var fallen := furnace_visual
			fallen.reparent(get_tree().current_scene, true)
			fallen.die()
			furnace_visual = null
		killed.emit(experience_value, global_position, is_boss)
		queue_free()


func apply_slow(strength: float, duration: float) -> void:
	slow_multiplier = minf(slow_multiplier, 1.0 - clampf(strength, 0.0, 0.8))
	slow_time = maxf(slow_time, duration)


## 冰沙弹第三发（强化弹）命中：把目标整个冻住。
## 和膨胀面团的冰封共用同一个 `_frozen_left`，所以不会多出一条互相打架的计时线；
## 冻结期间只吃重力和击退，不追人、不出招，等它自己化开。
## Boss 不吃冻结——千席宴炉/暴食烤炉靠边阀和相位打断，冻住它会让机制失效。
func freeze(duration := 2.0, play_sound := true) -> void:
	if dead or is_boss or health <= 0.0:
		return
	_frozen_left = maxf(_frozen_left, duration)
	_frozen_total = maxf(_frozen_left, 0.01)
	_cancel_charge()
	_spore_windup_left = 0.0
	_stagger_left = maxf(_stagger_left, 0.4)
	_show_cooking_reaction("冰封 · 第三发")
	# 用剩余冻结时长驱动外壳，而不是这一发的 duration：
	# 面团刚被冰沙封上 2.5 秒，接着又吃第三发时，壳不会提前半秒化掉。
	_show_freeze_shell(_frozen_left, true)
	if play_sound:
		CombatSfx.play_ice_freeze(get_parent(), global_position)


## 外壳只做一层：连冻两次时把旧壳重新崩一下、融化计时推回去，而不是叠两只壳。
func _show_freeze_shell(duration: float, replay_burst := true) -> void:
	if is_instance_valid(_freeze_fx):
		_freeze_fx.call("refresh", duration, replay_burst)
		return
	var fx := IceFreezeFx.new()
	fx.name = "IceFreezeFx"
	add_child(fx)
	fx.call("setup", self, duration)
	_freeze_fx = fx


func _melt_freeze_shell() -> void:
	if is_instance_valid(_freeze_fx):
		_freeze_fx.call("melt_now")
		_freeze_fx = null

## 这一下能打进去多少倍（方案 §3.6）：被减速的杂兵 ×1.2。
## 第一章的 Boss 用 furnace_brain.damage_multiplier() 那套窗口，不在这里叠。
func damage_window_mult() -> float:
	if is_boss:
		return 1.0
	return SLOW_WINDOW_MULT if slow_time > 0.0 else 1.0


func is_burning() -> bool:
	return _burn_left > 0.0


func is_slowed() -> bool:
	return slow_time > 0.0


## 灼烧：每秒 dps 点，持续 seconds 秒；重复挂取更高的一档，不叠层。
func apply_burn(dps: float, seconds: float) -> void:
	if dead:
		return
	_burn_dps = maxf(_burn_dps, dps)
	_burn_left = maxf(_burn_left, seconds)
	# 第一跳要等半秒：挂上就立刻跳一次会让「这一次挨了多少」变成伤害 + 一跳灼烧
	_burn_tick = maxf(_burn_tick, 0.5)


func _tick_burn(delta: float) -> void:
	if dead or _burn_left <= 0.0:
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


## 冰沙打在糖浆上：站在糖浆里的东西被一起封进琥珀。
## 冻结期间挪不动，且**下一次**受击吃 1.5 倍并被敲碎（见 take_damage）。
## 只给一次机会，所以玩家要么马上补刀，要么等它自己化开。
func apply_amber(duration: float, strength := 0.6) -> void:
	if dead:
		return
	_amber_left = maxf(_amber_left, duration)
	apply_slow(strength, duration)
	_stagger_left = maxf(_stagger_left, 0.55)
	_show_cooking_reaction("琥珀脆壳")


func amber_active() -> bool:
	return _amber_left > 0.0


func try_break_sugar_plate() -> bool:
	if dead or enemy_type != "cargo_loader" or dash_time <= 0.0:
		return false
	_cancel_charge()
	velocity = Vector3.ZERO
	_stagger_left = 1.2
	_show_cooking_reaction("硬糖碎裂 · 搬运机卡轴")
	return true


func take_ice_shot_hit(amount: float, knockback: Vector3, strength: float) -> void:
	if not dead:
		if is_boss and is_instance_valid(furnace_brain) and is_instance_valid(furnace_brain.phase_two):
			furnace_brain.phase_two.cool_with_ice()
		apply_slow(strength, 2.5)
		if enemy_type == "swelling_dough":
			# 第一次冰封才崩冰晶，后面每发只是把时间续上——不然连打会炸成一团白。
			var was_frozen := _frozen_left > 0.0
			_frozen_left = maxf(_frozen_left, 2.5)
			_frozen_total = maxf(_frozen_left, 0.01)
			_cancel_charge()
			_show_freeze_shell(_frozen_left, not was_frozen)
		elif enemy_type == "mushroom" and _spore_windup_left > 0.0:
			_spore_windup_left = 0.0
			special_cooldown = 3.0
			_stagger_left = 1.25
			_show_cooking_reaction("冰封孢子")
		elif enemy_type == "cargo_loader" and windup_time > 0.0:
			_cancel_charge()
			_stagger_left = 1.15
			_show_cooking_reaction("冷却卡轴")
	take_damage(amount, knockback)


func take_fire_ring_hit(amount: float, knockback: Vector3) -> void:
	if not dead and enemy_type == "swelling_dough" and _frozen_left > 0.0:
		_frozen_left = 0.0
		_melt_freeze_shell()
		_cancel_charge()
		_stagger_left = 0.7
		amount *= 1.5
		_show_cooking_reaction("脆皮碎裂")
	elif not dead and enemy_type == "mushroom" and _spore_windup_left > 0.0:
		_spore_windup_left = 0.0
		special_cooldown = 2.8
		_show_cooking_reaction("烘干孢子")
	take_damage(amount, knockback)


func take_wok_hit(amount: float, knockback: Vector3) -> void:
	if not dead and enemy_type == "toast" and _wok_reaction_cooldown <= 0.0:
		_wok_reaction_cooldown = 1.8
		_stagger_left = 0.6
		special_cooldown = maxf(special_cooldown, 1.15)
		amount *= 1.3
		_show_cooking_reaction("焦边回香")
	take_damage(amount, knockback)


func _cancel_charge() -> void:
	windup_time = 0.0
	dash_time = 0.0
	telegraph.hide()


func _show_cooking_reaction(message: String) -> void:
	if not is_instance_valid(_cooking_feedback): return
	_update_cooking_feedback()
	_cooking_feedback.show_reaction(message)


func _update_cooking_feedback() -> void:
	_cooking_feedback.visible = (
		is_instance_valid(target) and is_in_group("enemies")
		and target.global_position.distance_squared_to(global_position) <= COOKING_UI_RANGE_SQ
	)
	if not _cooking_feedback.visible:
		return
	if _amber_left > 0.0:
		_cooking_feedback.update_status("琥珀·下一击碎裂", Color("ffcf7a"), "shatter", _amber_left / 3.5)
	elif _frozen_left > 0.0:
		# 只有膨胀面团被冰封时是"可碎裂"（补一发火圈敲开）；
		# 其他敌人只是动不了，别给玩家一个敲得开的错觉。
		var frozen_label := "冰冻·可碎裂" if enemy_type == "swelling_dough" else "冰封·动不了"
		_cooking_feedback.update_status(frozen_label, Color("b7eaff"), "ice", _frozen_left / maxf(_frozen_total, 0.01))
	elif _spore_windup_left > 0.0:
		_cooking_feedback.update_status("蓄孢中", Color("e8b9ff"), "spore", _spore_windup_left / SPORE_WINDUP)
	elif enemy_type == "cargo_loader" and windup_time > 0.0:
		_cooking_feedback.update_status("冲锋蓄力", Color("ffce8d"), "charge", windup_time / maxf(_windup_duration, 0.01))
	elif enemy_type == "toast" and _wok_reaction_cooldown <= 0.0 and target.get("pan_heat") != null and target.pan_heat.has_wok_breath():
		_cooking_feedback.update_status("锅气·可回香", Color("ffe0a0"), "wok")
	elif _burn_left > 0.0:
		_cooking_feedback.update_status("灼烧", Color("ffa468"), "burn")
	elif slow_time > 0.0:
		_cooking_feedback.update_status("减速·可追击", Color("ffcf8a"), "sticky")
	else:
		_cooking_feedback.update_status("", Color.WHITE)


func _spawn_pulse(color: Color, radius: float) -> void:
	var pulse := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.035
	pulse.mesh = mesh
	pulse.position.y = 0.07
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pulse.material_override = material
	add_child(pulse)
	pulse.scale = Vector3(0.12, 1.0, 0.12)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(pulse, "scale", Vector3.ONE, 0.38)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.38)
	tween.chain().tween_callback(pulse.queue_free)


func _build_body() -> void:
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.55
	shape.height = 1.5
	collision.shape = shape
	collision.position.y = 0.75
	add_child(collision)
	furnace_collision = collision

	body_mesh = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.55
	mesh.height = 1.5
	body_mesh.mesh = mesh
	body_mesh.position.y = 0.75
	body_material = StandardMaterial3D.new()
	body_material.albedo_color = Color("89c453")
	body_material.roughness = 0.7
	body_material.emission_enabled = true
	body_material.emission = body_material.albedo_color * 0.12
	body_mesh.material_override = body_material
	add_child(body_mesh)

	var eye_material := StandardMaterial3D.new()
	eye_material.albedo_color = Color("1c1a1a")
	for x in [-0.2, 0.2]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.07
		eye_mesh.height = 0.14
		eye.mesh = eye_mesh
		eye.position = Vector3(x, 0.95, -0.5)
		eye.material_override = eye_material
		add_child(eye)

	telegraph = MeshInstance3D.new()
	var telegraph_mesh := CylinderMesh.new()
	telegraph_mesh.top_radius = 0.95
	telegraph_mesh.bottom_radius = 0.95
	telegraph_mesh.height = 0.025
	telegraph.mesh = telegraph_mesh
	telegraph.position.y = 0.03
	var telegraph_material := StandardMaterial3D.new()
	telegraph_material.albedo_color = Color(1.0, 0.12, 0.05, 0.45)
	telegraph_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	telegraph_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	telegraph.material_override = telegraph_material
	telegraph.visible = false
	add_child(telegraph)


func _install_story_model(data: Array) -> void:
	var packed := load(data[0]) as PackedScene
	if packed == null:
		return
	var model := packed.instantiate() as Node3D
	if model == null:
		return
	for child in get_children():
		if child is MeshInstance3D and child != telegraph:
			child.hide()
	model.name = "StoryEnemyModel"
	add_child(model)
	model.position.y = float(data[1])
	story_model = model
	story_model_base_y = model.position.y
	if enemy_type == "cargo_loader":
		var bounds := BoxShape3D.new()
		bounds.size = Vector3(1.55, 0.84, 1.05)
		furnace_collision.shape = bounds
		furnace_collision.position.y = 0.42
	elif enemy_type == "slime":
		# The bowl is much wider than the default capsule, so widen the hit volume to match.
		var bowl := CapsuleShape3D.new()
		bowl.radius = 0.85
		bowl.height = 1.5
		furnace_collision.shape = bowl
		furnace_collision.position.y = 0.75
	elif enemy_type == "toast":
		# A thin upright plate: a box reads far better than a capsule here.
		var plate := BoxShape3D.new()
		plate.size = Vector3(1.55, 1.85, 0.75)
		furnace_collision.shape = plate
		furnace_collision.position.y = 0.93
	elif enemy_type == "fork_imp":
		var imp := CapsuleShape3D.new()
		imp.radius = 0.62
		imp.height = 1.4
		furnace_collision.shape = imp
		furnace_collision.position.y = 0.65
	elif enemy_type == "elite_cooker":
		# The pot is a wide round belly; give it a matching fat capsule.
		var pot := CapsuleShape3D.new()
		pot.radius = 0.8
		pot.height = 1.9
		furnace_collision.shape = pot
		furnace_collision.position.y = 0.9


func _install_furnace_visual() -> void:
	# Ordinary enemy bodies remain unchanged; only the furnace gets the new model.
	body_mesh.hide()
	for child in get_children():
		if child is MeshInstance3D and child != telegraph:
			child.hide()
	var box := BoxShape3D.new()
	box.size = Vector3(1.65, 2.0, 1.25)
	furnace_collision.shape = box
	furnace_collision.position = Vector3(0.0, 1.0, 0.0)
	furnace_visual = FURNACE_SCENE.instantiate()
	add_child(furnace_visual)


func reset_after_player_death() -> void:
	if dead or is_boss:
		return
	health = max_health
	if home_position != Vector3.INF:
		global_position = home_position
		reset_physics_interpolation()
	_hunt_state = HuntState.IDLE
	velocity = Vector3.ZERO
	knockback_velocity = Vector3.ZERO
	windup_time = 0.0
	dash_time = 0.0
	_spore_windup_left = 0.0
	_amber_left = 0.0
	_frozen_left = 0.0
	_stagger_left = 0.0
	slow_time = 0.0
	slow_multiplier = 1.0
	attack_cooldown = 2.5
	special_cooldown = 3.0
	if is_instance_valid(telegraph):
		telegraph.hide()
	_melt_freeze_shell()

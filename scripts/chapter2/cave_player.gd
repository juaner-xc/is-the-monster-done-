class_name CavePlayer
extends CharacterBody3D

const HeroInput = preload("res://scripts/hero_input.gd")
const AUDIO = preload("res://scripts/chapter2/ch02_audio.gd")
const Syrup = preload("res://scripts/cooking_syrup.gd")
## 料理结算层（形状判定 / 倍率 / DoT / 防护）。这里只做转发，别把数值搬回玩家脚本。
const DishRules = preload("res://scripts/chapter2/dish_combat.gd")
const DishVisual = preload("res://scripts/chapter2/dish_fx.gd")
var unstuck := preload("res://scripts/player_unstuck.gd").new()
const JUMP_SPEED := 7.2
var travel_combat := false
var staff_mode := false
var pan_dish := ""
## 法杖里装的弹药。默认还是冰沙弹，火山篇的披萨 / 玉米饼装进来就换它。
var ammo_dish := "ice_shot"
## 近身 / 远程各两个槽：1、2 键切换。pan_dish 与 ammo_dish 永远是「手上生效的那一格」，
## 槽位只是两份书签，右键左键那边的调用口径因此不用改。
var pan_slots: Array[String] = ["", ""]
var ammo_slots: Array[String] = ["ice_shot", ""]
var pan_slot := 0
var ammo_slot := 0
var cooking := false
var input_latch := false
var timed: Dictionary = {}
var spicy_shots := 0
var crust_hits := 0
var damage_reduction := 0.0
var health_regeneration := 0.0
const FIRE_RING_WAVE = preload("res://scenes/fire_ring_effect.tscn")
var _jumping := false
## 右键的按下沿自己记：物理帧里 Input.is_action_just_pressed 不可靠
## （注入式输入在上一帧记下按下，物理帧已经翻页了），改成自己比上一帧的按住状态。
var _skill_held := false
## 脚步节流：跑起来约 0.42 秒一步
var _step_timer := 0.0

const PanHeat = preload("res://scripts/pan_heat.gd")
var pan_heat := PanHeat.new()
## 第二章专用玩家：移动、朝向、寻找最近可交互物并转发交互键。
## 模型、骨骼动作与装备表现同第一章共用，
## 左键挥锅、右键调味弹、Shift 水平旋身闪避、空格跳跃、镜头方向瞄准；但不含伤害、生命等战斗逻辑，
## 依旧与第一章 player.gd 完全解耦。

signal interact_focus_changed(target: Node)
signal interacted(target: Node)
signal attack_dish_missing(id: String)

const INTERACT_GROUP := "interactable"
const DEFAULT_RANGE := 2.5

## 奶蛙的冒险模型沿用原骨架，动作与装备由 HeroMotion 共用。
const NAILONG_MODEL_PATH := "res://assets/models/nailong_adventure.glb"
const NAILONG_FALLBACK_PATH := "res://assets/models/nailong_runner.glb"
const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectile.tscn")

## ---- 水平旋身闪避手感参数（与第一章 player.gd 一致）----
const DODGE_DURATION := 0.55      # 翻滚总时长，与 SpinDodge 动画长度一致
const DODGE_COOLDOWN := 0.90
const DODGE_IFRAME := 0.50        # 无敌时间，覆盖起跳到落地
const DODGE_JUMP_SPEED := 5.8     # 轻跃起速：身体直立完成水平转身后落地
const DODGE_SPEED_MULT := 3.2     # 起跳段水平速度倍率
const DODGE_MIN_LAND := 0.86      # 翻滚进度超过此比例后允许提前落地

## 挥锅与调味弹冷却（与第一章一致）
const ATTACK_COOLDOWN := 0.48
const SKILL_COOLDOWN := 0.62

var move_speed := 6.2
var gravity := 24.0
## 打开界面或过场时锁住移动与交互
var movement_locked := false
var camera: Camera3D
var visual_root: Node3D

var animation_player: AnimationPlayer
const HeroMotion = preload("res://scripts/hero_motion.gd")
var hero_motion: HeroMotion
var idle_clip: StringName
var run_clip: StringName
var dodge_clip: StringName
var pan_root: Node3D
var pan_tween: Tween
const DodgePresentation = preload("res://scripts/dodge_presentation.gd")
var dodge_presentation: DodgePresentation

var attack_cooldown := 0.0
var skill_cooldown := 0.0
var dodge_cooldown := 0.0
var dodge_time := 0.0
var dodge_direction := Vector3.ZERO
var dodge_side := 1.0 # 无左右输入时沿用上次侧闪方向，首次默认右侧
## 第二章没有伤害来源，计时仅与第一章保持同一套状态机
var invulnerable_time := 0.0
var dodge_invulnerable_time := 0.0
var projectile_damage := 30.0
var slow_strength := 0.0

# ---- 战斗：接口与第一章 player.gd 对齐 ----
signal health_changed(current: float, maximum: float)
signal defeated

var max_health := 100.0
var health := 100.0
# 数值直接对齐第一章 player.gd
var basic_damage := 18.0
var attack_radius := 2.35
var damage_multiplier := 1.0
var shake := Vector3.ZERO
var damage_cooldown := 0.0
## 死亡后回到哪里（熔岩即死用）
var respawn_point := Vector3.ZERO
var _health_fill: ColorRect
var _dish_label: Label
var _ammo_label: Label
var _dish_text := ""

var _focus: Node = null
var _locomotion_clip: StringName


func _ready() -> void:
	HeroInput.ensure()
	# 第一章的弹幕靠这个组认玩家，第二章必须同样入组
	add_to_group("player")
	_build_health_bar()
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	_ensure_input_actions()
	_build_body()
	dodge_presentation = DodgePresentation.new()
	add_child(dodge_presentation)
	dodge_presentation.setup(self, visual_root)
	pan_heat.volcano_hud = true
	pan_heat.cooling_rate = 3.0
	pan_heat.position = Vector3(0.52, 0.65, -0.42)
	pan_heat.bind_pan(hero_motion.wardrobe.pan if hero_motion != null else pan_root)
	pan_heat.burned.connect(_on_pan_burned)
	add_child(pan_heat)


func _physics_process(delta: float) -> void:
	pan_heat.tick(delta, not staff_mode)
	var skill_held := Input.is_action_pressed("main_skill")
	var skill_fresh := skill_held and not _skill_held
	_skill_held = skill_held
	if travel_combat and health > 0 and health_regeneration > 0 and health < max_health: heal(health_regeneration*delta)
	if health <= 0.0:
		return
	var recovery_allowed: bool = not movement_locked and not cooking and (camera == null or not camera.get("cinematic_locked"))
	if unstuck.tick(self, delta, is_on_floor() and dodge_time <= 0.0 and not is_on_wall(), recovery_allowed):
		_jumping = false
		dodge_time = 0.0
		dodge_invulnerable_time = 0.0
		invulnerable_time = 0.0
		dodge_presentation.cancel()
		_finish_dodge(false)
		if camera != null: camera.set("initialized", false)
		return
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	skill_cooldown = maxf(0.0, skill_cooldown - delta)
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	invulnerable_time = maxf(0.0, invulnerable_time - delta)
	dodge_invulnerable_time = maxf(0.0, dodge_invulnerable_time - delta)
	if movement_locked:
		dodge_presentation.cancel()
		# 打开界面时若正在翻滚，直接收尾，避免解锁后残留翻滚姿态
		if dodge_time > 0.0:
			dodge_time = 0.0
			_finish_dodge(false)
		velocity = Vector3.ZERO
		move_and_slide()
		_update_locomotion()
		return
	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var movement := Vector3(input_vector.x, 0.0, input_vector.y)
	if camera != null:
		var forward := -camera.global_basis.z
		forward.y = 0.0
		forward = forward.normalized()
		var right := camera.global_basis.x
		right.y = 0.0
		right = right.normalized()
		movement = right * input_vector.x - forward * input_vector.y

	# ---- 水平旋身闪避（Shift）----
	if Input.is_action_just_pressed("dodge") and dodge_cooldown <= 0.0 and dodge_time <= 0.0:
		_jumping = false
		pan_heat.adjust(-30.0)
		dodge_time = DODGE_DURATION
		dodge_cooldown = DODGE_COOLDOWN
		# Sideways relative to the camera; preserve a forward-facing combat stance.
		if absf(input_vector.x) > 0.1:
			dodge_side = signf(input_vector.x)
		var previous_heading := rotation.y
		var side_axis := Vector3.RIGHT
		rotation.y = 0.0 if camera == null else rotation.y
		if camera != null:
			side_axis = camera.global_basis.x
			var facing := -camera.global_basis.z
			facing.y = 0.0
			if facing.length_squared() > 0.001:
				rotation.y = atan2(-facing.x, -facing.z)
		side_axis.y = 0.0
		dodge_direction = side_axis.normalized() * dodge_side
		dodge_presentation.facing_offset = wrapf(previous_heading - rotation.y, -PI, PI)
		# 空中翻滚不再获得上升速度，避免下落中按闪避变成二段跳
		velocity.y = DODGE_JUMP_SPEED if is_on_floor() else velocity.y
		invulnerable_time = DODGE_IFRAME
		dodge_invulnerable_time = DODGE_IFRAME
		_play_dodge_visual()

	if Input.is_action_just_pressed("jump") and is_on_floor() and dodge_time <= 0.0:
		velocity.y = JUMP_SPEED
		_jumping = true

	if dodge_time > 0.0:
		dodge_time = maxf(0.0, dodge_time - delta)
		var progress := clampf(1.0 - dodge_time / DODGE_DURATION, 0.0, 1.0)
		# 位移曲线：起跳段最快，展体落地时收力
		var mult := lerpf(DODGE_SPEED_MULT, 0.9, smoothstep(0.30, 1.0, progress))
		velocity.x = dodge_direction.x * move_speed * mult
		velocity.z = dodge_direction.z * move_speed * mult

	else:
		velocity.x = movement.x * move_speed
		velocity.z = movement.z * move_speed
	# 翻滚期间不贴地，否则起跳初速会被同帧覆盖成 -0.8
	if is_on_floor() and velocity.y <= 0.0 and dodge_time <= 0.0:
		velocity.y = -0.8
	else:
		velocity.y -= gravity * delta
	move_and_slide()
	if _jumping and is_on_floor() and velocity.y <= 0.0:
		_jumping = false
		if not dodge_presentation.active:
			dodge_presentation.land()
	if dodge_presentation.active:
		var progress := clampf(1.0 - dodge_time / DODGE_DURATION, 0.0, 1.0)
		dodge_presentation.advance(delta, progress)
		if dodge_time <= 0.0 or (progress >= DODGE_MIN_LAND and is_on_floor()):
			dodge_time = 0.0
			_finish_dodge(is_on_floor())
	else:
		dodge_presentation.advance(delta, 1.0)
	if dodge_time <= 0.0:
		_update_facing(movement, delta)
	_update_locomotion()
	_update_focus()

	if travel_combat:
		_tick_kitchen(delta)
	else:
		input_latch = input_latch and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	_update_cooking_weapon(delta)
	if cooking or input_latch:
		return
	if health > 0.0 and dodge_time <= 0.0 and pan_heat.wash_left <= 0.0 and Input.is_action_pressed("basic_attack") and attack_cooldown <= 0.0:
		attack_cooldown = 0.48
		if staff_mode:
			# 法杖：远程弹药按章二的配方表发，冰沙弹只是其中一种
			if ammo_dish.is_empty():
				if Input.is_action_just_pressed("basic_attack"):
					attack_dish_missing.emit("ammo_empty")
			elif DishRules.is_ammo(ammo_dish):
				if spend_dish(ammo_dish):
					_fire_dish_ammo(ammo_dish)
				elif Input.is_action_just_pressed("basic_attack"):
					attack_dish_missing.emit(ammo_dish)
			elif spend_dish("ice_shot"):
				_fire_projectile(true)
			elif Input.is_action_just_pressed("basic_attack"):
				attack_dish_missing.emit("ice_shot")
		else:
			_basic_attack()
	if health > 0.0 and dodge_time <= 0.0 and pan_heat.wash_left <= 0.0 and Input.is_action_pressed("main_skill") and skill_cooldown <= 0.0:
		skill_cooldown = 0.62
		if staff_mode:
			return
		if pan_dish == Syrup.SYRUP_DISH:
			if skill_fresh:
				_pour_syrup()
			return
		if pan_dish == "fire_ring":
			if spend_dish("fire_ring"):
				_cast_cooking_fire_ring()
			elif skill_fresh:
				attack_dish_missing.emit("fire_ring")
			return
		# 空锅：只允许借锅气烧身边的机关（冻结货梯、冷却矿脉这些），
		# 不再白送一发三十点伤害的弹体。
		if pan_dish.is_empty():
			if not _try_terrain_fire_ring() and skill_fresh:
				attack_dish_missing.emit("")
			return
		# 近身料理：环（烤肉串）/ 扇形（咖喱饭），一份换一次
		if DishRules.is_melee(pan_dish):
			if spend_dish(pan_dish):
				_cast_dish(pan_dish)
			elif skill_fresh:
				attack_dish_missing.emit(pan_dish)
			return
		# 装了一道本章还没接进战斗的菜：直接说出来，不要静默吞掉玩家这一下。
		if skill_fresh:
			attack_dish_missing.emit(pan_dish)


func _process(delta: float) -> void:
	_update_footsteps(delta)
	if movement_locked:
		return
	if Input.is_action_just_pressed("interact"):
		_try_interact()


## 脚步：落地、没在闪避、水平速度够快才响；pitch 抖动出四个变体的错觉
func _update_footsteps(delta: float) -> void:
	if movement_locked or not is_on_floor() or dodge_time > 0.0 or health <= 0.0:
		_step_timer = 0.0
		return
	if Vector2(velocity.x, velocity.z).length() < 1.2:
		_step_timer = 0.0
		return
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = 0.42
		AUDIO.play_step(self, global_position, -17.0)


func _try_interact() -> void:
	var target := _focus
	if target == null or not is_instance_valid(target) or not target.has_method("interact"):
		return
	# 先解除锁定：食材会在 interact 内自我释放，否则同一帧内连按会重复拾取同一份
	_focus = null
	interact_focus_changed.emit(null)
	target.interact(self)
	interacted.emit(target)
	_update_focus()


## 找出范围内最近的可交互物；变化时才广播，供 HUD 显示提示
func _update_focus() -> void:
	var best: Node = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(INTERACT_GROUP):
		if node == null or not is_instance_valid(node) or not (node is Node3D):
			continue
		# 刚被拾取的食材只是排队删除，本帧仍在组里；不排除会导致同一份被重复拾取
		if node.is_queued_for_deletion():
			continue
		var spatial := node as Node3D
		var limit := DEFAULT_RANGE
		if "interact_range" in spatial:
			limit = float(spatial.get("interact_range"))
		var distance := global_position.distance_to(spatial.global_position)
		if distance <= limit and distance < best_distance:
			best_distance = distance
			best = spatial
	if best != _focus:
		_focus = best
		interact_focus_changed.emit(_focus)


func get_focus() -> Node:
	return _focus


# ------------------------------------------------------------------ 动作
func _basic_attack() -> void:
	# 与第一章 player.gd 完全一致：同样的特效、半径、朝向阈值、击退与镜头震动
	_play_pan_swing()
	_spawn_action_flash(Color(1.0, 0.31, 0.08, 0.72), 1.5, 0.22)
	var forward := -global_transform.basis.z
	var hit_targets: Dictionary = {}
	var heat_damage := pan_heat.damage_scale()
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var enemy := node as Node3D
		if enemy == null:
			continue
		var offset: Vector3 = enemy.global_position - global_position
		offset.y = 0.0
		var reach := attack_radius + (1.25 if bool(enemy.get("is_boss")) else 0.0)
		if offset.length() <= reach and forward.dot(offset.normalized()) > -0.05:
			enemy.take_damage(basic_damage * damage_multiplier * heat_damage, offset.normalized() * 5.5)
			# 能源接给自己的锅之后，近战带冰雾残留：命中会减速。
			# 这样「强化」不是一句台词，是打法的实际变化。
			if not pan_heat.is_cold() and bool(Ch02State.get_flag("ch02.frost_upgrade", false)) and enemy.has_method("apply_slow"):
				enemy.call("apply_slow", 0.55, 2.6)
				_spawn_action_flash(Color(0.55, 0.82, 1.0, 0.5), 1.9, 0.3)
			hit_targets[enemy] = true
	var hit_count := hit_targets.size()
	pan_heat.stir(hit_count)
	if hit_count > 0:
		request_shake(minf(0.3, 0.11 + hit_count * 0.025), 0.14)


## 命中震动：把偏移交给第三人称相机（follow 的第三个参数）
func request_shake(strength: float, duration: float) -> void:
	var elapsed := 0.0
	while elapsed < duration:
		elapsed += get_process_delta_time()
		shake = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0),
				randf_range(-1.0, 1.0)) * strength
		await get_tree().process_frame
	shake = Vector3.ZERO


func _pour_syrup() -> void:
	Syrup.pour(self)


func _cast_cooking_fire_ring() -> void:
	_play_pan_swing()
	var wave := FIRE_RING_WAVE.instantiate()
	wave.heats_cooking_surfaces = true
	get_tree().current_scene.add_child(wave)
	wave.configure(global_position, basic_damage * meal_power(), 4.25, 0.45)
	for target in _terrain_heat_targets():
		target.receive_fire_ring()


## 近身料理：判定与伤害全交给 dish_combat，剧本演出交给 dish_fx。
## 这里只负责把两件事串起来：先算，再按算出来的落点演。
func _cast_dish(dish_id: String) -> void:
	var entry := DishRules.spec(dish_id)
	if entry.is_empty():
		return
	_play_pan_swing()
	DishVisual.melee_cast(self, dish_id)
	var result := DishRules.cast_melee(self, dish_id)
	var points: Array = result.get("points", [])
	DishVisual.melee_hit(self, dish_id, points)
	var hits := int(result.get("hits", 0))
	if hits > 0:
		request_shake(minf(0.32, 0.12 + hits * 0.03), 0.16)


## 远程料理：披萨一次三发、玉米饼一发穿透，弹道参数由 dish_combat 给。
func _fire_dish_ammo(dish_id: String) -> void:
	var info := DishRules.fire_ammo(self, dish_id)
	if info.is_empty():
		return
	play_hero_action(&"Cast")
	DishVisual.ammo_cast(self, dish_id)
	var muzzle := global_position + Vector3.UP * 0.75
	var forward := _aim_direction()
	var shots := int(info["shots"])
	var spread := deg_to_rad(float(info["spread"]))
	for i in shots:
		var angle := 0.0 if shots <= 1 else spread * (float(i) - float(shots - 1) * 0.5)
		var direction := forward.rotated(Vector3.UP, angle)
		var projectile := PROJECTILE_SCENE.instantiate()
		get_tree().current_scene.add_child(projectile)
		projectile.configure(muzzle + direction * 0.9, direction, float(info["damage"]), float(info["slow"]), false)
		if int(info["pierce"]) > 1 and projectile.has_method("set_pierce"):
			projectile.set_pierce(int(info["pierce"]))
		if projectile.has_method("set_dish"):
			projectile.set_dish(dish_id)


func _fire_projectile(cooking_ice := false) -> void:
	var heat_damage := meal_power() if cooking_ice else pan_heat.damage_scale()
	var wok_breath := not cooking_ice and pan_heat.has_wok_breath()
	if wok_breath:
		_spawn_action_flash(Color("ffbb59"), 1.7, 0.27)
	if not cooking_ice: pan_heat.adjust(-18.0)
	play_hero_action(&"Cast")
	_spawn_action_flash(Color(0.44, 0.82, 1.0, 0.42), 0.52, 0.16)
	var projectile := PROJECTILE_SCENE.instantiate()
	get_tree().current_scene.add_child(projectile)
	var muzzle := global_position + Vector3.UP * 0.75
	var forward := -global_transform.basis.z
	var environmental_ice := false
	if cooking_ice:
		forward = _aim_direction()
	else:
		# 旧版第二章的右键调味弹在冷却矿脉前可转为冰沙弹；其他区域仍然原样。
		var ore := _warehouse_ice_target(forward)
		if ore != null:
			forward = (ore.global_position - muzzle).normalized()
			environmental_ice = true
	projectile.configure(
		muzzle + forward * (0.52 if cooking_ice else 1.0),
		forward,
		projectile_damage * heat_damage,
		0.4 if cooking_ice or environmental_ice else slow_strength,
		wok_breath
	)



## Local environmental aim assist; never alters projectiles elsewhere in the volcano.
func _warehouse_ice_target(forward: Vector3) -> Node3D:
	var flat := Vector3(forward.x, 0, forward.z).normalized()
	var best: Node3D
	var best_score := 0.76
	for node in get_tree().get_nodes_in_group("ch02_warehouse_ice_targets"):
		if not node is Node3D:
			continue
		var offset: Vector3 = node.global_position - global_position
		offset.y = 0.0
		if offset.length() > 7.0 or offset.length() < 1.3:
			continue
		var score := flat.dot(offset.normalized())
		if score > best_score:
			best_score = score
			best = node
	return best

## 洞窟右键在热机关附近释放爆炒火圈。
func _terrain_heat_targets() -> Array[Node3D]:
	var nearby: Array[Node3D] = []
	for target in get_tree().get_nodes_in_group("ch02_terrain_heat_targets"):
		if target is Node3D and target.global_position.distance_to(global_position) <= 4.25:
			nearby.append(target)
	return nearby

func _try_terrain_fire_ring() -> bool:
	var targets := _terrain_heat_targets()
	if targets.is_empty():
		return false
	_play_pan_swing()
	var wave := FIRE_RING_WAVE.instantiate()
	get_tree().current_scene.add_child(wave)
	wave.configure(global_position, 0.0, 4.25, 0.45, true)
	pan_heat.adjust(-18.0)
	for target in targets:
		target.receive_fire_ring()
	return true

# ------------------------------------------------------------------ 瞄准
## 远程攻击方向：准星附近有敌人就直接打它胸口（8° 内轻微吸附），
## 否则以准星射出的射线命中的地形/墙体为准，打空则沿视线飞出。
## 旧写法取“相机前方 40 米处”，相机俯角会把该点算到地下，
## 冰矛飞几米就钻进地底，只剩贴脸能打中。
func _aim_direction() -> Vector3:
	var muzzle := global_position + Vector3.UP * 0.75
	var flat := -global_transform.basis.z
	flat.y = 0.0
	flat = flat.normalized() if flat.length_squared() > 0.001 else Vector3.FORWARD
	if camera == null:
		return flat
	var view_dir := -camera.global_basis.z
	var hit := Syrup.aimed_hit(self, camera)
	if not hit.is_empty() and hit.collider.collision_layer == Syrup.ICE_TARGET_LAYER:
		return muzzle.direction_to(hit.position)
	var best_point := Vector3.ZERO
	var best_angle := deg_to_rad(8.0)
	for node in get_tree().get_nodes_in_group("enemies"):
		var body := node as Node3D
		if body == null or not is_instance_valid(body):
			continue
		var chest := body.global_position + Vector3.UP * 0.75 * body.global_basis.get_scale().y
		var to_chest := chest - camera.global_position
		if to_chest.length() > 45.0 or to_chest.length_squared() < 0.01:
			continue
		var angle := view_dir.angle_to(to_chest.normalized())
		if angle < best_angle:
			best_angle = angle
			best_point = chest
	if best_angle < deg_to_rad(8.0):
		return (best_point - muzzle).normalized()
	var aim := camera.global_position - camera.global_basis.z * 60.0
	if not hit.is_empty():
		aim = hit.position
	var direction := aim - muzzle
	var planar := Vector3(direction.x, 0.0, direction.z)
	if planar.length() < 2.0:
		return flat
	return direction.normalized()


## 移动时朝移动方向转身；攻击或投掷时立刻对准镜头前方
func _update_facing(movement: Vector3, delta: float) -> void:
	var direction := movement
	var attacking := Input.is_action_pressed("basic_attack") or Input.is_action_pressed("main_skill")
	if attacking and camera != null:
		direction = -camera.global_basis.z
		direction.y = 0.0
	if direction.length_squared() > 0.01:
		var heading := atan2(-direction.x, -direction.z)
		rotation.y = heading if attacking else lerp_angle(rotation.y, heading, 1.0 - exp(-14.0 * delta))


# ------------------------------------------------------------------ 动画
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_V:
		if is_physics_processing() and not movement_locked and dodge_time <= 0.0 and play_hero_action(&"Wave"):
			if camera != null:
				var toward := camera.global_position - global_position
				rotation.y = atan2(-toward.x, -toward.z)
			get_viewport().set_input_as_handled()


func play_hero_action(clip: StringName) -> bool:
	return hero_motion != null and hero_motion.perform(clip)


func _configure_animation(model: Node) -> void:
	var motion := HeroMotion.new()
	if motion.setup(model as Node3D):
		hero_motion = motion
		animation_player = motion.player
		idle_clip = &"adventure/Idle"
		run_clip = &"adventure/Run"
		dodge_clip = &"adventure/SpinDodge"
		return
	animation_player = _find_animation_player(model)
	if animation_player == null:
		push_warning("CavePlayer: model has no AnimationPlayer")
		return
	for clip in animation_player.get_animation_list():
		var short_name := String(clip).get_slice("/", String(clip).get_slice_count("/") - 1)
		if short_name == "Idle":
			idle_clip = clip
		elif short_name == "Run":
			run_clip = clip
		elif short_name == "Backflip":
			dodge_clip = clip
		if short_name in ["Idle", "Run"]:
			animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		elif short_name == "Backflip":
			animation_player.get_animation(clip).loop_mode = Animation.LOOP_NONE
	_update_locomotion()


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


## 按水平速度在 Idle / Run 之间切换，跑动速度决定播放倍率
func _update_locomotion() -> void:
	if hero_motion != null:
		var vertical := 0.0 if is_on_floor() else velocity.y
		hero_motion.update(Vector2(velocity.x, velocity.z).length(), move_speed, vertical, false)
		return
	if animation_player == null:
		return
	if dodge_time > 0.0:
		return  # 后空翻期间由 Backflip 接管
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var next_clip := run_clip if horizontal_speed > 0.15 else idle_clip
	if next_clip != _locomotion_clip and not next_clip.is_empty():
		animation_player.play(next_clip, 0.16)
		_locomotion_clip = next_clip
	animation_player.speed_scale = clampf(horizontal_speed / move_speed, 0.65, 1.7) if next_clip == run_clip else 1.0


# ------------------------------------------------------------------ 构建
func _build_body() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	add_child(shape)

	visual_root = Node3D.new()
	visual_root.name = "NailongVisual"
	visual_root.position.y = 0.85
	add_child(visual_root)
	var model_resource := load(NAILONG_MODEL_PATH)
	if not (model_resource is PackedScene):
		model_resource = load(NAILONG_FALLBACK_PATH)
	if model_resource is PackedScene:
		var model: Node3D = (model_resource as PackedScene).instantiate()
		model.name = "NailongModel"
		model.scale = Vector3.ONE * 2.7
		model.position.y = -0.85
		# Blender -Y front exports as glTF +Z; Godot player forward is -Z.
		model.rotation.y = PI
		_strip_collisions(model)
		visual_root.add_child(model)
		_configure_skin_materials(model)
		_configure_animation(model)
	else:
		_build_fallback_visual()
	_build_pan()


## 与第一章同一套平底锅：锅本体 + 手柄，靠 Tween 摆动
func _build_pan() -> void:
	if hero_motion != null:
		return
	if visual_root == null:
		return
	pan_root = Node3D.new()
	pan_root.name = "Pan"
	pan_root.position = Vector3(0.52, -0.13, -0.42)
	var pan_material := StandardMaterial3D.new()
	pan_material.albedo_color = Color("34383d")
	pan_material.metallic = 0.7
	pan_material.roughness = 0.32
	var pan_bowl := MeshInstance3D.new()
	var pan_mesh := CylinderMesh.new()
	pan_mesh.top_radius = 0.31
	pan_mesh.bottom_radius = 0.27
	pan_mesh.height = 0.11
	pan_bowl.mesh = pan_mesh
	pan_bowl.material_override = pan_material
	pan_root.add_child(pan_bowl)
	var handle := MeshInstance3D.new()
	var handle_mesh := BoxMesh.new()
	handle_mesh.size = Vector3(0.13, 0.10, 0.55)
	handle.mesh = handle_mesh
	handle.position = Vector3(0.0, 0.0, 0.38)
	handle.material_override = pan_material
	pan_root.add_child(handle)
	visual_root.add_child(pan_root)


func _build_fallback_visual() -> void:
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.52
	capsule.height = 1.7
	body.mesh = capsule
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("ffd45f")
	material.roughness = 0.65
	body.material_override = material
	visual_root.add_child(body)


## 与第一章相同的顶点色和柔和边缘光。
func _configure_skin_materials(model: Node) -> void:
	for mesh_node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		for surface in mesh_instance.mesh.get_surface_count():
			var source := mesh_instance.get_active_material(surface)
			if source is StandardMaterial3D:
				var material := source.duplicate() as StandardMaterial3D
				material.vertex_color_use_as_albedo = true
				material.vertex_color_is_srgb = true
				material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
				material.metallic = 0.0
				material.roughness = 0.72
				material.metallic_specular = 0.29
				material.rim_enabled = true
				material.rim = 0.35
				material.rim_tint = 0.65
				material.clearcoat_enabled = false
				mesh_instance.set_surface_override_material(surface, material)


func _strip_collisions(model: Node) -> void:
	for child in model.find_children("*", "CollisionShape3D", true, false):
		child.queue_free()


# ------------------------------------------------------------------ 挥锅 / 翻滚表现
func _play_pan_swing() -> void:
	if hero_motion != null:
		play_hero_action(&"PanSwing")
		return
	if pan_root == null:
		return
	if pan_tween != null and pan_tween.is_running():
		pan_tween.kill()
	pan_root.rotation_degrees = Vector3(0.0, -55.0, 28.0)
	pan_tween = create_tween()
	pan_tween.tween_property(pan_root, "rotation_degrees", Vector3(0.0, 75.0, -38.0), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	pan_tween.tween_property(pan_root, "rotation_degrees", Vector3.ZERO, 0.16).set_trans(Tween.TRANS_CUBIC)


func _play_dodge_visual() -> void:
	if hero_motion != null:
		play_hero_action(&"SpinDodge")
	elif animation_player != null and not dodge_clip.is_empty():
		animation_player.play(idle_clip, 0.05, 1.0, false)
		_locomotion_clip = StringName()
	dodge_presentation.start(dodge_side)


func _finish_dodge(landed: bool) -> void:
	dodge_presentation.finish(landed)
	_locomotion_clip = StringName()
	if hero_motion != null:
		hero_motion.end_dodge()
	elif animation_player != null and not idle_clip.is_empty():
		animation_player.play(idle_clip, 0.12)


func _spawn_action_flash(color: Color, radius: float, duration: float, forward := NAN) -> void:
	var flash := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = radius
	disk.bottom_radius = radius
	disk.height = 0.035
	flash.mesh = disk
	# 不传 forward 时沿用旧规则：偏暖色的圈往前挪 0.75 米（近战在身前），冷色的落在脚下
	var offset := -0.75 if color.r > color.b else 0.0
	if not is_nan(forward):
		offset = forward
	flash.position = Vector3(0.0, 0.08, offset)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.material_override = material
	add_child(flash)
	flash.scale = Vector3(0.35, 1.0, 0.35)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash, "scale", Vector3.ONE, duration)
	tween.tween_property(material, "albedo_color:a", 0.0, duration)
	tween.chain().tween_callback(flash.queue_free)


# ------------------------------------------------------------------ 输入
## 第二章直接从洞窟场景启动时，game.gd 的动作注册不会执行；
## 这里补齐操作所需动作，已存在则原样保留（与第一章同一套按键）。
func _ensure_input_actions() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("dodge", KEY_SHIFT)
	_add_key_action("jump", KEY_SPACE)
	_add_key_action("interact", KEY_F)
	_add_mouse_action("basic_attack", MOUSE_BUTTON_LEFT)
	_add_mouse_action("main_skill", MOUSE_BUTTON_RIGHT)


func _add_key_action(action: StringName, keycode: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	InputMap.action_add_event(action, event)


func _add_mouse_action(action: StringName, button: MouseButton) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventMouseButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)


## 受伤：无敌帧内免疫（翻滚的无敌帧也走这里）
func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	if invulnerable_time > 0.0:
		if amount > 0.0 and dodge_time > 0.0 and dodge_invulnerable_time > 0.0:
			dodge_presentation.confirm_evade()
		return
	cooking=false
	if travel_combat and crust_hits > 0:
		amount *= 0.7
		crust_hits -= 1
	amount *= 1.0 - damage_reduction
	play_hero_action(&"Hurt")
	invulnerable_time = 0.35
	health = maxf(0.0, health - amount)
	health_changed.emit(health, max_health)
	_flash_damage()
	AUDIO.play_3d(self, "player_hurt", global_position, -7.0, 22.0)
	if health <= 0.0:
		_on_defeated()
	elif amount > 0.0:
		pan_heat.adjust(6.0)


## 熔岩、深渊这类「碰到就死」的伤害走这里，吃满血直接倒下
func kill_now() -> void:
	if health <= 0.0:
		return
	health = 0.0
	health_changed.emit(health, max_health)
	_on_defeated()


func heal(amount: float) -> void:
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)


## 白模阶段还没有真正的失败流程：原地倒下 1.2 秒，然后满血站起来。
## 以后接存档/关卡重开时，把这里换成真正的失败。
func _on_defeated() -> void:
	defeated.emit()
	movement_locked = true
	if _health_fill != null:
		_health_fill.color = Color(0.4, 0.05, 0.03)
	await get_tree().create_timer(1.2).timeout
	if respawn_point != Vector3.ZERO:
		global_position = respawn_point
		reset_physics_interpolation()
		velocity = Vector3.ZERO
	health = max_health
	invulnerable_time = 1.2
	health_changed.emit(health, max_health)
	movement_locked = false
	if _health_fill != null:
		_health_fill.color = Color(0.86, 0.36, 0.18)


func _flash_damage() -> void:
	if _health_fill == null:
		return
	var tween := create_tween()
	tween.tween_property(_health_fill, "modulate", Color(1.6, 1.6, 1.6), 0.08)
	tween.tween_property(_health_fill, "modulate", Color.WHITE, 0.25)


func _build_health_bar() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var frame := PanelContainer.new()
	frame.name = "LifeMeter"
	frame.position = Vector2(26, 13)
	frame.custom_minimum_size.x = 214
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	var copper := StyleBoxFlat.new()
	copper.bg_color = Color("241614ed")
	copper.border_color = Color("946040")
	copper.border_width_left = 2
	copper.border_width_bottom = 1
	copper.set_corner_radius_all(4)
	copper.content_margin_left = 10
	copper.content_margin_right = 10
	copper.content_margin_top = 4
	copper.content_margin_bottom = 6
	frame.add_theme_stylebox_override("panel", copper)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(column)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	var title := Label.new()
	title.text = "♥  生命"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color("ffd2b1"))
	row.add_child(title)
	var count := Label.new()
	count.name = "LifeCount"
	count.add_theme_font_size_override("font_size", 13)
	count.add_theme_color_override("font_color", Color("edc2a2"))
	row.add_child(count)

	var track := ColorRect.new()
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.color = Color("4a2827")
	track.custom_minimum_size.y = 6
	column.add_child(track)
	_health_fill = ColorRect.new()
	_health_fill.color = Color("dc694e")
	_health_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_health_fill)
	_health_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var refresh := func(current: float, maximum: float) -> void:
		_health_fill.anchor_right = clampf(current / maxf(1.0, maximum), 0.0, 1.0)
		count.text = "%d / %d" % [ceili(maxf(0.0, current)), roundi(maximum)]
	health_changed.connect(refresh)
	refresh.call(health, max_health)
	_build_dish_meter(root)


## 锅里 / 法杖里各还剩几份：两行，各两格，带 ▶ 的那一行是手上正拿着的武器。
func _build_dish_meter(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.name = "DishMeter"
	panel.position = Vector2(26, 113)
	panel.custom_minimum_size.x = 244
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	var card := StyleBoxFlat.new()
	card.bg_color = Color("241614ed")
	card.border_color = Color("946040")
	card.border_width_left = 2
	card.border_width_bottom = 1
	card.set_corner_radius_all(4)
	card.content_margin_left = 10
	card.content_margin_right = 10
	card.content_margin_top = 4
	card.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", card)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	panel.add_child(column)
	_dish_label = Label.new()
	_dish_label.text = "锅　① 空"
	_dish_label.add_theme_font_size_override("font_size", 12)
	_dish_label.add_theme_color_override("font_color", Color("f0cfa6"))
	column.add_child(_dish_label)
	_ammo_label = Label.new()
	_ammo_label.text = "杖　① 冰沙弹"
	_ammo_label.add_theme_font_size_override("font_size", 12)
	_ammo_label.add_theme_color_override("font_color", Color("c8b39a"))
	column.add_child(_ammo_label)


## 一格写成「①烤肉串×3」；空格写「②空」。余量为 0 也照写，玩家才知道该去补菜。
func _slot_text(index: int, id: String) -> String:
	var mark := "①②③".substr(mini(index, 2), 1)
	if id.is_empty():
		return mark + "空"
	return "%s%s×%d" % [mark, FoodData.dish_name(id), RunState.cooking_inventory.dish_count(id)]


func _slot_line(title: String, slots: Array[String], in_hand: bool) -> String:
	var parts := PackedStringArray()
	for i in slots.size():
		parts.append(_slot_text(i, slots[i]))
	var marker := "▶" if in_hand else "　"
	return "%s%s %s" % [marker, title, "  ".join(parts)]


func _on_pan_burned() -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - max_health * 0.15)
	_spawn_action_flash(Color("ff351f"), 1.2, 0.35)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		_on_defeated()
func spend_dish(id: String) -> bool:
	var inv := RunState.cooking_inventory
	if inv.dish_count(id) <= 0:
		return false
	inv.dishes[id] = inv.dish_count(id) - 1
	inv.changed.emit()
	return true


# ------------------------------------------------------------------ 双槽
## 把一道菜装进锅：优先塞空槽，两格都占着就换掉当前这格。
## 已经在槽里的再点一次＝卸下那一格（背包里这时显示「卸下锅料理」）。
func load_pan_dish(id: String) -> void:
	var existing := pan_slots.find(id)
	if existing >= 0:
		pan_slots[existing] = ""
		pan_slot = existing
		pan_dish = ""
		return
	var target := pan_slots.find("")
	pan_slot = target if target >= 0 else pan_slot
	pan_slots[pan_slot] = id
	pan_dish = id
	staff_mode = false


## 把一份弹药装进法杖，规则同上。
func load_ammo_dish(id: String) -> void:
	var existing := ammo_slots.find(id)
	if existing >= 0:
		ammo_slots[existing] = ""
		ammo_slot = existing
		ammo_dish = ""
		return
	var target := ammo_slots.find("")
	ammo_slot = target if target >= 0 else ammo_slot
	ammo_slots[ammo_slot] = id
	ammo_dish = id
	staff_mode = true


## 1 / 2：手上拿的是什么就切哪一套槽。返回切完之后的菜 id（空串＝这一格是空的）。
func switch_slot(index: int) -> String:
	if staff_mode:
		ammo_slot = clampi(index, 0, ammo_slots.size() - 1)
		ammo_dish = ammo_slots[ammo_slot]
		return ammo_dish
	pan_slot = clampi(index, 0, pan_slots.size() - 1)
	pan_dish = pan_slots[pan_slot]
	return pan_dish


## 当前这套的两格，按显示顺序给出来：[[槽位号, 菜 id], ...]
func slots_of(staff: bool) -> Array:
	var out: Array = []
	var list: Array[String] = ammo_slots if staff else pan_slots
	for i in list.size():
		out.append([i, list[i]])
	return out

## 这道菜的效果还剩多少秒（0 = 没在生效）。Boss 那边读它做料理联动。
func buff_left(id: String) -> float:
	return maxf(0.0, float(timed.get(id, 0.0)))


## 身上有没有带某个 tag 的菜在生效。敌人/Boss 的窗口增伤只问这个，
## 不再写死「兜里有没有那颗硬糖」——加新菜只要在 FoodData.TAGS 里挂 tag。
func has_active_tag(tag: String) -> bool:
	for id in timed.keys():
		if float(timed[id]) > 0.0 and FoodData.has_tag(String(id), tag):
			return true
	return false


func meal_power() -> float:
	var boosted := spicy_shots > 0
	pan_heat.adjust(-10.0 if boosted else -18.0)
	spicy_shots = maxi(0, spicy_shots - 1)
	return damage_multiplier * (1.2 if boosted else 1.0)

func kitchen_status() -> String:
	if cooking:
		return "备餐中…"
	var id := ammo_dish if staff_mode else pan_dish
	if id.is_empty():
		return "法杖空着 · 装一份弹药" if staff_mode else "空锅 · 右键只烧机关"
	return "%s  × %d" % [FoodData.dish_name(id), RunState.cooking_inventory.dish_count(id)]

func _tick_kitchen(delta: float) -> void:
	DishRules.tick(self, delta)


func _update_cooking_weapon(delta: float) -> void:
	if hero_motion != null:
		hero_motion.wardrobe.combat_mode = "staff" if staff_mode else "pan"
		hero_motion.wardrobe.update(hero_motion.current, false)
	if _dish_label != null:
		var pan_line := _slot_line("锅", pan_slots, not staff_mode)
		var ammo_line := _slot_line("杖", ammo_slots, staff_mode)
		var meter := pan_line + "|" + ammo_line
		if meter != _dish_text:
			_dish_text = meter
			_dish_label.text = pan_line
			_ammo_label.text = ammo_line
	if camera != null:
		camera.fov = lerpf(camera.fov, 50.0 if staff_mode and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else 65.0, minf(1.0,delta*12.0))

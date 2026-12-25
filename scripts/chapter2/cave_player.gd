class_name CavePlayer
extends CharacterBody3D

const HudStyle = preload("res://scripts/hud.gd")
const Book = preload("res://scripts/book_ui.gd")
const HeroInput = preload("res://scripts/hero_input.gd")
const AUDIO = preload("res://scripts/chapter2/ch02_audio.gd")
const Syrup = preload("res://scripts/cooking_syrup.gd")
## 与第一章共用一张数值表，别在本地另写一套。
const Balance = preload("res://scripts/combat_balance.gd")

## 料理结算层（形状判定 / 倍率 / DoT / 防护）。这里只做转发，别把数值搬回玩家脚本。
const DishRules = preload("res://scripts/chapter2/dish_combat.gd")
const DishVisual = preload("res://scripts/chapter2/dish_fx.gd")
var unstuck := preload("res://scripts/player_unstuck.gd").new()
const JUMP_SPEED := 7.2
var travel_combat := false
var staff_mode := false
var staff_ammo: String:
	get: return ammo_dish
	set(value): ammo_dish = value
var staff_reload_left := 0.0
var pan_dish := ""
## 法杖里装的弹药。默认还是冰沙弹，火山篇的披萨 / 玉米饼装进来就换它。
var ammo_dish := ""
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
## 左右键的按下沿都自己记：物理帧里 Input.is_action_just_pressed 不可靠
## （注入式输入在上一帧记下按下，物理帧已经翻页了），改成自己比上一帧的按住状态。
var _skill_held := false
var _attack_held := false
## 缺货提示的节流：连点左键不该每次都弹一条「用完了」，4 秒一次足够。
var _hint_cooldown := 0.0
## 脚步节流：跑起来约 0.42 秒一步
var _step_timer := 0.0
## 指定地面区域料理（魔法咖喱饭）的落点范围提示：装在锅上时贴地跟着准星走
const CURRY_AIM_MIN_RANGE := 1.0
var _curry_reticle: Node3D
var _curry_reticle_disk: MeshInstance3D
var _curry_reticle_rim: MeshInstance3D
var _curry_reticle_dot: MeshInstance3D
var _curry_reticle_mat: StandardMaterial3D
var _curry_reticle_rim_mat: StandardMaterial3D
var _curry_aim_time := 0.0

const PanHeat = preload("res://scripts/pan_heat.gd")
var pan_heat := PanHeat.new()
## 第二章专用玩家：移动、朝向、寻找最近可交互物并转发交互键。
## 模型、骨骼动作与装备表现同第一章共用，
## 左键锅、右键法杖（双持，不再切武器）、Shift 水平旋身闪避、空格跳跃、镜头方向瞄准；但不含伤害、生命等战斗逻辑，
## 依旧与第一章 player.gd 完全解耦。

signal interact_focus_changed(target: Node)
signal interacted(target: Node)
signal attack_dish_missing(id: String)
## 手上这一格打空、自动换成别的菜时广播：HUD 用它说清楚「已经切到 XX」，
## 否则玩家只会觉得「我明明装的不是这道菜」。
signal dish_auto_equipped(id: String, staff: bool)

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

var move_speed := Balance.HERO_MOVE_SPEED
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
var respawn_grace := 0.0
var dodge_invulnerable_time := 0.0
var projectile_damage := Balance.SHOT_BASE
var slow_strength := 0.0

# ---- 战斗：接口与第一章 player.gd 对齐 ----
signal health_changed(current: float, maximum: float)
signal defeated

var max_health := 100.0
var health := 100.0
# 数值与第一章共用 combat_balance.gd
var basic_damage := Balance.MELEE_BASE
var attack_radius := 2.35
var damage_multiplier := 1.0
var shake := Vector3.ZERO
var damage_cooldown := 0.0
## 死亡后回到哪里（熔岩即死用）
var respawn_point := Vector3.ZERO
var status_stack: VBoxContainer
var status_frame: PanelContainer
var _health_fill: ProgressBar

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
	pan_heat.attach_volcano_meter(status_stack)
	status_stack.move_child(pan_heat._panel, 3)


func _physics_process(delta: float) -> void:
	respawn_grace = maxf(0.0, respawn_grace - delta)
	pan_heat.tick(delta, not staff_mode)
	var skill_held := Input.is_action_pressed("main_skill")
	var skill_fresh := skill_held and not _skill_held
	_skill_held = skill_held
	var attack_held := Input.is_action_pressed("basic_attack")
	var attack_fresh := attack_held and not _attack_held
	_attack_held = attack_held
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
	_hint_cooldown = maxf(0.0, _hint_cooldown - delta)
	_update_curry_reticle(delta)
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
		velocity.x = dodge_direction.x * move_speed * (Balance.HERO_DODGE_REFERENCE_SPEED / Balance.HERO_MOVE_SPEED) * mult
		velocity.z = dodge_direction.z * move_speed * (Balance.HERO_DODGE_REFERENCE_SPEED / Balance.HERO_MOVE_SPEED) * mult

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
	# 剧情期间不许出手。对白是「左键翻页」，而轮询式输入拦不住 set_input_as_handled()——
	# 以前每点一下翻页都会顺带挥一次锅、白扣一份菜。
	if _story_holds_fire() or cooking or input_latch or (is_instance_valid(camera) and bool(camera.get_meta("settings_cursor", false)) and Input.is_physical_key_pressed(KEY_ALT)):
		return
	# ---- 保留原武器切换：锅左键普攻/右键料理，法杖左键发射 ----
	if health > 0.0 and dodge_time <= 0.0 and pan_heat.wash_left <= 0.0 and Input.is_action_pressed("basic_attack") and attack_cooldown <= 0.0:
		attack_cooldown = Balance.SWING_INTERVAL
		skill_cooldown = maxf(skill_cooldown, Balance.SHARED_LOCK)
		if staff_mode:
			_fire_staff(attack_fresh)
			staff_reload_left = 0.18
		else:
			_basic_attack()
	if health > 0.0 and dodge_time <= 0.0 and pan_heat.wash_left <= 0.0 and skill_held and skill_cooldown <= 0.0:
		skill_cooldown = Balance.SHOT_INTERVAL
		attack_cooldown = maxf(attack_cooldown, Balance.SHARED_LOCK)
		if not staff_mode:
			_swing_pan(skill_fresh)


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
	# 对白 / 过场期间不留焦点：屏上挂着「按 F 看看」而按了没反应，比不显示更难受
	if movement_locked:
		if _focus != null:
			_focus = null
			interact_focus_changed.emit(null)
		return
	var best: Node = null
	var best_distance := INF
	var best_priority := -1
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
		var priority := int(spatial.get_meta("quest_interact_priority", 0))
		if distance <= limit and (priority > best_priority or (priority == best_priority and distance < best_distance)):
			best_priority = priority
			best_distance = distance
			best = spatial
	if best != _focus:
		_focus = best
		interact_focus_changed.emit(_focus)


func get_focus() -> Node:
	return _focus


## 现在是不是「该收手」的时候：移动被锁（对白 / 过场 / 收尾），
## 或者场上还有一段对白在播。后一条是兜底——有的调用方只播对白、不设 movement_locked。
func _story_holds_fire() -> bool:
	if movement_locked:
		return true
	for node in get_tree().get_nodes_in_group("ch02_dialogue_layer"):
		if node.has_method("is_playing") and bool(node.call("is_playing")):
			return true
	return false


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
			enemy.take_damage(basic_damage * damage_multiplier * heat_damage * RunState.snow_core_damage_scale("pot"), offset.normalized() * 5.5)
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
	wave.configure(global_position, basic_damage * meal_power() * RunState.snow_core_damage_scale("pot"), 4.25, 0.45)
	for target in _terrain_heat_targets():
		target.receive_fire_ring()


## 近身料理：判定与伤害全交给 dish_combat，剧本演出交给 dish_fx。
## 这里只负责把两件事串起来：先算，再按算出来的落点演。
## 带 targeted 的料理（魔法咖喱饭）不走自身的环/扇形：先按准星取地面落点，
## 再交给 DishCombat.cast_area 在落点半径内结算。
func _cast_dish(dish_id: String) -> void:
	var entry := DishRules.spec(dish_id)
	if entry.is_empty():
		return
	_play_pan_swing()
	if bool(entry.get("targeted", false)):
		_cast_ground_dish(dish_id, entry)
		return
	DishVisual.melee_cast(self, dish_id)
	var result := DishRules.cast_melee(self, dish_id)
	var points: Array = result.get("points", [])
	DishVisual.melee_hit(self, dish_id, points)
	var hits := int(result.get("hits", 0))
	if hits > 0:
		request_shake(minf(0.32, 0.12 + hits * 0.03), 0.16)


## 指定地面区域：落点由镜头射线打在地面上决定（和机关糖浆的指定区域同一个思路：
## 先找地面，再贴地），最远不超过 target_range，最近收在 CURRY_AIM_MIN_RANGE。
func _cast_ground_dish(dish_id: String, entry: Dictionary) -> void:
	var center := _dish_ground_point(entry)
	DishVisual.ground_cast(self, dish_id, center)
	var result := DishRules.cast_area(self, dish_id, center)
	DishVisual.melee_hit(self, dish_id, result.get("points", []))
	var hits := int(result.get("hits", 0))
	if hits > 0:
		request_shake(minf(0.32, 0.12 + hits * 0.03), 0.16)


## 地面落点：镜头中心射线打到地面层(1)后贴到地面；打不到就落在身前默认距离。
func _dish_ground_point(entry: Dictionary) -> Vector3:
	var max_range := float(entry.get("target_range", 5.0))
	var radius := float(entry.get("radius", 3.5))
	var flat := -global_transform.basis.z
	flat.y = 0.0
	flat = flat.normalized() if flat.length_squared() > 0.001 else Vector3.FORWARD
	var fallback := global_position + flat * minf(max_range, radius)
	if camera == null or not is_inside_tree():
		return fallback
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var ray_end := from - camera.global_basis.z * 60.0
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, ray_end, 1, [get_rid()]))
	if hit.is_empty():
		return fallback
	var point: Vector3 = hit.position
	var ground_y := point.y
	var probe := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.8, point + Vector3.DOWN * 6.0, 1, [get_rid()])
	var floor_hit := space.intersect_ray(probe)
	if not floor_hit.is_empty():
		ground_y = floor_hit.position.y
	var offset := point - global_position
	offset.y = 0.0
	var distance := offset.length()
	var direction := offset / distance if distance > 0.05 else flat
	var clamped := clampf(distance, CURRY_AIM_MIN_RANGE, max_range)
	return Vector3(global_position.x + direction.x * clamped, ground_y, global_position.z + direction.z * clamped)


## 范围提示：魔法咖喱饭装在锅上且没切法杖时，在落点贴地画一圈判定范围（半径 = SPEC.radius）。
## 纯表现：不结算、不带灯，切走或收手当帧隐藏。
func _update_curry_reticle(delta: float) -> void:
	var entry := DishRules.spec(pan_dish)
	var active := not entry.is_empty() and bool(entry.get("targeted", false)) and not staff_mode \
			and health > 0.0 and not cooking and not movement_locked and not input_latch and not _story_holds_fire()
	if not active:
		if is_instance_valid(_curry_reticle) and _curry_reticle.visible:
			_curry_reticle.visible = false
		return
	if _curry_reticle == null or not is_instance_valid(_curry_reticle) or _curry_reticle.get_parent() != get_tree().current_scene:
		_curry_reticle = null
		_ensure_curry_reticle()
	if _curry_reticle == null:
		return
	_curry_aim_time += delta
	var radius := float(entry.get("radius", 3.5))
	var center := _dish_ground_point(entry)
	_curry_reticle.visible = true
	_curry_reticle.global_position = Vector3(center.x, center.y + 0.07, center.z)
	_curry_reticle.scale = Vector3(radius, 1.0, radius)
	var pulse := 0.72 + 0.28 * sin(_curry_aim_time * 5.2)
	_curry_reticle_mat.albedo_color.a = 0.10 + 0.10 * pulse
	_curry_reticle_rim_mat.albedo_color.a = 0.55 + 0.35 * pulse


func _ensure_curry_reticle() -> void:
	var root := get_tree().current_scene if is_inside_tree() else null
	if root == null:
		return
	var tint := Color("e8a02a")
	_curry_reticle = Node3D.new()
	_curry_reticle.name = "CurryTargetReticle"
	root.add_child(_curry_reticle)
	_curry_reticle_mat = StandardMaterial3D.new()
	_curry_reticle_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.16)
	_curry_reticle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_curry_reticle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_curry_reticle_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_curry_reticle_mat.disable_receive_shadows = true
	_curry_reticle_disk = MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = 1.0
	disk.bottom_radius = 1.0
	disk.height = 0.012
	disk.radial_segments = 48
	_curry_reticle_disk.mesh = disk
	_curry_reticle_disk.material_override = _curry_reticle_mat
	_curry_reticle.add_child(_curry_reticle_disk)
	_curry_reticle_rim_mat = StandardMaterial3D.new()
	_curry_reticle_rim_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.85)
	_curry_reticle_rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_curry_reticle_rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_curry_reticle_rim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_curry_reticle_rim_mat.disable_receive_shadows = true
	_curry_reticle_rim = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.96
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 8
	_curry_reticle_rim.mesh = torus
	_curry_reticle_rim.material_override = _curry_reticle_rim_mat
	_curry_reticle.add_child(_curry_reticle_rim)
	_curry_reticle_dot = MeshInstance3D.new()
	var dot := CylinderMesh.new()
	dot.top_radius = 0.06
	dot.bottom_radius = 0.06
	dot.height = 0.014
	_curry_reticle_dot.mesh = dot
	_curry_reticle_dot.material_override = _curry_reticle_rim_mat
	_curry_reticle.add_child(_curry_reticle_dot)


## 远程料理：披萨一次三发、玉米饼一发穿透，弹道参数由 dish_combat 给。
func _fire_dish_ammo(dish_id: String) -> void:
	var info := DishRules.fire_ammo(self, dish_id)
	if info.is_empty():
		return
	play_hero_action(&"Cast")
	DishVisual.ammo_cast(self, dish_id)
	var muzzle := staff_shot_origin()
	var forward := _aim_direction(muzzle)
	var shots := int(info["shots"])
	var spread := deg_to_rad(float(info["spread"]))
	for i in shots:
		var angle := 0.0 if shots <= 1 else spread * (float(i) - float(shots - 1) * 0.5)
		var direction := forward.rotated(Vector3.UP, angle)
		var projectile := PROJECTILE_SCENE.instantiate()
		get_tree().current_scene.add_child(projectile)
		projectile.configure(muzzle + direction * 0.9, direction, float(info["damage"]) * RunState.snow_core_damage_scale("staff"), float(info["slow"]), false)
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
	var muzzle := staff_shot_origin() if cooking_ice else global_position + Vector3.UP * 0.75
	var forward := -global_transform.basis.z
	var environmental_ice := false
	if cooking_ice:
		forward = _aim_direction(muzzle)
	else:
		# 旧版第二章的右键调味弹在冷却矿脉前可转为冰沙弹；其他区域仍然原样。
		var ore := _warehouse_ice_target(forward)
		if ore != null:
			forward = (ore.global_position - muzzle).normalized()
			environmental_ice = true
	projectile.configure(
		muzzle + forward * (0.52 if cooking_ice else 1.0),
		forward,
		projectile_damage * heat_damage * RunState.snow_core_damage_scale("staff"),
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

## 洞窟左键（空锅时）在热机关附近释放爆炒火圈。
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
func staff_shot_origin() -> Vector3:
	var fallback := global_position + Vector3.UP * 0.75
	return hero_motion.wardrobe.ammo_origin(fallback) if hero_motion != null else fallback


func _aim_direction(muzzle: Vector3) -> Vector3:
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
	CharacterVoiceManager.play_reaction("naiwa_dodge")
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
	if respawn_grace > 0.0: return
	if invulnerable_time > 0.0:
		if amount > 0.0 and dodge_time > 0.0 and dodge_invulnerable_time > 0.0:
			dodge_presentation.confirm_evade()
		return
	# Keep a non-lethal hit from silently cancelling portable cooking.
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
	if health <= 0.0 or respawn_grace > 0.0:
		return
	health = 0.0
	health_changed.emit(health, max_health)
	_on_defeated()


func heal(amount: float) -> void:
	if health <= 0.0 and DeathRespawn.active:
		return
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)


func _on_defeated() -> void:
	cooking = false
	defeated.emit()
	movement_locked = true
	DeathRespawn.fail(self)


func restore_checkpoint(at: Vector3) -> void:
	movement_locked = false
	cooking = false
	input_latch = true
	_jumping = false
	dodge_time = 0.0
	dodge_invulnerable_time = 0.0
	dodge_presentation.cancel()
	_finish_dodge(false)
	timed.clear()
	spicy_shots = 0
	crust_hits = 0
	attack_cooldown = 0.0
	skill_cooldown = 0.0
	dodge_cooldown = 0.0
	pan_heat.value = 0.0
	pan_heat.wash_left = 0.0
	pan_heat.overheat_left = pan_heat.OVERHEAT_SECONDS
	velocity = Vector3.ZERO
	global_position = at
	reset_physics_interpolation()
	unstuck.history.clear()
	health = max_health
	invulnerable_time = 3.0
	respawn_grace = 3.0
	health_changed.emit(health, max_health)
	if camera != null:
		camera.set("initialized", false)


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

	status_frame = PanelContainer.new()
	status_frame.name = "VolcanoStatus"
	status_frame.position = Vector2(26, 23)
	status_frame.custom_minimum_size.x = 246
	status_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_frame.add_theme_stylebox_override("panel", HudStyle._snow_frame(Color("302019ea"), Color("c49464")))
	root.add_child(status_frame)
	status_frame.minimum_size_changed.connect(status_frame.reset_size.call_deferred)

	status_stack = VBoxContainer.new()
	status_stack.name = "VolcanoStatusStack"
	status_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_stack.add_theme_constant_override("separation", 8)
	status_frame.add_child(status_stack)

	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	status_stack.add_child(heading)
	heading.add_child(HudStyle.chapter_emblem_label("second", 21))
	heading.add_child(Book.label(RunState.player_name if RunState.has_profile() else "奶蛙", 18, Color("f4e8cc")))
	var border := ColorRect.new()
	border.color = Color("c79a7066")
	border.custom_minimum_size.y = 1
	status_stack.add_child(border)

	var life := VBoxContainer.new()
	life.name = "LifeMeter"
	life.add_theme_constant_override("separation", 4)
	status_stack.add_child(life)
	var row := HBoxContainer.new()
	life.add_child(row)
	var title := Book.label("♥  生命", 15, Color("ffd9ce"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var count := Book.label("", 13, Color("eec9c3"))
	count.name = "LifeCount"
	row.add_child(count)
	_health_fill = ProgressBar.new()
	_health_fill.show_percentage = false
	_health_fill.custom_minimum_size.y = 6
	var track := StyleBoxFlat.new()
	track.bg_color = Color("49313f")
	track.set_corner_radius_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("d88082")
	fill.set_corner_radius_all(1)
	_health_fill.add_theme_stylebox_override("background", track)
	_health_fill.add_theme_stylebox_override("fill", fill)
	life.add_child(_health_fill)
	var refresh := func(current: float, maximum: float) -> void:
		_health_fill.max_value = maximum
		_health_fill.value = maxf(current, 0.0)
		count.text = "%d / %d" % [roundi(current), roundi(maximum)]
	health_changed.connect(refresh)
	refresh.call(health, max_health)
	HudStyle.make_status_mouse_transparent(status_frame)


func _on_pan_burned() -> void:
	if health <= 0.0 or respawn_grace > 0.0:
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


# ------------------------------------------------------------------ 双持出手
## 左键：锅上有什么就用什么；一件都没有就挥锅。
## 「一件都没有」也要能打——空锅永远保底，不会出现按了没反应。
## fresh 是这一下的按下沿，只有按下沿才弹「没货」，按住不会刷屏。
func _swing_pan(fresh: bool) -> void:
	# 站在热机关前面、手上又是空锅：先烧机关。
	# 不先拦这一下的话，自动上膛会装一道菜把它顶掉，冻结货梯 / 冷却矿脉就永远烧不开了。
	if pan_dish.is_empty() and not _terrain_heat_targets().is_empty():
		if _try_terrain_fire_ring():
			return
	var id := _auto_reload(false)
	if id.is_empty():
		if not pan_dish.is_empty():
			# 挂着一道菜但这一格没货，或者这道菜还没接进战斗：
			# 说清楚，然后照常挥锅，别让玩家这一下白按。
			_basic_attack()
			if fresh:
				_hint_missing(pan_dish)
			return
		# 空锅：面前有机关就先借锅气烧机关，否则挥锅普攻。
		# 这里不再弹「锅上没料理」——能走到这一步就说明背包里一件近战菜都没有，
		# 提示没有可执行的动作，只剩噪音。状态行常驻显示「锅 空着」已经够了。
		if not _try_terrain_fire_ring():
			_basic_attack()
		return
	if id == Syrup.SYRUP_DISH:
		if fresh:
			_pour_syrup()
		return
	if id == "fire_ring":
		spend_dish("fire_ring")
		_cast_cooking_fire_ring()
		return
	if DishRules.is_melee(id):
		spend_dish(id)
		_cast_dish(id)
		return
	# 装了本章还没接进战斗的菜：挥锅顶上
	_basic_attack()
	if fresh:
		_hint_missing(id)


## 右键：法杖。冰沙弹是第一章遗留弹药，和本章的披萨 / 玉米饼走同一条分支。
func _fire_staff(fresh: bool) -> void:
	var id := _auto_reload(true)
	if id.is_empty():
		if fresh:
			_hint_missing("ammo_empty")
		return
	if DishRules.is_ammo(id):
		if spend_dish(id):
			_fire_dish_ammo(id)
		return
	if spend_dish("ice_shot"):
		_fire_projectile(true)
	elif fresh:
		_hint_missing("ice_shot")


## 缺货提示统一走这里：4 秒内只弹一次，连点不会刷屏。
func _hint_missing(id: String) -> void:
	if _hint_cooldown > 0.0:
		return
	_hint_cooldown = 4.0
	attack_dish_missing.emit(id)


# ------------------------------------------------------------------ 自动上膛
## 手上这一格打空了才补——不在连击中途偷偷换菜，只有「按下去发现没货」才动。
## 顺序：① 手上这道还有货就原样用；② 同类另一格有货就切过去；
## ③ 槽里都空就从背包里挑一道同类还有货的填进当前格。
## 手上是哪道以 pan_dish / ammo_dish 为准（它们才是「生效的那一格」），
## 槽位只是书签——别反过来用 slots 判断，否则外部直接设 pan_dish 时会对不上。
## 返回补完之后手上是什么；空串表示确实一件都没有了。
func _auto_reload(staff: bool) -> String:
	var inv := RunState.cooking_inventory
	var slots: Array[String] = pan_slots
	if staff:
		slots = ammo_slots
	var index := clampi(ammo_slot if staff else pan_slot, 0, slots.size() - 1)
	var current := ammo_dish if staff else pan_dish
	if not current.is_empty() and inv.dish_count(current) > 0:
		return current
	for i in slots.size():
		if i == index:
			continue
		var other := slots[i]
		if other.is_empty() or not _fits_hand(other, staff):
			continue
		if inv.dish_count(other) > 0:
			_equip_hand(i, other, staff)
			return other
	var pick := _pick_from_bag(staff)
	if pick.is_empty():
		return ""
	slots[index] = pick
	_equip_hand(index, pick, staff)
	return pick


## 这道菜能不能装进这一只手（已经在槽里的旧菜也要能继续切到，所以火圈/糖浆算）
func _fits_hand(id: String, staff: bool) -> bool:
	if staff:
		return DishRules.is_ammo(id) or id == "ice_shot"
	return DishRules.is_melee(id) or id == "fire_ring" or id == Syrup.SYRUP_DISH


## 自动装填只挑「主武器」：近身料理 / 远程弹药。
## 火圈、糖浆是一次性机关道具，不能因为背包里有就被偷偷装上花掉。
func _auto_pickable(id: String, staff: bool) -> bool:
	if staff:
		return DishRules.is_ammo(id) or id == "ice_shot"
	return DishRules.is_melee(id)


## 从背包里挑一道同类、还有库存的菜。
## 优先挑「还没占着槽」的，让两格保持不同菜；都占着就允许复用——
## 否则一格打空之后，背包里明明还有同名的料，也补不回来。
func _pick_from_bag(staff: bool) -> String:
	var inv := RunState.cooking_inventory
	var slots: Array[String] = pan_slots
	if staff:
		slots = ammo_slots
	var fallback := ""
	for raw in inv.dish_ids():
		var id := String(raw)
		if not _auto_pickable(id, staff) or inv.dish_count(id) <= 0:
			continue
		if not slots.has(id):
			return id
		if fallback.is_empty():
			fallback = id
	return fallback


func _equip_hand(index: int, id: String, staff: bool) -> void:
	if staff:
		ammo_slot = index
		ammo_slots[index] = id
		ammo_dish = id
	else:
		pan_slot = index
		pan_slots[index] = id
		pan_dish = id
	staff_mode = staff
	dish_auto_equipped.emit(id, staff)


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


## 1 / 2：双持之后这两个键固定切锅的两格（锅是左键主力），
## 法杖那两格交给自动上膛——玩家不用再记「现在切的是哪一套」。
## 返回切完之后的菜 id（空串＝这一格是空的）。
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

func staff_ammo_available(id: String) -> bool:
	return (id == "ice_shot" or DishRules.is_ammo(id)) and RunState.cooking_inventory.dish_count(id) > 0


func load_staff_ammo(id: String) -> bool:
	if not staff_ammo_available(id):
		return false
	staff_ammo = id
	staff_mode = true
	staff_reload_left = 0.0
	return true


func unload_staff_ammo() -> void:
	staff_ammo = ""
	if hero_motion != null:
		hero_motion.wardrobe.update_staff_ammo("", 0.0)


## 双持之后两只手随时都在，状态行就把两行并排写出来；
## 再按 staff_mode 只显示一边，玩家会以为「另一只手的菜没了」。
func kitchen_status() -> String:
	if cooking:
		return "备餐中…"
	var inv := RunState.cooking_inventory
	var pan_line := "锅 空着" if pan_dish.is_empty() \
			else "锅 %s ×%d" % [FoodData.dish_name(pan_dish), inv.dish_count(pan_dish)]
	var staff_line := "杖 空着" if ammo_dish.is_empty() \
			else "杖 %s ×%d" % [FoodData.dish_name(ammo_dish), inv.dish_count(ammo_dish)]
	return "%s  ｜  %s" % [pan_line, staff_line]

func _tick_kitchen(delta: float) -> void:
	DishRules.tick(self, delta)


func _update_cooking_weapon(delta: float) -> void:
	if hero_motion != null:
		hero_motion.wardrobe.combat_mode = "staff" if staff_mode else "pan"
		hero_motion.wardrobe.update(hero_motion.current, false)
		staff_reload_left = maxf(0.0, staff_reload_left - delta)
		var loaded := ammo_dish if staff_mode and staff_reload_left <= 0.0 and staff_ammo_available(ammo_dish) else ""
		hero_motion.wardrobe.update_staff_ammo(loaded, delta)
	if camera != null:
		# 右键＝法杖，按住就是瞄准。不再看 staff_mode：那只决定手上先亮哪件模型。
		camera.fov = lerpf(camera.fov, 50.0 if staff_mode and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else 65.0, minf(1.0,delta*12.0))

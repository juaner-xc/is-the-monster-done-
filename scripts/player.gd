extends CharacterBody3D
const UiSfx := preload("res://scripts/ui_sfx.gd")
const Syrup := preload("res://scripts/cooking_syrup.gd")
## 战斗数值统一在 combat_balance.gd 里调，不要在本地写死。
const Balance := preload("res://scripts/combat_balance.gd")
const DishRules := preload("res://scripts/chapter2/dish_combat.gd")
const DishVisual := preload("res://scripts/chapter2/dish_fx.gd")

const HeroInput = preload("res://scripts/hero_input.gd")
var unstuck := preload("res://scripts/player_unstuck.gd").new()
const JUMP_SPEED := 7.2
var _jumping := false
var _curio_mode := ""
var _curio_model: Node3D
var _curio_air_jump := false
var _deer_motion: RefCounted
var _curio_rider_height := 0.85


const PanHeat = preload("res://scripts/pan_heat.gd")
var pan_heat := PanHeat.new()


signal health_changed(current: float, maximum: float)
signal experience_changed(current: int, needed: int, level: int)
signal level_up_requested
signal died
signal camera_shake_requested(strength: float, duration: float)
signal attack_dish_missing(id: String)

const ICE_SHOT_BOOST := preload("res://scripts/ice_shot_boost.gd")
const PROJECTILE_SCENE: PackedScene = preload("res://scenes/projectile.tscn")
## 奶蛙的冒险模型沿用原骨架，动作与装备由 HeroMotion 共用。
const NAILONG_MODEL_PATH := "res://assets/models/nailong_adventure.glb"
const NAILONG_FALLBACK_PATH := "res://assets/models/nailong_runner.glb"

## ---- 水平旋身闪避手感参数 ----
const DODGE_DURATION := 0.55      # 翻滚总时长，与 SpinDodge 动画长度一致
const DODGE_COOLDOWN := 0.90
const DODGE_IFRAME := 0.50        # 无敌时间，覆盖起跳到落地
const DODGE_JUMP_SPEED := 5.8     # 轻跃起速：身体直立完成水平转身后落地
const DODGE_SPEED_MULT := 3.2     # 起跳段水平速度倍率
const DODGE_MIN_LAND := 0.86      # 翻滚进度超过此比例后允许提前落地

var move_speed := Balance.HERO_MOVE_SPEED
var basic_damage := Balance.MELEE_BASE
var attack_radius := 2.35
var projectile_damage := Balance.SHOT_BASE
var slow_strength := 0.0
var max_health := 100.0
var health := 100.0
var damage_reduction := 0.0
var damage_multiplier := 1.0
var health_regeneration := 0.0
var spring_combat_lock := 0.0
var active_recipes: Array[String] = []

var travel_combat := false
var staff_mode := false
# 法杖弹药由玩家选择，不再由瞄准的地面自动切换。
var staff_ammo := ""
var staff_reload_left := 0.0
var pan_dish := ""
var cooking := false
var input_latch := false
var timed: Dictionary = {}
var spicy_shots := 0
var crust_hits := 0
var level := 1
var magic_progress := preload("res://scripts/magic_progress.gd").new()
var experience := 0
var experience_needed := 35
var attack_cooldown := 0.0
var skill_cooldown := 0.0
var dodge_cooldown := 0.0
var dodge_time := 0.0
var dodge_direction := Vector3.ZERO
var dodge_side := 1.0 # 无左右输入时沿用上次侧闪方向，首次默认右侧
var invulnerable_time := 0.0
var respawn_grace := 0.0
var dodge_invulnerable_time := 0.0
var camera: Camera3D
var visual_root: Node3D
var pan_root: Node3D
var pan_tween: Tween
const DodgePresentation = preload("res://scripts/dodge_presentation.gd")
var dodge_presentation: DodgePresentation
var gravity := 24.0
var animation_player: AnimationPlayer
const HeroMotion = preload("res://scripts/hero_motion.gd")
var hero_motion: HeroMotion
var idle_clip: StringName
var run_clip: StringName
var dodge_clip: StringName
var locomotion_clip: StringName

var water_zone: Node = null
var in_water := false
var hot_spring: Node3D
var _spring_swimming := false
var _spring_swim_time := 0.0
var _spring_launch_time := 0.0
var water_depth := 0.0
var ripple_timer := 0.0
var water_column: MeshInstance3D
var water_col_h := 0.0
var climbing := false
var climb_speed := 3.6
var _ladder: Node = null
var _ladder_search_left := 0.0
var _action_flash_mesh: CylinderMesh
var _climb_dir := Vector3.UP
var _ladder_lock := 0.0  # 到顶翻越后的爬梯锁定，防止在坡顶被重新吸附

## ---- 冰湖落水/游泳/湿身（模型与动画沿用 HeroMotion.swim） ----
enum LakeState { NONE, FALLING, SWIMMING, CLIMBING }
const LAKE_SWIM_SPEED := 2.8
const LAKE_SWIM_IMMERSION := 0.62
const LAKE_FALL_TIME := 0.34
const LAKE_CLIMB_TIME := 0.45
const LAKE_WET_TIME := 9.0
const LAKE_WET_SLOW := 0.82
var _lake_state: int = LakeState.NONE
var _lake_state_time := 0.0
var _lake_swim_time := 0.0
var _lake_fall_start_y := 0.0
var _lake_climb_from := Vector3.ZERO
var _lake_climb_to := Vector3.ZERO
var _lake_wet_time := 0.0
var _lake_wet_label_time := 0.0
var _lake_step_clock := 0.0
var _lake_drip: CPUParticles3D
var _lake_wet_label: Label3D

var _ice_shot_count := 0
var footstep_timer := 0.0
var footstep_player: AudioStreamPlayer
# 奶油菌卫装备后脚边的滑尘特效（TERRALUX），独立于试炼场那套常驻版本。
const GUARD_FOOT_SURFACE: StringName = &"guard_snow"
const GUARD_FOOTFALL_SCRIPT := preload("res://addons/terralux_fx/nodes_3d/terralux_footfall_3d.gd")
var _guard_foot_dust: TerraluxFootfall3D = null
var _guard_last_footstep_timer := 0.0
var _guard_was_dodging := false
var _guard_was_on_floor := true

func _ready() -> void:
	HeroInput.ensure()
	footstep_player = UiSfx.create_footstep_player(self)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("player")
	add_to_group("Player")
	if RunState.chapter_mode:
		magic_progress = RunState.magic_progress
	_sync_magic_progress()
	collision_layer = 1
	collision_mask = 3
	_build_body()
	_setup_guard_foot_dust()
	dodge_presentation = DodgePresentation.new()
	add_child(dodge_presentation)
	dodge_presentation.setup(self, visual_root)
	pan_heat.cooling_rate = _pan_cooling_rate()
	pan_heat.position = Vector3(0.52, 0.65, -0.42)
	pan_heat.bind_pan(hero_motion.wardrobe.pan if hero_motion != null else pan_root)
	pan_heat.burned.connect(_on_pan_burned)
	add_child(pan_heat)
	health = max_health
	health_changed.emit(health, max_health)
	experience_changed.emit(experience, experience_needed, level)
	water_zone = get_tree().get_first_node_in_group("water_zone")

func _physics_process(delta: float) -> void:
	respawn_grace = maxf(0.0, respawn_grace - delta)
	spring_combat_lock = maxf(0.0, spring_combat_lock - delta)
	pan_heat.tick(delta, not staff_mode)
	if has_meta("steam_pan_trial") and health > 0.0:
		var trial: Node = get_meta("steam_pan_trial")
		if is_instance_valid(trial):
			attack_cooldown = maxf(0.0, attack_cooldown - delta)
			invulnerable_time = maxf(0.0, invulnerable_time - delta)
			_tick_kitchen(delta)
			if hero_motion != null:
				hero_motion.update(0.0, move_speed, 0.0, false)
			trial.fly_step(self, delta)
			return
		remove_meta("steam_pan_trial")
	if health <= 0.0:
		return
	var recovery_allowed: bool = not cooking and (camera == null or not camera.get("cinematic_locked"))
	if unstuck.tick(self, delta, is_on_floor() and not climbing and not in_water and dodge_time <= 0.0 and not is_on_wall(), recovery_allowed):
		_clear_curio()
		_end_spring_swim()
		_spring_launch_time = 0.0
		climbing = false
		_ladder_lock = 0.8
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
	_update_lake_wet(delta)
	if health_regeneration > 0.0 and health < max_health:
		health = minf(max_health, health + health_regeneration * delta)

	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var movement := Vector3(input_vector.x, 0.0, input_vector.y)
	if camera != null:
		var forward := -camera.global_basis.z
		forward.y = 0.0
		forward = forward.normalized()
		var right := camera.global_basis.x
		right.y = 0.0
		movement = right.normalized() * input_vector.x - forward * input_vector.y

	if not _curio_mode.is_empty() and (not _curio_allowed(_curio_mode) or not RunState.curio_owned.has(_curio_mode)):
		_clear_curio()
	if _curio_mode == "clockwork_deer":
		_end_spring_swim()
		_curio_move(movement, delta)
		return
	if _update_hot_spring(movement, delta):
		return
	# ---- 冰湖：落水下沉 / 游泳 / 爬回冰面 ----
	if _update_lake_state(movement, delta):
		return
	# ---- 爬梯 ----
	if _ladder_lock > 0.0:
		_ladder_lock -= delta
	_ladder_search_left = maxf(0.0, _ladder_search_left - delta)
	if not is_instance_valid(_ladder) and _ladder_search_left <= 0.0:
		# A missing ladder must not trigger a full scene traversal every physics tick.
		_ladder_search_left = 0.5
		_ladder = get_tree().get_first_node_in_group("ladder")
		if _ladder == null:
			var cur := get_tree().current_scene
			if cur != null:
				_ladder = cur.find_child("RopeLadder", true, false)
	_climb_dir = Vector3.UP
	var ladder_near := false
	if is_instance_valid(_ladder):
		var lnode := _ladder as Node3D
		_climb_dir = lnode.global_basis.y.normalized()
		var lp := lnode.global_transform.affine_inverse() * global_position
		if absf(lp.x) < 1.4 and absf(lp.z) < 1.4 and lp.y > -1.3 and lp.y < 13.9:
			ladder_near = true
	if dodge_time <= 0.0 and not climbing and _ladder_lock <= 0.0 and ladder_near and (Input.is_action_pressed("move_forward") or Input.is_action_pressed("move_back")):
		climbing = true
	if climbing:
		_handle_climb(delta)
		return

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

	if is_on_floor():
		_curio_air_jump = false
	if Input.is_action_just_pressed("jump") and dodge_time <= 0.0:
		if is_on_floor() and _spring_launch_time <= 0.0:
			velocity.y = 12.0 if _curio_mode == "spring_boots" else JUMP_SPEED
			_jumping = true
		elif _curio_mode == "spring_boots" and not _curio_air_jump:
			_curio_air_jump = true
			velocity.y = 8.2
			_jumping = true

	if dodge_time > 0.0:
		dodge_time = maxf(0.0, dodge_time - delta)
		var progress := clampf(1.0 - dodge_time / DODGE_DURATION, 0.0, 1.0)
		# 位移曲线：起跳段最快，展体落地时收力
		var mult := lerpf(DODGE_SPEED_MULT, 0.9, smoothstep(0.30, 1.0, progress))
		velocity.x = dodge_direction.x * move_speed * (Balance.HERO_DODGE_REFERENCE_SPEED / Balance.HERO_MOVE_SPEED) * mult
		velocity.z = dodge_direction.z * move_speed * (Balance.HERO_DODGE_REFERENCE_SPEED / Balance.HERO_MOVE_SPEED) * mult

	else:
		var ground_speed := move_speed * (LAKE_WET_SLOW if _lake_wet_time > 0.0 else 1.0)
		velocity.x = movement.x * ground_speed
		velocity.z = movement.z * ground_speed
	# 冰湖检测：冰面可正常行走并累积裂纹；踩到泉眼或冰洞则落水
	in_water = false
	water_depth = 0.0
	if water_zone != null and not Syrup.supports(self) and water_zone.is_on_lake(global_position):
		if water_zone.ice_is_solid(global_position):
			if water_zone.ice_underfoot(global_position, delta, Vector2(velocity.x, velocity.z).length(), is_on_floor()):
				_begin_lake_fall()
				return
		else:
			_begin_lake_fall()
			return
	if in_water:
		water_column.visible = true
	else:
		water_column.visible = false
		water_col_h = 0.0
	if is_on_floor() and velocity.y <= 0.0 and dodge_time <= 0.0:
		velocity.y = -0.8
	else:
		velocity.y -= gravity * delta
	if in_water and Vector2(velocity.x, velocity.z).length() > 0.5:
		ripple_timer -= delta
		if ripple_timer <= 0.0:
			_spawn_ripple()
			ripple_timer = 0.22
	else:
		ripple_timer = 0.0
	var previous_vertical_speed := velocity.y
	move_and_slide()
	var hs := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hs > 0.5 and not climbing and dodge_time <= 0.0:
		footstep_timer -= delta
		if footstep_timer <= 0.0:
			footstep_timer = lerpf(0.52, 0.30, clampf(hs / maxf(move_speed, 0.01), 0.0, 1.0))
			if water_zone != null and water_zone.is_on_lake(global_position) and water_zone.ice_is_solid(global_position):
				if water_zone.ice_footstep(global_position, hs / maxf(move_speed, 0.01)):
					_begin_lake_fall()
					return
			if footstep_player != null and not footstep_player.playing:
				footstep_player.pitch_scale = 1.0 + randf_range(-0.12, 0.12)
				footstep_player.play()
	else:
		footstep_timer = 0.0
	_update_guard_foot_dust(previous_vertical_speed)
	if _jumping and is_on_floor() and velocity.y <= 0.0:
		_jumping = false
		if water_zone != null and water_zone.is_on_lake(global_position) and water_zone.ice_is_solid(global_position):
			if water_zone.ice_landing(global_position, absf(previous_vertical_speed)):
				_begin_lake_fall()
				return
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

	if travel_combat:
		_tick_kitchen(delta)
		if hero_motion != null and not hero_motion.wardrobe.pan_received:
			return
		if cooking or input_latch or (is_instance_valid(camera) and bool(camera.get_meta("settings_cursor", false)) and Input.is_physical_key_pressed(KEY_ALT)):
			return
	if health > 0.0 and dodge_time <= 0.0 and pan_heat.wash_left <= 0.0 and Input.is_action_pressed("basic_attack") and attack_cooldown <= 0.0:
		attack_cooldown = Balance.SWING_INTERVAL
		skill_cooldown = maxf(skill_cooldown, Balance.SHARED_LOCK)
		if travel_combat and staff_mode:
			if _fire_staff_ammo():
				return
		else:
			_basic_attack()
	if health > 0.0 and dodge_time <= 0.0 and pan_heat.wash_left <= 0.0 and Input.is_action_pressed("main_skill") and skill_cooldown <= 0.0:
		skill_cooldown = Balance.SHOT_INTERVAL
		attack_cooldown = maxf(attack_cooldown, Balance.SHARED_LOCK)
		if not travel_combat or has_meta("opening_combat"):
			_fire_projectile()
		elif not staff_mode and pan_dish == Syrup.SYRUP_DISH:
			if Input.is_action_just_pressed("main_skill"):
				Syrup.pour(self)
		elif not staff_mode and spend_dish("fire_ring"):
			_play_pan_swing()
			var wave := FIRE_RING_WAVE.instantiate()
			wave.heats_cooking_surfaces = true
			get_tree().current_scene.add_child(wave)
			wave.configure(global_position, basic_damage * meal_power() * RunState.snow_core_damage_scale("pot"), 4.25, 0.45)
		elif not staff_mode and Input.is_action_just_pressed("main_skill"):
			attack_dish_missing.emit("fire_ring")


func configure_build(modifiers: Dictionary, recipes: Array[String]) -> void:
	var old_max := max_health
	basic_damage = float(modifiers["basic_damage"])
	attack_radius = float(modifiers["attack_radius"])
	projectile_damage = float(modifiers["projectile_damage"])
	slow_strength = float(modifiers["slow_strength"])
	max_health = float(modifiers["max_health"])
	damage_reduction = float(modifiers["damage_reduction"])
	damage_multiplier = float(modifiers["damage_multiplier"])
	health_regeneration = float(modifiers["health_regeneration"])
	active_recipes = recipes.duplicate()
	health = clampf(health + maxf(0.0, max_health - old_max), 1.0, max_health)
	health_changed.emit(health, max_health)
	_update_shield_visual()


const FIRE_RING_WAVE: PackedScene = preload("res://scenes/fire_ring_effect.tscn")

# 酥皮护盾视觉：用 nojoule-energy-shield 的能量护盾球替换朴素球泡
const ENERGY_SHIELD_SCENE: PackedScene = preload("res://addons/nojoule-energy-shield/shield_sphere.tscn")
var _energy_shield: Node3D = null


func take_damage(amount: float) -> void:
	if health <= 0.0 or has_meta("snow_shelter") or has_meta("dounai_flight"):
		return
	if respawn_grace > 0.0: return
	if invulnerable_time > 0.0:
		if amount > 0.0 and dodge_time > 0.0 and dodge_invulnerable_time > 0.0:
			dodge_presentation.confirm_evade()
		return
	if amount > 0.0:
		spring_combat_lock = 4.0
	# A hit changes HP and pan heat, but does not silently discard an active recipe.
	if travel_combat and crust_hits > 0:
		amount *= 0.7
		crust_hits -= 1
	play_hero_action(&"Hurt")
	invulnerable_time = 0.32
	health = maxf(0.0, health - amount * (1.0 - damage_reduction))
	_pulse_shield()
	_spawn_action_flash(Color(1.0, 0.12, 0.08, 0.62), 1.15, 0.22)
	camera_shake_requested.emit(0.34, 0.24)
	health_changed.emit(maxf(health, 0.0), max_health)
	if health <= 0.0:
		cooking = false
		_cancel_lake_state()
		died.emit()
	elif amount > 0.0:
		pan_heat.adjust(6.0)


## 酥皮护盾（面粉+奶油）：围绕角色的金色能量护盾球
## 面粉等级越高（减伤越强），护盾越明显；受击时命中点激起涟漪提示抵伤生效
func _build_shield_aura() -> void:
	_energy_shield = ENERGY_SHIELD_SCENE.instantiate()
	_energy_shield.name = "PastryShield"
	# 关掉鼠标交互，避免护盾的 Area3D 抢走玩家开火/瞄准的输入
	_energy_shield.set("handle_input_events", false)
	_energy_shield.position = Vector3(0.0, 0.95, 0.0)
	# 护盾网格默认半径只有 0.5m，放大 2.3 倍（半径≈1.15m）才能包裹全身；
	# 插件会按节点缩放自动修正波纹尺度（object_scale），无需改 shader
	_energy_shield.scale = Vector3(2.3, 2.3, 2.3)
	add_child(_energy_shield)
	# 护盾 _ready 之后才能拿到 material，这里再调色：暖金色呼应「酥皮」，强度随减伤等级变化
	if _energy_shield.has_method("update_material"):
		var k := _shield_strength()
		_energy_shield.call("update_material", "_color_shield", Color(1.0, 0.82, 0.42))
		_energy_shield.call("update_material", "_color_brightness_shield", lerpf(10.0, 18.0, k))
		_energy_shield.call("update_material", "_intensity_shield", lerpf(2.0, 4.0, k))


func _shield_strength() -> float:
	return clampf(damage_reduction / 0.55, 0.0, 1.0)


func _update_shield_visual() -> void:
	# 护盾与减伤一致：只有把「酥皮护盾」装备进守卫栏才生效（与 _tick_kitchen 的减伤来源一致）
	var active := RunState.guards.has("pastry_shield")
	if active and _energy_shield == null:
		_build_shield_aura()
	if _energy_shield == null:
		return
	_energy_shield.visible = active
	if active and _energy_shield.has_method("update_material"):
		var k := _shield_strength()
		_energy_shield.call("update_material", "_color_brightness_shield", lerpf(10.0, 18.0, k))
		_energy_shield.call("update_material", "_intensity_shield", lerpf(2.0, 4.0, k))


## 受击瞬间让能量护盾在命中点激起涟漪，直观提示「减伤已生效」
func _pulse_shield() -> void:
	if _energy_shield == null or not _energy_shield.visible:
		return
	if _energy_shield.has_method("impact"):
		_energy_shield.call("impact", global_position)


func heal(amount: float) -> void:
	if health <= 0.0 and DeathRespawn.active:
		return
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)


func gain_experience(amount: int) -> void:
	magic_progress.gain(amount)
	_sync_magic_progress()
	experience_changed.emit(experience, experience_needed, level)
	if magic_progress.pending > 0:
		level_up_requested.emit()


func _sync_magic_progress() -> void:
	experience = magic_progress.experience
	experience_needed = magic_progress.needed
	level = magic_progress.level


func _basic_attack() -> void:
	if has_meta("opening_combat"):
		get_meta("opening_combat").stir()
		return
	_play_pan_swing()
	_spawn_action_flash(Color(1.0, 0.31, 0.08, 0.72), 1.5, 0.22)
	var forward := -global_transform.basis.z
	var hit_targets: Dictionary = {}
	get_tree().call_group("snow_pan_targets", &"receive_pan_swing", self, forward)
	var heat_damage := pan_heat.damage_scale()
	var wok_breath := pan_heat.has_wok_breath()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		var offset: Vector3 = enemy.global_position - global_position
		offset.y = 0.0
		var reach := attack_radius + (1.25 if enemy.is_boss else 0.0)
		if offset.length() <= reach and forward.dot(offset.normalized()) > -0.05:
			var damage := basic_damage * damage_multiplier * heat_damage * RunState.snow_core_damage_scale("pot")
			var knockback := offset.normalized() * 5.5
			if wok_breath and enemy.has_method("take_wok_hit"):
				enemy.take_wok_hit(damage, knockback)
			else:
				enemy.take_damage(damage, knockback)
			hit_targets[enemy] = true
	if not travel_combat and not pan_heat.is_cold() and active_recipes.has("fire_ring"):
		# 火环伤害交给波前逐个结算：扫到敌人才弹开并炸出冲击环
		var wave := FIRE_RING_WAVE.instantiate()
		get_tree().current_scene.add_child(wave)
		wave.enemy_hit.connect(func(_enemy):
			pan_heat.stir(1)
			camera_shake_requested.emit(0.12, 0.1))
		wave.configure(global_position, basic_damage * 0.42 * damage_multiplier * heat_damage * RunState.snow_core_damage_scale("pot"), 6.5, 0.45)
	var hit_count := hit_targets.size()
	pan_heat.stir(hit_count)
	if hit_count > 0:
		UiSfx.play_enemy_hit(self)
		camera_shake_requested.emit(minf(0.3, 0.11 + hit_count * 0.025), 0.14)


func can_board_steam_pan() -> bool:
	return is_physics_processing() and is_on_floor() and health > 0.0 and not cooking \
		and not climbing and not in_water and dodge_time <= 0.0 and _curio_mode.is_empty() \
		and not input_latch and not has_meta("opening_combat") and not has_meta("steam_pan_trial")


func staff_ammo_available(id: String) -> bool:
	return (id in ["ice_shot", FoodData.HEAT_SHOT] or DishRules.is_ammo(id)) and RunState.cooking_inventory.dish_count(id) > 0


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


func _staff_ammo_fired() -> void:
	staff_reload_left = 0.18
	if hero_motion != null:
		hero_motion.wardrobe.update_staff_ammo("", 0.0)


func _fire_staff_ammo() -> bool:
	if has_meta("steam_pan_trial"):
		return true
	if staff_ammo.is_empty():
		if Input.is_action_just_pressed("basic_attack"):
			attack_dish_missing.emit("staff_unloaded")
		return true
	# 终宴大厅的专属蒸汽机关仍由子类接管。
	if _try_steam_pan_heat_shot():
		return true
	if staff_ammo == FoodData.HEAT_SHOT:
		# 热弹没有有效目标时也不允许自动改发冰沙弹。
		if Input.is_action_just_pressed("basic_attack"):
			attack_dish_missing.emit("heat_shot_target")
		return true
	if DishRules.is_ammo(staff_ammo):
		if spend_dish(staff_ammo):
			_fire_dish_ammo(staff_ammo)
			_staff_ammo_fired()
		elif Input.is_action_just_pressed("basic_attack"):
			attack_dish_missing.emit(staff_ammo)
		return true
	if spend_dish("ice_shot"):
		_fire_projectile()
		_staff_ammo_fired()
	elif Input.is_action_just_pressed("basic_attack"):
		attack_dish_missing.emit("ice_shot")
	return false


func _fire_dish_ammo(id: String) -> void:
	var info := DishRules.fire_ammo(self, id)
	if info.is_empty():
		return
	play_hero_action(&"Cast")
	DishVisual.ammo_cast(self, id)
	var muzzle := staff_shot_origin()
	var forward := _aim_direction(muzzle)
	var shots := int(info["shots"])
	var spread := deg_to_rad(float(info["spread"]))
	for i in shots:
		var angle := spread * (float(i) - float(shots - 1) * 0.5)
		var direction := forward.rotated(Vector3.UP, angle)
		var projectile := PROJECTILE_SCENE.instantiate()
		get_tree().current_scene.add_child(projectile)
		projectile.configure(muzzle + direction * 0.9, direction, float(info["damage"]) * RunState.snow_core_damage_scale("staff"), float(info["slow"]), false)
		projectile.set_pierce(int(info["pierce"]))
		projectile.set_dish(id)


func _try_steam_pan_heat_shot() -> bool:
	if has_meta("steam_pan_trial"):
		return false
	if not staff_mode or staff_ammo != FoodData.HEAT_SHOT:
		return false
	if has_meta("opening_combat") or input_latch:
		return false
	var trial := get_tree().get_first_node_in_group("steam_pan_trial")
	if trial == null:
		return false
	if RunState.cooking_inventory.dish_count(FoodData.HEAT_SHOT) <= 0:
		if Input.is_action_just_pressed("basic_attack"):
			attack_dish_missing.emit(FoodData.HEAT_SHOT)
		return true
	if not Input.is_action_pressed("main_skill"):
		return false
	var hit: Dictionary = trial.aimed_heat_target(self, camera)
	if hit.is_empty():
		return false
	if not spend_dish(FoodData.HEAT_SHOT):
		if Input.is_action_just_pressed("basic_attack"):
			attack_dish_missing.emit(FoodData.HEAT_SHOT)
		return true
	var muzzle := staff_shot_origin()
	var target: Vector3 = hit.position - hit.normal * 0.08
	var projectile := PROJECTILE_SCENE.instantiate()
	get_tree().current_scene.add_child(projectile)
	projectile.configure_heat_shot(muzzle, muzzle.direction_to(target), self)
	play_hero_action(&"Cast")
	_staff_ammo_fired()
	return true


func _fire_projectile() -> void:
	if has_meta("opening_combat"):
		get_meta("opening_combat").serve()
		return
	var heat_damage := 1.0 if travel_combat else pan_heat.damage_scale()
	var wok_breath := not travel_combat and pan_heat.has_wok_breath()
	var can_trigger_recipe := not pan_heat.is_cold()
	if wok_breath:
		_spawn_action_flash(Color("ffbb59"), 1.7, 0.27)
	if travel_combat:
		heat_damage *= meal_power() / damage_multiplier
	else:
		pan_heat.adjust(-18.0)
	play_hero_action(&"Cast")
	var ember_power := 1.0
	if _uses_ember_charge() and RunState.ember_cooking_charges > 0:
		ember_power = Balance.EMBER_MULT
		RunState.ember_cooking_charges -= 1
		RunState.save_progress()
		_spawn_action_flash(Color("ffb45d"), 1.1, 0.4)
	_spawn_action_flash(Color(0.44, 0.82, 1.0, 0.42), 0.52, 0.16)
	var muzzle := staff_shot_origin() if travel_combat and staff_mode else global_position + Vector3.UP * 0.75
	var forward := -global_transform.basis.z
	if travel_combat:
		forward = _aim_direction(muzzle)
	var recipe_slow := 0.4 if travel_combat else slow_strength
	if can_trigger_recipe and active_recipes.has("ice_shot"):
		recipe_slow = maxf(recipe_slow, 0.4)
	var shot_damage := projectile_damage * damage_multiplier * ember_power * heat_damage * RunState.snow_core_damage_scale("staff")
	if recipe_slow > 0.0:
		_ice_shot_count += 1
		if _ice_shot_count % 3 == 0:
			_spawn_ice_shot_boost(muzzle, forward, shot_damage, recipe_slow)
			return
	var projectile := PROJECTILE_SCENE.instantiate()
	get_tree().current_scene.add_child(projectile)
	projectile.configure(
		muzzle + forward * (0.52 if travel_combat else 1.0),
		forward,
		shot_damage,
		recipe_slow,
		wok_breath
	)


func _spawn_ice_shot_boost(muzzle: Vector3, forward: Vector3, amount: float, slow_amount: float) -> void:
	# 发射瞬间锁定目标判定点，按该高度水平直飞；飞行途中不追踪。
	var target := _find_ice_shot_target(forward)
	var aim := muzzle + Vector3(forward.x, 0.0, forward.z)
	if travel_combat and camera != null:
		var hit := Syrup.aimed_hit(self, camera)
		if not hit.is_empty() and hit.collider.collision_layer == Syrup.ICE_TARGET_LAYER:
			aim = hit.position
			target = null
	if target != null and is_instance_valid(target):
		aim = target.global_position + Vector3.UP * maxf(0.55, 0.8 * target.scale.y)
	var flat := aim - muzzle
	flat.y = 0.0
	if flat.length_squared() < 0.0001:
		flat = forward
		flat.y = 0.0
	if flat.length_squared() < 0.0001:
		flat = Vector3.FORWARD
	flat = flat.normalized()
	var start := muzzle
	start.y = aim.y
	var boost := ICE_SHOT_BOOST.new()
	get_tree().current_scene.add_child(boost)
	boost.configure(start, null, amount, slow_amount, flat, false, get_rid())


func _find_ice_shot_target(forward: Vector3) -> Node3D:
	var best: Node3D = null
	var best_score := cos(deg_to_rad(8.0))
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		var to_enemy: Vector3 = enemy.global_position - global_position
		var dist := to_enemy.length()
		if dist > 30.0 or dist < 0.001:
			continue
		var score := forward.dot(to_enemy / dist)
		if score > best_score:
			best_score = score
			best = enemy
	return best


## 远程攻击方向：准星附近有敌人就直接打它胸口（8° 内轻微吸附），
## 否则以准星射出的射线命中的地形/墙体为准，打空则沿视线飞出。
## 旧写法把“相机前方 40 米处”当作瞄准点，相机带俯角时该点已在地下，
## 冰矛出膛即下扎，飞出几米就钻到地底，于是只剩贴脸才打得到。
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


func _update_facing(movement: Vector3, delta: float) -> void:
	var direction := movement
	var attacking := Input.is_action_pressed("basic_attack") or Input.is_action_pressed("main_skill")
	if attacking and camera != null:
		direction = -camera.global_basis.z
		direction.y = 0.0
	if direction.length_squared() > 0.01:
		var heading := atan2(-direction.x, -direction.z)
		rotation.y = heading if attacking else lerp_angle(rotation.y, heading, 1.0 - exp(-14.0 * delta))


func _update_hot_spring(movement: Vector3, delta: float) -> bool:
	_spring_launch_time = maxf(0.0, _spring_launch_time - delta)
	if not is_instance_valid(hot_spring) or climbing or cooking or has_meta("opening_combat"):
		_end_spring_swim()
		return false
	var depth: float = hot_spring.depth_at(global_position)
	var surface: float = hot_spring.surface_height()
	var touching_water := depth >= 0.0 and global_position.y <= surface + 0.07
	if Input.is_action_just_pressed("jump") and (is_on_floor() or touching_water) and hot_spring.launch_at(global_position):
		_end_spring_swim()
		_spring_launch_time = 0.28
		velocity.y = 12.8
		_jumping = true
		move_and_slide()
		_update_locomotion()
		camera_shake_requested.emit(0.12, 0.17)
		return true
	if _spring_launch_time > 0.0 or not touching_water:
		_end_spring_swim()
		return false
	if not _spring_swimming:
		_spring_swimming = true
		_spring_swim_time = 0.0
		hot_spring.enter_water(global_position, velocity.y)
		if dodge_time > 0.0:
			dodge_time = 0.0
			dodge_presentation.cancel()
			_finish_dodge(false)
	if Input.is_action_just_pressed("jump"):
		_end_spring_swim()
		_spring_launch_time = 0.24
		velocity.y = JUMP_SPEED
		_jumping = true
		move_and_slide()
		return true
	_spring_swim_time += delta
	in_water = true
	water_depth = depth
	water_column.hide()
	var speed := 2.65 if depth > 0.2 else 3.05
	velocity.x = move_toward(velocity.x, movement.x * speed, 12.0 * delta)
	velocity.z = move_toward(velocity.z, movement.z * speed, 12.0 * delta)
	# Leave clearance above the stone bed while holding the waterline at the waist.
	var immersion := clampf(depth - 0.10, 0.025, 0.70)
	var bob := sin(_spring_swim_time * 3.2) * minf(0.042, depth * 0.12)
	var floating_y := surface - immersion + bob
	velocity.y = lerpf(velocity.y, clampf((floating_y - global_position.y) * 7.2, -3.3, 2.9), minf(delta * 8.0, 1.0))
	move_and_slide()
	_update_facing(movement, delta)
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	if hero_motion != null:
		hero_motion.swim(planar_speed)
	hot_spring.wake(global_position, planar_speed, delta)
	if travel_combat:
		_tick_kitchen(delta)
	_jumping = false
	return true


func _end_spring_swim() -> void:
	if not _spring_swimming:
		return
	_spring_swimming = false
	in_water = false
	water_depth = 0.0


# ---------------------------------------------------------------- 冰湖落水 / 游泳 / 爬回冰面

func _begin_lake_fall() -> void:
	if _lake_state != LakeState.NONE or water_zone == null:
		return
	_lake_state = LakeState.FALLING
	_lake_state_time = 0.0
	_lake_swim_time = 0.0
	_lake_step_clock = 0.0
	_lake_fall_start_y = global_position.y
	collision_mask = 0
	velocity = Vector3.ZERO
	in_water = true
	water_depth = 1.2
	_jumping = false
	if dodge_time > 0.0:
		dodge_time = 0.0
		dodge_presentation.cancel()
		_finish_dodge(false)
	if climbing:
		climbing = false
	water_column.hide()
	_lake_wet_time = LAKE_WET_TIME
	if _lake_wet_label != null:
		_lake_wet_label.visible = false
	_lake_wet_label_time = 0.0
	water_zone.ice_player_entered_water(global_position)
	water_zone.ice_set_underwater(true, global_position)
	water_zone.ice_set_swimmer(global_position, true)
	camera_shake_requested.emit(0.18, 0.22)


func _cancel_lake_state() -> void:
	if _lake_state == LakeState.NONE:
		return
	_lake_state = LakeState.NONE
	_lake_state_time = 0.0
	collision_mask = 3
	in_water = false
	water_depth = 0.0
	if water_zone != null:
		water_zone.ice_set_underwater(false)
		water_zone.ice_set_swimmer(global_position, false)


func _lake_water_open(pos: Vector3) -> bool:
	if water_zone == null:
		return false
	if not water_zone.is_on_lake(pos):
		return false
	return not water_zone.ice_is_solid(pos)


func _update_lake_state(movement: Vector3, delta: float) -> bool:
	if _lake_state == LakeState.NONE or water_zone == null:
		return false
	_lake_state_time += delta
	in_water = true
	water_column.hide()
	if _lake_state == LakeState.FALLING:
		var t := clampf(_lake_state_time / LAKE_FALL_TIME, 0.0, 1.0)
		var sink_y: float = water_zone.surface_y - LAKE_SWIM_IMMERSION
		global_position.y = lerpf(_lake_fall_start_y, sink_y, t * t)
		velocity = Vector3.ZERO
		water_zone.ice_set_underwater(true, global_position)
		water_zone.ice_set_swimmer(global_position, true)
		if hero_motion != null:
			hero_motion.update(0.0, move_speed, -5.0, false)
		if t >= 1.0:
			_lake_state = LakeState.SWIMMING
			_lake_state_time = 0.0
			_lake_swim_time = 0.0
		return true
	if _lake_state == LakeState.SWIMMING:
		_lake_swim_time += delta
		water_depth = 1.2
		velocity.x = move_toward(velocity.x, movement.x * LAKE_SWIM_SPEED, 14.0 * delta)
		velocity.z = move_toward(velocity.z, movement.z * LAKE_SWIM_SPEED, 14.0 * delta)
		var pos := global_position
		var next := pos + Vector3(velocity.x, 0.0, velocity.z) * delta
		if not _lake_water_open(next):
			var try_x := Vector3(next.x, pos.y, pos.z)
			var try_z := Vector3(pos.x, pos.y, next.z)
			if _lake_water_open(try_x):
				next = try_x
				velocity.z = 0.0
			elif _lake_water_open(try_z):
				next = try_z
				velocity.x = 0.0
			else:
				next = pos
				velocity.x = 0.0
				velocity.z = 0.0
		var bob := sin(_lake_swim_time * 3.1) * 0.035
		var float_y: float = water_zone.surface_y - LAKE_SWIM_IMMERSION + bob
		next.y = lerpf(pos.y, float_y, 1.0 - exp(-8.0 * delta))
		global_position = next
		_update_facing(movement, delta)
		var planar := Vector2(velocity.x, velocity.z).length()
		if hero_motion != null:
			hero_motion.swim(planar)
		water_zone.ice_set_underwater(true, global_position)
		water_zone.ice_set_swimmer(global_position, true)
		_lake_step_clock = maxf(0.0, _lake_step_clock - delta)
		if _lake_step_clock <= 0.0 and planar > 0.5:
			_lake_step_clock = 0.55
			water_zone.ice_swim_ripple(global_position)
		if Input.is_action_just_pressed("jump"):
			var exit_point := _find_lake_exit(movement)
			if exit_point != Vector3.INF:
				_begin_lake_climb(exit_point)
		if travel_combat:
			_tick_kitchen(delta)
		_jumping = false
		return true
	if _lake_state == LakeState.CLIMBING:
		var t := clampf(_lake_state_time / LAKE_CLIMB_TIME, 0.0, 1.0)
		var flat := _lake_climb_from.lerp(_lake_climb_to, t)
		global_position = Vector3(flat.x, lerpf(_lake_climb_from.y, _lake_climb_to.y, t) + sin(t * PI) * 0.45, flat.z)
		velocity = Vector3.ZERO
		if hero_motion != null:
			hero_motion.update(0.0, move_speed, 0.0, true)
		if t >= 1.0:
			_finish_lake_climb()
		return true
	return false


## 从落水点朝移动方向（或面朝方向）找一个可站立的冰面/岸边落点。
func _find_lake_exit(movement: Vector3) -> Vector3:
	var forward := movement
	forward.y = 0.0
	if forward.length_squared() < 0.04:
		forward = Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
	forward = forward.normalized()
	var base := global_position
	for step in 9:
		var angle_offset := 0.0
		if step > 0:
			angle_offset = float((step + 1) / 2) * 0.42 * (1.0 if step % 2 == 1 else -1.0)
		var dir := forward.rotated(Vector3.UP, angle_offset)
		for dist in [0.9, 1.3, 1.7, 2.1, 2.5, 2.9]:
			var candidate := base + dir * float(dist)
			candidate.y = 0.0
			if water_zone.depth_at(candidate) < 0.0:
				return Vector3(candidate.x, 0.06, candidate.z)
			if water_zone.is_on_bridge(candidate):
				continue
			if water_zone.ice_is_solid(candidate):
				return Vector3(candidate.x, water_zone.surface_y + 0.02, candidate.z)
	return Vector3.INF


func _begin_lake_climb(target: Vector3) -> void:
	_lake_state = LakeState.CLIMBING
	_lake_state_time = 0.0
	_lake_climb_from = global_position
	_lake_climb_to = target
	var flat := target - global_position
	flat.y = 0.0
	if flat.length_squared() > 0.001:
		rotation.y = atan2(-flat.x, -flat.z)
	velocity = Vector3.ZERO
	water_zone.ice_set_underwater(false)
	water_zone.ice_set_swimmer(global_position, false)
	if hero_motion != null:
		hero_motion.action = &""


func _finish_lake_climb() -> void:
	_lake_state = LakeState.NONE
	_lake_state_time = 0.0
	global_position = _lake_climb_to
	velocity = Vector3.ZERO
	collision_mask = 3
	in_water = false
	water_depth = 0.0
	_lake_wet_time = LAKE_WET_TIME
	_lake_wet_label_time = 2.8
	if _lake_drip != null:
		_lake_drip.emitting = true
	if _lake_wet_label != null:
		_lake_wet_label.visible = true
		_lake_wet_label.modulate.a = 1.0
	if water_zone != null:
		water_zone.ice_set_underwater(false)
		water_zone.ice_set_swimmer(global_position, false)
		water_zone.ice_swim_ripple(global_position)
	if hero_motion != null:
		hero_motion.update(0.0, move_speed, 0.0, false)


func _update_lake_wet(delta: float) -> void:
	if _lake_wet_time > 0.0 and _lake_state == LakeState.NONE:
		_lake_wet_time = maxf(0.0, _lake_wet_time - delta)
		if _lake_wet_time <= 0.0 and _lake_drip != null:
			_lake_drip.emitting = false
	if _lake_wet_label_time > 0.0:
		_lake_wet_label_time = maxf(0.0, _lake_wet_label_time - delta)
		if _lake_wet_label != null:
			_lake_wet_label.modulate.a = clampf(_lake_wet_label_time / 0.7, 0.0, 1.0)
			if _lake_wet_label_time <= 0.0:
				_lake_wet_label.visible = false


func _build_lake_wet_fx() -> void:
	# 湿身：从身上滴落的水珠 + 状态提示
	_lake_drip = CPUParticles3D.new()
	_lake_drip.name = "WetDrips"
	_lake_drip.amount = 16
	_lake_drip.lifetime = 0.62
	_lake_drip.emitting = false
	_lake_drip.local_coords = false
	_lake_drip.position = Vector3(0.0, 1.15, 0.0)
	_lake_drip.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_lake_drip.emission_sphere_radius = 0.42
	_lake_drip.direction = Vector3.DOWN
	_lake_drip.spread = 22.0
	_lake_drip.gravity = Vector3(0.0, -9.0, 0.0)
	_lake_drip.initial_velocity_min = 0.15
	_lake_drip.initial_velocity_max = 0.55
	_lake_drip.scale_amount_min = 0.6
	_lake_drip.scale_amount_max = 1.2
	var drip_mesh := SphereMesh.new()
	drip_mesh.radius = 0.032
	drip_mesh.height = 0.10
	drip_mesh.radial_segments = 6
	drip_mesh.rings = 3
	var drip_mat := StandardMaterial3D.new()
	drip_mat.albedo_color = Color(0.74, 0.90, 1.0, 0.78)
	drip_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drip_mesh.material = drip_mat
	_lake_drip.mesh = drip_mesh
	add_child(_lake_drip)
	_lake_wet_label = Label3D.new()
	_lake_wet_label.name = "WetLabel"
	_lake_wet_label.text = "湿身 · 移速下降"
	_lake_wet_label.font_size = 34
	_lake_wet_label.outline_size = 8
	_lake_wet_label.pixel_size = 0.006
	_lake_wet_label.modulate = Color("bfe8ff")
	_lake_wet_label.outline_modulate = Color("1c3140")
	_lake_wet_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_lake_wet_label.position = Vector3(0.0, 2.55, 0.0)
	_lake_wet_label.visible = false
	add_child(_lake_wet_label)


func _update_locomotion() -> void:
	if hero_motion != null:
		var vertical := 0.0 if is_on_floor() else velocity.y
		hero_motion.update(Vector2(velocity.x, velocity.z).length(), move_speed, vertical, climbing)
		return
	if animation_player == null:
		return
	if dodge_time > 0.0:
		return  # 后空翻期间由 Backflip 接管
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var next_clip := run_clip if horizontal_speed > 0.15 else idle_clip
	if next_clip != locomotion_clip and not next_clip.is_empty():
		animation_player.play(next_clip, 0.16)
		locomotion_clip = next_clip
	animation_player.speed_scale = clampf(horizontal_speed / move_speed, 0.65, 1.7) if next_clip == run_clip else 1.0


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _clear_curio() -> void:
	if _curio_mode in ["clockwork_deer", "flying_pan"] and hero_motion != null and hero_motion.action == &"PianoRest":
		hero_motion.action = &""
		hero_motion.update(0.0, move_speed, 0.0, false)
	if is_instance_valid(_curio_model):
		_curio_model.queue_free()
	_curio_model = null
	_deer_motion = null
	_curio_mode = ""
	_curio_air_jump = false
	if is_instance_valid(visual_root):
		visual_root.position.y = 0.85


func _curio_allowed(id: String) -> bool:
	var host := get_tree().current_scene
	if host != null and host.has_method("snow_curio_allowed"):
		return host.snow_curio_allowed(id)
	return has_meta("snow_town_safe")

func _toggle_curio(id: String) -> bool:
	if id not in ["spring_boots", "clockwork_deer"]:
		return false
	if _lake_state != LakeState.NONE:
		return false
	if get_tree().paused or has_meta("steam_pan_trial") or has_meta("dounai_flight") or not is_physics_processing() or not _curio_allowed(id) or not RunState.curio_owned.has(id):
		return false
	if cooking or climbing or dodge_time > 0.0 or health <= 0.0:
		return false
	if _curio_mode == id:
		_clear_curio()
		return true
	if not is_on_floor():
		return false
	_clear_curio()
	var filenames := {"spring_boots":"spring_frog_boots.glb", "clockwork_deer":"caramel_clockwork_deer_riding.glb"}
	var packed := load("res://assets/town_props/curio/" + str(filenames[id])) as PackedScene
	if packed == null:
		return false
	_curio_mode = id
	_curio_model = packed.instantiate() as Node3D
	_curio_model.name = "EquippedCurio"
	_curio_model.rotation.y = PI
	add_child(_curio_model)
	if id == "spring_boots":
		_curio_model.scale = Vector3.ONE * 0.46
		_curio_model.position = Vector3(0, -0.05, 0.08)
		visual_root.position.y = 1.12
	elif id == "clockwork_deer":
		_curio_model.scale = Vector3.ONE * 0.78
		visual_root.position.y = 2.43
		_deer_motion = preload("res://scripts/clockwork_deer_motion.gd").new()
		_deer_motion.bind(_curio_model)
	if id == "clockwork_deer" and hero_motion != null:
		hero_motion.action = &""
		hero_motion.perform(&"PianoRest")
		hero_motion.player.advance(0.1)
		hero_motion.skeleton.force_update_all_bone_transforms()
		var bone := hero_motion.skeleton.find_bone("Thigh.L")
		if bone >= 0:
			var hip := hero_motion.skeleton.to_global(hero_motion.skeleton.get_bone_global_pose(bone).origin)
			var seat := 2.01 * 0.78
			visual_root.position.y += clampf(global_position.y + seat + 0.13 - hip.y, -0.55, 0.55)
	_curio_rider_height = visual_root.position.y
	return true


func use_curio(id: String) -> bool:
	var removing := _curio_mode == id
	var ok := _toggle_curio(id)
	var host := get_tree().current_scene
	if host != null and host.get("hud") != null:
		var name_text := "弹簧蛙靴" if id == "spring_boots" else "焦糖机械鹿"
		var message := "已收回 · " + name_text if removing else ("蛙靴已穿戴 · Space 高跳 / 空中再按一次" if id == "spring_boots" else "机械鹿已骑乘 · WASD 移动 / Space 跳跃")
		if not ok:
			message = "请在雪原安全的地面上使用" if not _curio_allowed(id) or not is_on_floor() else "当前状态不能使用奇物"
		host.hud.show_notice(message)
	return ok


func _curio_move(movement: Vector3, delta: float) -> void:
	velocity.x = move_toward(velocity.x, movement.x * 11.8, delta * 22.0)
	velocity.z = move_toward(velocity.z, movement.z * 11.8, delta * 22.0)
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = 8.6
	elif is_on_floor() and velocity.y <= 0.0:
		velocity.y = -0.8
	else:
		velocity.y -= gravity * delta
	move_and_slide()
	if movement.length_squared() > 0.02:
		var angle := atan2(-movement.x, -movement.z)
		rotation.y = lerp_angle(rotation.y, angle, 1.0-exp(-8.0*delta))
	if is_instance_valid(_curio_model) and _deer_motion != null:
		var actual_speed := Vector2(get_real_velocity().x, get_real_velocity().z).length()
		var bounce: float = _deer_motion.step(actual_speed, is_on_floor(), velocity.y, delta)
		_curio_model.position.y = bounce
		visual_root.position.y = _curio_rider_height + bounce
	if hero_motion != null:
		hero_motion.update(0.0, move_speed, 0.0, false)


func _unhandled_key_input(event: InputEvent) -> void:
	if has_meta("steam_pan_trial"):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if code in [KEY_Z, KEY_X]:
			var item: String = "spring_boots" if code == KEY_Z else "clockwork_deer"
			if RunState.curio_owned.has(item):
				use_curio(item)
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_V:
		if is_physics_processing() and not climbing and dodge_time <= 0.0 and play_hero_action(&"Wave"):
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
		push_warning("Nailong: model has no AnimationPlayer")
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


func _build_body() -> void:
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.56
	shape.height = 1.76
	collision.shape = shape
	collision.position.y = shape.height * 0.5
	add_child(collision)

	visual_root = Node3D.new()
	visual_root.name = "NailongVisual"
	visual_root.position.y = 0.85
	add_child(visual_root)
	var model_resource := load(NAILONG_MODEL_PATH)
	if not (model_resource is PackedScene):
		model_resource = load(NAILONG_FALLBACK_PATH)
	if model_resource is PackedScene:
		var nailong: Node = model_resource.instantiate()
		nailong.name = "NailongModel"
		nailong.scale = Vector3.ONE * 2.7
		nailong.position.y = -0.85
		# Blender -Y front exports as glTF +Z; Godot player forward is -Z.
		nailong.rotation.y = PI
		visual_root.add_child(nailong)
		_configure_skin_materials(nailong)
		_configure_animation(nailong)
	else:
		_build_fallback_visual(visual_root)

	if hero_motion == null:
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

	# 涉水水体柱：跟随玩家的一圈半透明水，营造"下半身没入"观感
	water_column = MeshInstance3D.new()
	var col_mesh := CylinderMesh.new()
	col_mesh.top_radius = 0.9
	col_mesh.bottom_radius = 0.9
	col_mesh.height = 1.3
	water_column.mesh = col_mesh
	water_column.position = Vector3(0.0, 0.0, 0.0)
	var col_shader := Shader.new()
	col_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform sampler2D water_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 water_tint : source_color = vec4(0.10, 0.38, 0.68, 1.0);
uniform vec4 water_hl : source_color = vec4(0.65, 0.85, 0.97, 1.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.42;
uniform vec2 flow_dir = vec2(0.0, -0.35);
varying vec3 v_local;
void vertex() {
v_local = VERTEX;
}
void fragment() {
float ang = atan(v_local.z, v_local.x) / 6.2831853 + 0.5;
vec2 uv = vec2(ang * 3.0, v_local.y * 1.1 + TIME * flow_dir.y);
vec3 tex = texture(water_tex, uv).rgb;
float lum = dot(tex, vec3(0.333));
vec3 col = mix(water_tint.rgb, water_hl.rgb, smoothstep(0.3, 0.85, lum) * 0.6);
float fade_top = 1.0 - smoothstep(0.30, 0.62, v_local.y);
float fade_bot = smoothstep(-0.62, -0.30, v_local.y);
ALBEDO = col;
ALPHA = base_alpha * fade_top * fade_bot;
}
"""
	var col_mat := ShaderMaterial.new()
	col_mat.shader = col_shader
	var water_tex_res: Texture2D = load("res://assets/Textures/waterfall_texture_colored.png")
	if water_tex_res != null:
		col_mat.set_shader_parameter("water_tex", water_tex_res)
	water_column.material_override = col_mat
	water_column.visible = false
	add_child(water_column)
	_build_lake_wet_fx()


func _configure_skin_materials(model: Node) -> void:
	# glTF includes COLOR_0; explicitly enable it on imported Godot materials.
	for mesh_node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		for surface in mesh_instance.mesh.get_surface_count():
			var source := mesh_instance.get_active_material(surface)
			if source is StandardMaterial3D:
				var material := source.duplicate() as StandardMaterial3D
				# 顶点色是角色唯一的颜色来源，albedo 必须留白，否则整体被压暗发灰
				material.vertex_color_use_as_albedo = true
				material.vertex_color_is_srgb = true
				material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
				material.metallic = 0.0
				material.roughness = 0.72
				material.metallic_specular = 0.29
				# 雪地里保留柔和边缘光。
				material.rim_enabled = true
				material.rim = 0.35
				material.rim_tint = 0.65
				material.clearcoat_enabled = false
				mesh_instance.set_surface_override_material(surface, material)


func _play_pan_swing() -> void:
	UiSfx.play_pan_swing(self)
	if hero_motion != null:
		play_hero_action(&"PanSwing")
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
		locomotion_clip = StringName()
	dodge_presentation.start(dodge_side)


func _finish_dodge(landed: bool) -> void:
	dodge_presentation.finish(landed)
	locomotion_clip = StringName()
	if hero_motion != null:
		hero_motion.end_dodge()
	elif animation_player != null and not idle_clip.is_empty():
		animation_player.play(idle_clip, 0.12)
	if landed and _lake_state == LakeState.NONE and water_zone != null \
			and water_zone.is_on_lake(global_position) and water_zone.ice_is_solid(global_position):
		if water_zone.ice_landing(global_position, 6.0):
			_begin_lake_fall()


func _spawn_action_flash(color: Color, radius: float, duration: float) -> void:
	var flash := MeshInstance3D.new()
	if _action_flash_mesh == null:
		_action_flash_mesh = CylinderMesh.new()
		_action_flash_mesh.top_radius = 1.0
		_action_flash_mesh.bottom_radius = 1.0
		_action_flash_mesh.height = 0.035
	flash.mesh = _action_flash_mesh
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.position = Vector3(0.0, 0.08, -0.75 if color.r > color.b else 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.material_override = material
	add_child(flash)
	flash.scale = Vector3(0.35 * radius, 1.0, 0.35 * radius)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash, "scale", Vector3(radius, 1.0, radius), duration)
	tween.tween_property(material, "albedo_color:a", 0.0, duration)
	tween.chain().tween_callback(flash.queue_free)


func _build_fallback_visual(visual_root: Node3D) -> void:
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.52
	capsule.height = 1.7
	body.mesh = capsule
	body.position.y = 0.0
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("ffd45f")
	material.roughness = 0.65
	body.material_override = material
	visual_root.add_child(body)


func _handle_climb(delta: float) -> void:
	if Input.is_action_just_pressed("jump"):
		climbing = false
		_ladder_lock = 0.35
		velocity = global_transform.basis.z * 2.5 + Vector3.UP * JUMP_SPEED
		_jumping = true
		move_and_slide()
		_update_locomotion()
		return
	var lnode := _ladder as Node3D
	var up_in := 0.0
	if Input.is_action_pressed("move_forward"):
		up_in += 1.0
	if Input.is_action_pressed("move_back"):
		up_in -= 1.0
	if Input.is_action_just_pressed("dodge"):
		up_in = -3.0
	var lp := lnode.global_transform.affine_inverse() * global_position
	# 位置控制：贴到梯轴外侧 0.55 米（坡面法线方向），避免与雪堆穿模
	lp.x = 0.0
	lp.z = 0.55
	lp.y = clampf(lp.y + up_in * climb_speed * delta, 0.0, 13.4)
	# The station ladder ends at a marked, collision-backed point on the deck.
	if lp.y >= 13.3 and up_in > 0.0:
		var deck_exit := lnode.get_node_or_null("DeckExit") as Marker3D
		if deck_exit != null:
			global_position = deck_exit.global_position
		else:
			global_position = Vector3(lnode.global_position.x, 13.15, lnode.global_position.z - 3.2)
		velocity = Vector3.ZERO
		reset_physics_interpolation()
		climbing = false
		_ladder_lock = 0.8
		return
	# 到底或主动下梯
	if lp.y <= 0.01 and up_in <= 0.0:
		climbing = false
		return
	global_position = lnode.global_transform * lp
	velocity = Vector3.ZERO
	# The ladder sets height directly, so ground snap must not undo the first rung.
	var snap_length := floor_snap_length
	floor_snap_length = 0.0
	move_and_slide()
	floor_snap_length = snap_length
	rotation.y = 0.0  # 面朝梯子/坡面（背离镜头）
	_update_locomotion()


func _spawn_ripple() -> void:
	# 在脚下生成一圈扩散渐隐的涟漪（水面反馈，无音效）
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.18
	torus.outer_radius = 0.34
	torus.rings = 6
	ring.mesh = torus
	ring.rotation.x = PI / 2.0
	ring.position = Vector3(0.0, 0.06, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.85, 0.98, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	add_child(ring)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(2.8, 2.8, 2.8), 0.5)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.5)
	tween.chain().tween_callback(ring.queue_free)




func _on_pan_burned() -> void:
	if health <= 0.0 or respawn_grace > 0.0:
		return
	health = maxf(0.0, health - max_health * 0.15)
	_spawn_action_flash(Color("ff351f"), 1.2, 0.35)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		died.emit()


func _pan_cooling_rate() -> float:
	return 11.0


func _uses_ember_charge() -> bool:
	return true

func spend_dish(id: String) -> bool:
	var inv := RunState.cooking_inventory
	if inv.dish_count(id) <= 0:
		return false
	inv.dishes[id] = inv.dish_count(id) - 1
	inv.changed.emit()
	return true

func meal_power() -> float:
	var boosted := spicy_shots > 0
	pan_heat.adjust(-10.0 if boosted else -18.0)
	spicy_shots = maxi(0, spicy_shots - 1)
	return damage_multiplier * (1.2 if boosted else 1.0)

func kitchen_status() -> String:
	if cooking:
		return "备餐中…"
	var id := staff_ammo if staff_mode else (pan_dish if not pan_dish.is_empty() else "fire_ring")
	if id.is_empty():
		return "法杖未装填 · Tab"
	return "%s  × %d" % [FoodData.dish_name(id), RunState.cooking_inventory.dish_count(id)]

func _tick_kitchen(delta: float) -> void:
	if input_latch:
		input_latch = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	for id in timed.keys():
		var step := minf(delta, float(timed[id]))
		if id == "bitter":
			heal(max_health * 0.0625 * step)
		timed[id] -= step
		if timed[id] <= 0:
			timed.erase(id)
			if id == "crust":
				crust_hits = 0
	var guards := RunState.guards
	max_health = 100 + 10 * int("baked_sweet_potato" in guards) - 8 * int("dark_dish" in guards)
	health = minf(health, max_health)
	health_regeneration = 0.0
	damage_reduction = 0.08 * (int("pastry_shield" in guards) + int("baked_sweet_potato" in guards))
	damage_multiplier = 1.0 + 0.28 * int("dark_dish" in guards)
	move_speed = Balance.HERO_MOVE_SPEED * (0.9 if timed.has("bitter") or crust_hits > 0 else 1.0)
	if hero_motion != null:
		hero_motion.wardrobe.combat_mode = "staff" if staff_mode else "pan"
		hero_motion.wardrobe.update(hero_motion.current, false)
		staff_reload_left = maxf(0.0, staff_reload_left - delta)
		var loaded := staff_ammo if staff_mode and staff_reload_left <= 0.0 and staff_ammo_available(staff_ammo) else ""
		hero_motion.wardrobe.update_staff_ammo(loaded, delta)
	if camera != null:
		camera.fov = lerpf(camera.fov, 50.0 if staff_mode and not has_meta("steam_pan_trial") and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else 65.0, minf(1.0,delta*12.0))
	_update_shield_visual()


func _guard_foot_dust_enabled() -> bool:
	return false


func _setup_guard_foot_dust() -> void:
	# 雪地偏亮，默认灰尘会看不见；给滑尘单独配一套蓝灰粉末和碎屑。
	var surf := TerraluxSurfaces.new()
	surf.overrides[GUARD_FOOT_SURFACE] = {
		"ground": Color(0.42, 0.48, 0.55),
		"dust": Color(0.58, 0.66, 0.74),
		"chips": 0.8,
		"grain": 1.0,
		"dust_amount": 1.1,
		"dust_rise": 0.35,
		"dust_drift": 1.2,
		"dust_life": 1.3,
		"bounce": 0.15,
		"gravity": 1.0,
		"duration": 2.0,
	}
	_guard_foot_dust = GUARD_FOOTFALL_SCRIPT.new()
	_guard_foot_dust.name = "GuardFootDust"
	_guard_foot_dust.surfaces = surf
	_guard_foot_dust.surface = GUARD_FOOT_SURFACE
	_guard_foot_dust.use_ground_y = false
	_guard_foot_dust.step_puffs = 5
	_guard_foot_dust.step_radius = 0.28
	_guard_foot_dust.step_rise = 0.16
	_guard_foot_dust.skid_puffs = 12
	_guard_foot_dust.skid_length = 1.4
	_guard_foot_dust.skid_speed = 5.0
	_guard_foot_dust.skid_width = 0.32
	_guard_foot_dust.grit_count = 6
	_guard_foot_dust.grit_size = 0.05
	_guard_foot_dust.grit_speed = 2.0
	_guard_foot_dust.grit_life = 0.8
	_configure_guard_foot_dust(_guard_foot_dust)
	add_child(_guard_foot_dust)
	_guard_last_footstep_timer = footstep_timer
	_guard_was_on_floor = is_on_floor()


## 子类可以在节点入树前改试炼场/章节专属的滑尘参数。
func _configure_guard_foot_dust(_dust: TerraluxFootfall3D) -> void:
	pass


## 行走/闪避时把尘团放到角色身后，避免脚边和身前也铺一层灰。
func _guard_dust_position() -> Vector3:
	var pos := global_position
	pos.y += 0.06
	var flat := Vector2(velocity.x, velocity.z)
	if dodge_time > 0.0 and dodge_direction.length_squared() > 0.0001:
		flat = Vector2(dodge_direction.x, dodge_direction.z)
	var behind: Vector3
	if flat.length_squared() > 0.04:
		behind = Vector3(-flat.x, 0.0, -flat.y).normalized()
	else:
		behind = global_transform.basis.z
		behind.y = 0.0
		if behind.length_squared() < 0.0001:
			behind = Vector3.FORWARD
		behind = behind.normalized()
	pos += behind * 0.55
	return pos


func _update_guard_foot_dust(previous_vertical_speed: float) -> void:
	if _guard_foot_dust == null:
		return
	# 未装备时同步状态，避免刚装上时补放一堆旧脚步。
	if not _guard_foot_dust_enabled():
		_guard_last_footstep_timer = footstep_timer
		_guard_was_dodging = dodge_time > 0.0
		_guard_was_on_floor = is_on_floor()
		return
	var foot_pos := _guard_dust_position()
	# 父类每次踏步都会把 footstep_timer 重置成新的间隔，借此在身后补一小团灰尘。
	if footstep_timer > _guard_last_footstep_timer + 0.01:
		_guard_foot_dust.step(foot_pos, GUARD_FOOT_SURFACE)
	_guard_last_footstep_timer = footstep_timer
	# 闪避起步时沿反方向铺一条滑尘。
	var dodging := dodge_time > 0.0
	if dodging and not _guard_was_dodging:
		var slide := Vector3(dodge_direction.x, 0.0, dodge_direction.z)
		if slide.length_squared() < 0.0001:
			slide = global_transform.basis.z
		_guard_foot_dust.skid(foot_pos, -slide.normalized())
	_guard_was_dodging = dodging
	# 从空中落地时给一个扩散圆环。
	var on_floor := is_on_floor()
	if on_floor and not _guard_was_on_floor:
		_guard_foot_dust.land(foot_pos, clampf(absf(previous_vertical_speed), 3.0, 12.0))
	_guard_was_on_floor = on_floor

func restore_checkpoint(at: Vector3) -> void:
	var trial := get_tree().get_first_node_in_group("steam_pan_trial")
	if is_instance_valid(trial):
		trial.reset_flight()
	_clear_curio()
	_cancel_lake_state()
	_end_spring_swim()
	_spring_launch_time = 0.0
	_lake_wet_time = 0.0
	climbing = false
	_jumping = false
	cooking = false
	input_latch = true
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

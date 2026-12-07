extends "res://scripts/player.gd"
## 试炼场专用玩家：第三发冰沙弹改为水平直飞的强化弹；脚步尘保留淡版。
## 酥皮护盾和烤红薯加号现在由 player.gd 统一处理，主场景表现一致。

const TRIAL_ICE_BOOST := preload("res://scripts/ice_shot_boost.gd")

var _trial_ice_count := 0


func _fire_projectile() -> void:
	if has_meta("opening_combat"):
		get_meta("opening_combat").serve()
		return
	_trial_ice_count += 1
	if _trial_ice_count % 3 != 0:
		super._fire_projectile()
		return

	# 清掉父类的计数，避免下一发又触发主场景那套追踪强化。
	_ice_shot_count = 0

	var heat_damage := 1.0 if travel_combat else pan_heat.damage_scale()
	if travel_combat:
		heat_damage *= meal_power() / maxf(damage_multiplier, 0.001)
	else:
		pan_heat.adjust(-18.0)
	play_hero_action(&"Cast")
	_spawn_action_flash(Color(0.44, 0.82, 1.0, 0.42), 0.52, 0.16)

	var muzzle := global_position + Vector3.UP * 0.75
	var forward := -global_transform.basis.z
	if travel_combat:
		forward = _aim_direction()
	var recipe_slow := 0.4 if travel_combat else slow_strength
	if not pan_heat.is_cold() and active_recipes.has("ice_shot"):
		recipe_slow = maxf(recipe_slow, 0.4)
	if recipe_slow <= 0.0:
		super._fire_projectile()
		return

	var shot_damage := projectile_damage * damage_multiplier * heat_damage

	# 发射瞬间锁定一个目标点，飞行途中不再修正：
	# 取目标碰撞判定点的高度水平直飞，才能进入 ice_shot_boost 的命中半径。
	var target := _find_ice_shot_target(forward)
	var aim := muzzle + forward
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
	var start := muzzle + flat * 1.0
	start.y = aim.y

	var boost := TRIAL_ICE_BOOST.new()
	get_tree().current_scene.add_child(boost)
	boost.configure(start, null, shot_damage, recipe_slow, flat, false)


# 试炼场原本就演示这套滑尘，所以这里强制常驻；
# 实际节点和触发都由 player.gd 的 _guard_foot_dust 统一处理，避免重复。
func _guard_foot_dust_enabled() -> bool:
	return true


# 试炼场只在身后留一小撮淡蓝灰滑尘，不做脚边大团扬尘。
func _configure_guard_foot_dust(dust: TerraluxFootfall3D) -> void:
	dust.life = 0.9
	dust.opacity = 0.45
	dust.dust_amount = 1.1
	dust.step_puffs = 6
	dust.step_radius = 0.28
	dust.step_rise = 0.16
	dust.skid_puffs = 8
	dust.skid_length = 0.9
	dust.skid_width = 0.22
	dust.grit_count = 0
	dust.grit_life = 0.5
	var surf: TerraluxSurfaces = dust.surfaces
	surf.overrides[GUARD_FOOT_SURFACE] = {
		"ground": Color(0.56, 0.63, 0.70),
		"dust": Color(0.70, 0.79, 0.88),
		"chips": 0.05,
		"grain": 0.3,
		"dust_amount": 1.2,
		"dust_rise": 0.4,
		"dust_drift": 1.0,
		"dust_life": 1.2,
		"bounce": 0.1,
		"gravity": 1.0,
		"duration": 1.8,
	}

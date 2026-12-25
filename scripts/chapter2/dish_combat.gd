class_name DishCombat
extends RefCounted
## 第二章战斗料理的结算层：形状判定 / 伤害倍率 / 灼烧与减速 / 防护位 / 限时 buff。
## 这里只碰数据和敌人接口，不生成任何特效——特效归 dish_fx，方便 headless 断言。
##
## 伤害口径（与方案 §3.2 一致）：
##   H（挥锅伤害）= basic_damage × damage_multiplier × 火候倍率
##   R（远程伤害）= projectile_damage × damage_multiplier
## 近身料理的 damage 是 H 的倍数，远程弹药的 damage 是 R 的倍数。

const Balance := preload("res://scripts/combat_balance.gd")
const MELEE := "melee"
const AMMO := "ammo"
const GUARD := "guard"
const SUPPLY := "supply"

## 第一章留下来的四道防护菜：火山篇不做新数值，但老档和老菜继续算数。
const LEGACY_GUARD := {
	"pastry_shield": {"reduction": 0.08},
	"baked_sweet_potato": {"max_health": 10.0, "reduction": 0.08},
	"dark_dish": {"max_health": -8.0, "damage": 0.28},
}

## 4 道火山攻击料理的全部参数。改数值只改这张表，UI / 自检都读它。
const SPEC := {
	# ---- 近身（锅左键，消耗 1 份）----
	"dish_kebab": {"name": "魔法烤肉串", "category": MELEE, "shape": "ring",
		"radius": 4.0, "damage": 1.10, "burn_dps": 0.20, "burn_seconds": 2.0},
	# 魔法咖喱饭：玩家指定地面落点（targeted），落点半径内结算；shape 仍保留 cone 以兼容旧接口 cast_melee
	"dish_curry_rice": {"name": "魔法咖喱饭", "category": MELEE, "shape": "cone",
		"radius": 3.5, "angle": 90.0, "damage": 1.30, "slow": 0.30, "slow_seconds": 2.0,
		"targeted": true, "target_range": 5.0},
	# ---- 远程（法杖左键发射，消耗 1 份库存）----
	"dish_pizza": {"name": "披萨", "category": AMMO, "shape": "fan",
		"shots": 3, "spread": 12.0, "damage": 0.50},
	"dish_corn_tortilla": {"name": "玉米饼", "category": AMMO, "shape": "single",
		"shots": 1, "damage": 1.50, "pierce": 3},

}


## 每秒回复最大生命的比例。持续回复类的菜都从这里取，别在 tick 里写魔法数。
const HEAL_RATE := {
	"dish_tent_soup": 0.05,
	"bitter": 0.0625,
}



static func spec(dish_id: String) -> Dictionary:
	return SPEC.get(dish_id, {})


static func category(dish_id: String) -> String:
	return String(spec(dish_id).get("category", ""))


static func is_melee(dish_id: String) -> bool:
	return category(dish_id) == MELEE


static func is_ammo(dish_id: String) -> bool:
	return category(dish_id) == AMMO


static func is_guard(dish_id: String) -> bool:
	return category(dish_id) == GUARD


static func is_supply(dish_id: String) -> bool:
	return category(dish_id) == SUPPLY


# ------------------------------------------------------------------ 近身
## 一次近身施放的伤害（还没乘形状判定）。火候倍率现取，和挥锅同一套算法。
static func melee_damage(hero, dish_id: String) -> float:
	var entry := spec(dish_id)
	if entry.is_empty():
		return 0.0
	var heat := 1.0
	if hero.pan_heat != null:
		heat = float(hero.pan_heat.damage_scale())
	return float(hero.basic_damage) * float(hero.damage_multiplier) * heat * float(entry.get("damage", 1.0)) * RunState.snow_core_damage_scale("pot")


## 环 / 扇形的命中判定 + 结算。返回 {hits, damage, points}，特效与音效交给调用方。
static func cast_melee(hero, dish_id: String) -> Dictionary:
	var entry := spec(dish_id)
	if entry.is_empty() or String(entry["category"]) != MELEE:
		return {}
	var forward: Vector3 = -hero.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD
	var cone := String(entry.get("shape", "ring")) == "cone"
	var cos_limit := cos(deg_to_rad(float(entry.get("angle", 90.0)) * 0.5))
	var hits: Array = []
	for node in hero.get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node3D
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		var offset: Vector3 = enemy.global_position - hero.global_position
		offset.y = 0.0
		var reach := float(entry.get("radius", 3.0)) + (1.25 if bool(enemy.get("is_boss")) else 0.0)
		if offset.length() > reach:
			continue
		if cone:
			var direction := offset.normalized() if offset.length() > 0.01 else forward
			if forward.dot(direction) < cos_limit:
				continue
		hits.append(enemy)
	return _settle_hits(entry, hero, dish_id, hits, hero.global_position, forward)


## 指定地面区域（魔法咖喱饭）：以玩家选定的落点 center 为圆心，半径内所有敌人结算同一套伤害/减速。
## 与 cast_melee 共用 _settle_hits，数值只从 SPEC 读：沿用现有近身料理的 130% 与减速 30% / 2 秒。
static func cast_area(hero, dish_id: String, center: Vector3) -> Dictionary:
	var entry := spec(dish_id)
	if entry.is_empty() or String(entry["category"]) != MELEE:
		return {}
	var forward: Vector3 = -hero.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD
	var hits: Array = []
	for node in hero.get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node3D
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		var offset: Vector3 = enemy.global_position - center
		offset.y = 0.0
		var reach := float(entry.get("radius", 3.0)) + (1.25 if bool(enemy.get("is_boss")) else 0.0)
		if offset.length() > reach:
			continue
		hits.append(enemy)
	var result := _settle_hits(entry, hero, dish_id, hits, center, forward)
	if not result.is_empty():
		result["center"] = center
	return result


## 命中点一起带出去：特效层要按真实落点一个个演，不能自己再猜一遍位置。
## origin 是范围圆心（环/扇形是玩家自己，指定区域是落点），击退方向从圆心向外推。
static func _settle_hits(entry: Dictionary, hero, dish_id: String, hits: Array,
		origin: Vector3, forward: Vector3) -> Dictionary:
	var damage := melee_damage(hero, dish_id)
	var points: Array[Vector3] = []
	for enemy in hits:
		var push: Vector3 = enemy.global_position - origin
		push.y = 0.0
		push = push.normalized() if push.length_squared() > 0.0001 else forward
		points.append(enemy.global_position)
		enemy.take_damage(damage, push * 4.5)
		if entry.has("burn_dps") and enemy.has_method("apply_burn"):
			enemy.call("apply_burn", damage * float(entry["burn_dps"]), float(entry.get("burn_seconds", 2.0)))
		if entry.has("slow") and enemy.has_method("apply_slow"):
			enemy.call("apply_slow", float(entry["slow"]), float(entry.get("slow_seconds", 2.0)))
	return {"hits": hits.size(), "damage": damage, "points": points}


# ------------------------------------------------------------------ 远程
## 一次远程施放的弹道参数。真正生成弹体的是玩家（它手上才有 projectile.tscn）。
static func fire_ammo(hero, dish_id: String) -> Dictionary:
	var entry := spec(dish_id)
	if entry.is_empty() or String(entry["category"]) != AMMO:
		return {}
	var damage: float = float(hero.projectile_damage) * float(hero.damage_multiplier) * float(entry.get("damage", 1.0))
	return {
		"shots": int(entry.get("shots", 1)),
		"damage": damage,
		"pierce": int(entry.get("pierce", 1)),
		"spread": float(entry.get("spread", 0.0)),
		"slow": float(entry.get("slow", 0.0)),
	}


# ------------------------------------------------------------------ 防护
## 把防护位换算成面板加成。纯函数：自检直接拿 id 数组调，不用建玩家。
static func guard_stats(guards: Array) -> Dictionary:
	var stats := {
		"max_health": 100.0, "reduction": 0.0, "regen": 0.0,
		"damage": 0.0, "move": 1.0, "still_regen": 0.0,
	}
	for raw in guards:
		var id := String(raw)
		var entry: Dictionary = spec(id)
		if entry.is_empty() or String(entry.get("category", "")) != GUARD:
			entry = LEGACY_GUARD.get(id, {})
		if entry.is_empty():
			continue
		stats.max_health += float(entry.get("max_health", 0.0))
		stats.reduction += float(entry.get("reduction", 0.0))
		stats.regen += float(entry.get("regen", 0.0))
		stats.damage += float(entry.get("damage", 0.0))
		stats.still_regen += float(entry.get("still_regen", 0.0))
		stats.move *= float(entry.get("move", 1.0))
	return stats


# ------------------------------------------------------------------ 每帧
## 料理的持续部分：限时 buff 计时、防护位换算、移速与减伤。
## 从 cave_player._physics_process 每帧调一次，章二因此必须常开 travel_combat。
static func tick(hero, delta: float) -> void:
	if bool(hero.input_latch):
		hero.input_latch = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	for id in hero.timed.keys():
		var step := minf(delta, float(hero.timed[id]))
		if HEAL_RATE.has(id):
			hero.heal(float(hero.max_health) * float(HEAL_RATE[id]) * step)
		hero.timed[id] = float(hero.timed[id]) - step
		if float(hero.timed[id]) <= 0.0:
			hero.timed.erase(id)
			if id == "crust":
				hero.crust_hits = 0
	var stats := guard_stats(RunState.guards)
	hero.max_health = stats.max_health
	hero.health = minf(float(hero.health), float(hero.max_health))
	hero.health_regeneration = stats.regen
	if hero.pan_heat != null:
		hero.pan_heat.heat_gain_mult = 1.0
		hero.pan_heat.cooling_mult = 1.0
	hero.damage_reduction = minf(0.75, stats.reduction)
	hero.damage_multiplier = 1.0 + stats.damage
	hero.move_speed = Balance.HERO_MOVE_SPEED * stats.move \
			* (0.9 if hero.timed.has("bitter") or int(hero.crust_hits) > 0 else 1.0)


# ------------------------------------------------------------------ 补给
## 保留接口兼容跨章节背包；当前没有新火山补给料理。
static func use_supply(_hero, _dish_id: String) -> bool:
	return false

extends RefCounted
## Shared recipe lookup, heat requirements and atomic inventory settlement.
const Recipes = preload("res://scripts/recipe_system.gd")
const Heat = preload("res://scripts/pan_heat.gd")
const DARK := {"black_salt":"dark_dish", "chili":"spicy", "caramel":"bitter", "ice":"cold", "flour":"crust"}
# Doneness is independent of pan temperature. The green band is the serving window.
const READY_FROM := 45.0
const READY_TO := 70.0
const STIR_PROGRESS := 7.0
const COOK_RATE := 12.0
const TOO_HOT_RATE := 22.0
const SERVE_COST := 18.0

static func entries(chapter: int = 1) -> Array:
	if chapter == 1 and RunState.chapter_mode and not RunState.snow_route_unlocked:
		return [["ice_shot", "ice_shot", "fruit", "ice"]]
	var result := []
	for id in Recipes.RECIPE_DETAILS:
		var pair: Array = Recipes.RECIPE_DETAILS[id].ingredients
		if pair.size() == 2:
			result.append([id, id, pair[0], pair[1]])
	for data in FoodData.RECIPES:
		# 第二章的魔法烤肉串 / 魔法咖喱饭：调查过初代魔法师的料理手稿才解锁
		if data.id in ["kebab", "curry_rice"] and not Ch02State.recipe_unlocked(String(data.id)):
			continue
		result.append([data.id, data.dish, data.inputs[0], data.inputs[1]])
	for id in DARK:
		result.append([DARK[id], DARK[id], FoodData.BURNT, id])
	for id in FoodData.ingredient_ids():
		if id not in ["black_salt", FoodData.BURNT]:
			result.append(["dark_dish", "dark_dish", "black_salt", id])
	return result

static func match_pair(a: String, b: String, chapter: int = 1) -> Array:
	if a == b or a.is_empty() or b.is_empty():
		return []
	for row in entries(chapter):
		if [a,b].has(row[2]) and [a,b].has(row[3]):
			return row
	return []

static func heat_range(dish: String) -> Vector2:
	match dish:
		"ice_shot", "cold": return Vector2(0, Heat.COLD_LIMIT)
		"fire_ring", "dish_kebab", "dish_curry_rice": return Vector2(Heat.WOK_HEAT, Heat.OVERHEAT_LIMIT + 0.001)
		"pastry_shield", "dark_dish", "spicy", "bitter", "crust": return Vector2(Heat.COLD_LIMIT, Heat.OVERHEAT_LIMIT + 0.001)
		_: return Vector2(Heat.COLD_LIMIT, Heat.WOK_HEAT)

static func heat_hint(dish: String) -> String:
	var limits := heat_range(dish)
	if limits.x == 0: return "冷锅 0–24"
	if limits.x == Heat.WOK_HEAT: return "旺火 60–85"
	if limits.y > Heat.OVERHEAT_LIMIT: return "温锅至旺火 25–85"
	return "温锅 25–59"

static func heat_is_valid(dish: String, heat: float) -> bool:
	var limits := heat_range(dish)
	return heat >= limits.x and heat < limits.y

static func advance_progress(dish: String, heat: float, progress: float, delta: float, stirred := false) -> float:
	var limits := heat_range(dish)
	# Below the recipe's temperature, the food isn't cooking yet.
	if heat < limits.x:
		return progress
	var rate := COOK_RATE if heat < limits.y else TOO_HOT_RATE
	return clampf(progress + rate * delta + (STIR_PROGRESS if stirred else 0.0), 0.0, 100.0)

static func ready_to_serve(dish: String, heat: float, progress: float) -> bool:
	return not dish.is_empty() and progress >= READY_FROM and progress <= READY_TO and heat_is_valid(dish, heat)

static func settle(data: Array, burnt: bool = false, quality: String = "火候正好", first_cook: bool = false) -> Dictionary:
	var candidate := FoodData.find_recipe(String(data[2]), String(data[3]))
	if not Ch02State.recipe_unlocked(String(candidate.get("id", ""))):
		return {"ok": false, "message": "尚未解锁：先调查紫帐篷旧料理手稿，食材未消耗。"}
	var inv := RunState.cooking_inventory
	var old_ingredients := inv.ingredients.duplicate()
	var old_dishes := inv.dishes.duplicate()
	var old_journal := RunState.cooking_journal.duplicate()
	var old_quest := RunState.quest_items.duplicate()
	var old_consumed := RunState.cooking_consumed.duplicate()
	if not inv.take_pair(data[2], data[3]):
		return {"ok":false, "message":"食材不足，没有消耗。"}
	for id in [data[2], data[3]]:
		RunState.cooking_consumed[id] = int(RunState.cooking_consumed.get(id, 0)) + 1
	var dish := String(data[1])
	var amount := 1
	var lucky := false
	if burnt or dish.is_empty():
		dish = FoodData.BURNT
		inv.add_ingredient(dish)
	else:
		# Preserve carried cooking's original ammunition portions.
		amount = 3 if dish == "ice_shot" else 1
		lucky = RunState.consume_lucky_cooking_bonus()
		amount += 1 if lucky else 0
		inv.add_dish(dish, amount)
		if not RunState.cooking_journal.has(data[0]):
			RunState.cooking_journal.append(data[0])
		if first_cook and not RunState.has_item("_dounai_first_cooked"):
			RunState.give_item("_dounai_first_cooked")
	if RunState.save_progress() != OK:
		inv.ingredients = old_ingredients
		inv.dishes = old_dishes
		RunState.cooking_journal.assign(old_journal)
		RunState.quest_items = old_quest
		RunState.cooking_consumed = old_consumed
		inv.changed.emit()
		return {"ok":false, "message":"保存失败，食材已退回。"}
	var name := FoodData.ingredient_name(dish) if dish == FoodData.BURNT else FoodData.dish_name(dish)
	return {"ok":true, "dish":dish, "amount":amount, "message":("%s · %s ×%d 已放入背包" % ["糊锅" if dish == FoodData.BURNT and quality == "火候正好" else quality, name, amount]) + (" · 幸运鳞片额外一份" if lucky else "")}

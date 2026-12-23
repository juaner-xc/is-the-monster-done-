class_name CookingSystem
extends Node
## 料理合成逻辑：只做「配方匹配 + 扣料 + 产出」，不碰 UI、不碰场景。
## 外部通过信号监听结果，方便后续接任务、成就或音效。

signal dish_crafted(dish_id: String, recipe_id: String)
signal craft_failed(id_a: String, id_b: String, reason: String)

const FAIL_EMPTY := "empty"
const FAIL_SAME := "same"
const FAIL_MISSING := "missing"
const FAIL_NO_RECIPE := "no_recipe"
const FAIL_BURNT := "burnt"
## 表针最多再走两格：一格多出一份，第二格必糊
const MAX_NOTCHES := 2

var inventory: FoodInventory


func setup(inv: FoodInventory) -> void:
	inventory = inv


## 只预判结果，不消耗食材（供 UI 实时提示用）
func preview(id_a: String, id_b: String) -> Dictionary:
	if id_a.is_empty() or id_b.is_empty():
		return _failure(id_a, id_b, FAIL_EMPTY)
	if id_a == id_b:
		return _failure(id_a, id_b, FAIL_SAME)
	if not _has_stock(id_a, id_b):
		return _failure(id_a, id_b, FAIL_MISSING)
	var recipe := FoodData.find_recipe(id_a, id_b)
	if recipe.is_empty():
		return _failure(id_a, id_b, FAIL_NO_RECIPE)
	return {
		"ok": true,
		"recipe_id": String(recipe.get("id", "")),
		"dish_id": String(recipe.get("dish", "")),
		"message": "可以合成：%s" % FoodData.dish_name(String(recipe.get("dish", ""))),
		"reason": "",
	}


## 试做会消耗两份有效食材，成果写入手记，失败留下焦糊原料。
## notches：表针再走的格数。0 = 停在第一格直接出锅；1 = 再等半格，多出一份；2 = 烧过头，整锅糊掉。
func craft(id_a: String, id_b: String, notches: int = 0) -> Dictionary:
	if inventory == null:
		return _failure(id_a, id_b, FAIL_MISSING)
	var result := preview(id_a, id_b)
	var reason := String(result["reason"])
	var overdone := notches >= MAX_NOTCHES
	if not bool(result["ok"]) and reason != FAIL_NO_RECIPE:
		craft_failed.emit(id_a, id_b, reason)
		return result
	if not inventory.has_ingredient(id_a) or not inventory.has_ingredient(id_b):
		return _failure(id_a, id_b, FAIL_MISSING)

	# 一次烹饪是一个事务：扣料、产出、手记、祝福与存档要么全部成功，要么全部回滚。
	var ingredients_before: Dictionary = inventory.ingredients.duplicate(true)
	var dishes_before: Dictionary = inventory.dishes.duplicate(true)
	var journal_before: Array = RunState.cooking_journal.duplicate()
	var lucky_before := int(RunState.quest_items.get("lucky_scale", 0))
	if not inventory.take_pair(id_a, id_b):
		return _failure(id_a, id_b, FAIL_MISSING)

	if overdone or reason == FAIL_NO_RECIPE:
		inventory.add_ingredient(FoodData.BURNT)
		if overdone:
			reason = FAIL_BURNT
	else:
		var recipe_id := String(result["recipe_id"])
		var dish_id := String(result["dish_id"])
		var base := 6 if dish_id == "ice_shot" else (3 if dish_id == "fire_ring" else 1)
		var lucky := lucky_before > 0
		var amount := base + (1 if notches == 1 else 0) + (1 if lucky else 0)
		inventory.add_dish(dish_id, amount)
		if not RunState.cooking_journal.has(recipe_id):
			RunState.cooking_journal.append(recipe_id)
		if lucky:
			RunState.take_item("lucky_scale")
		if RunState.save_progress() != OK:
			_rollback_cook(ingredients_before, dishes_before, journal_before, lucky_before)
			return {"ok": false, "message": "存档失败，食材和料理已恢复，请重试。", "reason": "save_failed"}
		result["message"] = "火候正好，%s ×%d 已放入背包并记入手记。" % [FoodData.dish_name(dish_id), amount]
		dish_crafted.emit(dish_id, recipe_id)
		return result

	if RunState.save_progress() != OK:
		_rollback_cook(ingredients_before, dishes_before, journal_before, lucky_before)
		return {"ok": false, "message": "存档失败，食材已恢复，请重试。", "reason": "save_failed"}
	craft_failed.emit(id_a, id_b, reason)
	return _failure(id_a, id_b, reason)


func _rollback_cook(ingredients_before: Dictionary, dishes_before: Dictionary, journal_before: Array, lucky_before: int) -> void:
	inventory.ingredients = ingredients_before
	inventory.dishes = dishes_before
	RunState.cooking_journal = journal_before
	if lucky_before > 0:
		RunState.quest_items["lucky_scale"] = lucky_before
	else:
		RunState.quest_items.erase("lucky_scale")
	inventory.changed.emit()


func failure_text(reason: String) -> String:
	match reason:
		FAIL_EMPTY:
			return "请先在两侧各放入一种食材。"
		FAIL_SAME:
			return "需要两种不同的食材。"
		FAIL_MISSING:
			return "背包里没有足够的食材。"
		FAIL_NO_RECIPE:
			return "试做失败会消耗两份食材，得到「糊掉的东西」。"
		FAIL_BURNT:
			return "火候过了，整锅糊了。糊掉的东西还能当配料。"
	return "合成失败。"


func _has_stock(id_a: String, id_b: String) -> bool:
	if inventory == null:
		return false
	if not inventory.has_ingredient(id_a, 1):
		return false
	if id_a == id_b:
		return inventory.has_ingredient(id_b, 2)
	return inventory.has_ingredient(id_b, 1)


func _failure(id_a: String, id_b: String, reason: String) -> Dictionary:
	return {
		"ok": false,
		"recipe_id": "",
		"dish_id": "",
		"message": failure_text(reason),
		"reason": reason,
	}

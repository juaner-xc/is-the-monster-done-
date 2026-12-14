extends CanvasLayer
## 雪原公共灶台的料理合成界面。
## 复用食堂「试做」页的外观与机制（选两种食材→合成→写入烹饪日志），
## 但不依赖食堂场景、锅具、火候、灶台位置。
## 调用：new → add_child(host) → open()；关闭发 closed 信号。

signal closed

const Book := preload("res://scripts/book_ui.gd")
const Recipes := preload("res://scripts/recipe_system.gd")

var choose_dish_directly := false
var at_hot_spring := false
var _shell: ColorRect
var _body: VBoxContainer
var _scroll: ScrollContainer
var _first := ""
var _paused_before := false
var _mouse_before := Input.MOUSE_MODE_CAPTURED
var _opened := false
var _result := ""


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	Book.install(root)
	_shell = ColorRect.new()
	_shell.color = Color("16201ef5")
	_shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_shell)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shell.add_child(center)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(600, 440)
	center.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	_scroll.add_child(_body)
	_refresh()


func open() -> void:
	if _opened:
		return
	_opened = true
	_paused_before = get_tree().paused
	_mouse_before = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


func close() -> void:
	if not _opened:
		return
	_opened = false
	_first = ""
	get_tree().paused = _paused_before
	Input.mouse_mode = _mouse_before
	queue_free()
	closed.emit()


func is_open() -> bool:
	return _opened


func _unhandled_input(event: InputEvent) -> void:
	if not _opened:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		close()


func _refresh() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	if at_hot_spring:
		_show_spring_recipes()
		return
	if choose_dish_directly:
		_show_stove_recipes()
		return
	_body.add_child(Book.label("食谱合成料理", 32, Book.GOLD))
	_body.add_child(Book.paragraph("在公共灶台挑两种食材试做。", 18, Book.MUTED))
	if _first == "":
		_body.add_child(Book.label("选两种食材", 19))
	else:
		_body.add_child(Book.label("已选　" + FoodData.ingredient_name(_first) + "　（再点一个即开始烹饪）", 19))
	var ids := RunState.cooking_inventory.ingredient_ids()
	if ids.is_empty():
		_body.add_child(Book.paragraph("背包里还没有食材，先去雪原捡一些吧。", 19, Book.MUTED))
	for id in ids:
		if id != _first:
			_cook_button(FoodData.ingredient_name(id), _select.bind(id))
	if _first != "":
		_cook_button("重选（清空已选）", func():
			_first = ""
			_refresh())
	_cook_button("返回游戏", close)


func _cook_button(title: String, action: Callable, enabled := true) -> void:
	var b := Book.button(title, false)
	b.disabled = not enabled
	b.pressed.connect(action)
	_body.add_child(b)


func _show_spring_recipes() -> void:
	_body.add_child(Book.label("温泉暖石台", 32, Book.GOLD))
	var status := "蒸汽可以解冻浆果，也可以温热雪顶奶霜。" if _result.is_empty() else _result
	_body.add_child(Book.paragraph(status, 18, Book.MUTED if _result.is_empty() else Book.GOLD))
	var inv := RunState.cooking_inventory
	var berries := inv.ingredient_count(FoodData.FROZEN_SPRING_BERRIES)
	_cook_button("解冻霜冻浆果  ·  %d/1" % berries, _thaw_berry, berries > 0)
	for recipe in FoodData.HOT_SPRING_RECIPES:
		var a: String = recipe[2]
		var b: String = recipe[3]
		var label := "%s  ·  %s %d/1 + %s %d/1" % [
			FoodData.dish_name(recipe[1]), FoodData.ingredient_name(a), inv.ingredient_count(a),
			FoodData.ingredient_name(b), inv.ingredient_count(b),
		]
		_cook_button(label, _cook_with_steam.bind(recipe), inv.has_ingredient(a) and inv.has_ingredient(b))
	var chilled := inv.dish_count("dish_sweet_cream")
	_cook_button("温热雪顶奶霜  ·  %d/1 → 温雪奶霜" % chilled, _warm_cream, chilled > 0)
	_cook_button("返回温泉", close)


func _thaw_berry() -> void:
	if not _opened:
		return
	var inv := RunState.cooking_inventory
	var previous := inv.ingredients.duplicate()
	if inv.take_ingredient(FoodData.FROZEN_SPRING_BERRIES):
		inv.add_ingredient(FoodData.THAWED_SPRING_BERRIES)
		if RunState.save_progress() == OK:
			_result = "解冻浆果 ×1 已放入背包"
		else:
			inv.ingredients = previous
			inv.changed.emit()
			_result = "保存失败，请重试。"
	_refresh()


func _cook_with_steam(recipe: Array) -> void:
	if not _opened:
		return
	var inv := RunState.cooking_inventory
	var previous_ingredients := inv.ingredients.duplicate()
	if inv.take_pair(recipe[2], recipe[3]):
		_finish_steam_dish(recipe[0], recipe[1], previous_ingredients, inv.dishes.duplicate())
	_refresh()


func _warm_cream() -> void:
	if not _opened:
		return
	var inv := RunState.cooking_inventory
	if inv.dish_count("dish_sweet_cream") == 0:
		return
	var previous_dishes := inv.dishes.duplicate()
	inv.dishes["dish_sweet_cream"] -= 1
	if inv.dishes["dish_sweet_cream"] == 0:
		inv.dishes.erase("dish_sweet_cream")
	_finish_steam_dish("warmed_snow_cream", FoodData.WARMED_SNOW_CREAM, inv.ingredients.duplicate(), previous_dishes)
	_refresh()


func _finish_steam_dish(recipe: String, dish: String, ingredients_before: Dictionary, dishes_before: Dictionary) -> void:
	var inv := RunState.cooking_inventory
	inv.add_dish(dish)
	var error := RunState.save_progress() if RunState.cooking_journal.has(recipe) else RunState.record_cooked_recipe(recipe)
	if error == OK:
		_result = FoodData.dish_name(dish) + " ×1 已放入背包"
	else:
		inv.ingredients = ingredients_before
		inv.dishes = dishes_before
		inv.changed.emit()
		_result = "保存失败，请重试。"


func _show_stove_recipes() -> void:
	_body.add_child(Book.label("湖边旧灶台", 32, Book.GOLD))
	var status := "选一道料理即可做好，成品直接放入背包。" if _result.is_empty() else _result
	_body.add_child(Book.paragraph(status, 18, Book.MUTED if _result.is_empty() else Book.GOLD))
	_cook_button("返回湖边", close)
	var inventory := RunState.cooking_inventory
	for recipe in _recipes():
		var first: String = recipe[2]
		var second: String = recipe[3]
		var ready := inventory.has_ingredient(first) and inventory.has_ingredient(second)
		var label := "%s  ·  %s %d/1 + %s %d/1" % [
			FoodData.dish_name(recipe[1]), FoodData.ingredient_name(first), inventory.ingredient_count(first),
			FoodData.ingredient_name(second), inventory.ingredient_count(second),
		]
		_cook_button(label, _cook_at_stove.bind(recipe), ready)


func _cook_at_stove(recipe: Array) -> void:
	if not _opened:
		return
	if RunState.cooking_inventory.take_pair(recipe[2], recipe[3]):
		_result = _add_finished_dish(recipe[0], recipe[1])
	else:
		_result = "食材不足。"
	_refresh()


func _select(id: String) -> void:
	if _first == "":
		_first = id
		_refresh()
		return
	var inv = RunState.cooking_inventory
	var pair := [_first, id]
	if not inv.has_ingredient(pair[0]) or not inv.has_ingredient(pair[1]):
		_first = ""
		_refresh()
		return
	var recipe_id := ""
	var dish_id := ""
	for data in _recipes():
		if pair.has(data[2]) and pair.has(data[3]):
			recipe_id = data[0]
			dish_id = data[1]
			break
	if not inv.take_pair(pair[0], pair[1]):
		return
	if not dish_id.is_empty():
		_hint(_add_finished_dish(recipe_id, dish_id))
	else:
		inv.add_ingredient(FoodData.BURNT)
		_hint("食谱合成料理 · 糊掉的东西")
		RunState.save_progress()
	_first = ""
	_refresh()


func _add_finished_dish(recipe_id: String, dish_id: String) -> String:
	var lucky := RunState.consume_lucky_cooking_bonus()
	var total := 2 if lucky else 1
	RunState.cooking_inventory.add_dish(dish_id, total)
	RunState.record_cooked_recipe(recipe_id)
	RunState.save_progress()
	return ("幸运鳞片 · 额外一份！ " if lucky else "") + FoodData.dish_name(dish_id) + " ×%d 已放入背包" % total


func _recipes() -> Array:
	if RunState.chapter_mode and not RunState.snow_route_unlocked:
		var ice_pair: Array = Recipes.RECIPE_DETAILS["ice_shot"].ingredients
		var early := [["ice_shot", "ice_shot", ice_pair[0], ice_pair[1]]]
		if RunState.has_item(preload("res://scripts/cooking_syrup.gd").SNOW_CACHE_FLAG):
			early.append(["caramel_oil", "dish_caramel_oil", "butter", "sugar"])
		return early
	var result := []
	for id in Recipes.RECIPE_DETAILS:
		var p: Array = Recipes.RECIPE_DETAILS[id].ingredients
		if p.size() == 2:
			result.append([id, id, p[0], p[1]])
	for data in FoodData.RECIPES:
		result.append([data.id, data.dish, data.inputs[0], data.inputs[1]])
	return result


func _hint(text: String) -> void:
	for node in get_tree().root.get_children():
		if node.has_method("_show_recipe_arrival") and node.get("hud") != null:
			var hud = node.get("hud")
			if hud != null and hud.has_method("show_notice"):
				hud.show_notice(text)
			return

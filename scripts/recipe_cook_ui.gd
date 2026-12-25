extends CanvasLayer
## 雪原公共灶台的料理合成界面。
## 复用旅行手记的双页书面（选两种食材→预览→确认合成→写入烹饪日志），
## 但不依赖食堂场景、锅具、火候、灶台位置。
## 调用：new → add_child(host) → open()；关闭发 closed 信号。

signal closed

const Book := preload("res://scripts/book_ui.gd")
const Session := preload("res://scripts/cooking_session.gd")
const PanHeat := preload("res://scripts/pan_heat.gd")
var shared_heat: Node
const Recipes := preload("res://scripts/recipe_system.gd")

var choose_dish_directly := false
var recipe_chapter := 1
var station_title := ""
var at_hot_spring := false
var dounai_first_cook := false
var _shell: ColorRect
var _body: VBoxContainer
var _scroll: ScrollContainer
const Surface := preload("res://scripts/recipe_book_surface.gd")
const Sfx := preload("res://scripts/ui_sfx.gd")
const DESIGN := Vector2(1160, 630)
const INK := Color("493a2c")
const MUTED := Color("7d7056")
const GREEN := Color("405a4b")
var _stage: Control
var _pages: Control
var _ingredient_scroll: ScrollContainer
var _second := ""
var _last_dish := ""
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
	root.theme = Theme.new()
	root.theme.default_font = preload("res://assets/ui/arcane_ui_font.tres")
	_shell = ColorRect.new()
	_shell.color = Color(0.035, 0.055, 0.045, 0.86)
	_shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_shell)
	if not at_hot_spring:
		_stage = Control.new()
		_stage.name = "OpenCookingBook"
		_stage.size = DESIGN
		_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shell.add_child(_stage)
		var surface := Surface.new()
		surface.size = DESIGN
		_stage.add_child(surface)
		get_viewport().size_changed.connect(_layout)
		_layout()
		_refresh()
		return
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
	if not at_hot_spring:
		Sfx.play_page_turn(self)


func close() -> void:
	if not _opened:
		return
	_opened = false
	_first = ""
	_second = ""
	get_tree().paused = _paused_before
	Input.mouse_mode = _mouse_before
	queue_free()
	closed.emit()


func is_open() -> bool:
	return _opened


func _unhandled_input(event: InputEvent) -> void:
	if not _opened:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_R]):
		get_viewport().set_input_as_handled()
		close()


func _refresh() -> void:
	if not at_hot_spring:
		_refresh_book()
		return
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_show_spring_recipes()


func _layout() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var factor := clampf(minf((viewport_size.x - 24.0) / DESIGN.x, (viewport_size.y - 24.0) / DESIGN.y), 0.2, 1.4)
	_stage.scale = Vector2.ONE * factor
	_stage.position = (viewport_size - DESIGN * factor) * 0.5


func _place(parent: Control, node: Control, rect: Rect2) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size


func _text(parent: Control, value: String, rect: Rect2, font_size: int, color := INK, centered := false) -> Label:
	var label := Book.label(value, font_size, color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(parent, label, rect)
	return label


func _style(fill: Color, border: Color, padding := 0) -> StyleBoxFlat:
	var style := Book.style(fill, border, padding)
	style.shadow_size = 0
	style.set_corner_radius_all(8)
	return style


func _button(parent: Control, title: String, rect: Rect2, action: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = title
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 20)
	var fill := GREEN if primary else Color("ead6ac")
	var ink := Color("fff0cf") if primary else INK
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_stylebox_override("normal", _style(fill, Color("b49b68")))
	button.add_theme_stylebox_override("hover", _style(fill.lightened(0.13), Color("8d744b")))
	button.add_theme_stylebox_override("pressed", _style(fill.darkened(0.12), Color("8d744b")))
	button.add_theme_stylebox_override("disabled", _style(Color("ddcba6"), Color("c5b28b")))
	button.add_theme_stylebox_override("focus", _style(Color(0,0,0,0), Color("859c78")))
	_place(parent, button, rect)
	button.pressed.connect(action)
	return button


func _icon(parent: Control, id: String, rect: Rect2, fallback := "ingredient") -> TextureRect:
	var art := TextureRect.new()
	var path := "res://assets/ui/inventory_icons/" + id + ".png"
	if not ResourceLoader.exists(path):
		path = "res://assets/ui/inventory_icons/" + fallback + ".png"
	art.texture = load(path) as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent, art, rect)
	return art


func _refresh_book() -> void:
	var previous_scroll := _ingredient_scroll.scroll_vertical if is_instance_valid(_ingredient_scroll) else 0
	if is_instance_valid(_pages):
		_stage.remove_child(_pages)
		_pages.queue_free()
	_pages = Control.new()
	_pages.size = DESIGN
	_pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_pages)
	var inv := RunState.cooking_inventory
	var finished := dounai_first_cook and RunState.has_item("_dounai_first_cooked")
	var station := station_title if not station_title.is_empty() else ("豆奶门口灶台" if dounai_first_cook else ("湖边旧灶台" if choose_dish_directly else "公共灶台"))
	_text(_pages, station, Rect2(143, 62, 400, 26), 17, MUTED)
	_text(_pages, "食材背包", Rect2(143, 94, 400, 40), 30)
	_text(_pages, "料理合成", Rect2(630, 94, 400, 40), 30)
	_button(_pages, "×", Rect2(1040, 62, 35, 34), close)
	_button(_pages, "清空", Rect2(968, 99, 92, 32), _clear_selection).disabled = _first.is_empty() and _second.is_empty()

	_ingredient_scroll = ScrollContainer.new()
	_ingredient_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place(_pages, _ingredient_scroll, Rect2(143, 155, 423, 294))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_ingredient_scroll.add_child(grid)
	var ids := inv.ingredient_ids()
	if dounai_first_cook:
		ids = ["fruit", "ice"]
	for id in ids:
		var selected := id == _first or id == _second
		var card := _button(grid, "", Rect2(0, 0, 126, 128), _select.bind(id))
		card.custom_minimum_size = Vector2(126, 128)
		card.tooltip_text = FoodData.ingredient_desc(id)
		card.disabled = finished or inv.ingredient_count(id) <= 0 or (not selected and not _second.is_empty())
		if selected:
			card.add_theme_stylebox_override("normal", _style(Color("c4d0ac"), GREEN))
			card.add_theme_stylebox_override("hover", _style(Color("d5dfbd"), GREEN))
		_icon(card, id, Rect2(23, 6, 80, 74))
		_text(card, FoodData.ingredient_name(id), Rect2(2, 78, 122, 25), 17, INK, true)
		_text(card, "×%d · 已选" % inv.ingredient_count(id) if selected else "×%d" % inv.ingredient_count(id), Rect2(2, 102, 122, 23), 16, GREEN if selected else MUTED, true)
	if ids.is_empty():
		_text(_pages, ("暂无食材，去工坊收集一些吧。" if recipe_chapter == 2 else "暂无食材，去雪原收集一些吧。"), Rect2(151, 180, 410, 28), 20, MUTED)
	_ingredient_scroll.set_deferred("scroll_vertical", previous_scroll)
	# 第二章的备用小灶同样给出「已解锁食谱」列表：手稿解锁的魔法烤肉串 / 魔法咖喱饭会列在这里，
	# 选中只代填两种食材，仍要点「开始合成」走原有烹饪流程，不会直接发放成品。
	if (choose_dish_directly or recipe_chapter == 2) and not finished:
		var menu := OptionButton.new()
		menu.add_item("按食谱选择料理")
		var entries := _recipes()
		if recipe_chapter == 2:
			entries = _unlocked_chapter_entries()
			menu.set_item_text(0, "选择已解锁食谱" if not entries.is_empty() else "首次试做成功后解锁食谱")
		for recipe in entries:
			menu.add_item(FoodData.dish_name(recipe[1]) + " · " + FoodData.ingredient_name(recipe[2]) + " + " + FoodData.ingredient_name(recipe[3]))
			menu.set_item_disabled(menu.item_count - 1, not inv.has_ingredient(recipe[2]) or not inv.has_ingredient(recipe[3]))
		menu.add_theme_font_size_override("font_size", 16)
		menu.fit_to_longest_item = false
		_place(_pages, menu, Rect2(143, 462, 420, 40))
		menu.item_selected.connect(func(index: int):
			if index > 0 and index - 1 < entries.size():
				_first = entries[index - 1][2]
				_second = entries[index - 1][3]
				_result = ""
				_last_dish = ""
				_refresh())
	else:
		var tip := "食谱：魔法水果 + 冰块" if dounai_first_cook else "点击食材放入槽中，再点击可取回。"
		_text(_pages, tip, Rect2(143, 464, 420, 28), 18, MUTED)

	_slot(_first, Rect2(650, 155, 164, 135), 0)
	_text(_pages, "+", Rect2(821, 190, 48, 52), 36, MUTED, true)
	_slot(_second, Rect2(878, 155, 164, 135), 1)
	_text(_pages, "↓", Rect2(815, 289, 60, 36), 27, MUTED, true)

	var match_recipe := _matching_recipe()
	var both := not _first.is_empty() and not _second.is_empty()
	var pair := FoodData.find_recipe(_first, _second)
	var locked := both and not Ch02State.recipe_unlocked(String(pair.get("id", "")))
	var dish := String(match_recipe[1]) if not match_recipe.is_empty() else (FoodData.BURNT if both and not choose_dish_directly and not locked else "")
	var preview_id := dish if not dish.is_empty() else _last_dish
	var frame := Panel.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", _style(Color("f9edce"), Color("c6ad7b")))
	_place(_pages, frame, Rect2(630, 325, 430, 115))
	if not preview_id.is_empty():
		_icon(frame, preview_id, Rect2(8, 5, 104, 104), "pudding")
	else:
		_text(frame, "?", Rect2(10, 20, 100, 66), 44, MUTED, true)
	var label := "待合成的料理"
	var detail := "放入两种不同食材查看成品。"
	if not dish.is_empty():
		label = FoodData.ingredient_name(dish) if dish == FoodData.BURNT else FoodData.dish_name(dish)
		detail = "未匹配已知配方，将得到糊掉的东西。" if dish == FoodData.BURNT else Session.heat_hint(dish) + " · 自动控火\n预计 ×%d · 食材各 1 份" % (3 if dish == "ice_shot" else 1)
		if dish == "ice_shot":
			detail += "\n法杖弹药 · 命中后减速"
		elif dish == "fire_ring":
			detail += "\n锅料理 · 近身范围攻击"
	elif both:
		detail = "这两种食材无法在此灶台合成。"
		if recipe_chapter == 2:
			var candidate := FoodData.find_recipe(_first, _second)
			if String(candidate.get("id", "")) in ["kebab", "curry_rice"] and not Ch02State.recipe_unlocked(String(candidate.get("id", ""))):
				detail = "尚未解锁：调查紫帐篷旧木桌上的初代魔法师料理手稿。"
	elif not _last_dish.is_empty():
		label = (FoodData.ingredient_name(_last_dish) if _last_dish == FoodData.BURNT else FoodData.dish_name(_last_dish))
		detail = "已完成本次合成"
	_text(frame, label, Rect2(115, 12, 305, 36), 25)
	var description := _text(frame, detail, Rect2(115, 52, 302, 54), 17, MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var status := _result
	if finished:
		status = "首次料理完成！请与豆奶交谈。"
	_text(_pages, status, Rect2(630, 444, 430, 26), 16, GREEN if dish != FoodData.BURNT else Color("9e5749"), true)
	var cook := _button(_pages, "完成 · 与豆奶交谈" if finished else "开始合成", Rect2(664, 477, 360, 43), close if finished else _confirm_cook, true)
	cook.disabled = not finished and (not both or dish.is_empty() or not inv.has_ingredient(_first) or not inv.has_ingredient(_second))
	_text(_pages, "Esc / R  返回游戏", Rect2(170, 606, 820, 25), 16, Color("d7c8a3"), true)


func _slot(id: String, rect: Rect2, index: int) -> void:
	var slot := _button(_pages, "", rect, _remove_slot.bind(index))
	slot.disabled = id.is_empty()
	if id.is_empty():
		_text(slot, "+", Rect2(0, 15, 164, 70), 40, MUTED, true)
		_text(slot, "放入食材", Rect2(0, 92, 164, 28), 18, MUTED, true)
	else:
		slot.add_theme_stylebox_override("normal", _style(Color("e6d8b5"), GREEN))
		_icon(slot, id, Rect2(35, 5, 94, 88))
		_text(slot, FoodData.ingredient_name(id) + " ×1", Rect2(0, 97, 164, 27), 18, INK, true)
		slot.tooltip_text = "点击取回食材"


func _clear_selection() -> void:
	_first = ""
	_second = ""
	_result = ""
	_last_dish = ""
	_refresh()


func _remove_slot(index: int) -> void:
	if index == 0:
		_first = _second
		_second = ""
	else:
		_second = ""
	_result = ""
	_last_dish = ""
	Sfx.play_switch(self)
	_refresh()


func _matching_recipe() -> Array:
	if _first.is_empty() or _second.is_empty() or _first == _second:
		return []
	for data in _recipes():
		if [_first, _second].has(data[2]) and [_first, _second].has(data[3]):
			return data
	return []


func _cook_button(title: String, action: Callable, enabled := true) -> void:
	var b := Book.button(title, false)
	b.disabled = not enabled
	b.pressed.connect(action)
	_body.add_child(b)


func _show_spring_recipes() -> void:
	_body.add_child(Book.label("温泉暖石台", 32, Book.GOLD))
	var status := "蒸汽可以解冻浆果并制作暖泉料理。" if _result.is_empty() else _result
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


func _select(id: String) -> void:
	if not _opened or not RunState.cooking_inventory.has_ingredient(id):
		return
	if dounai_first_cook and (RunState.has_item("_dounai_first_cooked") or id not in ["fruit", "ice"]):
		return
	if id == _first:
		_remove_slot(0)
		return
	if id == _second:
		_remove_slot(1)
		return
	if _first.is_empty():
		_first = id
	elif _second.is_empty():
		_second = id
	else:
		return
	_result = ""
	_last_dish = ""
	Sfx.play_switch(self)
	_refresh()


func _confirm_cook() -> void:
	if not _opened or _first.is_empty() or _second.is_empty():
		return
	if dounai_first_cook and RunState.has_item("_dounai_first_cooked"):
		return
	var candidate := FoodData.find_recipe(_first, _second)
	if not Ch02State.recipe_unlocked(String(candidate.get("id", ""))):
		_result = "先调查紫帐篷旧料理手稿，食材未消耗。"
		_refresh()
		return
	var recipe := _matching_recipe()
	if recipe.is_empty() and (choose_dish_directly or dounai_first_cook):
		return
	if is_instance_valid(shared_heat) and (shared_heat.wash_left > 0 or shared_heat.value > PanHeat.OVERHEAT_LIMIT):
		_result = "锅正在洗或过热，请返回游戏洗锅或闪避降温。"
		_refresh()
		return
	var row := recipe if not recipe.is_empty() else ["", "", _first, _second]
	# Stove regulates the same PanHeat to the recipe's ideal range; no second heat gauge.
	var new_recipe := not recipe.is_empty() and not RunState.cooking_journal.has(row[0])
	var result := Session.settle(row, recipe.is_empty(), "未知配方 · 试做失败" if recipe.is_empty() else "灶台 · 火候正好", dounai_first_cook)
	_result = result.message
	if result.ok:
		if String(result.get("dish", "")) != FoodData.BURNT and recipe_chapter == 2 and station_title == "备用小灶" and Ch02Objective.kitchen_ready() and not Ch02Objective.cooking_ready():
			Ch02State.set_flag("ch02.story_cooked", true)
		_last_dish = result.dish
		if recipe_chapter == 2 and not recipe.is_empty():
			if new_recipe and not String(row[0]) in ["kebab", "curry_rice"]:
				_result = "解锁食谱 · " + FoodData.dish_name(_last_dish) + "  ×" + str(result.amount)
			CookingFeats.note("first_dish")
			CookingFeats.check_all()
		if is_instance_valid(shared_heat):
			if not recipe.is_empty():
				var bounds := Session.heat_range(String(row[1]))
				shared_heat.adjust((bounds.x+bounds.y)*0.5-shared_heat.value)
			shared_heat.adjust(-Session.SERVE_COST)
		_first = ""
		_second = ""
		_hint(_result)
		Sfx.play_pickup(self)
	_refresh()


func _recipes() -> Array:
	return Session.entries(recipe_chapter)


## 第二章的「已解锁食谱」：失传料理看魔法手稿的解锁旗标，其余看是否已亲手试做记入手记。
## 只列 FoodData.RECIPES 里的火山料理，顺序与食材数据库一致（魔法烤肉串 / 魔法咖喱饭 / 披萨 / 玉米饼）。
func _unlocked_chapter_entries() -> Array:
	var rows: Array = []
	var available := _recipes()
	for data in FoodData.RECIPES:
		var recipe_id := String(data.id)
		for row in available:
			if String(row[0]) != recipe_id:
				continue
			if recipe_id in ["kebab", "curry_rice"]:
				if Ch02State.recipe_unlocked(recipe_id):
					rows.append(row)
			elif RunState.cooking_journal.has(recipe_id):
				rows.append(row)
			break
	return rows


func _hint(text: String) -> void:
	for node in get_tree().root.get_children():
		if node.has_method("_show_recipe_arrival") and node.get("hud") != null:
			var hud = node.get("hud")
			if hud != null and hud.has_method("show_notice"):
				hud.show_notice(text)
			return

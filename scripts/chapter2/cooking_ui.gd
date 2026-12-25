class_name CookingUI
extends CanvasLayer
## 第二章料理台界面：左食材、右双槽、下面一支表针。
## 只读背包数据、只抛合成请求，不认识玩家与场景。
## 观感与雪原公共灶台一致（书页 + 描金 + 楷体），键盘 / 鼠标都能走完。

signal closed
## notches：0 = 停在第一格出锅；1 = 再等半格（多一份）；2 = 烧过头（糊）
signal craft_requested(id_a: String, id_b: String, notches: int)

const Book := preload("res://scripts/book_ui.gd")
const FEATS := preload("res://scripts/chapter2/cooking_feats.gd")

const PANEL_BG := Color("171310f2")
const OK_COLOR := Color("a8d47a")
const FAIL_COLOR := Color("e08a7a")
const WARN_COLOR := Color("e8b45c")

var inventory: FoodInventory
var cooking: CookingSystem

var _root: Control
var _panel: PanelContainer
var _station_label: Label
var _heat_label: Label
var _cook_page: VBoxContainer
var _recipe_page: VBoxContainer
var _journal_page: VBoxContainer
var _ingredient_box: VBoxContainer
var _ingredient_buttons: Dictionary = {}
var _slot_buttons: Array[Button] = []
var _gauge
var _hint: Label
var _result: Label
var _serve: Button
var _wait: Button
var _page_button: Button
var _counts: Label

var _selection: Array[String] = ["", ""]
var _notches := 0
var _heat_on := true
var _station_name := "料理台"
var _page := "cook"
## 非空时表示「结果提示」被锁定，refresh 不再覆盖它
var _result_override := ""
var _built := false


func setup(inv: FoodInventory, system: CookingSystem) -> void:
	inventory = inv
	cooking = system
	if inventory != null and not inventory.changed.is_connected(refresh):
		inventory.changed.connect(refresh)
	_build()
	hide()


func set_heat(on: bool) -> void:
	_heat_on = on
	if _built:
		_refresh_header()


func set_station(name: String) -> void:
	_station_name = name
	if _built:
		_refresh_header()


func open() -> void:
	_result_override = ""
	_selection = ["", ""]
	_notches = 0
	_page = "cook"
	if _built:
		# 每次开锅都从锅边这一页起，翻页按钮文案也跟着复位
		_cook_page.visible = true
		_recipe_page.visible = false
		_journal_page.visible = false
		_page_button.text = "翻到配方页"
	refresh()
	show()
	_focus_first_ingredient()


func close() -> void:
	hide()
	closed.emit()


func is_open() -> bool:
	return visible


func refresh() -> void:
	if not _built:
		return
	_clear_empty_slots()
	_refresh_ingredients()
	_refresh_slots()
	_refresh_gauge()
	_refresh_counts()
	_refresh_hint()
	if _gauge != null:
		_gauge.queue_redraw()


func show_result(message: String, ok: bool) -> void:
	_result_override = message
	if _result == null:
		return
	_result.text = message
	_result.add_theme_color_override("font_color", OK_COLOR if ok else FAIL_COLOR)


func request_close() -> void:
	close()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey
			and (event as InputEventKey).physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		close()


# ------------------------------------------------------------------ 构建
func _build() -> void:
	_built = true
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	Book.install(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.02, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(960, 600)
	_panel.add_theme_stylebox_override("panel", Book.style(PANEL_BG, Book.GOLD, 24))
	center.add_child(_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_panel.add_child(outer)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	outer.add_child(header)
	_station_label = Book.label("料理台", 30, Book.CREAM)
	_station_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_station_label)
	_heat_label = Book.label("", 16, Book.MUTED)
	_heat_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_heat_label)
	outer.add_child(Book.rule())

	_cook_page = VBoxContainer.new()
	_cook_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cook_page.add_theme_constant_override("separation", 10)
	outer.add_child(_cook_page)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 22)
	_cook_page.add_child(columns)

	columns.add_child(_build_ingredients())
	columns.add_child(_build_cook_side())

	_recipe_page = VBoxContainer.new()
	_recipe_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_recipe_page.add_theme_constant_override("separation", 6)
	_recipe_page.visible = false
	outer.add_child(_recipe_page)

	_journal_page = VBoxContainer.new()
	_journal_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_journal_page.add_theme_constant_override("separation", 6)
	_journal_page.visible = false
	outer.add_child(_journal_page)

	outer.add_child(Book.rule())
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	outer.add_child(footer)
	_counts = Book.label("", 16, Book.MUTED)
	_counts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_counts.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(_counts)
	_page_button = _button("翻到配方页", false, _toggle_page)
	footer.add_child(_page_button)
	var leave := _button("离开（Esc）", false, close)
	footer.add_child(leave)
	_refresh_header()
	hide()


func _build_ingredients() -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(330, 0)
	column.add_theme_constant_override("separation", 8)
	column.add_child(Book.label("食材", 21, Book.GOLD))
	column.add_child(Book.paragraph("挑两样放进右边。顺序无所谓。", 15))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 360
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_ingredient_box = VBoxContainer.new()
	_ingredient_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ingredient_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_ingredient_box)
	return column


func _build_cook_side() -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	column.add_child(Book.label("锅里", 21, Book.GOLD))

	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 10)
	column.add_child(slots)
	for index in 2:
		var slot := _button("槽位 %d：空" % (index + 1), false, _clear_slot.bind(index))
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(0, 46)
		slots.add_child(slot)
		_slot_buttons.append(slot)

	_gauge = _Gauge.new()
	_gauge.custom_minimum_size = Vector2(0, 96)
	column.add_child(_gauge)

	_hint = Book.paragraph("", 17, Book.CREAM)
	_hint.custom_minimum_size.y = 54
	column.add_child(_hint)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	column.add_child(actions)
	_serve = _button("现在出锅", true, _submit)
	_serve.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_serve)
	_wait = _button("再烧半格", false, _wait_half)
	_wait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_wait)

	_result = Book.paragraph("", 17, Book.MUTED)
	_result.custom_minimum_size.y = 62
	column.add_child(_result)
	return column


func _button(title: String, primary: bool, action: Callable) -> Button:
	var node := Button.new()
	node.text = title
	node.custom_minimum_size = Vector2(170, 46)
	node.add_theme_font_size_override("font_size", 19)
	node.add_theme_color_override("font_color", Book.CREAM)
	node.add_theme_color_override("font_color_disabled", Color("8a7f6a"))
	var base := Color("6d3f36") if primary else Color("25352f")
	node.add_theme_stylebox_override("normal", Book.style(base, Book.GOLD, 10))
	node.add_theme_stylebox_override("hover", Book.style(base.lightened(0.13), Book.CREAM, 10))
	node.add_theme_stylebox_override("pressed", Book.style(base.darkened(0.15), Book.GOLD, 10))
	node.add_theme_stylebox_override("disabled", Book.style(Color("2b2922"), Color("5c5342"), 10))
	var focus := Book.style(Color(0, 0, 0, 0), Book.CREAM, 10)
	focus.set_border_width_all(2)
	node.add_theme_stylebox_override("focus", focus)
	node.pressed.connect(action)
	return node


# ------------------------------------------------------------------ 刷新
func _refresh_header() -> void:
	if _station_label == null:
		return
	_station_label.text = _station_name
	if _heat_on:
		_heat_label.text = "火还烧着"
		_heat_label.add_theme_color_override("font_color", WARN_COLOR)
	else:
		_heat_label.text = "冷灶 · 只剩余温"
		_heat_label.add_theme_color_override("font_color", Book.MUTED)


func _refresh_ingredients() -> void:
	if _ingredient_box == null:
		return
	for child in _ingredient_box.get_children():
		_ingredient_box.remove_child(child)
		child.queue_free()
	_ingredient_buttons.clear()
	var ids: Array[String] = []
	if inventory != null:
		ids = inventory.ingredient_ids()
		ids.sort()
	if ids.is_empty():
		_ingredient_box.add_child(Book.paragraph("背包里还没有食材。路上那些会发光的小东西都能捡。", 16))
		return
	for id in ids:
		var count := inventory.ingredient_count(id)
		var selected := _selection[0] == id or _selection[1] == id
		var title := "%s　×%d%s" % [FoodData.ingredient_name(id), count, "　（已放入）" if selected else ""]
		var button := _button(title, false, _select_ingredient.bind(id))
		button.custom_minimum_size = Vector2(0, 44)
		button.disabled = _slots_full()
		_ingredient_box.add_child(button)
		_ingredient_buttons[id] = button
		if _serve != null:
			button.focus_neighbor_right = _serve.get_path()


func _refresh_slots() -> void:
	for index in _slot_buttons.size():
		var button := _slot_buttons[index]
		var id := _selection[index]
		button.text = "槽位 %d：%s" % [index + 1, "空" if id.is_empty() else FoodData.ingredient_name(id)]
		button.disabled = id.is_empty()


func _refresh_gauge() -> void:
	if _gauge == null:
		return
	_gauge.notches = _notches
	_gauge.heat_on = _heat_on
	if _notches == 0:
		_gauge.needle = 0.0
	var ready := not _selection[0].is_empty() and not _selection[1].is_empty()
	_serve.disabled = not ready
	_wait.disabled = not ready or not _heat_on or _notches >= CookingSystem.MAX_NOTCHES
	if not _heat_on and ready:
		_wait.text = "冷灶没法再烧"
	elif _notches >= CookingSystem.MAX_NOTCHES:
		_wait.text = "再烧就糊了"
	else:
		_wait.text = "再烧半格"


func _refresh_counts() -> void:
	if _counts == null:
		return
	var parts: PackedStringArray = []
	var ids: Array[String] = []
	if inventory != null:
		ids = inventory.dish_ids()
		ids.sort()
	for id in ids:
		parts.append("%s ×%d" % [FoodData.dish_name(id), inventory.dish_count(id)])
	_counts.text = "背包料理：%s" % ("、".join(parts) if not parts.is_empty() else "暂无")


func _refresh_hint() -> void:
	if _hint == null or cooking == null:
		return
	if not _result_override.is_empty():
		return
	if _selection[0].is_empty() or _selection[1].is_empty():
		_hint.text = "从左边挑两样食材。"
		_hint.add_theme_color_override("font_color", Book.MUTED)
		return
	var preview := cooking.preview(_selection[0], _selection[1])
	if not bool(preview.get("ok", false)):
		_hint.text = String(preview.get("message", ""))
		_hint.add_theme_color_override("font_color", FAIL_COLOR)
		return
	var recipe_id := String(preview.get("recipe_id", ""))
	if _recipe_known(recipe_id):
		_hint.text = "可以合成：%s。表针停在第一格，现在出锅正好。" % FoodData.dish_name(
				String(preview.get("dish_id", "")))
		_hint.add_theme_color_override("font_color", OK_COLOR)
	else:
		_hint.text = "这两样还没试过。要是成立，手记会自己记下来。"
		_hint.add_theme_color_override("font_color", WARN_COLOR)


func _refresh_recipes() -> void:
	if _recipe_page == null:
		return
	for child in _recipe_page.get_children():
		_recipe_page.remove_child(child)
		child.queue_free()
	_recipe_page.add_child(Book.label("配方一览", 21, Book.GOLD))
	_recipe_page.add_child(Book.paragraph("读过紫帐篷的料理手稿后，魔法烤肉串与魔法咖喱饭的做法会显示。试做成功的配方也会记下来。", 15))
	for entry in FoodData.RECIPES:
		var recipe: Dictionary = entry
		var recipe_id := String(recipe.get("id", ""))
		var dish_id := String(recipe.get("dish", ""))
		var known := _recipe_known(recipe_id)
		var title := FoodData.dish_name(dish_id) if known else "？？？"
		var formula := FoodData.recipe_formula(recipe) if known else "？？？ ＋ ？？？"
		var buff := FoodData.buff_label(String(recipe.get("buff", "")))
		var desc := String(recipe.get("desc", "")) if known else "还没记下来的做法。"
		_recipe_page.add_child(Book.label("%s　—　%s" % [title, formula], 19, Book.CREAM))
		_recipe_page.add_child(Book.paragraph("%s　%s" % [buff, desc], 15))
	_recipe_page.add_child(Book.rule())
	_recipe_page.add_child(Book.paragraph("做过的菜会记在料理手记里，翻下一页就能看。", 15))


## 料理手记：做过的菜、还剩几份、什么味道。第三章那锅汤也会写在这里。
func _refresh_journal() -> void:
	if _journal_page == null:
		return
	for child in _journal_page.get_children():
		_journal_page.remove_child(child)
		child.queue_free()
	_journal_page.add_child(Book.label("料理手记", 21, Book.GOLD))
	_journal_page.add_child(Book.paragraph(
			"每做成一件事，我都会记一笔。这一页是从帐篷里那锅汤开始的。", 15))
	_journal_page.add_child(Book.rule())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_journal_page.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)

	var made := 0
	# 帐篷那锅汤永远是第一行：它是这条线的起点，不在配方表里
	if RunState.cooking_journal.has("tent_soup"):
		var bowls := inventory.dish_count(FoodData.TENT_SOUP) if inventory != null else 0
		list.add_child(Book.label("%s　×%d" % [FoodData.dish_name(FoodData.TENT_SOUP), bowls],
				19, Book.CREAM))
		list.add_child(Book.paragraph(
				"第一道记下来的东西。不在配方里——是他在帐篷里守着表针熬的那锅。", 15))
	for entry in FoodData.RECIPES:
		var recipe: Dictionary = entry
		var recipe_id := String(recipe.get("id", ""))
		if not RunState.cooking_journal.has(recipe_id):
			continue
		made += 1
		var dish_id := String(recipe.get("dish", ""))
		var left := inventory.dish_count(dish_id) if inventory != null else 0
		var buff := FoodData.buff_label(String(recipe.get("buff", "")))
		list.add_child(Book.label("%s　×%d" % [FoodData.dish_name(dish_id), left], 19, Book.CREAM))
		list.add_child(Book.paragraph("%s　%s" % [buff, String(recipe.get("desc", ""))], 15))

	var scraps := inventory.ingredient_count(FoodData.BURNT) if inventory != null else 0
	if scraps > 0:
		list.add_child(Book.label("糊掉的东西　×%d" % scraps, 19, Book.MUTED))
		list.add_child(Book.paragraph("火候过了的教训。配一样食材还能救回来。", 15))

	if made == 0:
		list.add_child(Book.paragraph("还是空的。回去挑两样食材试试。", 16))

	_journal_page.add_child(Book.rule())
	_journal_page.add_child(Book.paragraph("记下来 %d / %d 道。剩下的还没试过。" % [
			made, FoodData.RECIPES.size()], 15))
	_journal_page.add_child(Book.rule())
	_journal_page.add_child(Book.label("见闻", 19, Book.GOLD))
	var feats := FEATS.earned()
	if feats.is_empty():
		_journal_page.add_child(Book.paragraph("还没有值得记的第一次。", 15))
	else:
		for id in feats:
			_journal_page.add_child(Book.paragraph("· %s" % FEATS.text_of(id), 15))
	var pending := FEATS.ORDER.size() - feats.size()
	if pending > 0:
		_journal_page.add_child(Book.paragraph("还有 %d 件没遇上。" % pending, 15))


func _recipe_known(recipe_id: String) -> bool:
	if recipe_id.is_empty():
		return false
	if RunState.cooking_journal.has(recipe_id):
		return true
	if recipe_id in ["kebab", "curry_rice"]:
		return Ch02State.recipe_unlocked(recipe_id)
	return bool(Ch02State.get_flag("ch02.recipe_found", false))


# ------------------------------------------------------------------ 交互
func _select_ingredient(id: String) -> void:
	if inventory == null or inventory.ingredient_count(id) <= 0:
		return
	_result_override = ""
	if _selection[0].is_empty():
		_selection[0] = id
	elif _selection[1].is_empty():
		_selection[1] = id
	else:
		_selection[1] = id
	_notches = 0
	refresh()


func _clear_slot(index: int) -> void:
	if index < 0 or index >= _selection.size():
		return
	_result_override = ""
	_selection[index] = ""
	_notches = 0
	refresh()


## 槽位里已被合成消耗掉的食材自动清空，避免显示「背包里没有」的残留选项
func _clear_empty_slots() -> void:
	for index in _selection.size():
		var id: String = _selection[index]
		if id.is_empty():
			continue
		if inventory == null or inventory.ingredient_count(id) <= 0:
			_selection[index] = ""


func _slots_full() -> bool:
	return not _selection[0].is_empty() and not _selection[1].is_empty()


func _wait_half() -> void:
	if _notches >= CookingSystem.MAX_NOTCHES or not _heat_on:
		return
	_notches += 1
	_result_override = ""
	refresh()
	_gauge.animate_to(float(_notches) * 0.5)
	if _notches >= CookingSystem.MAX_NOTCHES:
		_hint.text = "锅里开始发苦。再等下去就要糊了。"
		_hint.add_theme_color_override("font_color", FAIL_COLOR)
	else:
		_hint.text = "火候过半。这一锅能多出一份，但再往下就要糊。"
		_hint.add_theme_color_override("font_color", WARN_COLOR)


func _submit() -> void:
	if _selection[0].is_empty() or _selection[1].is_empty():
		return
	var a := _selection[0]
	var b := _selection[1]
	var notches := _notches
	_selection = ["", ""]
	_notches = 0
	craft_requested.emit(a, b, notches)


func _toggle_page() -> void:
	# 三页一圈：锅边 → 配方一览 → 料理手记 → 锅边
	if _page == "cook":
		_page = "recipes"
		_refresh_recipes()
	elif _page == "recipes":
		_page = "journal"
		_refresh_journal()
	else:
		_page = "cook"
	_cook_page.visible = _page == "cook"
	_recipe_page.visible = _page == "recipes"
	_journal_page.visible = _page == "journal"
	match _page:
		"cook":
			_page_button.text = "翻到配方页"
			refresh()
			_focus_first_ingredient()
		"recipes":
			_page_button.text = "翻到料理手记"
		_:
			_page_button.text = "回到锅边"


func _focus_first_ingredient() -> void:
	if _page != "cook":
		return
	for id in _ingredient_buttons:
		var button: Button = _ingredient_buttons[id]
		if is_instance_valid(button) and not button.disabled:
			button.grab_focus()
			return
	if _serve != null:
		_serve.grab_focus()


# ------------------------------------------------------------------ 表针
class _Gauge extends Control:
	const GOLD := Color("c9a568")
	const CREAM := Color("efe0bc")
	const MUTED := Color("b8a98c")

	var needle := 0.0
	var notches := 0
	var heat_on := true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func animate_to(target: float) -> void:
		var tween := create_tween()
		tween.tween_method(func(value: float) -> void:
			needle = value
			queue_redraw(),
			needle, clampf(target, 0.0, 1.0), 0.5).set_trans(Tween.TRANS_CUBIC)

	func _draw() -> void:
		var font := get_theme_default_font()
		var font_size := 14
		var left := 18.0
		var right := size.x - 18.0
		var axis_y := size.y * 0.52
		draw_line(Vector2(left, axis_y), Vector2(right, axis_y), Color(GOLD, 0.35), 2.0)
		var marks := ["第一格", "半格", "第二格"]
		var colors := [Color("9fbf72"), Color("e0b45c"), Color("d4644c")]
		for index in 3:
			var x := lerpf(left, right, float(index) / 2.0)
			draw_line(Vector2(x, axis_y - 9), Vector2(x, axis_y + 9), Color(CREAM, 0.75), 2.0)
			draw_circle(Vector2(x, axis_y), 3.0, colors[index])
			draw_string(font, Vector2(x - 21, axis_y + 30), marks[index],
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(MUTED, 0.9))
		# 半格刻度：针停在这里就是「再等半格」
		for index in 2:
			var x := lerpf(left, right, (float(index) + 0.5) / 2.0)
			draw_line(Vector2(x, axis_y - 4), Vector2(x, axis_y + 4), Color(GOLD, 0.45), 1.0)
		var needle_x := lerpf(left, right, clampf(needle, 0.0, 1.0))
		var tint := Color("9fbf72")
		if needle >= 0.99:
			tint = Color("d4644c")
		elif needle >= 0.49:
			tint = Color("e0b45c")
		draw_line(Vector2(needle_x, axis_y - 26), Vector2(needle_x, axis_y + 12), tint, 3.0)
		draw_circle(Vector2(needle_x, axis_y - 26), 5.0, tint)
		if not heat_on:
			draw_string(font, Vector2(left, axis_y - 34), "没有火，表针不动",
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(MUTED, 0.9))

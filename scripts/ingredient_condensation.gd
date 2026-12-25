extends ColorRect

signal chosen(id: String)

const Stage := preload("res://scripts/ingredient_condensation_stage.gd")
const UiSfx := preload("res://scripts/ui_sfx.gd")
const TITLE_FONT := preload("res://assets/ui/fonts/LXGWWenKaiScreen.ttf")
const ModelPreview := preload("res://scripts/condensation_model_preview.gd")
const IngredientModels := preload("res://scripts/ingredient_pickup.gd")
const DESIGN_SIZE := Vector2(960, 540)
const INK := Color("fff1db")
const ACCENTS := {
	"chili": "f98366", "oil": "f8bd65", "fruit": "ed8ec9", "ice": "a7e7ff",
	"mushroom": "cba6fc", "cream": "fff0c5", "flour": "e8ccaa",
	"black_salt": "bdadff", "sweet_potato": "f2a377", "caramel": "ffd184",
}

var chapter := 1
var _stage := Stage.new()
var _pan := ModelPreview.new()
var _title: Label
var _subtitle: Label
var _buttons: Array[Button] = []
var _choices: Array[Dictionary] = []
var _selection := -1
var _clock := 0.0
var _exit_time := 0.0
var _is_repeat := false


func _ready() -> void:
	name = "IngredientCondensation"
	color = Color("0a0d20cc")
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stage)
	_stage.size = DESIGN_SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pan.position = Vector2(395, 371)
	_pan.size = Vector2(170, 170)
	_stage.add_child(_pan)
	_pan.show_model("res://assets/models/frying_pan_oil.glb", 3.5, -0.8)
	_title = _label(_stage, "魔力凝材", 50, INK, Rect2(250, 25, 460, 60))
	_title.add_theme_font_override("font", TITLE_FONT)
	_subtitle = _label(_stage, "", 17, Color("e7d2bd"), Rect2(260, 91, 440, 27))
	resized.connect(_fit_stage)
	_fit_stage()
	hide()
	set_process(false)


func present(options: Array[Dictionary], discovery: bool, reward_level: int) -> void:
	_is_repeat = _selection >= 0 and _exit_time > 0.0
	_selection = -1
	_clock = 0.0
	_exit_time = 0.0
	_stage.selected = -1
	_stage.chapter = chapter
	_title.modulate.a = 1.0
	_title.text = "初次凝材" if discovery else "魔力凝材"
	_subtitle.text = "选择 1 种食材"
	if reward_level > 0:
		_subtitle.text = "魔力 %d 级   ·   选择 1 种食材" % reward_level
	for button in _buttons:
		_stage.remove_child(button)
		button.queue_free()
	_buttons.clear()
	_choices.clear()
	_stage.accents.clear()
	var inventory := RunState.cooking_inventory
	for index in options.size():
		var option := options[index]
		var id := String(option["id"])
		var accent := FoodData.ingredient_color(id) if FoodData.volcano_ingredient_ids().has(id) else Color(ACCENTS.get(id, "e2c6fa"))
		_stage.accents.append(accent)
		var center_x := Stage.slot_x(index, options.size())
		var button := Button.new()
		button.name = "Choose_" + id
		button.position = Vector2(center_x - 112, 126)
		button.size = Vector2(224, 265)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.accessibility_name = String(option["name"])
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		_stage.add_child(button)
		_buttons.append(button)
		var icon := ModelPreview.new()
		icon.position = Vector2(44, 12)
		icon.size = Vector2(136, 136)
		button.add_child(icon)
		icon.show_ingredient(id, String(IngredientModels.MODEL_PATHS.get(id, FoodData.ingredient_model(id))))
		_label(button, option["name"], 26, INK, Rect2(0, 168, 224, 36))
		var stock := inventory.ingredient_count(id)
		_label(button, "背包  %d → %d" % [stock, stock + 1], 16,
			Color("dbd2dc"), Rect2(0, 206, 224, 25))
		var hint := _recipe_hint(id, stock)
		_label(button, hint.text, 15, Color("e3eec8") if hint.ready else Color("c8bdd3"),
			Rect2(0, 232, 224, 26))
		button.accessibility_description = "背包 %d 份，选择后 %d 份。%s" % [stock, stock + 1, hint.text]
		button.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseMotion and not button.disabled and not button.has_focus():
				button.grab_focus())
		button.pressed.connect(_confirm.bind(index))
		_choices.append({"id": id, "icon": icon, "lift": 0.0})
	for index in _buttons.size():
		_buttons[index].focus_neighbor_left = _buttons[posmod(index - 1, _buttons.size())].get_path()
		_buttons[index].focus_neighbor_right = _buttons[(index + 1) % _buttons.size()].get_path()
	show()
	set_process(true)
	if not _buttons.is_empty():
		_buttons[0].grab_focus()
	_update_animation(0.0)


func _recipe_hint(id: String, stock: int) -> Dictionary:
	if chapter == 1 and not RunState.magic_recipe_received:
		return {"text": "取得料理手札后可试做", "ready": false}
	var paired := ""
	var missing := ""
	var inventory := RunState.cooking_inventory
	for other in FoodData.ingredient_ids():
		if other == id:
			continue
		var recipe := FoodData.find_recipe(id, other)
		if recipe.is_empty():
			continue
		var dish := FoodData.dish_name(String(recipe["dish"]))
		var is_known: bool = String(recipe["id"]) in RunState.cooking_journal
		var can_show: bool = chapter != 1 or is_known or recipe["id"] == "ice_shot"
		if not can_show:
			continue
		if inventory.has_ingredient(other):
			if stock == 0:
				return {"text": "选后凑齐 · " + dish, "ready": true}
			if paired.is_empty():
				paired = dish
		elif missing.is_empty():
			missing = dish + "缺" + FoodData.ingredient_name(other)
	if not paired.is_empty():
		return {"text": "已有配料 · " + paired, "ready": false}
	return {"text": missing if not missing.is_empty() else "可存入背包，留待试做", "ready": false}


func _process(delta: float) -> void:
	_update_animation(delta)
	if _selection >= 0 and _exit_time >= 0.38:
		var id := String(_choices[_selection]["id"])
		hide()
		set_process(false)
		chosen.emit(id)


func _update_animation(delta: float) -> void:
	_clock += delta
	var active := -1
	for index in _buttons.size():
		if _buttons[index].has_focus():
			active = index
			break
	if _selection >= 0:
		_exit_time += delta
		active = _selection
	_stage.clock = _clock
	_stage.reveal = clampf(_clock / (0.28 if _is_repeat else 0.46), 0.0, 1.0)
	_stage.active = active
	_stage.exit = clampf(_exit_time / 0.38, 0.0, 1.0)
	_pan.modulate.a = (1.0 - _stage.exit) * smoothstep(0.0, 0.32, _stage.reveal)
	for index in _buttons.size():
		var arrival := _stage.arrival(index)
		var is_active := active == index
		var icon: TextureRect = _choices[index]["icon"]
		var lift := move_toward(float(_choices[index]["lift"]), 7.0 if is_active else 0.0, delta * 55.0)
		_choices[index]["lift"] = lift
		icon.position.y = 12.0 + 28.0 * (1.0 - arrival) + sin(_clock * 2.3 + index) * 4.0 - lift
		if _selection == index:
			icon.scale = Vector2.ONE * lerpf(1.0, 0.25, _stage.exit)
			icon.position += Vector2(68, 68) * (Vector2.ONE - icon.scale)
		_buttons[index].modulate.a = arrival * (1.0 - _stage.exit)
	_stage.queue_redraw()


func _confirm(index: int) -> void:
	if _selection >= 0:
		return
	_selection = index
	_stage.selected = index
	UiSfx.play_one_shot(self, UiSfx.PICKUP, -9.0)
	for button in _buttons:
		button.disabled = true
	_title.modulate.a = 0.8


func _fit_stage() -> void:
	var factor := minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	_stage.scale = Vector2.ONE * factor
	_stage.position = (size - DESIGN_SIZE * factor) / 2.0


func _label(parent: Control, value: String, font_size: int, tint: Color, bounds: Rect2) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_outline_color", Color("100b1b"))
	label.add_theme_constant_override("outline_size", 4)
	parent.add_child(label)
	label.position = bounds.position
	label.size = bounds.size
	return label

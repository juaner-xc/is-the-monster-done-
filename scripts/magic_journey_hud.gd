extends CanvasLayer

const Meter := preload("res://scripts/magic_meter.gd")
const Choices := preload("res://scripts/hud.gd")
const Recipes := preload("res://scripts/recipe_system.gd")
const UiSfx := preload("res://scripts/ui_sfx.gd")

var meter: Control
var chooser: CanvasLayer
var _recipes := Recipes.new()
var _can_present: Callable
var _show_meter: Callable
var _previous_mouse := Input.MOUSE_MODE_CAPTURED
var _chapter := 1
var _extra_options: Dictionary = {}


func setup(host: Node, at: Vector2, accent: Color, can_present: Callable, show_meter: Callable,
		chapter: int) -> void:
	name = "MagicJourneyHud"
	_chapter = chapter
	if _chapter == 2:
		add_to_group("chapter_two_magic_hud")
		for id in FoodData.volcano_ingredient_ids():
			_extra_options[id] = {"name": FoodData.ingredient_name(id), "description": FoodData.ingredient_desc(id)}
	layer = 9
	_can_present = can_present
	_show_meter = show_meter
	host.add_child(self)
	add_child(_recipes)
	meter = Meter.new()
	meter.name = "MagicMeter"
	add_child(meter)
	meter.position = at
	meter.set_trim(accent)
	chooser = Choices.new()
	chooser.upgrade_only = true
	chooser.layer = 45
	add_child(chooser)
	chooser.upgrade_overlay.chapter = chapter
	chooser.upgrade_chosen.connect(_choose)
	RunState.magic_progress.changed.connect(_refresh)
	_refresh()


func _process(_delta: float) -> void:
	meter.visible = _show_meter.call()
	var progress = RunState.magic_progress
	if progress.pending <= 0 or get_tree().paused or not _can_present.call():
		return
	_previous_mouse = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UiSfx.play_level_up(chooser)
	chooser.show_upgrade(_recipes.get_upgrade_options(3, _extra_options), false, progress.level - progress.pending + 1)


## Kill rewards use the same persistent magic progress as the first chapter.
## Base rewards remain a floor; a high inherited level must not starve chapter two.
func award_enemy_magic(base: int = 12, boss: bool = false) -> int:
	if _chapter != 2:
		return 0
	var progress = RunState.magic_progress
	var amount := maxi(base, int(progress.needed) if boss else ceili(float(progress.needed) / 3.0))
	progress.gain(amount)
	meter.flash_gain(amount)
	RunState.save_progress()
	return amount


func _refresh() -> void:
	var progress = RunState.magic_progress
	meter.update_magic(progress.experience, progress.needed, progress.level)


func is_choice_open() -> bool:
	return chooser.is_upgrade_open()


func _choose(id: String) -> void:
	if RunState.magic_progress.consume_choice():
		RunState.cooking_inventory.add_ingredient(id)
		RunState.save_progress()
	Input.mouse_mode = _previous_mouse
	get_tree().paused = false


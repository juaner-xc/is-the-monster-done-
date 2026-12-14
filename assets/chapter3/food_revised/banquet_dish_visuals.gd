extends RefCounted
## Pure visual adapter. No quest, dialogue, combat or story side effects.
const MODEL_FILES: PackedStringArray = [
	"01_bean_soup_outside_window.glb",
	"02_scorched_rice_porridge.glb",
	"03_cheese_is_power.glb",
	"04_cracked_birthday_cake.glb",
	"05_two_sided_flatbread.glb",
	"06_ash_roasted_purple_potato.glb",
	"07_half_roasted_apple.glb",
	"08_clear_soup.glb",
	"09_golden_page_pastry.glb",
	"10_cracked_bowl_bean_soup.glb",
	"11_snowfield_root_vegetables.glb",
	"12_garlic_flatbread.glb",
	"13_no_worship_of_hearth.glb",
	"14_nameless_feast.glb",
]
const MODEL_DIR := "res://assets/chapter3/food_revised/models/"
static func add_dish(setting: Node3D, index: int, at: Vector3) -> bool:
	if index < 0 or index >= MODEL_FILES.size():
		return false
	var path := MODEL_DIR + MODEL_FILES[index]
	if not ResourceLoader.exists(path, "PackedScene"):
		push_warning("Revised banquet visual not imported: " + path)
		return false
	var scene := load(path) as PackedScene
	if scene == null:
		return false
	var model := scene.instantiate() as Node3D
	if model == null:
		return false
	model.name = "RevisedDishVisual"
	setting.add_child(model)
	model.position = at - Vector3(0.0, 0.034, 0.0)
	model.scale = Vector3.ONE * 0.56
	if index == 13 and model.is_inside_tree():
		# Animate only the luminous geometry, never the plate or any story actor.
		for node in model.find_children("Magic_*", "MeshInstance3D", true, false):
			var visual := node as Node3D
			var rest := visual.position
			var tween := visual.create_tween().set_loops()
			tween.tween_property(visual, "position", rest + Vector3(0.0, 0.012, 0.0), 0.70).set_trans(Tween.TRANS_SINE)
			tween.tween_property(visual, "position", rest, 0.70).set_trans(Tween.TRANS_SINE)
	return true

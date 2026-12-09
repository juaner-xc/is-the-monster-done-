class_name Ch02OverloadTap
extends Node3D
## 千席宴炉侧面的炉压取火口。
## 炉子憋气（OVERLOAD）的 7.5 秒里，管子里的压力能直接顶热一口锅 ——
## 代价是这段时间你不在关侧阀，关得少了炉子会把压力吞回去并回一大截血。
## 所以「借火做菜」和「关阀打断」是同一个窗口里的两个选择，不是白送。

const MAT := preload("res://scripts/chapter2/ch02_materials.gd")
const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")
## 一口锅借一次能到的热度。锅本来就烫的时候会直接糊（pan_heat 到 100 自己会烧）。
const HEAT_GAIN := 45.0
## 锅温过了这个数就不让借：再灌炉压会直接把锅烧穿，那不叫奖励叫坑。
const HEAT_CEILING := 60.0

@export var interact_range := 2.6
## 每个过载窗口只有一次机会；不设秒级冷却，窗口本身就是冷却。
var uses_left := 1
var boss: Node
var hint_target: Node
var _light: OmniLight3D
var _wheel: Node3D
var _indicator: MeshInstance3D
var _indicator_idle: Material
var _indicator_hot: Material
var _was_open := false
var _lit := false


func _ready() -> void:
	add_to_group("interactable")
	_build()
	_update_look()


## 自己盯着炉子：过载开口的那一帧回暖、收口的那一帧熄灭。
## 不靠 Boss 回调，是为了让「能不能借火」只有一个判据（state == OVERLOAD）。
func _process(_delta: float) -> void:
	var open := _is_overload()
	if open != _was_open:
		_was_open = open
		if open:
			uses_left = 1  # 新一轮过载，机会还回来
	var lit := open and uses_left > 0 and not _pan_too_hot()
	if lit != _lit:
		_update_look()


func get_prompt() -> String:
	if not _is_overload():
		return "炉压取火口：表针还没到红区"
	if uses_left <= 0:
		return "炉压取火口：这一轮借过了"
	var dish := _pan_dish()
	if dish.is_empty():
		return "炉压取火口：先装一份料理到锅上（Tab）"
	if _pan_too_hot():
		return "炉压取火口：锅已经够烫了，再借要糊"
	return "按 [F] 借炉压出一份 %s" % FoodData.dish_name(dish)


func interact(who: Node) -> void:
	if not _is_overload():
		_announce("表针还没到红区 · 等它憋住那口气再来")
		return
	if uses_left <= 0:
		_announce("这一轮借过了 · 等下一次过载")
		return
	var dish := _pan_dish()
	if dish.is_empty():
		_announce("先把一份料理装到锅上（Tab → 装到锅左键）")
		return
	if _pan_too_hot():
		_announce("锅已经够烫了 · 凉一点再来借")
		return
	uses_left -= 1
	var heat: Variant = who.get("pan_heat")
	if heat != null:
		heat.adjust(HEAT_GAIN)
	RunState.cooking_inventory.add_dish(dish, 1)
	RunState.save_progress()
	AUDIO.play_3d(self, "pot_bubble", global_position, -7.0, 22.0)
	_update_look()
	_announce("借炉压又出了一份 %s · 锅也热了" % FoodData.dish_name(dish))


## Boss 每一轮过载开头叫一次，把机会还回来。
func reset_window() -> void:
	uses_left = 1
	_update_look()


func refresh_look() -> void:
	_update_look()


func _is_overload() -> bool:
	return is_instance_valid(boss) and bool(boss.call("is_overload"))


func _pan_dish() -> String:
	var who := get_tree().get_first_node_in_group("player")
	if who == null:
		return ""
	return String(who.get("pan_dish"))


func _pan_too_hot() -> bool:
	var who := get_tree().get_first_node_in_group("player")
	if who == null:
		return false
	var heat: Variant = who.get("pan_heat")
	if heat == null:
		return false
	return float(heat.get("value")) >= HEAT_CEILING


func _announce(message: String) -> void:
	if is_instance_valid(hint_target) and hint_target.has_method("_announce"):
		hint_target.call("_announce", message)


func _update_look() -> void:
	var open := _is_overload() and uses_left > 0 and not _pan_too_hot()
	_lit = open
	if _light != null:
		_light.light_energy = 1.9 if open else 0.45
		_light.light_color = Color(1.0, 0.48, 0.14) if open else Color(0.55, 0.30, 0.16)
	if _indicator != null:
		_indicator.material_override = _indicator_hot if open else _indicator_idle


func _build() -> void:
	# 一根从炉体斜出来的黄铜管 + 一个压力表 + 一个小轮：读起来是「能接锅的接口」。
	var pipe := MeshInstance3D.new()
	var pipe_mesh := CylinderMesh.new()
	pipe_mesh.top_radius = 0.16
	pipe_mesh.bottom_radius = 0.20
	pipe_mesh.height = 1.05
	pipe.mesh = pipe_mesh
	pipe.position = Vector3(0.0, 0.72, 0.0)
	pipe.rotation.z = -0.42
	pipe.material_override = MAT.brass(Color(0.58, 0.40, 0.20))
	add_child(pipe)

	var elbow := MeshInstance3D.new()
	var elbow_mesh := SphereMesh.new()
	elbow_mesh.radius = 0.26
	elbow_mesh.height = 0.52
	elbow.mesh = elbow_mesh
	elbow.position = Vector3(0.24, 1.22, 0.0)
	elbow.material_override = MAT.brass(Color(0.52, 0.35, 0.18))
	add_child(elbow)

	_indicator_idle = StandardMaterial3D.new()
	_indicator_idle.albedo_color = Color(0.30, 0.20, 0.14)
	_indicator_idle.emission_enabled = true
	_indicator_idle.emission = Color(0.22, 0.12, 0.06)
	_indicator_idle.emission_energy_multiplier = 0.3
	_indicator_hot = StandardMaterial3D.new()
	_indicator_hot.albedo_color = Color(1.0, 0.55, 0.18)
	_indicator_hot.emission_enabled = true
	_indicator_hot.emission = Color(1.0, 0.42, 0.10)
	_indicator_hot.emission_energy_multiplier = 2.6

	_indicator = MeshInstance3D.new()
	var gauge := CylinderMesh.new()
	gauge.top_radius = 0.22
	gauge.bottom_radius = 0.22
	gauge.height = 0.09
	_indicator.mesh = gauge
	_indicator.position = Vector3(0.24, 1.22, 0.30)
	_indicator.rotation.x = PI * 0.5
	_indicator.material_override = _indicator_idle
	add_child(_indicator)

	_wheel = Node3D.new()
	_wheel.name = "TapWheel"
	_wheel.position = Vector3(-0.06, 1.05, 0.36)
	add_child(_wheel)
	for i in 4:
		var spoke := MeshInstance3D.new()
		var spoke_mesh := BoxMesh.new()
		spoke_mesh.size = Vector3(0.52, 0.055, 0.055)
		spoke.mesh = spoke_mesh
		spoke.rotation.z = i * PI * 0.5
		spoke.material_override = MAT.brass(Color(0.62, 0.44, 0.22))
		_wheel.add_child(spoke)

	var label := Label3D.new()
	label.text = "炉压取火口"
	label.font_size = 30
	label.pixel_size = 0.007
	label.outline_size = 5
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0.1, 1.86, 0)
	label.modulate = Color("ffcf9a")
	add_child(label)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.2, 1.3, 0.2)
	_light.omni_range = 4.2
	_light.shadow_enabled = false
	add_child(_light)

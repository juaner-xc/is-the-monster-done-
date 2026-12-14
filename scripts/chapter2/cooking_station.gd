class_name CookingStation
extends Node3D
## 可交互灶台：只负责「靠近可交互」与「请求打开合成界面」。
## 界面由外部控制器创建，灶台本身不持有任何 UI 或数据引用。

signal interact_requested

const INTERACT_GROUP := "interactable"
const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")
const FEATS := preload("res://scripts/chapter2/cooking_feats.gd")

@export var station_name := "熔岩灶台"
@export var interact_range := 3.0
## 热灶 / 冷灶。能源接给奶蛙的锅时，小厨房只剩一台冷灶：
## 备餐照做，只是没有火——这条分支不该因为一次选择就少掉一块内容。
var heat_on := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(INTERACT_GROUP)


func set_heat(on: bool) -> void:
	heat_on = on


func get_prompt() -> String:
	if not can_open():
		return ""
	if heat_on:
		return "按 [F] 打开料理台（%s）" % station_name
	return "按 [F] 在冷灶上备餐（%s）" % station_name


## 对话、过场、死亡、已经开着界面时都不该再弹一次
func can_open() -> bool:
	if not is_inside_tree() or get_tree() == null or get_tree().paused:
		return false
	for node in get_tree().get_nodes_in_group("player"):
		if node == null or not is_instance_valid(node):
			continue
		if "movement_locked" in node and bool(node.get("movement_locked")):
			return false
		if "health" in node and float(node.get("health")) <= 0.0:
			return false
	return true


func interact(_who: Node) -> void:
	if get_prompt().is_empty():
		return
	_open_cooking()
	interact_requested.emit()


var _system: CookingSystem
var _ui: CanvasLayer
var _mouse_mode: Input.MouseMode


func _input(event: InputEvent) -> void:
	if _ui != null and _ui.is_open() and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_ui.close()


func _open_cooking() -> void:
	if _ui == null:
		_system = CookingSystem.new()
		add_child(_system)
		_system.setup(RunState.cooking_inventory)
		_ui = preload("res://scripts/chapter2/cooking_ui.gd").new()
		_ui.layer = 20
		add_child(_ui)
		_ui.setup(RunState.cooking_inventory, _system)
		_ui.set_station(station_name)
		_ui.craft_requested.connect(_craft)
		_ui.closed.connect(_close_cooking)
	_ui.set_heat(heat_on)
	_mouse_mode = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ui.open()
	# 开盖那一下：热气顶出来的声音。冷灶没有这声。
	if heat_on:
		AUDIO.play_3d(self, "pot_bubble", global_position + Vector3(0.0, 0.9, 0.0), -12.0, 12.0)


func _craft(id_a: String, id_b: String, notches: int) -> void:
	var result := _system.craft(id_a, id_b, notches)
	var message := String(result["message"])
	# 料理见闻：几件「第一次」顺手记一笔，拼在结果后面
	var feats: PackedStringArray = []
	if bool(result["ok"]):
		if not heat_on:
			feats.append(FEATS.note("cold_cook"))
		feats.append(FEATS.note("first_dish"))
		feats.append(FEATS.check_all())
	elif String(result.get("reason", "")) == CookingSystem.FAIL_BURNT:
		feats.append(FEATS.note("burnt_first"))
	for feat in feats:
		if not feat.is_empty():
			message += "\n%s" % feat
	result["message"] = message
	_ui.refresh()
	_ui.show_result(message, bool(result["ok"]))
	var at := global_position + Vector3(0.0, 1.0, 0.0)
	if bool(result["ok"]):
		AUDIO.play_3d(self, "lid_knock", at, -7.0, 16.0)
		AUDIO.play_3d(self, "plate_clink", at, -13.0, 14.0)
	else:
		AUDIO.play_3d(self, "cook_fail", at, -8.0, 16.0)


func _close_cooking() -> void:
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode

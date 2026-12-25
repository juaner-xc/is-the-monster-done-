class_name CookingStation
extends Node3D
## 可交互灶台：只负责「靠近可交互」与「请求打开合成界面」。
## 界面由外部控制器创建，灶台本身不持有任何 UI 或数据引用。
##
## 外显分两层，都可单独关：
##   prop   —— 一座完整的石座 + 铁台面 + 灶眼 + 铜锅。生活区那种「这里原本空着」的地方开。
##   marker —— 悬浮标签 + 蒸汽 + 地面暖圈。厨房那种「灶眼已经自己建好了」的地方只留标签，
##             免得和 ch02_terrace_c 已经搭好的双灶眼、铜锅叠在一起。
## 全场只有 4 盏灯（gl_compatibility），所以这里一律用自发光材质，不挂任何 OmniLight3D。

signal interact_requested

const INTERACT_GROUP := "interactable"
const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")
const FEATS := preload("res://scripts/chapter2/cooking_feats.gd")
const MAT := preload("res://scripts/chapter2/ch02_materials.gd")

## 热灶偏橙、冷灶偏灰蓝。只影响自发光色，不改场景灯。
const HOT_ACCENT := Color(1.0, 0.52, 0.16)
const COLD_ACCENT := Color(0.50, 0.62, 0.76)
## 标签在 8 米内才亮，远处不占画面；玩家走到跟前要能明确知道「这台能用」。
const LABEL_NEAR := 8.0

@export var station_name := "熔岩灶台"
@export var use_recipe_book := false
@export var interact_range := 3.0
## 要不要自己搭一座灶。厨房那台已经是架在现成灶眼上的，关掉。
@export var build_prop := true
## 要不要自己冒蒸汽。厨房那片已经有自己的蒸汽，关掉免得双份。
@export var show_steam := true
## 地面暖圈。只有 build_prop 的时候原点才确定在地面上。
@export var show_ring := true
## 悬浮标签。默认开——「认不出哪台是料理台」就是靠它解决的。
@export var show_label := true
## 自带灶体的落地偏移。节点原点常被摆在操作台高度，
## 灶体要落到地面就靠这个补：传「地面高度 − 本节点 y」即可。
@export var prop_offset_y := 0.0

## 热灶 / 冷灶。能源接给奶蛙的锅时，小厨房只剩一台冷灶：
## 备餐照做，只是没有火——这条分支不该因为一次选择就少掉一块内容。
var heat_on := true

var _rig: Node3D
var _accent_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _steam: Array[MeshInstance3D] = []
var _steam_y: Array[float] = []
var _label: Label3D
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(INTERACT_GROUP)
	_rig = Node3D.new()
	_rig.name = "StationRig"
	_rig.position = Vector3(0.0, prop_offset_y, 0.0)
	add_child(_rig)
	if build_prop:
		_build_prop()
	if show_ring:
		_build_ring()
	if show_steam:
		_build_steam()
	if show_label:
		_build_label()
	_update_tint()


func set_heat(on: bool) -> void:
	heat_on = on
	_update_tint()
	_update_label()


func get_prompt() -> String:
	if not can_open():
		return ""
	if use_recipe_book:
		return "按 [F] 制作料理 · " + station_name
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
	if use_recipe_book:
		_open_recipe_book(_who)
	else:
		_open_cooking()
	interact_requested.emit()


var _book_ui: CanvasLayer


func _open_recipe_book(who: Node) -> void:
	if name == "KitchenCookingStation" and Ch02Objective.kitchen_ready() and not Ch02Objective.cooking_ready():
		for id in ["corn", "egg"]:
			if not RunState.cooking_inventory.has_ingredient(id):
				RunState.cooking_inventory.add_ingredient(id, 1)
		RunState.save_progress()
	if is_instance_valid(_book_ui):
		return
	_book_ui = preload("res://scripts/recipe_cook_ui.gd").new()
	_book_ui.recipe_chapter = 2
	_book_ui.station_title = station_name
	_book_ui.choose_dish_directly = name != "KitchenCookingStation"
	if is_instance_valid(who) and "pan_heat" in who:
		_book_ui.shared_heat = who.get("pan_heat")
	add_child(_book_ui)
	_book_ui.open()
	AUDIO.play_3d(self, "pot_bubble", global_position, -12.0, 12.0)


var _system: CookingSystem
var _ui: CanvasLayer
var _mouse_mode: Input.MouseMode


func _input(event: InputEvent) -> void:
	if is_instance_valid(_book_ui) and _book_ui.is_open() and event is InputEventKey and event.pressed and not event.echo and (event.keycode in [KEY_ESCAPE, KEY_R] or event.physical_keycode in [KEY_ESCAPE, KEY_R]):
		get_viewport().set_input_as_handled()
		_book_ui.close()
		return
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


# ------------------------------------------------------------------ 外显
func _process(delta: float) -> void:
	_t += delta
	if _ring_mat != null:
		var pulse := 0.5 + 0.5 * sin(_t * 2.6)
		_ring_mat.emission_energy_multiplier = (0.85 if heat_on else 0.35) + 0.45 * pulse
	for i in _steam.size():
		var puff: MeshInstance3D = _steam[i]
		if puff == null:
			continue
		var phase := fposmod(_t * 0.34 + float(i) * 0.29, 1.0)
		puff.visible = heat_on and phase < 0.86
		if not puff.visible:
			continue
		puff.position.y = _steam_y[i] + 0.62 * phase
		puff.scale = Vector3.ONE * (0.55 + 0.95 * phase)
		var mat := puff.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = 0.26 * (1.0 - phase)
	if _label != null:
		var who := get_tree().get_first_node_in_group("player") as Node3D
		_label.visible = who != null and global_position.distance_to(who.global_position) < LABEL_NEAR


## 一座完整的灶：石座 + 铁台面 + 两只灶眼 + 铜锅。原点落在地面。
func _build_prop() -> void:
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(1.30, 0.60, 0.86)
	base.mesh = base_mesh
	base.material_override = MAT.stone(Color(0.46, 0.40, 0.35))
	base.position = Vector3(0.0, 0.30, 0.0)
	_rig.add_child(base)

	var top := MeshInstance3D.new()
	var top_mesh := BoxMesh.new()
	top_mesh.size = Vector3(1.42, 0.08, 0.94)
	top.mesh = top_mesh
	top.material_override = MAT.iron(Color(0.16, 0.15, 0.14))
	top.position = Vector3(0.0, 0.64, 0.0)
	_rig.add_child(top)

	_accent_mat = StandardMaterial3D.new()
	_accent_mat.albedo_color = HOT_ACCENT
	_accent_mat.emission_enabled = true
	_accent_mat.emission = HOT_ACCENT
	_accent_mat.emission_energy_multiplier = 2.0
	_accent_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for sx in [-0.30, 0.30]:
		var eye := MeshInstance3D.new()
		var eye_mesh := CylinderMesh.new()
		eye_mesh.top_radius = 0.19
		eye_mesh.bottom_radius = 0.19
		eye_mesh.height = 0.03
		eye.mesh = eye_mesh
		eye.material_override = _accent_mat
		eye.position = Vector3(sx, 0.69, 0.0)
		_rig.add_child(eye)

	# 右眼架一口铜锅，左眼留空——「还能再放一口」比两口都占满好读
	var pot := MeshInstance3D.new()
	var pot_mesh := CylinderMesh.new()
	pot_mesh.top_radius = 0.25
	pot_mesh.bottom_radius = 0.19
	pot_mesh.height = 0.26
	pot.mesh = pot_mesh
	pot.material_override = MAT.brass(Color(0.46, 0.33, 0.14))
	pot.position = Vector3(0.30, 0.86, 0.0)
	_rig.add_child(pot)

	var lid := MeshInstance3D.new()
	var lid_mesh := CylinderMesh.new()
	lid_mesh.top_radius = 0.20
	lid_mesh.bottom_radius = 0.25
	lid_mesh.height = 0.05
	lid.mesh = lid_mesh
	lid.material_override = MAT.brass(Color(0.55, 0.40, 0.18))
	lid.position = Vector3(0.30, 1.01, 0.0)
	_rig.add_child(lid)

	var collider := StaticBody3D.new()
	collider.name = "StationBody"
	collider.collision_mask = 0
	var col_shape := CollisionShape3D.new()
	var col_box := BoxShape3D.new()
	col_box.size = Vector3(1.42, 1.05, 0.94)
	col_shape.shape = col_box
	col_shape.position = Vector3(0.0, 0.52, 0.0)
	collider.add_child(col_shape)
	_rig.add_child(collider)


## 地面暖圈：贴地的一圈「可以站这儿」的光，和阀门、取火口是同一套读法
func _build_ring() -> void:
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(HOT_ACCENT.r, HOT_ACCENT.g, HOT_ACCENT.b, 0.75)
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.emission_enabled = true
	_ring_mat.emission = HOT_ACCENT
	_ring_mat.emission_energy_multiplier = 1.0
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var ring := MeshInstance3D.new()
	ring.name = "StationRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 1.32
	torus.outer_radius = 1.46
	ring.mesh = torus
	ring.material_override = _ring_mat
	ring.position = Vector3(0.0, 0.03, 0.0)
	_rig.add_child(ring)


## 蒸汽：四片自下往上飘的软雾。不加灯，只用半透明面片。
## 关键在贴图：没有径向渐变的话，QuadMesh 会在屏幕上留下一个灰色硬边方块。
func _build_steam() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64

	var quad := QuadMesh.new()
	quad.size = Vector2(0.40, 0.40)
	for i in 4:
		var puff := MeshInstance3D.new()
		puff.name = "StationSteam%d" % i
		puff.mesh = quad
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.albedo_texture = tex
		mat.albedo_color = Color(1.0, 0.94, 0.86, 0.14)
		mat.disable_receive_shadows = true
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var y := 1.10 + 0.09 * float(i)
		puff.position = Vector3(0.30 + 0.10 * float(i % 2), y, 0.04 * float(i - 1))
		_rig.add_child(puff)
		_steam.append(puff)
		_steam_y.append(y)


func _build_label() -> void:
	_label = Label3D.new()
	_label.name = "StationLabel"
	_label.font_size = 34
	_label.pixel_size = 0.0075
	_label.outline_size = 6
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position = Vector3(0.0, 1.92, 0.0)
	_rig.add_child(_label)
	_update_label()


func _update_label() -> void:
	if _label == null:
		return
	_label.text = station_name if use_recipe_book else ("料理台" if heat_on else "料理台 · 冷灶")
	_label.modulate = Color("ffd9a8") if heat_on else Color("bccddc")


func _update_tint() -> void:
	var accent := HOT_ACCENT if heat_on else COLD_ACCENT
	if _accent_mat != null:
		_accent_mat.albedo_color = accent
		_accent_mat.emission = accent
	if _ring_mat != null:
		_ring_mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.75)
		_ring_mat.emission = accent

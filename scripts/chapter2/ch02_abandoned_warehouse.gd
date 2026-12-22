
extends Node3D
## 入口生活区西侧的旧退货仓库。只改变这一处支线地貌，不接管主线任务。
const HEAT := preload("res://scripts/chapter2/ch02_heat_haze.gd")
const MAT := preload("res://scripts/chapter2/ch02_materials.gd")
const DIALOGUE := preload("res://scripts/chapter2/ch02_dialogue.gd")
const ORIGIN := Vector3(-65.0, 0.58, 20.0)
const LAVA_RECT := Rect2(-11.0, -7.4, 9.0, 15.5)
const ICE_TIME := 13.0
## 面团被冰封后冻缩的时长。给玩家一个「打错了要等」的实感，又不至于卡住。
const DOUGH_CHILL_TIME := 6.0
const DOUGH_FROZEN_SCALE := Vector3(0.39, 0.22, 0.39)
const GOLD_FLAG := "ch02.side_warehouse_gold_page"
const RECORD_FLAG := "ch02.side_warehouse_record"
const DOUGH_MODEL := preload("res://assets/story_enemies/swelling_dough.glb")
const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const SYRUP_SUPPLY_FLAG := "ch02.side_warehouse_syrup_supply"
const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")

class IceTarget extends StaticBody3D:
	var on_cool: Callable
	var on_hit: Callable
	func receive_ice_hit(at: Vector3) -> void:
		# 命中音在世界坐标上播，波形按命中点衰减，冰靶在墙后也听得出方位
		if on_hit.is_valid():
			on_hit.call(at)
		on_cool.call_deferred()

class HeatTarget extends Node3D:
	var on_heat: Callable
	func _ready() -> void:
		add_to_group("ch02_terrain_heat_targets")
	func receive_fire_ring() -> void:
		if not is_in_group("ch02_terrain_heat_targets"):
			return
		remove_from_group("ch02_terrain_heat_targets")
		on_heat.call()

## 面团台阶自己就是冰靶：不用另立一块石头，冰沙弹打上去就算打中菌落。
class DoughStep extends StaticBody3D:
	var on_ice: Callable
	func receive_ice_hit(at: Vector3) -> void:
		if on_ice.is_valid():
			on_ice.call(at)

class InspectPoint extends Node3D:
	var interact_range := 2.15
	var title := ""
	var action: Callable
	func _ready() -> void:
		add_to_group("interactable")
	func get_prompt() -> String:
		return "按 [F] " + title
	func interact(who: Node) -> void:
		if action.is_valid():
			action.call(who)

var host: Node3D
var player: CavePlayer
var _stone: Material
var _basalt: Material
var _iron: Material
var _wood: Material
var _dark_wood: Material
var _brass: Material
var _ice: Material
var _cooled_stone: Material
var _amber: Material
var _ice_nodes: Array[StaticBody3D] = []
var _dough_nodes: Array[StaticBody3D] = []
var _dough_visuals: Array[Node3D] = []
var _ice_left := 0.0
var _dough_active := false
var _dough_chill_left := 0.0
## 冰桥是两处矿脉的联锁：任意一处都能冷却，但得两处都冷下来桥才凝。
var _ores_cooled := {}
var _cooldown := 0.0
var _last_bank := Vector3(0.0, 0.16, 0.0)
var _cue := false
var _loader_spawned := false
var _fountain: StaticBody3D
var _fountain_ore: StaticBody3D
var _fountain_light: OmniLight3D
var _fountain_flows: Array[Tween] = []
var _lift: AnimatableBody3D
var _lift_ice: Node3D
var _lift_switch: InspectPoint
var _lift_call: InspectPoint
var _lift_brake_heat: HeatTarget
var _lift_up := false
var _lift_moving := false
var _dialogue: CanvasLayer

func setup(game: Node3D, hero: CavePlayer) -> void:
	host = game
	player = hero
	position = ORIGIN
	_stone = MAT.stone(Color(0.47, 0.42, 0.37))
	_basalt = MAT.dark_stone(Color(0.39, 0.37, 0.35))
	_iron = MAT.rust()
	_wood = MAT.wood(Color(0.42, 0.26, 0.14))
	_dark_wood = MAT.dark_wood()
	_brass = MAT.brass(Color(0.59, 0.40, 0.20))
	_ice = _glow(Color(0.30, 0.54, 0.61), Color(0.19, 0.37, 0.56), 0.26)
	_cooled_stone = MAT.stone(Color(0.29, 0.39, 0.43))
	_amber = _glow(Color(0.99, 0.67, 0.24), Color(1.0, 0.45, 0.12), 1.25)
	_build_approach()
	_build_channel()
	_build_dough_route()
	_build_bypass()
	_build_warehouse()
	_build_rewards()
	_build_ice_target(Vector3(-2.8, 0.66, -1.9), "NearCoolingOre", _cool_ore.bind("near", "近处矿脉"))
	_build_ice_target(Vector3(-10.2, 0.66, -1.9), "FarCoolingOre", _cool_ore.bind("far", "远处矿脉"))
	_build_hidden_loading_tunnel()
	set_process(true)
	set_physics_process(true)

func _glow(albedo: Color, emission: Color, strength: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.56
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = strength
	return m

func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material, label: String, solid := false, rot := Vector3.ZERO) -> Node3D:
	var node: Node3D
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		node = body
	else:
		node = Node3D.new()
	node.name = label
	node.position = at
	node.rotation = rot
	parent.add_child(node)
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = mat
	node.add_child(visual)
	return node

func _rock(parent: Node3D, at: Vector3, size: Vector3, mat: Material, yaw := 0.0) -> void:
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 7
	m.rings = 3
	var v := MeshInstance3D.new()
	v.mesh = m
	v.material_override = mat
	v.position = at
	v.rotation = Vector3(0.2, yaw, 0.12)
	v.scale = size
	parent.add_child(v)

func _deck(at: Vector3, width: float, depth: float, top: float, label: String) -> StaticBody3D:
	return _box(self, Vector3(at.x, top - 0.42, at.z), Vector3(width, 0.84, depth), _basalt, label, true) as StaticBody3D

func _light(at: Vector3, color: Color, energy: float, radius: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy
	l.omni_range = radius
	l.shadow_enabled = false
	add_child(l)

func _sign(at: Vector3, title: String, subtitle: String, yaw: float) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	add_child(root)
	_box(root, Vector3(0, 0.67, 0), Vector3(0.17, 1.34, 0.17), _iron, "Post")
	_box(root, Vector3(0, 1.55, 0), Vector3(3.25, 1.08, 0.14), _dark_wood, "Board")
	for y in [1.04, 2.06]:
		_box(root, Vector3(0, y, 0.02), Vector3(3.28, 0.08, 0.19), _iron, "Trim")
	var l := Label3D.new()
	l.text = title
	l.font_size = 44
	l.pixel_size = 0.0105
	l.modulate = Color("e7bd80")
	l.outline_size = 4
	l.position = Vector3(0, 1.74, 0.09)
	root.add_child(l)
	var s := Label3D.new()
	s.text = subtitle
	s.font_size = 28
	s.pixel_size = 0.0085
	s.modulate = Color("c4ad8d")
	s.outline_size = 3
	s.position = Vector3(0, 1.30, 0.09)
	root.add_child(s)

func _lantern(at: Vector3) -> void:
	_box(self, at + Vector3(0, 0.46, 0), Vector3(0.17, 0.92, 0.17), _iron, "LampPost")
	_box(self, at + Vector3(0, 1.14, 0), Vector3(0.38, 0.44, 0.38), _amber, "LampGlass")
	for y in [0.9, 1.38]:
		_box(self, at + Vector3(0, y, 0), Vector3(0.49, 0.13, 0.49), _iron, "LampCap")
	_light(at + Vector3(0, 1.15, 0), Color(1.0, 0.45, 0.16), 1.15, 7.5)

func _build_approach() -> void:
	_deck(Vector3(1.3, 0, 0), 6.6, 5.3, 0.10, "OldLoadingDock")
	_deck(Vector3(-0.1, 0, 4.5), 3.9, 5.0, 0.10, "SouthDock")
	_deck(Vector3(-0.1, 0, 8.0), 3.9, 3.1, 0.10, "BypassEntry")
	for z in [-1.85, 1.85]:
		_box(self, Vector3(2.48, 0.23, z), Vector3(1.1, 0.35, 0.78), _stone, "BrokenGatePier")
	_lantern(Vector3(0.0, 0.14, -2.2))
	_sign(Vector3(2.1, 0.12, -2.0), "旧退货仓库", "右键冰沙弹 / 面团 / 栈道", PI * 0.5)
	# 入口中断的两股旧窄轨，提示货运曾经跨过熔岩沟。
	for z in [-0.58, 0.58]:
		_box(self, Vector3(0.4, 0.17, z), Vector3(4.8, 0.09, 0.08), _iron, "OldRail")
	for x in [-1.2, -0.2, 0.8, 1.8, 2.8]:
		_box(self, Vector3(x, 0.138, 0), Vector3(0.15, 0.10, 1.7), _dark_wood, "RailTie")
	if not Ch02State.has(SYRUP_SUPPLY_FLAG):
		var supply := InspectPoint.new()
		supply.name = "CookingSupplies"
		supply.position = Vector3(0.4, 0.45, 1.72)
		supply.title = "取用断轨旁的料理补给"
		add_child(supply)
		_box(supply, Vector3.ZERO, Vector3(0.74, 0.44, 0.48), _dark_wood, "SupplyCrate")
		for x in [-0.25, 0.25]:
			_box(supply, Vector3(x, 0.22, 0.0), Vector3(0.08, 0.035, 0.50), _brass, "CrateBand")
		supply.action = func(_who: Node):
			if Ch02State.has(SYRUP_SUPPLY_FLAG):
				return
			Ch02State.set_flag(SYRUP_SUPPLY_FLAG, true)
			var stock := RunState.cooking_inventory
			stock.add_dish("dish_caramel_oil", 4)
			stock.add_dish("ice_shot", 4)
			stock.add_dish("fire_ring", 2)
			RunState.save_progress()
			# 开箱：铁扣弹开的短响，位置取箱体世界坐标（queue_free 前算好）
			AUDIO.play_3d(self, "clank", supply.global_position, -12.0, 16.0)
			supply.queue_free()
			_notice("料理补给已入包 · Tab 装备焦香糖油，右键泼向断轨")

func _build_channel() -> void:
	# 与洞窟原熔岩池共用流动着色材质；低于可行走台面。
	var mesh := MeshInstance3D.new()
	mesh.name = "MoltenChannel"
	var surface := PlaneMesh.new()
	surface.size = Vector2(LAVA_RECT.size.x, LAVA_RECT.size.y)
	mesh.mesh = surface
	mesh.position = Vector3(LAVA_RECT.get_center().x, -0.04, LAVA_RECT.get_center().y)
	mesh.material_override = MAT.lava_pool()
	add_child(mesh)
	var haze := HEAT.place(mesh, Vector3.UP * 1.25, Vector2(13.5, 2.5), 3.1, 48.0, false)
	haze.rotation.y = PI * 0.5
	_light(Vector3(-6.6, 1.0, 0), Color(1.0, 0.27, 0.07), 2.1, 12.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21947
	for side in [LAVA_RECT.position.y, LAVA_RECT.end.y]:
		for i in 12:
			_rock(self, Vector3(-11.0 + i * 0.82, -0.05, side), Vector3(1.35, rng.randf_range(0.65, 1.05), 0.9), _basalt, rng.randf_range(-PI, PI))
	for side in [-11.0, -2.0]:
		for j in 15:
			var z := -7.2 + j * 1.02
			if absf(z) < 1.5 or absf(z-4.7) < 1.7:
				continue
			_rock(self, Vector3(side + rng.randf_range(-0.20, 0.20), -0.05, z), Vector3(rng.randf_range(0.75,1.28), rng.randf_range(0.43,0.80), 1.36), _basalt, rng.randf_range(-PI,PI))
	# 北边断墙挡住直线绕过，南边保留有明确标识的旧栈道。
	for i in 5:
		_box(self, Vector3(-2.8 - i * 1.8, 1.25, -8.0), Vector3(1.9, 2.9 - 0.22 * (i % 2), 1.38), _basalt, "CollapsedRetainingWall", true)
		_rock(self, Vector3(-2.8 - i * 1.8, 2.6, -8.0), Vector3(1.7, 0.6, 1.4), _stone, float(i))
	for i in 3:
		var at := Vector3(-3.5 - i * 3.0, 0.20, 0)
		var body := _box(self, at, Vector3(3.03, 0.40, 2.35), _basalt, "IceBridge_%d" % i, true) as StaticBody3D
		# 冷却岩板的顶端裹一层冰纹，侧边依旧是洞窟玄武岩。
		_box(body, Vector3(0, 0.213, 0), Vector3(2.95, 0.09, 2.24), _cooled_stone, "FrostTop")
		for j in 5:
			_rock(body, Vector3(-1.2 + j * 0.58, 0.23, -0.92 + (j % 2) * 1.84), Vector3(0.86, 0.22, 0.55), _ice, j * 0.65)
		for j in 3:
			_rock(body, Vector3(-0.95 + j * 0.91, 0.15, -0.75 + float(j % 2) * 1.45), Vector3(0.48, 0.22, 0.33), _ice, float(j))
		_set_bridge(body, false)
		_ice_nodes.append(body)

func _build_ice_target(at: Vector3, title: String, on_cool: Callable) -> StaticBody3D:
	var body := IceTarget.new()
	body.on_cool = on_cool
	body.on_hit = func(hit_at: Vector3) -> void:
		AUDIO.play_3d(self, "ice_crack", hit_at, -6.0, 28.0)
	body.add_to_group("ch02_warehouse_ice_targets")
	body.name = title
	body.position = at
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.15, 1.45, 1.15)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	_rock(body, Vector3.ZERO, Vector3(1.55, 1.45, 1.52), _basalt, 0.7)
	for i in 4:
		var p := Vector3(cos(i * PI * 0.5) * 0.52, 0.2 + (i % 2) * 0.36, sin(i * PI * 0.5) * 0.52)
		_rock(body, p, Vector3(0.47, 0.65, 0.47), _ice, i * 0.4)
	var label := Label3D.new()
	label.text = "瞄准右键 · 冰沙弹"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 29
	label.pixel_size = 0.008
	label.position = Vector3(0, 1.03, 0)
	label.modulate = Color("a5d7d8")
	label.outline_size = 5
	body.add_child(label)
	return body

func _set_bridge(body: StaticBody3D, enabled: bool) -> void:
	body.visible = enabled
	body.collision_layer = 1 if enabled else 0

func freeze_channel() -> void:
	_ice_left = ICE_TIME
	for i in _ice_nodes.size():
		var body := _ice_nodes[i]
		_set_bridge(body, true)
	# 整条桥一次凝起来：在桥中段播一记，靠距离衰减让远端听着也像同一块冰
	AUDIO.play_3d(self, "ice_crack", to_global(Vector3(-5.0, 0.3, 0.0)), -5.0, 32.0)
	_notice("两处矿脉都冷了 · 冰岩桥凝起 · 13 秒内通过")


## 矿脉联锁：任意一处都能打冷，但只打一处桥凝不起来。
## 以前两处靶子都直接调 freeze_channel，谁先被打中桥都是整条放下，第二处纯摆设。
func _cool_ore(which: String, title: String) -> void:
	var body := get_node_or_null("NearCoolingOre" if which == "near" else "FarCoolingOre") as Node3D
	if _ice_left > 0.0:
		return  # 桥已经在，重复命中不叠加
	if bool(_ores_cooled.get(which, false)):
		return
	_ores_cooled[which] = true
	_mark_ore(body, true)
	if _ores_cooled.size() >= 2:
		freeze_channel()
		return
	AUDIO.play_3d(self, "cook_fail", global_position + Vector3(0, 1.5, 0), -14.0, 18.0)
	_notice("%s冷下来了 · 另一处还在冒热气" % title)


func _mark_ore(body: Node3D, cooled: bool) -> void:
	if body == null:
		return
	for child in body.get_children():
		var label := child as Label3D
		if label == null:
			continue
		label.text = "已冷却 1/2" if cooled else "瞄准右键 · 冰沙弹"
		label.modulate = Color("8fe3ff") if cooled else Color("a5d7d8")


## 桥化掉之后矿脉重新热起来，玩家可以再来一次。
func _reheat_ores() -> void:
	_ores_cooled.clear()
	_mark_ore(get_node_or_null("NearCoolingOre"), false)
	_mark_ore(get_node_or_null("FarCoolingOre"), false)

func _build_dough_route() -> void:
	# 同一个被遗弃的面团菌落沿货道生长。三块冻缩的面团必须被爆炒火圈唤醒。
	var seed := HeatTarget.new()
	seed.name = "DoughHeatTarget"
	seed.position = Vector3(-2.9, 0.42, 4.7)
	seed.on_heat = inflate_dough
	add_child(seed)
	for i in 3:
		var x := -3.2 - i * 2.95
		var top := 0.80 + i * 0.51
		var body := DoughStep.new()
		body.name = "DoughStep_%d" % i
		body.on_ice = _chill_dough
		body.position = Vector3(x, top - 0.26, 4.7)
		body.collision_layer = 0
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.50, 0.52, 2.45)
		cs.shape = shape
		body.add_child(cs)
		add_child(body)
		_dough_nodes.append(body)
		var model := DOUGH_MODEL.instantiate() as Node3D
		_strip_collisions(model)
		var bounds := _model_bounds(model)
		var holder := Node3D.new()
		holder.position = Vector3(x, 0.04, 4.7)
		add_child(holder)
		holder.add_child(model)
		if bounds.size.length() > 0.01:
			var target_size := Vector3(2.65, top, 2.5)
			model.scale = target_size / Vector3(maxf(bounds.size.x, 0.01), maxf(bounds.size.y, 0.01), maxf(bounds.size.z, 0.01))
			model.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * model.scale
		holder.scale = Vector3(0.39, 0.22, 0.39)
		_dough_visuals.append(holder)
	_sign(Vector3(0.6, 0.11, 5.25), "发酵面团", "靠近右键 · 爆炒火圈", PI * 0.5)
	# 面团路线独享的高位卸货窗，落到仓库门廊后可直接取物。
	_deck(Vector3(-11.7, 0, 4.7), 2.6, 2.9, 1.82, "HighLoadingLedge")
	_deck(Vector3(-13.5, 0, 4.7), 2.0, 2.9, 1.28, "HighStep2")
	_deck(Vector3(-15.0, 0, 4.7), 1.5, 2.9, 0.72, "HighStep3")
	# 高台之间有旧货架梁支撑。
	_box(self, Vector3(-11.8, 0.72, 5.9), Vector3(0.32, 1.6, 0.32), _iron, "PlatformBrace")
	_box(self, Vector3(-11.8, 0.72, 3.5), Vector3(0.32, 1.6, 0.32), _iron, "PlatformBrace")

func _model_bounds(model: Node3D) -> AABB:
	var result := AABB()
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh == null:
			continue
		var t := mi.transform
		var parent := mi.get_parent()
		while parent != model and parent is Node3D:
			t = parent.transform * t
			parent = parent.get_parent()
		var rect := t * mi.get_aabb()
		result = rect if result.size == Vector3.ZERO else result.merge(rect)
	return result

func _strip_collisions(node: Node) -> void:
	for c in node.get_children():
		if c is CollisionObject3D:
			c.free()
		else:
			_strip_collisions(c)

func inflate_dough() -> void:
	if _dough_active:
		return
	_set_dough(true)
	_notice("面团膨胀了！沿三块面团跳上旧卸货台")


func _set_dough(active: bool) -> void:
	_dough_active = active
	if active:
		_dough_chill_left = 0.0
	for i in _dough_nodes.size():
		_dough_nodes[i].collision_layer = 1 if active else 0
		var target := Vector3.ONE if active else DOUGH_FROZEN_SCALE
		create_tween().tween_property(_dough_visuals[i], "scale", target, 0.55 if active else 0.35) \
			.set_delay(i * 0.08).set_trans(Tween.TRANS_BACK if active else Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_OUT)


## 冰沙打在面团上：菌落冻缩回去，6 秒内踩不了。
## 火让它长、冰让它缩 —— 同一处机关两个方向，玩家得先想清楚现在要哪一头。
## 已经站在上面的人会随台阶消失掉进熔岩，所以这条路线要「最后再打」。
func _chill_dough(at: Vector3) -> void:
	if _dough_chill_left > 0.0:
		return  # 正在冻着，别重复播声音和提示
	if not _dough_active:
		_notice("面团本来就冻着 · 要用爆炒火圈才发得起来")
		return
	_dough_chill_left = DOUGH_CHILL_TIME
	_set_dough(false)
	AUDIO.play_3d(self, "cook_fail", at, -11.0, 20.0)
	_notice("面团冻缩了 · 6 秒后重新发起来")

func _build_bypass() -> void:
	# 非消耗路线：顺着南边旧栈道绕过熔岩，连续落脚面不要求跳跃。
	_deck(Vector3(-0.1, 0, 10.5), 3.9, 3.0, 0.10, "BypassBendA")
	_deck(Vector3(-6.4, 0, 10.5), 9.0, 2.8, 0.10, "BypassPath")
	_deck(Vector3(-12.0, 0, 10.5), 3.5, 3.0, 0.10, "BypassBendB")
	_deck(Vector3(-15.0, 0, 10.5), 5.2, 2.9, 0.10, "BypassBackWall")
	_deck(Vector3(-17.5, 0, 10.5), 3.7, 3.0, 0.10, "BypassTurn")
	_deck(Vector3(-17.5, 0, 8.1), 3.7, 3.1, 0.16, "BypassReturn")
	_deck(Vector3(-17.5, 0, 6.05), 3.7, 2.4, 0.23, "BypassLanding")
	for i in 8:
		var x := -2.0 - float(i) * 1.5
		_box(self, Vector3(x, 0.55, 11.8), Vector3(0.13, 0.92, 0.13), _iron, "PathPost", true)
		if i != 7:
			_box(self, Vector3(x - 0.75, 0.86, 11.8), Vector3(1.55, 0.10, 0.11), _iron, "PathRail")
		_rock(self, Vector3(x, -0.1, 12.3), Vector3(1.6, 1.0, 1.4), _basalt, i)
	_lantern(Vector3(-0.1, 0.1, 10.0))
	_lantern(Vector3(-12.8, 0.14, 10.3))
	_sign(Vector3(1.45, 0.1, 8.25), "旧栈道", "沿岩壁绕行", PI * 0.5)

func _build_warehouse() -> void:
	_deck(Vector3(-19.0, 0, 0), 16.0, 13.0, 0.25, "WarehouseFoundation")
	# 旧火山石砌筑：外墙分段搭接，屋顶有破损，让环境光与洞窟灯自然进入。
	_box(self, Vector3(-26.7, 2.55, 0), Vector3(0.65, 4.6, 13.0), _stone, "RearStoneWall", true)
	for z in [-6.25, 6.25]:
		if z < 0.0:
			_box(self, Vector3(-19.5, 2.45, z), Vector3(14.7, 4.4, 0.60), _stone, "SideStoneWall", true)
		else:
			_box(self, Vector3(-23.15, 2.45, z), Vector3(7.4, 4.4, 0.60), _stone, "SideStoneWall", true)
			_box(self, Vector3(-13.65, 2.45, z), Vector3(3.1, 4.4, 0.60), _stone, "SideStoneWall", true)
			_box(self, Vector3(-17.4, 4.04, z), Vector3(4.4, 1.22, 0.65), _stone, "BypassLintel", true)
		for i in 6:
			if z > 0.0 and i in [3, 4]:
				continue
			_box(self, Vector3(-25.8 + i * 2.65, 2.6, z), Vector3(0.46, 4.75, 0.84), _basalt, "StoneButtress")
		_box(self, Vector3(-19.5, 4.65, z), Vector3(15.0, 0.28, 0.83), _basalt, "Cornice")
	# 东面是货运拱门，侧面卸货台沿墙内侧进入。
	_box(self, Vector3(-11.3, 2.45, -4.85), Vector3(0.70, 4.4, 3.1), _stone, "FacadeWing", true)
	_box(self, Vector3(-11.3, 2.45, 6.05), Vector3(0.70, 4.4, 0.60), _stone, "SideWindowPier", true)
	_box(self, Vector3(-11.3, 4.83, 4.55), Vector3(0.70, 0.58, 3.65), _stone, "HighLoadingLintel", true)
	for z in [-2.85, 2.85]:
		_box(self, Vector3(-11.3, 1.78, z), Vector3(1.05, 3.05, 0.84), _basalt, "ArchPier", true)
		_box(self, Vector3(-11.28, 3.30, z), Vector3(1.22, 0.28, 1.1), _stone, "ArchCap")
	for j in 11:
		var a := (float(j) + 0.5) * PI / 11.0
		_box(self, Vector3(-11.3, 3.25 + sin(a) * 2.82, cos(a) * 2.82), Vector3(1.0, 0.78, 0.72), _stone, "ArchVoussoir", false, Vector3(a, 0, 0))
	_box(self, Vector3(-11.24, 5.70, 0), Vector3(0.78, 0.42, 5.5), _basalt, "Header")
	# 高卸货台终点进入内侧，不把侧路封死；屋顶局部坍塌，避免把洞顶风格遮完。
	for i in 5:
		var x := -25.9 + float(i) * 3.45
		for side in [-1.0, 1.0]:
			_box(self, Vector3(x, 5.15, side * 3.1), Vector3(0.32, 0.34, 6.5), _iron, "RoofRafter", false, Vector3(side * 0.15, 0, 0))
	for i in 4:
		var x := -25.0 + float(i) * 2.15
		_box(self, Vector3(x, 5.02, -3.35), Vector3(2.18, 0.13, 6.3), _iron, "WeatheredRoof", false, Vector3(-0.15, 0, 0))
	for i in 3:
		var x := -25.0 + float(i) * 2.15
		_box(self, Vector3(x, 5.02, 3.35), Vector3(2.18, 0.13, 6.3), _iron, "BrokenRoof", false, Vector3(0.15, 0, 0))
	_wall_title()
	_lantern(Vector3(-12.0, 0.28, -2.5))
	_lantern(Vector3(-25.3, 0.28, -4.5))
	_light(Vector3(-20.0, 3.4, 0), Color(0.94, 0.61, 0.36), 2.7, 14.0)
	_light(Vector3(-19.5, 4.2, 0.0), Color(0.67, 0.75, 0.92), 1.65, 12.0)
	_light(Vector3(-10.0, 3.5, 0.0), Color(0.96, 0.65, 0.40), 1.25, 9.0)
	_light(Vector3(-24.0, 2.3, 3.5), Color(0.83, 0.63, 0.35), 1.05, 7.0)
	# 沿墙排旧货架，留中间 5 米空地；货箱采用原洞窟的木铁色材料。
	_shelf(Vector3(-18.5, 0.25, -5.4))
	_shelf(Vector3(-23.8, 0.25, -5.4))
	for spec in [[-16.2, -3.5, 0.94], [-24.8, -2.9, 1.08], [-25.2, 4.7, 1.26], [-21.1, 4.95, 0.85]]:
		_crate(Vector3(spec[0], 0.25, spec[1]), spec[2], 0.14)
	_crate(Vector3(-25.15, 1.33, 4.7), 0.92, -0.12)
	_box(self, Vector3(-24.4, 0.86, 0.0), Vector3(2.0, 0.14, 2.1), _wood, "DispatchDesk", true)
	for z in [-0.77, 0.77]:
		for x in [-25.12, -23.68]:
			_box(self, Vector3(x, 0.55, z), Vector3(0.14, 0.62, 0.14), _dark_wood, "DeskLeg")
	# 货架上的退货符号，只在第三章解答 W-C073 载物的真实身份。
	var tag := Label3D.new()
	tag.text = "退货 / W-C073"
	tag.font_size = 35
	tag.pixel_size = 0.011
	tag.position = Vector3(-23.55, 1.43, -4.87)
	tag.modulate = Color("bc7756")
	tag.outline_size = 4
	add_child(tag)

func _wall_title() -> void:
	var title := Label3D.new()
	title.text = "旧 退 货 仓"
	title.font_size = 57
	title.pixel_size = 0.013
	title.modulate = Color("d4a66c")
	title.outline_size = 6
	title.position = Vector3(-10.8, 5.55, 0)
	title.rotation.y = PI * 0.5
	add_child(title)

func _shelf(at: Vector3) -> void:
	for x in [-2.2, 2.2]:
		for z in [-0.45, 0.45]:
			_box(self, at + Vector3(x, 1.48, z), Vector3(0.17, 2.95, 0.16), _iron, "ShelfUpright")
	for y in [0.25, 1.18, 2.08]:
		_box(self, at + Vector3(0, y, 0), Vector3(4.6, 0.15, 1.13), _wood, "ShelfPlank", true)
	for i in 4:
		_crate(at + Vector3(-1.65 + float(i) * 1.1, 0.33 + (i % 2) * 0.93, 0), 0.70, float(i) * 0.04)

func _crate(at: Vector3, size: float, yaw: float) -> void:
	var root := _box(self, at + Vector3.UP * size * 0.5, Vector3(size, size, size), _wood, "OldCrate", true, Vector3(0, yaw, 0))
	for x in [-1.0, 1.0]:
		_box(root, Vector3(x * size * 0.42, 0, size * 0.51), Vector3(size * 0.11, size * 0.97, 0.045), _dark_wood, "WoodStrip")
	for y in [-1.0, 1.0]:
		_box(root, Vector3(0, y * size * 0.4, -size * 0.51), Vector3(size, size * 0.11, 0.045), _dark_wood, "WoodStrip")
	_box(root, Vector3(0, size * 0.51, 0), Vector3(size * 0.14, 0.04, size), _iron, "Band")

func _build_rewards() -> void:
	for spec in [["snow_cream", Vector3(-18, 0.55, -2.9)], ["winter_honey", Vector3(-22.3, 0.55, 3.2)], ["chocolate", Vector3(-20.4, 0.55, -3.3)]]:
		var ingredient := CaveIngredient.new()
		ingredient.name = "WarehouseIngredient_" + str(spec[0])
		ingredient.ingredient_id = str(spec[0])
		ingredient.flag_key = "ch02.side_warehouse_ingredient_" + str(spec[0])
		ingredient.position = spec[1]
		add_child(ingredient)
		ingredient.picked_up.connect(func(id: String):
			AUDIO.play_3d(self, "plate_clink", ingredient.global_position, -11.0, 14.0)
			_notice("拾取 " + FoodData.ingredient_name(id)))
	var paper := _glow(Color("dfc78f"), Color("9a672f"), 0.23)
	var gold := _glow(Color("f5cb65"), Color("ebae37"), 0.65)
	_make_document(Vector3(-24.4, 0.98, -0.5), "拾取金箔残页", GOLD_FLAG, gold, [
		{"who": "", "text": "一页覆着金色薄箔的旧配方。与普通退货单不同，纸上没有红色退货印。"},
		{"who": "", "text": "「配方确实有效。终宴试做余页，送至闸门上层。」印章与雪原礼堂的货签相似。"},
		{"who": "奶蛙", "text": "这张纸，怎么和货签盖着一样的印？"}])
	_make_document(Vector3(-24.4, 0.98, 0.65), "查看旧运输记录", RECORD_FLAG, paper, [
		{"who": "", "text": "退货底单 · W-C073。装载物一栏被油污抹去，目的地只写着「终宴供货 · 封闭闸门」。"},
		{"who": "", "text": "交接备注：车辆进闸后空返。「销毁」栏上盖着返程票一角，原件另存，需核对签名与原印。"},
		{"who": "奶蛙", "text": "跟雪原的货签是同一种印记。这辆车到底运了什么？"}])

func _make_document(at: Vector3, title: String, flag: String, mat: Material, lines: Array) -> void:
	var point := InspectPoint.new()
	point.name = "GoldRecipePage" if flag == GOLD_FLAG else "TransportRecord_W_C073"
	point.position = at
	point.title = title
	add_child(point)
	_box(point, Vector3.ZERO, Vector3(0.70, 0.045, 0.52), mat, "Paper")
	for i in 4:
		_box(point, Vector3(0, 0.027, -0.16 + i * 0.09), Vector3(0.48 - i * 0.045, 0.008, 0.018), _dark_wood, "Ink")
	_box(point, Vector3(0.2, 0.028, 0.16), Vector3(0.10, 0.014, 0.10), _iron, "Seal")
	point.action = func(who: Node):
		if flag == GOLD_FLAG and not Ch02State.has("ch02.golden_learned"):
			_notice("金箔上的文字暂时看不明白。先查清运输站的来访登记。")
			return
		var first := not Ch02State.has(flag)
		Ch02State.set_flag(flag, true)
		# 纸在手里被抽起来的那一下，回看时也放，玩家才知道自己又翻了一遍
		AUDIO.play_3d(self, "paper_take", point.global_position, -9.0, 18.0)
		var item_id := "ch02_warehouse_gold_page" if flag == GOLD_FLAG else "ch02_warehouse_w_c073"
		if not RunState.has_item(item_id):
			RunState.give_item(item_id)
			RunState.save_progress()
		if flag == RECORD_FLAG:
			Ch02State.set_flag("ch02.side_warehouse_box_number", "W-C073")
		if first:
			_notice("获得金箔残页" if flag == GOLD_FLAG else "记录运输箱号 W-C073")
		point.title = "回看金箔残页" if flag == GOLD_FLAG else "回看旧运输记录"
		_show_document(who, lines)
	if Ch02State.has(flag):
		point.title = "回看金箔残页" if flag == GOLD_FLAG else "回看旧运输记录"

func is_reading() -> bool:
	return is_instance_valid(_dialogue) and _dialogue.is_playing()

func _show_document(who: Node, lines: Array) -> void:
	if _dialogue != null and _dialogue.is_playing():
		return
	if _dialogue == null:
		_dialogue = DIALOGUE.new()
		add_child(_dialogue)
		_dialogue.finished.connect(func():
			if is_instance_valid(player):
				player.movement_locked = false)
	if who is CavePlayer:
		who.movement_locked = true
	_dialogue.play(lines, null, player)

func _notice(message: String) -> void:
	if is_instance_valid(host) and host.has_method("_notice"):
		host.call("_notice", message)

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var local_player := to_local(player.global_position)
	if not _loader_spawned and local_player.distance_to(Vector3(-19.4, 0.25, 0.0)) < 6.0:
		_loader_spawned = true
		var loader := ENEMY_SCENE.instantiate()
		loader.name = "WarehouseCargoLoader"
		add_child(loader)
		loader.position = Vector3(-19.4, 0.25, 0.0)
		loader.setup(player, 78.0, 2.4, "cargo_loader")
		loader.set_home()
		# 搬运机倒下时铁壳砸地；用信号里的死亡坐标，不依赖节点还活着
		loader.killed.connect(func(_exp: int, at: Vector3, _boss: bool) -> void:
			AUDIO.play_3d(self, "clank", at, -8.0, 30.0))
	if _ice_left > 0.0:
		_ice_left = maxf(0.0, _ice_left - delta)
		if _ice_left <= 0.0:
			# 已走到桥上的玩家有短暂安全宽限，直到离开桥面。
			if _on_bridge():
				_ice_left = 0.25
			else:
				for body in _ice_nodes:
					_set_bridge(body, false)
				_reheat_ores()
				if to_local(player.global_position).length() < 20.0:
					_notice("冰岩桥重新融化了 · 矿脉又开始冒热气")
	if _dough_chill_left > 0.0:
		_dough_chill_left = maxf(0.0, _dough_chill_left - delta)
		if _dough_chill_left <= 0.0:
			_set_dough(true)
			AUDIO.play_3d(self, "lid_knock", to_global(Vector3(-5.9, 1.2, 4.7)), -11.0, 22.0)
			if to_local(player.global_position).length() < 20.0:
				_notice("面团又发起来了")
	if not _cue and to_local(player.global_position).distance_to(Vector3(1.5, 0.1, 0)) < 5.0:
		_cue = true
		_notice("旧退货仓库 · 冰沙弹能冷却矿脉，也能把断轨上的糖浆凝成落脚板")

func _on_bridge() -> bool:
	var p := to_local(player.global_position)
	return LAVA_RECT.has_point(Vector2(p.x, p.z)) and absf(p.z) < 1.45 and p.y > 0.12 and p.y < 1.9

func _physics_process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if not is_instance_valid(player) or player.movement_locked:
		return
	var p := to_local(player.global_position)
	var in_lava := LAVA_RECT.has_point(Vector2(p.x, p.z))
	if not in_lava and player.is_on_floor() and p.y >= -0.1 and p.x < 5.0 and p.x > -27.5 and absf(p.z) < 13.0:
		_last_bank = p
	if in_lava and p.y < 0.065 and _cooldown <= 0.0:
		_cooldown = 0.85
		player.take_damage(14.0)
		if player.health > 0.0:
			player.global_position = to_global(_last_bank + Vector3.UP * 0.15)
			player.velocity = Vector3.ZERO
			_notice("熔岩灼伤 · 回到最近的安全落脚点")


func _build_hidden_loading_tunnel() -> void:
	_deck(Vector3(-20.7, 0, 10.5), 4.2, 3.0, 0.10, "HiddenTunnelBend")
	_deck(Vector3(-21.4, 0, 13.3), 3.0, 5.5, 0.17, "FountainApproach")
	_deck(Vector3(-28.2, 0, 14.7), 12.2, 4.6, 0.20, "HiddenTunnelFloor")
	for z in [12.4, 17.0]:
		_box(self, Vector3(-28.0, 2.92, z), Vector3(12.1, 5.45, 0.48), _basalt, "TunnelWall", true)
	_box(self, Vector3(-34.0, 2.92, 14.7), Vector3(0.50, 5.45, 5.0), _stone, "TunnelBack", true)
	_box(self, Vector3(-28.0, 6.10, 14.7), Vector3(12.1, 0.52, 5.0), _basalt, "TunnelCeiling", true)
	_box(self, Vector3(-22.3, 4.45, 14.7), Vector3(0.7, 2.6, 4.4), _stone, "FountainLintel", true)
	_lantern(Vector3(-20.7, 0.18, 12.1))
	_sign(Vector3(-21.0, 0.18, 16.6), "旧卸货通道", "冰沙弹冷却喷泉", PI * 0.5)

	_fountain = _box(self, Vector3(-22.8, 1.64, 14.7), Vector3(0.62, 3.05, 4.12), MAT.lava_fall(), "LavaFountain", true) as StaticBody3D
	# 从地槽升起的一排喷柱。碰撞挡住整片门洞，避免从喷柱之间穿过。
	_fountain.get_child(1).hide()
	var jets := Node3D.new()
	_fountain.add_child(jets)
	for i in 6:
		var jet := CylinderMesh.new()
		jet.top_radius = 0.18
		jet.bottom_radius = 0.46
		jet.height = 2.95
		jet.radial_segments = 9
		var column := MeshInstance3D.new()
		column.mesh = jet
		column.material_override = MAT.lava_fall()
		column.position.z = -1.72 + i * 0.69
		jets.add_child(column)
		var flow := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		var duration := 0.30 + i * 0.055
		flow.tween_property(column, "scale:y", 0.72, duration)
		flow.tween_property(column, "scale:y", 1.0, duration)
		_fountain_flows.append(flow)
	_fountain_light = OmniLight3D.new()
	_fountain_light.position = Vector3(-22.7, 2.0, 14.7)
	_fountain_light.light_color = Color(1.0, 0.33, 0.10)
	_fountain_light.light_energy = 2.0
	_fountain_light.omni_range = 8.0
	add_child(_fountain_light)
	_fountain_ore = _build_ice_target(Vector3(-22.15, 0.96, 15.95), "FountainCoolingOre", _cool_fountain)
	for i in 6:
		_rock(self, Vector3(-22.8, 0.22, -1.72 + i * 0.69 + 14.7), Vector3(0.62, 0.23, 0.64), _cooled_stone, i)
	_build_frozen_lift()

func _cool_fountain() -> void:
	if not _fountain.visible:
		return
	for flow in _fountain_flows:
		flow.kill()
	_fountain_flows.clear()
	_set_bridge(_fountain, false)
	_fountain_light.hide()
	_set_bridge(_fountain_ore, false)
	_fountain_ore.remove_from_group("ch02_warehouse_ice_targets")
	_lift_brake_heat.add_to_group("ch02_terrain_heat_targets")
	# 熔岩被抽停：低频倒吸 + 一记冰裂收尾
	AUDIO.play_3d(self, "pipe_suck", to_global(Vector3(-22.8, 1.6, 14.7)), -7.0, 30.0)
	AUDIO.play_3d(self, "ice_crack", to_global(Vector3(-22.15, 0.96, 15.95)), -6.0, 24.0)
	_notice("熔岩喷泉停止了，岩壁后的卸货通道可以通行")

func _build_frozen_lift() -> void:
	var lift_center := Vector3(-27.0, 0.09, 14.7)
	_lift = AnimatableBody3D.new()
	_lift.name = "ThawedCargoLift"
	_lift.position = lift_center
	_lift.collision_layer = 1
	_lift.collision_mask = 0
	add_child(_lift)
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 0.36, 3.45)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	_lift.add_child(collision)
	_box(_lift, Vector3.ZERO, shape.size, _iron, "LiftFrame")
	for z in [-1.2, -0.6, 0.0, 0.6, 1.2]:
		_box(_lift, Vector3(0, 0.135, z), Vector3(2.8, 0.11, 0.55), _wood, "LiftPlank")
	for z in [-1.96, 1.96]:
		_box(self, lift_center + Vector3(0, 2.46, z), Vector3(0.16, 4.9, 0.15), _iron, "LiftGuide")
	_deck(Vector3(-31.2, 0, 14.7), 5.4, 4.1, 3.80, "UpperLoadingShelf")
	_box(self, Vector3(-29.3, 4.0, 13.04), Vector3(1.0, 0.24, 0.22), _iron, "UpperRailing")

	var brake := Vector3(-25.18, 0.85, 16.3)
	_lift_ice = Node3D.new()
	_lift_ice.position = brake
	add_child(_lift_ice)
	_box(self, brake, Vector3(0.68, 1.25, 0.48), _iron, "LiftBrake")
	for i in 5:
		_rock(_lift_ice, Vector3(0.11 + 0.14 * (i % 2), -0.44 + i * 0.23, 0.03), Vector3(0.61, 0.46, 0.71), _ice, i * 0.38)
	_sign(Vector3(-25.10, 0.2, 16.72), "冻结的货梯", "靠近右键 · 爆炒火圈", PI * 0.5)
	_lift_brake_heat = HeatTarget.new()
	_lift_brake_heat.name = "LiftHeatTarget"
	_lift_brake_heat.position = brake
	_lift_brake_heat.on_heat = _thaw_lift
	add_child(_lift_brake_heat)
	_lift_brake_heat.remove_from_group("ch02_terrain_heat_targets")

	_lift_switch = InspectPoint.new()
	_lift_switch.name = "LiftSwitch"
	_lift_switch.position = Vector3(0, 0.45, -1.16)
	_lift_switch.title = "启动货运升降台"
	_lift_switch.action = _ride_lift
	_lift.add_child(_lift_switch)
	_lift_switch.remove_from_group("interactable")
	_lift_call = InspectPoint.new()
	_lift_call.position = Vector3(-24.6, 0.75, 16.3)
	_lift_call.title = "呼叫货运升降台"
	_lift_call.action = _call_lift
	add_child(_lift_call)
	_lift_call.remove_from_group("interactable")
	_lantern(Vector3(-33.25, 3.8, 15.9))

	var supplies := CaveIngredient.new()
	supplies.name = "UpperShelfButter"
	supplies.ingredient_id = "butter"
	supplies.flag_key = "ch02.hidden_lift_butter"
	supplies.position = Vector3(-32.5, 4.13, 14.7)
	add_child(supplies)
	supplies.picked_up.connect(func(id: String):
		AUDIO.play_3d(self, "plate_clink", supplies.global_position, -11.0, 14.0)
		_notice("拾取 " + FoodData.ingredient_name(id)))

func _thaw_lift() -> void:
	_lift_ice.hide()
	_lift_switch.add_to_group("interactable")
	_lift_call.add_to_group("interactable")
	var brake := to_global(Vector3(-25.18, 0.85, 16.3))
	AUDIO.play_3d(self, "ice_crack", brake, -6.0, 26.0)
	AUDIO.play_3d(self, "valve_turn", brake, -10.0, 20.0)
	_notice("制动器解冻了。走上平台，按 F 升降")

func _ride_lift(who: Node) -> void:
	if _lift_moving or _lift_ice.visible or who != player:
		return
	var local := _lift.to_local(player.global_position)
	if absf(local.x) > 1.52 or absf(local.z) > 1.74 or absf(local.y - 0.18) > 0.40:
		_notice("请先站上升降台")
		return
	_move_lift()

func _call_lift(_who: Node) -> void:
	if _lift_moving:
		return
	if not _lift_up:
		_notice("货梯已在下层")
		return
	_move_lift()

func _move_lift() -> void:
	_lift_moving = true
	var height := 0.09 if _lift_up else 3.62
	# 齿链从头转到尾：0.78s 的样本按 2.7s 行程放慢播放，听着才是被拖上去的
	AUDIO.play_3d(self, "lift_motor", _lift.global_position + Vector3(0, 0.6, 0), -8.0, 34.0)
	var ride := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	ride.tween_property(_lift, "position:y", height, 2.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	ride.finished.connect(func():
		_lift_up = not _lift_up
		_lift_moving = false
		AUDIO.play_3d(self, "clank", _lift.global_position, -9.0, 30.0)
	)

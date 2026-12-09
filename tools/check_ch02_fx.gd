extends Node
## 第二章战斗料理特效自检（M3）：
##   14 道菜的配色覆盖 / 近身与远程真的建出特效 / 特效一律不带灯 /
##   一次性特效自己收掉 / 五条新音效都在库里 / 防护与补给走背包真实入口
## 运行：Godot --headless --path . res://tools/check_ch02_fx.tscn
##
## 纪律：凡是能从玩家或背包的真实入口进的，就不许直接调 DishFx；
## 只有「命中点特效」这类没有独立入口的，才直接调。

const DishRules := preload("res://scripts/chapter2/dish_combat.gd")
const DishVisual := preload("res://scripts/chapter2/dish_fx.gd")
const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")

const SLASH_PATH := "res://addons/edgeflux_fx/nodes_3d/edgeflux_slash_3d.gd"
const HIT_PATH := "res://addons/edgeflux_fx/nodes_3d/edgeflux_hit_3d.gd"
const FIRE_PATH := "res://addons/pyrolux_fx/nodes_3d/pyrolux_fire_3d.gd"
const BOOM_PATH := "res://addons/pyrolux_fx/nodes_3d/pyrolux_explosion_3d.gd"

const ALL_DISHES := ["dish_kebab", "dish_curry_rice", "dish_pizza", "dish_corn_tortilla",
	"dish_potato_stew", "dish_corn_soup", "dish_burger", "dish_claypot_rice",
	"dish_tomato_egg", "dish_egg_fried_rice", "dish_borscht", "dish_jam_bread",
	"dish_cold_noodle", "dish_eight_treasure"]

var scene: Node
var player
var inventory
var backpack
var failures: Array[String] = []
var frames := 0
var done := false


func _ready() -> void:
	var state := get_node_or_null("/root/Ch02State")
	if state != null:
		state.call("reset")
	RunState.guards = []
	var packed: PackedScene = load("res://scenes/chapter2/volcano_cave.tscn")
	if packed == null:
		_fail("场景加载失败")
		_finish()
		return
	scene = packed.instantiate()
	add_child(scene)
	player = scene.get("player")
	inventory = RunState.cooking_inventory
	backpack = scene.get("travel_backpack")


func _process(_delta: float) -> void:
	if done:
		return
	frames += 1
	if frames < 30:
		return
	done = true
	await _run()
	_finish()


func _run() -> void:
	_check(scene != null and player != null and backpack != null, "火山洞窟、玩家、背包都已就位")
	if scene == null or player == null or backpack == null:
		return
	# 章二进场默认会滑一段矿车，背包的输入在这期间整段让路
	scene.set("riding", false)
	player.movement_locked = false
	player.pan_heat.value = 50.0
	player.basic_damage = 18.0
	player.damage_multiplier = 1.0
	await _pump(3)

	# 1) 配色：14 道菜一道都不能漏，否则会退回默认米色
	var missing: Array[String] = []
	for dish_id in ALL_DISHES:
		if not DishVisual.TINT.has(dish_id):
			missing.append(dish_id)
	_check(missing.is_empty(), "14 道菜都有配色（缺 %s）" % ", ".join(missing))
	var bad_tint: Array[String] = []
	for dish_id in ALL_DISHES:
		var tint: Color = DishVisual.tint_of(dish_id)
		if tint.r <= 0.0 or tint.g <= 0.0 or tint.b <= 0.0:
			bad_tint.append(dish_id)
	_check(bad_tint.is_empty(), "配色都是看得见的颜色（%s）" % ", ".join(bad_tint))

	# 2) 近身起手：环（烤肉串）与扇形（咖喱饭）各建一层锅气弧
	var slash_before := _fx_nodes(SLASH_PATH).size()
	DishVisual.melee_cast(player, "dish_kebab")
	await _pump(1)
	var ring_slash := _fx_nodes(SLASH_PATH).size() - slash_before
	_check(ring_slash >= 1, "烤肉串挥出时有锅气弧（新增 %d 个）" % ring_slash)
	var ring_fire := _fx_nodes(FIRE_PATH).size()
	_check(ring_fire >= 1, "烤肉串真的点起一圈油火（%d）" % ring_fire)

	DishVisual.melee_cast(player, "dish_curry_rice")
	await _pump(1)
	_check(_fx_nodes(SLASH_PATH).size() > slash_before + ring_slash, "咖喱饭挥出时也有弧光")

	# 3) 走真实左键：装了菜以后按左键，场上的特效必须真的多出来
	player.load_pan_dish("dish_kebab")
	inventory.add_dish("dish_kebab", 2)
	player.attack_cooldown = 0.0
	await _pump(2)
	var before_click := _fx_nodes(SLASH_PATH).size()
	await _press("basic_attack", 4)
	_check(_fx_nodes(SLASH_PATH).size() > before_click, "按左键真的挥出锅气弧")

	# 4) 所有插件特效一律不许带灯：全场只有 4 盏灯，特效再挂一盏就把炉火挤掉
	var lit: Array[String] = []
	var fx_total := 0
	for path in [SLASH_PATH, HIT_PATH, FIRE_PATH, BOOM_PATH]:
		for node in _fx_nodes(path):
			fx_total += 1
			if _omni_lights(node) > 0:
				lit.append(path.get_file())
			if bool(node.get("light_enabled")):
				lit.append(path.get_file() + ":light_enabled")
	_check(fx_total > 0, "场上确实建出了插件特效（%d 个）" % fx_total)
	_check(lit.is_empty(), "特效一个灯都没挂（%s）" % ", ".join(lit))

	# 5) 一次性特效会自己收掉：等够时长，插件节点要回落
	var peak := _fx_nodes(SLASH_PATH).size()
	for i in 100:
		await get_tree().physics_frame
	var settled := _fx_nodes(SLASH_PATH).size()
	_check(peak > settled, "弧光播完自己收掉（%d → %d）" % [peak, settled])

	# 6) 远程：起手有暖色枪口光，命中点有火花
	var boom_before := _fx_nodes(BOOM_PATH).size()
	DishVisual.ammo_cast(player, "dish_pizza")
	await _pump(1)
	DishVisual.ammo_hit("dish_pizza", player.global_position + Vector3(0.0, 1.0, -2.0), Vector3.UP)
	await _pump(1)
	_check(_fx_nodes(HIT_PATH).size() > 0, "远程命中建出了打击火花")
	_check(_fx_nodes(BOOM_PATH).size() > boom_before, "披萨命中带一小团锅气爆")

	# 7) 弹体外观：披萨是圆球、玉米饼是薄盘，普通弹保持原样
	var plain: Node = _spawn_probe("")
	var pizza: Node = _spawn_probe("dish_pizza")
	var tortilla: Node = _spawn_probe("dish_corn_tortilla")
	_check(plain != null and pizza != null and tortilla != null, "三种弹体都建得出来")
	if plain != null and pizza != null and tortilla != null:
		_check(plain.get("dish_id") == "", "普通弹不带菜名")
		_check(pizza.get("dish_id") == "dish_pizza", "披萨弹记住了菜名")
		_check(pizza.get("mesh_instance").mesh is SphereMesh, "披萨是圆球")
		_check(tortilla.get("mesh_instance").mesh is CylinderMesh, "玉米饼是薄圆盘")
		plain.free()
		pizza.free()
		tortilla.free()

	# 8) 防护装上：走背包的 equip，脚下要有一圈护环（ToruseMesh 是自绘的，不是插件）
	var ring_before := _torus_count()
	inventory.add_dish("dish_potato_stew", 1)
	backpack.call("equip", "dish_potato_stew")
	await _pump(1)
	_check(_torus_count() > ring_before, "装上土豆炖肉时脚下起一圈护环")
	_check("dish_potato_stew" in RunState.guards, "土豆炖肉真的进了防护位")

	# 9) 补给吃下：走背包的 use_food，脚下冒热气
	var steam_before := _fx_nodes(FIRE_PATH).size()
	inventory.add_dish("dish_tomato_egg", 1)
	backpack.call("use_food", "dish_tomato_egg")
	await _pump(1)
	_check(_fx_nodes(FIRE_PATH).size() > steam_before, "吃下番茄炒蛋时脚下冒热气")

	# 10) 五条新音效都在库里，而且真的合成得出来
	var missing_sfx: Array[String] = []
	for id in ["dish_swing", "dish_sizzle", "dish_thud", "dish_shot", "dish_sip"]:
		if not AUDIO.IDS.has(id):
			missing_sfx.append(id + ":未登记")
			continue
		var stream: AudioStreamWAV = AUDIO.stream_for(id)
		if stream == null:
			missing_sfx.append(id + ":合成失败")
		elif stream.get_length() <= 0.05:
			missing_sfx.append(id + ":太短")
	_check(missing_sfx.is_empty(), "五条料理音效都能合成（%s）" % ", ".join(missing_sfx))

	# 收尾：把测试写进存档的东西改回去
	RunState.guards = []
	player.timed.clear()
	await _pump(2)


# ------------------------------------------------------------------ 工具

## 场上挂着某个插件脚本的节点（按脚本路径认，不按 class_name：全新 clone 上没有类缓存）
func _fx_nodes(path: String) -> Array:
	var out: Array = []
	for node in find_children("*", "Node3D", true, false):
		var script := node.get_script() as Script
		if script != null and script.resource_path == path:
			out.append(node)
	return out


func _omni_lights(node: Node) -> int:
	var count := 1 if node is OmniLight3D else 0
	for child in node.get_children():
		count += _omni_lights(child)
	return count


func _torus_count() -> int:
	var count := 0
	for node in find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).mesh is TorusMesh:
			count += 1
	return count


## 造一枚弹体只为了看外观，不进任何结算
func _spawn_probe(dish_id: String) -> Node:
	var packed: PackedScene = load("res://scenes/projectile.tscn")
	if packed == null:
		return null
	var shot := packed.instantiate()
	add_child(shot)
	shot.call("configure", player.global_position, Vector3.FORWARD, 10.0, 0.0, false)
	if not dish_id.is_empty():
		shot.call("set_dish", dish_id)
	return shot


func _press(action: String, count := 3) -> void:
	player.skill_cooldown = 0.0
	player.attack_cooldown = 0.0
	Input.action_press(action)
	await _pump(count)
	Input.action_release(action)
	await _pump(1)


func _pump(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	if ok:
		print("  [PASS] ", label)
	else:
		print("  [FAIL] ", label)
		failures.append(label)


func _fail(label: String) -> void:
	print("  [FAIL] ", label)
	failures.append(label)


func _finish() -> void:
	if failures.is_empty():
		print("[check_ch02_fx] PASS 全部通过")
	else:
		print("[check_ch02_fx] FAIL %d 项：" % failures.size())
		for item in failures:
			print("  - ", item)
	get_tree().quit(0 if failures.is_empty() else 1)

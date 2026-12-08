extends Node
## 第二章战斗料理自检（M1）：
##   12 食材 / 14 配方 / 五类槽位 / 环与扇形判定 / 灼烧与减速 / 三发扇形与穿透 / 防护位
## 运行：Godot --headless --path . res://tools/check_ch02_dish.tscn
##
## 纪律：右键和左键都要走真实的输入入口（Input.action_press + 推物理帧），
## 不许像上一轮那样直接调内部函数——那样测绿了实机也是废的。

const DishRules := preload("res://scripts/chapter2/dish_combat.gd")
const PROJECTILE := preload("res://scripts/projectile.gd")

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
	player.movement_locked = false
	player.pan_heat.value = 50.0
	player.basic_damage = 18.0
	player.damage_multiplier = 1.0

	# 1) 12 样火山食材都在表里，且都有中文名
	var volcano := FoodData.volcano_ingredient_ids()
	_check(volcano.size() == 12, "火山篇有 12 样新食材（%d）" % volcano.size())
	var named := 0
	for id in volcano:
		if FoodData.ingredient_name(id) != id:
			named += 1
	_check(named == 12, "12 样食材都能查到中文名（%d/12）" % named)

	# 2) 14 条火山配方，且一条都不碰第一章食材
	var chapter_one := ["chili", "oil", "fruit", "ice", "mushroom", "cream", "flour",
		"black_salt", "sweet_potato", "caramel", "chocolate", "butter", "sugar", FoodData.BURNT]
	var volcano_recipes := 0
	var crossed: Array[String] = []
	for entry in FoodData.RECIPES:
		var recipe: Dictionary = entry
		var inputs: Array = recipe.get("inputs", [])
		var is_volcano := volcano.has(String(inputs[0])) and volcano.has(String(inputs[1]))
		if not is_volcano:
			continue
		volcano_recipes += 1
		for raw in inputs:
			if chapter_one.has(String(raw)):
				crossed.append(String(recipe.get("id", "")))
	_check(volcano_recipes == 14, "火山篇有 14 条配方（%d）" % volcano_recipes)
	_check(crossed.is_empty(), "火山篇配方不掺第一章食材（%s）" % ", ".join(crossed))

	# 3) 每道菜都有 spec，四类数量对得上
	var counts := {"melee": 0, "ammo": 0, "guard": 0, "supply": 0}
	for dish_id in ["dish_kebab", "dish_curry_rice", "dish_pizza", "dish_corn_tortilla",
			"dish_potato_stew", "dish_corn_soup", "dish_burger", "dish_claypot_rice",
			"dish_tomato_egg", "dish_egg_fried_rice", "dish_borscht", "dish_jam_bread",
			"dish_cold_noodle", "dish_eight_treasure"]:
		var category := DishRules.category(dish_id)
		if category.is_empty():
			failures.append("缺 spec：" + dish_id)
			continue
		counts[category] = int(counts.get(category, 0)) + 1
	_check(counts["melee"] == 2 and counts["ammo"] == 2 and counts["guard"] == 4 and counts["supply"] == 6,
			"近身 2 / 远程 2 / 防护 4 / 补给 6（%s）" % str(counts))

	# 4) 试做一份烤肉串：扣两份料、出一份、写手记
	inventory.add_ingredient("mutton", 2)
	inventory.add_ingredient("curry", 2)
	RunState.cooking_journal.erase("kebab")
	var kebab_before: int = inventory.dish_count("dish_kebab")
	var kebab = load("res://scripts/chapter2/cooking_system.gd").new()
	add_child(kebab)
	kebab.setup(inventory)
	var made: Dictionary = kebab.craft("mutton", "curry", 0)
	_check(bool(made.get("ok", false)), "岩羊肉 + 咖喱粉 能做烤肉串")
	_check(FoodData.batch_yield("dish_kebab") == 1, "近身料理一批 1 份")
	_check(inventory.dish_count("dish_kebab") >= kebab_before + 1, "烤肉串真的进了背包")
	_check(RunState.cooking_journal.has("kebab"), "烤肉串写进料理手记")
	_check(inventory.ingredient_count("mutton") == 1, "扣掉的是两份料里的各一份")

	# 5) 远程弹药一批 3 发（披萨），近身还是一批 1 份
	inventory.add_ingredient("bread", 1)
	inventory.add_ingredient("cheese", 1)
	var pizza_before: int = inventory.dish_count("dish_pizza")
	kebab.craft("bread", "cheese", 0)
	_check(FoodData.batch_yield("dish_pizza") == 3, "远程弹药一批 3 发")
	_check(inventory.dish_count("dish_pizza") >= pizza_before + 3, "披萨真的按 3 发入库")

	# 5b) 背包里的按钮：近身能装锅、远程能装法杖、防护能装备
	inventory.add_dish("dish_kebab", 1)
	inventory.add_dish("dish_potato_stew", 1)
	var actions := {}
	for entry in backpack.call("_meal_entries"):
		actions[String(entry.get("key", ""))] = String(entry.get("action_label", ""))
	_check(String(actions.get("meal_dish_kebab", "")) == "装到锅右键", "烤肉串在背包里能装到锅右键")
	_check(String(actions.get("meal_dish_pizza", "")) == "装到法杖左键", "披萨在背包里能装到法杖左键")
	_check(String(actions.get("meal_dish_potato_stew", "")) == "装备", "土豆炖肉在背包里能装备")
	backpack.call("_select_pan_dish", "dish_kebab")
	_check(player.pan_dish == "dish_kebab", "点一下就把菜装进锅里")
	backpack.call("_select_ammo_dish", "dish_pizza")
	_check(player.ammo_dish == "dish_pizza" and player.staff_mode, "点一下就把弹药装进法杖")
	player.staff_mode = false
	player.pan_dish = ""

	# 5c) 场景里真的摆得出来：新食材必须是可拾取物，而不只是数据
	#     （台地脚本与节点名是交叉的：terrace_c 那间才是仓库，所以这里按全场景找）
	var pantry := 0
	for node in scene.find_children("Ingredient_*", "Area3D", true, false):
		if node is CaveIngredient and FoodData.volcano_ingredient_ids().has((node as CaveIngredient).ingredient_id):
			pantry += 1
	_check(pantry >= 8, "仓库里摆得出 8 样火山食材（%d）" % pantry)

	# 6) 装锅 + 右键：消耗一份，对 60 血杂兵打出 110% 挥锅伤害（≈19.8）
	_clear_foes()
	var foe = _spawn_foe(Vector3(0.0, 0.0, -1.6))
	var foe_hp: float = float(foe.get("hp"))
	inventory.add_dish("dish_kebab", 2)
	player.pan_dish = "dish_kebab"
	player.staff_mode = false
	player.skill_cooldown = 0.0
	player.pan_heat.value = 50.0
	var stock_before: int = inventory.dish_count("dish_kebab")
	await _press("main_skill", 3)
	var dealt := foe_hp - float(foe.get("hp"))
	var expected: float = float(player.basic_damage) * float(player.damage_multiplier) * float(player.pan_heat.damage_scale()) * 1.10
	_check(inventory.dish_count("dish_kebab") == stock_before - 1, "右键放掉一份烤肉串")
	_check(absf(dealt - expected) <= 0.2, "烤肉串打出 %.1f（应为 %.1f）" % [dealt, expected])
	_check(absf(expected - 19.8) <= 0.2, "基准伤害就是方案里的 19.8（%.1f）" % expected)
	_clear_foes()

	# 7) 环：正前 2 米和背后 2 米都吃，5 米外不吃；同一次只结算一次
	var front = _spawn_foe(Vector3(0.0, 0.0, -2.0))
	var back = _spawn_foe(Vector3(0.0, 0.0, 2.0))
	var far = _spawn_foe(Vector3(0.0, 0.0, -5.0))
	await _pump(1)
	var hp_front: float = float(front.get("hp"))
	var hp_back: float = float(back.get("hp"))
	var hp_far: float = float(far.get("hp"))
	var ring := DishRules.cast_melee(player, "dish_kebab")
	_check(int(ring.get("hits", 0)) == 2, "火圈命中两个目标（%d）" % int(ring.get("hits", 0)))
	_check(float(front.get("hp")) < hp_front and float(back.get("hp")) < hp_back, "身前身后都在圈里")
	_check(is_equal_approx(float(far.get("hp")), hp_far), "5 米外不在圈里")
	_check(absf((hp_front - float(front.get("hp"))) - expected) <= 0.2, "同一个目标只结算一次（%.1f）" % (hp_front - float(front.get("hp"))))
	_clear_foes()

	# 8) 灼烧：挂上后掉血，2 秒到点自己停
	var burning = _spawn_foe(Vector3(0.0, 0.0, -2.0))
	burning.set("move_speed", 0.0)
	burning.set("_base_speed", 0.0)
	await _pump(1)
	var burn_hp: float = float(burning.get("hp"))
	DishRules.cast_melee(player, "dish_kebab")
	_check(burning.has_method("apply_burn"), "敌人身上有 apply_burn 入口")
	await _pump(40)
	var burn_mid: float = float(burning.get("hp"))
	_check(burn_mid < burn_hp - 1.0, "灼烧在 0.7 秒里已经掉了 %.1f 点" % (burn_hp - burn_mid))
	await _pump(90)
	var burn_end: float = float(burning.get("hp"))
	await _pump(30)
	_check(is_equal_approx(float(burning.get("hp")), burn_end), "2 秒之后灼烧停下，不再掉血")
	_check(burn_end < burn_hp - 5.0, "灼烧总共掉 %.1f 点（不是挠痒）" % (burn_hp - burn_end))
	_clear_foes()

	# 9) 咖喱饭：正前 3 米命中，背后 3 米和 4 米外都不中
	var curry_front = _spawn_foe(Vector3(0.0, 0.0, -3.0))
	var curry_back = _spawn_foe(Vector3(0.0, 0.0, 3.0))
	var curry_far = _spawn_foe(Vector3(0.0, 0.0, -4.0))
	await _pump(1)
	var cf: float = float(curry_front.get("hp"))
	var cb: float = float(curry_back.get("hp"))
	var cfar: float = float(curry_far.get("hp"))
	var curry := DishRules.cast_melee(player, "dish_curry_rice")
	_check(int(curry.get("hits", 0)) == 1, "扇形只命中正前方那一个（%d）" % int(curry.get("hits", 0)))
	_check(float(curry_front.get("hp")) < cf, "身前 3 米吃得到")
	_check(is_equal_approx(float(curry_back.get("hp")), cb), "背后 3 米吃不到")
	_check(is_equal_approx(float(curry_far.get("hp")), cfar), "4 米外吃不到")
	var slow_speed: float = float(curry_front.get("move_speed"))
	var base_speed: float = float(curry_front.get("_base_speed"))
	_check(slow_speed <= base_speed * 0.75 + 0.05, "咖喱饭把脚步黏住（%.2f → %.2f）" % [base_speed, slow_speed])
	_clear_foes()

	# 10) 披萨：一次 3 发、单发 15、扇形 ±12°
	inventory.add_dish("dish_pizza", 1)
	player.ammo_dish = "dish_pizza"
	player.staff_mode = true
	player.basic_damage = 18.0
	player.damage_multiplier = 1.0
	var shots_before := _projectiles().size()
	var pizza_stock: int = inventory.dish_count("dish_pizza")
	await _press("basic_attack", 3)
	var pizza_shots := _projectiles()
	_check(pizza_shots.size() - shots_before == 3, "披萨一次射出 3 发（%d）" % (pizza_shots.size() - shots_before))
	_check(inventory.dish_count("dish_pizza") == pizza_stock - 1, "三发只扣一份库存")
	var single_damage: float = float(pizza_shots[0].get("damage"))
	_check(absf(single_damage - 15.0) <= 0.2, "单发 50%% 远程伤害 = 15（%.1f）" % single_damage)
	var spread := 0.0
	var first_dir: Vector3 = pizza_shots[0].get("direction")
	var last_dir: Vector3 = pizza_shots[2].get("direction")
	spread = rad_to_deg(first_dir.angle_to(last_dir))
	_check(absf(spread - 24.0) <= 1.0, "最外两发张开 %.1f°（应为 24°）" % spread)
	for shot in pizza_shots:
		shot.free()

	# 11) 玉米饼：一发重弹，能穿透两个目标
	inventory.add_dish("dish_corn_tortilla", 1)
	player.ammo_dish = "dish_corn_tortilla"
	var tortilla_before := _projectiles().size()
	await _press("basic_attack", 3)
	var tortilla_shots := _projectiles()
	_check(tortilla_shots.size() - tortilla_before == 1, "玉米饼只射一发")
	var tortilla = tortilla_shots[tortilla_shots.size() - 1]
	_check(absf(float(tortilla.get("damage")) - 45.0) <= 0.3, "单发 150%% 远程伤害 = 45（%.1f）" % float(tortilla.get("damage")))
	_check(int(tortilla.get("_hits_left")) == 3, "穿透 3 次（打穿两个，第三个不掉血）")
	for shot in tortilla_shots:
		shot.free()

	# 12) 空弹：不发射、不扣火候
	player.ammo_dish = "dish_pizza"
	inventory.dishes["dish_pizza"] = 0
	player.pan_heat.value = 50.0
	var heat_before: float = player.pan_heat.value
	var empty_before := _projectiles().size()
	await _press("basic_attack", 3)
	_check(_projectiles().size() == empty_before, "空弹不产生弹体")
	_check(player.pan_heat.value > heat_before - 1.0, "空弹不扣火候（只走自然散热，%.1f → %.1f）" % [heat_before, player.pan_heat.value])
	player.staff_mode = false

	# 13) 防护：土豆炖肉 +12 上限 / 6% 减伤
	var stats := DishRules.guard_stats(["dish_potato_stew"])
	_check(is_equal_approx(float(stats["max_health"]), 112.0), "土豆炖肉把生命上限抬到 112（%.0f）" % float(stats["max_health"]))
	_check(is_equal_approx(float(stats["reduction"]), 0.06), "土豆炖肉给 6% 减伤")
	var legacy := DishRules.guard_stats(["cream_guard", "pastry_shield"])
	_check(is_equal_approx(float(legacy["max_health"]), 108.0) and is_equal_approx(float(legacy["reduction"]), 0.08),
			"第一章的旧防护菜数值没走样")

	# 14) 装上防护位：上限变高但不回血；卸下把当前生命夹回去
	RunState.guards = []
	inventory.add_dish("dish_potato_stew", 1)
	inventory.add_dish("dish_corn_soup", 1)
	inventory.add_dish("dish_burger", 1)
	player.health = 100.0
	backpack.call("equip", "dish_potato_stew")
	await _pump(2)
	_check(is_equal_approx(player.max_health, 112.0), "装上后上限 112（%.0f）" % player.max_health)
	_check(is_equal_approx(player.health, 100.0), "装上限不补满血（%.0f）" % player.health)
	backpack.call("equip", "dish_corn_soup")
	backpack.call("equip", "dish_burger")
	_check(RunState.guards.size() == 2, "防护位只有两格（%d）" % RunState.guards.size())
	_check(inventory.dish_count("dish_burger") == 1, "第三道装不上去，也不扣料")
	player.health = 112.0
	backpack.call("equip", "dish_potato_stew")
	await _pump(2)
	_check(RunState.guards.size() == 1, "同名菜卸下后只剩一道")
	_check(player.max_health <= 108.5, "卸下土豆炖肉，上限掉回去（%.0f）" % player.max_health)
	_check(player.health <= player.max_health + 0.01, "当前生命被夹回上限（%.0f/%.0f）" % [player.health, player.max_health])
	RunState.guards = []
	await _pump(2)

	# 15) 章二的战斗 tick 还在跑（B1 回归锁）
	_check(player.travel_combat, "章二常开战斗模式，料理 tick 每帧都在算")
	_check(is_equal_approx(player.max_health, 100.0), "清空防护位后上限回到 100")

	# 16) 第一章的旧菜没被挤掉
	_check(FoodData.dish_name("dish_snow_night_honey_milk") == "雪夜蜜乳", "第一章的甜点还在同一张表里")
	_check(not FoodData.find_recipe("chocolate", "sugar").is_empty(), "巧克力 + 糖 仍然能做熔岩硬糖")

	# 收尾：把测试写进去的存档改回去，免得污染别的自检
	RunState.guards = []
	RunState.save_progress()


# ------------------------------------------------------------------ 工具
func _pump(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _press(action: String, count := 3) -> void:
	player.skill_cooldown = 0.0
	player.attack_cooldown = 0.0
	Input.action_press(action)
	await _pump(count)
	Input.action_release(action)
	await _pump(1)


func _projectiles() -> Array:
	var found: Array = []
	for node in get_tree().root.find_children("*", "Area3D", true, false):
		if node.get_script() == PROJECTILE:
			found.append(node)
	return found


func _spawn_foe(offset: Vector3) -> Node:
	var foe = load("res://scripts/chapter2/ch02_enemy.gd").new()
	scene.add_child(foe)
	foe.global_position = player.global_position + offset
	return foe


func _clear_foes() -> void:
	# Boss 也在 enemies 组里：顺手清掉会让炉子那边留一个悬空引用，别碰它
	for foe in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(foe) and not bool(foe.get("is_boss")):
			foe.free()


func _check(ok: bool, label: String) -> void:
	if ok:
		print("  [PASS] ", label)
	else:
		failures.append(label)
		print("  [FAIL] ", label)


func _fail(label: String) -> void:
	failures.append(label)
	print("  [FAIL] ", label)


func _finish() -> void:
	if failures.is_empty():
		print("[check_ch02_dish] PASS 全部通过")
		get_tree().quit(0)
	else:
		print("[check_ch02_dish] FAIL %d 项：" % failures.size())
		for item in failures:
			print("  - ", item)
		get_tree().quit(1)

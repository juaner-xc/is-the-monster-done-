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
	_check(FoodData.batch_yield("dish_kebab") == 2, "近身料理一批 2 份")
	_check(inventory.dish_count("dish_kebab") >= kebab_before + 2, "烤肉串真的进了背包")
	_check(RunState.cooking_journal.has("kebab"), "烤肉串写进料理手记")
	_check(inventory.ingredient_count("mutton") == 1, "扣掉的是两份料里的各一份")

	# 5) 远程弹药一批 6 发（披萨），近身一批 2 份
	inventory.add_ingredient("bread", 1)
	inventory.add_ingredient("cheese", 1)
	var pizza_before: int = inventory.dish_count("dish_pizza")
	kebab.craft("bread", "cheese", 0)
	_check(FoodData.batch_yield("dish_pizza") == 6, "远程弹药一批 6 发")
	_check(inventory.dish_count("dish_pizza") >= pizza_before + 6, "披萨真的按 6 发入库")

	# 5b) 背包里的按钮：近身能装锅、远程能装法杖、防护能装备
	inventory.add_dish("dish_kebab", 1)
	inventory.add_dish("dish_potato_stew", 1)
	var actions := {}
	for entry in backpack.call("_meal_entries"):
		actions[String(entry.get("key", ""))] = String(entry.get("action_label", ""))
	_check(String(actions.get("meal_dish_kebab", "")) == "装到锅左键", "烤肉串在背包里能装到锅左键")
	_check(String(actions.get("meal_dish_pizza", "")) == "装到法杖右键", "披萨在背包里能装到法杖右键")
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
	_check(pantry >= 12, "场景里摆得出 12 样火山食材（%d）" % pantry)

	# 6) 装锅 + 左键：消耗一份，对 60 血杂兵打出 110% 挥锅伤害（≈19.8）
	_clear_foes()
	var foe = _spawn_foe(Vector3(0.0, 0.0, -1.6))
	var foe_hp: float = float(foe.get("hp"))
	inventory.add_dish("dish_kebab", 2)
	player.pan_dish = "dish_kebab"
	player.staff_mode = false
	player.attack_cooldown = 0.0
	player.pan_heat.value = 50.0
	var stock_before: int = inventory.dish_count("dish_kebab")
	await _press("basic_attack", 3)
	var dealt := foe_hp - float(foe.get("hp"))
	var expected: float = float(player.basic_damage) * float(player.damage_multiplier) * float(player.pan_heat.damage_scale()) * 1.10
	_check(inventory.dish_count("dish_kebab") == stock_before - 1, "左键放掉一份烤肉串")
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
	player.skill_cooldown = 0.0
	player.basic_damage = 18.0
	player.damage_multiplier = 1.0
	var shots_before := _projectiles().size()
	var pizza_stock: int = inventory.dish_count("dish_pizza")
	await _press("main_skill", 3)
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
	player.skill_cooldown = 0.0
	var tortilla_before := _projectiles().size()
	await _press("main_skill", 3)
	var tortilla_shots := _projectiles()
	_check(tortilla_shots.size() - tortilla_before == 1, "玉米饼只射一发")
	var tortilla = tortilla_shots[tortilla_shots.size() - 1]
	_check(absf(float(tortilla.get("damage")) - 45.0) <= 0.3, "单发 150%% 远程伤害 = 45（%.1f）" % float(tortilla.get("damage")))
	_check(int(tortilla.get("_hits_left")) == 3, "穿透 3 次（打穿两个，第三个不掉血）")
	for shot in tortilla_shots:
		shot.free()

	# 12) 弹尽：一件远程都没有时不发射、不扣火候
	player.ammo_dish = "dish_pizza"
	player.ammo_slots.assign(["", ""])
	player.ammo_slot = 0
	for ammo_id in ["dish_pizza", "dish_corn_tortilla", "ice_shot"]:
		inventory.dishes[ammo_id] = 0
	player.pan_heat.value = 50.0
	player.skill_cooldown = 0.0
	var heat_before: float = player.pan_heat.value
	var empty_before := _projectiles().size()
	await _press("main_skill", 3)
	_check(_projectiles().size() == empty_before, "空弹不产生弹体")
	_check(player.pan_heat.value > heat_before - 1.0, "空弹不扣火候（只走自然散热，%.1f → %.1f）" % [heat_before, player.pan_heat.value])
	player.staff_mode = false

	# 12b) 自动上膛：手上这道打空，会自己换成另一格还有货的远程菜
	inventory.add_dish("dish_corn_tortilla", 2)
	player.ammo_slots.assign(["dish_pizza", "dish_corn_tortilla"])
	player.ammo_slot = 0
	player.ammo_dish = "dish_pizza"
	var switched: Array = []
	var watch := func(id: String, _staff: bool) -> void: switched.append(id)
	player.dish_auto_equipped.connect(watch)
	var picked: String = player._auto_reload(true)
	player.dish_auto_equipped.disconnect(watch)
	_check(picked == "dish_corn_tortilla" and player.ammo_dish == "dish_corn_tortilla",
			"打空后自动换到另一格还有货的远程菜（%s）" % picked)
	_check(switched.has("dish_corn_tortilla"), "换菜时广播 dish_auto_equipped")

	# 12c) 槽是空的但背包里有货：自动装进当前格，不用回 Tab
	player.ammo_slots.assign(["", ""])
	player.ammo_slot = 0
	player.ammo_dish = ""
	var picked2: String = player._auto_reload(true)
	_check(picked2 == "dish_corn_tortilla" and player.ammo_slots[0] == "dish_corn_tortilla",
			"槽空时从背包自动装一道同类（%s）" % picked2)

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

	# ------------------------------------------------------------------ M2：双槽 / HUD / 剩下十道 / 食材路线
	# 17) 近身两槽：装两道菜，1 / 2 键切换（走背包的输入入口，不直接改字段）
	RunState.guards = []
	player.timed.clear()
	# 背包的输入入口在「坐车 / 转场交接」时会整体让路，自检里先确保这两道闸是开的
	scene.set("riding", false)
	scene.set("_entry_handoff_active", false)
	player.movement_locked = false
	await _pump(2)
	inventory.add_dish("dish_kebab", 1)
	inventory.add_dish("dish_curry_rice", 1)
	player.pan_slots.assign(["", ""])
	player.pan_slot = 0
	player.pan_dish = ""
	player.staff_mode = false
	backpack.call("_select_pan_dish", "dish_kebab")
	backpack.call("_select_pan_dish", "dish_curry_rice")
	_check(player.pan_slots[0] == "dish_kebab" and player.pan_slots[1] == "dish_curry_rice",
			"近身两道菜各占一格（%s）" % str(player.pan_slots))
	_check(player.pan_dish == "dish_curry_rice", "刚装的那道就是手上这道")
	backpack.set("wheel_latch", 0.0)
	backpack.call("handle", _key_event(KEY_1))
	_check(player.pan_dish == "dish_kebab", "按 1 切到 1 号槽的烤肉串")
	backpack.call("handle", _key_event(KEY_2))
	_check(player.pan_dish == "dish_curry_rice", "按 2 切到 2 号槽的咖喱饭")

	# 17b) 切过去之后左键真的是那道菜：咖喱饭 130%，而且只扫身前
	_clear_foes()
	var front2 = _spawn_foe(Vector3(0.0, 0.0, -2.6))
	var back2 = _spawn_foe(Vector3(0.0, 0.0, 2.6))
	await _pump(1)
	var hp_f2: float = float(front2.get("hp"))
	var hp_b2: float = float(back2.get("hp"))
	var curry_stock: int = inventory.dish_count("dish_curry_rice")
	player.attack_cooldown = 0.0
	await _press("basic_attack", 3)
	var curry_dealt := hp_f2 - float(front2.get("hp"))
	var curry_expected: float = float(player.basic_damage) * float(player.damage_multiplier) \
			* float(player.pan_heat.damage_scale()) * 1.30
	_check(inventory.dish_count("dish_curry_rice") == curry_stock - 1, "左键放掉一份咖喱饭")
	_check(absf(curry_dealt - curry_expected) <= 0.2, "2 号槽打的是咖喱饭（%.1f，应为 %.1f）" % [curry_dealt, curry_expected])
	_check(is_equal_approx(float(back2.get("hp")), hp_b2), "咖喱饭不扫背后")
	_clear_foes()

	# 17c) 空槽 + 背包里还有货：按下去自动装回来并照常出手，不用回 Tab
	backpack.call("_select_pan_dish", "dish_curry_rice")
	_check(player.pan_slots[1] == "" and player.pan_dish == "", "再点一次就把这一格卸下")
	var foe3 = _spawn_foe(Vector3(0.0, 0.0, -1.8))
	await _pump(1)
	var hp3: float = float(foe3.get("hp"))
	player.attack_cooldown = 0.0
	await _press("basic_attack", 3)
	_check(float(foe3.get("hp")) < hp3, "空槽但有货：左键自动装回来并打出伤害")
	_check(not player.pan_dish.is_empty(), "自动上膛之后手上确实有菜（%s）" % player.pan_dish)
	_clear_foes()

	# 17d) 一件料理都没有：左键退回挥锅（不是白按），并且会说一句「没料理」
	inventory.dishes.clear()
	player.pan_slots.assign(["", ""])
	player.pan_slot = 0
	player.pan_dish = ""
	player.ammo_slots.assign(["", ""])
	player.ammo_slot = 0
	player.ammo_dish = ""
	var foe4 = _spawn_foe(Vector3(0.0, 0.0, -1.8))
	await _pump(1)
	var hp4: float = float(foe4.get("hp"))
	var missing: Array[String] = []
	var spy := func(id: String) -> void: missing.append(id)
	player.attack_dish_missing.connect(spy)
	player.attack_cooldown = 0.0
	await _press("basic_attack", 3)
	player.attack_dish_missing.disconnect(spy)
	_check(missing.is_empty(), "空锅左键不再弹「锅上没料理」（静默挥锅）")
	_check(float(foe4.get("hp")) < hp4, "……但仍然挥锅，不是白按")
	_clear_foes()

	# 18) HUD 两行余量：锅一行、杖一行，手上那行带 ▶
	player.pan_slots.assign(["dish_kebab", ""])
	player.pan_slot = 0
	player.pan_dish = "dish_kebab"
	player.ammo_slots.assign(["ice_shot", "dish_pizza"])
	player.ammo_slot = 1
	player.ammo_dish = "dish_pizza"
	player.staff_mode = false
	await _pump(2)
	var pan_row := String(player._dish_label.text)
	var ammo_row := String(player._ammo_label.text)
	_check(pan_row.contains("烤肉串") and pan_row.contains("①") and pan_row.contains("②"),
			"HUD 第一行两个锅槽都在（%s）" % pan_row)
	_check(pan_row.begins_with("▶"), "手上拿锅时第一行带 ▶")
	_check(ammo_row.contains("披萨") and ammo_row.contains("冰沙弹"), "HUD 第二行两格弹药都在（%s）" % ammo_row)
	player.staff_mode = true
	await _pump(2)
	_check(String(player._ammo_label.text).begins_with("▶") and not String(player._dish_label.text).begins_with("▶"),
			"切到法杖后高亮换到第二行")
	player.staff_mode = false
	player.pan_dish = ""

	# 19) 剩下十道：防护四道 + 补给六道，一条条过
	# 19a) 煲仔饭：站定回血，走起来不回
	RunState.guards = []
	inventory.add_dish("dish_claypot_rice", 1)
	backpack.call("equip", "dish_claypot_rice")
	await _pump(2)
	_check(RunState.guards.has("dish_claypot_rice"), "煲仔饭装进防护位")
	player.health = 50.0
	await _pump(20)
	_check(player.health > 50.1, "站定就在回血（%.2f）" % player.health)
	player.health = 50.0
	Input.action_press("move_forward")
	await _pump(20)
	Input.action_release("move_forward")
	_check(player.health < 50.1, "走起来就不回血（%.2f）" % player.health)

	# 19b) 蛋炒饭：立刻回 20%，5 秒内锅升温更快
	RunState.guards = []
	await _pump(2)
	player.timed.clear()
	inventory.add_dish("dish_egg_fried_rice", 1)
	player.health = 60.0
	backpack.call("use_food", "dish_egg_fried_rice")
	await _pump(1)
	_check(player.health >= 79.9, "蛋炒饭立刻回 20%%（%.0f）" % player.health)
	_check(player.pan_heat.heat_gain_mult > 1.15, "蛋炒饭把火催旺（×%.2f）" % player.pan_heat.heat_gain_mult)
	player.pan_heat.value = 50.0
	player.pan_heat.stir(0)
	_check(absf(player.pan_heat.value - 62.0) <= 0.2, "挥一锅从 50 升到 62（不是 60，实为 %.1f）" % player.pan_heat.value)
	player.timed["dish_egg_fried_rice_heat"] = 0.04
	await _pump(4)
	_check(is_equal_approx(player.pan_heat.heat_gain_mult, 1.0), "5 秒后锅温系数回到 1.0")

	# 19c) 冷面：压住锅温，同时快 10%
	player.timed.clear()
	inventory.add_dish("dish_cold_noodle", 1)
	backpack.call("use_food", "dish_cold_noodle")
	await _pump(1)
	_check(player.pan_heat.heat_gain_mult < 0.6, "冷面把火压住（×%.2f）" % player.pan_heat.heat_gain_mult)
	_check(player.move_speed > 6.7, "冷面同时快 10%%（%.2f）" % player.move_speed)

	# 19d) 果酱面包：锅散得更快（实测，不只看系数）
	player.timed.clear()
	await _pump(1)
	player.pan_heat.value = 80.0
	await _pump(12)
	var plain_drop: float = 80.0 - float(player.pan_heat.value)
	inventory.add_dish("dish_jam_bread", 1)
	backpack.call("use_food", "dish_jam_bread")
	await _pump(1)
	player.pan_heat.value = 80.0
	await _pump(12)
	var fast_drop: float = 80.0 - float(player.pan_heat.value)
	_check(player.pan_heat.cooling_mult > 1.4, "果酱面包让锅散得更快（×%.1f）" % player.pan_heat.cooling_mult)
	_check(fast_drop > plain_drop * 1.3, "实测散热 %.1f → %.1f" % [plain_drop, fast_drop])

	# 19e) 罗宋汤：立刻回 22%，10 秒 8% 减伤（挨打真的少掉血）
	player.timed.clear()
	player.health = 50.0
	inventory.add_dish("dish_borscht", 1)
	backpack.call("use_food", "dish_borscht")
	await _pump(2)
	_check(player.health >= 71.5, "罗宋汤立刻回 22%%（%.0f）" % player.health)
	_check(player.damage_reduction > 0.07, "罗宋汤给 8%% 减伤（%.2f）" % player.damage_reduction)
	player.invulnerable_time = 0.0
	var hp_before_hit: float = player.health
	player.take_damage(10.0)
	_check(absf((hp_before_hit - player.health) - 9.2) <= 0.2, "挨 10 点只掉 %.1f" % (hp_before_hit - player.health))
	player.health = player.max_health

	# 19f) 八宝饭：回 30%，12 秒伤害与减伤各 +10%，30 秒内吃不下第二份
	player.timed.clear()
	player.invulnerable_time = 0.0
	inventory.add_dish("dish_eight_treasure", 2)
	player.health = 40.0
	backpack.call("use_food", "dish_eight_treasure")
	await _pump(2)
	_check(player.health >= 69.5, "八宝饭回 30%%（%.0f）" % player.health)
	_check(player.damage_multiplier > 1.09, "同时伤害 +10%%（%.2f）" % player.damage_multiplier)
	_check(player.damage_reduction >= 0.09, "同时减伤 +10%%（%.2f）" % player.damage_reduction)
	var locked_stock: int = inventory.dish_count("dish_eight_treasure")
	backpack.call("use_food", "dish_eight_treasure")
	await _pump(1)
	_check(inventory.dish_count("dish_eight_treasure") == locked_stock, "30 秒内第二份吃不下，也不扣料")

	# 19g) 番茄炒蛋：8 秒持续回血
	player.timed.clear()
	inventory.add_dish("dish_tomato_egg", 1)
	backpack.call("use_food", "dish_tomato_egg")
	await _pump(2)
	_check(player.buff_left("dish_tomato_egg") > 7.0, "番茄炒蛋挂上 8 秒回血")
	player.health = 50.0
	await _pump(20)
	_check(player.health > 50.3, "8 秒里一直在回（%.2f）" % player.health)

	# 19h) 玉米浓汤：防护位里的每秒回血真的在回
	player.timed.clear()
	RunState.guards = []
	await _pump(2)
	inventory.add_dish("dish_corn_soup", 1)
	backpack.call("equip", "dish_corn_soup")
	await _pump(2)
	_check(player.health_regeneration > 0.25, "玉米浓汤给每秒回血（%.2f）" % player.health_regeneration)
	player.health = 50.0
	await _pump(30)
	_check(player.health > 50.1, "站着也在慢慢回（%.2f）" % player.health)

	# 19i) 汉堡：上限更高、略慢
	RunState.guards = []
	await _pump(2)
	inventory.add_dish("dish_burger", 1)
	backpack.call("equip", "dish_burger")
	await _pump(2)
	_check(player.move_speed > 5.8 and player.move_speed < 5.95, "汉堡让脚步慢 5%%（%.2f）" % player.move_speed)
	_check(player.max_health >= 109.5, "汉堡把上限抬到 110（%.0f）" % player.max_health)
	RunState.guards = []
	await _pump(2)

	# 20) 食材按路线铺开：十二样各一处，分散在四个站点以上
	var volcano_ids := FoodData.volcano_ingredient_ids()
	var seen := {}
	var buckets := {}
	for node in scene.find_children("Ingredient_*", "Area3D", true, false):
		if not (node is CaveIngredient):
			continue
		var item := node as CaveIngredient
		if not volcano_ids.has(item.ingredient_id):
			continue
		seen[item.ingredient_id] = int(seen.get(item.ingredient_id, 0)) + 1
		var at := item.global_position
		buckets["%d_%d" % [roundi(at.x / 12.0), roundi(at.z / 12.0)]] = true
	_check(seen.size() == 12, "十二样火山食材都在场景里（%d）" % seen.size())
	# 面包 / 奶酪各允许两处：仓库冷藏箱 + 厨房灶边。
	# 理由：披萨（面包 + 奶酪）是远程弹药，必须能在「有灶的地方」做出来，
	# 否则玩家要跑到仓库台地 B 拿料、再折回厨房的灶，远程路线实际走不通。
	# 番茄 / 蛋 / 玉米也各两处，都是「第一站给一对能开锅的料」：
	#   营地灶边番茄 + 蛋（第一次教学就做番茄炒蛋）；
	#   低区余温玉米（拿完 80 秒会再长）+ 运输站货斗玉米。
	var double_ok := {"bread": 2, "cheese": 2, "tomato": 2, "egg": 2, "corn": 2}
	var duplicated: Array[String] = []
	for id in seen:
		var want := int(double_ok.get(String(id), 1))
		if int(seen[id]) != want:
			duplicated.append("%s×%d（应为 %d）" % [String(id), int(seen[id]), want])
	_check(duplicated.is_empty(), "食材摆放处数正确（%s）" % ", ".join(duplicated))
	_check(buckets.size() >= 4, "分散在四个站点以上（%d 处）" % buckets.size())

	# 21) M4：敌人 / Boss 联动——硬直窗口、减速窗口、tag 化的过载增伤、灼烧状态图标
	var BossScript := load("res://scripts/chapter2/ch02_boss.gd")
	var boss = null
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and bool(node.get("is_boss")) and node.get_script() == BossScript:
			boss = node
			break
	_check(boss != null, "场景里有千席宴炉")
	if boss != null:
		player.timed.erase("dish_lava_candy")
		boss.set("state", BossScript.State.IDLE)
		await _pump(1)
		_check(is_equal_approx(float(boss.call("damage_window_mult")), 1.0), "炉子平时不增伤")
		boss.set("state", BossScript.State.STAGGER)
		await _pump(1)
		_check(is_equal_approx(float(boss.call("damage_window_mult")), 2.0), "炉子硬直时这一下 ×2")
		boss.set("state", BossScript.State.OVERLOAD)
		await _pump(1)
		_check(is_equal_approx(float(boss.call("damage_window_mult")), 1.0), "过载但没带菜时不增伤")
		player.timed["dish_lava_candy"] = 5.0
		await _pump(1)
		_check(is_equal_approx(float(boss.call("damage_window_mult")), 1.5), "过载 + 熔岩硬糖 ×1.5")
		_check(player.has_active_tag("overload_bonus"), "玩家能按 tag 报出 overload_bonus")
		_check(FoodData.has_tag("dish_lava_candy", "overload_bonus"), "熔岩硬糖挂着 overload_bonus tag")
		_check(not FoodData.has_tag("dish_kebab", "overload_bonus"), "没挂 tag 的菜不会被误判")
		boss.set("state", BossScript.State.IDLE)
		player.timed.erase("dish_lava_candy")
		var boss_hp: float = float(boss.get("hp"))
		boss.call("apply_burn", 12.0, 1.6)
		_check(bool(boss.call("is_burning")), "炉子能被挂上灼烧")
		await _pump(45)
		var boss_mid: float = float(boss.get("hp"))
		_check(boss_mid < boss_hp - 2.0, "炉子在 0.75 秒里被烧掉 %.1f 点" % (boss_hp - boss_mid))
		boss.set("hp", float(boss.get("max_hp")))

	# 杂兵：减速窗口 ×1.2 + 头顶状态图标（compact，不挂血条）
	var slowed = _spawn_foe(Vector3(2.0, 0.0, 0.0))
	slowed.set("move_speed", 0.0)
	slowed.set("_base_speed", 0.0)
	await _pump(1)
	_check(is_equal_approx(float(slowed.call("damage_window_mult")), 1.0), "杂兵没减速时不吃窗口倍率")
	slowed.call("apply_slow", 0.3, 2.0)
	await _pump(1)
	_check(is_equal_approx(float(slowed.call("damage_window_mult")), 1.2), "减速中的杂兵 ×1.2")
	var feedback = slowed.get("_feedback")
	_check(feedback != null and String(feedback.get("_status_kind")) == "sticky", "头顶亮出减速图标")
	var slow_hp: float = float(slowed.get("hp"))
	slowed.call("take_damage", 10.0)
	_check(absf((slow_hp - float(slowed.get("hp"))) - 12.0) <= 0.2,
			"减速时这一下打 12 点（10 ×1.2）")
	if feedback != null:
		slowed.call("apply_burn", 3.0, 2.0)
		await _pump(2)
		_check(String(feedback.get("_status_kind")) == "burn", "灼烧时头顶换成火苗图标")

	# 第一章那套敌人同一档（仓库搬运机、第三章都走它）
	var ch1 = load("res://scripts/enemy.gd").new()
	_check(is_equal_approx(float(ch1.call("damage_window_mult")), 1.0), "第一章敌人平时不增伤")
	ch1.set("slow_time", 2.0)
	_check(is_equal_approx(float(ch1.call("damage_window_mult")), 1.2), "第一章敌人被减速也 ×1.2")
	ch1.set("is_boss", true)
	_check(is_equal_approx(float(ch1.call("damage_window_mult")), 1.0), "第一章 Boss 不吃杂兵的减速倍率")
	ch1.free()
	_clear_foes()

	# 18) 剧情期间不许出手：对白是「左键翻页」，而轮询式输入拦不住 set_input_as_handled()，
	#     以前每点一下翻页都会顺带挥一次锅、白扣一份菜。
	inventory.add_dish("dish_kebab", 3)
	player.pan_slots[0] = "dish_kebab"
	player.pan_slot = 0
	player.pan_dish = "dish_kebab"
	player.staff_mode = false
	var dlg = load("res://scripts/chapter2/ch02_dialogue.gd").new()
	scene.add_child(dlg)
	await _pump(1)
	dlg.call("play", [{"who": "", "text": "测试用对白，只看左键扣不扣菜。"}])
	await _pump(2)
	_check(bool(dlg.call("is_playing")), "对白已经开播（下面两条的前提）")
	var talk_before: int = inventory.dish_count("dish_kebab")
	await _press("basic_attack", 4)
	_check(inventory.dish_count("dish_kebab") == talk_before,
			"对白期间左键不扣菜（%d → %d）" % [talk_before, inventory.dish_count("dish_kebab")])
	dlg.call("stop")
	dlg.queue_free()
	await _pump(2)
	await _press("basic_attack", 4)
	_check(inventory.dish_count("dish_kebab") == talk_before - 1, "对白结束后左键照常出手，扣掉一份")
	player.pan_dish = ""
	player.pan_slots[0] = ""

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


func _key_event(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event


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

extends Node
## 第二章料理线自检：
##   灶台落位 / 能源分支冷热 / 食材点幂等 / 扣料出菜 / 表针两格糊 / 背包食用生效 / 界面开关
## 运行：Godot --headless --path . res://tools/check_ch02_cook.tscn

const FEATS := preload("res://scripts/chapter2/cooking_feats.gd")
const PROJECTILE := preload("res://scripts/projectile.gd")

var scene: Node
var failures: Array[String] = []
var frames := 0
var done := false


func _ready() -> void:
	var state := get_node_or_null("/root/Ch02State")
	if state != null:
		state.call("reset")
	var packed: PackedScene = load("res://scenes/chapter2/volcano_cave.tscn")
	if packed == null:
		_fail("场景加载失败")
		_finish()
		return
	scene = packed.instantiate()
	add_child(scene)


func _process(_delta: float) -> void:
	if done:
		return
	frames += 1
	if frames < 30:
		return
	done = true
	# 和 check_ch02_warehouse 一样：_run 一旦有 await，不等它就会提前 quit
	await _run()
	_finish()


func _run() -> void:
	var state := get_node_or_null("/root/Ch02State")
	# 台地脚本与位置是交叉的：terrace_b 那间才是摆灶台的小厨房
	var hub = scene.get("workshop_hub")
	var kitchen = scene.get("terrace_b")
	var player = scene.get("player")
	var inventory := RunState.cooking_inventory
	_check(state != null and hub != null and kitchen != null and player != null,
			"场景、营地、小厨房、玩家都已就位")
	if hub == null or kitchen == null or player == null:
		return

	# 1) 两台灶：营地里那台负责教学，小厨房那台才是真用的
	var hub_station := hub.get("_hub_station") as CookingStation
	var kitchen_station := kitchen.get("_cooking_station") as CookingStation
	_check(hub_station != null, "营地厨台已生成")
	_check(kitchen_station != null, "小厨房料理台已生成")
	if kitchen_station != null:
		_check(kitchen_station.interact_range >= 3.0, "小厨房料理台伸手够得到")

	# 2) 能源分支：接灶是热灶，接锅只剩冷灶，但两边都能备餐
	player.movement_locked = false
	if kitchen_station != null:
		state.call("set_flag", "volc_workshop_supply_ready", true)
		kitchen.call("_apply_state")
		_check(kitchen_station.heat_on, "能源接给灶台时料理台是热的")
		_check(not kitchen_station.get_prompt().contains("冷灶"), "热灶的提示不写冷灶")
		state.call("set_flag", "volc_workshop_supply_ready", false)
		kitchen.call("_apply_state")
		_check(not kitchen_station.heat_on, "能源接给奶蛙的锅时料理台变冷")
		_check(not kitchen_station.get_prompt().is_empty(), "冷灶仍然能备餐，不锁内容")
		state.call("set_flag", "volc_workshop_supply_ready", true)
		kitchen.call("_apply_state")

	# 3) 食材点幂等：拿过一次就写旗标，不会再刷
	#    营地的教学灶边现在是番茄和蛋（第一章的巧克力/奶油/黄油/糖已按 §9.5 移出本章）
	var hub_ingredient: CaveIngredient = null
	for node in hub.find_children("*", "Area3D", true, false):
		if node is CaveIngredient and (node as CaveIngredient).ingredient_id == "tomato":
			hub_ingredient = node
			break
	_check(hub_ingredient != null, "营地里那只番茄在场景里")
	if hub_ingredient != null:
		var before := inventory.ingredient_count("tomato")
		var damage_before: float = player.basic_damage
		hub_ingredient.call("interact", player)
		_check(inventory.ingredient_count("tomato") == before + 1, "拾取食材进料理背包")
		_check(is_equal_approx(player.basic_damage, damage_before), "拾取食材不再加攻击力")
		_check(state.call("has", "ch02.ing_hub_tomato"), "拾取食材会写持久化旗标")

	# 4) 合成：扣两份料、出两份（近身/补给类一批 2 份）、写进手记
	inventory.add_ingredient("chocolate", 4)
	inventory.add_ingredient("sugar", 4)
	var cooking := CookingSystem.new()
	add_child(cooking)
	cooking.setup(inventory)
	var candy_before := inventory.dish_count("dish_lava_candy")
	var result := cooking.craft("chocolate", "sugar", 0)
	_check(bool(result.get("ok", false)), "巧克力 + 糖能做成熔岩硬糖")
	_check(inventory.dish_count("dish_lava_candy") == candy_before + 2, "正常出锅给两份")
	_check(RunState.cooking_journal.has("lava_candy"), "做过的菜写进料理手记")

	# 5) 表针：再等半格多一份，第二格糊掉
	var extra_before := inventory.dish_count("dish_lava_candy")
	cooking.craft("chocolate", "sugar", 1)
	_check(inventory.dish_count("dish_lava_candy") == extra_before + 3, "再等半格多出一份（2 → 3）")
	var burnt_before := inventory.ingredient_count(FoodData.BURNT)
	var burnt := cooking.craft("chocolate", "sugar", 2)
	_check(not bool(burnt.get("ok", false)) and String(burnt.get("reason", "")) == CookingSystem.FAIL_BURNT,
			"再烧第二格糊锅")
	_check(inventory.ingredient_count(FoodData.BURNT) == burnt_before + 1, "糊锅留下糊掉的东西")

	# 6) 糊掉的东西还能救：糊 + 巧克力 = 一道黑暗料理
	var dark := cooking.craft(FoodData.BURNT, "chocolate", 0)
	_check(bool(dark.get("ok", false)), "糊掉的东西能配出一份黑暗料理")

	# 7) 背包食用：timed 真的写进去，数值真的变
	#    这里不直接调 _tick_kitchen —— 上面那个假绿就是这么来的，
	#    现在只推物理帧，让玩家自己的 _physics_process 去跑（真实入口）。
	inventory.add_dish("dish_lava_candy", 1)
	var backpack = scene.get("travel_backpack")
	_check(backpack != null, "第二章背包已挂上")
	if backpack != null:
		backpack.call("use_food", "dish_lava_candy")
		var timed: Dictionary = player.timed
		_check(timed.has("dish_lava_candy"), "吃下硬糖后记进 timed")
		await _pump(3)
		_check(player.damage_multiplier > 1.01, "吃下硬糖后伤害倍率真的提高（%.2f）" % player.damage_multiplier)
		player.timed.clear()
		await _pump(2)
		_check(player.damage_multiplier <= 1.01, "硬糖到时后伤害倍率掉回原值（%.2f）" % player.damage_multiplier)

	# 7b) 断链回归锁：章二一进场景就是战斗模式，空锅左键不白送一发三十点伤害的弹体
	player.movement_locked = false
	_check(player.travel_combat, "章二进场景即战斗模式，料理 tick 在实机里跑")
	player.pan_dish = ""
	player.pan_slots.assign(["", ""])
	player.attack_cooldown = 0.0
	var shots_before := _projectiles()
	Input.action_press("basic_attack")
	await _pump(4)
	Input.action_release("basic_attack")
	await _pump(1)
	_check(_projectiles() == shots_before, "空锅左键不再白送弹体")

	# 7c) 装了一道还没接进战斗的菜：明确提示，不静默吞掉这一下
	var missing: Array[String] = []
	var catch_missing := func(id: String) -> void: missing.append(id)
	player.attack_dish_missing.connect(catch_missing)
	player.pan_dish = "dish_not_in_battle_yet"
	player.attack_cooldown = 0.0
	var bad_before := _projectiles()
	Input.action_press("basic_attack")
	await _pump(4)
	Input.action_release("basic_attack")
	await _pump(1)
	player.attack_dish_missing.disconnect(catch_missing)
	_check(missing.has("dish_not_in_battle_yet"), "装了没接战斗的菜，左键会明确提示")
	_check(_projectiles() == bad_before, "……也不会退化成免费弹体")
	player.pan_dish = ""

	# 7d) 双持之后滚轮不再切武器：章二滚轮只吞掉，不改 staff_mode
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	var riding_before = scene.get("riding")
	scene.set("riding", false)
	player.movement_locked = false
	player.staff_mode = false
	backpack.set("wheel_latch", 0.0)
	backpack.call("handle", wheel)
	_check(not player.staff_mode, "章二滚轮向上不再切到法杖")
	backpack.set("wheel_latch", 0.0)
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	backpack.call("handle", wheel)
	_check(not player.staff_mode, "滚轮向下也不会切走")
	scene.set("riding", riding_before)

	# 8) 界面：打开 / 关闭不残留，冷灶时不让再烧
	var ui := CookingUI.new()
	ui.layer = 40
	add_child(ui)
	ui.setup(inventory, cooking)
	ui.set_station("备用小灶")
	ui.set_heat(false)
	ui.open()
	_check(ui.is_open(), "料理界面能打开")
	# 上面三口锅已经把巧克力用光了（营地那颗番茄不再补巧克力），
	# 冷灶这一节要验的是「没火也能出锅」，先把两样料补回去。
	inventory.add_ingredient("chocolate", 2)
	inventory.add_ingredient("sugar", 2)
	ui.call("_select_ingredient", "chocolate")
	ui.call("_select_ingredient", "sugar")
	ui.call("refresh")
	var wait_button: Button = ui.get("_wait")
	var serve_button: Button = ui.get("_serve")
	_check(wait_button != null and wait_button.disabled, "冷灶时「再烧半格」是灰的")
	_check(serve_button != null and not serve_button.disabled, "冷灶照样能出锅")

	# 三页一圈：锅边 → 配方一览 → 料理手记
	var cook_page: Control = ui.get("_cook_page")
	var recipe_page: Control = ui.get("_recipe_page")
	var journal_page: Control = ui.get("_journal_page")
	_check(journal_page != null, "料理手记页已生成")
	if journal_page != null:
		ui.call("_toggle_page")
		_check(recipe_page.visible and not cook_page.visible, "翻一页到配方一览")
		ui.call("_toggle_page")
		_check(journal_page.visible and not recipe_page.visible, "再翻一页到料理手记")
		var labels: Array[String] = []
		for node in journal_page.find_children("*", "Label", true, false):
			labels.append((node as Label).text)
		var joined := "\n".join(labels)
		_check(joined.contains("熔岩硬糖"), "手记页记下做过的熔岩硬糖")
		_check(joined.contains("记下来"), "手记页给了已记 / 未记的进度")
		ui.call("_toggle_page")
		_check(cook_page.visible and not journal_page.visible, "第三页翻回锅边")

	# 8b) 见闻钩子：第一次只记一次，六道齐了再记一笔
	var burnt_feat := FEATS.note("burnt_first")
	_check(not burnt_feat.is_empty(), "第一次烧糊会记一条见闻")
	_check(not FEATS.note("first_dish").is_empty(), "第一次开锅会记一条见闻")
	_check(FEATS.note("burnt_first").is_empty(), "同一条见闻只记一次")
	_check(not FEATS.note("cold_cook").is_empty(), "冷灶备餐会记一条见闻")
	for entry in FoodData.RECIPES:
		RunState.record_cooked_recipe(String((entry as Dictionary).get("id", "")))
	var all_feat := FEATS.check_all()
	_check(all_feat.contains("四道火山攻击料理"), "四道攻击料理齐了会记一条见闻")
	_check(FEATS.earned().size() == FEATS.ORDER.size(), "见闻都点亮了")
	if journal_page != null:
		ui.call("_toggle_page")
		ui.call("_toggle_page")
		var feat_labels: Array[String] = []
		for node in journal_page.find_children("*", "Label", true, false):
			feat_labels.append((node as Label).text)
		var feat_joined := "\n".join(feat_labels)
		_check(feat_joined.contains("见闻"), "手记页有见闻区")
		_check(feat_joined.contains("把锅烧糊"), "见闻区写进了那条记录")
	ui.close()
	_check(not ui.is_open(), "料理界面能关上")
	ui.queue_free()

	# 9) 任务卡支线：做出一道火山菜后不再提示去备餐
	#    （原先喂的是一道第一章甜点，那些料已按 §9.5 移出本章，支线判定改成火山菜）
	state.call("set_flag", "ch02.area_kitchen", true)
	inventory.add_dish("dish_corn_tortilla", 1)
	var objective: Script = load("res://scripts/chapter2/ch02_objective.gd")
	var side: Dictionary = objective.side()
	_check(side.is_empty(), "做出一道火山菜后料理支线自动收起")

	# 10) 洞内会长回来的采集点：拿走不写旗标，冷却期间不给提示，也不消失
	#     （低区现在只留一处「余温玉米」，不再是两处第一章食材）
	var low_zone = scene.get("low_zone")
	_check(low_zone != null, "低区已生成")
	if low_zone != null:
		var respawns: Array[CaveIngredient] = []
		for node in low_zone.find_children("Ingredient_*", "Area3D", true, false):
			if node is CaveIngredient and (node as CaveIngredient).respawn_seconds > 0.0:
				respawns.append(node)
		_check(respawns.size() >= 1, "低区有会长回来的采集点（%d）" % respawns.size())
		if not respawns.is_empty():
			var spot := respawns[0]
			_check(spot.respawn_seconds > 0.0, "采集点带冷却时间")
			_check(spot.flag_key.is_empty(), "采集点不写旗标，所以会重新长出来")
			var id := spot.ingredient_id
			var before := inventory.ingredient_count(id)
			spot.call("interact", player)
			_check(inventory.ingredient_count(id) == before + 1, "采集点照样进背包")
			_check(not spot.is_queued_for_deletion(), "采集点拿走不消失，等冷却")
			_check(not spot.visible, "采集点冷却期间藏起来")
			_check(spot.get_prompt().is_empty(), "冷却期间不提示可拾取")
			before = inventory.ingredient_count(id)
			spot.call("interact", player)
			_check(inventory.ingredient_count(id) == before, "冷却期间重复按 F 拿不到东西")

	# 12) 帐篷那锅汤：盛一碗当第一道教学菜，只发一次，手记排第一行
	var tent = scene.find_child("Ch02Tent", true, false)
	_check(tent != null, "帐篷已生成（那锅汤在这儿）")
	if tent != null:
		state.call("set_flag", "ch02.soup_bowl", false)
		var soup_before := inventory.dish_count(FoodData.TENT_SOUP)
		tent.call("_grant_tent_soup")
		_check(inventory.dish_count(FoodData.TENT_SOUP) == soup_before + 1, "汤做完会盛一碗带走")
		tent.call("_grant_tent_soup")
		_check(inventory.dish_count(FoodData.TENT_SOUP) == soup_before + 1, "同一锅汤只盛一次")
		_check(RunState.cooking_journal.has("tent_soup"), "汤记进了料理手记")
		var soup_heal_before: float = player.health
		player.health = maxf(0.0, soup_heal_before - 20.0)
		player.timed[FoodData.TENT_SOUP] = 8.0
		await _pump(6)
		_check(player.health > soup_heal_before - 20.0, "汤喝下去真的在回血")
		player.timed.erase(FoodData.TENT_SOUP)
		# 另起一个界面实例看手记：前面那个已经释放了
		var soup_ui: CanvasLayer = load("res://scripts/chapter2/cooking_ui.gd").new()
		soup_ui.layer = 20
		add_child(soup_ui)
		soup_ui.call("setup", inventory, cooking)
		soup_ui.call("open")
		soup_ui.call("_toggle_page")
		soup_ui.call("_toggle_page")
		var soup_page: Control = soup_ui.get("_journal_page")
		var soup_labels: Array[String] = []
		for node in soup_page.find_children("*", "Label", true, false):
			soup_labels.append((node as Label).text)
		_check("\n".join(soup_labels).contains("帐篷那锅汤"), "手记第一行是那锅汤")
		soup_ui.call("close")
		soup_ui.queue_free()
	# 11) Boss 联动：硬糖趁过载窗口更狠，乳酱糊住喷射
	var blocks = hub.get("_blocks")
	var boss = blocks.get("_boss") if blocks != null else null
	_check(boss != null, "千席宴炉已生成（料理要能对上 Boss）")
	if boss != null:
		var hp_before: float = boss.get("hp")
		boss.call("take_damage", 10.0)
		var plain := hp_before - float(boss.get("hp"))
		_check(is_equal_approx(plain, 10.0), "没有硬糖时，过载窗口挨 10 点伤害")
		boss.set("state", 5)  # State.OVERLOAD
		player.timed["dish_lava_candy"] = 8.0
		hp_before = boss.get("hp")
		boss.call("take_damage", 10.0)
		var boosted := hp_before - float(boss.get("hp"))
		_check(boosted > plain + 0.5, "兜里揣着硬糖，过载窗口打得进去（%.0f → %.0f）" % [plain, boosted])
		player.timed.erase("dish_lava_candy")
		boss.set("state", 0)  # 回到 IDLE

		for old in get_tree().get_nodes_in_group("boss_projectiles"):
			old.free()  # 立刻销毁：queue_free 要等帧末，会读到上一批的伤害
		boss.call("_spit_fan")
		var plain_shot := 0.0
		for node in get_tree().get_nodes_in_group("boss_projectiles"):
			plain_shot = float(node.get("damage"))
			break
		for old in get_tree().get_nodes_in_group("boss_projectiles"):
			old.free()
		player.timed["dish_smooth_sauce"] = 8.0
		boss.call("_spit_fan")
		var greased_shot := 0.0
		for node in get_tree().get_nodes_in_group("boss_projectiles"):
			greased_shot = float(node.get("damage"))
			break
		_check(plain_shot > 0.0 and greased_shot < plain_shot - 0.5,
				"吃了乳酱，Boss 喷出来的焦块变钝（%.1f → %.1f）" % [plain_shot, greased_shot])
		player.timed.erase("dish_smooth_sauce")

	# 13) 糖浆 + 冰：踩在糖浆上的敌人被一起封进琥珀，下一击 ×1.5
	#     这是糖浆唯一的对敌价值，之前只有「自己变成可踩的板」。
	var syrup = load("res://scripts/cooking_syrup.gd").new()
	scene.add_child(syrup)
	syrup.global_position = player.global_position + Vector3(0.0, 0.02, 0.0)
	var foe = load("res://scripts/chapter2/ch02_enemy.gd").new()
	scene.add_child(foe)
	foe.global_position = syrup.global_position
	_check(not bool(foe.call("amber_active")), "糖浆还是液体时，敌人没被封住")
	syrup.call("receive_ice_hit", syrup.global_position)
	_check(bool(foe.call("amber_active")), "冰打在糖浆上，踩在上面的敌人被琥珀封住")
	var amber_hp: float = foe.get("hp")
	foe.call("take_damage", 10.0)
	var amber_hit := amber_hp - float(foe.get("hp"))
	# 琥珀封住时同时挂减速，但 ch02_enemy.take_damage 在琥珀状态下把减速窗口按 1.0 算：
	# 「封住再敲」就是 ×1.5，不叠 ×1.2（否则 1.8 倍，玩家读不出这条规则）。
	# 所以这里断的是 1.5，减速窗口只在非琥珀的普通命中里生效。
	_check(is_equal_approx(amber_hit, 15.0),
			"琥珀碎裂那一击是 ×1.5，不与减速窗口叠加（实际 %.1f）" % amber_hit)
	_check(is_equal_approx(float(foe.call("damage_window_mult")), 1.2),
			"琥珀确实挂了减速，但破壳这一下不吃它（窗口 ×%.2f）" % float(foe.call("damage_window_mult")))
	_check(not bool(foe.call("amber_active")), "敲过就碎了，不能连着吃")
	# 章二这类杂兵走 ch02_enemy.gd；仓库搬运机和第三章杂兵走 scenes/enemy.tscn，
	# 两条脚本都要有琥珀，这里把另一条也验一遍，免得只修了其中一半。
	var shared = load("res://scenes/enemy.tscn").instantiate()
	scene.add_child(shared)
	shared.call("setup", player, 60.0, 3.0, "cargo_loader")
	shared.global_position = syrup.global_position
	shared.call("apply_amber", 3.5, 0.6)
	_check(bool(shared.call("amber_active")), "enemy.tscn 那套敌人同样吃琥珀")
	var shared_hp: float = shared.get("health")
	shared.call("take_damage", 10.0)
	var shared_hit := shared_hp - float(shared.get("health"))
	_check(is_equal_approx(shared_hit, 15.0), "两套敌人的琥珀增伤一致（%.1f）" % shared_hit)
	shared.queue_free()
	foe.queue_free()
	syrup.queue_free()

	# 14) 炉压取火口：过载那 7.5 秒里能把炉压借出来热锅、多出一份料理；
	#     代价是这段时间人站在炉边、不在侧阀旁边 —— 窗口一收口就不能再借。
	var tap = scene.find_child("OverloadTap", true, false)
	_check(tap != null, "千席宴炉侧面接了炉压取火口")

	# 14b) 宴炉进场的西侧要有最后一台备餐灶：
	#      厨房到这儿要爬两层、八十多米，Boss 战前得能就地补餐、改槽位。
	var prep = scene.find_child("ArenaPrepStation", true, false)
	_check(prep != null, "宴炉进场的西侧摆了备餐灶")
	if prep != null:
		_check(prep is CookingStation, "备餐灶是能打开料理台的那一种")
		_check(bool(prep.get("build_prop")), "备餐灶自己带灶体，不是一块空地")
		var prep_at: Vector3 = (prep as Node3D).global_position
		var boss_node = scene.find_child("ThousandBanquet", true, false)
		if boss_node != null:
			var gap := Vector2(prep_at.x, prep_at.z).distance_to(
					Vector2((boss_node as Node3D).global_position.x, (boss_node as Node3D).global_position.z))
			_check(gap > 6.0, "备餐灶离炉体够远，不会站在火口上做菜（%.1f 米）" % gap)
	if tap != null and boss != null:
		player.pan_dish = "dish_lava_candy"
		player.pan_heat.value = 10.0
		boss.set("state", 0)  # IDLE
		await get_tree().process_frame
		_check(not tap.call("get_prompt").contains("借炉压"), "炉子没憋气时取火口不给借火")

		boss.set("state", 5)  # State.OVERLOAD
		await get_tree().process_frame
		_check(int(tap.get("uses_left")) == 1, "进入过载，取火口的机会回到 1 次")
		_check(tap.call("get_prompt").contains("借炉压"), "过载期间提示可以借炉压")

		var borrowed_before := inventory.dish_count("dish_lava_candy")
		tap.call("interact", player)
		_check(inventory.dish_count("dish_lava_candy") == borrowed_before + 1, "借一次炉压多出一份料理")
		_check(player.pan_heat.value > 10.0, "借火的同时锅真的热了（%.0f）" % player.pan_heat.value)
		_check(int(tap.get("uses_left")) == 0, "同一轮过载只能借一次")
		tap.call("interact", player)
		_check(inventory.dish_count("dish_lava_candy") == borrowed_before + 1, "再按一次拿不到第二份")

		# 锅本来就烫的时候再灌炉压会直接糊 —— 那不是奖励，是坑
		tap.call("reset_window")
		player.pan_heat.value = 95.0
		var hot_before := inventory.dish_count("dish_lava_candy")
		tap.call("interact", player)
		_check(inventory.dish_count("dish_lava_candy") == hot_before, "锅太烫时不让借，免得把锅烧穿")
		player.pan_heat.value = 10.0

		boss.set("state", 6)  # STAGGER：关阀把它打断了
		await get_tree().process_frame
		_check(not tap.call("get_prompt").contains("借炉压"), "关阀打断后窗口关闭，取火口熄灭")
		boss.set("state", 0)  # 回到 IDLE
		player.pan_dish = ""


## 只推物理帧：让 _tick_kitchen 走玩家自己的 _physics_process，而不是测试手动调
func _pump(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


## 场上还剩几发弹体（右键若是白送的，这里就会多出来）
func _projectiles() -> int:
	var count := 0
	for node in get_tree().root.find_children("*", "Area3D", true, false):
		if node.get_script() == PROJECTILE:
			count += 1
	return count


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
		print("[check_ch02_cook] PASS 全部通过")
		get_tree().quit(0)
	else:
		print("[check_ch02_cook] FAIL %d 项：" % failures.size())
		for item in failures:
			print("  - ", item)
		get_tree().quit(1)

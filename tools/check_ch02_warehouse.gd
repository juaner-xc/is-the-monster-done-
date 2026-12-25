extends Node
## 第二章旧退货仓（AbandonedReturnWarehouse）无头自检。
## 运行：Godot --headless --path . res://tools/check_ch02_warehouse.tscn
##
## 只验证「建得起来 / 旗标写对了 / 机制真能触发」，不验证画面与听感。
## 覆盖范围：冰桥三段、三处冰靶、面团跳台、货运升降台、残页与 W-C073 记录、料理补给。

const WAREHOUSE_NAME := "AbandonedReturnWarehouse"

var scene: Node3D
var warehouse: Node3D
var player: Node
var failures: Array[String] = []
var frames := 0


func _ready() -> void:
	var state := get_node_or_null("/root/Ch02State")
	if state != null:
		state.call("reset")
	var packed: PackedScene = load("res://scenes/chapter2/volcano_cave.tscn")
	if packed == null:
		_fail("洞窟场景加载失败")
		_finish()
		return
	scene = packed.instantiate()
	add_child(scene)


func _process(_delta: float) -> void:
	frames += 1
	if frames < 6:
		return
	set_process(false)
	await _run()
	_finish()


func _run() -> void:
	warehouse = scene.get("abandoned_warehouse") as Node3D
	player = scene.get("player") as Node
	_check(warehouse != null, "旧退货仓已挂进洞窟场景")
	if warehouse == null:
		return
	_check(warehouse.name == WAREHOUSE_NAME, "根节点名是 AbandonedReturnWarehouse")

	# ---------------------------------------------------------- 冰桥
	var ice_nodes: Array = warehouse.get("_ice_nodes")
	_check(ice_nodes.size() == 3, "熔岩沟上架了三段冰桥（%d）" % ice_nodes.size())
	var open_count := 0
	for body in ice_nodes:
		if int((body as StaticBody3D).collision_layer) == 0:
			open_count += 1
	_check(open_count == 3, "没冷却之前三段冰桥都不带碰撞（%d/3）" % open_count)

	# ---------------------------------------------------------- 冰靶
	var targets := get_tree().get_nodes_in_group("ch02_warehouse_ice_targets")
	_check(targets.size() == 3, "三处矿脉冰靶都在组里（%d）" % targets.size())
	var near_ore := warehouse.get_node_or_null("NearCoolingOre")
	var far_ore := warehouse.get_node_or_null("FarCoolingOre")
	_check(near_ore != null and far_ore != null, "近/远两处冷却矿脉都已生成")

	# 冰靶命中 → on_cool.call_deferred() → _cool_ore。两处矿脉是联锁：
	# 只打一处桥不凝（这里有断言），两处都冷下来才放下整条桥。
	if near_ore != null:
		near_ore.call("receive_ice_hit", (near_ore as Node3D).global_position)
		await get_tree().process_frame
	_check(float(warehouse.get("_ice_left")) <= 0.0, "只打冷一处矿脉时桥不凝（%.2f）" % float(warehouse.get("_ice_left")))
	var half_solid := 0
	for body in ice_nodes:
		if int((body as StaticBody3D).collision_layer) == 1:
			half_solid += 1
	_check(half_solid == 0, "半锁状态下没有落脚面（%d/3）" % half_solid)
	if far_ore != null:
		far_ore.call("receive_ice_hit", (far_ore as Node3D).global_position)
		await get_tree().process_frame
	var ice_left := float(warehouse.get("_ice_left"))
	_check(absf(ice_left - 13.0) < 0.6, "两处矿脉都冷下来后冰桥进入 13 秒冷却（当前 %.2f）" % ice_left)
	var solid := 0
	for body in ice_nodes:
		if int((body as StaticBody3D).collision_layer) == 1:
			solid += 1
	_check(solid == 3, "冷却后三段冰桥都变成实体（%d/3）" % solid)

	# ---------------------------------------------------------- 面团跳台
	var dough: Array = warehouse.get("_dough_nodes")
	_check(dough.size() == 3, "旧货道上摆了三块发酵面团（%d）" % dough.size())
	warehouse.call("inflate_dough")
	var inflated := 0
	for body in dough:
		if int((body as StaticBody3D).collision_layer) == 1:
			inflated += 1
	_check(inflated == 3, "火圈唤醒后三块面团都能站（%d/3）" % inflated)
	# 反向：冰沙打中任意一块，整排菌落一起冻缩，6 秒内踩不了
	(dough[1] as Node3D).call("receive_ice_hit", (dough[1] as Node3D).global_position)
	var chilled := 0
	for body in dough:
		if int((body as StaticBody3D).collision_layer) == 0:
			chilled += 1
	_check(chilled == 3, "冰沙打中一块，整排面团都冻缩（%d/3）" % chilled)
	_check(absf(float(warehouse.get("_dough_chill_left")) - 6.0) < 0.1,
			"冻缩计时是 6 秒（%.2f）" % float(warehouse.get("_dough_chill_left")))

	# ---------------------------------------------------------- 货运升降台
	var lift := warehouse.get("_lift") as Node3D
	_check(lift != null, "货运升降台已生成")
	if lift != null:
		_check(absf(lift.position.y - 0.09) < 0.02, "升降台初始在下位（y=%.2f）" % lift.position.y)
		_check(not bool(warehouse.get("_lift_up")), "初始状态记为下层")
	var lift_switch := warehouse.get("_lift_switch") as Node
	var lift_call := warehouse.get("_lift_call") as Node
	_check(lift_switch != null and lift_call != null, "启动/呼叫两个交互点都在")
	if lift_switch != null and lift_call != null:
		_check(not lift_switch.is_in_group("interactable") and not lift_call.is_in_group("interactable"),
			"制动器没解冻之前升降台不响应")
		warehouse.call("_thaw_lift")
		_check(lift_switch.is_in_group("interactable") and lift_call.is_in_group("interactable"),
			"解冻之后两个交互点都上线")

	# ---------------------------------------------------------- 残页与运输记录
	var gold := warehouse.get_node_or_null("GoldRecipePage")
	var record := warehouse.get_node_or_null("TransportRecord_W_C073")
	_check(gold != null and record != null, "残页与 W-C073 记录都摆在货架上")
	if gold != null:
		gold.call("interact", player)
		_check(bool(Ch02State.get_flag("ch02.side_warehouse_gold_page", false)), "看完残页写入支线旗标")
		_check(RunState.has_item("ch02_warehouse_gold_page"), "黄金食谱残页真的进了背包")
	if record != null:
		record.call("interact", player)
		_check(bool(Ch02State.get_flag("ch02.side_warehouse_record", false)), "看完记录写入支线旗标")
		_check(String(Ch02State.get_flag("ch02.side_warehouse_box_number", "")) == "W-C073",
			"箱号记为 W-C073")
		# 回看不能重复发物品
		var before := int(RunState.quest_items.get("ch02_warehouse_w_c073", 0))
		record.call("interact", player)
		var after := int(RunState.quest_items.get("ch02_warehouse_w_c073", 0))
		_check(after == before, "重复查看记录不会重复发放物品")

	# ---------------------------------------------------------- 料理补给
	var supply := warehouse.get_node_or_null("CookingSupplies")
	_check(supply != null, "断轨旁的料理补给箱已生成")
	if supply != null:
		var oil_before := RunState.cooking_inventory.dish_count(FoodData.SYRUP_TOOL)
		supply.call("interact", player)
		var oil_after := RunState.cooking_inventory.dish_count(FoodData.SYRUP_TOOL)
		_check(bool(Ch02State.get_flag("ch02.side_warehouse_syrup_supply", false)), "取过补给后写入旗标")
		_check(oil_after > oil_before, "机关糖浆真的进包（%d → %d）" % [oil_before, oil_after])
		supply.call("interact", player)
		_check(RunState.cooking_inventory.dish_count(FoodData.SYRUP_TOOL) == oil_after, "有库存时不会重复领取")
		RunState.cooking_inventory.dishes.erase(FoodData.SYRUP_TOOL)
		supply.call("interact", player)
		_check(RunState.cooking_inventory.dish_count(FoodData.SYRUP_TOOL) == 4, "用完后可再次补充")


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
	# 自检不能污染存档
	var state := get_node_or_null("/root/Ch02State")
	if state != null:
		state.call("reset")
	print("")
	if failures.is_empty():
		print("[check_ch02_warehouse] PASS 全部通过")
		get_tree().quit(0)
	else:
		print("[check_ch02_warehouse] FAIL %d 项：" % failures.size())
		for item in failures:
			print("  - ", item)
		get_tree().quit(1)

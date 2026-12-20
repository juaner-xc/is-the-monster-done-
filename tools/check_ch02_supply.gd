extends Node
## 第二章探索补给容器（Ch02SupplyCache）无头自检。
## 运行：Godot --headless --path . res://tools/check_ch02_supply.tscn
##
## 覆盖三只容器与三种解锁方式：
##   · 仓库配给柜：清掉守卫组才开（guard_group）
##   · 小灶陶封坛：空锅爆炒火圈烤开（burn_to_open）
##   · 运输站货运箱：对上运输手记旗标才开（required_flag）
## 每只都验：锁定时不可取、开箱发奖只发一次、食材揭出并回到原落点、
## 读档（旗标已写）只恢复开启状态、不重复发奖。不验证画面与听感。

const SUPPLY_CACHE := preload("res://scripts/chapter2/ch02_supply_cache.gd")
const GUARD_GROUP := "ch02_warehouse_guards"
const HEAT_GROUP := "ch02_terrain_heat_targets"

var scene: Node3D
var player: Node
var inv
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
	player = scene.get("player") as Node
	inv = RunState.cooking_inventory
	if player == null:
		_fail("玩家节点不存在")
		return
	# 自检别动玩家在乘车滑行里被锁的位置
	scene.set("riding", false)

	var warehouse := scene.get("terrace_c") as Node   # 挂 ch02_terrace_b.gd：原料仓库
	var kitchen := scene.get("terrace_b") as Node     # 挂 ch02_terrace_c.gd：备用小厨房
	var cabinet := warehouse.get_node_or_null("WarehouseRationCache") as Node if warehouse != null else null
	var jar := kitchen.get_node_or_null("KitchenSealedJar") as Node if kitchen != null else null
	var freight := scene.find_child("TransportFreightCache", true, false) as Node
	_check(cabinet != null, "仓库配给柜已生成")
	_check(jar != null, "小灶陶封坛已生成")
	_check(freight != null, "运输站货运箱已生成")
	if cabinet == null or jar == null or freight == null:
		return

	# ---------------------------------------------------------- 配置与初始状态
	_check(_ingredient_ids(cabinet) == ["cheese", "curry"], "配给柜保管咖喱与奶酪（%s）" % str(_ingredient_ids(cabinet)))
	_check(_ingredient_ids(jar) == ["potato", "rice"], "陶封坛保管米与土豆（%s）" % str(_ingredient_ids(jar)))
	_check(_ingredient_ids(freight) == ["corn", "mutton"], "货运箱保管玉米与羊肉（%s）" % str(_ingredient_ids(freight)))
	_check(cabinet.is_in_group("interactable") and jar.is_in_group("interactable")
			and freight.is_in_group("interactable"), "三只容器开局都可交互")
	_check(_all_concealed(cabinet) and _all_concealed(jar) and _all_concealed(freight),
			"开箱前三组食材都藏着（不可见、不检测、不在交互组）")

	# ---------------------------------------------------------- 1) 仓库配给柜：清守卫才开
	await _run_cabinet(cabinet)

	# ---------------------------------------------------------- 2) 小灶陶封坛：空锅爆炒火圈烤开
	await _run_jar(jar)

	# ---------------------------------------------------------- 3) 运输站货运箱：对上运输手记才开
	await _run_freight(freight)

	# ---------------------------------------------------------- 4) 读档：旗标已写只恢复开启状态
	await _run_reload()

	# 三枚开箱旗标都写进去了
	_check(Ch02State.has("ch02.cache_warehouse_ration")
			and Ch02State.has("ch02.cache_kitchen_jar")
			and Ch02State.has("ch02.cache_transport_freight"), "三只容器的开箱旗标都写了")


func _run_cabinet(cabinet: Node) -> void:
	var guards := get_tree().get_nodes_in_group(GUARD_GROUP)
	_check(guards.size() == 3, "仓库守卫组里有 3 只守卫（%d）" % guards.size())
	_check(String(cabinet.call("get_prompt")) == "先清掉仓库守卫",
			"守卫还活着时提示「先清掉仓库守卫」（%s）" % String(cabinet.call("get_prompt")))

	var before := int(inv.dish_count("dish_curry_rice"))
	var opens := [0]
	cabinet.connect("opened", func() -> void: opens[0] += 1)

	# 锁着时按 F：打不开、不发奖、不写旗标，只播一句柜门铜牌
	cabinet.call("interact", player)
	_check(not bool(cabinet.get("_opened")), "守卫没清时按 F 打不开配给柜")
	_check(not Ch02State.has("ch02.cache_warehouse_ration"), "没开柜不写开箱旗标")
	_check(int(inv.dish_count("dish_curry_rice")) == before, "没开柜不发奖励")
	var locked_text := _dialogue_text(cabinet)
	_check(locked_text.contains("守卫换岗时开"), "锁着时播柜门铜牌那句（%s）" % locked_text)
	await _dismiss_dialogue(cabinet)

	# 清掉守卫
	for guard in guards:
		if is_instance_valid(guard):
			guard.take_damage(999.0, Vector3.ZERO)
	_check(String(cabinet.call("get_prompt")) == "按 [F] 打开 配给柜",
			"清掉守卫后提示变成「按 [F] 打开 配给柜」（%s）" % String(cabinet.call("get_prompt")))

	# 开柜
	cabinet.call("interact", player)
	_check(bool(cabinet.get("_opened")), "清掉守卫后按 F 能开柜")
	_check(Ch02State.has("ch02.cache_warehouse_ration"), "开柜写入 ch02.cache_warehouse_ration")
	_check(int(inv.dish_count("dish_curry_rice")) == before + 2, "开柜发两份咖喱饭（+%d）" % (int(inv.dish_count("dish_curry_rice")) - before))
	_check(opens[0] == 1, "开柜只发一次 opened 信号（%d）" % opens[0])
	_check(_all_revealed(cabinet) == 2, "开柜后咖喱和奶酪回到原落点并重新可交互（%d/2）" % _all_revealed(cabinet))
	_check(not cabinet.is_in_group("interactable") and String(cabinet.call("get_prompt")) == "",
			"开过的柜子不再进交互焦点")
	var open_text := _dialogue_text(cabinet)
	_check(open_text.contains("换岗的人先吃"), "开柜后播内侧粉笔字那句（%s）" % open_text)
	await _dismiss_dialogue(cabinet)

	# 再按一次 / 再点一次：不重复发奖
	var after := int(inv.dish_count("dish_curry_rice"))
	cabinet.call("interact", player)
	_check(int(inv.dish_count("dish_curry_rice")) == after and opens[0] == 1,
			"配给柜不会重复发奖（+%d）" % (int(inv.dish_count("dish_curry_rice")) - after))


func _run_jar(jar: Node) -> void:
	_check(String(jar.call("get_prompt")) == "空锅爆炒 · 烤开陶坛",
			"陶封坛提示要空锅爆炒（%s）" % String(jar.call("get_prompt")))
	_check(jar.is_in_group(HEAT_GROUP), "陶封坛挂进了火圈可烤的热目标组")
	_check(bool(jar.get("burn_to_open")), "陶封坛配置了 burn_to_open")

	var before := int(inv.dish_count("dish_claypot_rice"))
	var opens := [0]
	jar.connect("opened", func() -> void: opens[0] += 1)

	# 直接按 F：打不开（只能用火圈）
	jar.call("interact", player)
	_check(not bool(jar.get("_opened")), "直接按 F 烤不开陶封坛")
	_check(not Ch02State.has("ch02.cache_kitchen_jar"), "没烤开不写开箱旗标")
	var locked_text := _dialogue_text(jar)
	_check(locked_text.contains("灰釉"), "按 F 时提示封着灰釉（%s）" % locked_text)
	await _dismiss_dialogue(jar)

	# 空锅爆炒火圈扫到 → 烤裂
	jar.call("receive_fire_ring")
	_check(bool(jar.get("_opened")), "火圈扫到后陶封坛烤开")
	_check(Ch02State.has("ch02.cache_kitchen_jar"), "烤开写入 ch02.cache_kitchen_jar")
	_check(int(inv.dish_count("dish_claypot_rice")) == before + 2,
			"烤开坛口发两份煲仔饭（+%d）" % (int(inv.dish_count("dish_claypot_rice")) - before))
	_check(opens[0] == 1, "烤开只发一次 opened 信号（%d）" % opens[0])
	_check(_all_revealed(jar) == 2, "烤开后米和土豆回到原落点并重新可交互（%d/2）" % _all_revealed(jar))
	_check(not jar.is_in_group(HEAT_GROUP) and not jar.is_in_group("interactable"),
			"烤开的坛子退出热目标组与交互组")
	var open_text := _dialogue_text(jar)
	_check(open_text.contains("别告诉查账的"), "烤开后播油纸背面那句（%s）" % open_text)
	await _dismiss_dialogue(jar)

	# 再来一发火圈：不重复发奖
	var after := int(inv.dish_count("dish_claypot_rice"))
	jar.call("receive_fire_ring")
	_check(int(inv.dish_count("dish_claypot_rice")) == after and opens[0] == 1,
			"陶封坛不会重复发奖（+%d）" % (int(inv.dish_count("dish_claypot_rice")) - after))


func _run_freight(crate: Node) -> void:
	_check(String(crate.call("get_prompt")) == "货签缺失 · 先查运输手记",
			"没对上运输手记时提示「货签缺失」（%s）" % String(crate.call("get_prompt")))

	var before := int(inv.dish_count("dish_kebab"))
	var opens := [0]
	crate.connect("opened", func() -> void: opens[0] += 1)

	# 旗标没满足：按 F 打不开，只播烧掉货签那句
	crate.call("interact", player)
	_check(not bool(crate.get("_opened")), "没对上运输手记时按 F 打不开货运箱")
	_check(not Ch02State.has("ch02.cache_transport_freight"), "没开箱不写开箱旗标")
	var locked_text := _dialogue_text(crate)
	_check(locked_text.contains("第07线"), "锁着时播货签编号被烧掉那句（%s）" % locked_text)
	await _dismiss_dialogue(crate)

	# 火焰对它无效：只有 burn_to_open 才吃 receive_fire_ring
	crate.call("receive_fire_ring")
	_check(not bool(crate.get("_opened")), "货运箱不会被火圈误开")

	# 对上运输手记
	Ch02State.set_flag("ch02.freight_matched", true)
	_check(String(crate.call("get_prompt")) == "按 [F] 打开 货运箱",
			"对上运输手记后提示变成「按 [F] 打开 货运箱」（%s）" % String(crate.call("get_prompt")))
	crate.call("interact", player)
	_check(bool(crate.get("_opened")), "对上运输手记后按 F 能开货运箱")
	_check(Ch02State.has("ch02.cache_transport_freight"), "开箱写入 ch02.cache_transport_freight")
	_check(int(inv.dish_count("dish_kebab")) == before + 2,
			"开箱发两串烤肉（+%d）" % (int(inv.dish_count("dish_kebab")) - before))
	_check(opens[0] == 1, "开箱只发一次 opened 信号（%d）" % opens[0])
	_check(_all_revealed(crate) == 2, "开箱后玉米和羊肉回到原落点并重新可交互（%d/2）" % _all_revealed(crate))
	_check(not crate.is_in_group("interactable") and String(crate.call("get_prompt")) == "",
			"开过的货运箱不再进交互焦点")
	await _dismiss_dialogue(crate)

	var after := int(inv.dish_count("dish_kebab"))
	crate.call("interact", player)
	_check(int(inv.dish_count("dish_kebab")) == after and opens[0] == 1,
			"货运箱不会重复发奖（+%d）" % (int(inv.dish_count("dish_kebab")) - after))


func _run_reload() -> void:
	# 模拟读档重进：开箱旗标已经在存档里，容器应直接是「已开」外观，
	# 不再进交互组、不重复发奖，藏着的食材揭示回原落点。
	var before := int(inv.dish_count("dish_curry_rice"))
	var restored := SUPPLY_CACHE.new()
	restored.name = "ReloadedRationCache"
	restored.cache_id = "ch02.cache_reload_probe"
	restored.title = "配给柜"
	restored.visual_kind = "cabinet"
	restored.opened_flag = "ch02.cache_warehouse_ration"
	restored.reward_dishes = {"dish_curry_rice": 5}
	restored.open_lines = [{"who": "", "text": "读档不该再播这一句。"}]
	scene.add_child(restored)
	restored.add_ingredient("cheese", "ch02.ing_reload_probe_cheese", Vector3(-52.0, 6.4, -19.0))
	await get_tree().process_frame
	await get_tree().process_frame

	_check(bool(restored.get("_opened")), "读档时旗标已写 → 容器直接恢复为已开")
	_check(not restored.is_in_group("interactable") and String(restored.call("get_prompt")) == "",
			"读档恢复的已开容器不进交互组")
	_check(int(inv.dish_count("dish_curry_rice")) == before,
			"读档恢复不重复发奖（+%d）" % (int(inv.dish_count("dish_curry_rice")) - before))
	var revealed := _all_revealed(restored)
	_check(revealed == 1, "读档恢复时食材直接揭示在原落点（%d/1）" % revealed)
	var label := restored.get_node_or_null("CacheVisual/CacheTag") as Label3D
	_check(label != null and label.text.contains("已开"), "读档恢复的容器标签写着「已开」")
	restored.call("interact", player)
	_check(int(inv.dish_count("dish_curry_rice")) == before, "读档恢复后再按 F 也不发奖")
	restored.queue_free()


func _ingredient_ids(cache: Node) -> Array:
	var ids: Array = []
	for item in (cache.get("_items") as Array):
		if is_instance_valid(item):
			ids.append(String((item as Node).get("ingredient_id")))
	ids.sort()
	return ids


func _all_concealed(cache: Node) -> bool:
	for item in (cache.get("_items") as Array):
		if not is_instance_valid(item):
			return false
		var node := item as Node3D
		var area := item as Area3D
		if node.visible or area.monitoring or item.is_in_group("interactable"):
			return false
	return true


func _all_revealed(cache: Node) -> int:
	var ok := 0
	var parent := cache.get_parent() as Node3D
	if parent == null:
		return 0
	for item in (cache.get("_items") as Array):
		if not is_instance_valid(item):
			continue
		var node := item as Node3D
		var area := item as Area3D
		var want: Vector3 = parent.to_global(item.get_meta("reveal_pos", Vector3.ZERO))
		var flat := Vector2(node.global_position.x - want.x, node.global_position.z - want.z).length()
		if node.visible and area.monitoring and item.is_in_group("interactable") and flat < 0.05:
			ok += 1
	return ok


func _dialogue_text(cache: Node) -> String:
	var dlg := cache.get_node_or_null("SupplyCacheDialogue")
	if dlg == null:
		return ""
	var lines: Array = dlg.get("_lines")
	var parts: Array[String] = []
	for raw in lines:
		parts.append(String((raw as Dictionary).get("text", "")))
	return " / ".join(parts)


func _dismiss_dialogue(cache: Node) -> void:
	var dlg := cache.get_node_or_null("SupplyCacheDialogue")
	if dlg != null and bool(dlg.call("is_playing")):
		dlg.call("stop")
	await get_tree().process_frame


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
	var state := get_node_or_null("/root/Ch02State")
	if state != null:
		state.call("reset")
	print("")
	if failures.is_empty():
		print("[check_ch02_supply] PASS 探索补给容器全部通过")
		get_tree().quit(0)
	else:
		print("[check_ch02_supply] FAIL %d 项：" % failures.size())
		for item in failures:
			print("  - ", item)
		get_tree().quit(1)

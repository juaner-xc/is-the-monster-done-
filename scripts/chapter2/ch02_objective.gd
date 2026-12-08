class_name Ch02Objective
extends RefCounted
## 第二章任务线数据：只读旗标，不写存档。
## 剧情文档里的任务提示（跟陶陶去最后一户 / 喷气阀 0-3 / 运输线敌人 0-5 …）都从这张表来，
## HUD 与地图都只调 stage()，改任务文案只动这一个文件。


const VALVES := "ch02.valves_closed"
const KILLS := "ch02.line_kills"
const TOTAL_VALVES := 3
const TOTAL_KILLS := 5


static func _f(key: String) -> bool:
	return bool(Ch02State.get_flag(key, false))


static func valves_closed() -> int:
	return int(Ch02State.get_flag(VALVES, 0))


static func kills() -> int:
	return int(Ch02State.get_flag(KILLS, 0))


static func note_valve_closed() -> void:
	Ch02State.set_flag(VALVES, mini(valves_closed() + 1, TOTAL_VALVES))


static func note_kill() -> void:
	Ch02State.set_flag(KILLS, mini(kills() + 1, TOTAL_KILLS))


## 当前阶段：{id, title, where, lines: Array[String]}
## where 是方位提示（地图是手绘的、不按比例，只给方向不给米数）；
## lines 里可以直接写计数，HUD 每次刷新都会重新求值。
static func stage() -> Dictionary:
	if _f("ch02.rift_crossed"):
		return _stage("done", "第二章完成", [])
	if _f("ch02.boss_down"):
		if not _f("ch02.after_choice"):
			return _stage("after", "主炉停了", ["去升降台", "或者留下接应急燃料"], "主炉控制区 · 升降台")
		# 选了「留下」就是一条真任务，接完燃料才收
		if _f("ch02.helped_after") and not _f("ch02.fuel_delivered"):
			return _stage("fuel", "把应急燃料接上", ["回备用小厨房", "接上应急燃料"], "主路西侧 · 备用小厨房")
		if not _f("player_has_golden_fragment"):
			return _stage("return_cart", "返程空车", ["检查升降台旁的空车"], "千席宴炉场边 · 升降台")
		if not _f("ch02.return_line_verified") and not _f("ch02.rift_checked"):
			return _stage("return_switch", "验证旧线", ["扳动道岔，观察车轮走向"], "升降台旁 · 返程轨")
		if _f("ch02.rift_checked"):
			return _stage("rift", "缝里有光", ["穿过那道岩缝"], "升降台后方 · 岩壁")
		return _stage("rift", "旧线的尽头", ["调查升降台后方留下的手稿"], "升降台后方 · 岩壁")
	# 食谱与那锅汤都是主线：控制台按这两件事上锁，任务卡也要把缺项写全。
	if _f("ch02.soup_done") and _f("ch02.recipe_found"):
		return _stage("boss", "去主炉控制区", ["关掉千席宴炉"], "主路最北端 · 北口控制台")
	# 能源分流先过，再提示帐篷。
	if _f("ch02.energy_branch_set"):
		if _f("ch02.tent_seen"):
			var lines: Array = []
			if not _f("ch02.recipe_found"):
				lines.append("拉开魔法台下的浅抽屉，带上那本食谱")
			if not _f("ch02.soup_done"):
				lines.append("用魔法台把汤做出来")
			return _stage("soup", "试菜帐篷里的那锅汤", lines, "帐篷里 · 魔法台")
		return _stage("tent", "千席宴炉外的紫帐篷", ["开打之前，先去炉子外面看看那顶帐篷"],
			"主炉控制区北口外 · 紫帐篷")
	if _f("ch02.tent_seen") or _f("ch02.has_energy"):
		return _stage("kitchen", "稀缺能源只有一份", ["检查备用小厨房的分流装置"],
			"主路西侧 · 备用小厨房")
	if _f("ch02.area_transport"):
		if _f("player_has_transport_record"):
			return _stage("warehouse", "仓库里有稀缺能源", ["去原料仓库取能源"],
				"主路东侧 · 原料仓库")
		return _stage("warehouse", "仓库里有稀缺能源",
			["去原料仓库取能源", "翻看货架上的运输记录，可在桌边核对礼堂旧线索"], "主路东侧 · 原料仓库")
	if _f("ch02.crash"):
		if not _f("ch02.wrench_taken"):
			return _stage("meet", "运输线漏压", ["去餐车取检修扳手"], "营地中央 · 餐车")
		return _stage("clear", "把运输线清出来", [
			"关闭喷气阀  %d/%d" % [valves_closed(), TOTAL_VALVES],
			"清掉运输线敌人  %d/%d" % [kills(), TOTAL_KILLS],
		], "北面运输站 · 沿指示灯往北")
	return _stage("meet", "跟陶陶去最后一户", ["去餐车边找陶陶"], "营地中央 · 餐车边")


static func _stage(id: String, title: String, lines: Array, where := "") -> Dictionary:
	return {"id": id, "title": title, "lines": lines, "where": where}


## 支线：和主线并列显示在任务卡下半区，主线永远在第一位，两者互不顶掉。
## 字段与 stage() 相同；没有支线时返回空字典。
static func side() -> Dictionary:
	# 陶陶卡阀：她还蹲在接口前面时才有这一条，她一坐下就收。
	# 主炉停炉之后不再提示——那时玩家已经在往升降台走了。
	if _f("ch02.valve_seen") and not _f("ch02.valve_shift") and not _f("ch02.boss_down"):
		return _stage("valve_shift", "支阀还在漏压", ["去台地 D，关掉她身边那个支阀"])
	if _f("ch02.lunch_warmed") and not _f("ch02.lunch_delivered"):
		return _stage("lunch", "给陶陶留一份", ["把热好的饭盒送回餐车"], "营地中央 · 餐车")
	if Ch02State.get_flag("ch02.energy_branch", "") == "stove" \
			and not _f("ch02.lunch_delivered") and not _f("ch02.boss_down"):
		return _stage("lunch", "小灶上的饭盒", ["带上旧炉门盖和饭盒，在备用小厨房热饭"], "二楼西侧 · 备用小厨房")
	if cooking_side_open():
		return _stage("cook", "灶上还空着", ["在小厨房备一份热食", "按 F 打开料理台"])
	return {}


## 料理支线只在「进了小厨房、还没停炉」之间出现，是可选的一条，不卡主线。
static func cooking_side_open() -> bool:
	if _f("ch02.boss_down") or _f("ch02.rift_crossed"):
		return false
	if not (_f("ch02.area_kitchen") or _f("ch02.energy_branch_set")):
		return false
	return not cooking_side_done()


## 做出任意一道火山家常菜就算完成；冰沙弹/火圈是战斗道具，不顶这一条。
## 原先这里查的是四道第一章甜点（熔岩甜羹 / 焦香糖油 / 熔岩硬糖 / 柔滑乳酱），
## 那些料已按 §9.5 移出火山层——再查它们等于把支线锁死。
static func cooking_side_done() -> bool:
	for recipe in FoodData.volcano_recipes():
		if RunState.cooking_inventory.dish_count(String(recipe.get("dish", ""))) > 0:
			return true
	return false

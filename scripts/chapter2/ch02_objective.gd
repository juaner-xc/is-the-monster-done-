class_name Ch02Objective
extends RefCounted
## 第二章任务线数据：只读旗标，不写存档。
## 剧情文档里的任务提示（寻找回家的路 / 喷气阀 0-3 / 运输线敌人 0-5 …）都从这张表来，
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


## 当前阶段：{id, title, where, lines: Array[String], step}
## where 是方位提示（地图是手绘的、不按比例，只给方向不给米数）；
## lines 里可以直接写计数，HUD 每次刷新都会重新求值。
static func stage() -> Dictionary:
	if _f("ch02.rift_crossed"):
		return _stage("done", "第二章完成", [], "", "done")
	if _f("ch02.boss_down"):
		if not _f("ch02.farewell_done"):
			if not _f("ch02.recovery_checked"):
				return _stage("recovery", "查看工坊的恢复情况", ["返回生活区，与供热管道旁的居民交谈"], "生活区 · 供热管道", "recovery")
			return _stage("farewell", "查看工坊的恢复情况", ["与陶陶交谈，准备告别"], "生活区 · 陶陶", "farewell")
		if not _f("ch02.elevator_used") and not _f("ch02.rift_checked"):
			return _stage("elevator", "前往终宴大厅", ["乘坐升降台，前往岩壁裂隙"], "千席宴炉后方 · 升降台", "elevator")
		if not _f("ch02.rift_checked"):
			return _stage("rift", "前往终宴大厅", ["前往千席宴炉后方，调查魔力裂隙"], "千席宴炉后方 · 岩壁", "rift_check")
		return _stage("rift", "前往终宴大厅", ["穿过魔力裂隙"], "千席宴炉后方 · 岩壁", "rift")
	if _f("ch02.soup_done"):
		if not _f("ch02.console"):
			return _stage("boss", "阻止千席宴炉失控", ["跟随金色魔力，按 F 启动主炉控制台"], "北端 · 主炉控制台", "console")
		return _stage("boss", "阻止千席宴炉失控", ["用冰沙弹凝结侧阀，击败千席宴炉"], "北端 · 千席宴炉", "boss")
	if kitchen_ready():
		if not cooking_ready():
			return _stage("cook", "寻找遗留的研究记录", ["在备用小灶成功制作一道料理"], "备用小厨房 · 灶台", "cook")
		if not _f("ch02.tent_seen"):
			return _stage("tent", "寻找遗留的研究记录", ["前往主炉控制区外的紫色魔法师帐篷"], "主炉控制区外", "tent")
		if not _f("ch02.diary_read"):
			return _stage("soup", "寻找遗留的研究记录", ["按 F 阅读帐篷书桌上的魔法研究手稿"], "帐篷 · 书桌", "diary")
		if Ch02State.soup_phase == 2:
			return _stage("soup", "完成魔法汤实验", ["管道正在回吸，按 F 关闭床脚旁的侧阀"], "帐篷 · 侧阀", "soup_valve")
		if Ch02State.soup_phase == 3:
			return _stage("soup", "完成魔法汤实验", ["撤火并稳定保温，完成魔法汤"], "帐篷 · 魔法台", "soup_finish")
		return _stage("soup", "完成魔法汤实验", ["按 F 启动魔法台上的魔法汤实验"], "帐篷 · 魔法台", "soup_start")
	if _f("ch02.area_transport"):
		if not _f("ch02.station_cart_checked"):
			return _stage("station_cart", "调查异常货物", ["调查运输车旁 W-C073 货单"], "北面运输站 · 空车", "station_cart")
		if not warehouse_ready():
			if _f("ch02.warehouse_signature_read"):
				return _stage("warehouse", "调查异常货物", ["拾取仓库中的一种新食材"], "原料仓库 · 原料箱", "ingredients")
			var step := "signature" if _f("ch02.warehouse_manifest_read") else "manifest"
			return _stage("warehouse", "调查异常货物", ["调查旧签收文件" if step == "signature" else "调查 W-C073 货物架"], "原料仓库", step)
		return _stage("kitchen", "寻找遗留的研究记录", ["前往备用小厨房，调查灶台旁记录"], "备用小厨房", "kitchen")
	if _f("met_taotao") or _f("ch02.crash"):
		# 1 号阀需要先击败守卫。其他阀门和怪物仍允许自由处理；只按剩余目标逐步提示。
		if not _f("ch02.line_enemy_0_down") and kills() < TOTAL_KILLS and valves_closed() < TOTAL_VALVES:
			return _stage("clear", "恢复运输线路", ["前往运输站，击败 1 号喷气阀旁的守卫", "T 联系陶陶"], "北面运输站", "guard")
		if valves_closed() < TOTAL_VALVES:
			return _stage("clear", "恢复运输线路", ["关闭喷气阀（%d/%d）" % [valves_closed(), TOTAL_VALVES]], "北面运输站", "valves")
		if kills() < TOTAL_KILLS:
			return _stage("clear", "恢复运输线路", ["清理运输线怪物（%d/%d）" % [kills(), TOTAL_KILLS]], "北面运输站", "enemies")
		return _stage("clear", "恢复运输线路", ["等待运输设备恢复运行"], "北面运输站", "restore")
	return _stage("meet", "帮助陶陶恢复运输站", ["前往生活区餐车边，与陶陶交谈"], "生活区 · 餐车边", "meet")


static func _stage(id: String, title: String, lines: Array, where := "", step := "") -> Dictionary:
	return {"id": id, "title": title, "lines": lines, "where": where, "step": step}


## 可选支线，不占用当前主线任务卡。
## 字段与 stage() 相同；没有支线时返回空字典。
static func side() -> Dictionary:
	# 支线仍可自由探索，不再抢占主线任务卡。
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


# Existing saves with later milestones remain valid.
static func warehouse_ready() -> bool:
	return (_f("ch02.warehouse_signature_read") and warehouse_ingredient_found()) or _f("ch02.kitchen_record_read") or _f("ch02.energy_branch_set") or _f("ch02.soup_done")

static func kitchen_ready() -> bool:
	return _f("ch02.kitchen_record_read") or _f("ch02.energy_branch_set")

static func cooking_ready() -> bool:
	return _f("ch02.story_cooked") or _f("ch02.tent_seen") or _f("ch02.soup_done") or _f("ch02.energy_branch_set")


static func warehouse_ingredient_found() -> bool:
	for ingredient in ["bread", "rice", "curry", "cheese"]:
		if _f("ch02.ing_warehouse_" + ingredient):
			return true
	return false

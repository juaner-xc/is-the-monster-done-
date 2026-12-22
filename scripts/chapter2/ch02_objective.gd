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


## 当前阶段：{id, title, where, lines: Array[String]}
## where 是方位提示（地图是手绘的、不按比例，只给方向不给米数）；
## lines 里可以直接写计数，HUD 每次刷新都会重新求值。
static func stage() -> Dictionary:
	if _f("ch02.rift_crossed"):
		return _stage("done", "第二章完成", [])
	if _f("ch02.boss_down"):
		if not _f("ch02.fuel_delivered"):
			return _stage("fuel", "撤离主炉 · 救援居民", ["避开落石，沿原路返回备用小厨房", "接上应急燃料"], "主路西侧 · 备用小厨房")
		if not _f("ch02.farewell_done"):
			return _stage("farewell", "临别的饭盒", ["与陶陶告别"], "中央广场 · 陶陶")
		if not _f("player_has_golden_fragment"):
			return _stage("return_cart", "寻找食谱的后半页", ["检查升降台旁的旧空车"], "千席宴炉场边 · 升降台")
		if not _f("ch02.return_line_verified"):
			return _stage("return_switch", "寻找食谱的后半页", ["扳动道岔，观察车轮走向"], "升降台旁 · 返程轨")
		if _f("ch02.rift_checked"):
			return _stage("rift", "前往终宴大厅", ["穿过那道岩缝"], "升降台后方 · 岩壁")
		return _stage("rift", "旧线的尽头", ["调查升降台后方留下的手稿"], "升降台后方 · 岩壁")

	# 食谱与那锅汤都是主线：控制台按这两件事上锁，任务卡也要把缺项写全。
	if _f("ch02.soup_done") and _f("ch02.recipe_found"):
		return _stage("boss", "金色魔力逆流", ["关掉千席宴炉，阻止主炉抽走热量"], "主路最北端 · 北口控制台")
	# 能源分流先过，再提示帐篷。
	if _f("ch02.energy_branch_set"):
		if _f("ch02.tent_seen"):
			var lines: Array = []
			if not _f("ch02.diary_read") and not _f("ch02.soup_done"):
				lines.append("翻看桌上的试菜日记")
			if not _f("ch02.recipe_found"):
				lines.append("拉开魔法台下的浅抽屉，取出黄金残页")
			if not _f("ch02.soup_done"):
				lines.append("用魔法台把汤做出来")
			return _stage("soup", "试菜帐篷里的那锅汤", lines, "帐篷里 · 魔法台")
		return _stage("tent", "另一个办法", ["去紫帐篷找追寻者留下的研究手稿"],
			"主炉控制区北口外 · 紫帐篷")
	if _f("ch02.area_transport"):
		if not _f("ch02.station_cart_checked"):
			return _stage("station_cart", "空车返程", ["检查刚刚驶入站台的空车"], "熔岩运输站 · 站台")
		if not _f("player_has_transport_record"):
			return _stage("warehouse", "空车返程", ["翻看货架上的返程发件簿"], "主路东侧 · 原料仓库")
		if not _f("ch02.golden_learned"):
			return _stage("seekers", "另一个办法", ["调查发件簿夹着的来访登记"], "主路东侧 · 原料仓库")
		if not _f("ch02.has_energy"):
			return _stage("warehouse", "另一个办法", ["先取稀缺能源，再去紫帐篷找手稿"], "主路东侧 · 原料仓库")
		return _stage("kitchen", "稀缺能源只有一份", ["决定给自己的锅还是居民的小灶供能"], "主路西侧 · 备用小厨房")
	if _f("ch02.crash"):
		if not _f("ch02.wrench_taken"):
			return _stage("meet", "停摆的运输站", ["按 F 拾取餐车外侧发光的检修扳手"], "营地中央 · 餐车前方工具箱")
		return _stage("clear", "停摆的运输站", [
			"关闭喷气阀  %d/%d" % [valves_closed(), TOTAL_VALVES],
			"清掉运输线敌人  %d/%d" % [kills(), TOTAL_KILLS],
		], "北面运输站 · 沿指示灯往北")
	return _stage("meet", "寻找回家的路", ["向餐车边的陶陶打听返程路线"], "营地中央 · 餐车边")


static func _stage(id: String, title: String, lines: Array, where := "") -> Dictionary:
	return {"id": id, "title": title, "lines": lines, "where": where}


## 支线：和主线并列显示在任务卡下半区，主线永远在第一位，两者互不顶掉。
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


## 做出任意一道甜点就算完成；冰沙弹/火圈是战斗道具，不顶这一条。
static func cooking_side_done() -> bool:
	for id in ["dish_lava_pudding", "dish_caramel_oil", "dish_lava_candy", "dish_smooth_sauce"]:
		if RunState.cooking_inventory.dish_count(id) > 0:
			return true
	return false

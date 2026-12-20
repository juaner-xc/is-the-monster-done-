extends Node
## 第二章剧情线自检（新增内容）：
##   任务卡 / 路线图 / 大平台旧帐篷 / 日记·黄金食谱 / 魔法台做汤 / 千席宴炉侧阀窗口
## 运行：Godot --headless --path . res://tools/check_ch02_story.tscn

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
	# _run() 里有 await（等一帧看侧阀转轮复位），不 await 的话它会挂起，
	# _finish() 立刻 quit，第 6 段后半和第 7 段就被静默跳过了——以前一直在漏跑。
	await _run()
	_finish()


func _run() -> void:
	var state := get_node_or_null("/root/Ch02State")
	_check(state != null, "Ch02State 已注册")
	if state == null:
		return

	# 1) 任务卡与路线图
	var hud = scene.get("objective_hud")
	var map_view = scene.get("map_view")
	var map_mini = scene.get("map_mini")
	_check(hud != null, "任务卡已挂上 HUD")
	_check(map_view != null, "路线图已挂上 HUD")
	_check(map_mini != null, "右上角有常驻小图")
	if map_mini != null:
		_check(bool(map_mini.get("mini")), "小图用的是 mini 形态")
		_check(map_mini.offset_left < 0.0 and map_mini.offset_top > 0.0, "小图贴在右上角")
	if hud != null:
		var title := String(hud.get("_title").text)
		_check(title != "", "任务卡显示了一个阶段（%s）" % title)
	if map_view != null:
		var markers: Array = scene.call("_ch02_map_markers")
		_check(markers.size() >= 6, "路线图有 %d 个地标" % markers.size())
		scene.call("_ch02_open_map")
		_check(bool(map_view.call("is_open")), "M 能打开路线图")
		scene.call("_ch02_close_map")
		_check(not bool(map_view.call("is_open")), "再按一次能收起")

	# 1b) 生活区 → 运输站：沿途要有指示灯串和三块导向牌
	var guides := scene.find_child("RouteGuides", true, false)
	_check(guides != null, "主路沿线有指示灯组")
	if guides != null:
		var lamps := (guides as Node).find_children("RouteLamp_*", "Node3D", true, false)
		_check(lamps.size() >= 12, "主路沿线亮了 %d 盏指示灯" % lamps.size())
		var off_axis := 0
		for lamp in lamps:
			var p: Vector3 = (lamp as Node3D).global_position
			if absf(p.x + 39.0) > 5.0:
				off_axis += 1
		_check(off_axis == 0, "指示灯都钉在主路轴线上（偏出 %d 盏）" % off_axis)
		var sign_nodes := scene.find_children("RouteGuide_*", "Node3D", true, false)
		_check(sign_nodes.size() == 3, "沿途立了 %d 块导向牌" % sign_nodes.size())
		var named := 0
		for sign in sign_nodes:
			for lab in (sign as Node).find_children("*", "Label3D", true, false):
				if String((lab as Label3D).text).contains("运输站"):
					named += 1
		_check(named >= 3, "每块导向牌都写着运输站（%d 块）" % named)

	# 1b2) 地图两级已知：仓库/小厨房不能画反；没去过的地方不提前写名字
	if map_view != null:
		var by_id := {}
		for m in scene.call("_ch02_map_markers"):
			by_id[String(m.get("id", ""))] = m
		_check(by_id.has("warehouse") and by_id.has("kitchen"), "路线图上有仓库与小厨房两个地标")
		if by_id.has("warehouse") and by_id.has("kitchen"):
			var wx := float((by_id["warehouse"].get("pos") as Vector3).x)
			var kx := float((by_id["kitchen"].get("pos") as Vector3).x)
			_check(wx > kx, "备用小厨房在主路西侧、原料仓库在东侧（%.1f / %.1f）" % [wx, kx])
		var camp: Dictionary = by_id.get("camp", {})
		_check(bool(camp.get("heard", false)) and not bool(camp.get("known", false)),
			"任务点过名的营地只算「听说过」，还没写名字")
		var station: Dictionary = by_id.get("station", {})
		_check(not bool(station.get("heard", false)) and not bool(station.get("known", false)),
			"任务还没提到的运输站留一块空白")
		state.call("set_flag", "ch02.seen_station", true)
		var seen_by_id := {}
		for m in scene.call("_ch02_map_markers"):
			seen_by_id[String(m.get("id", ""))] = m
		_check(bool(seen_by_id["station"].get("known")), "走近过的运输站会写进地图")

	# 1b3) 音频：波形能出来、底噪带循环、场景常驻底噪已挂、铃真的接线了
	var audio = preload("res://scripts/chapter2/ch02_audio.gd")
	# 19 条原有 + 5 条战斗料理（挥锅 / 油火 / 钝击 / 发射 / 吃喝）
	_check(audio.IDS.size() == 24, "音频配方共 24 条")
	var bad_audio := 0
	for id in audio.IDS:
		var snd = audio.stream_for(String(id))
		if snd == null or snd.data.size() == 0:
			bad_audio += 1
	_check(bad_audio == 0, "所有音频配方都能出波形（失败 %d）" % bad_audio)
	var amb = audio.stream_for("amb_lava")
	_check(amb != null and amb.loop_mode == AudioStreamWAV.LOOP_FORWARD, "熔岩底噪是可循环流")
	_check(amb != null and absf(float(amb.data.size() / 2) / float(amb.mix_rate) - 12.0) < 0.06,
			"底噪长 12 秒")
	_check(audio.stream_for("bell") == audio.stream_for("bell"), "同一配方复用缓存，不重复算")
	var amb_node := scene.get_node_or_null("Ch02Ambience") as AudioStreamPlayer
	_check(amb_node != null and amb_node.stream != null, "场景根挂了常驻熔岩底噪")
	var hub_node = scene.get("workshop_hub")
	if hub_node != null and hub_node.get("_dock_bell") != null:
		hub_node.call("_ring_dock_bell")
		var wired := false
		for child in (hub_node as Node).get_children():
			if child is AudioStreamPlayer3D:
				var p := child as AudioStreamPlayer3D
				if p.stream == audio.stream_for("bell") and p.volume_db > -10.0:
					wired = true
		_check(wired, "卸货铃响的时候真的会发声")

	# 1c) 一次性交互的回执：日记 / 食谱看完提示要变（放在 2) 里读过之后再验）

	# 2) 帐篷与里面的东西
	var tent = scene.get("tent_marker")
	_check(tent != null, "中层大平台上有一顶旧帐篷")
	if tent != null:
		var spots := 0
		for child in (tent as Node).get_children():
			if child.is_in_group("interactable"):
				spots += 1
		_check(spots >= 4, "帐篷里外有 %d 个可以按 F 的地方" % spots)
		_check((tent as Node).get_node_or_null("TiedPotLid") != null, "门口拴着锅盖")
		_check((tent as Node).get_node_or_null("TestDishSignText") != null, "木牌上写着试菜")
		_check((tent as Node).get_node_or_null("OpenDiary") != null, "摊开的日记在桌上")
		_check((tent as Node).get_node_or_null("TentDrawer") != null, "魔法台下面有浅抽屉")

		# 掀门帘：写 tent_seen，任务推进
		tent.call("_on_door")
		_check(bool(state.call("get_flag", "ch02.tent_seen", false)), "掀门帘会记住来过帐篷")
		_stop_dialogue(tent)

		# 没翻日记就想动火，会被挡回来
		tent.call("_on_cook")
		_stop_dialogue(tent)
		_check(int(tent.get("_soup_stage")) == 0, "没看日记就想开锅会被挡住")
		_check(not bool(state.call("get_flag", "ch02.soup_done", false)), "挡住时没有把汤做成")

		# 日记与食谱
		var diary_spot: Node = (tent as Node).get_node_or_null("TentDiarySpot")
		var drawer_spot: Node = (tent as Node).get_node_or_null("TentDrawerSpot")
		_check(diary_spot != null and not String(diary_spot.call("get_prompt")).contains("看过了"),
				"没读过的日记提示还是「翻开」")
		tent.call("_on_diary")
		_check(bool(state.call("get_flag", "ch02.diary_read", false)), "翻过日记会记下 diary_read")
		_stop_dialogue(tent)
		_check(diary_spot != null and String(diary_spot.call("get_prompt")).contains("看过了"),
				"读完日记后提示变成「看过了」")
		tent.call("_on_drawer")
		_check(bool(state.call("get_flag", "ch02.recipe_found", false)), "浅抽屉里能翻到黄金食谱")
		_check(drawer_spot != null and String(drawer_spot.call("get_prompt")).contains("看过了"),
				"翻过抽屉后提示变成「看过了」")

		# 3) 做汤：再烧半格 → 倒吸 → 关侧阀 → 同一份汤出锅
		tent.call("_on_cook")
		_stop_dialogue(tent)
		tent.call("_on_soup_choice", "more")
		var valve: Node = tent.get("_valve")
		_check(valve != null, "倒吸之后侧阀出现")
		if valve != null:
			var prompt := String(valve.call("get_prompt"))
			_check(prompt.contains("关闭"), "侧阀能按 F 关（%s）" % prompt)
			valve.call("interact", null)
			_check(bool(state.call("get_flag", "ch02.soup_saved", false)), "关侧阀后管子不再倒吸")
			var lamp = tent.get("_lamp_light")
			_check(lamp != null and float((lamp as Node).get("light_energy")) > 1.0, "保温灯重新亮起来")
		tent.call("_finish_soup")
		_check(bool(state.call("get_flag", "ch02.soup_done", false)), "同一份汤出锅并写入存档")
		_stop_dialogue(tent)

	# 4) 任务阶段：车撞 → 拿扳手 → 计数 → 仓库 → 小厨房 → 帐篷 → 主炉
	state.call("set_flag", "ch02.soup_done", false)
	state.call("set_flag", "ch02.tent_seen", false)
	state.call("set_flag", "ch02.crash", true)
	var objective: Script = load("res://scripts/chapter2/ch02_objective.gd")
	var hud_stage: Dictionary = objective.stage()
	# 车撞之后先去餐车取检修扳手（阀门扭矩门槛），再进清运输线阶段
	_check(String(hud_stage.get("id", "")) == "meet"
			and String(hud_stage.get("lines", [""])[0]).contains("扳手"),
			"车撞之后任务先指向餐车的检修扳手")
	state.call("set_flag", "ch02.wrench_taken", true)
	hud_stage = objective.stage()
	_check(String(hud_stage.get("id", "")) == "clear", "拿到扳手后任务变成清运输线")
	_check(String(hud_stage.get("where", "")).contains("运输站"),
		"任务卡写清往哪走（北面运输站）")
	var rows: Array = hud_stage.get("lines", [])
	_check(rows.size() == 2 and String(rows[0]).contains("0/3") and String(rows[1]).contains("0/5"),
		"屏幕上同时显示喷气阀与运输线敌人计数（%s）" % str(rows))
	objective.note_valve_closed()
	objective.note_kill()
	hud_stage = objective.stage()
	rows = hud_stage.get("lines", [])
	_check(String(rows[0]).contains("1/3") and String(rows[1]).contains("1/5"),
		"关一个阀、清一只敌人后计数会涨")

	# 4b) 仓库阶段要提醒玩家货架上那叠运输记录
	state.call("set_flag", "ch02.area_transport", true)
	state.call("set_flag", "player_has_transport_record", false)
	hud_stage = objective.stage()
	rows = hud_stage.get("lines", [])
	_check(String(hud_stage.get("id", "")) == "warehouse", "清完运输线后任务指向仓库")
	_check(String(hud_stage.get("where", "")).contains("东侧"), "仓库任务卡写明在主路东侧")
	_check(rows.size() == 2 and String(rows[1]).contains("运输记录"), "任务卡会提示货架上的运输记录")
	state.call("set_flag", "player_has_transport_record", true)
	hud_stage = objective.stage()
	_check((hud_stage.get("lines", []) as Array).size() == 1, "看过记录后这条子项会消失")

	# 4d) 帐篷线两个条件缺一不可：食谱 + 那锅汤
	state.call("set_flag", "ch02.energy_branch_set", true)
	state.call("set_flag", "ch02.tent_seen", true)
	state.call("set_flag", "ch02.recipe_found", false)
	state.call("set_flag", "ch02.soup_done", false)
	hud_stage = objective.stage()
	rows = hud_stage.get("lines", [])
	_check(String(hud_stage.get("id", "")) == "soup"
			and rows.size() == 2
			and String(rows[0]).contains("食谱")
			and String(rows[1]).contains("汤"),
			"没拿食谱也没做汤时，任务卡把两件事都列出来（%s）" % str(rows))
	state.call("set_flag", "ch02.recipe_found", true)
	hud_stage = objective.stage()
	rows = hud_stage.get("lines", [])
	_check(String(hud_stage.get("id", "")) == "soup"
			and rows.size() == 1 and String(rows[0]).contains("汤"),
			"拿到食谱后任务卡只差那一锅汤（%s）" % str(rows))
	state.call("set_flag", "ch02.soup_done", true)
	hud_stage = objective.stage()
	_check(String(hud_stage.get("id", "")) == "boss",
			"食谱与汤都完成后任务才指向主炉")
	if hud != null:
		hud.call("refresh")
		var where_label: Label = hud.get("_where")
		_check(where_label != null and where_label.visible and where_label.text.contains("控制台"),
			"方位词真的画到任务卡上（%s）" % (where_label.text if where_label != null else "无"))

	# 4e) 支线单独一栏：陶陶卡阀的时候，主线不能被顶掉
	# 这一段只验卡阀那条，先把料理支线置为「已完成」，免得两条支线抢同一个卡位。
	# 完成判据是「背包里有任意一道火山篇家常菜」（不是第一章那四道甜点），
	# 用现在真的能做得出来的咖喱饭。
	var inv := RunState.cooking_inventory
	var done_before := inv.dish_count("dish_curry_rice")
	inv.add_dish("dish_curry_rice", 1)
	state.call("set_flag", "ch02.valve_seen", true)
	state.call("set_flag", "ch02.valve_shift", false)
	state.call("set_flag", "ch02.boss_down", false)
	state.call("set_flag", "ch02.after_choice", false)
	var side: Dictionary = objective.side()
	_check(String(side.get("id", "")) == "valve_shift", "陶陶卡阀这条支线有自己的卡面")
	hud_stage = objective.stage()
	_check(String(hud_stage.get("id", "")) == "boss", "支线出现时主线仍是主炉控制区")
	var side_card = scene.get("objective_hud")
	_check(side_card != null, "任务卡 HUD 已生成")
	if side_card != null:
		side_card.call("refresh")
		var hud_title: Label = side_card.get("_title")
		var side_box: VBoxContainer = side_card.get("_side_box")
		var side_title: Label = side_card.get("_side_title")
		_check(hud_title != null and hud_title.text == "去主炉控制区", "任务卡标题还是主线")
		_check(side_box != null and side_box.visible, "任务卡下半区亮起支线")
		_check(side_title != null and side_title.text == "支阀还在漏压", "支线标题写进下半区")
	state.call("set_flag", "ch02.valve_shift", true)
	_check((objective.side() as Dictionary).is_empty(), "关掉支阀后支线收掉")
	if side_card != null:
		side_card.call("refresh")
		var side_box_after: VBoxContainer = side_card.get("_side_box")
		_check(side_box_after != null and not side_box_after.visible, "支线做完后下半区收起")
	state.call("set_flag", "ch02.valve_seen", false)
	inv.dishes["dish_curry_rice"] = done_before
	if done_before <= 0:
		inv.dishes.erase("dish_curry_rice")
	inv.changed.emit()

	# 4f) 料理支线：进了小厨房、灶上还空着才出现；做出一道火山菜就收
	state.call("set_flag", "ch02.area_kitchen", true)
	side = objective.side()
	_check(String(side.get("id", "")) == "cook", "小厨房里出现料理支线")
	_check(String(side.get("title", "")).contains("灶"), "料理支线卡面写的是灶")
	var side_dish_before := inv.dish_count("dish_tomato_egg")
	inv.add_dish("dish_tomato_egg", 1)
	_check((objective.side() as Dictionary).is_empty(), "做出一道火山菜后料理支线收掉")
	inv.dishes["dish_tomato_egg"] = side_dish_before
	if side_dish_before <= 0:
		inv.dishes.erase("dish_tomato_egg")
	inv.changed.emit()

	# 4c) 战后选了「留下」，任务卡要出现接燃料这一段
	state.call("set_flag", "ch02.boss_down", true)
	state.call("set_flag", "ch02.after_choice", true)
	state.call("set_flag", "ch02.helped_after", true)
	state.call("set_flag", "ch02.fuel_delivered", false)
	hud_stage = objective.stage()
	_check(String(hud_stage.get("id", "")) == "fuel", "留下善后时任务变成接应急燃料")
	state.call("set_flag", "ch02.fuel_delivered", true)
	hud_stage = objective.stage()
	_check(String(hud_stage.get("id", "")) != "fuel", "接完燃料后这一段收掉")

	# 5) 千席宴炉的侧阀：平时扳不动，过载时才扳得动
	var blocks_node: Node = scene.get("workshop_hub").get("_blocks")
	_check(blocks_node != null, "运输站/主炉区块已建好")
	if blocks_node != null:
		# 分步指引：三个阀里只亮最近的一个，关掉后换下一个
		var transport_valves: Array = blocks_node.get("_valves")
		_check(transport_valves is Array and (transport_valves as Array).size() == 3,
				"运输站有三个可关的喷气阀")
		if transport_valves is Array and (transport_valves as Array).size() == 3:
			# 阀门现在有门槛：没拿扳手拧不动，1 号阀要先清守卫，2 号阀要从外侧够。
			# 这段本来只测分步指引与进度通告：先把前置补齐，再点「离玩家最近」那个阀。
			var player: Node3D = scene.get("player")
			state.call("set_flag", "ch02.wrench_taken", true)
			var line_holders = blocks_node.get("_enemies")
			if line_holders is Array and (line_holders as Array).size() > 0:
				var guard = (line_holders as Array)[0]
				if is_instance_valid(guard):
					guard.take_damage(999.0, Vector3.ZERO)
			blocks_node.call("_refresh_valve_hint")
			var lit: Array = []
			for valve in transport_valves:
				var ring = valve.get("_hint_ring")
				if ring != null and bool((ring as Node3D).visible):
					lit.append(valve)
			_check(lit.size() == 1, "三个喷气阀里只亮一个红轮（%d）" % lit.size())
			if lit.size() == 1:
				var first: Node3D = lit[0]
				# 站到这只阀的 +X 外侧，并把蒸汽相位放到停歇期
				if player != null:
					player.global_position = first.global_position + Vector3(1.4, 0.0, 0.0)
				blocks_node.set("_steam_phase", 2.5)
				first.call("interact", player)
				blocks_node.call("_refresh_valve_hint")
				var next_lit: Array = []
				for valve in transport_valves:
					var ring = valve.get("_hint_ring")
					if ring != null and bool((ring as Node3D).visible):
						next_lit.append(valve)
				_check(next_lit.size() == 1 and next_lit[0] != first,
						"关掉当前阀后红轮换到下一个")
				var notice = scene.get("_notice_label")
				var notice_text := String(notice.text) if notice != null else ""
				_check(notice_text.contains("喷气阀") and notice_text.contains("运输线"),
						"关阀通告把两个计数并成一行（%s）" % notice_text)

		var boss: Node = blocks_node.get("_boss")
		_check(boss != null, "千席宴炉本体已生成")
		var valves: Array = boss.get("_valves") if boss != null else []
		_check(valves is Array and (valves as Array).size() >= 2, "千席宴炉有两个侧阀")
		if valves is Array and (valves as Array).size() > 0:
			var v = valves[0]
			_check(String(v.call("get_prompt")).contains("扳不动"), "平时侧阀扳不动")
			boss.call("_set_valve_window", true)
			_check(String(v.call("get_prompt")).contains("关闭"), "过载时侧阀可以关")

			# 关掉之后，新一轮过载必须把灯和转轮一起复位，不能只清 closed。
			v.call("interact", null)
			var indicator = v.get("_indicator")
			_check(bool(v.get("closed")), "过载窗口里按 F 能把侧阀关上")
			boss.call("_reset_valves")
			_check(not bool(v.get("closed")), "新一轮侧阀恢复为可再次关闭")
			_check(indicator != null and indicator.material_override == v.get("_indicator_base"),
					"复位后指示灯回到橙色初始材质")
			await get_tree().process_frame
			var wheel = v.get("_wheel")
			_check(wheel == null or absf(float(wheel.rotation.z) - float(v.get("_wheel_base_z"))) < 0.001,
					"复位后转轮回到初始角度")


	# 6) 升降台只负责上升；出口是它后面那道岩壁
	var elevator: Node3D = blocks_node.get("_elevator") if blocks_node != null else null
	_check(elevator != null, "升降台还在")
	if elevator != null:
		state.call("set_flag", "ch02.boss_down", true)
		elevator.call("_unlock")
		var eprompt := String(elevator.call("get_prompt"))
		_check(eprompt.contains("乘升降台"), "解锁后升降台只是「乘它上去」（%s）" % eprompt)
		_check(not eprompt.contains("裂隙"), "升降台不再直接把人送进下一章")
	var rift: Node3D = blocks_node.get("_rift") if blocks_node != null else null
	_check(rift != null, "升降台后面有一道岩壁")
	if rift != null:
		# 前面的段落已经走完章末剧情，这两个旗标可能被写过；这条断言本意是
		# 「第一次」看岩壁的提示，先清干净再问，否则测的是上一段的状态。
		# 文案也换过一轮：旧断言认「检查」，2c390f4 之后是「调查旧线尽头的岩壁」。
		state.call("set_flag", "ch02.return_line_verified", true)
		state.call("set_flag", "ch02.rift_checked", false)
		_check(String(rift.call("get_prompt")).contains("调查"), "第一次看岩壁是「调查旧线尽头的岩壁」")
		state.call("set_flag", "ch02.rift_checked", true)
		_check(String(rift.call("get_prompt")).contains("穿过岩缝"), "检查过之后才敢穿过去")
		_check((rift as Node).get_node_or_null("RiftCrack") != null, "岩缝上有光")

	# 7) 对白里的演出标记要接上（地图 / 卸货铃 / 车撞）
	var hub: Node = scene.get("workshop_hub")
	_check(hub != null, "生活区已生成")
	if hub != null:
		state.call("set_flag", "ch02.crash", false)
		hub.call("_on_line_shown", 0, {"fx": "alarm", "text": "货车撞上卸货台。"})
		_check(bool(state.call("get_flag", "ch02.crash", false)), "旁白「货车撞上卸货台」会写进 ch02.crash")
		state.call("set_flag", "ch02.map_seen", false)
		hub.call("_on_line_shown", 0, {"fx": "map", "text": "陶陶把地图摊在车盖上。"})
		_check(bool(state.call("get_flag", "ch02.map_seen", false)), "「地图摊在车盖上」会记下 map_seen")
		if map_mini != null:
			_check(map_mini.visible, "「地图摊在车盖上」只亮出右上角小图")
		if map_view != null:
			_check(not bool(map_view.call("is_open")), "摊地图不会抢全屏：玩家还在对话里")
		hub.call("_on_line_shown", 0, {"fx": "bell", "text": "高处响了一声卸货铃。"})

	# 8) 旧退货仓：地标不能画到熔岩沟外，heard 只在返程阶段亮
	#    仓体原点 ORIGIN=(-65, .58, 20)，仓体占 x -67..-60：早先的地标带了个
	#    Vector3(-19,0,0) 偏移，落点跑到 x≈-84 的熔岩沟外，玩家走到仓里也看不见。
	var old_marker: Dictionary = {}
	for m in scene.call("_ch02_map_markers"):
		if String(m.get("id", "")) == "old_return_warehouse":
			old_marker = m
	_check(not old_marker.is_empty(), "路线图上有旧退货仓库这个地标")
	if not old_marker.is_empty():
		var op: Vector3 = old_marker.get("pos", Vector3.ZERO)
		_check(op.x > -68.0 and op.x < -59.0 and absf(op.z - 20.0) < 4.0,
			"旧仓地标落在仓体范围内（%.1f, %.1f）" % [op.x, op.z])
	# 主线走到返程空车之前，玩家不该在图上看到这个名字
	var keep := {}
	for key in ["ch02.boss_down", "ch02.after_choice", "player_has_golden_fragment", "ch02.heard_old_return_warehouse"]:
		keep[key] = state.call("get_flag", key, false)
	state.call("set_flag", "ch02.heard_old_return_warehouse", false)
	state.call("set_flag", "player_has_golden_fragment", false)
	state.call("set_flag", "ch02.after_choice", false)
	state.call("set_flag", "ch02.boss_down", false)
	var early: Dictionary = _marker_by_id(scene.call("_ch02_map_markers"), "old_return_warehouse")
	_check(not bool(early.get("heard", true)), "返程空车之前，旧仓在图上还是空白")
	# 停炉 + 选过之后，任务卡进「返程空车」，这一刻才点亮
	state.call("set_flag", "ch02.boss_down", true)
	state.call("set_flag", "ch02.after_choice", true)
	var late: Dictionary = _marker_by_id(scene.call("_ch02_map_markers"), "old_return_warehouse")
	_check(bool(late.get("heard", false)), "任务进入「返程空车」后，旧仓变成「? 虚线」")
	_check(not bool(late.get("known", false)), "只靠任务点名不算去过，还没写实名")
	for key in keep:
		state.call("set_flag", key, keep[key])


func _marker_by_id(markers: Array, id: String) -> Dictionary:
	for m in markers:
		if String((m as Dictionary).get("id", "")) == id:
			return m
	return {}


func _stop_dialogue(node: Node) -> void:
	var dlg: Node = node.get("_dialogue") if "_dialogue" in node else null
	if dlg != null and is_instance_valid(dlg) and bool(dlg.call("is_playing")):
		dlg.call("stop")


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
		print("[check_ch02_story] PASS 全部通过")
		get_tree().quit(0)
	else:
		print("[check_ch02_story] FAIL %d 项：" % failures.size())
		for item in failures:
			print("  - ", item)
		get_tree().quit(1)

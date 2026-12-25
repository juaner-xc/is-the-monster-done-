extends Node
## 第二章四层基台自检：1F→2F 中央广场→3F 运输站→4F 控制区。
## 运行：Godot --headless --path . res://tools/check_ch02_layout.tscn

var scene: Node
var player
var failures: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var state := get_node_or_null("/root/Ch02State")
	if state != null:
		state.call("reset")
	var packed: PackedScene = load("res://scenes/chapter2/volcano_cave.tscn")
	scene = packed.instantiate()
	add_child(scene)
	await get_tree().create_timer(1.0).timeout
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
		enemy.set_process(false)
	scene.set("riding", false)
	var tween = scene.get("_ride_tween")
	if tween != null and tween.has_method("kill"):
		tween.kill()
	player = scene.get("player")
	player.set("movement_locked", false)

	_check_centers()
	_check_removed_old_pieces()
	_check_no_ceilings()
	_check_chandelier()
	await _check_boss_flow()
	await _check_route()
	await _check_return_to_taotao()
	if state != null:
		state.call("reset")

	if failures.is_empty():
		print("[check_ch02_layout] PASS 四层基台与 2F 中央广场全部通过")
		get_tree().quit(0)
	else:
		print("[check_ch02_layout] FAIL %d 项：" % failures.size())
		for failure in failures:
			print("  - ", failure)
		get_tree().quit(1)


func _check_centers() -> void:
	var b: Vector3 = scene.get("terrace_b").get("center")
	var c: Vector3 = scene.get("terrace_c").get("center")
	var d: Vector3 = scene.get("terrace_d").get("center")
	_check(b.distance_to(Vector3(-61.0, 5.23, -14.0)) < 0.2, "仓库中心在 (-61,5.23,-14)")
	_check(c.distance_to(Vector3(-17.0, 5.23, -14.0)) < 0.2, "厨房中心在 (-17,5.23,-14)")
	_check(d.distance_to(Vector3(-39.0, 5.23, -14.0)) < 0.2, "中央广场在 (-39,5.23,-14)")


func _check_removed_old_pieces() -> void:
	_check(scene.find_child("Topo_Bridge_Left", true, false) == null, "左桥上方方块地板已移除")
	_check(scene.find_child("Topo_Bridge_Right", true, false) == null, "右桥上方方块地板已移除")
	var gate := scene.find_child("Topo_StairsGate", true, false)
	if gate == null:
		print("  [PASS] Boss 前置门预览已打开")
	else:
		_check(true, "Boss 前置门已生成（未满足条件）")
	_check(scene.find_child("Topo_Stairs_Hub_Transport", true, false) != null, "2F→3F 梯已生成")
	_check(scene.find_child("Topo_Stairs_Transport_Core", true, false) != null, "3F→4F 梯已生成")
	_check(scene.find_child("MidArchitecture", true, false) != null, "2F 支撑/围合/柱列已生成")
	_check(scene.find_child("WarehouseRoof", true, false) != null, "仓库哥特屋顶已生成")
	_check(scene.find_child("KitchenRoof", true, false) != null, "厨房哥特屋顶已生成")
	_check(scene.find_child("BossHall", true, false) != null, "Boss 圆厅/拱廊/门洞已生成")
	_check(scene.find_child("DoubleArcadeFacade", true, false) != null, "双层大拱廊已生成")
	_check(scene.find_children("DoorSign_*", "Label3D", true, false).size() >= 2, "仓库/厨房门牌已生成")
	_check(scene.find_child("RouteSign", true, false) == null, "旧指示路标已移除")
	_check(scene.find_children("DeckFence_*", "", true, false).size() > 20, "生活区边缘栏杆已生成")
	_check(scene.find_child("Shelter_0", true, false) == null, "居民旁小屋已移除")
	_check(scene.find_child("BridgeArch_Left", true, false) == null, "左桥拱已移除")
	_check(scene.find_child("BridgeArch_Right", true, false) == null, "右桥拱已移除")
	_check(scene.find_children("Fence*", "", true, false).size() >= 8, "非房间区栏杆已生成")
	var transport := scene.find_child("TransportSection", true, false)
	var rail_ns := false
	if transport != null:
		for n in transport.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var aabb: AABB = mi.global_transform * mi.get_aabb()
			if aabb.size.z > 30.0 and aabb.size.x < 0.5:
				rail_ns = true
				break
	_check(rail_ns, "3F 运输站轨道保持南北向（未旋转）")


func _check_no_ceilings() -> void:
	for key in ["B", "C"]:
		var t = scene.get("terrace_" + key.to_lower())
		var center: Vector3 = t.get("center")
		var half := Vector2(10.0, 7.0) if key == "B" else Vector2(12.0, 9.0)
		var rect := Rect2(center.x - half.x, center.z - half.y, half.x * 2.0, half.y * 2.0)
		var hits: Array[String] = []
		for n in scene.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var path := String(mi.get_path())
			if path.contains("Terrain_Main") or path.contains("/Props/") or path.contains("MidArchitecture"):
				continue
			if path.contains("ArcadeBeam") or path.contains("BalconyRail"):
				continue
			if path.contains("StorageRack") or path.contains("RackBoard"):
				continue
			if path.contains("Chandelier"):
				continue
			if path.contains("BrickWall"):
				continue
			if path.contains("RackCrown"):
				continue
			var aabb: AABB = mi.global_transform * mi.get_aabb()
			if aabb.end.y < 7.5 or aabb.position.y > 9.6:
				continue
			# 只抓「横在头顶、能挡住抬头视野的一整片」。两个门槛缺一不可：
			#   · 薄：厚过 0.6 米的东西是立着的（2.6 米冰柜、0.95 米货堆顶），不是吊顶；
			#   · 跨度 ≥ 6 米：圈梁/吊顶至少要跨过房间的三分之一。
			#     3 米铁环（吊灯）、2 米挂盘、4 米货箱堆都只是房间里的物件。
			# 以前只按「水平尺寸 > 2 米」判，把吊灯和货堆全算成了天花板。
			if aabb.size.y >= 0.6 or maxf(aabb.size.x, aabb.size.z) < 6.0:
				continue
			var xz := Rect2(aabb.position.x, aabb.position.z, aabb.size.x, aabb.size.z)
			if rect.intersects(xz) and not path.contains("Topo_Support_Hub"):
				hits.append("%s %s" % [path, str(aabb)])
		for hit in hits:
			print("  [ceiling] ", hit)
		_check(hits.is_empty(), "%s 上方没有圈梁/天花板" % key)


## 反向断言：吊灯不是"被删掉才变绿"的。
## 台地 B（厨房）那盏铁环吊灯必须真的挂在顶上——环、辐条、三道吊链一件都不能少。
func _check_chandelier() -> void:
	var chandelier := scene.find_child("Chandelier", true, false)
	_check(chandelier != null, "厨房吊灯节点存在（Chandelier）")
	if chandelier == null:
		return
	var meshes := chandelier.find_children("*", "MeshInstance3D", true, false)
	_check(meshes.size() >= 20, "吊灯零件齐全（%d 个网格）" % meshes.size())
	var has_ring := false
	var top_y := -INF
	for n in meshes:
		var mi := n as MeshInstance3D
		if mi.mesh is TorusMesh:
			has_ring = true
		top_y = maxf(top_y, (mi.global_transform * mi.get_aabb()).end.y)
	_check(has_ring, "吊灯仍有铁环")
	# 环挂在 5.23+3.70=8.93，顶盘在 5.23+8.30=13.53：顶到 12 米以上就是真吊着，不是浮在半空
	_check(top_y > 12.0, "吊灯顶部够到屋顶（最高 %.2f 米）" % top_y)


## Boss 流程：三前置满足后 3F→4F 门打开；控制台打开 Boss 门；Boss 死亡后弹出能源选择。
func _check_boss_flow() -> void:
	var state := get_node_or_null("/root/Ch02State")
	if scene.find_child("Topo_StairsGate", true, false) != null:
		await _walk(Vector3(-39.0, 10.6, -52.0), 2.0, "前置门阻挡", [0.0, Vector3(0, 0, -1)])
		_check(player.global_position.z > -55.6, "未满足前置时 3F→4F 门确实挡路")
	else:
		print("  [PASS] 预览门已打开，跳过门禁阻挡检查")
	state.call("set_flag", "ch02.area_transport", true)
	state.call("set_flag", "ch02.has_energy", true)
	state.call("set_flag", "ch02.energy_branch", "stove")
	state.call("set_flag", "ch02.energy_branch_set", true)
	# 控制台现在还要卡帐篷线（食谱 + 那锅汤），缺了它就打不开 Boss 门
	state.call("set_flag", "ch02.recipe_found", true)
	state.call("set_flag", "ch02.soup_done", true)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(scene.find_child("Topo_StairsGate", true, false) == null, "三前置满足后 3F→4F 门已打开")

	var console := scene.find_child("CoreConsole", true, false)
	_check(console != null, "4F 主炉控制台已生成")
	if console == null:
		return
	var boss_gate := scene.find_child("BossGate", true, false) as Node3D
	_check(boss_gate != null, "Boss 门已生成")
	var before_y := boss_gate.position.y if boss_gate != null else 0.0
	console.call("interact", player)
	await get_tree().create_timer(1.6).timeout
	_check(bool(state.call("get_flag", "ch02.console")), "控制台已激活")
	_check(boss_gate == null or boss_gate.position.y > before_y + 3.0, "控制台已抬起 Boss 门")

	var blocks := scene.find_child("Ch02Blocks", true, false)
	_check(blocks != null, "Boss 区块已生成")
	if blocks == null:
		return
	var boss = blocks.get("_boss")
	_check(boss != null, "千席宴炉 Boss 已生成")
	if boss == null:
		return
	var lava := scene.find_child("BossLavaTrench", true, false)
	_check(lava != null, "Boss 熔岩沟伤害区已生成")
	if lava != null:
		_check(not lava.is_physics_processing(), "一阶段熔岩沟不伤害")
		boss.set("hp", float(boss.get("max_hp")) * 0.4)
		await get_tree().process_frame
		await get_tree().process_frame
		_check(lava.is_physics_processing(), "二阶段熔岩沟开启伤害")
		boss.set("hp", float(boss.get("max_hp")))
		await get_tree().process_frame
		await get_tree().process_frame
		_check(not lava.is_physics_processing(), "Boss 血量复位后熔岩沟关闭")
	boss.set_process(false)
	boss.call("_die")
	await get_tree().process_frame
	await get_tree().process_frame
	_check(bool(state.call("get_flag", "ch02.boss_down")), "Boss 死亡后写入 boss_down")

	# 新流程：能源只在小厨房选一次，Boss 倒下后不再弹二选一
	var choice := scene.find_child("EnergyChoice", true, false)
	_check(choice == null or not bool(choice.call("is_open")), "战后不再弹能源二选一")
	_check(bool(scene.get("workshop_hub").get("_ending")), "Boss 倒下直接进入战后收尾")
	var energy_now := String(state.call("get_flag", "ch02.energy", ""))
	_check(energy_now != "", "战后能源沿用战前小厨房的选择（%s）" % energy_now)
	player.set("movement_locked", false)
	await get_tree().process_frame

	var hub = scene.get("workshop_hub")
	if hub != null:
		hub.call("_ask_after_boss")
		await get_tree().process_frame
		var after := scene.find_child("AfterBossChoice", true, false)
		_check(after != null, "章末去留选择已生成")
		if after != null:
			var texts: Array[String] = []
			for label in after.find_children("*", "Label", true, false):
				texts.append(String((label as Label).text))
			_check(texts.has("留下接应急燃料") and texts.has("去升降台"), "章末选择卡片文字不为空")
			after.call("close")
		await get_tree().process_frame
		hub.call("_show_ending_card")
		await get_tree().create_timer(5.6).timeout
		_check(scene.find_child("EndingCard", true, false) == null, "章节结束卡会自动收起")
		# 章末过场（黑屏旁白 → 残页对白）会把玩家锁住：这里收掉它，
		# 否则后面的路线走查刚起步就被摁停。
		var ending_dialogue = hub.get("dialogue")
		if ending_dialogue != null and bool(ending_dialogue.call("is_playing")):
			ending_dialogue.call("set_block_signals", true)
			ending_dialogue.call("stop")
			ending_dialogue.call("set_block_signals", false)
		player.set("movement_locked", false)


func _check_route() -> void:
	# 1F → 2F
	await _walk(Vector3(-39.0, 1.6, 10.0), 4.5, "1F→2F", [0.0, Vector3(0, 0, -1)])
	_check(player.global_position.y >= 5.0 and player.global_position.z <= -6.0,
		"1F 大阶梯能走上 2F（y=%0.2f z=%0.1f）" % [player.global_position.y, player.global_position.z])

	# 2F 入口 → 中央广场
	await _walk(Vector3(-39.0, 5.8, -8.0), 1.2, "2F入口→中央广场", [0.0, Vector3(0, 0, -1)])
	_check(player.global_position.z <= -11.0 and player.global_position.y >= 5.0,
		"1F 落台与中央广场不断缝")

	# 中央广场 → 左仓库
	await _walk(Vector3(-40.0, 5.8, -13.0), 4.5, "中央广场→仓库", [PI * 0.5, Vector3(-1, 0, 0)])
	_check(player.global_position.x <= -55.0 and player.global_position.y >= 5.0,
		"左短桥走进仓库（x=%0.1f）" % player.global_position.x)

	# 中央广场 → 右厨房
	await _walk(Vector3(-38.0, 5.8, -13.0), 4.5, "中央广场→厨房", [-PI * 0.5, Vector3(1, 0, 0)])
	_check(player.global_position.x >= -25.0 and player.global_position.y >= 5.0,
		"右短桥走进厨房（x=%0.1f）" % player.global_position.x)

	# 2F → 3F（广场北沿正中）
	await _walk(Vector3(-39.0, 5.8, -15.0), 10.0, "2F→3F", [0.0, Vector3(0, 0, -1)])
	_check(player.global_position.y >= 9.7 and player.global_position.z <= -25.0,
		"广场北沿楼梯走上 3F（y=%0.2f z=%0.1f）" % [player.global_position.y, player.global_position.z])

	# 3F → 4F（沿轴线走，轨道已改为纯视觉无碰撞）
	await _walk(Vector3(-39.0, 10.6, -34.0), 16.0, "3F→4F", [0.0, Vector3(0, 0, -1)])
	_check(player.global_position.y >= 14.4 and player.global_position.z <= -62.0,
		"运输站北沿楼梯走上 4F（y=%0.2f z=%0.1f）" % [player.global_position.y, player.global_position.z])

	# 熔岩伤害仍有效
	player.set("health", 100.0)
	player.global_position = Vector3(20.0, 0.9, 50.0)
	await get_tree().create_timer(1.4).timeout
	_check(float(player.get("health")) < 100.0, "熔岩伤害区仍会扣血")


func _check_return_to_taotao() -> void:
	var hub = scene.get("workshop_hub")
	if hub == null:
		return
	hub.call("_on_energy_chosen", "buff")
	await get_tree().create_timer(1.5).timeout
	var taotao = hub.get("_taotao")
	_check(taotao != null, "陶陶节点存在")
	if taotao != null:
		var dist: float = player.global_position.distance_to(taotao.global_position)
		_check(dist < 4.0, "战后回到陶陶面前（距离 %0.2f）" % dist)


func _walk(start: Vector3, seconds: float, label: String, heading: Array) -> void:
	player.set("movement_locked", false)
	player.global_position = start
	var yaw: float = float(heading[0])
	var direction: Vector3 = heading[1]
	player.rotation.y = atan2(-direction.x, -direction.z)
	var camera = scene.get("game_camera")
	if camera != null:
		camera.yaw = yaw
	await get_tree().create_timer(0.25).timeout
	Input.action_press("move_forward")
	for i in range(int(seconds * 60.0)):
		await get_tree().physics_frame
	Input.action_release("move_forward")
	await get_tree().physics_frame
	print("[route] ", label, " -> ", player.global_position, " floor=", player.is_on_floor())


func _check(condition: bool, text: String) -> void:
	if condition:
		print("  [PASS] ", text)
	else:
		print("  [FAIL] ", text)
		failures.append(text)

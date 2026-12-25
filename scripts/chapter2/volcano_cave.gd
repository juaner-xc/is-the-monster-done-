extends Node3D
## 第二章火山洞窟主控：当前阶段只做「纯场景」——生成玩家、相机与 HUD。
## 食材拾取、背包与料理台已按需求移除（脚本保留在 scripts/chapter2 下，恢复时接回即可）。

const TITLE_SCENE := "res://scenes/front_end.tscn"
const CavePlayerScript = preload("res://scripts/chapter2/cave_player.gd")
const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")
const CameraScript = preload("res://scripts/third_person_camera.gd")
const CaveEntranceScript = preload("res://scripts/chapter2/cave_entrance.gd")
const HEAT := preload("res://scripts/chapter2/ch02_heat_haze.gd")
const LAVA_ATMOSPHERE := preload("res://scripts/chapter2/ch02_lava_atmosphere.gd")
const CAVERN := preload("res://scripts/chapter2/ch02_cavern.gd")
const ROUTE_BASALT := preload("res://assets/chapter2/materials/mat_route_basalt.tres")
const MAT := preload("res://scripts/chapter2/ch02_materials.gd")
const OBJECTIVE_SCRIPT := preload("res://scripts/chapter2/ch02_objective.gd")
const SUPPLY_CACHE := preload("res://scripts/chapter2/ch02_supply_cache.gd")

# HUD 配色沿用第一章 hud.gd
const INK := Color("3a2418")
const CREAM := Color("fff2cf")
const MUTED := Color("b8a98c")
const PANEL_DARK := Color(0.10, 0.07, 0.05, 0.92)
const PANEL_LIGHT := Color(0.98, 0.88, 0.66, 0.96)
const ORANGE := Color("f28b2f")

## 三层台地的绝对高度（概念图口径）。所有连接件都以这三个数为准，
## 不再散落 3.6 / 7.4 / 11.2 这类魔数。
const L0_Y := 0.58
const L1_Y := 5.23
const L2_Y := 9.88
const L3_Y := 14.53
## 2F 中央广场：中央、左仓库、右厨房，短桥连接。
const MID_Z := -14.0
const KITCHEN_CENTER := Vector3(-17.0, L1_Y, MID_Z)
const WAREHOUSE_CENTER := Vector3(-61.0, L1_Y, MID_Z)
const HUB_MID_CENTER := Vector3(-39.0, L1_Y, MID_Z)
## 2F → 3F 梯在广场北沿正中；3F → 4F 梯在运输站北沿。
const STAIR_HUB_X := -39.0
const STAIR_HUB_Z := -18.0
const STAIR_CORE_X := -39.0
const STAIR_CORE_Z := -56.0
## 临时预览：打开 3F→4F 前置门和 Boss 门，方便查看圆厅；确认后改回 false。
## 主炉轴线：整关沿 X=-39 向 -Z 叠层，炉口在 -Z 尽头
const AXIS_X := -39.0
## 三层石厅的庭院半宽：从轴线到拱廊内脚
const HALL_HALF := 21.0
## 入洞隧道的落点：洞口在营地南侧（+Z），朝 -Z 出洞。
## 站台顶面比营地地台高 0.37 m，矿车停在洞外站台上。
## 洞口放在生活区地台南缘（轴线处 z≈41）之外 6 m：
## 隧道与出场都退到营地外面，站台再接一段坡落回地台，营地不再被隧道切开。
const TUNNEL_MOUTH_Z := 47.0
const TUNNEL_FLOOR_Y := 0.95
## 营地原点（相对关卡的世界坐标）。隧道转向后不再从洞口推算，
## 免得抬高洞口就把整座营地跟着抬起来。
const HUB_ORIGIN := Vector3(-39.0, 0.52, 20.0)

var player: CavePlayer
var travel_backpack = preload("res://scripts/travel_kitchen.gd").new()
var game_camera: Camera3D
var _furnace_haze: MeshInstance3D
var _furnace_boss: Ch02Boss
var _furnace_heat := 2.4
var _topo_stairs_gate: Node3D
var _entry_handoff_active := false
var _meeting_after_cart := false
var _meeting_cg_layer: CanvasLayer
var _meeting_cg: Control

# ---- 入洞隧道与矿车 ----
var cave_entrance  # CaveEntrance
var cave_scatter  # CaveScatter
var workshop_hub  # Ch02WorkshopHub
var abandoned_warehouse: Node3D
var magic_hud: CanvasLayer
var _location_hud
var _prompt_actor: Node3D
var _notice_tween: Tween
var _notice_queue: Array[String] = []
var _notice_active := false
var _hint_stack: VBoxContainer
@export_enum("Ember wisps", "Molten stardust") var ember_guide_style: int = 0
var _ember_guide = preload("res://scripts/chapter2/ch02_ember_guide.gd").new()
var low_zone  # Ch02LowZone
var terrace_d  # Ch02TerraceD
var terrace_c  # Ch02TerraceC
var terrace_b  # Ch02TerraceB
var volcano_terraces  # Ch02VolcanoTerraces
var minecart: Node3D
var riding := false
var cart_forward := Vector3.RIGHT
## 玩家在矿车内的脚底高度（相对轨面）
var cart_rider_height := 0.6
## 滑出隧道的时间：慢起步、匀速、收尾，给「洞口那点光逐渐铺开成大厅」留出节奏
const RIDE_SECONDS := 5.4
var _ride_tween: Tween
## 滑行期间的车轮声：一段循环播到底，车停稳后淡出
var _cart_roll: AudioStreamPlayer3D
var _ride_hint: PanelContainer
var _fade_rect: ColorRect

var _prompt_label: Label
var _prompt_panel: PanelContainer
var _notice_label: Label
var _notice_panel: PanelContainer
## 岩浆外移时需要避让的区域（隧道走廊）
var _lava_blocks: Array = []
var objective_hud: Control
## 展开的大图（按 M）
var map_view: Control
## 右上角常驻小图（半透明）
var map_mini: Control
var tent_marker: Node3D
var _map_marker_points: Array = []
var _map_refresh_t := 0.0


func _ready() -> void:
	RunState.select_chapter("second")
	# A legacy chapter-two save that already finished farewell receives the newly added equipment once.
	if Ch02State.has("ch02.farewell_done"):
		RunState.collect_gear("ember_lantern")
		if not RunState.has_item("ch02_repair_lamp"):
			RunState.give_item("ch02_repair_lamp")
	RunState.save_progress()
	_start_chapter_bgm()
	_entry_handoff_active = CinematicFlow.from_film
	# 影片只负责抵达，餐车问路后才开放运输线。兼容旧版影片提前写入的标记。
	if Ch02State.has("met_taotao") and not Ch02State.has("ch02.crash") and not Ch02State.has("ch02.area_transport") and not Ch02State.has("ch02.energy_branch_set") and not Ch02State.has("ch02.boss_down"):
		Ch02State.set_flag("met_taotao", false)
	if (Ch02State.has("met_taotao") or Ch02State.has("ch02.area_transport") or Ch02State.has("ch02.boss_down")) and not Ch02State.has("magic_communicator_unlocked"):
		Ch02State.unlock_magic_communicator()
	# The first arrival always starts in the minecart, then plays the meeting CG.
	# chapter2_film.tscn redirects here; it no longer plays on its own.
	_meeting_after_cart = not Ch02State.has("met_taotao") and not Ch02State.has("ch02.area_transport") and not Ch02State.has("ch02.boss_down")
	if CinematicFlow.has_meta("skip_minecart_intro"):
		CinematicFlow.remove_meta("skip_minecart_intro")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ensure_input_actions()
	_brighten_cave()
	_build_entrance()
	_spawn_player()
	add_child(travel_backpack)
	travel_backpack.setup(self, 2)
	_build_workshop_hub()
	_build_low_zone()
	_build_terrace_d()
	_build_terrace_c()
	_build_terrace_b()
	_build_ch02_tent()
	_clear_props_in_built_areas()
	_build_volcano_terraces()
	_clear_route_blockers()
	_push_lava_to_edge()
	_build_scatter()
	_build_atmosphere()
	_apply_three_layer_topology()
	# 食材要等三层拓扑把运输站整段挪到位，才能按世界坐标摆
	_build_route_ingredients()
	# 帐篷挂在栈道上，而栈道要等三层拓扑才挪到位——所以位置在这之后再钉一次
	_place_ch02_tent()
	_build_topology_zones()
	# 指示灯要等三层拓扑把石阶挪到位才能钉坐标
	_build_route_guides()
	_bind_merged_characters()
	_build_furnace_city_backdrop()
	_build_volcanic_ground()
	_restage_courtyard()
	_build_hall_shell()
	# 陶陶的落位必须等到这里：_build_terrace_d 建的时候 taotao_spot 还是旧坐标
	# （三层拓扑在 _apply_three_layer_topology 里才把台地 D 挪到位），
	# 那时候放人她会站在原地、离工位五十多米。
	_restore_taotao_on_load()
	_configure_render_budget()
	# 主炉是整关的视觉地标，它的灯必须在大雾里也照得到，所以放在
	# 渲染预算（距离淡出）之后再建，避免被 24 m 淡出掐掉。
	_build_main_furnace()
	_build_boss_boiler()
	_build_axis_banners()
	_build_abandoned_warehouse()
	_build_hud()
	magic_hud = preload("res://scripts/magic_journey_hud.gd").new()
	magic_hud.setup(self, Vector2(26, 128), Color("cd9d65"), _can_show_magic_choice,
			func() -> bool: return not riding and not _entry_handoff_active, 2)
	magic_hud.meter.reparent(player.status_stack, false)
	magic_hud.meter.use_snow_row()
	magic_hud._refresh()
	preload("res://scripts/hud.gd").make_status_mouse_transparent(player.status_frame)
	# 波形先算好：14 个配方（含 12 秒底噪）一次算完，免得第一次触发时卡顿
	AUDIO.prewarm()
	# 熔岩底噪跟着整关走，从 -26dB 淡到 -18dB
	AUDIO.spawn_ambience(self)
	_build_ch02_overlays()
	_ember_guide.name = "EmberGuide"
	_ember_guide.guide_style = ember_guide_style
	_ember_guide.setup(self)
	add_child(_ember_guide)
	# 淡入要等 HUD 建好（黑场图层在 HUD 里）才能启动
	if riding:
		_play_entry_fade()
		if not _meeting_after_cart:
			_show_ride_hint()
		if CinematicFlow.hold.visible:
			CinematicFlow.dissolve_hold(0.6)
		if CinematicFlow.curtain.modulate.a > 0.01:
			CinematicFlow.reveal(0.6)
	else:
		if _entry_handoff_active:
			_finish_meeting_entry.call_deferred()
		elif _meeting_after_cart:
			_start_meeting_cg.call_deferred()
		elif CinematicFlow.hold.visible:
			CinematicFlow.dissolve_hold(CinematicFlow.hold_dissolve)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("ch02_heat_player", Vector4.ZERO)


## 第二章的骨架：沿主路把火山石台地一层层垒起来。
## 生活区、台地 D/C/B 和运输站都保持原位，只补它们背后的建筑体量。
## 台地群全部用 MultiMesh 合批，不往场景里塞几千个 MeshInstance。
func _build_volcano_terraces() -> void:
	if workshop_hub == null:
		return
	var blocks = workshop_hub.get("_blocks")
	if blocks == null:
		return
	var script: Script = load("res://scripts/chapter2/ch02_volcano_terraces.gd") as Script
	if script == null:
		return
	var route_origin: Vector3 = blocks.get("origin")
	if route_origin == Vector3.ZERO:
		return
	volcano_terraces = script.new()
	volcano_terraces.name = "VolcanoTerraces"
	add_child(volcano_terraces)
	volcano_terraces.setup(route_origin, true)


## 第二章的区块是建在地台之上的。场景里手工摆的枯树不归散布系统管，
## 排除区对它们无效，只能按位置在运行时清掉。
func _clear_props_in_built_areas() -> void:
	var zones := [
		Rect2(-54.0, 2.0, 42.0, 36.0),    # 生活区地台
		Rect2(-76.0, -24.0, 74.0, 20.0),  # 2F 中央广场 + 仓库/厨房
		Rect2(-59.0, -63.0, 40.0, 38.0),  # 3F 运输站
		Rect2(-61.0, -119.0, 42.0, 58.0), # 4F 控制区 + 宴炉 + 主炉
		Rect2(-38.0, 38.0, 110.0, 58.0),  # 南侧四层台地与熔岩湖
		Rect2(-38.0, -52.0, 110.0, 44.0), # 北侧四层台地与熔岩湖
		Rect2(18.0, -10.0, 60.0, 12.0),   # 北湖东段的岸边
		Rect2(98.0, -20.0, 50.0, 60.0),   # 主炉背后的祭坛退台
		Rect2(-100.0, 10.0, 41.0, 29.0),  # 旧退货仓库与熔岩沟
		Rect2(-52.0, 22.0, 26.0, 52.0),   # 入洞隧道与洞外站台
	]
	for group_name in ["DeadTrees", "Props"]:
		var holder := find_child(group_name, true, false)
		if holder == null:
			continue
		for child in holder.get_children():
			var node := child as Node3D
			if node == null:
				continue
			var xz := Vector2(node.global_position.x, node.global_position.z)
			for zone in zones:
				if zone.has_point(xz):
					node.queue_free()
					break


## 第二章第一块：生活区。停靠在运输道出口的东侧，玩家一下矿车就正对它。
## 只通过 docked / bind_host 两个口子接线，生活区内部不反过来依赖这里。
func _build_workshop_hub() -> void:
	var hub_script: Script = load("res://scripts/chapter2/ch02_workshop_hub.gd") as Script
	if hub_script == null or cave_entrance == null:
		return
	workshop_hub = hub_script.new()
	workshop_hub.name = "WorkshopHub"
	workshop_hub.docked = true
	# 营地原点固定，不从洞口推算：隧道转向抬高洞口时营地不能跟着浮起来。
	workshop_hub.position = HUB_ORIGIN
	var zone_low := get_node_or_null("Zone_Lower_Entrance")
	if zone_low != null:
		zone_low.add_child(workshop_hub)
	else:
		add_child(workshop_hub)
	workshop_hub.bind_host(player, game_camera)


## 生活区灰烬、近场岩浆光和隧道补光。
func _build_atmosphere() -> void:
	_build_ash()
	_build_lava_glow()
	_raise_ceiling_props()
	_build_tunnel_fill()


## 主路每个功能区入口的路线牌：石柱 + 金属牌 + 发光文字。
## 全部挂在轴线西侧（X-5.5），不挡中央行走带。
func _build_route_signs() -> void:
	if workshop_hub == null:
		return
	var blocks = workshop_hub.get("_blocks")
	if blocks == null:
		return
	var sx := AXIS_X - 5.5
	_add_route_sign(Vector3(sx, L0_Y, 2.0), 5.0, "运输站  ↑", "中央大阶梯 · 18 级")
	_add_route_sign(Vector3(sx, L1_Y, -12.0), 3.6, "← 备用小厨房    原料仓库 →", "B 台地 / C 台地 · D 平台")
	_add_route_sign(Vector3(sx, L1_Y, -46.0), 3.6, "主炉广场  ↑", "关阀 · 清怪")
	_add_route_sign(Vector3(sx, L2_Y, -60.0), 3.6, "主炉控制区", "控制台 · 三道阀")
	_add_route_sign(Vector3(sx, L2_Y, -82.0), 3.6, "千席宴炉  →", "Boss 场")
	_add_route_sign(Vector3(AXIS_X + 6.0, L2_Y, -104.0), 3.6, "主炉之巅  ↑", "祭坛石阶")


## 按手绘三层拓扑，把旧四台地内容搬到新坐标：
## 低层圆盘 → 中层枢纽(-39,-14) → 上运输站(-39,-38) → 顶层Boss(-39,-84)。
func _apply_three_layer_topology() -> void:
	if workshop_hub == null:
		return
	var blocks = workshop_hub.get("_blocks")
	if blocks == null:
		return
	_topo_hide_old(blocks)
	var stone := StandardMaterial3D.new()
	# 主路石材：冷蓝灰 + 三平面石纹。原来是 0.36 的暖灰、还带 0.65 的自发光，
	# 在暖环境光下整段阶梯和台面发白，是「白模」观感的主要来源。
	stone.albedo_color = Color(0.215, 0.225, 0.25)
	var walk_rock := load("res://assets/chapter2/textures/rock_diffuse.png") as Texture2D
	if walk_rock != null:
		stone.albedo_texture = walk_rock
		stone.uv1_triplanar = true
		stone.uv1_world_triplanar = true
		stone.uv1_scale = Vector3(0.38, 0.38, 0.38)
	stone.cull_mode = BaseMaterial3D.CULL_DISABLED
	stone.emission_enabled = true
	stone.emission = Color(0.05, 0.055, 0.075)
	stone.emission_energy_multiplier = 0.18
	stone.roughness = 0.96

	# 2F（L1）：中央广场居中，左仓库、右厨房，台面直接搭接。
	_topo_move_terrace(terrace_d, HUB_MID_CENTER)
	_topo_move_terrace(terrace_b, WAREHOUSE_CENTER)
	_topo_move_terrace(terrace_c, KITCHEN_CENTER)
	_topo_deck_overlay(HUB_MID_CENTER, Vector2(20.0, 16.0))
	_topo_deck_overlay(WAREHOUSE_CENTER, Vector2(26.0, 16.0))
	_topo_deck_overlay(KITCHEN_CENTER, Vector2(28.0, 20.0))
	_mid_support(HUB_MID_CENTER, Vector2(20.0, 16.0), stone, "Topo_Support_Hub", false)
	_mid_support(WAREHOUSE_CENTER, Vector2(26.0, 16.0), stone, "Topo_Support_Warehouse", false)
	_mid_support(KITCHEN_CENTER, Vector2(28.0, 20.0), stone, "Topo_Support_Kitchen", false)

	# L0 → L1：中央大阶梯。梯顶比 2F 地面高 0.4m，直接落回台面。
	_topo_stairs(Vector3(AXIS_X, L0_Y, 1.0), L1_Y - L0_Y + 0.4, 6.0, ROUTE_BASALT, "Topo_Stairs_Low_Hub")
	_mid_bridge(Vector3(AXIS_X, L1_Y, -9.0), Vector3(6.4, 0.4, 4.8), ROUTE_BASALT, "Topo_Landing_L1")

	# 运输站/控制区/宴炉：整段北移并上移，x 对齐主炉轴线
	_topo_move_section(blocks.get("_transport_section"), Vector3(-55.5, 0.0, -64.0))
	_topo_move_section(blocks.get("_core_section"), Vector3(-89.5, 0.0, -94.0))
	_topo_move_section(blocks.get("_boss_section"), Vector3(-123.5, 0.0, -122.0))

	# 2F → 3F：广场北沿正中上运输站
	_topo_stairs(Vector3(STAIR_HUB_X, L1_Y, STAIR_HUB_Z), L2_Y - L1_Y + 0.4, 6.0, ROUTE_BASALT, "Topo_Stairs_Hub_Transport")
	_mid_bridge(Vector3(STAIR_HUB_X, L2_Y, -26.0), Vector3(6.4, 0.4, 1.6), ROUTE_BASALT, "Topo_Landing_L2")
	# 3F → 4F：运输站北沿上控制区
	_topo_stairs(Vector3(STAIR_CORE_X, L2_Y, STAIR_CORE_Z), L3_Y - L2_Y + 0.4, 6.0, ROUTE_BASALT, "Topo_Stairs_Transport_Core")
	_mid_bridge(Vector3(STAIR_CORE_X, L3_Y, -65.0), Vector3(6.4, 0.4, 2.8), ROUTE_BASALT, "Topo_Landing_L3")
	_mid_bridge(Vector3(AXIS_X, L3_Y - 0.01, -85.6), Vector3(12.0, 0.4, 3.2), ROUTE_BASALT, "Topo_Seam_Boss")
	_build_topo_stairs_gate()
	_build_mid_architecture(stone)
	_build_transport_pipe()
	call_deferred("_clean_south_block_row")


## 2F 的支撑、房间围合、屋顶、桥拱、柱列与栏杆。
func _build_mid_architecture(mat: Material) -> void:
	var script: Script = load("res://scripts/chapter2/ch02_mid_architecture.gd") as Script
	if script == null:
		return
	var node: Node3D = script.new()
	node.name = "MidArchitecture"
	add_child(node)
	node.call("setup", self, mat)


## 生活区南沿遗留的一排低矮方块（旧台阶/墙垛残件），玩家一直问“怎么删不掉”。
## 它们挂在关卡根节点下，不在 WorkshopHub 里，所以按位置清掉。
func _clean_south_block_row() -> void:
	for child in get_children():
		if not (child is MeshInstance3D):
			continue
		var mi := child as MeshInstance3D
		if not (mi.mesh is BoxMesh):
			continue
		var box := mi.mesh as BoxMesh
		if box.size.y > 1.6:
			continue
		var p := mi.global_position
		if p.z > 26.0 and p.z < 28.5 and p.x > -50.0 and p.x < -18.0:
			mi.queue_free()


## 生活区与运输站的古典高路灯 + 亮色旗帜。
func _build_chapter_lanterns() -> void:
	var iron := MAT.iron(Color(0.10, 0.095, 0.09))
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.62, 0.08, 0.045)
	cloth.roughness = 0.9
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.90, 0.66, 0.22)
	gold.metallic = 0.6
	gold.roughness = 0.3
	var spots := [
		[Vector3(-52.0, 0.58, 33.0), 5.4],
		[Vector3(-22.0, 0.58, 33.0), 5.4],
		[Vector3(-54.0, 9.88, -36.0), 4.8],
		[Vector3(-24.0, 9.88, -36.0), 4.8],
	]
	for spec in spots:
		var base: Vector3 = spec[0]
		var h: float = spec[1]
		var post := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.12
		pm.bottom_radius = 0.20
		pm.height = h
		pm.radial_segments = 10
		post.mesh = pm
		post.position = base + Vector3(0, h * 0.5, 0)
		post.material_override = iron
		add_child(post)
		var lamp := MeshInstance3D.new()
		var lm := SphereMesh.new()
		lm.radius = 0.34
		lm.height = 0.62
		lamp.mesh = lm
		lamp.position = base + Vector3(0, h + 0.2, 0)
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color(1.0, 0.72, 0.36)
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.58, 0.22)
		glow.emission_energy_multiplier = 2.2
		lamp.material_override = glow
		add_child(lamp)
		var light := OmniLight3D.new()
		light.position = base + Vector3(0, h + 0.2, 0)
		light.light_color = Color(1.0, 0.62, 0.30)
		light.light_energy = 1.8
		light.omni_range = 12.0
		light.shadow_enabled = false
		add_child(light)
		# 亮红长旗 + 金色圆徽
		var banner := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.25, 2.8, 0.06)
		banner.mesh = bm
		banner.position = base + Vector3(0.85, h - 1.5, 0.0)
		banner.material_override = cloth
		add_child(banner)
		var emblem := MeshInstance3D.new()
		var em := CylinderMesh.new()
		em.top_radius = 0.26
		em.bottom_radius = 0.26
		em.height = 0.06
		em.radial_segments = 16
		emblem.mesh = em
		emblem.rotation.x = PI * 0.5
		emblem.position = base + Vector3(0.85, h - 1.1, 0.05)
		emblem.material_override = gold
		add_child(emblem)


## 西侧运输管：从隧道外西侧起，沿南北向绕过西侧仓库，逐层升到运输站、控制区和 Boss 厅。
## 只做视觉引导，不加碰撞，避免再次挡路。
func _build_transport_pipe() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.16, 0.15, 0.14)
	metal.metallic = 0.7
	metal.roughness = 0.38
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color(0.9, 0.18, 0.04)
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.22, 0.04)
	ember.emission_energy_multiplier = 1.8
	var path := [
		Vector3(-52.0, 1.15, 47.0),
		Vector3(-58.0, 1.15, 43.0),
		Vector3(-66.0, 6.4, 36.0),
		Vector3(-66.0, 6.4, 22.0),
		Vector3(-77.0, 8.0, 4.0),
		Vector3(-77.0, 8.0, -26.0),
		Vector3(-60.0, 12.6, -42.0),
		Vector3(-60.0, 12.6, -70.0),
		Vector3(-60.0, 18.0, -84.0),
		Vector3(-56.5, 18.0, -104.0),
	]
	for i in range(path.size() - 1):
		_pipe_world(path[i], path[i + 1], 0.23, metal)
	for i in range(1, path.size() - 1):
		_pipe_ball(path[i], 0.28, metal)
	for i in [2, 4, 6, 8]:
		_pipe_ball(path[i], 0.36, ember)
	# 沿线的支撑柱，让长管有落点
	for spec in [
		[Vector3(-66.0, 0.0, 36.0), 6.4],
		[Vector3(-77.0, 0.0, -10.0), 8.0],
		[Vector3(-60.0, 0.0, -52.0), 12.6],
		[Vector3(-60.0, 0.0, -88.0), 18.0],
	]:
		_pipe_world(spec[0], spec[0] + Vector3(0, spec[1], 0), 0.16, metal)
	for p in [Vector3(-69.0, 6.4, 22.0), Vector3(-69.0, 8.0, -10.0),
			Vector3(-63.0, 12.6, -52.0), Vector3(-63.0, 18.0, -88.0)]:
		var lamp := OmniLight3D.new()
		lamp.position = p + Vector3(0, 0.6, 0)
		lamp.light_color = Color(1.0, 0.42, 0.16)
		lamp.light_energy = 1.2
		lamp.omni_range = 5.0
		lamp.shadow_enabled = false
		add_child(lamp)


func _pipe_world(a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var length := a.distance_to(b)
	if length < 0.05:
		return
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = length
	var node := MeshInstance3D.new()
	node.mesh = cyl
	node.position = (a + b) * 0.5
	node.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	node.material_override = mat
	add_child(node)


func _pipe_ball(p: Vector3, radius: float, mat: Material) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	var node := MeshInstance3D.new()
	node.mesh = sphere
	node.position = p
	node.material_override = mat
	add_child(node)


## 运输站→控制区抬高栈道的前置门：仓库能源、运输站阀门、厨房分流全部完成后才打开。
func _build_topo_stairs_gate() -> void:
	if Ch02State.has("ch02.boss_down"):
		return
	var body := StaticBody3D.new()
	body.name = "Topo_StairsGate"
	body.position = Vector3(AXIS_X, L2_Y + 1.2, -55.0)
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 2.4, 0.35)
	shape.shape = box
	body.add_child(shape)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.48, 0.50, 0.52)
	metal.metallic = 0.55
	metal.roughness = 0.45
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.36, 0.37, 0.38)
	stone.roughness = 0.9
	# 门框 + 竖栅栏，不要一块实心墙
	for spec in [
		[Vector3(6.4, 0.35, 0.55), Vector3(0, 1.2, 0), stone],
		[Vector3(0.45, 2.4, 0.55), Vector3(-2.95, 0, 0), stone],
		[Vector3(0.45, 2.4, 0.55), Vector3(2.95, 0, 0), stone],
		[Vector3(6.4, 0.2, 0.55), Vector3(0, -1.1, 0), stone],
		[Vector3(6.0, 0.1, 0.16), Vector3(0, 0.55, 0.08), metal],
		[Vector3(6.0, 0.1, 0.16), Vector3(0, -0.55, 0.08), metal],
	]:
		var part := MeshInstance3D.new()
		var pmesh := BoxMesh.new()
		pmesh.size = spec[0]
		part.mesh = pmesh
		part.position = spec[1]
		part.material_override = spec[2]
		body.add_child(part)
	for i in range(9):
		var bar := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(0.1, 2.1, 0.1)
		bar.mesh = bmesh
		bar.position = Vector3(-2.4 + 0.6 * float(i), 0, 0.06)
		bar.material_override = metal
		body.add_child(bar)
	# 中央锁盘 + 三枚前置指示灯
	var lock := MeshInstance3D.new()
	var lock_mesh := CylinderMesh.new()
	lock_mesh.top_radius = 0.45
	lock_mesh.bottom_radius = 0.45
	lock_mesh.height = 0.14
	lock_mesh.radial_segments = 20
	lock.mesh = lock_mesh
	lock.rotation.x = PI * 0.5
	lock.position = Vector3(0, 0, 0.28)
	lock.material_override = metal
	body.add_child(lock)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.9, 0.25, 0.05)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.25, 0.03)
	glow_mat.emission_energy_multiplier = 2.0
	for sx in [-1.8, 0.0, 1.8]:
		var lamp := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.11
		sphere.height = 0.22
		lamp.mesh = sphere
		lamp.position = Vector3(sx, 1.12, 0.28)
		lamp.material_override = glow_mat
		body.add_child(lamp)
	var label := Label3D.new()
	label.text = "先修复运输站并查看厨房记录"
	label.font_size = 48
	label.modulate = Color(1.0, 0.62, 0.30)
	label.position = Vector3(0, 1.55, 0.0)
	body.add_child(label)
	# 门两侧萤石路灯：灰色石柱 + 冷蓝晶体 + 发光
	var lamp_stone := StandardMaterial3D.new()
	lamp_stone.albedo_color = Color(0.34, 0.35, 0.36)
	lamp_stone.roughness = 0.85
	for sx in [-3.6, 3.6]:
		var post := MeshInstance3D.new()
		var pmesh := CylinderMesh.new()
		pmesh.top_radius = 0.12
		pmesh.bottom_radius = 0.18
		pmesh.height = 2.0
		post.mesh = pmesh
		post.position = Vector3(sx, -0.2, 0.0)
		post.material_override = lamp_stone
		body.add_child(post)
		var crystal := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = 0.24
		cm.height = 0.5
		crystal.mesh = cm
		crystal.position = Vector3(sx, 0.95, 0.0)
		var cglow := StandardMaterial3D.new()
		cglow.albedo_color = Color(0.45, 0.75, 0.95)
		cglow.emission_enabled = true
		cglow.emission = Color(0.35, 0.7, 1.0)
		cglow.emission_energy_multiplier = 1.8
		crystal.material_override = cglow
		body.add_child(crystal)
		var light := OmniLight3D.new()
		light.position = Vector3(sx, 1.0, 0.4)
		light.light_color = Color(0.35, 0.65, 1.0)
		light.light_energy = 1.4
		light.omni_range = 6.0
		light.shadow_enabled = false
		body.add_child(light)
	_topo_stairs_gate = body


func _topo_hide_old(blocks: Node) -> void:
	if volcano_terraces != null:
		for ch in volcano_terraces.get_children():
			# 旧台地有一部分台阶/栏杆是直接挂在 VolcanoTerraces 下的散 Mesh，
			# 不按名字分组；统一隐藏，避免留下通往空中的旧楼梯。
			if ch is MeshInstance3D:
				(ch as MeshInstance3D).visible = false
				continue
			var n := String(ch.name)
			if n.begins_with("South_") or n.begins_with("North_") \
					or n.begins_with("TransportPlinth") or n.begins_with("CorePlinth") \
					or n.begins_with("BossPlinth") or n.begins_with("Bridge_") \
					or n.begins_with("Stair") or n.begins_with("SkyBridge") \
					or n.begins_with("Gallery") or n.begins_with("Great") \
					or n.begins_with("Terrace") \
					or n.begins_with("CorridorGate"):
				(ch as Node3D).visible = false
				_topo_disable_collision(ch)
	for n in find_children("*", "Node3D", true, false):
		var nm := String(n.name)
		if nm.begins_with("StairLanding") or nm.begins_with("RouteSign"):
			(n as Node3D).visible = false
			_topo_disable_collision(n)
	for n in blocks.get_children():
		if n is MeshInstance3D:
			# 旧运输坡道的踏步/栏杆是直接挂在 Ch02Blocks 下的散 Mesh
			(n as MeshInstance3D).visible = false
			continue
		if String(n.name).begins_with("Ramp_"):
			(n as Node3D).visible = false
			_topo_disable_collision(n)


func _topo_disable_collision(node: Node) -> void:
	if node is StaticBody3D:
		(node as StaticBody3D).collision_layer = 0
	if node is Area3D:
		(node as Area3D).collision_layer = 0
	for body in node.find_children("*", "StaticBody3D", true, false):
		(body as StaticBody3D).collision_layer = 0
	for body in node.find_children("*", "Area3D", true, false):
		(body as Area3D).collision_layer = 0


func _topo_move_terrace(terrace: Node, target: Vector3) -> void:
	if terrace == null:
		return
	var old: Vector3 = terrace.get("center")
	var delta: Vector3 = target - old
	(terrace as Node3D).position += delta
	terrace.set("center", target)
	_translate_actor_anchors(terrace, delta)
	for key in ["taotao_spot", "bench_spot", "junction_pos", "valve_anchor", "taotao_anchor"]:
		var value = terrace.get(key)
		if value is Vector3 and (value as Vector3).length() > 0.1:
			terrace.set(key, value + delta)


func _topo_move_section(section: Node, delta: Vector3) -> void:
	if section == null:
		return
	(section as Node3D).position += delta
	_translate_actor_anchors(section, delta)


func _translate_actor_anchors(section: Node, delta: Vector3) -> void:
	for actor in section.find_children("*", "CharacterBody3D", true, false):
		if actor is Ch02Enemy:
			actor.home += delta
			actor.bounds.position += Vector2(delta.x, delta.z)
	for actor in section.find_children("*", "StaticBody3D", true, false):
		if actor is Ch02Boss:
			actor.translate_arena(delta)


func _topo_deck_overlay(center: Vector3, size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.x + 0.1, 0.06, size.y + 0.1)
	mi.mesh = bm
	mi.material_override = ROUTE_BASALT
	mi.position = center + Vector3(0, 0.03, 0)
	add_child(mi)


func _topo_ramp(start: Vector3, run: float, rise: float, width: float,
		mat: Material, label: String, add_landing := true) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = start + Vector3(0, 0, -run * 0.5)
	add_child(body)
	var hw := width * 0.5
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = PackedVector3Array([
		Vector3(-hw, 0.0, run * 0.5), Vector3(hw, 0.0, run * 0.5),
		Vector3(-hw, 0.0, -run * 0.5), Vector3(hw, 0.0, -run * 0.5),
		Vector3(-hw, rise, -run * 0.5), Vector3(hw, rise, -run * 0.5),
	])
	var shape := CollisionShape3D.new()
	shape.shape = wedge
	body.add_child(shape)
	if add_landing:
		var landing := StaticBody3D.new()
		landing.position = start + Vector3(0, -0.15, 1.2)
		add_child(landing)
		var ls := CollisionShape3D.new()
		var lb := BoxShape3D.new()
		lb.size = Vector3(width + 1.2, 0.35, 2.8)
		ls.shape = lb
		landing.add_child(ls)
	var visual := MeshInstance3D.new()
	visual.name = label + "_Surface"
	visual.mesh = _topo_wedge_mesh(hw, run, rise)
	visual.material_override = mat
	body.add_child(visual)


## 大阶梯：碰撞用一整块楔形（走起来顺，不会被踏步边缘卡住），
## 视觉用真踏步，远处也能读出「这是上楼」。层高固定 0.26 一级。
func _topo_stairs(start: Vector3, rise: float, width: float, mat: Material,
		label: String, tread := 0.34) -> void:
	var steps := maxi(2, int(ceil(rise / 0.26)))
	var step_h := rise / float(steps)
	var run := tread * float(steps)
	var hw := width * 0.5
	var body := StaticBody3D.new()
	body.name = label
	body.position = start + Vector3(0, 0, -run * 0.5)
	add_child(body)
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = PackedVector3Array([
		Vector3(-hw, 0.0, run * 0.5), Vector3(hw, 0.0, run * 0.5),
		Vector3(-hw, 0.0, -run * 0.5), Vector3(hw, 0.0, -run * 0.5),
		Vector3(-hw, rise, -run * 0.5), Vector3(hw, rise, -run * 0.5),
	])
	var shape := CollisionShape3D.new()
	shape.shape = wedge
	body.add_child(shape)
	# 踏板必须向下补到地面：以前每级只是一块 0.3 m 厚的悬空薄板，
	# 从侧面能看见地面从整段梯子底下穿过去，读成「一截悬空的黑褐色楼梯」。
	# 现在每级都是一根从地面立到踏面的实心石柱，整段读成砌出来的石梯。
	var plinth := 0.62
	for i in range(steps):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var step_top := step_h * (float(i) + 1.0)
		bm.size = Vector3(width, step_top + plinth, tread + 0.04)
		mi.mesh = bm
		mi.material_override = mat
		mi.position = Vector3(0.0, (step_top - plinth) * 0.5,
				run * 0.5 - tread * (float(i) + 0.5))
		body.add_child(mi)
	# 两侧只留碰撞挡墙（观感上梯体已经是实心的了）。
	# 以前这里还有一排 0.9 m 的护墙板，全都是悬空薄片；换成贴坡石栏之后
	# 走近会变成一块挡住整段梯子的大斜板，所以干脆不给它可见网格。
	for side in [-1.0, 1.0]:
		var wall := StaticBody3D.new()
		wall.position = Vector3(side * (hw + 0.15), 0.0, 0.0)
		body.add_child(wall)
		var ws := CollisionShape3D.new()
		var wb := BoxShape3D.new()
		wb.size = Vector3(0.3, 0.9, run)
		ws.shape = wb
		wall.add_child(ws)
	var light := OmniLight3D.new()
	light.name = label + "_Glow"
	light.position = start + Vector3(0, 2.2, -run * 0.5)
	light.light_color = Color(1.0, 0.56, 0.28)
	light.light_energy = 1.1
	light.omni_range = 11.0
	light.shadow_enabled = false
	add_child(light)


## 与碰撞完全同形的楔形坡面，替代一排互相穿插的台阶盒子。
func _topo_wedge_mesh(hw: float, run: float, rise: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v := [
		Vector3(-hw, 0.0, run * 0.5), Vector3(hw, 0.0, run * 0.5),
		Vector3(-hw, 0.0, -run * 0.5), Vector3(hw, 0.0, -run * 0.5),
		Vector3(-hw, rise, -run * 0.5), Vector3(hw, rise, -run * 0.5),
	]
	var faces := [
		[0, 1, 5], [0, 5, 4], # 斜面
		[0, 4, 2], [1, 3, 5], # 两侧
		[2, 4, 5], [2, 5, 3], # 高端立面
		[0, 2, 3], [0, 3, 1], # 底面
	]
	for f in faces:
		for idx in f:
			st.add_vertex(v[idx])
	st.generate_normals()
	return st.commit()


## 三层拓扑的工程分区节点。先建立可查询的 Zone 容器，后续平台迁移逐步归位。
func _build_topology_zones() -> void:
	if workshop_hub == null:
		return
	var low: Vector3 = workshop_hub.global_position
	_add_topology_zone("Zone_Lower_CircleBase", Vector3(low.x, 0.6, low.z), Vector2(52.0, 42.0))
	_add_topology_zone("Zone_Mid_HubArea", Vector3(AXIS_X, L1_Y, MID_Z), Vector2(70.0, 24.0))
	_add_topology_zone("Zone_High_MainFurnace", Vector3(AXIS_X, L3_Y, -102.0), Vector2(44.0, 64.0))


func _add_topology_zone(zone_name: String, center: Vector3, size: Vector2) -> void:
	var root := get_node_or_null(zone_name) as Node3D
	if root == null:
		root = Node3D.new()
		root.name = zone_name
		root.position = center
		add_child(root)
	if not root.is_in_group("chapter2_zone"):
		root.add_to_group("chapter2_zone")
	var area := root.get_node_or_null("TopoTrigger") as Area3D
	if area == null:
		area = Area3D.new()
		area.name = "TopoTrigger"
		area.collision_layer = 0
		area.collision_mask = 0
		area.monitoring = false
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(size.x, 4.0, size.y)
		shape.shape = box
		area.add_child(shape)
		root.add_child(area)
	area.position = root.to_local(center) + Vector3(0, 2.2, 0)
	root.set_meta("topology_layer", zone_name)
	root.set_meta("footprint", Vector2(size))


func _add_route_sign(base: Vector3, board_y: float, title: String, subtitle: String,
		node_name := "RouteSign") -> void:
	var root := Node3D.new()
	root.name = node_name
	root.position = base
	add_child(root)
	# 牌面下支一根细铁柱：暗洞里一块发光的字浮在空中，读起来像调试标记
	var post_h := maxf(0.6, board_y - 0.55)
	var post := MeshInstance3D.new()
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.10, post_h, 0.10)
	post.mesh = post_mesh
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.14, 0.13, 0.12)
	post_mat.metallic = 0.55
	post_mat.roughness = 0.5
	post.material_override = post_mat
	post.position = Vector3(0.0, post_h * 0.5, 0.0)
	root.add_child(post)
	var label := Label3D.new()
	label.text = "%s\n%s" % [title, subtitle]
	label.font_size = 56
	label.pixel_size = 0.0045
	label.outline_size = 12
	label.modulate = Color(1.0, 0.90, 0.66)
	label.outline_modulate = Color(0.06, 0.03, 0.015)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, board_y, 0)
	root.add_child(label)
	var light := OmniLight3D.new()
	light.position = Vector3(0, board_y, 0)
	light.light_color = Color(1.0, 0.55, 0.25)
	light.light_energy = 0.9
	light.omni_range = 5.0
	light.shadow_enabled = false
	root.add_child(light)


## 生活区 → 运输站：热管指示灯串 + 三块导向牌。
## 主路是 X = AXIS_X 的一条直巷，分两次爬升（0.58 → 5.23 → 9.88）。
## 之前这条路只有运输站门楣上一块牌子，出了营地全靠猜方向；
## 灯柱交替立在巷子两侧、平路间隔 6 m，站口前收得更密。
func _build_route_guides() -> void:
	var root := Node3D.new()
	root.name = "RouteGuides"
	add_child(root)
	var lamps: Array[Vector3] = []
	# ① L0 地台：营地北沿走到第一段石阶脚下
	lamps.append(Vector3(AXIS_X + 2.7, L0_Y, 15.0))
	lamps.append(Vector3(AXIS_X - 2.7, L0_Y, 9.0))
	lamps.append(Vector3(AXIS_X + 2.7, L0_Y, 3.0))
	# ② 第一段石阶：底 z=1.0、顶 z=-5.8（实测楼梯包围盒），高度按层高插值
	for t in [0.30, 0.60, 0.92]:
		var f := float(t)
		var side := 1.0 if lamps.size() % 2 == 0 else -1.0
		lamps.append(Vector3(AXIS_X + 2.7 * side, lerpf(L0_Y, L1_Y, f), lerpf(1.0, -5.8, f)))
	# ③ L1 广场：走道中间要让开，灯贴到广场两侧
	lamps.append(Vector3(AXIS_X - 3.4, L1_Y, -9.5))
	lamps.append(Vector3(AXIS_X + 3.4, L1_Y, -13.0))
	lamps.append(Vector3(AXIS_X - 3.4, L1_Y, -16.5))
	# ④ 第二段石阶：底 z=-18.0、顶 z=-24.8
	for t in [0.30, 0.60, 0.92]:
		var f := float(t)
		var side := 1.0 if lamps.size() % 2 == 0 else -1.0
		lamps.append(Vector3(AXIS_X + 2.7 * side, lerpf(L1_Y, L2_Y, f), lerpf(-18.0, -24.8, f)))
	# ⑤ L2 站台口：最后两盏压在桥面内侧，站牌就在前面
	lamps.append(Vector3(AXIS_X + 2.4, L2_Y, -26.2))
	for i in lamps.size():
		_add_route_lamp(root, lamps[i], i)
	# 导向牌只给方向，不写距离数字：玩家不会去数米
	_add_route_sign(Vector3(AXIS_X - 5.0, L0_Y, 16.5), 2.7,
			"运输站  ↑", "沿指示灯往北", "RouteGuide_1")
	_add_route_sign(Vector3(AXIS_X - 5.0, L1_Y, -17.6), 2.7,
			"运输站  ↑", "再上 18 级", "RouteGuide_2")
	_add_route_sign(Vector3(AXIS_X + 4.6, L2_Y, -26.6), 2.5,
			"运输站", "站台就在前面", "RouteGuide_3")
	# 旧仓保留西侧入口，由玩家自行探索。


## 一盏热管指示灯：铁柱 + 自发光的灯头，第三盏挂一盏小灯照地面。
## 不加碰撞——灯在走道边缘，撞上去只会让跑图变别扭。
func _add_route_lamp(root: Node3D, at: Vector3, index: int) -> void:
	var lamp := Node3D.new()
	lamp.name = "RouteLamp_%d" % index
	lamp.position = at
	root.add_child(lamp)

	var post := MeshInstance3D.new()
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.045
	post_mesh.bottom_radius = 0.06
	post_mesh.height = 0.98
	post_mesh.radial_segments = 8
	post.mesh = post_mesh
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.17, 0.15, 0.13)
	post_mat.metallic = 0.6
	post_mat.roughness = 0.45
	post.material_override = post_mat
	post.position = Vector3(0.0, 0.49, 0.0)
	lamp.add_child(post)

	var lens := MeshInstance3D.new()
	var lens_mesh := SphereMesh.new()
	lens_mesh.radius = 0.105
	lens_mesh.height = 0.21
	lens_mesh.radial_segments = 10
	lens_mesh.rings = 6
	lens.mesh = lens_mesh
	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Color(1.0, 0.55, 0.18)
	lens_mat.emission_enabled = true
	lens_mat.emission = Color(1.0, 0.44, 0.12)
	lens_mat.emission_energy_multiplier = 2.6
	lens.material_override = lens_mat
	lens.position = Vector3(0.0, 1.02, 0.0)
	lamp.add_child(lens)

	# 每三盏才挂一盏实光：灯头自发光已经够看见，多余的灯只会拖渲染预算
	if index % 3 == 0:
		var light := OmniLight3D.new()
		light.position = Vector3(0.0, 1.25, 0.0)
		light.light_color = Color(1.0, 0.52, 0.22)
		light.light_energy = 0.65
		light.omni_range = 4.6
		light.shadow_enabled = false
		lamp.add_child(light)


## 隧道内原来只有洞口的冷光，近处侧壁会黑成一块「悬空墙面」。
## 在矿车起点上方补一盏暖灯，让洞壁、轨道和洞口框读得出层次。
func _build_tunnel_fill() -> void:
	if cave_entrance == null:
		return
	var mouth: Vector3 = cave_entrance.mouth_position
	# 洞内沿出洞方向的反方向布灯：-cart_forward 就是「洞的深处」
	var back: Vector3 = -cave_entrance.cart_forward
	for depth in [5.0, 14.0, 22.0]:
		var light := OmniLight3D.new()
		light.position = mouth + back * depth + Vector3.UP * 4.2
		light.light_color = Color(1.0, 0.62, 0.38)
		light.light_energy = 2.4
		light.omni_range = 13.0
		light.shadow_enabled = false
		add_child(light)


## 全场景的灰烬：一个大盒子发射器，盖住生活区与洞口这一片
func _build_ash() -> void:
	var ash := CPUParticles3D.new()
	ash.name = "AshFall"
	ash.amount = 144
	ash.fixed_fps = 20
	ash.lifetime = 18.0
	ash.preprocess = 14.0
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ash.emission_box_extents = Vector3(30.0, 12.0, 30.0)
	ash.direction = Vector3(0.18, -1.0, 0.1)
	ash.spread = 28.0
	ash.initial_velocity_min = 0.12
	ash.initial_velocity_max = 0.5
	ash.gravity = Vector3(0.06, -0.11, 0.02)
	ash.scale_amount_min = 0.4
	ash.scale_amount_max = 1.1
	ash.color = Color(0.86, 0.82, 0.78, 0.32)
	ash.position = Vector3(-24.0, 13.0, 20.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.34, 0.34)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(1.0, 0.97, 0.94, 0.55)
	# 没有这张软圆点贴图，粒子就是一个个白方块——之前「散落的白色方块」就是它
	var dot_path := "res://assets/chapter2/textures/ash_dot.png"
	if ResourceLoader.exists(dot_path):
		material.albedo_texture = load(dot_path) as Texture2D
	quad.material = material
	ash.mesh = quad
	add_child(ash)


## 岩浆照亮周围：池子和瀑布都要有暖光，石头才会像真的被烤到
func _build_lava_glow() -> void:
	var pools := get_node_or_null("Terrain_Main/LavaPools")
	if pools != null:
		for pool in pools.get_children():
			var surface := pool.get_node_or_null("PoolSurface") as MeshInstance3D
			if surface != null and surface.mesh != null:
				var bounds := surface.get_aabb()
				LAVA_ATMOSPHERE.set_pool_rim(surface, minf(bounds.size.x, bounds.size.z) * 0.5)
			var smoke := pool.get_node_or_null("Smoke") as CPUParticles3D
			if smoke != null:
				smoke.emitting = pool.get_index() == 0 or pool.get_index() == 3
				smoke.amount = 6
				smoke.fixed_fps = 20
			var glow := pool.get_node_or_null("PoolGlow") as OmniLight3D
			if glow != null:
				glow.visible = pool.get_index() == 0 or pool.get_index() == 3
				glow.light_color = Color(1.0, 0.42, 0.14)
				glow.light_energy = 1.4
				glow.omni_range = 12.0
	var falls := get_node_or_null("Terrain_Main/LavaFalls")
	if falls != null:
		for fall in falls.get_children():
			var smoke := fall.get_node_or_null("Smoke") as CPUParticles3D
			if smoke != null:
				smoke.emitting = fall.get_index() % 3 == 0
				smoke.amount = 7
				smoke.fixed_fps = 20


## 隐藏贴着旧洞顶布置的钟乳石，保留既有萤石装饰。
func _raise_ceiling_props() -> void:
	var rocks := get_node_or_null("Terrain_Main/Props/Rocks")
	if rocks != null:
		for node in rocks.get_children():
			if not String(node.name).begins_with("Stalactite"):
				continue
			if node is Node3D:
				(node as Node3D).hide()
	var fluorite := get_node_or_null("Terrain_Main/Props/Fluorite")
	if fluorite != null:
		for node in fluorite.get_children():
			if not (node is MeshInstance3D):
				continue
			var mi := node as MeshInstance3D
			mi.position.y += 9.0
			mi.scale *= 0.58
			var mat := mi.material_override as StandardMaterial3D
			if mat != null:
				var dim := mat.duplicate() as StandardMaterial3D
				dim.albedo_color = Color(0.26, 0.31, 0.38)
				dim.emission = Color(0.22, 0.3, 0.38)
				dim.emission_energy_multiplier = 0.8
				mi.material_override = dim


## 洞内太暗：这里把整场景的环境光与既有灯光提亮一档（只修改内存中的副本，不改 tscn）
## 参考图是暖橙色的火洞，原先的蓝紫环境光会把新加的火山石全部压成黑块。
func _brighten_cave() -> void:
	var world := get_viewport().get_world_3d()
	if world == null:
		return
	var env := world.environment
	if env != null:
		env = env.duplicate()
		world.environment = env
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("15131a")
		env.sky = null
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		# 概念图的底色是冷石 + 暖火：环境光给冷调、压低，
		# 亮度全部交给火盆、熔岩和炉口，画面才有对比而不是一片灰。
		# 但 0.38 配蓝紫实在太暗，上层台地读不出形体；抬到 0.62 并去掉紫，
		# 冷灰只负责「看得见」，暖色仍然是火自己给的。
		env.ambient_light_color = Color(0.42, 0.42, 0.46)
		env.ambient_light_energy = 0.62
		env.tonemap_exposure = 1.10
		env.glow_intensity = 1.15
		env.glow_enabled = true
		env.glow_bloom = 0.45
		env.glow_hdr_threshold = 1.0
		env.fog_light_color = Color(0.091, 0.076, 0.080)
		env.fog_density = 0.0038
		env.fog_aerial_perspective = 0.0
	var fill := DirectionalLight3D.new()
	fill.name = "PlatformFillLight"
	fill.rotation_degrees = Vector3(-65.0, -25.0, 0.0)
	# 补光原来是暖白 0.28，把整片石厅照成一块灰。
	# 改成冷色、压到 0.18：只负责让背光面不至于纯黑。
	fill.light_color = Color(0.62, 0.70, 0.90)
	fill.light_energy = 0.34
	fill.shadow_enabled = false
	add_child(fill)
	# 反向天光：只给背光面一点冷色，避免洞顶和远处山体出现纯黑剪影
	# （overview 机位正中央那块黑色三角就是一面完全背光的洞顶）。
	var back_fill := DirectionalLight3D.new()
	back_fill.name = "PlatformBackFill"
	back_fill.rotation_degrees = Vector3(38.0, 155.0, 0.0)
	back_fill.light_color = Color(0.46, 0.55, 0.80)
	back_fill.light_energy = 0.10
	back_fill.shadow_enabled = false
	add_child(back_fill)
	var lights := find_child("Lights", true, false) as Node3D
	if lights != null:
		for child in lights.get_children():
			var light := child as OmniLight3D
			if light == null:
				continue
			if light.name == "FillLight_LavaBounce":
				light.light_color = Color(1.0, 0.68, 0.48)
				light.light_energy = 0.65
				light.omni_range = 100.0
			elif light.name == "CeilingLight_Top":
				light.light_color = Color(0.70, 0.75, 0.88)
				light.light_energy = 0.55
			else:
				light.light_energy *= 1.15


## 岩浆（岩浆池 + 落瀑）整体往地图边缘挪，给中心大区腾出安全的活动空间。
## 只改运行时节点的 transform，不动 tscn
func _push_lava_to_edge() -> void:
	_build_lava_block_zones()
	var pools := get_node_or_null("Terrain_Main/LavaPools") as Node3D
	var falls := get_node_or_null("Terrain_Main/LavaFalls") as Node3D
	if pools != null:
		for pool in pools.get_children():
			_move_node_outward(pool as Node3D, false)
	if falls != null:
		for child in falls.get_children():
			_move_node_outward(child as Node3D, true)


## 隧道走廊留出安全区，岩浆不能压到它上面
func _build_lava_block_zones() -> void:
	_lava_blocks.clear()
	if cave_entrance == null or cave_entrance.mouth_position == Vector3.ZERO:
		return
	var mouth: Vector3 = cave_entrance.mouth_position
	# 隧道整体在洞口后方（+Z），站台再往营地一侧伸 11 m，两头都留够余量
	_lava_blocks.append(Rect2(mouth.x - 13.0, mouth.z - 16.0, 26.0, 56.0))


## 把一个节点沿「离地图中心的方向」往外挪：避开隧道、避开陡坡
func _move_node_outward(node: Node3D, is_fall: bool) -> void:
	var old_pos: Vector3 = node.position
	var flat := Vector2(old_pos.x, old_pos.z)
	var dist := flat.length()
	if dist < 0.001:
		return
	var base_dist := clampf(dist * 2.3, 62.0, 102.0)
	var new_xz := flat.normalized() * base_dist
	var found := false
	for angle in [0.0, 0.4, -0.4, 0.85, -0.85, 1.3, -1.3, 1.9, -1.9, 2.6, -2.6]:
		for try_dist in [base_dist, 88.0, 72.0, 102.0, 56.0]:
			var cand: Vector2 = flat.normalized().rotated(angle) * try_dist
			if _in_lava_block(cand):
				continue
			if _ground_slope(cand) > 2.2:
				continue
			new_xz = cand
			found = true
			break
		if found:
			break
	var old_floor := _probe_ground(flat)
	var new_floor := _probe_ground(new_xz)
	if is_fall:
		# 落瀑挂在洞顶：贴合新位置的洞顶，并按新的洞高拉伸水柱
		var new_ceil := _probe_ceiling(new_xz, new_floor)
		var ratio := clampf(maxf(new_ceil - new_floor, 1.0) / maxf(old_pos.y - old_floor, 1.0), 0.7, 1.8)
		node.position = Vector3(new_xz.x, new_ceil, new_xz.y)
		for child in node.get_children():
			if child is Node3D:
				_stretch_down(child as Node3D, ratio)
	else:
		# 岩浆池嵌在地面：保持相对地面的下沉量
		node.position = Vector3(new_xz.x, new_floor + (old_pos.y - old_floor), new_xz.y)


## 子节点纵向等比缩放（局部原点在顶部，向下拉伸）
func _stretch_down(child: Node3D, ratio: float) -> void:
	child.position = Vector3(child.position.x, child.position.y * ratio, child.position.z)
	child.scale = Vector3(child.scale.x, child.scale.y * ratio, child.scale.z)


func _probe_ground(xz: Vector2) -> float:
	var hit := _raycast(Vector3(xz.x, 80.0, xz.y), Vector3(xz.x, -60.0, xz.y))
	return (hit.position as Vector3).y if not hit.is_empty() else 0.0


## 采样四周 ±3m 的地形极差，判断新落点是否平整
func _ground_slope(xz: Vector2) -> float:
	var lo := 1000.0
	var hi := -1000.0
	for off in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3), Vector2(0, 0)]:
		var y := _probe_ground(xz + off)
		lo = minf(lo, y)
		hi = maxf(hi, y)
	return hi - lo


func _in_lava_block(xz: Vector2) -> bool:
	for zone in _lava_blocks:
		var rect := zone as Rect2
		if rect.has_point(xz):
			return true
	return false


func _probe_ceiling(xz: Vector2, floor_y: float) -> float:
	var hit := _raycast(Vector3(xz.x, floor_y + 1.5, xz.y), Vector3(xz.x, floor_y + 200.0, xz.y))
	return (hit.position as Vector3).y if not hit.is_empty() else 40.0


func _raycast(from: Vector3, to: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


func _can_show_magic_choice() -> bool:
	if not get_tree().get_nodes_in_group("ch02_transition_active").is_empty():
		return false
	if riding or _entry_handoff_active or player == null or player.health <= 0 or player.cooking or player.movement_locked:
		return false
	if _ch02_map_open() or (is_instance_valid(travel_backpack) and not travel_backpack.page.is_empty()):
		return false
	if is_instance_valid(abandoned_warehouse) and abandoned_warehouse.is_reading():
		return false
	for dialogue in get_tree().get_nodes_in_group("ch02_dialogue_layer"):
		if dialogue.is_playing():
			return false
	return not is_instance_valid(workshop_hub) or not workshop_hub.is_story_ui_open()


func _process(delta: float) -> void:
	if is_instance_valid(_furnace_boss):
		var heat := _furnace_boss.get_furnace_heat()
		if not is_equal_approx(_furnace_heat, heat):
			_furnace_heat = move_toward(_furnace_heat, heat, delta * 15.0)
			_furnace_haze.set("strength_px", _furnace_heat)
	var modal := not get_tree().get_nodes_in_group("ch02_transition_active").is_empty()
	if workshop_hub != null:
		modal = modal or workshop_hub.is_story_ui_open()
	if abandoned_warehouse != null and abandoned_warehouse.is_reading():
		modal = true
	if player != null and not (riding or _entry_handoff_active or modal) and player.movement_locked and player.health > 0.0:
		player.movement_locked = false
	var hud_modal := modal or _ch02_map_open()
	for dialogue in get_tree().get_nodes_in_group("ch02_dialogue_layer"):
		if dialogue.is_playing():
			hud_modal = true
			break
	if is_instance_valid(magic_hud) and magic_hud.is_choice_open():
		hud_modal = true
	if _location_hud != null and player != null:
		_location_hud.update_view(delta, player.global_position, workshop_hub.get("_blocks") if workshop_hub != null else null,
				riding, hud_modal, _entry_handoff_active, _fade_rect.color.a if _fade_rect.visible else 0.0, objective_hud == null)
	if objective_hud != null:
		objective_hud.visible = not (hud_modal or riding or _entry_handoff_active) and OBJECTIVE_SCRIPT.stage().id != "done"
	if is_instance_valid(map_mini):
		map_mini.visible = not (hud_modal or riding or _entry_handoff_active) and Ch02State.get_flag("ch02.map_seen", false)
	var boss_fight := is_instance_valid(_furnace_boss) and not Ch02State.has("ch02.boss_down") and player != null and player.global_position.y > 12.9 and player.global_position.z < -87.0
	if is_instance_valid(_ember_guide):
		_ember_guide.set_enabled(player != null and player.health > 0.0 and not (hud_modal or riding or _entry_handoff_active or boss_fight or player.cooking or player.movement_locked))
	_update_interaction_prompt(hud_modal or (player != null and player.cooking))
	if is_instance_valid(_hint_stack):
		_hint_stack.visible = not (hud_modal or riding or _entry_handoff_active)
	_update_notice_visibility(hud_modal or riding or _entry_handoff_active)
	if _topo_stairs_gate != null and is_instance_valid(_topo_stairs_gate):
		var state := get_node_or_null("/root/Ch02State")
		if state != null and bool(state.call("get_flag", "ch02.area_transport")) \
				and (Ch02State.has("ch02.kitchen_record_read") or Ch02State.has("ch02.energy_branch_set")):
			_topo_stairs_gate.queue_free()
			_topo_stairs_gate = null
	if riding and minecart != null and is_instance_valid(minecart):
		# 乘车期间把玩家固定在矿车里
		player.global_position = minecart.global_position + Vector3.UP * cart_rider_height
		if not _meeting_after_cart and Input.is_action_just_pressed("dodge"):
			_dismount_from_cart()
	# 车轮声跟着车走：中途跳车时车还在滑，声音该留在车上而不是留在玩家身上
	if _cart_roll != null and is_instance_valid(_cart_roll):
		if minecart != null and is_instance_valid(minecart):
			_cart_roll.global_position = minecart.global_position
		# 滑行被外部打断（自检会直接 kill 掉 tween）时不留下一条永远响的循环
		if _ride_tween == null or not _ride_tween.is_running():
			_stop_cart_roll(0.2)
	if game_camera != null and player != null:
		game_camera.follow(player, delta, player.shake)
		var center := player.get_global_transform_interpolated().origin + Vector3.UP * 0.85
		RenderingServer.global_shader_parameter_set("ch02_heat_player", Vector4(center.x, center.y, center.z, 1.0))
	# 「去过」按距离记，和地图有没有摊开无关：先逛一圈再打开地图，也该认识走过的那些地方。
	# 小图重绘才需要每半秒一次，别每帧算。
	_map_refresh_t += delta
	if _map_refresh_t >= 0.5:
		_map_refresh_t = 0.0
		_ch02_note_visits()
		if map_mini != null and map_mini.visible:
			# 顺手把标记数组换成新的：否则下一轮 _ch02_note_visits 还在读旧数组里的 known
			_map_marker_points = _ch02_map_markers()
			map_mini.call("set_markers", _map_marker_points)


## Esc 只关闭当前地图，设置入口由旅途菜单处理
func _unhandled_input(event: InputEvent) -> void:
	if not get_tree().get_nodes_in_group("ch02_transition_active").is_empty():
		return
	if is_instance_valid(_meeting_cg_layer):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key == KEY_T:
			if Ch02State.has("magic_communicator_unlocked") and _can_show_magic_choice() and not DeathRespawn.active and not (is_instance_valid(_furnace_boss) and not Ch02State.has("ch02.boss_down") and player.global_position.y > 12.9 and player.global_position.z < -87.0):
				workshop_hub.open_communicator()
				get_viewport().set_input_as_handled()
			return
		if key == KEY_M:
			if _ch02_map_open():
				_ch02_close_map()
			elif riding or _entry_handoff_active or (workshop_hub != null and workshop_hub.is_story_ui_open()):
				return
			elif bool(Ch02State.get_flag("ch02.map_seen", false)):
				_ch02_open_map()
			else:
				_notice("车盖上那张图还没摊开。先在生活区找陶陶。")
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and (
			event.keycode == KEY_G or event.physical_keycode == KEY_G):
		if not (_ch02_map_open() or riding or _entry_handoff_active) and workshop_hub != null and not workshop_hub.is_story_ui_open():
			_show_goal_direction()
			get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("pause"):
		return
	# 地图开着的时候 Esc 先收地图，别直接退回标题
	if _ch02_map_open():
		_ch02_close_map()
		get_viewport().set_input_as_handled()
		return


func _show_goal_direction() -> void:
	if is_instance_valid(_ember_guide):
		_ember_guide.refresh_now()


func _goal_direction_point() -> Vector3:
	if not is_instance_valid(_ember_guide) or player == null:
		return Vector3.INF
	var target: Vector3 = _ember_guide.objective_point(String(OBJECTIVE_SCRIPT.stage().get("id", "")), player.global_position)
	if target == Vector3.INF:
		return target
	var path: Array[Vector3] = _ember_guide.route_points(player.global_position, target)
	return path[1] if path.size() > 1 else target


# ------------------------------------------------------------------ 接线
## 搭建入洞隧道（含矿车）；矿车位置将在玩家出生时使用
func _build_entrance() -> void:
	cave_entrance = CaveEntranceScript.new()
	cave_entrance.name = "CaveEntrance"
	# 洞口压在关卡轴线上、营地南侧：隧道朝 -Z 出洞，出洞即正对主炉。
	cave_entrance.axis_x = AXIS_X
	cave_entrance.floor_world_y = TUNNEL_FLOOR_Y
	cave_entrance.mouth_z = TUNNEL_MOUTH_Z
	add_child(cave_entrance)
	minecart = cave_entrance.minecart
	cart_forward = cave_entrance.cart_forward


## 地面装饰散布：枯树/碎石/道具错落分布到全场
func _build_scatter() -> void:
	cave_scatter = load("res://scripts/chapter2/cave_scatter.gd").new()
	cave_scatter.name = "CaveScatter"
	var zones: Array = []
	# 隧道走廊一带不放（含矿车滑行区与洞外站台）
	if cave_entrance != null and cave_entrance.mouth_position != Vector3.ZERO:
		var mouth: Vector3 = cave_entrance.mouth_position
		zones.append(Rect2(mouth.x - 13.0, mouth.z - 14.0, 26.0, 52.0))
	# 营地与中心区保持原样，不与其扎堆
	zones.append(Rect2(-28.0, -20.0, 54.0, 38.0))
	# 生活区地台：别让枯树和碎石从地板上冒出来
	zones.append(Rect2(-52.0, 7.0, 38.0, 28.0))
	zones.append(Rect2(-100.0, 10.0, 41.0, 29.0))
	# 第二章的区块建在地台之上，枯树会从地板里长出来
	zones.append(Rect2(-12.0, -2.0, 44.0, 44.0))
	zones.append(Rect2(44.0, 0.0, 36.0, 30.0))
	zones.append(Rect2(56.0, -2.0, 44.0, 44.0))
	# 新三层拓扑：低层北坡、中层枢纽/仓库/厨房、运输站与高层走廊一律清空
	zones.append(Rect2(-72.0, -96.0, 62.0, 102.0))
	# 火山石台地群与熔岩湖：枯树/碎石不能从新石面和岩浆里长出来
	zones.append(Rect2(-38.0, 38.0, 112.0, 60.0))
	zones.append(Rect2(-38.0, -52.0, 112.0, 46.0))
	zones.append(Rect2(18.0, -10.0, 62.0, 14.0))
	zones.append(Rect2(98.0, -20.0, 52.0, 62.0))
	cave_scatter.exclusion_zones = zones
	add_child(cave_scatter)


func _spawn_player() -> void:
	var marker := find_child("PlayerSpawn", true, false) as Node3D
	player = CavePlayerScript.new()
	player.name = "CavePlayer"
	add_child(player)
	if marker != null:
		player.global_position = marker.global_position + Vector3.UP * 0.2
	else:
		player.global_position = Vector3.UP * 2.0
	player.interact_focus_changed.connect(_on_focus_changed)

	game_camera = CameraScript.new()
	game_camera.name = "PlayerCamera"
	add_child(game_camera)
	game_camera.current = true
	player.camera = game_camera
	var preview := find_child("PreviewCamera", true, false) as Camera3D
	if preview != null:
		preview.current = false

	if _entry_handoff_active:
		player.movement_locked = true
	elif minecart != null and not _can_resume_checkpoint():
		_begin_minecart_ride()


## 奶蛙出生在隧道深处的矿车里：镜头在洞里、正对洞口；矿车缓缓滑出，
## 大厅是一点点铺开的 —— 先用黑场压住，再让洞口的暖光慢慢洗亮画面。
func _begin_minecart_ride() -> void:
	riding = true
	player.set_meta("render_driven_motion", true)
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cart_forward = cave_entrance.cart_forward
	player.movement_locked = true
	# 朝向出洞方向
	var heading := atan2(-cart_forward.x, -cart_forward.z)
	player.rotation.y = heading
	player.global_position = minecart.global_position + Vector3.UP * cart_rider_height
	if game_camera != null:
		game_camera.yaw = heading
		game_camera.pitch = -0.10
	_ride_tween = create_tween()
	_ride_tween.tween_property(minecart, "global_position",
			minecart.global_position + cart_forward * cave_entrance.coast_distance, RIDE_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# 车一停就收声：滑行是 5.4 秒，之前整段是哑的
	_ride_tween.tween_callback(_on_cart_arrived)
	_start_cart_roll()


## 车轮压过碎石：一段 1.2 秒的波形改成循环播满整段滑行。
## 用循环而不是反复重播，是因为重播会在每次接缝处掉进波形自带的淡出尾巴里，
## 听感变成「车走一步、停一下」。
func _start_cart_roll() -> void:
	if minecart == null:
		return
	_stop_cart_roll()
	_cart_roll = AUDIO.play_3d_loop(self, "cart_roll", minecart.global_position, -11.0, 24.0)


func _stop_cart_roll(fade := 0.35) -> void:
	var p := _cart_roll
	_cart_roll = null
	if p == null or not is_instance_valid(p):
		return
	if fade <= 0.0:
		p.queue_free()
		return
	var t := create_tween()
	t.tween_property(p, "volume_db", -60.0, fade)
	t.tween_callback(p.queue_free)


## 车到站：轮子收声，补一记闷响当作车头抵住止挡
func _on_cart_arrived() -> void:
	_stop_cart_roll(0.5)
	if minecart != null and is_instance_valid(minecart):
		AUDIO.play_3d(self, "clank", minecart.global_position, -12.0, 26.0)
	if _meeting_after_cart:
		# A resumed/advanced quest does not replay an obsolete meeting.
		if Ch02State.has("met_taotao") or Ch02State.has("ch02.area_transport") or Ch02State.has("ch02.boss_down"):
			_meeting_after_cart = false
			_show_ride_hint()
			return
		await get_tree().create_timer(0.5).timeout
		if is_inside_tree() and _meeting_after_cart:
			_start_meeting_cg()


func _start_meeting_cg() -> void:
	if is_instance_valid(_meeting_cg_layer) or not is_instance_valid(player):
		return
	_meeting_after_cart = false
	_entry_handoff_active = true
	riding = false
	player.set_meta("render_driven_motion", false)
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	player.reset_physics_interpolation()
	player.movement_locked = true
	_hide_ride_hint()
	if is_instance_valid(_fade_rect):
		_fade_rect.hide()
	# Fade the video in over the stopped minecart and keep the real workshop loaded.
	_meeting_cg_layer = CanvasLayer.new()
	_meeting_cg_layer.name = "MeetingCG"
	_meeting_cg_layer.layer = 110
	add_child(_meeting_cg_layer)
	_meeting_cg = preload("res://scenes/chapter2_film.tscn").instantiate() as Control
	_meeting_cg.set("embedded_meeting", true)
	_meeting_cg.modulate.a = 0.0
	_meeting_cg.connect("meeting_finished", _on_meeting_cg_finished, CONNECT_ONE_SHOT)
	_meeting_cg_layer.add_child(_meeting_cg)
	var bgm := get_node_or_null("Chapter2BGM") as AudioStreamPlayer
	if bgm != null:
		create_tween().tween_property(bgm, "volume_db", -45.0, 0.4)
	var movie: VideoStreamPlayer = _meeting_cg.get("video")
	if is_instance_valid(movie):
		movie.paused = true
	var fade := create_tween()
	fade.tween_property(_meeting_cg, "modulate:a", 1.0, 0.55)
	await fade.finished
	if is_instance_valid(_meeting_cg) and not _meeting_cg.get("leaving") and is_instance_valid(movie):
		movie.paused = false


func _on_meeting_cg_finished() -> void:
	# The CanvasLayer-held final frame covers this relocation. The game scene,
	# map and stopped minecart all survive, and the first dialogue starts once.
	if is_instance_valid(_meeting_cg_layer):
		_meeting_cg_layer.visible = false
		_meeting_cg_layer.queue_free()
	_meeting_cg_layer = null
	_meeting_cg = null
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var bgm := get_node_or_null("Chapter2BGM") as AudioStreamPlayer
	if bgm != null:
		create_tween().tween_property(bgm, "volume_db", -14.0, 1.05)
	await _finish_meeting_entry()


## 从影片切进来（正式流程）：陶陶初遇的末帧还压在最上层，这里直接把它溶掉，
## 玩家睁眼就看见自己正坐在矿车里、车在往洞口滑。
## 以前这里走的是 _finish_meeting_entry —— 它会把玩家瞬移到陶陶旁边，
## 于是「坐矿车进场」这段动画在正式流程里一次都没播过（只有直接跑场景才看得到）。
func _handoff_from_film() -> void:
	CinematicFlow.from_film = false
	_entry_handoff_active = true
	# 黑场图层是按 riding 建的（不透明满屏）；影片这条路走末帧溶解，
	# 不把它撤掉就是一整块永久黑屏。
	if _fade_rect != null:
		_fade_rect.visible = false
		_fade_rect.color.a = 0.0
	if CinematicFlow.hold.visible:
		await CinematicFlow.dissolve_hold(CinematicFlow.hold_dissolve)
	else:
		await CinematicFlow.reveal(0.7)
	# 陶陶的初遇对话改由走近交互触发：下车时人还在洞外站台，
	# 这时候强制播对话会把镜头锁在三十米外的对象上。
	_entry_handoff_active = false


## 开场淡入：黑场里只看得见洞口那一小块光，车滑出去时画面才缓缓亮起来。
func _play_entry_fade() -> void:
	if _fade_rect == null:
		return
	_fade_rect.visible = true
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	var tween := create_tween()
	tween.tween_interval(0.25)
	tween.tween_property(_fade_rect, "color:a", 0.0, 1.6 if _meeting_after_cart else 3.0).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void: _fade_rect.visible = false)


## Shift 下车：小幅前跳出矿车，落地后正常操作
func _dismount_from_cart() -> void:
	if not riding:
		return
	riding = false
	player.set_meta("render_driven_motion", false)
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	player.reset_physics_interpolation()
	if _ride_tween != null and _ride_tween.is_valid():
		_ride_tween.kill()
	player.movement_locked = false
	# 同一次空格不再触发后空翻闪避
	player.dodge_cooldown = maxf(player.dodge_cooldown, 0.30)
	player.velocity = cart_forward * 2.3 + Vector3.UP * 4.4
	_hide_ride_hint()
	_arrival_thought()


func _arrival_thought() -> void:
	if not Ch02State.has("met_taotao"):
		_notice("奶蛙：地图上就是这里了。既然有车能运东西过来……也有回去的车吧？")

func _show_ride_hint() -> void:
	if _ride_hint != null:
		_ride_hint.modulate.a = 1.0


func _hide_ride_hint() -> void:
	if _ride_hint != null:
		_ride_hint.modulate.a = 0.0


func _on_focus_changed(target: Node) -> void:
	if _prompt_label == null:
		return
	_prompt_actor = target as Node3D
	_prompt_label.text = String(target.call("get_prompt")) if is_instance_valid(target) and target.has_method("get_prompt") else ""


func _update_interaction_prompt(modal: bool) -> void:
	if _prompt_panel == null:
		return
	var current := ""
	if is_instance_valid(_prompt_actor) and _prompt_actor.has_method("get_prompt"):
		current = String(_prompt_actor.call("get_prompt"))
	if _prompt_label.text != current:
		_prompt_label.text = current
	_prompt_panel.visible = not modal and not riding and not _entry_handoff_active and not current.is_empty()


func _update_notice_visibility(blocked: bool) -> void:
	if _notice_panel == null:
		return
	_notice_panel.visible = _notice_active and not blocked
	# A notice must get its reading time after the dialogue/menu closes.
	if _notice_tween != null and _notice_tween.is_valid():
		if blocked:
			_notice_tween.pause()
		elif not _notice_tween.is_running():
			_notice_tween.play()


func _return_to_title() -> void:
	RunState.save_progress()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(TITLE_SCENE)


# ------------------------------------------------------------------ HUD
## 界面沿用第一章 hud.gd 的样式：描边卡片 + 奶油色文字 + 楷体
## 第二章的任务卡与路线图：都挂在 HUD 的根节点下，跟着 HUD 一起开关。
func _build_ch02_overlays() -> void:
	var hud_layer := get_node_or_null("CaveHud")
	if hud_layer == null or hud_layer.get_child_count() == 0:
		return
	var root := hud_layer.get_child(0) as Control
	if root == null:
		return
	var hud_script: Script = load("res://scripts/chapter2/ch02_objective_hud.gd") as Script
	if hud_script != null:
		objective_hud = hud_script.new()
		objective_hud.name = "Ch02Objective"
		root.add_child(objective_hud)
		player.status_frame.resized.connect(_layout_objective_below_status)
		_layout_objective_below_status.call_deferred()
	var map_script: Script = load("res://scripts/chapter2/ch02_map_view.gd") as Script
	if map_script != null:
		_map_marker_points = _ch02_map_markers()
		# 常驻小图：右上角，和第一章的 map_mini 一个位置、一个尺寸
		map_mini = map_script.new()
		map_mini.name = "Ch02MapMini"
		map_mini.set("mini", true)
		map_mini.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		map_mini.offset_left = -286.0
		map_mini.offset_right = -26.0
		map_mini.offset_top = 70.0
		map_mini.offset_bottom = 356.0
		map_mini.set("player", player)
		map_mini.set("accepts_input", false)
		root.add_child(map_mini)
		map_mini.call("set_markers", _map_marker_points)
		map_mini.visible = bool(Ch02State.get_flag("ch02.map_seen", false))
		# 展开的大图：居中，M 打开时暂停
		map_view = map_script.new()
		map_view.name = "Ch02Map"
		map_view.set("player", player)
		map_view.set("accepts_input", true)
		map_view.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(map_view)
		map_view.close_requested.connect(_ch02_close_map)
		map_view.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		map_view.offset_left = -380.0
		map_view.offset_right = 380.0
		map_view.offset_top = -335.0
		map_view.offset_bottom = 335.0
		map_view.visible = false
		map_view.call("set_markers", _map_marker_points)


func _layout_objective_below_status() -> void:
	if is_instance_valid(objective_hud) and is_instance_valid(player.status_frame):
		var frame := player.status_frame
		objective_hud.position = Vector2(frame.position.x, frame.position.y + frame.size.y + 13.0)


## 地图上的地标。未知地点也要占位——纸上是空的，走过去才有墨线。
func _ch02_map_markers() -> Array:
	var markers: Array = []
	var target := _ch02_objective_kind()
	if workshop_hub != null:
		markers.append(_ch02_marker("camp", "生活区营地", "camp",
			workshop_hub.global_position, target))
		if Ch02State.has("ch02.boss_down") and not Ch02State.has("ch02.farewell_done"):
			var tao := get_node_or_null("TaoTao") as Node3D
			if is_instance_valid(tao):
				markers.append(_ch02_marker("farewell", "陶陶", "farewell", tao.global_position, target))
	var blocks_node: Node = workshop_hub.get("_blocks") if workshop_hub != null else null
	if blocks_node != null:
		# 三个台地在三层拓扑里被整体搬过家，按 offset 算坐标会偏出一百多米，
		# 所以直接取摆在台面中央的检查点。
		var station_pos: Variant = _ch02_landmark(blocks_node, "Checkpoint_Transport")
		var core_pos: Variant = _ch02_landmark(blocks_node, "Checkpoint_Core")
		var boss_pos: Variant = _ch02_landmark(blocks_node, "Checkpoint_Boss")
		if station_pos != null:
			markers.append(_ch02_marker("station", "熔岩运输站", "station", station_pos, target))
		if core_pos != null:
			markers.append(_ch02_marker("core", "主炉控制区", "core", core_pos, target))
		if boss_pos != null:
			markers.append(_ch02_marker("boss", "千席宴炉", "boss", boss_pos, target))
		var elevator: Node3D = blocks_node.get("_elevator")
		if elevator != null:
			markers.append(_ch02_marker("elevator", "升降台", "elevator",
				elevator.global_position, target))
		var rift: Node3D = blocks_node.get("_rift")
		if rift != null:
			markers.append(_ch02_marker("rift", "升降台后面的岩壁", "rift",
				rift.global_position, target))
	# 注意：台地脚本的名字和用途是交叉的——terrace_b 那一间里摆的是灶台（小厨房），
	# terrace_c 那一间是货架（原料仓库）。这里按实物取坐标，别按变量名对号入座。
	if terrace_b != null:
		markers.append(_ch02_marker("kitchen", "备用小厨房", "kitchen",
			(terrace_b as Node3D).global_position, target))
	if terrace_c != null:
		markers.append(_ch02_marker("warehouse", "原料储藏区", "warehouse",
			(terrace_c as Node3D).global_position, target))
	if tent_marker != null:
		markers.append(_ch02_marker("tent", "千席宴炉外的紫帐篷", "tent",
			(tent_marker as Node3D).global_position, target))
	if abandoned_warehouse != null:
		# 旧仓本体原点就是仓心（ORIGIN = -65, .58, 20，仓体占 x -67..-60），
		# 早先这里加了 Vector3(-19,0,0) 的偏移，把地标画到了熔岩沟外的空地上，
		# 玩家沿 z=20 走过去也看不见那块标记。直接取仓心。
		markers.append(_ch02_marker("old_return_warehouse", "旧退货仓库", "side_warehouse", abandoned_warehouse.global_position, target))
	# 任务指到哪，哪就算「听说过」：旗标只写一次，之后任务换走也不会退回一块空白。
	if target != "":
		for m in markers:
			if String(m.get("kind", "")) != target:
				continue
			Ch02State.set_flag("ch02.heard_" + String(m.get("id", "")), true)
			m["heard"] = true
	# 返程空车阶段任务只写「升降台旁的空车」，但那段断轨得用旧仓里的机关糖浆才过得去。
	# 这时把旧仓一并点亮（只写 heard，不写 seen），地图上才会出现「? 旧退货仓库」的虚线，
	# 玩家不用瞎摸西边那扇货运口。走到 22 米内才升级成实名实线，规则不变。
	if String(OBJECTIVE_SCRIPT.stage().get("id", "")) in ["return_cart", "return_switch"]:
		Ch02State.set_flag("ch02.heard_old_return_warehouse", true)
		for m in markers:
			if String(m.get("id", "")) == "old_return_warehouse":
				m["heard"] = true
	return markers


## 地图认识一个地方分两级：
##   听说过（任务点过名 / 剧情提过）——画出符号，写问号，虚线连过去；
##   去过（走近 22 米内）——写名字，走过的路段画实线。
## 两级都没有的地方就是纸上一块空白，只有一个小铅笔圈。
func _ch02_seen(id: String) -> bool:
	return bool(Ch02State.get_flag("ch02.seen_" + id, false))


func _ch02_heard(id: String) -> bool:
	return bool(Ch02State.get_flag("ch02.heard_" + id, false))


func _ch02_marker(id: String, title: String, kind: String, pos: Variant, target: String) -> Dictionary:
	var known := _ch02_seen(id)
	return {
		"id": id,
		"title": title,
		"kind": kind,
		"pos": pos,
		"known": known,
		"heard": known or _ch02_heard(id),
		"objective": kind == target,
	}


## 当前任务指向的地标类型（地图据此画一圈「目标」）
func _ch02_objective_kind() -> String:
	var stage: Dictionary = OBJECTIVE_SCRIPT.stage()
	var pid := String(stage.get("id", ""))
	match pid:
		"meet", "clear", "station_cart":
			return "camp" if pid == "meet" else "station"
		"warehouse", "seekers":
			return "warehouse"
		"kitchen", "fuel", "cook":
			return "kitchen"
		"tent", "soup":
			return "tent"
		# 控制台放行后，地图目标跟着任务更新到炉膛。
		"boss":
			return "boss" if Ch02State.has("ch02.console") else "core"
		"farewell", "recovery":
			return "farewell"
		"after", "return_cart", "return_switch", "elevator":
			return "elevator"
		"rift":
			return "rift"
	return ""


## 走进一片地方就把它记进地图：只认距离，不依赖旗标顺序。
func _ch02_note_visits() -> void:
	if _map_marker_points.is_empty():
		return
	var player := get_node_or_null("CavePlayer") as Node3D
	if player == null:
		return
	for m in _map_marker_points:
		if bool(m.get("known", false)):
			continue
		var pos: Variant = m.get("pos")
		if pos == null:
			continue
		var at := pos as Vector3
		if player.global_position.distance_to(at) > 22.0:
			continue
		Ch02State.set_flag("ch02.seen_" + String(m.get("id", "")), true)
		m["known"] = true
		m["heard"] = true


## 取一个地标节点的世界坐标（不存在就返回 null，地图上少一个点，不会画到错的地方）
func _ch02_landmark(root: Node, node_name: String) -> Variant:
	var node := root.find_child(node_name, true, false) as Node3D
	if node == null or not is_instance_valid(node):
		return null
	return node.global_position


## 剧情里「地图摊在车盖上」——把小图亮出来，不抢全屏
func _ch02_reveal_map() -> void:
	Ch02State.set_flag("ch02.map_seen", true)
	# 摊开地图前先把「已经走到过哪」结掉，不然车盖一掀全是问号。
	_ch02_note_visits()
	_ch02_refresh_map()
	if map_mini != null:
		map_mini.visible = true
	if objective_hud != null and objective_hud.has_method("flash_update"):
		objective_hud.call("flash_update")


## 任务卡更新时闪一下（对白里的 fx:"quest" 会叫到这里）
func _ch02_flash_objective() -> void:
	if objective_hud != null and objective_hud.has_method("flash_update"):
		objective_hud.call("flash_update")


func _ch02_refresh_map() -> void:
	_map_marker_points = _ch02_map_markers()
	if map_mini != null:
		map_mini.call("set_markers", _map_marker_points)
	if map_view != null:
		map_view.call("set_markers", _map_marker_points)


func _ch02_open_map() -> void:
	if map_view == null:
		return
	_ch02_note_visits()
	_ch02_refresh_map()
	map_view.set("accepts_input", true)
	map_view.call("open")
	if objective_hud != null:
		objective_hud.hide()
	if is_instance_valid(_hint_stack):
		_hint_stack.hide()
	_update_notice_visibility(true)
	if map_mini != null:
		map_mini.visible = false
	get_tree().paused = true


func _ch02_close_map() -> void:
	if map_view != null:
		map_view.call("close")
	get_tree().paused = false
	if map_mini != null:
		map_mini.visible = bool(Ch02State.get_flag("ch02.map_seen", false))


func _ch02_map_open() -> bool:
	return map_view != null and bool(map_view.call("is_open"))


func _ch02_note_bell() -> void:
	_notice("远处山壁响了一声卸货铃。那声音没有跟着车轮来。")


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "CaveHud"
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var theme := Theme.new()
	theme.default_font_size = 19
	root.theme = theme
	_location_hud = preload("res://scripts/chapter2/ch02_location_hud.gd").new()
	_location_hud.name = "VolcanoLocationHud"
	root.add_child(_location_hud)
	_build_ride_hint(root)
	_build_hint_stack(root)
	_build_fade(root)
	for child in root.get_children():
		_make_mouse_transparent(child)
	# 开场在矿车里时显示跳车提示
	if riding:
		_show_ride_hint()


func _build_hint_stack(root: Control) -> void:
	_hint_stack = VBoxContainer.new()
	_hint_stack.name = "HintStack"
	root.add_child(_hint_stack)
	_hint_stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hint_stack.offset_bottom = -24
	_hint_stack.alignment = BoxContainer.ALIGNMENT_END
	_hint_stack.add_theme_constant_override("separation", 12)
	_build_notice(_hint_stack)
	_build_prompt(_hint_stack)
	root.resized.connect(_resize_hint_widths.bind(root))
	_resize_hint_widths(root)

## 乘车提示：矿车滑行期间显示，跳车后隐藏
func _build_ride_hint(root: Control) -> void:
	_ride_hint = PanelContainer.new()
	_ride_hint.anchor_left = 0.5
	_ride_hint.anchor_top = 1.0
	_ride_hint.anchor_right = 0.5
	_ride_hint.anchor_bottom = 1.0
	_ride_hint.offset_left = -180.0
	_ride_hint.offset_right = 180.0
	_ride_hint.offset_top = -128.0
	_ride_hint.offset_bottom = -84.0
	_ride_hint.add_theme_stylebox_override("panel",
			_panel_style(Color("1d1413e0"), Color("a6754eaa"), 4, 1))
	_ride_hint.modulate.a = 0.0
	root.add_child(_ride_hint)
	var hint := Label.new()
	hint.text = "Shift · 下车"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color", CREAM)
	_ride_hint.add_child(hint)


func _resize_hint_widths(root: Control) -> void:
	var available := maxf(100.0, root.size.x - 56.0)
	_prompt_label.custom_minimum_size.x = minf(340.0, available)
	_notice_label.custom_minimum_size.x = minf(550.0, available)


func _build_prompt(root: Control) -> void:
	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "InteractionPrompt"
	_prompt_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_prompt_panel.add_theme_stylebox_override("panel",
			_panel_style(Color("1d1413e0"), Color("a6754eaa"), 4, 1))
	_prompt_panel.hide()
	root.add_child(_prompt_panel)
	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_label.add_theme_font_size_override("font_size", 20)
	_prompt_label.add_theme_color_override("font_color", CREAM)
	_prompt_panel.add_child(_prompt_label)


func _build_notice(root: Control) -> void:
	_notice_panel = PanelContainer.new()
	_notice_panel.name = "EventNotice"
	_notice_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_notice_panel.add_theme_stylebox_override("panel",
			_panel_style(Color("1d1413e0"), Color("a6754eaa"), 4, 1))
	root.add_child(_notice_panel)
	_notice_label = Label.new()
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_label.add_theme_font_size_override("font_size", 21)
	_notice_label.add_theme_color_override("font_color", CREAM)
	_notice_panel.add_child(_notice_label)
	_notice_panel.hide()
	_notice_panel.modulate.a = 0.0


## 开场黑场：建在 HUD 最上层，乘矿车时由实到虚，把「在洞里」这个第一印象压出来。
func _build_fade(root: Control) -> void:
	_fade_rect = ColorRect.new()
	_fade_rect.name = "EntryFade"
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0 if riding else 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = riding
	root.add_child(_fade_rect)


## 与第一章 hud.gd 同一套面板描边样式
func _panel_style(background: Color, border: Color, radius: int, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	style.content_margin_left = 18.0
	style.content_margin_top = 14.0
	style.content_margin_right = 18.0
	style.content_margin_bottom = 14.0
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0.0, 4.0)
	return style


func _make_mouse_transparent(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_make_mouse_transparent(child)


func _notice(text: String) -> void:
	if _notice_label == null or _notice_panel == null or text.is_empty():
		return
	if _notice_active:
		if text != _notice_label.text and not _notice_queue.has(text):
			if _notice_queue.size() >= 5:
				_notice_queue.pop_front()
			_notice_queue.append(text)
		return
	_show_next_notice(text)


func _show_next_notice(text: String) -> void:
	_notice_active = true
	_notice_label.text = text
	_notice_panel.modulate.a = 1.0
	_notice_panel.show()
	_notice_tween = create_tween()
	_notice_tween.tween_interval(4.5 if text.length() > 28 else 1.8)
	_notice_tween.tween_property(_notice_panel, "modulate:a", 0.0, 0.55)
	_notice_tween.finished.connect(_finish_notice)


func _finish_notice() -> void:
	_notice_active = false
	_notice_panel.hide()
	if not _notice_queue.is_empty():
		_show_next_notice(_notice_queue.pop_front())


# ------------------------------------------------------------------ 输入
func _ensure_input_actions() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("interact", KEY_F)
	_add_key_action("pause", KEY_ESCAPE)
	_add_mouse_action("basic_attack", MOUSE_BUTTON_LEFT)


func _add_key_action(action: StringName, keycode: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	InputMap.action_add_event(action, event)


func _add_mouse_action(action: StringName, button: MouseButton) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventMouseButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)


## 低层 · 入口生活区：涂鸦、避难小屋、旧取餐铃、熔岩即死
func _build_low_zone() -> void:
	if cave_entrance == null or player == null:
		return
	var script: Script = load("res://scripts/chapter2/ch02_low_zone.gd") as Script
	if script == null:
		return
	var zone_holder := get_node_or_null("Zone_Lower_Entrance")
	if zone_holder == null:
		zone_holder = self
	low_zone = script.new()
	low_zone.name = "LowZone"
	zone_holder.add_child(low_zone)

	# 重生点落在洞口外的站台上（营地地台外缘），不再直接塞进生活区
	player.respawn_point = Vector3(-39.0, 0.70, 30.0)
	DeathRespawn.bind(self, player, player.respawn_point, "火山工坊入口")
	_setup_death_checkpoints.call_deferred()

	var target: Vector3 = player.global_position
	if workshop_hub != null:
		var corridor_x: float = float(workshop_hub.get("_corridor_x"))
		target = workshop_hub.global_transform * Vector3(corridor_x + 2.0, 0.3, 0.0)
	# 低层内容的锚点仍然是营地西侧那一段（不是洞口）：隧道改朝向后
	# 洞口跑到了营地南边，照旧用它会把涂鸦和小屋甩到隧道里。
	low_zone.setup(HUB_ORIGIN + Vector3(-13.0, 0.0, 0.0), workshop_hub, player, target)


## 中层 · 台地 D：临时维修平台（陶陶的工位、支阀、长椅）
func _build_terrace_d() -> void:
	if workshop_hub == null:
		return
	var script: Script = load("res://scripts/chapter2/ch02_terrace_d.gd") as Script
	if script == null:
		return
	var holder := get_node_or_null("Zone_Mid_Exploration")
	if holder == null:
		holder = self
	var corridor_x: float = float(workshop_hub.get("_corridor_x"))
	var center: Vector3 = workshop_hub.global_transform * Vector3(corridor_x + 4.0, 3.12, 13.0)
	terrace_d = script.new()
	terrace_d.name = "TerraceD"
	holder.add_child(terrace_d)
	terrace_d.setup(center)
	if workshop_hub != null:
		workshop_hub.set("terrace_d", terrace_d)


## 读档还原陶陶的位置。必须放在三层拓扑之后调用：
## 台地 D 被 _topo_move_terrace 挪过之后 taotao_spot / bench_spot 才是最终坐标。
## 刚从转场影片进场时不还原——那一段本来就从餐车边开始，
## 玩家走过去说完简报，她才自己走上工位。
func _restore_taotao_on_load() -> void:
	if workshop_hub == null:
		return
	if not _entry_handoff_active:
		workshop_hub.call("_restore_taotao_position")
	workshop_hub.call("_restore_stuck_state")


## 中层 · 台地 C：备用小厨房（能源二选一的分支点）
## 注意：两个台地脚本的 load 路径是交叉的——C 的位置上跑的是「小厨房」脚本，
## 但地图 / 区域提示按实物标：西侧是灶台，东侧是货架。别只看变量名。
func _build_terrace_c() -> void:
	if workshop_hub == null:
		return
	var script: Script = load("res://scripts/chapter2/ch02_terrace_b.gd") as Script
	if script == null:
		return
	var holder := get_node_or_null("Zone_Mid_Exploration")
	if holder == null:
		holder = self
	var corridor_x: float = float(workshop_hub.get("_corridor_x"))
	var center: Vector3 = workshop_hub.global_transform * Vector3(corridor_x + 4.0, 3.12, -13.0)
	terrace_c = script.new()
	terrace_c.name = "TerraceC"
	holder.add_child(terrace_c)
	terrace_c.setup(center)


## 中层 · 台地 B：原料仓库（货架掩体、守卫、稀缺能源与运输记录）
func _build_terrace_b() -> void:
	if workshop_hub == null:
		return
	var script: Script = load("res://scripts/chapter2/ch02_terrace_c.gd") as Script
	if script == null:
		return
	var holder := get_node_or_null("Zone_Mid_Exploration")
	if holder == null:
		holder = self
	var corridor_x: float = float(workshop_hub.get("_corridor_x"))
	var center: Vector3 = workshop_hub.global_transform * Vector3(corridor_x + 4.0, 3.12, -25.0)
	terrace_b = script.new()
	terrace_b.name = "TerraceB"
	terrace_b.set("compact_floor", true)
	holder.add_child(terrace_b)
	terrace_b.setup(center)


## 火山篇食材按路线铺开：仓库与灶台各自的筐写在那两个台地脚本里，
## 运输站货斗与陶陶餐车这两处没有独立脚本，在这里按世界坐标补上。
## 七样料因此分散在四站，凑齐一套配方得沿路走一趟。
func _build_route_ingredients() -> void:
	if workshop_hub == null:
		return
	var blocks = workshop_hub.get("_blocks")
	if blocks != null:
		var section = blocks.get("_transport_section")
		if section is Node3D:
			# 运输站大厅 = 建造原点 + (28,0,0)，整段再由拓扑平移过去
			var origin: Vector3 = blocks.get("origin")
			var hall: Vector3 = origin + Vector3(28.0, 0.0, 0.0) + (section as Node3D).position
			# 货运缓存箱：箱盖上的半张货签得先在仓库对上运输手记，才认得出第07线。
			# 玉米和羊肉仍是原来的节点与落点，开箱后才回到货斗旁；面包与奶酪在餐车上。
			var freight := SUPPLY_CACHE.new()
			freight.name = "TransportFreightCache"
			freight.cache_id = "ch02.cache_transport_freight"
			freight.title = "货运箱"
			freight.visual_kind = "crate"
			freight.interact_range = 2.55
			freight.required_flag = "ch02.freight_matched"
			freight.opened_flag = "ch02.cache_transport_freight"
			freight.prompt_locked = "货签缺失 · 先查运输手记"
			freight.locked_lines = [
				{"who": "", "text": "货签编号被烧掉了。手记里还有第07线存根。"},
			]
			freight.open_lines = [
				{"who": "", "text": "货签对上第07线。箱里躺着玉米、腌羊肉，还有两串烤肉。"},
				{"who": "", "text": "旧报纸停在「冬末第七批」。收货的人不在了。"},
			]
			freight.reward_dishes = {"dish_kebab": 2}
			freight.notice_text = "已取出：玉米、羊肉、烤肉串×2"
			freight.position = hall + Vector3(-11.4, 0.06, 1.1)
			add_child(freight)
			freight.add_ingredient("corn", "ch02.ing_transport_corn",
					hall + Vector3(-10.5, 0.7, 0.0))
			freight.add_ingredient("mutton", "ch02.ing_transport_mutton",
					hall + Vector3(-10.5, 0.7, 2.2))
	var cart := find_child("TaotaoFoodCart", true, false) as Node3D
	if cart != null:
		_place_route_ingredient("bread", "ch02.ing_cart_bread", cart.global_position + Vector3(2.2, 0.7, 0.6))
		_place_route_ingredient("cheese", "ch02.ing_cart_cheese", cart.global_position + Vector3(2.2, 0.7, -1.4))


func _place_route_ingredient(id: String, flag: String, pos: Vector3) -> void:
	if Ch02State.has(flag):
		return
	var item := preload("res://scripts/chapter2/cave_ingredient.gd").new()
	item.name = "Ingredient_" + id
	item.ingredient_id = id
	item.flag_key = flag
	add_child(item)
	item.global_position = pos


## 剧情文档里它是「魔法师当年试菜的地方」，也是《黄金食谱》前半本与那锅汤的所在。
const TENT_YAW := PI * 0.5
## 帐篷整体放大倍数：把形体做大，但不碰 ch02_tent.gd 里那套局部坐标。
## 放大后帐体进深 10.5 → 13.1 m，所以台面必须往西多铺一截（见 ch02_blocks.gd）。
const TENT_SCALE := 1.25


func _ch02_tent_anchor() -> Vector3:
	# 上来的门洞是 x -42..-36（南墙正中 6 m），帐体东墙必须退到 -42 以西才不挡路。
	# 放大 1.25 倍后帐体进深 13.1 m，东沿在 -42.92，西沿（台基斜面外缘）压在 -55.99，
	# 台面铺到 -56 —— 帐背正好贴着西侧台边，不再留一截空台沿。
	# 南北向帐体 13.9 m 居中在 z=-71.8：南边离门洞墙 1.8 m，北边离 Boss 门 6.2 m。
	return Vector3(-49.96, L3_Y + 0.02, -71.8)


func _build_ch02_tent() -> void:
	if terrace_d == null:
		return
	var script: Script = load("res://scripts/chapter2/ch02_tent.gd") as Script
	if script == null:
		return
	var tent: Node3D = script.new()
	tent.name = "Ch02Tent"
	tent.set("host", self)
	add_child(tent)
	tent.call("setup", workshop_hub, self, _ch02_tent_anchor())
	tent.scale = Vector3.ONE * TENT_SCALE
	tent.rotation.y = TENT_YAW
	_tent_heat_pipe(tent)
	tent_marker = tent


## 帐篷里那根细管：从帐篷北墙穿出来，贴着帐外北侧往东走，再下到控制台脚下的地面管口。
## 剧本里「听见管里往回吸就关侧阀」全靠这根管子读得出来，不能让它断在帐篷里；
## 也不能再横在正立面 2.3m 高——那样正好把门和木牌挡掉。
func _tent_heat_pipe(tent: Node3D) -> void:
	if tent == null:
		return
	var copper := StandardMaterial3D.new()
	copper.albedo_color = Color("c07a3e")
	copper.roughness = 0.55
	copper.metallic = 0.6
	var run := Node3D.new()
	run.name = "TentPipeRun"
	add_child(run)
	# 起点由帐篷自己报：墙上那个穿管口，跟着它一起挪
	var start: Vector3 = tent.call("pipe_exit_world")
	var y := start.y
	# 贴着帐外北墙走：横段不能用写死的 z，帐体放大/挪位以后会直接穿进屋里
	var wall_z := start.z - 0.14
	# 帐体挪西之后管子要横穿大半个前庭，1.5 m 高就成了拦在腰上的栏杆，
	# 改成顺墙升到顶、走头顶上空再落到控制台，视野和人行的道都让开
	var high_y := L3_Y + 3.2
	var pts := [
		start,
		Vector3(start.x, y, wall_z),
		Vector3(start.x, high_y, wall_z),
		Vector3(-36.7, high_y, wall_z),
		Vector3(-36.7, high_y, -74.9),
		Vector3(-36.7, L3_Y + 0.1, -74.9),
	]
	for i in range(pts.size() - 1):
		_tent_pipe_segment(run, pts[i], pts[i + 1], 0.07, copper)
	for pt in pts:
		var joint := SphereMesh.new()
		joint.radius = 0.09
		joint.height = 0.18
		var node := MeshInstance3D.new()
		node.mesh = joint
		node.position = pt
		node.material_override = copper
		run.add_child(node)
	# 墙上的穿管法兰，别让管子像是插进布里
	var flange := CylinderMesh.new()
	flange.top_radius = 0.16
	flange.bottom_radius = 0.16
	flange.height = 0.06
	var disc := MeshInstance3D.new()
	disc.mesh = flange
	disc.position = start + Vector3(0.0, 0.0, -0.05)
	disc.rotation.x = PI * 0.5
	disc.material_override = copper
	run.add_child(disc)


func _tent_pipe_segment(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var length := a.distance_to(b)
	if length < 0.05:
		return
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = length
	var node := MeshInstance3D.new()
	node.mesh = cyl
	node.position = (a + b) * 0.5
	node.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	node.material_override = mat
	parent.add_child(node)


## 台地挪位之后再钉一次帐篷，否则它会留在建场景时的原点附近
func _place_ch02_tent() -> void:
	if tent_marker == null or not is_instance_valid(tent_marker):
		return
	tent_marker.global_position = _ch02_tent_anchor()
	tent_marker.scale = Vector3.ONE * TENT_SCALE
	tent_marker.rotation.y = TENT_YAW


## 清理两个实测会挡住主路的窄梁/墙头：运输站东门内和 S1 桥口。
## 只删尺寸很小的 StaticBody，不动地板/台体。
func _clear_route_blockers() -> void:
	var points := [Vector3(31.5, 3.8, 20.0), Vector3(12.8, 3.8, 37.5), Vector3(-3.7, 3.8, 33.0)]
	for n in find_children("*", "StaticBody3D", true, false):
		var body := n as StaticBody3D
		var box := AABB()
		var first := true
		for ch in body.get_children():
			if ch is MeshInstance3D:
				var mi := ch as MeshInstance3D
				if mi.mesh == null:
					continue
				var b: AABB = mi.global_transform * mi.get_aabb()
				box = b if first else box.merge(b)
				first = false
		if first:
			continue
		for p in points:
			if box.has_point(p) and box.size.y < 2.0:
				body.queue_free()
				break




func _mid_support(center: Vector3, size: Vector2, mat: Material, label: String,
		with_ring := true) -> void:
	# 四角石柱；with_ring=false 时整组不生成（仓库/厨房/广场不需要顶部圈梁）。
	var root := Node3D.new()
	root.name = label
	root.position = center
	add_child(root)
	if not with_ring:
		return
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px: float = sx * (size.x * 0.5 - 0.85)
			var pz: float = sz * (size.y * 0.5 - 0.85)
			var body := StaticBody3D.new()
			body.name = label + "_P"
			body.position = Vector3(px, 2.05, pz)
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.1, 3.1, 1.1)
			shape.shape = box
			body.add_child(shape)
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = box.size
			mi.mesh = bm
			mi.material_override = mat
			body.add_child(mi)
			root.add_child(body)
	for side in [-1.0, 1.0]:
		var beam_z := MeshInstance3D.new()
		var bz := BoxMesh.new()
		bz.size = Vector3(size.x, 0.34, 0.5)
		beam_z.mesh = bz
		beam_z.material_override = mat
		beam_z.position = Vector3(0, 3.35, side * (size.y * 0.5 - 0.25))
		root.add_child(beam_z)
		var beam_x := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.5, 0.34, size.y)
		beam_x.mesh = bx
		beam_x.material_override = mat
		beam_x.position = Vector3(side * (size.x * 0.5 - 0.25), 3.35, 0)
		root.add_child(beam_x)


func _mid_bridge(pos: Vector3, size: Vector3, mat: Material, label: String) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = pos - Vector3(0.0, 0.2, 0.0)
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)


## Retain authored characters while using the workshop story and actor positions.
func _bind_merged_characters() -> void:
	if workshop_hub == null:
		return
	var authored := get_node_or_null("TaoTao")
	var proxy = workshop_hub.get("_taotao")
	if authored != null and proxy != null:
		authored.set("story_proxy", proxy)
		authored.set("story_host", workshop_hub)
		authored.global_position = proxy.global_position
		authored.global_rotation.y = proxy.global_rotation.y + PI
		proxy.visible = false
		proxy.remove_from_group("interactable")
	var wizard := get_node_or_null("CulinaryWizard") as Node3D
	if wizard != null:
		wizard.global_position = workshop_hub.global_position + Vector3(-5.5, 0.6, 4.0)


## Fade decorative local lighting and particles before distant areas consume the light budget.
func _configure_render_budget() -> void:
	for light in find_children("*", "OmniLight3D", true, false):
		light.distance_fade_enabled = true
		light.distance_fade_begin = 24.0
		light.distance_fade_length = 16.0
	for particles in find_children("*", "CPUParticles3D", true, false):
		particles.visibility_range_end = 48.0
		particles.visibility_range_end_margin = 8.0


func _build_furnace_city_backdrop() -> void:
	var backdrop := Node3D.new()
	backdrop.set_script(load("res://scripts/chapter2/furnace_city_backdrop.gd"))
	backdrop.name = "FurnaceCityBackdrop"
	add_child(backdrop)
	var shell := get_node_or_null("Terrain_Main/CaveShell/ShellMesh") as Node3D
	if shell != null:
		# Keep the authored cave collision; replace only its flat red visual shell.
		shell.hide()
	var cavern := CAVERN.new()
	cavern.name = "VolcanicCavern"
	add_child(cavern)


## The entry film is the meeting itself. Arrive beside TaoTao, with no walk-up trigger.
func _finish_meeting_entry() -> void:
	CinematicFlow.from_film = false
	var tao := get_node_or_null("TaoTao") as Node3D
	var first_meeting := not Ch02State.has("met_taotao") and not Ch02State.has("ch02.area_transport") and not Ch02State.has("ch02.boss_down")
	if player != null:
		player.movement_locked = true
	if tao != null and player != null:
		player.global_position = tao.global_position + Vector3(-2.5, 0.15, 1.5)
		player.velocity = Vector3.ZERO
		var toward := tao.global_position - player.global_position
		player.rotation.y = atan2(-toward.x, -toward.z)
		player.reset_physics_interpolation()
		game_camera.yaw = player.rotation.y
		game_camera.pitch = -0.18
		game_camera.initialized = false
		game_camera.follow(player, 1.0, Vector3.ZERO)
	await get_tree().physics_frame
	# Resolve the real foot height behind the held CG before revealing the scene.
	if tao != null and player != null:
		var from := player.global_position + Vector3.UP * 1.5
		var to := player.global_position - Vector3.UP * 2.0
		var ray := PhysicsRayQueryParameters3D.create(from, to, 1, [player.get_rid(), (tao as CollisionObject3D).get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			player.global_position.y = hit.position.y + 0.04
		player.reset_physics_interpolation()
		player.respawn_point = player.global_position
		DeathRespawn.activate(player, "中央广场", player.respawn_point, false)
		game_camera.initialized = false
		game_camera.follow(player, 1.0, Vector3.ZERO)
		# Match the visual greeting before the old CG frame dissolves.
		if first_meeting:
			var delta := player.global_position - tao.global_position
			tao.global_rotation.y = atan2(delta.x, delta.z)
	await get_tree().process_frame
	if CinematicFlow.hold.visible:
		await CinematicFlow.dissolve_hold(CinematicFlow.hold_dissolve)
	else:
		await CinematicFlow.reveal(0.55)
	_entry_handoff_active = false
	if first_meeting and is_instance_valid(tao) and is_instance_valid(workshop_hub):
		# Let the existing conversation set its map, alarm, wrench and task flags.
		var proxy: Node = workshop_hub.get("_taotao")
		if is_instance_valid(proxy):
			workshop_hub.call("_on_npc_talk", proxy)
			if workshop_hub.is_story_ui_open():
				return
	if player != null:
		player.movement_locked = false


func _build_volcanic_ground() -> void:
	var ground := Node3D.new()
	ground.name = "VolcanicGround"
	ground.set_script(load("res://scripts/chapter2/volcanic_ground.gd"))
	add_child(ground)


# ================================================================
# 三层石厅外壳（概念图口径）
# 台地不再是一片广场上的孤岛：每一层都是一块从拱廊脚到拱廊脚的整层石台，
# 前缘就是挡土立面，中央留出大阶梯。整关读成一个「向心的三层大厅」。
# ================================================================

func _shell_mat(color: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# 石厅外壳原来是一整片纯色，近了就是一块平板。挂上世界三平面石纹之后，
	# 相邻方块之间的纹理是连续的，远看才像一整圈砌出来的石墙。
	var rock := load("res://assets/chapter2/textures/rock_diffuse.png") as Texture2D
	if rock != null:
		m.albedo_texture = rock
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.4, 0.4, 0.4)
	return m


## 一整层石台：从地面砌到台面高度，前缘做成砌体立面——
## 基座挑边、壁柱、檐口、雉堞，让它读成承重石墙而不是一个悬浮的方盒子。
## 有拱廊带的那两层传 pilasters=false，竖向节奏交给拱券侧墩，避免两套构件打架。
func _shell_deck(cx: float, top_y: float, z_center: float, depth: float,
		width: float, mat: Material, pilasters := true) -> void:
	var h := top_y - 0.10
	var body := StaticBody3D.new()
	body.name = "HallDeck_%.1f" % top_y
	body.position = Vector3(cx, h * 0.5, z_center)
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, h, depth)
	shape.shape = box
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	# The lower slab continues beneath the courtyard paths and main stairs.
	if top_y == L0_Y:
		return
	var z_front := z_center + depth * 0.5
	# 基座挑边：墙脚一道加厚石基座，把立面从洞底接住
	_shell_trim_box(Vector3(cx, 0.42, z_front + 0.18), Vector3(width + 1.0, 0.72, 1.0), mat)
	if pilasters:
		# 壁柱：沿立面等距的竖向扶壁柱，打破大平面；中央大阶梯口让开
		var bay := 4.2
		var count := int(width / bay)
		for i in range(count + 1):
			var px := cx - width * 0.5 + bay * float(i)
			if absf(px - AXIS_X) < 3.2:
				continue
			_shell_trim_box(Vector3(px, 0.72 + (h - 1.4) * 0.5, z_front + 0.20),
					Vector3(0.95, h - 1.4, 0.42), mat)
	# 檐口：台面上沿一道外挑线脚
	_shell_trim_box(Vector3(cx, top_y + 0.16, z_front + 0.30),
			Vector3(width + 1.2, 0.5, 1.3), mat)
	# 雉堞压顶：檐口上再砌一排矮堞，远处看是天际线的齿
	var merlon_span := 2.4
	for i in range(int(width / merlon_span) + 1):
		var mx := cx - width * 0.5 + merlon_span * float(i)
		if absf(mx - AXIS_X) < 3.2:
			continue
		_shell_trim_box(Vector3(mx, top_y + 0.68, z_front + 0.22),
				Vector3(1.15, 0.55, 0.55), mat)
	# 背侧保留女儿墙线脚
	_shell_trim_box(Vector3(cx, top_y + 0.1, z_center - depth * 0.5 + 0.5),
			Vector3(width + 0.8, 0.45, 1.0), mat)


func _shell_trim_box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


## 前缘石券廊：侧墩外凸、券洞一直开到行走面、半圆拱顶 + 冠带压顶。
## 券洞里是深色内衬 + 零星道具（木门 / 书架 / 火盆 / 货箱），
## 每隔一洞一盏暖光——从下层广场看过去是真正「有进深、有人用」的拱廊。
func _shell_arcade_band(z: float, top_y: float, rise: float, ground_y: float,
		width: float, mat: Material) -> void:
	var frame := _shell_mat(Color(0.20, 0.21, 0.24), 0.95)
	var wood := _shell_mat(Color(0.23, 0.16, 0.11), 0.92)
	var wood_dark := _shell_mat(Color(0.15, 0.10, 0.07), 0.92)
	var count := 7
	var span := width / float(count)
	# 冠带：整条拱廊顶上的横石带，把拱群上沿兜住
	_shell_trim_box(Vector3(AXIS_X, top_y - rise * 0.06, z + 0.10),
			Vector3(width, 0.38, 0.7), frame)
	var niche_bottom := ground_y + 0.30
	var niche_top := top_y - rise * 0.14
	var arch_r := span * 0.29
	var box_top := niche_top - arch_r
	for i in range(count):
		var px := AXIS_X - width * 0.5 + span * (float(i) + 0.5)
		if absf(px - AXIS_X) < 3.6:
			continue
		# 券洞：深色内衬从行走面一直开到拱顶，读成可以走进去的拱廊
		_shell_trim_box(Vector3(px, (niche_bottom + box_top) * 0.5, z - 0.28),
				Vector3(span * 0.58, box_top - niche_bottom, 0.9), mat)
		var head := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = arch_r
		cyl.bottom_radius = arch_r
		cyl.height = 0.9
		head.mesh = cyl
		head.material_override = mat
		head.rotation.z = PI * 0.5
		head.position = Vector3(px, box_top, z - 0.28)
		add_child(head)
		var ring := MeshInstance3D.new()
		var rc := CylinderMesh.new()
		rc.top_radius = span * 0.34
		rc.bottom_radius = span * 0.34
		rc.height = 0.42
		ring.mesh = rc
		ring.material_override = frame
		ring.rotation.z = PI * 0.5
		ring.position = Vector3(px, box_top, z + 0.10)
		add_child(ring)
	# 侧墩：券洞之间外凸的整高墩柱
	for i in range(count + 1):
		var px := AXIS_X - width * 0.5 + span * float(i)
		if absf(px - AXIS_X) < 2.4:
			continue
		var pier_h := top_y - rise * 0.06 - niche_bottom
		_shell_trim_box(Vector3(px, niche_bottom + pier_h * 0.5, z + 0.18),
				Vector3(0.8, pier_h, 0.7), frame)
	# 拱后道具 + 暖光：一洞一景，火盆自带光
	var bay_x := [AXIS_X - 18.0, AXIS_X - 12.0, AXIS_X - 6.0,
			AXIS_X + 6.0, AXIS_X + 12.0, AXIS_X + 18.0]
	var kinds := ["door", "shelf", "brazier", "crates", "shelf", "door"]
	for k in range(bay_x.size()):
		match kinds[k]:
			"door":
				_arcade_door(Vector3(bay_x[k], ground_y, z), wood, wood_dark)
			"shelf":
				_arcade_shelf(Vector3(bay_x[k], ground_y, z), wood, wood_dark)
			"brazier":
				_arcade_brazier(Vector3(bay_x[k], ground_y, z + 0.9))
			"crates":
				_arcade_crates(Vector3(bay_x[k], ground_y, z + 0.5), wood)


## 拱廊道具 · 木门：双扇板门 + 门框 + 门楣，装在券洞里读成「后面的房间」。
func _arcade_door(at: Vector3, wood: Material, wood_dark: Material) -> void:
	for side in [-1.0, 1.0]:
		_shell_trim_box(at + Vector3(side * 0.95, 1.15, 0.0),
				Vector3(0.18, 2.3, 0.22), wood)
	_shell_trim_box(at + Vector3(0.0, 2.35, 0.0), Vector3(2.1, 0.22, 0.24), wood)
	_shell_trim_box(at + Vector3(0.0, 1.08, 0.0), Vector3(1.7, 2.0, 0.10), wood_dark)
	for side in [-1.0, 1.0]:
		_shell_trim_box(at + Vector3(side * 0.42, 1.08, 0.08),
				Vector3(0.8, 1.9, 0.05), wood)
		_shell_trim_box(at + Vector3(side * 0.30, 1.05, 0.16),
				Vector3(0.07, 0.07, 0.07), wood_dark)


## 拱廊道具 · 书架：背板 + 三层搁板 + 成摞的书，暖光从旁边一照就是「住人的地方」。
func _arcade_shelf(at: Vector3, wood: Material, wood_dark: Material) -> void:
	_shell_trim_box(at + Vector3(0.0, 1.1, -0.15), Vector3(1.9, 2.2, 0.10), wood_dark)
	for shelf_i in range(3):
		var sy := 0.45 + float(shelf_i) * 0.75
		_shell_trim_box(at + Vector3(0.0, sy, 0.05), Vector3(1.9, 0.08, 0.5), wood)
		for b in range(4):
			var bw := 0.22 + 0.1 * sin(float(b) * 2.3 + float(shelf_i))
			var bh := 0.34 + 0.16 * absf(sin(float(b) * 1.7 + float(shelf_i) * 2.0))
			_shell_trim_box(at + Vector3(-0.72 + float(b) * 0.48, sy + bh * 0.5 + 0.05, 0.08),
					Vector3(bw, bh, 0.34),
					_shell_mat(Color(0.32 + 0.1 * b, 0.16 + 0.05 * shelf_i, 0.10), 0.9))


## 拱廊道具 · 火盆：石盆 + 炭火发光体 + 一盏暖光，是拱廊夜色的主要光源。
func _arcade_brazier(at: Vector3) -> void:
	var stone := _shell_mat(Color(0.17, 0.16, 0.15), 0.95)
	var bowl := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.52
	bm.bottom_radius = 0.30
	bm.height = 0.55
	bowl.mesh = bm
	bowl.material_override = stone
	bowl.position = at + Vector3(0.0, 0.72, 0.0)
	add_child(bowl)
	for i in range(3):
		var a := TAU * float(i) / 3.0 + 0.5
		_shell_trim_box(at + Vector3(cos(a) * 0.3, 0.22, sin(a) * 0.3),
				Vector3(0.14, 0.5, 0.14), stone)
	var fire := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.36
	fm.bottom_radius = 0.42
	fm.height = 0.3
	fire.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.45, 0.12)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.38, 0.08)
	fmat.emission_energy_multiplier = 2.6
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.material_override = fmat
	fire.position = at + Vector3(0.0, 1.08, 0.0)
	add_child(fire)
	var lamp := OmniLight3D.new()
	lamp.position = at + Vector3(0.0, 1.5, 0.6)
	lamp.light_color = Color(1.0, 0.5, 0.2)
	lamp.light_energy = 2.0
	lamp.omni_range = 9.0
	lamp.shadow_enabled = false
	add_child(lamp)


## 拱廊道具 · 货箱：两三只叠放、略带转角，拱廊里也得有「搬东西的人」。
func _arcade_crates(at: Vector3, wood: Material) -> void:
	_shell_trim_box(at + Vector3(-0.3, 0.45, 0.0), Vector3(1.1, 0.9, 0.9), wood)
	_shell_trim_box(at + Vector3(0.65, 0.38, 0.2), Vector3(0.9, 0.76, 0.8), wood)
	_shell_trim_box(at + Vector3(-0.1, 1.28, 0.05), Vector3(0.8, 0.7, 0.7), wood)


## Boss 主炉：在现有炉口外面再包一层巨大的铆钉锅炉壳体，
## 把原来的平墙读成圆柱形炉体。
func _build_boss_boiler() -> void:
	var mouth := Vector3(AXIS_X, 26.03, -116.3)
	var metal := MAT.iron(Color(0.16, 0.145, 0.13))
	var trim := MAT.brass(Color(0.34, 0.29, 0.23))
	var iron := MAT.iron(Color(0.09, 0.085, 0.08))
	# 圆柱炉身的弧形分段
	for i in range(28):
		var a := TAU * float(i) / 28.0
		var seg := TAU * 8.8 / 28.0 * 1.08
		var panel := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(seg, 0.8, 8.4)
		panel.mesh = bm
		panel.position = mouth + Vector3(cos(a) * 8.8, sin(a) * 8.8, 0)
		panel.rotation.z = a + PI * 0.5
		panel.material_override = metal
		add_child(panel)
	# 正面法兰环 + 三道箍
	for spec in [[7.0, 9.4, -112.0, trim], [8.4, 9.4, -113.0, iron],
			[8.4, 9.4, -116.0, iron], [8.4, 9.4, -119.0, iron]]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = spec[0]
		torus.outer_radius = spec[1]
		torus.rings = 32
		torus.ring_segments = 6
		ring.mesh = torus
		ring.rotation.x = PI * 0.5
		ring.position = Vector3(mouth.x, mouth.y, spec[2])
		ring.material_override = spec[3]
		add_child(ring)
	# 铆钉、接缝和锈斑，让炉壳不是一块光滑金属
	var rust := MAT.rust()
	for i in range(24):
		var a := TAU * float(i) / 24.0
		var rivet := MeshInstance3D.new()
		var rm := SphereMesh.new()
		rm.radius = 0.12
		rm.height = 0.2
		rivet.mesh = rm
		rivet.position = Vector3(mouth.x + cos(a) * 8.7, mouth.y + sin(a) * 8.7, -111.7)
		rivet.material_override = trim
		add_child(rivet)
	for i in range(10):
		var a := TAU * float(i) / 10.0 + 0.23
		var patch := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.8 + 0.4 * sin(float(i) * 1.9), 0.3, 0.06)
		patch.mesh = pm
		patch.position = Vector3(mouth.x + cos(a) * 8.85, mouth.y + sin(a) * 8.85, -111.9)
		patch.rotation.z = a
		patch.material_override = rust
		add_child(patch)
	for i in range(6):
		var a := TAU * float(i) / 6.0 + 0.15
		var seam := MeshInstance3D.new()
		var sm2 := BoxMesh.new()
		sm2.size = Vector3(0.08, 7.6, 0.08)
		seam.mesh = sm2
		seam.position = Vector3(mouth.x + cos(a) * 8.9, mouth.y + sin(a) * 8.9, -111.82)
		seam.rotation.z = a
		seam.material_override = iron
		add_child(seam)
	# 顶部烟囱
	var stack := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 2.0
	sm.bottom_radius = 2.4
	sm.height = 9.0
	sm.radial_segments = 20
	stack.mesh = sm
	stack.position = Vector3(mouth.x, mouth.y + 10.5, -118.0)
	stack.material_override = metal
	add_child(stack)
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.8
	cm.bottom_radius = 2.8
	cm.height = 0.7
	cm.radial_segments = 20
	cap.mesh = cm
	cap.position = Vector3(mouth.x, mouth.y + 15.0, -118.0)
	cap.material_override = iron
	add_child(cap)
	# 左右粗管 + 侧罐
	for side in [-1.0, 1.0]:
		_pipe_world(Vector3(mouth.x + side * 8.5, mouth.y - 1.0, -113.0),
			Vector3(mouth.x + side * 12.0, mouth.y + 1.0, -108.0), 0.38, metal)
		_pipe_world(Vector3(mouth.x + side * 12.0, mouth.y + 1.0, -108.0),
			Vector3(mouth.x + side * 12.0, 17.0, -103.0), 0.38, metal)
		var tank := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 1.5
		tm.bottom_radius = 1.7
		tm.height = 5.0
		tm.radial_segments = 16
		tank.mesh = tm
		tank.position = Vector3(mouth.x + side * 14.0, 17.0, -108.0)
		tank.material_override = metal
		add_child(tank)
	# 炉口前方的压力表
	for sx in [-5.4, 5.4]:
		var gauge := MeshInstance3D.new()
		var gm := CylinderMesh.new()
		gm.top_radius = 0.5
		gm.bottom_radius = 0.5
		gm.height = 0.12
		gm.radial_segments = 16
		gauge.mesh = gm
		gauge.rotation.x = PI * 0.5
		gauge.position = Vector3(mouth.x + sx, mouth.y - 4.8, -111.4)
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(0.85, 0.62, 0.22)
		gmat.emission_enabled = true
		gmat.emission = Color(1.0, 0.5, 0.12)
		gmat.emission_energy_multiplier = 1.2
		gauge.material_override = gmat
		add_child(gauge)
	# 冷蓝洞顶补光，压住红色天空的平
	for sx in [-14.0, 0.0, 14.0]:
		var blue := OmniLight3D.new()
		blue.position = Vector3(mouth.x + sx, 34.0, -104.0)
		blue.light_color = Color(0.28, 0.40, 0.62)
		blue.light_energy = 3.0
		blue.omni_range = 44.0
		blue.shadow_enabled = false
		add_child(blue)


## 主炉：实体炉膛 + 熔岩瀑布。远景的 FurnaceFacade 保留，作为城市剪影。
## 概念图口径：圆炉口 + 双圈环形法兰 + 铆钉、7 m 分股长瀑、不规则岩缘水池、
## 两侧飞扶壁拱桥和高炉口。
func _build_main_furnace() -> void:
	var stone := MAT.stone(Color(0.21, 0.19, 0.175))
	var trim := MAT.brass(Color(0.31, 0.27, 0.22))
	var iron := MAT.iron(Color(0.12, 0.11, 0.10))
	var banner := MAT.cloth(Color(0.26, 0.045, 0.025))
	var z := -117.0
	var base_y := L3_Y
	var mouth_y := base_y + 11.5
	var r := 5.2
	var wall_h := 11.5 + r + 2.0

	# 炉体主墙：中间留 13 宽的方洞，洞里看到的其实是圆口——
	# 洞后垫一块 r7.6 的深色圆盘，透过方洞只能看到圆形内衬
	var ow := 13.0
	var open_top := mouth_y + r
	var open_bottom := mouth_y - r
	var body_w := 20.0
	var pier_w := (body_w - ow) * 0.5
	for side in [-1.0, 1.0]:
		_shell_body(Vector3(AXIS_X + side * (ow * 0.5 + pier_w * 0.5), base_y + wall_h * 0.5, z - 1.6),
				Vector3(pier_w, wall_h, 3.2), stone)
	_shell_body(Vector3(AXIS_X, (open_top + base_y + wall_h) * 0.5, z - 1.6),
			Vector3(ow, base_y + wall_h - open_top, 3.2), stone)
	_shell_body(Vector3(AXIS_X, (base_y + open_bottom) * 0.5, z - 1.6),
			Vector3(ow, open_bottom - base_y, 3.2), stone)
	# 墙体背后补一整块基座：炉体压到宴炉北缘之后，后半截会探出台地，
	# 没有这块基座就会悬空。
	_shell_body(Vector3(AXIS_X, base_y * 0.5, z - 3.0), Vector3(body_w, base_y, 7.0), stone)
	# 炉体两侧不再放整块方形扶壁：侧壁会正对玩家，读成一块巨大的灰板。
	# 改用下方贴墙的窄石箍和管道细节。
	for side in [-1.0, 1.0]:
		_shell_body(Vector3(AXIS_X + side * 13.5, base_y + 1.2, z + 1.0),
				Vector3(1.2, 2.4, 3.2), stone)
	# 炉体侧墙的分缝、横带和竖向金属压条，避免一整块“灰板”
	for side in [-1.0, 1.0]:
		var px: float = AXIS_X + side * (ow * 0.5 + pier_w * 0.5)
		for k in range(1, 6):
			var yy := base_y + wall_h * float(k) / 6.0
			_shell_trim_box(Vector3(px, yy, z + 0.02), Vector3(pier_w * 0.9, 0.14, 0.08), trim)
		for dx in [-2.4, 0.0, 2.4]:
			_shell_trim_box(Vector3(px + dx, base_y + wall_h * 0.5, z + 0.02),
					Vector3(0.3, wall_h, 0.1), trim)
		# 侧壁也要有横向石带，否则从场内看是一块纯黑侧板
		var side_x: float = AXIS_X + side * (ow * 0.5)
		for k in range(1, 6):
			_shell_trim_box(Vector3(side_x, base_y + wall_h * float(k) / 6.0, z - 1.6),
					Vector3(0.06, 0.14, 3.0), trim)
		for dz in [-1.1, 0.0, 1.1]:
			_shell_trim_box(Vector3(side_x, base_y + wall_h * 0.5, z - 1.6 + dz),
					Vector3(0.08, wall_h, 0.28), trim)

	# 圆形内衬：深色圆盘兜住光，把方洞读成圆口
	var liner := MeshInstance3D.new()
	var lc := CylinderMesh.new()
	lc.top_radius = 7.6
	lc.bottom_radius = 7.6
	lc.height = 0.5
	lc.radial_segments = 32
	liner.mesh = lc
	liner.rotation.x = PI * 0.5
	liner.position = Vector3(AXIS_X, mouth_y, z - 1.9)
	liner.material_override = _shell_mat(Color(0.04, 0.035, 0.03), 0.98)
	add_child(liner)

	# 炉膛：退到墙后的发光面
	var glow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = r - 0.6
	disc.bottom_radius = r - 0.6
	disc.height = 0.4
	disc.radial_segments = 32
	glow.mesh = disc
	glow.rotation.x = PI * 0.5
	glow.position = Vector3(AXIS_X, mouth_y, z - 1.3)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.58, 0.22)
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.45, 0.12)
	gm.emission_energy_multiplier = 2.2
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.material_override = gm
	add_child(glow)

	# 炉口放在法兰前，过载强度读取千席宴炉实际的蓄力进度。
	if workshop_hub != null:
		var blocks := workshop_hub.get("_blocks") as Ch02Blocks
		if blocks != null:
			_furnace_boss = blocks.get("_boss") as Ch02Boss
	if _furnace_boss != null:
		_furnace_heat = _furnace_boss.get_furnace_heat()
	_furnace_haze = HEAT.place(self, Vector3(AXIS_X, mouth_y + 1.0, z + 5.5),
			Vector2(9.8, 10.0), _furnace_heat, 100.0, false)
	_furnace_haze.name = "MainFurnaceHeatHaze"

	# 环形法兰：内圈铁箍 + 外圈石环 + 一圈铆钉，把炉口读成机械炉
	var flange_iron := MeshInstance3D.new()
	var fit := TorusMesh.new()
	fit.inner_radius = 4.75
	fit.outer_radius = 5.9
	fit.rings = 32
	fit.ring_segments = 6
	flange_iron.mesh = fit
	flange_iron.material_override = iron
	flange_iron.rotation.x = PI * 0.5
	flange_iron.position = Vector3(AXIS_X, mouth_y, z + 0.45)
	add_child(flange_iron)
	var flange_stone := MeshInstance3D.new()
	var fst := TorusMesh.new()
	fst.inner_radius = 5.9
	fst.outer_radius = 7.5
	fst.rings = 32
	fst.ring_segments = 6
	flange_stone.mesh = fst
	flange_stone.material_override = trim
	flange_stone.rotation.x = PI * 0.5
	flange_stone.position = Vector3(AXIS_X, mouth_y, z + 0.2)
	add_child(flange_stone)
	for i in range(12):
		var a := TAU * float(i) / 12.0
		var rivet := MeshInstance3D.new()
		var rb2 := BoxMesh.new()
		rb2.size = Vector3(0.34, 0.34, 0.5)
		rivet.mesh = rb2
		rivet.material_override = iron
		rivet.position = Vector3(AXIS_X + cos(a) * 5.35, mouth_y + sin(a) * 5.35, z + 0.72)
		add_child(rivet)
	# 券石：石环外再压一圈八块楔石，读出石作节奏
	for i in range(8):
		var a := TAU * float(i) / 8.0 + PI * 0.125
		var keystone := MeshInstance3D.new()
		var kb := BoxMesh.new()
		kb.size = Vector3(2.4, 1.1, 1.3)
		keystone.mesh = kb
		keystone.material_override = trim
		keystone.position = Vector3(AXIS_X + cos(a) * 7.9, mouth_y + sin(a) * 7.9, z + 0.3)
		keystone.rotation.z = a + PI * 0.5
		add_child(keystone)

	var key := OmniLight3D.new()
	key.position = Vector3(AXIS_X, mouth_y + 1.0, z + 5.0)
	key.light_color = Color(1.0, 0.52, 0.22)
	key.light_energy = 3.4
	# 范围收窄：洞顶在 21 m 处，打太远会把洞壳照成一块惨白的大平面
	key.omni_range = 30.0
	key.omni_attenuation = 1.1
	add_child(key)
	for side in [-1.0, 1.0]:
		var fill := OmniLight3D.new()
		fill.position = Vector3(AXIS_X + side * 12.0, base_y + 4.0, z + 8.0)
		fill.light_color = Color(1.0, 0.45, 0.18)
		fill.light_energy = 1.6
		fill.omni_range = 20.0
		fill.shadow_enabled = false
		add_child(fill)
		var side_fill := OmniLight3D.new()
		side_fill.position = Vector3(AXIS_X + side * 9.0, base_y + 9.0, z + 9.0)
		side_fill.light_color = Color(1.0, 0.42, 0.16)
		side_fill.light_energy = 1.8
		side_fill.omni_range = 18.0
		side_fill.shadow_enabled = false
		add_child(side_fill)

	# 立面洗墙：两盏从上前方擦过炉体，把黑墙拉出体积
	for side in [-1.0, 1.0]:
		var wash := OmniLight3D.new()
		wash.position = Vector3(AXIS_X + side * 16.0, base_y + 11.0, z + 9.0)
		wash.light_color = Color(1.0, 0.62, 0.34)
		wash.light_energy = 1.5
		wash.omni_range = 18.0
		wash.shadow_enabled = false
		add_child(wash)

	# 熔岩瀑布：总宽 7.2 m 分三股（2.4 / 2.8 / 2.4，股间留缝露出炉口辉光），
	# 从炉口垂到广场；口沿一道溢流唇托住三股水的起点
	var lip := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(7.6, 0.5, 1.1)
	lip.mesh = lb
	lip.material_override = iron
	lip.position = Vector3(AXIS_X, mouth_y + 1.1, z + 1.2)
	add_child(lip)
	var fall_widths := [2.4, 2.8, 2.4]
	var fall_offsets := [-2.5, 0.0, 2.5]
	var fall_top := mouth_y + 0.9
	var fall_bottom := base_y + 0.1
	for i in range(3):
		var fall := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(fall_widths[i], fall_top - fall_bottom)
		fall.mesh = qm
		fall.material_override = load("res://assets/chapter2/materials/mat_lava_fall.tres")
		fall.position = Vector3(AXIS_X + fall_offsets[i], (fall_top + fall_bottom) * 0.5, z + 1.4)
		add_child(fall)

	# 落点池：圆池外圈砌一圈大小不一的岩块，读成不规则岩缘
	var pool := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 8.0
	pc.bottom_radius = 8.6
	pc.height = 0.12
	pc.radial_segments = 32
	pool.mesh = pc
	pool.material_override = MAT.LAVA_POOL
	LAVA_ATMOSPHERE.set_pool_rim(pool, pc.top_radius)
	pool.position = Vector3(AXIS_X, base_y + 0.06, z + 5.5)
	add_child(pool)
	LAVA_ATMOSPHERE.add_vent(pool, Vector3(3.0, 0.32, 1.2), pc.top_radius)
	for i in range(14):
		var a := TAU * float(i) / 14.0 + 0.19 * sin(float(i) * 2.7)
		var rr := 8.4 + 0.7 * sin(float(i) * 3.1)
		var rock := MeshInstance3D.new()
		var rbm := BoxMesh.new()
		var rw := 1.6 + 1.1 * sin(float(i) * 1.9)
		rbm.size = Vector3(rw, 0.8 + 0.5 * absf(sin(float(i) * 2.3)), 1.2)
		rock.mesh = rbm
		rock.material_override = stone
		rock.position = Vector3(AXIS_X + cos(a) * rr, base_y + 0.45, z + 5.5 + sin(a) * rr)
		rock.rotation.y = -a
		add_child(rock)

	# 飞扶壁拱桥：从两侧扶壁墩顶连到炉体上部，拱身分段沿曲线排布
	for side in [-1.0, 1.0]:
		var a_start := Vector3(AXIS_X + side * 13.8, base_y + 12.4, z + 1.2)
		var a_end := Vector3(AXIS_X + side * 21.4, base_y + 6.6, z + 2.0)
		var segs := 7
		for i in range(segs):
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var mid := (t0 + t1) * 0.5
			var p0 := a_start.lerp(a_end, t0)
			var p1 := a_start.lerp(a_end, t1)
			# 拱腹上鼓：中段抬高，读出弓形拱桥
			p0.y += 2.2 * sin(PI * t0)
			p1.y += 2.2 * sin(PI * t1)
			var seg := MeshInstance3D.new()
			var sbm := BoxMesh.new()
			sbm.size = Vector3(1.5, 1.1, p0.distance_to(p1) + 0.35)
			seg.mesh = sbm
			seg.material_override = stone
			seg.position = (p0 + p1) * 0.5
			var dir := (p1 - p0).normalized()
			seg.rotation.y = atan2(dir.x, dir.z) - PI * 0.5
			add_child(seg)
		# 拱下开敞：只在拱腹两端加短柱，中段悬空才是飞扶壁
		_shell_body(Vector3(AXIS_X + side * 15.2, base_y + 7.2, z + 1.5),
				Vector3(1.6, 5.2, 2.0), stone)

	# 巨齿轮：炉体西侧，半径 3.5
	var gear := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.9
	torus.outer_radius = 3.8
	torus.rings = 24
	torus.ring_segments = 8
	gear.mesh = torus
	gear.material_override = iron
	gear.position = Vector3(AXIS_X - 15.0, base_y + 8.2, z + 1.6)
	gear.rotation.x = PI * 0.5
	add_child(gear)
	for i in range(6):
		var spoke := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(6.6, 0.5, 0.5)
		spoke.mesh = sb
		spoke.material_override = iron
		spoke.position = Vector3(AXIS_X - 15.0, base_y + 8.2, z + 1.6)
		spoke.rotation.z = PI * float(i) / 6.0
		add_child(spoke)

	# 垂坠长幡：窄长条从墙顶垂下，下摆开燕尾，替掉原来两块方补丁大布
	for side in [-1.0, 1.0]:
		for k in range(2):
			var bx: float = AXIS_X + side * (8.6 + float(k) * 3.0)
			var bl := 8.0 - float(k) * 1.8
			_long_banner(Vector3(bx, base_y + wall_h - 0.3, z + 1.9),
					1.05, bl, banner, iron)


## 垂坠长幡：一条窄布 + 下摆两片燕尾 + 顶端横杆，风一吹有分叉的尾坠感。
func _long_banner(top: Vector3, w: float, length: float,
		cloth: Material, iron: Material) -> void:
	var rod := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.05
	rm.bottom_radius = 0.05
	rm.height = w + 0.5
	rod.mesh = rm
	rod.material_override = iron
	rod.rotation.z = PI * 0.5
	rod.position = top + Vector3(0.0, 0.12, 0.0)
	add_child(rod)
	var strip := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(w, length - 0.7, 0.06)
	strip.mesh = sm
	strip.material_override = cloth
	strip.position = top + Vector3(0.0, -(length - 0.7) * 0.5, 0.0)
	add_child(strip)
	for side in [-1.0, 1.0]:
		var tail := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(w * 0.46, 0.9, 0.06)
		tail.mesh = tm
		tail.material_override = cloth
		tail.position = top + Vector3(side * w * 0.24, -(length - 0.7) - 0.32, 0.0)
		tail.rotation.z = side * 0.28
		add_child(tail)


## 沿轴线柱位布幡：两道大阶梯的梯口 / 落台各立一对旗杆，
## 杆顶挂燕尾长幡——玩家一路北上，幡就是路标。
func _build_axis_banners() -> void:
	var iron := _shell_mat(Color(0.12, 0.11, 0.10), 0.6)
	var red := _shell_mat(Color(0.30, 0.05, 0.03), 0.95)
	var charcoal := _shell_mat(Color(0.10, 0.10, 0.12), 0.95)
	# (位置, 幡色)：L0 梯口、L1 落台、L2 梯口、L2 落台，各一对
	var spots := [
		[Vector3(AXIS_X - 4.1, L0_Y, 1.6), red],
		[Vector3(AXIS_X + 4.1, L0_Y, 1.6), charcoal],
		[Vector3(AXIS_X - 4.1, L1_Y, -7.4), charcoal],
		[Vector3(AXIS_X + 4.1, L1_Y, -7.4), red],
		[Vector3(AXIS_X - 4.1, L1_Y, -49.4), red],
		[Vector3(AXIS_X + 4.1, L1_Y, -49.4), charcoal],
		[Vector3(AXIS_X - 4.1, L2_Y, -55.4), charcoal],
		[Vector3(AXIS_X + 4.1, L2_Y, -55.4), red],
	]
	for spot in spots:
		var base: Vector3 = spot[0]
		var cloth: Material = spot[1]
		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.09
		pm.bottom_radius = 0.12
		pm.height = 5.2
		pole.mesh = pm
		pole.material_override = iron
		pole.position = base + Vector3(0.0, 2.6, 0.0)
		add_child(pole)
		# 挂臂 + 燕尾幡，幡面朝南（玩家来的方向）
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(1.5, 0.09, 0.09)
		arm.mesh = am
		arm.material_override = iron
		arm.position = base + Vector3(0.0, 5.0, 0.0)
		add_child(arm)
		var strip := MeshInstance3D.new()
		var sm2 := BoxMesh.new()
		sm2.size = Vector3(1.25, 3.4, 0.05)
		strip.mesh = sm2
		strip.material_override = cloth
		strip.position = base + Vector3(0.0, 3.1, 0.42)
		add_child(strip)
		for side in [-1.0, 1.0]:
			var tail := MeshInstance3D.new()
			var tm2 := BoxMesh.new()
			tm2.size = Vector3(0.58, 0.8, 0.05)
			tail.mesh = tm2
			tail.material_override = cloth
			tail.position = base + Vector3(side * 0.31, 1.15, 0.42)
			tail.rotation.z = side * 0.26
			add_child(tail)


func _shell_body(center: Vector3, size: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.name = "HallBody"
	body.position = center
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)


func _build_hall_shell() -> void:
	var stone := _shell_mat(Color(0.145, 0.155, 0.18), 0.94)
	var recess := _shell_mat(Color(0.032, 0.035, 0.045), 0.98)
	var width := HALL_HALF * 2.0
	# 四层石台：L0 生活区 / L2 运输站 / L3 主炉广场（2F 只留建筑台面）
	_shell_deck(AXIS_X, L0_Y, 14.0, 26.0, width, stone)
	_shell_deck(AXIS_X, L2_Y, -44.0, 36.0, width, stone, false)
	_shell_deck(AXIS_X, L3_Y, -91.0, 54.0, width, stone, false)
	# 前缘券廊
	_shell_arcade_band(-8.0, L1_Y, L1_Y - L0_Y, L0_Y, width, recess)
	_shell_arcade_band(-26.0, L2_Y, L2_Y - L1_Y, L1_Y, width, recess)
	for spot in [
		[Vector3(AXIS_X, L1_Y + 4.4, -14.0), 2.6, 26.0],
		[Vector3(AXIS_X, L1_Y + 4.4, -34.0), 2.4, 26.0],
		[Vector3(AXIS_X, L2_Y + 4.4, -44.0), 2.8, 30.0],
		[Vector3(AXIS_X, L3_Y + 3.2, -74.0), 2.2, 20.0],
		[Vector3(AXIS_X, L3_Y + 4.0, -102.0), 2.6, 32.0],
		[Vector3(AXIS_X - 12.0, L0_Y + 2.8, -4.5), 1.8, 18.0],
		[Vector3(AXIS_X + 12.0, L0_Y + 2.8, -4.5), 1.8, 18.0],
		[Vector3(AXIS_X - 13.0, L1_Y + 3.0, -32.0), 1.8, 18.0],
		[Vector3(AXIS_X + 13.0, L1_Y + 3.0, -32.0), 1.8, 18.0],
		[Vector3(AXIS_X - 13.0, L2_Y + 3.0, -68.0), 1.8, 18.0],
		[Vector3(AXIS_X + 13.0, L2_Y + 3.0, -68.0), 1.8, 18.0],
	]:
		var lamp := OmniLight3D.new()
		lamp.position = spot[0]
		lamp.light_color = Color(1.0, 0.58, 0.30)
		lamp.light_energy = spot[1]
		lamp.omni_range = spot[2]
		lamp.shadow_enabled = false
		add_child(lamp)


## 收庭院：把两道拱廊往里推，让 21 m 半宽的庭院把台地包住。
func _restage_courtyard() -> void:
	var backdrop := get_node_or_null("FurnaceCityBackdrop")
	if backdrop == null:
		return
	var west := backdrop.get_node_or_null("WestArcades_box_stone")
	var east := backdrop.get_node_or_null("EastArcades_box_stone")
	if west == null or east == null:
		return
	var dx := 20.0
	for holder_name in ["WestArcades", "EastArcades"]:
		var first := backdrop.get_node_or_null(holder_name + "_box_stone")
		if first == null:
			continue
		var shift := dx if holder_name == "WestArcades" else -dx
		for part in backdrop.get_children():
			if String(part.name).begins_with(holder_name) and part is Node3D:
				(part as Node3D).position.x += shift

## One non-positional music source follows the entire volcanic cave/workshop map.
func _start_chapter_bgm() -> void:
	var soundtrack := load("res://assets/Audio/chapter2_central_square.mp3") as AudioStreamMP3
	if soundtrack == null:
		push_warning("Chapter 2 background music could not be loaded.")
		return
	soundtrack = soundtrack.duplicate() as AudioStreamMP3
	soundtrack.loop = true
	var music := AudioStreamPlayer.new()
	music.name = "Chapter2BGM"
	music.stream = soundtrack
	# 配乐走 BGM 总线：以后想单独压音乐，拉这一条就够，不用回来改调用点。
	# 刻意不叫 "Music"——第三章 final_banquet_hall 会探测同名总线，建成那样会连带改动它的混音。
	music.bus = AUDIO.resolve_bus("BGM")
	music.volume_db = -35.0
	music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music)
	music.play()
	create_tween().tween_property(music, "volume_db", -14.0, 1.4)


func _build_abandoned_warehouse() -> void:
	abandoned_warehouse = preload("res://scripts/chapter2/ch02_abandoned_warehouse.gd").new()
	abandoned_warehouse.name = "AbandonedReturnWarehouse"
	add_child(abandoned_warehouse)
	abandoned_warehouse.setup(self, player)

func _can_resume_checkpoint() -> bool:
	return not _meeting_after_cart and RunState.second_checkpoint.get("position") is Vector3


func _restore_saved_checkpoint() -> void:
	await get_tree().physics_frame
	if not is_instance_valid(player):
		return
	var at: Vector3 = RunState.second_checkpoint.get("position", Vector3.INF)
	var safe := player.unstuck._grounded_landing(player, at, 1.0) if at.is_finite() else Vector3.INF
	if safe == Vector3.INF:
		safe = player.respawn_point
	var title := String(RunState.second_checkpoint.get("name", "火山工坊入口")) if safe != player.respawn_point else "火山工坊入口"
	player.restore_checkpoint(safe)
	DeathRespawn.checkpoint = safe
	DeathRespawn.checkpoint_name = title


func _setup_death_checkpoints() -> void:
	DeathRespawn.add_checkpoint("火山工坊入口", player.respawn_point, 8.0)
	if is_instance_valid(workshop_hub):
		DeathRespawn.add_checkpoint("中央广场", workshop_hub.global_position, 12.0)
	var blocks: Node = workshop_hub.get("_blocks") if is_instance_valid(workshop_hub) else null
	if blocks != null:
		for entry in [["Checkpoint_Transport", "熔岩运输站"], ["Checkpoint_Core", "主炉控制区"], ["Checkpoint_Boss", "千席宴炉入口"]]:
			var at: Variant = _ch02_landmark(blocks, entry[0])
			if at != null:
				DeathRespawn.add_checkpoint(entry[1], at, 6.0)
	if _can_resume_checkpoint() and not _entry_handoff_active:
		_restore_saved_checkpoint()

func prepare_checkpoint_respawn() -> void:
	if riding:
		_dismount_from_cart()

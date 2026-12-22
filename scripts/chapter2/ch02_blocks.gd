class_name Ch02Blocks
extends Node3D
## 第二章 · 运输站 / 主炉控制区 / 千席宴炉（白模）
##
## 接在生活区闸门后面，一条直线走到底：
##   走廊 → 熔岩运输站（关 3 个喷气阀 + 清掉敌人 → 捷径门 + 食材升级）
##        → 主炉控制区（操作控制台）→ 千席宴炉（三招 + 两阀）
##
## 全部是盒子 + 圆柱，只求动线与建筑体量对；材质沿用第二章那几份。

signal transport_cleared
signal boss_defeated
signal boss_gate_opened

const ENEMY_SCRIPT := preload("res://scripts/chapter2/ch02_enemy.gd")
const VALVE_SCRIPT := preload("res://scripts/chapter2/ch02_valve.gd")
const OBJECTIVE := preload("res://scripts/chapter2/ch02_objective.gd")
const BOSS_SCRIPT := preload("res://scripts/chapter2/ch02_boss.gd")
const TAP_SCRIPT := preload("res://scripts/chapter2/ch02_overload_tap.gd")
const LAVA_SCRIPT := preload("res://scripts/chapter2/ch02_lava_zone.gd")
const HEAT := preload("res://scripts/chapter2/ch02_heat_haze.gd")
const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")

const STONE_MAT := "res://assets/chapter2/materials/mat_stone.tres"
const RETURN_LINE := preload("res://scripts/chapter2/ch02_return_line.gd")
const METAL_MAT := "res://assets/chapter2/materials/mat_metal.tres"
const CHARCOAL_MAT := "res://assets/chapter2/materials/mat_charred_tree.tres"
const EMBER_MAT := "res://assets/chapter2/materials/mat_ember.tres"

# 三个功能区抬到与石台地层相同的高度（3.6 / 7.4 / 11.2 米），
# 中间用斜廊连接。数值是相对生活区地面（0.58 米）的抬升量。
## 四层拓扑（概念图口径）：L0 营地 0.58 → L1 仓库/厨房 5.23
## → L2 运输站 9.88 → L3 主炉控制区 14.53。
## 层高 4.65 m（18 级 × 0.26）。
## 千席宴炉与控制区同层，用平台接缝连通，不再单独抬高一层。
const TRANSPORT_OFFSET := 9.26
const CORE_OFFSET := 13.91
const BOSS_OFFSET := 13.93

var origin := Vector3.ZERO
var player: Node3D

var _container: Node3D
var _transport_section: Node3D
var _core_section: Node3D
var _boss_section: Node3D

var _stone: Material
var _metal: Material
var _charcoal: Material
var _ember: Material
var _plank: StandardMaterial3D
var _track: StandardMaterial3D
var _panel: StandardMaterial3D
var _black: StandardMaterial3D

var _vents: Array = []
var _valves: Array = []
var _enemies: Array = []
var _alive := 0
var _valves_closed := 0
var _valve_hint_timer := 0.0
var _shortcut_door: StaticBody3D
var _upgrade: Node3D
var _boss_gate: StaticBody3D
var _boss
var _boss_lava: Area3D
var _console
var _elevator
var _rift
var _minecart: Node3D
var _cleared := false
var _guard_alive := true
var _steam_phase := 0.0
var _steam_damage_timer := 0.0


func setup(world_origin: Vector3, host_player: Node3D) -> void:
	origin = world_origin
	player = host_player
	_load_materials()
	_container = self
	_transport_section = _make_section("TransportSection", TRANSPORT_OFFSET)
	_container = _transport_section
	_build_transport()
	_container = self
	_core_section = _make_section("CoreSection", CORE_OFFSET)
	_container = _core_section
	_build_core_gate()
	_container = self
	_boss_section = _make_section("BossSection", BOSS_OFFSET)
	_container = _boss_section
	_build_boss_arena()
	_container = self


func _make_section(section_name: String, offset: float) -> Node3D:
	var section := Node3D.new()
	section.name = section_name
	section.position.y = offset
	add_child(section)
	return section


func _load_materials() -> void:
	_stone = load(STONE_MAT) as Material
	_metal = load(METAL_MAT) as Material
	_charcoal = load(CHARCOAL_MAT) as Material
	_ember = load(EMBER_MAT) as Material
	_plank = StandardMaterial3D.new()
	_plank.albedo_color = Color(0.18, 0.155, 0.14)
	_plank.roughness = 0.96
	# 地面自发光：运输站不能只靠几盏灯，否则一半地面是全黑的
	_plank.emission_enabled = true
	_plank.emission = Color(0.12, 0.055, 0.025)
	_plank.emission_energy_multiplier = 0.16
	var rock_path := "res://assets/chapter2/textures/rock_diffuse.png"
	var rock_tex: Texture2D = null
	if ResourceLoader.exists(rock_path):
		rock_tex = load(rock_path) as Texture2D
	if rock_tex != null:
		_plank.albedo_texture = rock_tex
		_plank.uv1_triplanar = true
		_plank.uv1_world_triplanar = true
		_plank.uv1_scale = Vector3(0.30, 0.30, 0.30)
	# 墙面：从灰白贴板改成火山石砌体，和台地群保持同一种材料语言
	_panel = StandardMaterial3D.new()
	_panel.albedo_color = Color(0.20, 0.17, 0.155)
	_panel.roughness = 0.95
	_panel.metallic = 0.02
	_panel.emission_enabled = true
	_panel.emission = Color(0.055, 0.035, 0.024)
	_panel.emission_energy_multiplier = 0.12
	if rock_tex != null:
		_panel.albedo_texture = rock_tex
		_panel.uv1_triplanar = true
		_panel.uv1_world_triplanar = true
		_panel.uv1_scale = Vector3(0.34, 0.34, 0.34)
	# 轨道地面：深色火山岩屑
	_track = StandardMaterial3D.new()
	_track.albedo_color = Color(0.23, 0.21, 0.195)
	_track.roughness = 0.82
	_track.emission_enabled = true
	_track.emission = Color(0.08, 0.045, 0.03)
	_track.emission_energy_multiplier = 0.12
	var granite_path := "res://assets/chapter2/textures/granite_speckle.png"
	if ResourceLoader.exists(granite_path):
		var granite := load(granite_path) as Texture2D
		if granite != null:
			_track.albedo_texture = granite
			_track.uv1_triplanar = true
			_track.uv1_world_triplanar = true
			_track.uv1_scale = Vector3(0.45, 0.45, 0.45)
	_black = StandardMaterial3D.new()
	_black.albedo_color = Color(0.02, 0.015, 0.012)
	_black.roughness = 1.0


# ------------------------------------------------------------------ 走廊
func _build_corridor(at: Vector3, length: float) -> void:
	var center := origin + at + Vector3(length * 0.5, 0, 0)
	_floor(center, Vector3(length, 0.4, 7.0))
	# 走廊改成低矮石护墙 + 石柱，不再是一条封顶的白盒子：
	# 玩家走在中间，两侧能看见台地和熔岩缝，空间才有「层」。
	for side in [-1.0, 1.0]:
		_box(Vector3(length, 0.95, 0.38), center + Vector3(0, 0.475, 3.55 * side), _panel)
		var count := maxi(2, int(length / 3.4))
		for i in range(count + 1):
			var x := -length * 0.5 + float(i) * length / float(count)
			_box(Vector3(0.62, 2.5, 0.62), center + Vector3(x, 1.25, 3.55 * side), _panel)
			_box(Vector3(0.86, 0.22, 0.86), center + Vector3(x, 2.55, 3.55 * side), _panel)
	_light(center + Vector3(0, 3.2, 0), Color(1.0, 0.55, 0.28), 1.4, 10.0)


# ------------------------------------------------------------------ 运输站
func _build_transport() -> void:
	var hall := origin + Vector3(28.0, 0, 0)
	_floor(hall, Vector3(36.0, 0.4, 36.0), _track)
	# 东墙保留两段；西墙整面取消，运输站直接向西敞开，
	# 接中层捷径平台 / B 仓库 / C 厨房，不再留一堵“中间的墙”。
	for z_side in [-1.0, 1.0]:
		_box(Vector3(0.26, 4.4, 14.0),
				hall + Vector3(18.0, 2.2, 11.0 * z_side), _panel)
	# 南北护墙全部取消：S1/N1 桥口和各条横向通道需要完全敞开。
	# 平台边缘的护栏统一由外层台地的锁链栏杆负责。

	# 门框：横梁和内框都比墙厚、并且**压进两侧墙体**。
	# 之前横梁和墙的端面刚好落在同一个平面，共面几何会 z-fighting，
	# 远处看就是门两侧那条一直跳的竖纹。
	for x_side in [-1.0, 1.0]:
		_box(Vector3(0.36, 1.0, 9.6), hall + Vector3(18.0 * x_side, 3.9, 0.0), _panel)
		for z_side in [-1.0, 1.0]:
			_box(Vector3(0.36, 4.4, 0.36),
					hall + Vector3(18.0 * x_side, 2.2, 4.0 * z_side), _panel)

	# 站牌：挂在大门正上方、墙外侧。牌面单独一块，不再像直接写在横梁上。
	var sign_x := hall.x - 18.0 - 0.28
	var sign_y := 4.0
	_box(Vector3(0.16, 1.0, 3.4), Vector3(sign_x, sign_y, hall.z), _charcoal)
	for z_side in [-1.0, 1.0]:
		_box(Vector3(0.34, 0.14, 0.14),
				Vector3(sign_x + 0.14, sign_y + 0.62, hall.z + 1.4 * z_side), _metal)
	var sign_label := Label3D.new()
	sign_label.text = "运输站"
	sign_label.font_size = 96
	sign_label.pixel_size = 0.005
	sign_label.position = Vector3(sign_x - 0.12, sign_y, hall.z)
	sign_label.rotation.y = -PI * 0.5
	sign_label.modulate = Color(1.0, 0.86, 0.55)
	sign_label.outline_size = 12
	sign_label.outline_modulate = Color(0.08, 0.05, 0.03)
	_container.add_child(sign_label)

	# 一盏小灯专门照牌子，暗洞里也读得清
	var sign_light := OmniLight3D.new()
	sign_light.position = Vector3(sign_x - 1.0, sign_y + 0.5, hall.z)
	sign_light.light_color = Color(1.0, 0.78, 0.5)
	sign_light.light_energy = 1.3
	sign_light.omni_range = 6.0
	sign_light.shadow_enabled = false
	_container.add_child(sign_light)

	# 门口两侧塞几块岩石：这个门是「从岩体里凿出来的」，不该是插在地台上的方盒子
	for spot in [
		[-18.9, 3.2, 1.4, 0.7],
		[-18.9, -3.2, 1.7, 2.1],
		[-19.9, 3.7, 1.1, 4.0],
		[-19.8, -3.8, 1.5, 1.1],
	]:
		_place_model("rock.glb", hall + Vector3(spot[0], 0.0, spot[1]), spot[2], spot[3])

	# 运输线：轨道转 90°，沿南北向贯通整个运输站（与全场轴线同向）。
	# 轨距收到 1.9 m 对上矿车轮距，双轨 + 枕木 + 两端缓冲器。
	# 轨道只做视觉：主路上要允许玩家直接跨过去，不再用 0.5m 高的枕木挡路。
	for side in [-1.0, 1.0]:
		var rail := _box(Vector3(0.16, 0.12, 34.0), hall + Vector3(0.95 * side, 0.26, 0.0), _metal)
		rail.collision_layer = 0
	for i in 9:
		var zt := -15.0 + 3.75 * float(i)
		var sleeper := _box(Vector3(3.2, 0.5, 0.5), hall + Vector3(0.0, 0.25, zt), _charcoal)
		sleeper.collision_layer = 0
	# 两端缓冲器：铸铁块 + 横梁，轨道「贯通」到站口读得出来
	for end_z in [-17.2, 17.2]:
		var stop := _box(Vector3(2.6, 0.7, 0.5), hall + Vector3(0.0, 0.6, end_z), _metal)
		stop.collision_layer = 0
		var post_a := _box(Vector3(0.4, 1.4, 0.4), hall + Vector3(-1.4, 0.7, end_z), _charcoal)
		post_a.collision_layer = 0
		var post_b := _box(Vector3(0.4, 1.4, 0.4), hall + Vector3(1.4, 0.7, end_z), _charcoal)
		post_b.collision_layer = 0

	# 三个喷口 + 三个阀门：关掉喷口才能安全穿过轨道区。
	# 喷口沿轨道两侧交替布置，不占轨道本体。
	var vent_x := [-5.4, 5.4, -5.4]
	for i in 3:
		var zt := -9.0 + 9.0 * float(i)
		_vents.append(_steam_vent(hall + Vector3(vent_x[i], 0.0, zt)))
		var valve := VALVE_SCRIPT.new()
		valve.name = "Valve_%d" % i
		valve.label = "%d 号喷气阀" % (i + 1)
		valve.position = hall + Vector3(vent_x[i] + (1.9 if vent_x[i] > 0.0 else -1.9), 0.0, zt + 1.2)
		_container.add_child(valve)
		valve.turned.connect(_on_valve_turned.bind(i))
		valve.block_reason = _transport_valve_block.bind(i)
		_valves.append(valve)

	# 蒸汽机械：锅炉 + 管线 + 抽气泵，让运输站读成一台活着的机器
	_build_steam_machinery(hall)

	# 敌人：占着运输线的敌对单位（避开轨道中线和机械位）
	var sentries := [
		[Vector3(-6, 0, -8), ENEMY_SCRIPT.FoodKind.PUDDING],
		[Vector3(6, 0, 8), ENEMY_SCRIPT.FoodKind.POPCORN],
		[Vector3(14, 0, -6), ENEMY_SCRIPT.FoodKind.FLATBREAD],
		[Vector3(6, 0, 12), ENEMY_SCRIPT.FoodKind.PUDDING],
		[Vector3(15, 0, 3), ENEMY_SCRIPT.FoodKind.FLATBREAD],
	]
	for i in sentries.size():
		var sentry: Array = sentries[i]
		var enemy := ENEMY_SCRIPT.new()
		enemy.name = "LineHolder"
		enemy.food_kind = sentry[1]
		enemy.position = hall + (sentry[0] as Vector3)
		_container.add_child(enemy)
		enemy.died.connect(_on_enemy_died.bind(i))
		_enemies.append(enemy)
		_alive += 1
		# 只在运输站里活动：出了这块矩形就回原位，不会追进生活区
		enemy.configure_bounds(Rect2(
				hall.x - 17.0, hall.z - 17.0, 34.0, 34.0))

	# 捷径门：清完才升起来
	_shortcut_door = _box(Vector3(0.5, 4.0, 7.0), hall + Vector3(18.0, 2.0, 0.0), _panel)

	# 食材升级：清完才出现
	_upgrade = _make_upgrade(hall + Vector3(12.0, 0.4, -12.0))
	_upgrade.visible = false

	# 路灯：沿轨道两侧南北各四根，把贯通运输线整条照亮
	for i in 4:
		var lamp_z := -12.0 + 9.0 * float(i)
		for side in [-1.0, 1.0]:
			var foot := hall + Vector3(10.0 * side, 0.0, lamp_z)
			_box(Vector3(0.16, 3.4, 0.16), foot + Vector3(0, 1.7, 0), _metal)
			_lamp_head(foot + Vector3(0, 3.5, 0))
			_light(foot + Vector3(0, 3.2, 0), Color(1.0, 0.56, 0.16), 2.1, 13.0)
	_light(hall + Vector3(0, 6.0, 0), Color(1.0, 0.5, 0.22), 1.6, 26.0)
	_add_checkpoint("Checkpoint_Transport", Vector3(origin.x + 12.0, 1.0, origin.z), "运输站")
	_restore_station()


## 蒸汽机械：西墙一台锅炉（罐体 + 支座 + 压力表 + 顶管），
## 东墙一列竖管 + 横联管，南侧两台抽气泵（跷梁往复摆动）。
## 全部纯静态盒/柱 + 一个 Tween，不进碰撞（机器本体用 _box 有碰撞，横梁避让动线）。
func _build_steam_machinery(hall: Vector3) -> void:
	# 锅炉：卧罐沿南北躺，两个砖支座
	var boiler := MeshInstance3D.new()
	var bt := CylinderMesh.new()
	bt.top_radius = 1.15
	bt.bottom_radius = 1.15
	bt.height = 4.6
	boiler.mesh = bt
	boiler.material_override = _metal
	boiler.rotation.x = PI * 0.5
	boiler.position = hall + Vector3(-14.5, 1.55, 6.0)
	_container.add_child(boiler)
	for bz in [4.0, 8.0]:
		_box(Vector3(2.4, 0.9, 1.2), hall + Vector3(-14.5, 0.45, bz), _charcoal)
	# 封头 + 检修孔铆圈 + 压力表
	_shell_machinery_box(Vector3(2.6, 2.6, 0.3), hall + Vector3(-14.5, 1.55, 8.45), _metal)
	var gauge := MeshInstance3D.new()
	var gt := CylinderMesh.new()
	gt.top_radius = 0.28
	gt.bottom_radius = 0.28
	gt.height = 0.2
	gauge.mesh = gt
	gauge.material_override = _ember
	gauge.rotation.x = PI * 0.5
	gauge.position = hall + Vector3(-14.5, 2.1, 8.65)
	_container.add_child(gauge)
	# 顶管：从罐顶竖到接近站台顶
	_shell_machinery_box(Vector3(0.36, 3.2, 0.36), hall + Vector3(-14.5, 3.6, 6.0), _metal)
	_shell_machinery_box(Vector3(0.36, 0.36, 3.0), hall + Vector3(-14.5, 5.2, 4.6), _metal)

	# 东墙管线：四根立管 + 一条横联管 + 弯头
	for pz in [-12.0, -4.0, 4.0, 12.0]:
		_shell_machinery_box(Vector3(0.3, 3.6, 0.3),
				hall + Vector3(16.8, 1.8, pz), _metal)
		_shell_machinery_box(Vector3(0.4, 0.4, 0.4),
				hall + Vector3(16.8, 3.7, pz), _ember)
	_shell_machinery_box(Vector3(0.3, 0.3, 26.0),
			hall + Vector3(16.8, 3.4, 0.0), _metal)

	# 抽气泵 ×2：基座 + 立柱 + 跷梁（往复摆）+ 配重球
	for k in 2:
		var pump := Node3D.new()
		pump.name = "SteamPump_%d" % k
		pump.position = hall + Vector3(12.5, 0.0, -4.0 + 11.0 * float(k))
		_container.add_child(pump)
		_make_non_blocking(pump)
		var base := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.6, 0.7, 1.8)
		base.mesh = bm
		base.material_override = _charcoal
		base.position = Vector3(0.0, 0.35, 0.0)
		pump.add_child(base)
		var post := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.18
		pm.bottom_radius = 0.22
		pm.height = 2.6
		post.mesh = pm
		post.material_override = _metal
		post.position = Vector3(0.0, 2.0, 0.0)
		pump.add_child(post)
		var beam := MeshInstance3D.new()
		var bmm := BoxMesh.new()
		bmm.size = Vector3(3.6, 0.22, 0.3)
		beam.mesh = bmm
		beam.material_override = _metal
		beam.position = Vector3(0.0, 3.3, 0.0)
		pump.add_child(beam)
		for beam_side in [-1.0, 1.0]:
			var rod := MeshInstance3D.new()
			var rm := CylinderMesh.new()
			rm.top_radius = 0.07
			rm.bottom_radius = 0.07
			rm.height = 1.1
			rod.mesh = rm
			rod.material_override = _metal
			rod.position = Vector3(beam_side * 1.7, 2.7, 0.0)
			pump.add_child(rod)
			var head := MeshInstance3D.new()
			var hm := CylinderMesh.new()
			hm.top_radius = 0.3
			hm.bottom_radius = 0.3
			hm.height = 0.5
			head.mesh = hm
			head.material_override = _ember
			head.position = Vector3(beam_side * 1.7, 2.15, 0.0)
			pump.add_child(head)
		# 跷梁往复摆：机器「活着」的最直接读法
		var swing := create_tween().set_loops()
		swing.tween_property(beam, "rotation:z", 0.16, 0.9) \
				.set_trans(Tween.TRANS_SINE)
		swing.tween_property(beam, "rotation:z", -0.16, 0.9) \
				.set_trans(Tween.TRANS_SINE)


func _shell_machinery_box(size: Vector3, center: Vector3, material: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = material
	mi.position = center
	_container.add_child(mi)


func _steam_vent(pos: Vector3) -> Node3D:
	var vent := Node3D.new()
	vent.position = pos
	_container.add_child(vent)
	_box(Vector3(1.4, 0.3, 1.4), Vector3(0, 0.15, 0), _metal).reparent(vent)
	var steam := CPUParticles3D.new()
	steam.amount = 26
	steam.lifetime = 1.6
	steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	steam.emission_sphere_radius = 0.4
	steam.direction = Vector3(0, 1, 0)
	steam.spread = 12.0
	steam.initial_velocity_min = 2.0
	steam.initial_velocity_max = 3.4
	steam.gravity = Vector3(0, 1.2, 0)
	steam.scale_amount_min = 0.7
	steam.scale_amount_max = 1.35
	steam.color = Color(0.93, 0.92, 0.9, 0.34)
	HEAT.style_steam(steam, 1.5)
	steam.position = Vector3(0, 0.3, 0)
	vent.add_child(steam)
	HEAT.place(vent, Vector3.UP * 2.05, Vector2(2.8, 3.8), 5.8, 40.0)
	return vent


func _make_upgrade(pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = pos
	_container.add_child(node)
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.45, 0.45, 0.45)
	box.mesh = mesh
	box.material_override = _ember
	box.position.y = 0.6
	node.add_child(box)
	var light := OmniLight3D.new()
	light.position.y = 0.8
	light.light_color = Color(1.0, 0.65, 0.25)
	light.light_energy = 1.4
	light.omni_range = 5.0
	node.add_child(light)
	var pickup := Ch02Pickup.new()
	pickup.name = "IngredientPickup"
	pickup.interact_range = 2.6
	pickup.prompt_text = "按 [F] 取走配料箱里的东西"
	pickup.flag_key = "ch02.upgrade"
	pickup.items = ["chocolate", "sugar"]
	pickup.message = "拿到巧克力、糖各一份。料理手记：巧克力＋糖 → 熔岩硬糖，短时提升攻击。"
	node.add_child(pickup)
	return node


# ------------------------------------------------------------------ 主炉控制区
func _build_core_gate() -> void:
	var room := origin + Vector3(62.0, 0, 0)
	# 台面往西多铺 7 m：帐篷挪到西半侧、放大到 1.25 倍后，帐体要有地方落，
	# 同时把南面那 6 m 门洞（x -42..-36）整条让出来，人上楼不再被帐角堵住。
	# 帐背落在 -55.44，台面到 -56，留 0.5 m 台沿，不然帐基贴着台边像要掉下去。
	_floor(room + Vector3(-3.5, 0, 0), Vector3(27.0, 0.4, 22.0))
	# 主路改成沿 -Z 叠层后，控制区的主门必须开在南北两面：
	# 南面接 L1→L2 大阶梯，北面接千席宴炉；东西两面留作侧门。
	# 西半段墙跟着台面一起往西延长，东半段不动。
	for z_side in [-1.0, 1.0]:
		_box(Vector3(14.0, 5.0, 0.6), room + Vector3(-10.0, 2.5, 11.0 * z_side), _panel)
		_box(Vector3(7.0, 5.0, 0.6), room + Vector3(6.5, 2.5, 11.0 * z_side), _panel)
	_box(Vector3(6.0, 1.6, 0.6), room + Vector3(0, 4.2, -11.0), _panel)
	_box(Vector3(6.0, 1.6, 0.6), room + Vector3(0, 4.2, 11.0), _panel)

	# 控制台
	_console = VALVE_SCRIPT.new()
	_console.name = "CoreConsole"
	_console.label = "主炉控制台"
	_console.interact_range = 3.2
	_console.position = room + Vector3(4.0, 0, 0)
	_container.add_child(_console)
	_console.turned.connect(_on_console_used)

	# 通往 Boss 的门：北墙（-Z 侧，z-78）正中，正对千席宴炉
	_boss_gate = _box(Vector3(6.0, 2.4, 0.6), room + Vector3(0, 1.2, -11.0), _panel)
	_boss_gate.name = "BossGate"
	if Ch02State.has("ch02.console") or Ch02State.has("ch02.boss_down"):
		_boss_gate.position.y += 4.6
		_console.closed = true
	_light(room + Vector3(0, 4.0, 0), Color(0.9, 0.6, 0.3), 1.6, 16.0)
	_add_checkpoint("Checkpoint_Core", Vector3(origin.x + 54.0, 1.0, origin.z), "主炉控制区")


## 前三个台地：运输站、仓库能源、小厨房分流。缺一项都开不了控制台。
func _terraces_cleared() -> bool:
	return bool(Ch02State.get_flag("ch02.area_transport", false)) \
			and bool(Ch02State.get_flag("ch02.golden_learned", false)) \
			and bool(Ch02State.get_flag("ch02.has_energy", false)) \
			and bool(Ch02State.get_flag("ch02.energy_branch_set", false))


## 帐篷线是主线的最后一块：拿到抽屉里的食谱、做成那锅汤，才算准备好进主炉。
## 这两件事决定章末对白与第三章「帐篷里的手稿/那锅汤」是否成立，不能跳过。
func _tent_ready() -> bool:
	return bool(Ch02State.get_flag("ch02.recipe_found", false)) \
			and bool(Ch02State.get_flag("ch02.soup_done", false))


## 通往高层主炉区的条件：三个台地 + 帐篷线都处理完。
## 台地 D 的支阀仍是**可选支线**，不参与门禁。
func _all_terraces_done() -> bool:
	return _terraces_cleared() and _tent_ready()


func _on_console_used() -> void:
	if not _terraces_cleared():
		_announce("控制台锁着。运输站、原料仓库、备用小厨房，三处都得先处理完。")
		if _console != null:
			_console.set("closed", false)
		return
	if not _tent_ready():
		var recipe := bool(Ch02State.get_flag("ch02.recipe_found", false))
		var soup := bool(Ch02State.get_flag("ch02.soup_done", false))
		var missing := "抽屉里的食谱，和魔法台上那锅汤"
		if recipe:
			missing = "魔法台上那锅汤"
		elif soup:
			missing = "抽屉里的食谱"
		_announce("控制台锁着。炉外那顶紫帐篷里还差%s。" % missing)
		if _console != null:
			_console.set("closed", false)
		return
	Ch02State.set_flag("ch02.console", true)
	if _boss_gate != null:
		var tween := create_tween()
		tween.tween_property(_boss_gate, "position:y", _boss_gate.position.y + 4.6, 1.4) \
				.set_trans(Tween.TRANS_SINE)
	_announce("主炉控制台通了。升降道在下面，往下走。")
	boss_gate_opened.emit()


# ------------------------------------------------------------------ Boss
func _build_boss_arena() -> void:
	var center := origin + Vector3(96.0, 0, 0)
	var slab := CylinderMesh.new()
	slab.top_radius = 1.0
	slab.bottom_radius = 1.0
	slab.height = 0.4
	slab.radial_segments = 40
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = slab
	floor_mesh.scale = Vector3(18.5, 1.0, 18.5)
	floor_mesh.position = center + Vector3(0, -0.14, 0)
	floor_mesh.material_override = _plank
	_container.add_child(floor_mesh)

	var collider := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(37.0, 0.4, 37.0)
	shape.shape = box
	collider.position = center + Vector3(0, -0.16, 0)
	collider.add_child(shape)
	_container.add_child(collider)

	for i in 12:
		# 主路改沿 -Z 之后，入口在 +Z 一侧（面向主炉控制区），跳过那根柱；
		# 正北那根（i==9，z=-113）现在被压到炉体里，也跳过。
		if i == 3 or i == 9:
			continue
		var angle := TAU * float(i) / 12.0
		_box(Vector3(2.4, 5.0, 2.4),
				center + Vector3(cos(angle) * 17.0, 2.5, sin(angle) * 17.0), _charcoal)
	# 西侧留出入口
	# 场地照明：Boss 站的那一头最亮，入口一侧暗一点，玩家一进门就看得到目标
	_light(center + Vector3(0, 7.0, 0), Color(1.0, 0.42, 0.16), 2.6, 30.0)
	for i in 4:
		var ring_angle := TAU * float(i) / 4.0 + PI * 0.25
		_light(center + Vector3(cos(ring_angle) * 13.0, 4.5, sin(ring_angle) * 13.0),
				Color(1.0, 0.56, 0.24), 1.6, 16.0)
	# 地面也垫一层很弱的自发光，避免角落全黑
	var arena_floor := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 40
	arena_floor.mesh = disc
	arena_floor.scale = Vector3(18.0, 1.0, 18.0)
	arena_floor.position = center + Vector3(0, 0.08, 0)
	var warm := StandardMaterial3D.new()
	warm.albedo_color = Color(0.18, 0.165, 0.155)
	warm.roughness = 0.94
	warm.emission_enabled = true
	warm.emission = Color(0.09, 0.045, 0.026)
	warm.emission_energy_multiplier = 0.14
	if _plank.albedo_texture != null:
		warm.albedo_texture = _plank.albedo_texture
		warm.uv1_triplanar = true
		warm.uv1_world_triplanar = true
		warm.uv1_scale = Vector3(0.30, 0.30, 0.30)
	arena_floor.material_override = warm
	_container.add_child(arena_floor)

	_boss = BOSS_SCRIPT.new()
	_boss.name = "ThousandBanquet"
	_boss.position = center + Vector3(11.0, 0, 0)
	_container.add_child(_boss)
	_boss.defeated.connect(_on_boss_defeated)
	var play_center := center + Vector3(0, BOSS_OFFSET, 0)
	_boss.setup_arena(play_center, _arena_vent_points(play_center))

	# 二阶段熔岩沟伤害区：初始关闭，Boss 血量过半后开启
	_boss_lava = LAVA_SCRIPT.new()
	_boss_lava.name = "BossLavaTrench"
	_boss_lava.position = center + Vector3(0, 0.55, 0)
	_boss_lava.set("damage_per_tick", 10.0)
	_boss_lava.set("tick_interval", 0.7)
	var lava_shape := CollisionShape3D.new()
	var lava_box := BoxShape3D.new()
	lava_box.size = Vector3(1.8, 1.0, 28.0)
	lava_shape.shape = lava_box
	_boss_lava.add_child(lava_shape)
	_container.add_child(_boss_lava)
	_boss_lava.set_physics_process(false)

	# 场边三台手动蒸汽阀门：任意一台都能中断蓄力，关得越多硬直越长。
	# 规范要求「不依赖冰沙弹料理也能通关」，所以这里只靠跑位 + 关阀。
	# 故事大纲：「一个固定炉体、三种招式、两个场边阀门」。
	# 想改回三台，只改这个数组即可，Boss 的打断逻辑按「关了几个」算，与数量无关。
	var valve_spots := [
		Vector3(-7.0, 0, 4.0),
		Vector3(7.0, 0, 4.0),
	]
	var valve_index := 0
	for spot in valve_spots:
		var valve := VALVE_SCRIPT.new()
		valve.name = "ArenaValve_%d" % valve_index
		valve.label = "侧阀 %d" % (valve_index + 1)
		valve.accent = Color("4a8de2")
		valve.gated = true
		valve.hint_target = self
		valve.position = center + spot
		_container.add_child(valve)
		valve.turned.connect(_boss.on_valve_turned)
		_boss.register_valve(valve)
		valve_index += 1

	# 炉压取火口：贴在炉体朝场心那一侧。过载那 7.5 秒里它能借压力热锅出一份料理，
	# 但你人站在炉子边上就没法去关侧阀 —— 拿回血换输出，是选择不是白送。
	var tap := TAP_SCRIPT.new()
	tap.name = "OverloadTap"
	tap.position = center + Vector3(7.7, 0.0, -2.2)
	tap.boss = _boss
	tap.hint_target = self
	_container.add_child(tap)

	_build_elevator(center)
	_build_rift(center)
	var return_line := RETURN_LINE.new()
	return_line.name = "OldReturnLine"
	return_line.rotation.y = _rift.rotation.y
	return_line.position = _rift.position + Basis(Vector3.UP, _rift.rotation.y) * Vector3(0, 0.06, 3.35)
	_container.add_child(return_line)
	return_line.setup(_announce)
	if Ch02State.has("ch02.boss_down"):
		_boss.call("restore_defeated")
	_add_checkpoint("Checkpoint_Boss", Vector3(origin.x + 83.0, 1.0, origin.z), "千席宴炉")


## 升降平台：Boss 倒下后解锁，乘它进入第三章
func _build_elevator(center: Vector3) -> void:
	var script: Script = load("res://scripts/chapter2/ch02_elevator.gd") as Script
	if script == null:
		return
	_elevator = script.new()
	_elevator.name = "Elevator"
	_elevator.position = center + Vector3(12.0, 0.0, 6.0)
	_container.add_child(_elevator)


## 升降台后面那道岩壁：第二章真正的出口（新流程「七、你打开裂隙」）。
## 位置在升降台正后方的场边，正对场心，玩家走下升降台回头就能看见。
func _build_rift(center: Vector3) -> void:
	var script: Script = load("res://scripts/chapter2/ch02_rift.gd") as Script
	if script == null:
		return
	_rift = script.new()
	_rift.name = "Rift"
	_rift.position = center + Vector3(10.0, 0.0, 10.4)
	_rift.rotation.y = PI * 1.25
	_container.add_child(_rift)


func _arena_vent_points(center: Vector3) -> Array:
	var points: Array = []
	for i in 5:
		var angle := TAU * float(i) / 5.0
		points.append(center + Vector3(cos(angle) * 8.0, 0.0, sin(angle) * 8.0))
	return points


var _rockfall_clock := 0.0

func _process(delta: float) -> void:
	_tick_escape_rocks(delta)
	_tick_valve_hint(delta)
	_tick_station_steam(delta)
	if _boss_lava == null or not is_instance_valid(_boss_lava):
		return
	var phase_two: bool = _boss != null and is_instance_valid(_boss) \
			and _boss.has_method("is_phase_two") and bool(_boss.call("is_phase_two"))
	if phase_two != _boss_lava.is_physics_processing():
		_boss_lava.set_physics_process(phase_two)


## 三个喷气阀不同时点亮：只把离玩家最近、还没关的那个标红轮。
## 关掉一个后下一次刷新自动换下一个，玩家不用在三条支管之间来回找。
func _tick_valve_hint(delta: float) -> void:
	if _valves.is_empty():
		return
	_valve_hint_timer -= delta
	if _valve_hint_timer > 0.0:
		return
	_valve_hint_timer = 0.6
	_refresh_valve_hint()


func _refresh_valve_hint() -> void:
	if _valves.is_empty():
		return
	var target := -1
	if not _cleared:
		var player := get_tree().get_first_node_in_group("player") as Node3D
		var best := INF
		for i in _valves.size():
			var valve = _valves[i]
			if not is_instance_valid(valve) or bool(valve.get("closed")):
				continue
			var distance := 0.0
			if player != null:
				distance = player.global_position.distance_squared_to(
						(valve as Node3D).global_position)
			if distance < best:
				best = distance
				target = i
	for i in _valves.size():
		var valve = _valves[i]
		if is_instance_valid(valve) and valve.has_method("set_step_hint"):
			valve.call("set_step_hint", i == target)


func _on_boss_defeated() -> void:
	var cave := get_tree().current_scene
	if is_instance_valid(cave) and cave.get_node_or_null("MagicJourneyHud") != null and not Ch02State.has("ch02.boss_down"):
		RunState.magic_progress.gain(50)
	Ch02State.set_flag("ch02.boss_down", true)
	if _elevator != null and not bool(_elevator.get("_unlocked")):
		_elevator.call("_unlock")
	boss_defeated.emit()


# ------------------------------------------------------------------ 流程
func _on_valve_turned(index: int) -> void:
	Ch02State.set_flag("ch02.valve_%d_closed" % index, true)
	OBJECTIVE.note_valve_closed()
	# 一个阀门只管自己那个喷口：关一个少一个，
	# 而不是「三个都关完才一起停」——那样玩家会以为阀没起作用。
	if index >= 0 and index < _vents.size():
		_stop_vent(_vents[index])

	_valves_closed = 0
	for valve in _valves:
		if valve.closed:
			_valves_closed += 1
	_try_open_shortcut()
	if not _cleared:
		_announce_progress()
	# 关掉就立刻换下一个红轮，不等 0.6 秒轮询
	_refresh_valve_hint()


## 关阀与清怪走同一条通告：两个计数并成一行，只在某一边做完时补一句指路。
## 原先两条通告互相覆盖，先完成的会被后一条立刻吞掉。
func _announce_progress() -> void:
	var text := "喷气阀 %d/%d · 运输线 %d/%d" % [
		_valves_closed, _valves.size(), _enemies.size() - _alive, _enemies.size(),
	]
	if _valves_closed >= _valves.size():
		text += " · 清掉运输线上剩下的东西"
	elif _alive <= 0:
		text += " · 关掉剩下的喷气阀"
	_announce(text)


func _stop_vent(vent: Node3D) -> void:
	_set_steam(vent, false)


func _set_steam(vent: Node3D, emitting: bool) -> void:
	for child in vent.get_children():
		if child is CPUParticles3D and child.emitting != emitting:
			child.emitting = emitting
			vent.get_node("HeatHaze").call("fade_to", 5.8 if emitting else 0.0,
					0.12 if emitting else 0.30)


func _transport_valve_block(who: Node, index: int) -> String:
	if not Ch02State.has("ch02.wrench_taken"):
		return "阀杆卡住了，先去陶陶餐车取检修扳手"
	if index == 0 and _guard_alive:
		return "先清掉守在 1 号阀边的敌人"
	if index == 1 and who is Node3D and who.global_position.x < _valves[index].global_position.x:
		return "从管线外侧绕过去，才能够到 2 号阀"
	if index == 2 and _steam_phase < 2.1:
		return "等蒸汽停歇，再拧 3 号阀"
	return ""


func _tick_station_steam(delta: float) -> void:
	if _vents.size() < 3 or _valves[2].closed:
		return
	_steam_phase = fposmod(_steam_phase + delta, 4.8)
	var vent: Node3D = _vents[2]
	var blasting := _steam_phase < 2.1
	_set_steam(vent, blasting)
	_steam_damage_timer = maxf(0.0, _steam_damage_timer - delta)
	if blasting and _steam_damage_timer == 0.0 and is_instance_valid(player) \
			and player.global_position.distance_squared_to(vent.global_position + Vector3.UP * 0.7) < 5.0:
		player.call("take_damage", 8.0)
		_steam_damage_timer = 0.8


func _restore_station() -> void:
	var complete := Ch02State.has("ch02.area_transport")
	for i in _valves.size():
		var valve = _valves[i]
		if complete or Ch02State.has("ch02.valve_%d_closed" % i):
			valve.restore_closed()
			_stop_vent(_vents[i])
			_valves_closed += 1
	for i in _enemies.size():
		if complete or Ch02State.has("ch02.line_enemy_%d_down" % i):
			_enemies[i].queue_free()
			_alive -= 1
			if i == 0:
				_guard_alive = false
	Ch02State.set_flag(OBJECTIVE.VALVES, _valves_closed)
	Ch02State.set_flag(OBJECTIVE.KILLS, _enemies.size() - _alive)
	if _valves_closed == _valves.size() and _alive == 0:
		_try_open_shortcut()


func _on_enemy_died(index: int) -> void:
	if index == 0:
		_guard_alive = false
	Ch02State.set_flag("ch02.line_enemy_%d_down" % index, true)
	OBJECTIVE.note_kill()
	# 不能用「列表里还有没有活着的节点」判断：died 是在 queue_free 之前发的，
	# 那一帧所有敌人看起来都还活着。用计数才可靠。
	_alive = maxi(0, _alive - 1)
	_try_open_shortcut()
	if not _cleared:
		_announce_progress()


## 捷径门要同时满足：三个阀门全关 + 运输线上没有敌人
func _try_open_shortcut() -> void:
	if _cleared:
		return
	if _valves_closed < _valves.size() or _alive > 0:
		return
	_cleared = true
	Ch02State.set_flag("ch02.area_transport", true)
	# 运输线通了：远处一声铃，别贴脸响
	AUDIO.play_3d(self, "bell", global_position + Vector3(0.0, 3.0, -6.0), -14.0, 60.0)
	if _shortcut_door != null:
		var tween := create_tween()
		tween.tween_property(_shortcut_door, "position:y",
				_shortcut_door.position.y + 4.4, 1.4).set_trans(Tween.TRANS_SINE)
	if _upgrade != null and not Ch02State.has("ch02.upgrade"):
		_upgrade.show()
		_upgrade.get_node("IngredientPickup").add_to_group("interactable")
	_announce("运输设备恢复了。去站台看看进站的车。")
	_start_minecart()
	transport_cleared.emit()


func _announce(text: String) -> void:
	# 区块可能被挂进 Zone_* 分组节点下面，所以一路向上找带 _notice 的宿主
	var host := get_parent()
	while host != null:
		if host.has_method("_notice"):
			host.call("_notice", text)
			return
		host = host.get_parent()


## 台地入口的隐形重生点：掉进熔岩后不用从生活区重爬三层。
func _add_checkpoint(checkpoint_name: String, at: Vector3, label: String) -> void:
	var area := Area3D.new()
	area.name = checkpoint_name
	area.position = at
	area.collision_layer = 0
	area.collision_mask = 2
	_container.add_child(area)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5.0, 3.0, 7.0)
	shape.shape = box
	area.add_child(shape)
	area.set_meta("label", label)
	# Map landmark; DeathRespawn activates only after checking a grounded safe point.
	area.monitoring = false


# ------------------------------------------------------------------ 搭建工具
func _floor(center: Vector3, size: Vector3, surface: Material = null) -> void:
	_box(size, center + Vector3(0, -0.14, 0), surface if surface != null else _plank)
	# 旧白模那层 5 米厚黑底座已经不需要了：
	# 现在由 volcano_terraces 的功能区承重台体接住地板，保留 0.6 米只做边缘厚度。
	_box(Vector3(size.x - 0.4, 0.6, size.z - 0.4), center + Vector3(0, -0.6, 0), _charcoal)


func _make_non_blocking(node: Node) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 0
	for c in node.find_children("*", "CollisionObject3D", true, false):
		(c as CollisionObject3D).collision_layer = 0


func _box(size: Vector3, center: Vector3, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = center
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	if material != null:
		instance.material_override = material
	body.add_child(instance)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	_container.add_child(body)
	return body


func _lamp_head(pos: Vector3) -> void:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.44
	node.mesh = mesh
	node.position = pos
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.7, 0.34)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.58, 0.2)
	material.emission_energy_multiplier = 2.4
	node.material_override = material
	_container.add_child(node)


func _light(pos: Vector3, color: Color, energy: float, range_value: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = range_value
	light.shadow_enabled = false
	_container.add_child(light)


# ------------------------------------------------------------------ 拾取物
class Ch02Pickup extends Node3D:
	var interact_range := 2.6
	var prompt_text := "按 [F] 取走"
	var flag_key := ""
	var message := ""
	var items: Array = []

	func get_prompt() -> String:
		if not is_visible_in_tree() or Ch02State.has(flag_key):
			return ""
		return prompt_text

	func interact(_who: Node) -> void:
		if get_prompt().is_empty():
			return
		Ch02State.set_flag(flag_key, true)
		var list: Array = items if not items.is_empty() else ["chocolate", "sugar"]
		for item in list:
			RunState.cooking_inventory.add_ingredient(String(item))
		if message != "":
			var host := get_tree().current_scene
			if host != null and host.has_method("_notice"):
				host.call("_notice", message)
		get_parent().queue_free()


## 通用模型摆放：按包围盒缩放到目标高度、底面落地。
## GLB 的原始尺寸和朝向我们控制不了，所以一律走这里。
func _place_model(file: String, world_pos: Vector3, target_height: float, yaw := 0.0) -> Node3D:
	var path := "res://assets/chapter2/models/" + file
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var node := packed.instantiate() as Node3D
	if node == null:
		return null
	_container.add_child(node)
	node.position = Vector3.ZERO
	node.rotation = Vector3.ZERO
	node.scale = Vector3.ONE
	for shape in node.find_children("*", "CollisionShape3D", true, false):
		shape.queue_free()
	for body in node.find_children("*", "CollisionObject3D", true, false):
		if body != node:
			body.queue_free()
	var aabb := _model_aabb(node)
	var height := aabb.size.y
	if height < 0.01 or height > 200.0:
		push_warning("模型尺寸异常，已跳过：%s (height=%.3f)" % [file, height])
		node.queue_free()
		return null
	var factor := clampf(target_height / height, 0.001, 50.0)
	node.scale = Vector3.ONE * factor
	node.rotation.y = yaw
	node.global_position = world_pos + Vector3(0, -aabb.position.y * factor, 0)
	return node


func _model_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var inv := root.global_transform.affine_inverse()
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		var instance := mesh as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		var box: AABB = (inv * instance.global_transform) * instance.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result


## 运输线恢复之后，让小车真的动起来。
## 规范里「每个地点给玩家一个动作和一个变化」，这就是运输站的那个变化。
func _start_minecart() -> void:
	if _minecart != null:
		return
	var hall: Vector3 = origin + Vector3(28.0, 0.0, 0.0)
	_minecart = Node3D.new()
	_minecart.name = "Minecart"
	_minecart.position = hall + Vector3(0.0, 0.62, -8.0)
	_transport_section.add_child(_minecart)
	_make_non_blocking(_minecart)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.30, 0.22, 0.16)
	body_mat.roughness = 0.85
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.26, 0.24, 0.22)
	metal.metallic = 0.55
	metal.roughness = 0.45

	# 车头朝南，沿南北向轨道往返
	_minecart.rotation.y = PI * 0.5

	var bed := MeshInstance3D.new()
	var bed_mesh := BoxMesh.new()
	bed_mesh.size = Vector3(1.8, 0.35, 1.2)
	bed.mesh = bed_mesh
	bed.position.y = 0.45
	bed.material_override = body_mat
	_minecart.add_child(bed)

	# 车斗四壁
	for side in [-1.0, 1.0]:
		var wall := MeshInstance3D.new()
		var wall_mesh := BoxMesh.new()
		wall_mesh.size = Vector3(1.8, 0.5, 0.08)
		wall.mesh = wall_mesh
		wall.position = Vector3(0, 0.85, 0.56 * side)
		wall.material_override = body_mat
		_minecart.add_child(wall)

	# 四个轮子
	for wx in [-0.6, 0.6]:
		for wz in [-0.5, 0.5]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.22
			wheel_mesh.bottom_radius = 0.22
			wheel_mesh.height = 0.12
			wheel.mesh = wheel_mesh
			wheel.rotation.x = PI * 0.5
			wheel.position = Vector3(wx, 0.22, wz)
			wheel.material_override = metal
			_minecart.add_child(wheel)

	# 恢复后车辆只进站一次，停稳后才可检查。
	var tween := create_tween()
	tween.tween_property(_minecart, "position:z", hall.z + 3.0, 3.0).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func():
		var point := RETURN_LINE.point(_minecart, "InspectStationCart", Vector3(0, 0.8, 0),
			func() -> String: return "按 [F] 检查空车",
			func() -> void:
				Ch02State.set_flag("ch02.station_cart_checked", true)
				_announce("奶蛙：怎么是空的？去原料仓库看看发件簿。"))
		point.interact_range = 3.5)



func _tick_escape_rocks(delta: float) -> void:
	if not Ch02State.has("ch02.boss_down") or Ch02State.has("ch02.fuel_delivered"):
		return
	if not is_instance_valid(player) or player.global_position.y < 12.0 or player.get("movement_locked"):
		return
	_rockfall_clock -= delta
	if _rockfall_clock > 0.0:
		return
	_rockfall_clock = 3.2
	var at := player.global_position + Vector3(randf_range(-0.7, 0.7), 0.08, randf_range(-0.7, 0.7))
	var marker := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.6
	disc.bottom_radius = 1.6
	disc.height = 0.035
	marker.mesh = disc
	var warning := StandardMaterial3D.new()
	warning.albedo_color = Color(1.0, 0.28, 0.05, 0.55)
	warning.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	warning.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = warning
	add_child(marker)
	marker.global_position = at
	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(marker):
		return
	var rock := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.55
	mesh.height = 1.05
	mesh.radial_segments = 6
	mesh.rings = 3
	rock.mesh = mesh
	rock.material_override = _stone
	add_child(rock)
	rock.global_position = at + Vector3.UP * 5.0
	var fall := create_tween()
	fall.tween_property(rock, "global_position", at + Vector3.UP * 0.45, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fall.finished
	marker.queue_free()
	AUDIO.play_3d(self, "clank", at, -9.0, 18.0)
	if is_instance_valid(player) and player.global_position.distance_to(at) < 1.6 and not player.get("movement_locked"):
		player.call("take_damage", 8.0)
	await get_tree().create_timer(0.7).timeout
	if is_instance_valid(rock):
		rock.queue_free()

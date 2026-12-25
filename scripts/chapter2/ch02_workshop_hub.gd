extends Node3D
## 第二章 · 生活区（火山熔岩工坊前厅）
##
## 两种用法：
##   1) docked = true —— 由 volcano_cave 实例化，停靠在运输道出口，玩家一下矿车就正对它。
##   2) docked = false —— 独立场景（scenes/chapter2/ch02_workshop_hub.tscn），用于预览与无头自检。
##
## 生活区本身是一块抬起的地台：三面金属栅栏，东侧一道隔断墙和一道闸门。
## 「生活」和「危险」隔的就是这道门——玩家往东走，光先暗下来。

const CavePlayerScript = preload("res://scripts/chapter2/cave_player.gd")
const CameraScript = preload("res://scripts/third_person_camera.gd")
const NpcScript = preload("res://scripts/chapter2/ch02_npc.gd")
const DialogueScript = preload("res://scripts/chapter2/ch02_dialogue.gd")
const LinesScript = preload("res://scripts/chapter2/ch02_lines.gd")
const PropScript := preload("res://scripts/chapter2/ch02_prop.gd")
const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")

const TITLE_SCENE := "res://scenes/front_end.tscn"

const ROCK_MAT := "res://assets/chapter2/materials/mat_rock.tres"
const STONE_MAT := "res://assets/chapter2/materials/mat_stone.tres"
const METAL_MAT := "res://assets/chapter2/materials/mat_metal.tres"
const CHARCOAL_MAT := "res://assets/chapter2/materials/mat_charred_tree.tres"
const CANVAS_MAT := "res://assets/chapter2/materials/mat_canvas.tres"
const MESH_DIR := "res://assets/chapter2/meshes/"
const MODEL_DIR := "res://assets/chapter2/models/"
const GRIME_TEXTURE := "res://assets/chapter2/textures/floor_grime.png"

const ROOM_HALF_X := 16.0
const ROOM_HALF_Z := 12.0
const WALL_HEIGHT := 8.0
const WALL_THICK := 1.0

# 地台是一个椭圆：方盒子太像会议室，圆了才像「人在洞里圈出来的一块地方」
const DECK_RADIUS_X := 26.0
const DECK_RADIUS_Z := 21.0
const DECK_CENTER := Vector3(2.0, 0.0, 0.0)
# 西侧留口接运输道，东侧是闸门所在的隔断
const DECK_OPEN_ARC := 20.0

const CREAM := Color("fff2cf")
const ORANGE := Color("f28b2f")

## 陶陶走路的步速（m/s）。营地到台地 D 约 40 m，这个速度走完约 18 s，
## 读起来是「慢慢收拾完东西就上去」，不是赶路。
const TAOTAO_WALK_SPEED := 2.2

## true 时由 volcano_cave 接管：不建环境光、不建玩家、不建 HUD
var docked := false

var player: CavePlayer
var game_camera: Camera3D
var dialogue: Ch02Dialogue

var _rock: Material
var _stone: Material
var _metal: Material
var _charcoal: Material
var _canvas: Material
var _wood: StandardMaterial3D
var _black: StandardMaterial3D
var _plank: StandardMaterial3D
var _panel: StandardMaterial3D
var _marble: StandardMaterial3D
var _deck_stone: StandardMaterial3D

var _furnace_light: OmniLight3D
var _alarm_active := false
var _dock_bell: Node3D
var _hub_station: CookingStation
var _dock_steam: Array[Node3D] = []
var _alarm_time := 0.0
var _track_wrench: Node3D
var _rescue_voice: AudioStreamPlayer

var _prompt_panel: PanelContainer
var _prompt_label: Label
var _notice_panel: PanelContainer
var _notice_label: Label
var _card: PanelContainer

var _gate: StaticBody3D
var _gate_opened := false
var _ending := false
## 战后黑屏过渡旁白（只在 _start_ending 期间存在）
var _ending_caption: Label
## 台地 D（维修平台），由 volcano_cave 在构建后注入
var terrace_d
var _junction_pos := Vector3(-3.0, 0.0, -6.2)
var _junction_light: OmniLight3D
var _junction_ring: MeshInstance3D
var _stuck_valve
var _stuck_seen := false
var _stuck_started := false
var _shake_tween: Tween
var _taotao_body: Node3D
## 陶陶去工位的那段路：从餐车边走过去要穿营地、上中央大阶梯、再进台地 D，
## 全程 40 m 左右，所以用一个 tween 沿折线推，不能直接改 global_position。
var _taotao_walk_tween: Tween
var _taotao_conversation := false
var _robot_prop: Node3D
var _machine_clamps: Array[Node3D] = []
var _radio_panel_mat: StandardMaterial3D
var _machine_time := 0.0
var _after_stuck := false
var _after_rest := false
var _main_light: OmniLight3D
var _gate_x := 0.0
var _corridor_x := 0.0
var _blocks
var _choice: Ch02ChoiceUI
var _taotao
var _machine
var _npcs: Array = []
var _pending_flag := ""
## 这段对话是跟谁说的（line_key）。对话结束时用来判断该不该让陶陶动身。
var _talk_key := ""
var magic_call
var _scripted_call := false


func _ready() -> void:
	add_to_group("ch02_story_hub")
	_ensure_input_actions()
	_load_materials()
	if docked:
		_build_deck()
		_build_pipes()
		_build_living_space()
		_build_cottages()
		_build_garden()
		_build_loading_dock()
		_build_residents()
		_build_wounded()
		_build_living_props()
		_build_taotao()
		_build_machine()
		_build_dialogue()
		return
	_build_environment()
	_build_room()
	_build_pipes()
	_build_living_space()
	_build_cottages()
	_build_garden()
	_build_loading_dock()
	_build_residents()
	_build_wounded()
	_build_living_props()
	_build_taotao()
	_build_machine()
	_build_furnace_backdrop()
	_spawn_player()
	_build_hud()
	_build_dialogue()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_show_chapter_card()


## 由 volcano_cave 调用，把它的玩家和相机交进来
func bind_host(host_player: CavePlayer, host_camera: Camera3D) -> void:
	player = host_player
	game_camera = host_camera
	_apply_face_targets()
	if docked:
		_build_blocks()
		_restore_stuck_state()
		# 旧存档/重进：只要已经认识陶陶，门就该是开的
		if bool(Ch02State.get_flag("met_taotao", false)) and not _gate_opened:
			_gate_opened = true
			_open_gate()


func _process(delta: float) -> void:
	if Ch02State.has("ch02.story_cooked") and not Ch02State.has("ch02.cooking_dialogue_done") and not Ch02State.has("ch02.tent_seen") and not get_tree().paused and is_instance_valid(dialogue) and not dialogue.is_playing():
		_start_dialogue(LinesScript.cooking_success() if Ch02State.magic_call_status("ch02_call_evidence") == "completed" else TaoTaoCallLines.get_lines("ch02_call_evidence") + LinesScript.cooking_success(), "ch02.cooking_dialogue_done", "remote")
	_update_machine_parts(delta)
	if not docked and game_camera != null and player != null:
		game_camera.follow(player, delta, Vector3.ZERO)
	# 支阀改为主动与陶陶交互，不自动插入主线。
	if _furnace_light != null:
		if _alarm_active:
			_alarm_time += delta
			var pulse := 0.5 + 0.5 * sin(_alarm_time * 2.4)
			_furnace_light.light_energy = 1.5 + pulse * 1.5
		else:
			_furnace_light.light_energy = 1.2


func _unhandled_input(event: InputEvent) -> void:
	if docked:
		return  # 退场由 volcano_cave 统一处理
	if event.is_action_pressed("pause"):
		_return_to_title()


# ------------------------------------------------------------------ 材质与环境
func _load_materials() -> void:
	_rock = _load_mat(ROCK_MAT)
	_stone = _load_mat(STONE_MAT)
	_metal = _load_mat(METAL_MAT)
	_charcoal = _load_mat(CHARCOAL_MAT)
	_canvas = _load_mat(CANVAS_MAT)
	_wood = StandardMaterial3D.new()
	_wood.albedo_color = Color(0.30, 0.20, 0.13)
	_wood.roughness = 0.95
	_black = StandardMaterial3D.new()
	_black.albedo_color = Color(0.02, 0.015, 0.012)
	_black.roughness = 1.0
	# 木板地面与隔断钢板：洞窟本身环境光偏亮，地台不能再用浅色石材，否则整片发白
	_plank = StandardMaterial3D.new()
	_plank.albedo_color = Color(0.24, 0.17, 0.12)
	_plank.roughness = 0.92
	_panel = StandardMaterial3D.new()
	_panel.albedo_color = Color(0.26, 0.23, 0.21)
	_panel.roughness = 0.6
	_panel.metallic = 0.35
	# 自发光：亮度由材质保证。镜头怎么转、动态灯怎么被剔除，
	# 这块地板都是亮的——生活区不再「感应式」。
	_plank.emission_enabled = true
	_plank.emission = Color(0.34, 0.22, 0.14)
	_plank.emission_energy_multiplier = 0.16
	# 地板上有脏旧斑驳：恒亮之后层次只能靠纹理给，不能再靠明暗
	_apply_grime(_plank, 0.32)
	_apply_grime(_panel, 0.22)
	_panel.emission_energy_multiplier = 0.08
	# 隔断用灰色大理石，别再是一块光板
	_marble = StandardMaterial3D.new()
	_marble.albedo_color = Color(0.52, 0.51, 0.49)
	_marble.roughness = 0.45
	_marble.emission_enabled = true
	_marble.emission = Color(0.10, 0.10, 0.095)
	_marble.emission_energy_multiplier = 0.18
	var marble_path := "res://assets/chapter2/textures/granite_speckle.png"
	if ResourceLoader.exists(marble_path):
		var marble_tex := load(marble_path) as Texture2D
		if marble_tex != null:
			_marble.albedo_texture = marble_tex
			_marble.emission_texture = marble_tex
			_marble.uv1_triplanar = true
			_marble.uv1_world_triplanar = true
			_marble.uv1_scale = Vector3(0.55, 0.55, 0.55)
	_panel.emission_enabled = true
	_panel.emission = Color(0.16, 0.13, 0.11)
	_panel.emission_energy_multiplier = 0.08
	# 生活区地台：深色火山岩；保留正常受光，避免变成一块纯黑地板。
	_deck_stone = StandardMaterial3D.new()
	_deck_stone.albedo_color = Color(0.13, 0.13, 0.14)
	_deck_stone.roughness = 1.0
	_deck_stone.emission_enabled = false
	var deck_rock_path := "res://assets/chapter2/textures/rock_diffuse.png"
	if ResourceLoader.exists(deck_rock_path):
		var deck_rock := load(deck_rock_path) as Texture2D
		if deck_rock != null:
			_deck_stone.albedo_texture = deck_rock
			_deck_stone.uv1_triplanar = true
			_deck_stone.uv1_world_triplanar = true
			_deck_stone.uv1_scale = Vector3(0.28, 0.28, 0.28)
	if docked:
		# 洞内环境光压暗后，材质只需要略微压一点，压多了地台会变成一块黑地板
		for material in [_wood, _plank, _panel]:
			var base: Color = material.albedo_color
			material.albedo_color = Color(base.r * 0.75, base.g * 0.75, base.b * 0.75)
		# 金属是共享资源，必须复制一份再改，否则会把隧道里的金属一起改暗
		if _metal is StandardMaterial3D:
			var metal_copy: StandardMaterial3D = _metal.duplicate()
			var metal_base: Color = metal_copy.albedo_color
			metal_copy.albedo_color = Color(
					metal_base.r * 0.75, metal_base.g * 0.75, metal_base.b * 0.75)
			_metal = metal_copy



## 给材质贴一层很淡的脏旧纹理。用三平面映射，
## 这样圆柱地台、方块墙都不需要展开 UV，纹理也不会被拉伸。
func _apply_grime(material: StandardMaterial3D, world_scale: float) -> void:
	if not ResourceLoader.exists(GRIME_TEXTURE):
		return
	var texture := load(GRIME_TEXTURE) as Texture2D
	if texture == null:
		return
	material.albedo_texture = texture
	material.emission_texture = texture
	material.uv1_triplanar = true
	material.uv1_scale = Vector3(world_scale, world_scale, world_scale)
	material.uv1_world_triplanar = true
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

func _load_mat(path: String) -> Material:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Material


func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.075, 0.068)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# 原来 0.5 × 暖褐，压到上层的台地后基本是一片黑。抬到 0.62 并去掉一点红，
	# 让石头先「有形」，暖色仍然只由火盆和熔岩提供。
	env.ambient_light_color = Color(0.55, 0.47, 0.42)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	env.fog_enabled = true
	# 雾原来是 0.014 的暗褐：远处直接糊成黑块。降到 0.006 并提亮雾色，只留空气感。
	env.fog_light_color = Color(0.16, 0.115, 0.10)
	env.fog_density = 0.006
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-62, 28, 0)
	sun.light_color = Color(1.0, 0.82, 0.66)
	sun.light_energy = 0.34
	sun.shadow_enabled = false
	add_child(sun)


# ------------------------------------------------------------------ 独立场景的房间
func _build_room() -> void:
	_solid_box(Vector3(ROOM_HALF_X * 2.0, 1.0, ROOM_HALF_Z * 2.0), Vector3(0, -0.5, 0), _stone)

	_solid_box(Vector3(ROOM_HALF_X * 2.0, WALL_HEIGHT, WALL_THICK),
			Vector3(0, WALL_HEIGHT * 0.5, -ROOM_HALF_Z), _rock)
	_solid_box(Vector3(ROOM_HALF_X * 2.0, WALL_HEIGHT, WALL_THICK),
			Vector3(0, WALL_HEIGHT * 0.5, ROOM_HALF_Z), _rock)
	_solid_box(Vector3(WALL_THICK, WALL_HEIGHT, ROOM_HALF_Z * 2.0),
			Vector3(-ROOM_HALF_X, WALL_HEIGHT * 0.5, 0), _rock)

	_solid_box(Vector3(WALL_THICK, WALL_HEIGHT, 3.0),
			Vector3(ROOM_HALF_X, WALL_HEIGHT * 0.5, -10.5), _rock)
	_solid_box(Vector3(WALL_THICK, WALL_HEIGHT, 16.0),
			Vector3(ROOM_HALF_X, WALL_HEIGHT * 0.5, 4.0), _rock)
	_solid_box(Vector3(WALL_THICK, 1.1, 5.0),
			Vector3(ROOM_HALF_X, 0.55, -6.5), _stone)

	_solid_box(Vector3(ROOM_HALF_X * 2.0, 0.8, ROOM_HALF_Z * 2.0),
			Vector3(0, WALL_HEIGHT + 0.4, 0), _rock)

	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_solid_box(Vector3(1.6, WALL_HEIGHT, 1.6),
					Vector3(10.0 * sx, WALL_HEIGHT * 0.5, 6.5 * sz), _stone)

	_solid_box(Vector3(3.0, 4.0, 0.4), Vector3(-15.5, 2.0, 2.5), _black)
	_solid_box(Vector3(0.5, 4.4, 0.5), Vector3(-15.5, 2.2, 0.6), _metal)
	_solid_box(Vector3(0.5, 4.4, 0.5), Vector3(-15.5, 2.2, 4.4), _metal)
	_solid_box(Vector3(0.5, 0.5, 4.3), Vector3(-15.5, 4.2, 2.5), _metal)

	_build_room_fill()


## 房间是封闭的 8 米高盒子：原来的灯全挂在 3~4 米，天花板和墙的上半截没有任何东西照，
## 玩家爬上东侧那段楼梯往回看就是一片黑。这里补一层「高处的冷光」，
## 只提亮体积、不参与叙事，也不加阴影。
func _build_room_fill() -> void:
	for spot in [
		[Vector3(-11.0, 7.2, -8.0), Color(0.62, 0.70, 0.90), 1.15, 20.0],
		[Vector3(11.0, 7.2, -8.0), Color(0.62, 0.70, 0.90), 1.15, 20.0],
		[Vector3(-11.0, 7.2, 8.0), Color(0.70, 0.72, 0.86), 1.05, 20.0],
		[Vector3(11.0, 7.2, 8.0), Color(0.70, 0.72, 0.86), 1.05, 20.0],
	]:
		_add_omni(spot[0], spot[1], spot[2], spot[3])
	# 东侧楼梯口：玩家站在梯顶时唯一的光源，别让「楼上」变成剪影
	_add_omni(Vector3(14.6, 4.4, -2.0), Color(1.0, 0.76, 0.52), 1.3, 11.0)


# ------------------------------------------------------------------ 洞窟内的地台
## 停靠模式：不建墙、不建顶，只在洞窟地面之上抬起一块地台，三面栅栏 + 东侧闸门
func _build_deck() -> void:
	# 地台本体（椭圆台面、连续碰撞、东侧两面石墙）已预制体化，
	# 见 scenes/chapter2/deck/hub_deck.tscn；尺寸口径仍由 DECK_* 常量负责。
	var deck: Node3D = preload("res://scenes/chapter2/deck/hub_deck.tscn").instantiate()
	add_child(deck)

	# 东侧隔断的定位量仍在这里算：下游放台地 B/C/D 要用 _corridor_x
	var gate_x := DECK_CENTER.x + DECK_RADIUS_X * cos(deg_to_rad(DECK_OPEN_ARC))
	_gate_x = gate_x
	_corridor_x = DECK_CENTER.x + DECK_RADIUS_X - 0.5

	# 主通道不放整块闸门：门洞两侧石墙在预制体里，中央完全打开。
	# 生活区 → 运输站是固定主路，闸门只会在镜头里形成一堵多余白墙。
	_gate = null

	# 灯：主灯落在中心，门口一盏，两侧各一盏；再加一层冷色顶光，
	# 否则深色火山岩地台会被暖灯整体烤成一块橙色。
	_main_light = _add_omni(DECK_CENTER + Vector3(-4.0, 5.4, 0.0), Color(1.0, 0.80, 0.62), 2.2, 34.0)
	_add_omni(DECK_CENTER + Vector3(0.0, 9.0, 0.0), Color(0.55, 0.68, 0.95), 3.6, 40.0)
	_add_omni(DECK_CENTER + Vector3(-11.0, 3.2, 0.0), Color(1.0, 0.72, 0.5), 1.2, 18.0)
	_add_omni(Vector3(gate_x - 5.0, 3.2, 0.0), Color(1.0, 0.72, 0.5), 1.4, 18.0)
	_add_omni(DECK_CENTER + Vector3(8.0, 3.0, -12.0), Color(1.0, 0.7, 0.46), 1.0, 16.0)
	_add_omni(DECK_CENTER + Vector3(8.0, 3.0, 12.0), Color(1.0, 0.7, 0.46), 1.0, 16.0)
	_build_deck_fence()


## 生活区边缘栏杆：可见栅栏 + 实体墙，防止掉下去后跳不回来。
## 南侧隧道口、北侧大阶梯口、东侧主通道留缺口。
func _build_deck_fence() -> void:
	var packed: PackedScene = load("res://assets/chapter2/models/spooky_fence.glb")
	if packed == null:
		return
	var segments := 72
	var fence_spots: Array[Dictionary] = []
	for i in range(segments):
		var a := TAU * float(i) / float(segments)
		# 南侧隧道、北侧楼梯、东侧通道留口
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < deg_to_rad(13.0):
			continue
		if absf(wrapf(a + PI * 0.5, -PI, PI)) < deg_to_rad(13.0):
			continue
		if docked and absf(wrapf(a - PI, -PI, PI)) < deg_to_rad(9.0):
			continue # 旧退货仓库支线货运口
		if absf(wrapf(a, -PI, PI)) < deg_to_rad(10.0):
			continue
		var pos := DECK_CENTER + Vector3(cos(a) * 25.3, 0.58, sin(a) * 20.3)
		var tangent := Vector3(-sin(a) * 25.3, 0.0, cos(a) * 20.3).normalized()
		var yaw := atan2(tangent.x, tangent.z) - PI * 0.5
		var node: Node3D = packed.instantiate()
		node.name = "DeckFence_%d" % i
		node.position = pos
		node.rotation.y = yaw
		node.scale = Vector3.ONE * 1.3
		add_child(node)
		var body := StaticBody3D.new()
		body.name = "DeckFenceBody_%d" % i
		body.position = pos + Vector3(0, 0.6, 0)
		body.rotation.y = yaw
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.1, 1.2, 0.28)
		cs.shape = shape
		body.add_child(cs)
		add_child(body)
		fence_spots.append({"i": i, "pos": pos, "yaw": yaw})
	_build_deck_fence_trim(fence_spots)


## 外围栏杆的少量软装：藤蔓、陶盆和风灯。只挂在部分栏杆段上，
## 让边缘有生活痕迹，但不把整圈栅栏变成花架。
func _build_deck_fence_trim(spots: Array[Dictionary]) -> void:
	if spots.is_empty():
		return
	var vine_dark := StandardMaterial3D.new()
	vine_dark.albedo_color = Color(0.18, 0.27, 0.14)
	vine_dark.roughness = 1.0
	var vine_light := StandardMaterial3D.new()
	vine_light.albedo_color = Color(0.31, 0.40, 0.21)
	vine_light.roughness = 1.0
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color(0.34, 0.20, 0.14)
	clay.roughness = 0.95
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.95, 0.72, 0.42)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.55, 0.24)
	glow.emission_energy_multiplier = 1.2
	var root := Node3D.new()
	root.name = "DeckFenceTrim"
	add_child(root)
	for entry in spots:
		var i: int = int(entry["i"])
		var pos: Vector3 = entry["pos"]
		var yaw: float = float(entry["yaw"])
		var inward := DECK_CENTER - pos
		inward.y = 0.0
		if inward.length_squared() < 0.01:
			continue
		inward = inward.normalized()
		if i % 7 == 2 or i % 11 == 5:
			_add_fence_vine(root, pos, yaw, inward, i, vine_dark, vine_light)
		if i % 18 == 4:
			_add_fence_planter(root, pos, yaw, inward, clay, vine_dark, vine_light)
		elif i % 21 == 10:
			_add_fence_lantern(root, pos, yaw, inward, glow)


## 一段栏杆上的藤：沿扶手横爬一根，再垂一条。叶子是压扁的小盒子，
## 远看有层次，近看也不会抢过栅栏本身。
func _add_fence_vine(root: Node3D, pos: Vector3, yaw: float, inward: Vector3,
		seed: int, dark: Material, light: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1201 + seed * 17
	var anchor := Node3D.new()
	anchor.position = pos + inward * 0.10
	anchor.rotation.y = yaw
	root.add_child(anchor)
	# 横枝压在石栏顶面上，叶片往两侧垂一点，远看才像藤而不是一根悬空的线。
	var top_left := Vector3(-0.72, 1.06, 0.0)
	var top_right := Vector3(0.72, 1.04, 0.0)
	_add_tube(anchor, top_left, top_right, 0.018, dark)
	for j in 7:
		var p := top_left.lerp(top_right, float(j) / 6.0)
		p.y += rng.randf_range(-0.025, 0.045)
		var leaf := _add_box_part(anchor, Vector3(0.17, 0.024, 0.24),
				p + Vector3(0.0, 0.035, rng.randf_range(-0.05, 0.05)),
				light if j % 2 == 0 else dark)
		leaf.rotation = Vector3(rng.randf_range(-0.45, 0.45),
				rng.randf_range(0.0, TAU), rng.randf_range(-0.35, 0.35))
	var x := rng.randf_range(-0.40, 0.40)
	var points: Array[Vector3] = [Vector3(x, 1.04, 0.03)]
	for s in 3:
		points.append(points[s] + Vector3(rng.randf_range(-0.08, 0.08),
				-rng.randf_range(0.28, 0.38), rng.randf_range(-0.02, 0.05)))
	for s in 3:
		_add_tube(anchor, points[s], points[s + 1], 0.013, dark)
	for s in range(1, 4):
		for j in 3:
			var lp: Vector3 = points[s] + Vector3(rng.randf_range(-0.12, 0.12),
					0.0, rng.randf_range(-0.02, 0.09))
			var tendril_leaf := _add_box_part(anchor, Vector3(0.13, 0.02, 0.20), lp,
					light if (s + j) % 2 == 0 else dark)
			tendril_leaf.rotation = Vector3(rng.randf_range(-0.55, 0.55),
					rng.randf_range(0.0, TAU), rng.randf_range(-0.45, 0.45))


## 栏杆内侧一只矮陶盆，种几丛耐火的厚叶草。
func _add_fence_planter(root: Node3D, pos: Vector3, yaw: float, inward: Vector3,
		clay: Material, dark: Material, light: Material) -> void:
	var base := pos + inward * 0.48
	base.y = 0.0
	_add_box_part(root, Vector3(0.66, 0.32, 0.38), base + Vector3(0.0, 0.16, 0.0),
			clay).rotation.y = yaw
	_add_box_part(root, Vector3(0.72, 0.06, 0.44), base + Vector3(0.0, 0.32, 0.0),
			clay).rotation.y = yaw
	for j in 4:
		var p := base + Vector3(-0.20 + 0.14 * float(j),
				0.42 + 0.04 * float(j % 2), 0.02 * float(j % 3 - 1))
		var leaf := _add_box_part(root, Vector3(0.14, 0.025, 0.20), p,
				light if j % 2 == 0 else dark)
		leaf.rotation = Vector3(0.3, 0.9 * float(j), 0.2)


## 栏杆上挂一盏小风灯。只给自发光材质，不再加灯，避免整圈边缘都是光斑。
func _add_fence_lantern(root: Node3D, pos: Vector3, yaw: float, inward: Vector3,
		glow: Material) -> void:
	# 一根短立柱从石栏顶面立起来，再挑出一截横臂挂灯；不做整排灯柱。
	var post_base := pos + inward * 0.06
	post_base.y = 1.62
	var post := _add_box_part(root, Vector3(0.045, 0.34, 0.045),
			post_base + Vector3(0.0, 0.17, 0.0), _metal)
	post.rotation.y = yaw
	var arm := pos + inward * 0.17
	arm.y = 1.96
	var bracket := _add_box_part(root, Vector3(0.045, 0.045, 0.32), arm, _metal)
	bracket.rotation.y = atan2(inward.x, inward.z)
	var hang := pos + inward * 0.31
	hang.y = 1.78
	_add_box_part(root, Vector3(0.025, 0.16, 0.025),
			hang + Vector3(0.0, 0.12, 0.0), _metal)
	var glass := _add_box_part(root, Vector3(0.16, 0.22, 0.16), hang, glow)
	glass.rotation.y = yaw
	for dy in [-0.13, 0.13]:
		var cap := _add_box_part(root, Vector3(0.22, 0.03, 0.22),
				hang + Vector3(0.0, dy, 0.0), _metal)
		cap.rotation.y = yaw


## 地台边缘的矮石沿：一段段短墙拼出椭圆，挡住玩家又不挡视线
func _curb_arc(from_deg: float, to_deg: float, segments: int) -> void:
	var radius_x := DECK_RADIUS_X - 0.35
	var radius_z := DECK_RADIUS_Z - 0.35
	for i in segments:
		var a0 := deg_to_rad(lerpf(from_deg, to_deg, float(i) / float(segments)))
		var a1 := deg_to_rad(lerpf(from_deg, to_deg, float(i + 1) / float(segments)))
		var p0 := DECK_CENTER + Vector3(cos(a0) * radius_x, 0.0, sin(a0) * radius_z)
		var p1 := DECK_CENTER + Vector3(cos(a1) * radius_x, 0.0, sin(a1) * radius_z)
		var mid := (p0 + p1) * 0.5
		# 北侧给新三层拓扑的坡道留出通道
		if mid.z < -18.0 and absf(mid.x - DECK_CENTER.x) < 5.0:
			continue
		var span := p0.distance_to(p1) + 0.08
		var yaw := atan2(p1.x - p0.x, p1.z - p0.z)
		var curb := _solid_box(Vector3(0.3, 0.42, span), mid + Vector3(0, 0.21, 0), _marble)
		curb.rotation.y = yaw






func _open_gate() -> void:
	if _gate == null or not is_instance_valid(_gate):
		return
	var tween := create_tween()
	# 抬 8 米而不是 4 米：4 米时闸门底边正好停在第三人称相机的 4.2 米高度，
	# 镜头会穿进闸门里，看起来像一整块白色天花板/穿模墙。
	tween.tween_property(_gate, "position:y", _gate.position.y + 8.0, 1.7) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ------------------------------------------------------------------ 管道与陈设
func _build_pipes() -> void:
	# 生活区自己的架空主管 + 两条支管（灶台 / 餐车）。
	# volcano_cave 那套西侧南北向的长管是场景级的，这里只补营地这一小段，
	# 让「热从哪儿来」在生活区读得出来。
	_build_center_pipe()


## 生活区中央的架空运输管：从陶陶餐车后方经过，不挡主路。
func _build_center_pipe() -> void:
	var z := -1.0
	var y := 5.0
	_pipe_section(Vector3(-13.0, y, z), Vector3(15.0, y, z), 0.18, _metal)
	for px in [-13.0, -7.0, -1.0, 5.0, 11.0, 15.0]:
		_pipe_joint(Vector3(px, y, z), 0.23, _metal)
	var glow := _load_mat("res://assets/chapter2/materials/mat_ember.tres")
	if glow != null:
		for px in [-9.0, 3.0, 12.0]:
			_pipe_joint(Vector3(px, y, z), 0.32, glow)
	for px in [-12.0, 14.0]:
		_pipe_drop(Vector3(px, y, z), _metal)
	_add_omni(Vector3(2.0, y + 0.4, z), Color(1.0, 0.56, 0.24), 1.8, 20.0)
	_build_pipe_branches()


## 从中央主管往下接两条支管：一条到灶台，一条到餐车。
## 生活区的管子以前是一根断头垂管，玩家看不出「热是从哪儿来的」。
func _build_pipe_branches() -> void:
	var copper := _zone_mat(Color("c07a3e"), 0.55)
	var brass := _zone_mat(Color("e0b45c"), 0.45)
	# 新厨房后沿接供热支管，保持工作面和入口无障碍。
	var stove := _public_kitchen_center()
	var rear := stove + Vector3(0, 0, -2.35)
	_pipe_section(Vector3(13.0, 5.0, -1.0), Vector3(rear.x, 5.0, -1.0), 0.07, copper)
	_pipe_section(Vector3(rear.x, 5.0, -1.0), Vector3(rear.x, 5.0, rear.z), 0.07, copper)
	_pipe_joint(Vector3(rear.x, 5.0, rear.z), 0.1, copper)
	_pipe_section(Vector3(rear.x, 5.0, rear.z), Vector3(rear.x, 1.1, rear.z), 0.07, copper)
	# 餐车支管：走到餐车后上方，最后一段朝下
	_pipe_section(Vector3(2.8, 5.0, -1.0), Vector3(2.8, 5.0, 3.4), 0.07, copper)
	_pipe_joint(Vector3(2.8, 5.0, 3.4), 0.1, copper)
	_pipe_section(Vector3(2.8, 5.0, 3.4), Vector3(2.8, 2.9, 3.4), 0.07, copper)
	_pipe_joint(Vector3(2.8, 2.9, 3.4), 0.09, copper)
	# 灶台支管上的手轮：玩家能看到「哪一个阀管这一路」
	var wheel_mesh := TorusMesh.new()
	wheel_mesh.inner_radius = 0.22
	wheel_mesh.outer_radius = 0.31
	var wheel := _add_mesh_part(self, wheel_mesh, Vector3(rear.x, 2.35, rear.z), brass)
	wheel.name = "LivingHeatWheel"
	wheel.rotation.x = PI * 0.5
	_pipe_joint(Vector3(rear.x, 2.35, rear.z), 0.06, brass)
	_add_prop("heat_valve", self, Vector3(rear.x, 2.2, rear.z),
			"按 [F] 看看供热阀", 2.8)


## 东墙那组：卸货台、吊臂和铃、翻倒的货车、翻上来的白汽，以及一户人家的楼梯。
## 初见那场戏里「铃响 — 车撞 — 白汽罩住路和楼梯」都发生在这里，玩家在餐车边回头就能看见。
func _build_loading_dock() -> void:
	# 位置是按顶视图挑的：台地东南角一块空地，从餐车边转头就能看见，
	# 又不压住往东门去的那条路。
	var base := Vector3(20.0, 0.0, 5.0)
	# 卸货台本体：一段抬起来的石台，上面垫一块卸下来的铁板
	_solid_box(Vector3(4.4, 0.9, 2.6), base + Vector3(0.0, 0.45, 0.0), _stone)
	_solid_box(Vector3(1.1, 0.06, 2.2), base + Vector3(-1.4, 0.93, 0.1), _metal)
	# 吊臂：一根立柱撑起悬臂，铃挂在臂端，正好在人的高度上
	_add_box_part(self, Vector3(0.24, 2.4, 0.24), base + Vector3(1.9, 2.15, -1.1), _metal)
	_add_box_part(self, Vector3(3.0, 0.16, 0.18), base + Vector3(0.42, 3.3, -1.1), _metal)
	_add_box_part(self, Vector3(0.14, 0.9, 0.14), base + Vector3(1.6, 2.85, -0.72), _metal).rotation.x = 0.9
	_add_mesh_part(self, _cylinder(0.02, 0.9), base + Vector3(-0.95, 2.85, -1.1), _metal)
	var bell_mesh := CylinderMesh.new()
	bell_mesh.top_radius = 0.05
	bell_mesh.bottom_radius = 0.19
	bell_mesh.height = 0.34
	bell_mesh.radial_segments = 12
	_dock_bell = Node3D.new()
	_dock_bell.name = "DockBell"
	_dock_bell.position = base + Vector3(-0.95, 2.2, -1.1)
	add_child(_dock_bell)
	_add_mesh_part(_dock_bell, bell_mesh, Vector3.ZERO, _metal)
	var clapper := SphereMesh.new()
	clapper.radius = 0.05
	clapper.height = 0.1
	_add_mesh_part(_dock_bell, clapper, Vector3(0.0, -0.2, 0.0), _wood)
	_add_omni(base + Vector3(-0.9, 2.2, -1.6), Color(1.0, 0.82, 0.55), 1.1, 9.0)
	for crate in [Vector3(-1.1, 1.16, 0.55), Vector3(0.35, 1.08, 0.72), Vector3(1.2, 1.02, -0.35)]:
		var box := _add_box_part(self, Vector3(0.7, 0.5, 0.55), base + crate, _wood)
		box.rotation.y = crate.z * 0.9
	var chute := _add_box_part(self, Vector3(1.2, 0.1, 2.4), base + Vector3(2.7, 0.55, 0.2), _metal)
	chute.rotation.z = 0.42
	_add_prop("dock_bell", self, base + Vector3(-0.95, 2.2, -0.95),
			"按 [F] 看看那只卸货铃", 3.0)

	# 翻倒的货车：从东门那侧滑进来，歪在台边，车斗朝上
	var wreck := Node3D.new()
	wreck.name = "DockWreck"
	wreck.position = Vector3(17.2, 0.0, 8.0)
	wreck.rotation.y = 0.72
	add_child(wreck)
	# 翻倒的货车只是布景：玩家清运输线时要能穿过去，不被车斗卡住
	_make_passable(wreck)
	var wreck_body := _add_box_part(wreck, Vector3(2.3, 1.15, 1.15), Vector3(0.0, 0.62, 0.0), _metal)
	wreck_body.rotation.z = 0.17
	for sx in [-0.75, 0.75]:
		for sz in [-0.44, 0.44]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = 0.27
			wheel.bottom_radius = 0.27
			wheel.height = 0.12
			var wheel_node := _add_mesh_part(wreck, wheel, Vector3(sx, 0.3, sz), _metal)
			wheel_node.rotation.z = PI * 0.5
	_add_prop("dock_wreck", self, Vector3(17.2, 0.7, 8.0),
			"按 [F] 看看翻倒的货车", 3.0)
	for spot in [Vector3(15.6, 0.14, 7.0), Vector3(15.9, 0.10, 9.2), Vector3(18.9, 0.16, 9.6)]:
		var junk := _add_box_part(self, Vector3(0.45, 0.28, 0.38), spot, _metal)
		junk.rotation.y = spot.x * 1.7

	# 白汽：先藏着，撞车那一刻再翻上来
	# 白汽用软边贴片：球体一眼就像肥皂泡，贴片才像汽
	var soft := Gradient.new()
	soft.set_color(0, Color(1.0, 1.0, 1.0, 0.62))
	soft.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var cloud_tex := GradientTexture2D.new()
	cloud_tex.gradient = soft
	cloud_tex.fill = GradientTexture2D.FILL_RADIAL
	cloud_tex.fill_from = Vector2(0.5, 0.5)
	cloud_tex.fill_to = Vector2(1.0, 0.5)
	cloud_tex.width = 96
	cloud_tex.height = 96
	var steam_mat := StandardMaterial3D.new()
	steam_mat.albedo_texture = cloud_tex
	steam_mat.albedo_color = Color(0.95, 0.96, 0.98, 0.5)
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	steam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	steam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	steam_mat.no_depth_test = false
	var clouds := [
		[Vector3(21.8, 1.3, 3.2), 2.4],
		[Vector3(19.0, 1.8, 9.2), 2.8],
		[Vector3(23.2, 2.3, 6.4), 2.1],
		[Vector3(16.6, 1.1, 4.6), 1.9],
		[Vector3(24.2, 0.8, 1.4), 1.9],
	]
	for item in clouds:
		var quad := QuadMesh.new()
		quad.size = Vector2(2.6, 2.6)
		var puff := _add_mesh_part(self, quad, item[0], steam_mat)
		puff.name = "DockSteam"
		puff.scale = Vector3.ONE * float(item[1])
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.visible = false
		_dock_steam.append(puff)

	# 旧楼梯与高门改为开放公共厨房；居民保留在地面，不再站在空中的门口。
	var kitchen := _public_kitchen_center()
	var kid: Variant = _make_npc("kid", "小孩", kitchen + Vector3(-4.1, _living_floor_offset(), 1.8),
			Color("d8b08a"), Color("6f7d9a"), 0.0)
	if kid != null:
		kid.scale = Vector3(0.62, 0.66, 0.62)
		_add_capsule_collider(kid, 0.3, 1.2, Vector3(0, 0.6, 0))
	var mother: Variant = _make_npc("mother", "居民", kitchen + Vector3(3.8, _living_floor_offset(), -1.1),
			Color("c9a583"), Color("7a5b8f"), PI)
	if mother != null:
		_add_capsule_collider(mother, 0.35, 1.75, Vector3(0, 0.875, 0))


func _cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	return mesh


## 沿两点拉一根细圆管。立柱、扶手和藤蔓都用它，避免每处重写一遍朝向。
func _add_tube(parent: Node3D, from: Vector3, to: Vector3, radius: float,
		mat: Material) -> void:
	var delta := to - from
	var length := delta.length()
	if length < 0.01:
		return
	var mi := _add_mesh_part(parent, _cylinder(radius, length), (from + to) * 0.5, mat)
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, delta.normalized())),
			(from + to) * 0.5)


## 小屋门口那截窄楼梯：两侧一根细铁扶手 + 三根立柱，贴着踏步走。
## 顶部平台也补一截短扶手；立柱落到踏步上，不做雕花，保持低调。
func _build_house_stair_rail(stair_x: float) -> void:
	var bottom_y := 1.08
	var top_y := 2.76
	var z_bottom := 1.05
	var z_top := -1.18
	for side in [-0.82, 0.82]:
		var x: float = stair_x + float(side)
		_add_tube(self, Vector3(x, bottom_y, z_bottom),
				Vector3(x, top_y, z_top), 0.036, _metal)
		for t in [0.0, 0.5, 1.0]:
			var p := Vector3(x, bottom_y, z_bottom).lerp(
					Vector3(x, top_y, z_top), float(t))
			# 踏步顶面：六级各 0.3 m，最后一级接 1.86 m 的平台。
			var step := clampi(int(floor((z_bottom - p.z) / 0.36)), 0, 5)
			var ground := 0.3 * float(step + 1)
			if step == 5 and p.z < -1.0:
				ground = 1.86
			var height := maxf(0.45, p.y - ground)
			_add_mesh_part(self, _cylinder(0.032, height),
					Vector3(x, ground + height * 0.5, p.z), _metal)
		# 平台边缘的短扶手，和斜扶手在梯顶接上
		_add_tube(self, Vector3(x, top_y, -1.08),
				Vector3(x, top_y, -1.98), 0.036, _metal)
		for z in [-1.12, -1.55, -1.92]:
			_add_mesh_part(self, _cylinder(0.032, 0.9),
					Vector3(x, top_y - 0.45, z), _metal)
		# 只挡人不挡视线：踏步侧面一层薄碰撞，防止从梯边滑下去。
		for i in 6:
			var step_h := 0.3 * float(i + 1)
			_add_box_collider(self, Vector3(0.09, 1.0, 0.38),
					Vector3(x, step_h + 0.5, 0.9 - 0.36 * float(i)))
		_add_box_collider(self, Vector3(0.09, 1.0, 0.95),
				Vector3(x, 2.36, -1.45))


## 铃响：晃两下就停。撞车那一下用它交代「刚才那声是这儿来的」。
func _ring_dock_bell() -> void:
	if _dock_bell == null or not is_instance_valid(_dock_bell):
		return
	# 铃挂在岩壁高处：给远场衰减，听起来才像"从山那边过来"
	AUDIO.play_3d(self, "bell", _dock_bell.global_position, -3.0, 70.0)
	var tween := create_tween()
	tween.tween_property(_dock_bell, "rotation:z", 0.34, 0.16)
	tween.tween_property(_dock_bell, "rotation:z", -0.28, 0.18)
	tween.tween_property(_dock_bell, "rotation:z", 0.18, 0.16)
	tween.tween_property(_dock_bell, "rotation:z", 0.0, 0.2)


## 撞车之后白汽翻上来：只挡视线，不挡路（这几团没有碰撞体）。
func _show_dock_steam() -> void:
	for puff in _dock_steam:
		if puff == null or not is_instance_valid(puff):
			continue
		puff.visible = true
		var tween := create_tween()
		tween.set_loops()
		tween.tween_property(puff, "scale", puff.scale * 1.08, 6.0)
		tween.parallel().tween_property(puff, "position:y", puff.position.y + 0.35, 6.0)


## 生活区点缀：地毯、长凳、货箱/桶、盆栽、餐车遮棚。
func _build_living_decor() -> void:
	# 陶陶/餐车脚下的深色地毯
	var rug_mat := StandardMaterial3D.new()
	rug_mat.albedo_color = Color(0.36, 0.13, 0.08)
	rug_mat.roughness = 0.95
	var rug := CylinderMesh.new()
	rug.top_radius = 4.6
	rug.bottom_radius = 4.6
	rug.height = 0.012
	rug.radial_segments = 32
	var rug_node := MeshInstance3D.new()
	rug_node.mesh = rug
	rug_node.name = "TaoTaoRug"
	rug_node.position = Vector3(3.9, 0.008 + _living_floor_offset(), 4.7)
	rug_node.material_override = rug_mat
	add_child(rug_node)

	# 边缘盆栽；不再摆长凳和货箱，避免再次形成一排“棕色积木”
	_place_model("plant.glb", to_global(Vector3(-15.2, 0.0, 12.8)), 1.1, 1.4)
	_add_cylinder_collider(self, 0.3, 1.4, Vector3(-15.2, 0.7, 12.8))
	_place_model("plant.glb", to_global(Vector3(14.2, 0.0, 11.5)), 1.0, 2.2)
	_add_cylinder_collider(self, 0.3, 1.4, Vector3(14.2, 0.7, 11.5))
	_build_living_zones()
	_build_mage_traces()


## 把一件摆设的碰撞全部关掉：玩家、怪、锅都能直接穿过去，不会被它卡住。
## 只用于纯装饰物（菜畦、翻倒的货车）——有玩法意义的东西别这么处理。
func _make_passable(root: Node3D) -> void:
	for body in root.find_children("*", "StaticBody3D", true, false):
		(body as StaticBody3D).collision_layer = 0
		(body as StaticBody3D).collision_mask = 0
	for shape in root.find_children("*", "CollisionShape3D", true, false):
		(shape as CollisionShape3D).disabled = true


## 生活区的分区色块：地面铺色 + 一圈矮栏 + 三盏分区灯。
## 不用墙也不用顶——先让「这是排队的地方 / 这是卸货的地方」读得出来。
func _zone_mat(color: Color, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.88
	m.metallic = metallic
	return m


func _build_living_zones() -> void:
	var off := _living_floor_offset()
	# ---- 地面色块：四块，颜色拉开，别再一水儿深棕
	var mats := [
		["QueueMat", Vector3(8.4, 0.012, 4.0), Vector3(7.6, 0.0, 6.4), Color("7a3324")],
		["DockMat", Vector3(6.5, 0.012, 4.5), Vector3(20.0, 0.0, 5.0), Color("3d4652")],
		["StoveMat", Vector3(5.0, 0.012, 3.6), _public_kitchen_center() + Vector3(0, 0, 0.05), Color("5a4426")],
		["PathMat", Vector3(12.0, 0.010, 2.2), Vector3(2.0, 0.0, 8.5), Color("6e5a44")],
	]
	for item in mats:
		var mat := _zone_mat(item[3], 0.45 if String(item[0]) == "DockMat" else 0.0)
		var piece := _add_box_part(self, item[1], item[2] + Vector3(0.0, off + 0.006, 0.0), mat)
		piece.name = String(item[0])
		piece.rotation.y = 0.4 if String(item[0]) == "PathMat" else 0.0

	# ---- 排队区的矮栏：五根柱 + 两根横杆，把队伍围成一条通道
	var wood := _zone_mat(Color("a8703c"))
	var brass := _zone_mat(Color("d9a45b"), 0.3)
	# 栏放在队伍的东侧（x=9.3），顺着队伍方向排开——放在餐车和队伍中间就把路堵死了
	for i in 5:
		var pz := 5.2 + 0.8 * float(i)
		var post := _add_box_part(self, Vector3(0.12, 1.05, 0.12),
				Vector3(9.6, off + 0.53, pz), wood)
		post.name = "QueuePost_%d" % i
	for rail_y in [0.95, 0.55]:
		var rail := _add_box_part(self, Vector3(0.07, 0.07, 3.4),
				Vector3(9.6, off + rail_y, 6.8), brass)
		rail.name = "QueueRail_%s" % str(rail_y)

	# ---- 卸货区的矮石台沿：一条边，把货台和通道分开
	var kerb := _add_box_part(self, Vector3(6.5, 0.35, 0.3),
			Vector3(20.0, off + 0.17, 7.1), _zone_mat(Color("8a7f72")))
	kerb.name = "DockKerb"

	# 公共灶台的灯随厨房位置迁移；旧铜挡板移除，避免重复占地。
	_add_omni(_public_kitchen_center() + Vector3(0, 2.2 + off, 0), Color(1.0, 0.62, 0.32), 1.6, 9.0)
	_add_omni(Vector3(7.4, 3.0, 5.4) + Vector3(0.0, off, 0.0), Color(0.86, 0.90, 1.0), 1.1, 8.0)
	_add_omni(Vector3(19.5, 3.2, 4.5) + Vector3(0.0, off, 0.0), Color(1.0, 0.45, 0.30), 1.3, 10.0)


## 生活区里「魔法师原来在这儿扎过帐篷」的三件痕迹：焦印、断桩、破布。
## 实体帐篷在 4F 主炉控制区，这儿只留痕迹——不抢主线，又能把两条线接上。
func _build_mage_traces() -> void:
	var off := _living_floor_offset()
	var ring := TorusMesh.new()
	ring.inner_radius = 2.3
	ring.outer_radius = 2.46
	var ring_node := _add_mesh_part(self, ring,
			Vector3(-16.5, off + 0.03, 8.0), _zone_mat(Color("4a3426")))
	ring_node.name = "OldTentRing"

	var scorch := _add_box_part(self, Vector3(3.2, 0.012, 2.4),
			Vector3(-16.0, off + 0.012, 8.4), _zone_mat(Color("2a211b")))
	scorch.name = "ScorchPatch"

	# 断在土里的木桩 + 三根散开的绳子
	var peg := _add_mesh_part(self, _cylinder(0.09, 0.55),
			Vector3(-14.8, off + 0.27, 6.4), _zone_mat(Color("8a6a42")))
	peg.name = "TentPeg"
	peg.rotation.z = 0.28
	for i in 3:
		var angle := 0.8 + float(i) * 1.9
		var rope := _add_box_part(self, Vector3(1.3, 0.03, 0.03),
				Vector3(-14.8 + cos(angle) * 0.65, off + 0.02, 6.4 + sin(angle) * 0.65),
				_zone_mat(Color("c8b48a")))
		rope.name = "TentRope_%d" % i
		rope.rotation.y = -angle

	# 压在地下的一角紫布：唯一还看得出颜色的东西
	var scrap := _add_box_part(self, Vector3(0.62, 0.02, 0.44),
			Vector3(-15.6, off + 0.02, 6.9), _zone_mat(Color("6a3f8a")))
	scrap.name = "TentClothScrap"
	scrap.rotation.y = 0.7

	_add_prop("tent_rings", self, Vector3(-16.4, off + 0.7, 7.6),
			"按 [F] 看看地上那圈焦印", 3.2)


## 餐车棚：四根柱子 + 一块红白条纹帆布。原来那把伞收起来了。
func _build_cart_canopy(cart: Node3D) -> void:
	for child in cart.get_children():
		var mi := child as MeshInstance3D
		if mi == null:
			continue
		var cm := mi.mesh as CylinderMesh
		if cm != null and cm.top_radius < cm.bottom_radius * 0.5:
			mi.visible = false

	var wood := _zone_mat(Color("b07a42"))
	var red := _zone_mat(Color("c23b2e"))
	var cream := _zone_mat(Color("f0e2c4"))
	for corner in [Vector2(-1.6, -1.1), Vector2(1.6, -1.1), Vector2(-1.6, 1.1), Vector2(1.6, 1.1)]:
		var post := _add_box_part(cart, Vector3(0.1, 3.0, 0.1),
				Vector3(corner.x, 1.5, corner.y), wood)
		post.name = "CanopyPost_%d_%d" % [int(corner.x), int(corner.y)]
	# 条纹布：两块红、两块米白交替，边上一圈金边
	# 条纹布贴着柱顶铺平，别悬空：五条各自 0.72 宽，拼成 3.6 宽的一块
	for i in 5:
		var mat := red if i % 2 == 0 else cream
		var stripe := _add_box_part(cart, Vector3(0.73, 0.06, 2.6),
				Vector3(-1.46 + 0.73 * float(i), 3.02, 0.0), mat)
		stripe.name = "CanopyStripe_%d" % i
	# 前沿挂一圈红布帘，摊子才「有脸」
	var valance := _add_box_part(cart, Vector3(3.7, 0.42, 0.06),
			Vector3(0.0, 2.78, 1.32), red)
	valance.name = "CanopyValance"
	var trim := _add_box_part(cart, Vector3(3.76, 0.05, 0.09),
			Vector3(0.0, 2.56, 1.32), _zone_mat(Color("d9a45b"), 0.4))
	trim.name = "CanopyTrim"


## 一段直管：从 a 指向 b，用四元数把圆柱的 Y 轴转过去
func _pipe_section(a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var length := a.distance_to(b)
	if length < 0.05:
		return
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = length
	var node := MeshInstance3D.new()
	node.mesh = cylinder
	node.position = (a + b) * 0.5
	node.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	if material != null:
		node.material_override = material
	add_child(node)


## 拐点：一个球，顺便把两段圆柱的接缝盖住
func _pipe_joint(pos: Vector3, radius: float, material: Material) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	var node := MeshInstance3D.new()
	node.mesh = sphere
	node.position = pos
	if material != null:
		node.material_override = material
	add_child(node)


## 立管：从主管接一根到地面
func _pipe_drop(top: Vector3, material: Material) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.19
	cylinder.bottom_radius = 0.19
	cylinder.height = top.y
	var node := MeshInstance3D.new()
	node.mesh = cylinder
	node.position = Vector3(top.x, top.y * 0.5, top.z)
	if material != null:
		node.material_override = material
	add_child(node)


func _build_living_space() -> void:
	_build_cooking_station()
	# 营地本体（帐篷 / 火盆 / 家当）已预制体化，见 scenes/chapter2/living/camp.tscn
	add_child(preload("res://scenes/chapter2/living/camp.tscn").instantiate())
	_build_living_decor()







## 原来五栋 4.2×3.4 的灰盒子南北各一排，还都摆在椭圆台地的边界外，
## 一半浮在空中——既读不出是「屋子」，又把营地围成一圈挡视线的墙。
func _public_kitchen_center() -> Vector3:
	# 原小屋与外置楼梯的位置；独立预览版缩到房间内。
	return Vector3(17.4, 0.0, -3.8) if docked else Vector3(10.6, 0.0, -4.8)


func _build_cottages() -> void:
	var c := _public_kitchen_center() + Vector3.UP * _living_floor_offset()
	var kitchen := Node3D.new()
	kitchen.name = "OpenPublicKitchen"
	kitchen.position = c
	add_child(kitchen)
	var copper := _zone_mat(Color("a55c39"), 0.55)
	var brass := _zone_mat(Color("cf9553"), 0.60)
	var dark_iron := _zone_mat(Color("353336"), 0.65)
	# 保持前侧敞开，从生活区平地直接走到灶台。
	_add_box_part(kitchen, Vector3(6.3, 0.025, 4.5), Vector3(0, 0.012, -0.7), _zone_mat(Color("6c4932")))
	for x in [-2.95, 2.95]:
		for z in [-2.75, 0.95]:
			_add_box_part(kitchen, Vector3(0.17, 3.15, 0.17), Vector3(x, 1.575, z), dark_iron)
			_add_box_collider(kitchen, Vector3(0.17, 3.15, 0.17), Vector3(x, 1.575, z))
			_add_box_part(kitchen, Vector3(0.31, 0.20, 0.31), Vector3(x, 0.10, z), brass)
	_add_box_part(kitchen, Vector3(6.3, 0.14, 4.15), Vector3(0, 3.22, -0.9), copper).rotation.x = -0.055
	_add_box_part(kitchen, Vector3(6.3, 0.12, 0.16), Vector3(0, 3.13, 1.16), brass)
	# 后方备餐长桌和两侧置物台，灶体前方保留通行区。
	_add_box_part(kitchen, Vector3(5.1, 0.86, 0.90), Vector3(0, 0.43, -2.35), _wood)
	_add_box_part(kitchen, Vector3(5.3, 0.11, 1.02), Vector3(0, 0.92, -2.35), _stone)
	_add_box_collider(kitchen, Vector3(5.3, 0.98, 1.02), Vector3(0, 0.49, -2.35))
	for x in [-2.35, 2.35]:
		_add_box_part(kitchen, Vector3(0.94, 0.90, 1.25), Vector3(x, 0.45, -0.25), _wood)
		_add_box_part(kitchen, Vector3(1.02, 0.10, 1.34), Vector3(x, 0.94, -0.25), _stone)
		_add_box_collider(kitchen, Vector3(1.02, 1.0, 1.34), Vector3(x, 0.5, -0.25))
	# 复用工程中的锅具、灯具和置物架，不在屋前再放一堵墙。
	_place_model("pot_01.glb", to_global(c + Vector3(-1.65, 0.99, -2.35)), 0.55)
	_place_model("pot_01.glb", to_global(c + Vector3(1.65, 0.99, -2.35)), 0.42)
	_place_model("lamp01.glb", to_global(c + Vector3(-2.55, 2.45, -1.2)), 0.68)
	_place_model("lamp01.glb", to_global(c + Vector3(2.55, 2.45, -1.2)), 0.68)
	_add_omni(c + Vector3(0, 2.4, 0.0), Color("ffc078"), 1.3, 7.0)
	_build_cottage_props()


## 生活区的公用道具：灶台、三盆盆栽、三盏吊灯。原来靠 _cottage_props_done
## 保证「只补一次」，拆开后由 _build_cottages 在房子之后单独调用一次。
func _build_cottage_props() -> void:
	# 中央主干道上原来的长条备餐桌已移除，避免挡住玩家动线。
	# 盆栽：金属和岩石里唯一的活物，压一压「全是机器」的观感
	_place_model("plant.glb", to_global(Vector3(-16.8, 0.0, 8.8)), 1.1, 0.0)
	_add_cylinder_collider(self, 0.3, 1.4, Vector3(-16.8, 0.7, 8.8))
	_place_model("plant.glb", to_global(Vector3(14.3, 0.0, 1.9)), 0.9, 1.2)
	_add_cylinder_collider(self, 0.3, 1.4, Vector3(14.3, 0.7, 1.9))
	_place_model("plant.glb", to_global(Vector3(-10.8, 0.0, -8.6)), 1.3, 2.4)
	_add_cylinder_collider(self, 0.3, 1.4, Vector3(-10.8, 0.7, -8.6))


func _living_floor_offset() -> float:
	return 0.06 if docked else 0.0


func _build_residents() -> void:
	var pair_a := _make_resident("resident_pair_a", "南瓜面包", Vector3(-10.5, 0, 10.8), 0.2,
			preload("res://assets/chapter2/models/food_residents/pumpkin_bread.glb"))
	var pair_b := _make_resident("resident_pair_b", "芝麻饭团", Vector3(-12.0, 0, 11.5), -0.4,
			preload("res://assets/chapter2/models/food_residents/sesame_rice_ball.glb"))
	pair_a.face_target = pair_b
	pair_b.face_target = pair_a
	_make_resident("resident_pipe", "烤红薯", Vector3(-13.5, 0, -1.0), PI,
			preload("res://assets/chapter2/models/food_residents/roast_sweet_potato.glb"))
	var queue_front := _make_resident("resident_queue", "肉桂卷", Vector3(6.6, 0, 5.6), 0.98,
			preload("res://assets/chapter2/models/food_residents/cinnamon_roll.glb"))
	var queue_middle := _make_resident("resident_queue_b", "老饭团", Vector3(7.5, 0, 6.9), 0.81,
			preload("res://assets/chapter2/models/food_residents/sesame_rice_ball.glb"))
	var queue_end := _make_resident("resident_queue_c", "南瓜面包", Vector3(8.4, 0, 8.2), 0.75,
			preload("res://assets/chapter2/models/food_residents/pumpkin_bread.glb"))
	for resident in [queue_front, queue_middle, queue_end]:
		resident.face_target = null
		_add_hand_bowl(resident)
	_make_resident("resident_tent", "葱花包", Vector3(-12.0, 0, -10.5), 1.4,
			preload("res://assets/chapter2/models/food_residents/scallion_bun.glb"))


func _make_resident(key: String, label: String, pos: Vector3, yaw: float,
		model: PackedScene) -> Ch02Npc:
	pos.y = _living_floor_offset()
	var resident := _make_npc(key, label, pos, Color.WHITE, Color.WHITE, yaw, "resident", model)
	_add_capsule_collider(resident, 0.39, 1.47, Vector3(0, 0.735, 0))
	return resident

	# 排队区的地面标记：队伍从这儿排起
	var mat := Node3D.new()
	mat.name = "QueueLine"
	mat.position = Vector3(7.2, 0.03, 5.6)
	add_child(mat)
	_add_box_part(mat, Vector3(0.12, 0.02, 4.4), Vector3.ZERO, _wood).rotation.y = 0.52


## 排队的人手里那只碗：一个搪瓷碗加一道把手，让人一眼看出「在等饭」
func _add_hand_bowl(npc: Node3D) -> void:
	var bowl := CylinderMesh.new()
	bowl.top_radius = 0.13
	bowl.bottom_radius = 0.09
	bowl.height = 0.11
	bowl.radial_segments = 12
	var node := MeshInstance3D.new()
	node.name = "HandBowl"
	node.mesh = bowl
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.82, 0.79, 0.70)
	white.roughness = 0.7
	node.material_override = white
	node.position = Vector3(0.2, 0.86, -0.24)
	npc.add_child(node)


## 餐车东侧的两名伤员：陶陶那句「我把伤员和锅先挪开」的实物。
## 一个是靠坐的，一个是平躺的，旁边还搁着那口「没洒的锅」。
func _build_wounded() -> void:
	var sit := _make_npc("wounded", "伤员", Vector3(7.55, _living_floor_offset(), 3.85),
			Color("5d6f77"), Color("7d4034"), 1.15, "wounded", null, "sit")
	if sit != null:
		sit.name = "Npc_wounded_a"
		sit.line_key = "wounded"
		sit.bob_amp = 0.0
		sit.interact_range = 2.6
		_add_box_collider(sit, Vector3(0.85, 0.8, 0.95), Vector3(0, 0.4, -0.05))
	var lie := _make_npc("wounded", "伤员", Vector3(8.35, _living_floor_offset(), 5.05),
			Color("6c6357"), Color("6f4a3a"), 0.65, "wounded", null, "lie")
	if lie != null:
		lie.name = "Npc_wounded_b"
		lie.line_key = "wounded"
		lie.bob_amp = 0.0
		lie.interact_range = 2.6
		_add_box_collider(lie, Vector3(0.72, 0.5, 1.55), Vector3(0, 0.25, 0.15))
		# 那口没洒的锅：歪在地上，锅沿磕掉了一块漆
		var pot := Node3D.new()
		pot.name = "WoundedPot"
		pot.position = Vector3(8.78, _living_floor_offset(), 4.58)
		add_child(pot)
		var pot_mesh := _cylinder(0.17, 0.24)
		var pot_body := _add_mesh_part(pot, pot_mesh, Vector3(0, 0.12, 0), _metal)
		pot_body.rotation.z = 0.18
		var pot_rim := CylinderMesh.new()
		pot_rim.top_radius = 0.19
		pot_rim.bottom_radius = 0.17
		pot_rim.height = 0.035
		var rim_node := _add_mesh_part(pot, pot_rim, Vector3(-0.022, 0.245, 0), _metal)
		rim_node.rotation.z = 0.18
		var handle := _add_box_part(pot, Vector3(0.26, 0.035, 0.045),
				Vector3(0.18, 0.22, 0), _metal)
		handle.rotation.z = 0.45


## 生活区里的三件「台词点了名」的公用物：长凳、校印木箱、通话管。
func _build_living_props() -> void:
	# 长凳：火盆边上那条，谁都能坐
	var bench := Node3D.new()
	bench.name = "Bench"
	bench.position = Vector3(-11.6, _living_floor_offset(), 9.4)
	bench.rotation.y = 0.32
	add_child(bench)
	_add_box_part(bench, Vector3(2.2, 0.1, 0.45), Vector3(0, 0.46, 0), _wood)
	for dx in [-0.9, 0.9]:
		_add_box_part(bench, Vector3(0.12, 0.44, 0.38), Vector3(dx, 0.22, 0), _wood)
	_add_box_part(bench, Vector3(0.5, 0.06, 0.34), Vector3(-0.55, 0.54, 0), _metal)
	_add_prop("bench", bench, Vector3(0, 0.62, 0), "按 [F] 看看这条长凳", 2.8)

	# 校印木箱：侧板上压着一个圆印，和礼堂货签上那个是同一个
	var crate := Node3D.new()
	crate.name = "StampCrate"
	crate.position = Vector3(3.4, _living_floor_offset(), 2.2)
	crate.rotation.y = -0.55
	add_child(crate)
	var crate_mat := StandardMaterial3D.new()
	crate_mat.albedo_color = Color(0.68, 0.52, 0.34)
	crate_mat.roughness = 0.95
	_add_box_part(crate, Vector3(0.78, 0.66, 0.7), Vector3(0, 0.33, 0), crate_mat)
	_add_omni(Vector3(3.4, 1.9, 2.9), Color(1.0, 0.78, 0.5), 2.0, 6.5)
	_add_box_part(crate, Vector3(0.84, 0.06, 0.76), Vector3(0, 0.68, 0), _metal)
	var stamp := CylinderMesh.new()
	stamp.top_radius = 0.21
	stamp.bottom_radius = 0.21
	stamp.height = 0.02
	var mark := _add_mesh_part(crate, stamp, Vector3(0.0, 0.44, 0.355), _metal)
	mark.rotation.x = PI * 0.5
	_add_prop("stamp_crate", crate, Vector3(0, 0.4, 0.4), "按 [F] 看看校印木箱", 2.8)

	# 通话管：垂管上分出来的一截黄铜管，管口朝着人
	var tube := Node3D.new()
	tube.name = "SpeakingTube"
	tube.position = Vector3(-12.0, 1.25, -1.0)
	add_child(tube)
	# 管子一直通到头顶那根运输管上，而不是悬在半空
	_add_mesh_part(tube, _cylinder(0.05, 5.0), Vector3(0, 2.5, 0), _metal)
	var mouth := CylinderMesh.new()
	mouth.top_radius = 0.16
	mouth.bottom_radius = 0.07
	mouth.height = 0.2
	var horn := _add_mesh_part(tube, mouth, Vector3(0, 1.55, 0.14), _metal)
	horn.rotation.x = -1.15
	_add_prop("speaking_tube", tube, Vector3(0, 1.5, 0.3), "按 [F] 看看通话管", 2.6)


func _build_taotao() -> void:
	# 陶陶 + 餐车摆在中轴偏南：玩家从隧道下来往北走，第一眼就看见她。
	# 她面朝南（yaw=PI），是迎着进场方向站的 —— 原来正面朝北，看见的是后脑勺。
	_taotao = _make_npc("taotao", "陶陶", Vector3(1.1, _living_floor_offset(), 4.6),
			Color("eae2d0"), Color("e08a3c"), PI, "taotao")
	if _taotao != null:
		_taotao.interact_range = 3.2

	var cart := preload("res://scenes/chapter2/taotao_food_cart.tscn").instantiate() as Node3D
	cart.position = Vector3(5.2, _living_floor_offset(), 3.2)
	cart.rotation.y = -0.55
	# 摊子要撑得住这个平台，但**不能再往上加**：车台面在模型里只有 0.92 高，
	# 放大系数会连台面高度一起放大，而道具的交互半径（interact_range）是世界单位、
	# 不跟着缩放走。1.55 时台面被抬到 1.43 米、扳手悬在 2.23 米，玩家走近也够不着
	# （最近可站距离 2.34 > 半径 2.2），表现就是「扳手根本不存在」。1.2 是上限：
	# 台面 1.10 米，跟真实摊车一样高，帽子以下都看得见、够得着。
	cart.scale = Vector3.ONE * 1.2
	add_child(cart)
	_add_box_collider(cart, Vector3(1.7, 1.05, 0.95), Vector3(0, 0.7, 0))
	_add_omni(Vector3(5.1, 2.4, 3.0), Color(1.0, 0.7, 0.4), 2.6, 12.0)
	_build_cart_props(cart)
	_build_cart_canopy(cart)


## 车上的那几件东西：掀开的车盖（内侧是地图）、挂着的三个锅盖、带扣的饭盒、小锅。
## 台词点了名，玩家就得能在车上找到它们——这是「初见」这一场成立的前提。
func _build_cart_props(cart: Node3D) -> void:
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.56, 0.50, 0.39)
	paper.roughness = 0.95

	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.20, 0.15, 0.11)
	ink.roughness = 0.85

	# ---- 车盖：半扇旧烤炉门，铰链在车尾，掀到几乎立起来
	# 铰链点就是 Ch02Prop 的原点：子节点的坐标都相对它算，别再叠加一次高度
	var lid := _add_prop("cart_lid", cart, Vector3(0.0, 1.34, -0.51),
			"按 [F] 看看掀开的车盖", 3.2)
	var pivot := Node3D.new()
	pivot.name = "CartLidPivot"
	pivot.rotation.x = -1.70
	lid.add_child(pivot)
	# 旧烤炉门：锈铁色，比金属亮一点，否则在暗处读不出是一扇门
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.42, 0.33, 0.27)
	iron.roughness = 0.9
	iron.metallic = 0.35
	_add_box_part(pivot, Vector3(1.84, 0.06, 1.04), Vector3(0.0, 0.0, 0.52), iron)
	# 内侧：一块熏黄的旧铁板，地图就摊在这上面（比门小一圈，留出铁边）
	_add_box_part(pivot, Vector3(1.56, 0.014, 0.78), Vector3(0.0, -0.040, 0.54), paper)
	# 地图：一条从坡口往东的虚线，划到纸边就断了；沿线三个记号
	var path := [Vector2(-0.62, 0.30), Vector2(-0.24, 0.52), Vector2(0.16, 0.44),
			Vector2(0.50, 0.62), Vector2(0.78, 0.60)]
	for i in range(path.size() - 1):
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var dir := (b - a).normalized()
		var seg_len := (b - a).length() * 0.74
		var mid := (a + b) * 0.5
		var seg := _add_box_part(pivot, Vector3(seg_len, 0.006, 0.014),
				Vector3(mid.x, -0.052, mid.y), ink)
		seg.rotation.y = -atan2(dir.y, dir.x)
	# 划出纸边的那一下：断在右边缘外
	_add_box_part(pivot, Vector3(0.18, 0.006, 0.014),
			Vector3(0.84, -0.052, 0.60), ink)
	# 三个地名：压出来的小方片
	for spot in [Vector2(-0.60, 0.28), Vector2(0.16, 0.44), Vector2(0.50, 0.62)]:
		_add_box_part(pivot, Vector3(0.075, 0.008, 0.075),
				Vector3(spot.x, -0.052, spot.y), ink)
	# 最远处圈了一笔：那是这图上唯一一处被人反复描过的地方
	var ring := CylinderMesh.new()
	ring.top_radius = 0.085
	ring.bottom_radius = 0.085
	ring.height = 0.006
	ring.radial_segments = 16
	var ring_node := _add_mesh_part(pivot, ring, Vector3(0.78, -0.052, 0.60), ink)
	ring_node.rotation.z = 0.0

	# ---- 锅盖：三个，一个比一个小，都盖不上玩家那口锅
	for i in 3:
		var radius := 0.30 - float(i) * 0.055
		var disc := CylinderMesh.new()
		disc.top_radius = radius
		disc.bottom_radius = radius * 0.93
		disc.height = 0.032
		disc.radial_segments = 18
		# 挂在车头正面：玩家从坡口过来第一眼就能看见它们。
		# 中心压在 0.80：盖沿 0.65 贴住车帮、顶 1.10 低于台面 1.22 ——
		# 原来放在 0.92 会顶到台面高度，把台面上的扳手、饭盒全挡住。
		var at := Vector3(-0.56 + float(i) * 0.56, 0.80, 0.575)
		var node := _add_mesh_part(cart, disc, at, _metal)
		node.rotation.x = PI * 0.5
		node.rotation.z = float(i) * 0.28 - 0.2
		var knob := CylinderMesh.new()
		knob.top_radius = 0.035
		knob.bottom_radius = 0.035
		knob.height = 0.06
		_add_mesh_part(cart, knob, at + Vector3(0.0, 0.0, 0.05), _wood)
	var lids := _add_prop("pot_lids", cart, Vector3(0.0, 0.86, 0.62),
			"按 [F] 看看挂着的锅盖", 2.6)

	# ---- 饭盒：带扣的铝盒，放在车台面上（台面 = 模型里那块旧炉门板，顶面 1.22）
	var lunch := _add_prop("lunch_box", cart, Vector3(-0.52, 1.28, -0.52),
			"按 [F] 拿起饭盒", 2.4, "ch02.lunch_taken")
	lunch.set("lunch_delivery", true)
	_add_box_part(lunch, Vector3(0.24, 0.12, 0.16), Vector3.ZERO, _metal)
	_add_box_part(lunch, Vector3(0.26, 0.022, 0.175), Vector3(0.0, 0.070, 0.0), _metal)
	_add_box_part(lunch, Vector3(0.026, 0.05, 0.02), Vector3(0.0, 0.052, 0.088), _metal)

	_build_cart_tools(cart)

	# ---- 车上的小锅（台词里的「灶」就是它）：台面上的那口罐，别写成悬空的点
	_add_prop("cart_pot", cart, Vector3(-0.19, 1.10, 0.19),
			"按 [F] 看看锅里的汤", 2.2)


## 车上的两件工具：坐标全是**车本地单位**，会被整车缩放一起放大，
## 别按世界高度填。台面（旧炉门板顶面）在本地 y=1.22。
func _build_cart_tools(cart: Node3D) -> void:
	var gear := preload("res://scripts/chapter2/ch02_return_line.gd")
	if not Ch02State.has("ch02.wrench_taken"):
		# 餐车迎客面外侧，避开车内锅盖、饭盒与支柱。
		var wrench := gear.point(cart, "TrackWrench", Vector3(0.0, 0.76, 1.54),
			func() -> String: return "按 [F] 拿检修扳手",
			func() -> void: _take_cart_tool(cart, "TrackWrench", "ch02.wrench_taken", "拿到了检修扳手，可以松开运输站的阀杆。"))
		_track_wrench = wrench
		wrench.interact_range = 2.8
		wrench.set_meta("quest_interact_priority", 1)
		var stand := _zone_mat(Color("85633e"))
		_add_box_part(wrench, Vector3(0.62, 0.70, 0.40), Vector3(0, -0.41, 0), stand)
		_add_box_part(wrench, Vector3(0.68, 0.06, 0.47), Vector3(0, -0.04, 0), _metal)
		var model := Node3D.new()
		wrench.add_child(model)
		model.position.y = 0.30
		model.rotation.z = 1.12
		model.rotation.x = PI * 0.5
		model.scale = Vector3.ONE * 1.25
		gear.wrench(model)
		var shine := StandardMaterial3D.new()
		shine.albedo_color = Color("ffdb85")
		shine.metallic = 0.65
		shine.roughness = 0.30
		shine.emission_enabled = true
		shine.emission = Color("ffc45e")
		shine.emission_energy_multiplier = 0.42
		for mesh in model.get_children():
			if mesh is MeshInstance3D:
				mesh.material_override = shine
		var marker := Label3D.new()
		marker.name = "WrenchQuestMarker"
		marker.text = "检修扳手\n▼"
		marker.position = Vector3(0, 1.05, 0)
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.font_size = 48
		marker.pixel_size = 0.008
		marker.modulate = Color("ffe09a")
		marker.outline_modulate = Color("29180a")
		marker.outline_size = 10
		wrench.add_child(marker)
		_sync_wrench_available()
		Ch02State.flag_changed.connect(_on_wrench_flag_changed)
	if not Ch02State.has("ch02.furnace_door_taken"):
		var lid := gear.point(cart, "SpareFurnaceDoor", Vector3(0.38, 1.25, -0.22),
			func() -> String: return "按 [F] 拿旧炉门盖",
			func() -> void: _take_cart_tool(cart, "SpareFurnaceDoor", "ch02.furnace_door_taken", "拿到了旧炉门盖，可以装回备用小灶。"))
		gear.furnace_door(lid)


func _sync_wrench_available() -> void:
	if not is_instance_valid(_track_wrench) or _track_wrench.is_queued_for_deletion():
		return
	var active := Ch02State.has("ch02.crash") and not Ch02State.has("ch02.wrench_taken")
	_track_wrench.visible = active
	if active:
		_track_wrench.add_to_group("interactable")
	else:
		_track_wrench.remove_from_group("interactable")


func _on_wrench_flag_changed(key: String, _value: Variant) -> void:
	if key == "ch02.crash" or key == "ch02.wrench_taken":
		_sync_wrench_available()


func _take_cart_tool(cart: Node3D, node_name: String, flag: String, notice_text: String) -> void:
	if Ch02State.has(flag) or (flag == "ch02.wrench_taken" and not Ch02State.has("ch02.crash")):
		return
	Ch02State.set_flag(flag, true)
	var tool := cart.get_node_or_null(node_name)
	if tool != null:
		tool.queue_free()
	AUDIO.play_3d(self, "clank", cart.global_position, -14.0, 9.0)
	_announce(notice_text)


## 通用「看一眼」的物件：Ch02Prop 只当容器，网格塞成子节点。
func _add_prop(key: String, parent: Node3D, pos: Vector3, prompt: String,
		range_value := 2.6, flag := "") -> Node:
	var prop: Node = PropScript.new()
	prop.name = "Prop_" + key
	prop.position = pos
	prop.set("prop_key", key)
	prop.set("prompt_text", prompt)
	prop.set("interact_range", range_value)
	if not flag.is_empty():
		prop.set("flag_key", flag)
	parent.add_child(prop)
	return prop


func _build_machine() -> void:
	# 机器人原来站在轴线正中（2, 1.9），把营地唯一的一条通道堵住了。
	# 挪到菜畦南边，面朝西 —— 它是「在自家门口晒太阳的旧家电」。
	var seat := Vector3(9.0, _living_floor_offset(), 2.6)
	_machine = _make_npc("machine", "退休料理机械", seat,
			Color("6b6862"), Color("6b6862"), -1.7, "machine")
	if _machine == null:
		return
	if player != null:
		_machine.face_target = player
	_add_cylinder_collider(_machine, 0.5, 1.7, Vector3(0, 0.85, 0))
	_machine.bob_amp = 0.0
	_machine.interact_range = 3.0
	# 用建模参考里的 robot.glb 换掉程序化外壳：交互逻辑不变，只换外观。
	# 模型正面朝局部 +Z，yaw = -90° 让它面朝西（餐车与玩家进场的方向），
	# 胸前的碗、肩侧的夹钳、脚边的收音机才看得见。
	var procedural_body: Node = _machine.get_node_or_null("Body")
	if procedural_body != null:
		procedural_body.visible = false
	_robot_prop = _place_model("robot.glb", to_global(seat), 2.15, -PI * 0.5)

	var stool := CylinderMesh.new()
	stool.top_radius = 0.26
	stool.bottom_radius = 0.22
	stool.height = 0.46
	var stool_node := MeshInstance3D.new()
	stool_node.mesh = stool
	stool_node.position = seat + Vector3(0.15, 0.23, -0.95)
	if _stone != null:
		stool_node.material_override = _stone
	add_child(stool_node)
	_add_box_collider(stool_node, Vector3(0.4, 0.45, 0.4))

	_build_machine_parts(seat)
	_add_omni(seat + Vector3(0.0, 1.4, -1.3), Color(1.0, 0.72, 0.46), 1.8, 7.0)


## 退休料理机械身上的三件小物：托架里的缺口碗、肩侧卡住的夹钳、脚边闪着的收音机。
## 对白里点了三样东西（Ch02Lines.machine），这里把它们做成看得见的实物。
## 机器人模型 `robot.glb` 正面朝 +X（seat 为原点）：x+ 是胸前，z- 是它左肩一侧。
func _build_machine_parts(seat: Vector3) -> void:
	var parts := Node3D.new()
	parts.name = "MachineParts"
	parts.position = seat
	# 整个挂件跟机器人一起转 180°：局部 +X 始终是「机器人正面」
	parts.rotation.y = PI
	add_child(parts)

	# ---- 托架 + 缺口的碗
	_add_box_part(parts, Vector3(0.32, 0.045, 0.58), Vector3(0.53, 0.955, 0.0), _panel)
	var bowl_mat := StandardMaterial3D.new()
	bowl_mat.albedo_color = Color(0.82, 0.77, 0.65)
	bowl_mat.roughness = 0.72
	bowl_mat.emission_enabled = true
	bowl_mat.emission = Color(0.5, 0.45, 0.35)
	bowl_mat.emission_energy_multiplier = 0.12
	var bowl_root := Node3D.new()
	bowl_root.name = "MachineBowl"
	bowl_root.position = Vector3(0.57, 0.985, 0.0)
	parts.add_child(bowl_root)
	var bowl := CSGCombiner3D.new()
	bowl.name = "ChippedBowl"
	bowl_root.add_child(bowl)
	var bowl_body := CSGCylinder3D.new()
	bowl_body.radius = 0.155
	bowl_body.height = 0.13
	bowl_body.sides = 18
	bowl_body.position = Vector3(0, 0.065, 0)
	bowl_body.material = bowl_mat
	bowl.add_child(bowl_body)
	var notch := CSGBox3D.new()
	notch.name = "Chip"
	notch.size = Vector3(0.12, 0.11, 0.12)
	notch.position = Vector3(0.035, 0.125, 0.13)
	notch.rotation = Vector3(0.0, 0.55, 0.3)
	notch.operation = CSGShape3D.OPERATION_SUBTRACTION
	bowl.add_child(notch)
	var soup := CylinderMesh.new()
	soup.top_radius = 0.115
	soup.bottom_radius = 0.095
	soup.height = 0.014
	soup.radial_segments = 16
	_add_mesh_part(bowl_root, soup, Vector3(0, 0.132, 0), _black)

	# ---- 肩侧伸出来的夹钳：两片张到一半就卡住的金属
	var tongs_root := Node3D.new()
	tongs_root.name = "MachineTongs"
	tongs_root.position = Vector3(-0.04, 1.55, -0.5)
	parts.add_child(tongs_root)
	var tongs_mat := StandardMaterial3D.new()
	tongs_mat.albedo_color = Color(0.62, 0.6, 0.56)
	tongs_mat.metallic = 0.6
	tongs_mat.roughness = 0.35
	for i in 2:
		var pivot := Node3D.new()
		pivot.name = "MachineClamp%d" % i
		pivot.rotation.z = (1.0 if i == 0 else -1.0) * 0.26
		tongs_root.add_child(pivot)
		var arm := BoxMesh.new()
		arm.size = Vector3(0.6, 0.055, 0.05)
		_add_mesh_part(pivot, arm, Vector3(0.3, 0.0, 0.0), tongs_mat)
		var tip := BoxMesh.new()
		tip.size = Vector3(0.1, 0.095, 0.065)
		_add_mesh_part(pivot, tip, Vector3(0.62, 0.0, 0.0), tongs_mat)
		_machine_clamps.append(pivot)
	var joint := CylinderMesh.new()
	joint.top_radius = 0.05
	joint.bottom_radius = 0.05
	joint.height = 0.12
	var joint_node := _add_mesh_part(tongs_root, joint, Vector3.ZERO, tongs_mat)
	joint_node.rotation.x = PI * 0.5

	# ---- 脚边的收音机：一只小箱子 + 会闪的调谐窗 + 很轻的电流声
	var radio := Node3D.new()
	radio.name = "MachineRadio"
	radio.position = Vector3(0.62, 0.11, 0.8)
	parts.add_child(radio)
	var radio_body := StandardMaterial3D.new()
	radio_body.albedo_color = Color(0.3, 0.25, 0.2)
	radio_body.roughness = 0.75
	radio_body.metallic = 0.2
	_add_box_part(radio, Vector3(0.34, 0.22, 0.24), Vector3.ZERO, radio_body)
	_add_box_part(radio, Vector3(0.02, 0.13, 0.14), Vector3(0.172, -0.02, 0.0), _black)
	_radio_panel_mat = StandardMaterial3D.new()
	_radio_panel_mat.albedo_color = Color(0.3, 0.19, 0.1)
	_radio_panel_mat.roughness = 0.45
	_radio_panel_mat.emission_enabled = true
	_radio_panel_mat.emission = Color(1.0, 0.62, 0.25)
	_radio_panel_mat.emission_energy_multiplier = 0.7
	_add_box_part(radio, Vector3(0.024, 0.075, 0.055), Vector3(0.172, 0.01, -0.085),
			_radio_panel_mat)
	var antenna := CylinderMesh.new()
	antenna.top_radius = 0.006
	antenna.bottom_radius = 0.008
	antenna.height = 0.38
	var antenna_node := _add_mesh_part(radio, antenna, Vector3(-0.1, 0.26, 0.06), _metal)
	antenna_node.rotation.z = -0.32
	var hum := AUDIO.play_3d_loop(self, "radio_hum",
			parts.to_global(radio.position + Vector3(0, 0.05, 0)), -22.0, 7.5, 0.0)
	if hum != null:
		hum.name = "MachineRadioHum"


## 机器小物的持续小动作：收音机窗口忽明忽暗，夹钳一直试着合拢又卡住。
func _update_machine_parts(delta: float) -> void:
	_machine_time += delta
	if _radio_panel_mat != null:
		var glow := 0.62 + 0.22 * sin(_machine_time * 5.3) \
				+ 0.16 * sin(_machine_time * 13.7 + 1.1)
		_radio_panel_mat.emission_energy_multiplier = clampf(glow, 0.2, 1.1)
	if not _machine_clamps.is_empty():
		var twitch := sin(_machine_time * 1.15) * 0.07
		for i in _machine_clamps.size():
			var pivot: Node3D = _machine_clamps[i]
			if not is_instance_valid(pivot):
				continue
			var side := 1.0 if i == 0 else -1.0
			pivot.rotation.z = side * (0.26 + twitch)


func _build_furnace_backdrop() -> void:
	_solid_box(Vector3(9.0, 11.0, 9.0), Vector3(24.0, 5.5, -6.5), _charcoal)
	_solid_box(Vector3(4.2, 3.0, 4.2), Vector3(22.6, 1.5, -6.0), _charcoal)
	_furnace_light = _add_omni(Vector3(21.6, 2.2, -6.5), Color(1.0, 0.22, 0.08), 2.2, 22.0)


func _spawn_player() -> void:
	player = CavePlayerScript.new()
	player.name = "CavePlayer"
	add_child(player)
	player.global_position = Vector3(-13.0, 0.2, 2.5)
	player.rotation.y = atan2(-1.0, 0.0)
	player.interact_focus_changed.connect(_on_focus_changed)

	game_camera = CameraScript.new()
	game_camera.name = "PlayerCamera"
	add_child(game_camera)
	game_camera.current = true
	game_camera.yaw = atan2(-1.0, 0.0)
	game_camera.initialized = false
	player.camera = game_camera
	_apply_face_targets()


func _build_dialogue() -> void:
	dialogue = DialogueScript.new()
	dialogue.name = "Dialogue"
	add_child(dialogue)
	dialogue.started.connect(_on_dialogue_started)
	dialogue.finished.connect(_on_dialogue_finished)
	dialogue.line_shown.connect(_on_line_shown)
	if _choice == null:
		_choice = Ch02ChoiceUI.new()
		_choice.name = "EnergyChoice"
		add_child(_choice)
		_choice.chosen.connect(_on_energy_chosen)


# ------------------------------------------------------------------ 交互
func _apply_face_targets() -> void:
	for npc in _npcs:
		if npc != null and is_instance_valid(npc) and npc.face_target == null:
			npc.face_target = player


func _make_npc(key: String, label: String, pos: Vector3, color: Color, apron: Color,
		yaw: float, kind := "resident", model: PackedScene = null, pose := "") -> Ch02Npc:
	var npc := NpcScript.new()
	npc.name = "Npc_" + key
	npc.line_key = key
	npc.display_name = label
	npc.body_color = color
	npc.apron_color = apron
	# body_kind 必须在上树之前定好：外观是在 _ready 里一次性搭出来的
	npc.body_kind = kind
	if not pose.is_empty():
		npc.wounded_pose = pose
	npc.food_model = model
	npc.scale = Vector3.ONE * 1.12
	# 洞穴里环境光比独立场景亮得多，角色反照率要跟着压下去
	if docked:
		npc.set_meta("albedo_scale", 0.42)
	npc.position = pos
	npc.rotation.y = yaw
	npc.face_target = player
	add_child(npc)
	npc.interact_requested.connect(_on_npc_talk)
	_npcs.append(npc)
	return npc


func _on_npc_talk(npc: Node) -> void:
	if dialogue == null or dialogue.is_playing():
		return
	var key := String(npc.get("line_key"))
	if Ch02State.has("ch02.boss_down") and not Ch02State.has("ch02.recovery_checked") and key == "resident_pipe":
		_start_dialogue([{"who": "居民", "text": "供热管道的压力稳住了，大家都平安。备用灶台也重新亮起来了。"}, {"who": "奶蛙", "text": "太好了。我去跟陶陶说一声。"}], "ch02.recovery_checked", key)
		return
	if key == "taotao" and Ch02State.has("ch02.boss_down") and not Ch02State.has("ch02.recovery_checked") and not Ch02State.has("ch02.farewell_done"):
		_start_dialogue([{"who": "陶陶", "text": "先去看看供热管道旁的居民吧，我想确认大家都没事。"}], "", key)
		return
	if key == "taotao" and Ch02State.has("ch02.boss_down"):
		if not Ch02State.has("ch02.farewell_done"):
			_start_dialogue(LinesScript.taotao_ending("stove"), "ch02.farewell_done", key)
		else:
			_start_dialogue([{"who": "陶陶", "text": "路上小心。炉后岩壁的裂隙在等你。"}], "", key)
		return
	if key == "taotao" and Ch02State.has("met_taotao") and not Ch02State.has("ch02.boss_down"):
		open_communicator()
		return
	match key:
		"taotao":
			_start_dialogue(LinesScript.taotao_first(), "met_taotao", key)
		"machine":
			_start_dialogue(LinesScript.machine(), "", key)
		_:
			var lines := LinesScript.resident(key)
			for line in lines:
				line["who"] = npc.display_name
			_start_dialogue(lines, "", key)


## talk_key 记下这段对话是跟谁说的：只有跟陶陶说完，她才起身去工位。
## 和居民、旧机械说完话把她支走，读起来像 bug。
func is_story_ui_open() -> bool:
	return (is_instance_valid(magic_call) and magic_call.is_playing()) or (dialogue != null and dialogue.is_playing()) or (_choice != null and _choice.is_open()) \
			or (get_node_or_null("AfterBossChoice") != null and get_node("AfterBossChoice").is_open())


func get_taotao_conversation_target() -> Node3D:
	if _taotao_conversation and dialogue != null and dialogue.is_playing():
		return player
	return null


func _start_dialogue(lines: Array, flag: String, talk_key := "") -> void:
	# 上一段还没读完就来了新的一段（比如战前通话管没关就进了 Boss 战）：
	# 先把旧的收掉，否则 play() 会因为「正在播」直接返回，新的一段永远出不来。
	if dialogue.is_playing():
		# 悄悄收掉：不能让 finished 信号跑一遍收尾逻辑（会提前写章节完成、弹善后选择）
		dialogue.set_block_signals(true)
		dialogue.stop()
		dialogue.set_block_signals(false)
	_taotao_conversation = talk_key != "remote" and (talk_key == "taotao" or lines.any(
			func(line: Dictionary) -> bool: return line.get("who") == "陶陶"))
	_pending_flag = flag
	_talk_key = talk_key
	if talk_key == "remote" and Ch02State.has("magic_communicator_unlocked") and lines.any(func(line: Dictionary) -> bool: return line.get("who") == "陶陶"):
		_ensure_magic_call()
		_scripted_call = true
		magic_call.accept("ch02_scripted", lines, player)
		return
	dialogue.play(lines, player.get_parent().get_node_or_null("TaoTao") as Node3D if player != null and docked and _taotao_conversation else null, player)


func _on_dialogue_started() -> void:
	# 玩家追上她说话时人得站住：一边说话一边滑走很出戏。
	# 对话结束后 _on_dialogue_finished 会从她当下的位置重新接着走。
	_pause_taotao_walk()
	if player != null:
		player.movement_locked = true
	if game_camera != null:
		game_camera.cinematic_locked = true
	if _prompt_panel != null:
		_prompt_panel.modulate.a = 0.0


func _on_dialogue_finished() -> void:
	if is_instance_valid(_communicator_gift):
		_communicator_gift.queue_free()
		_communicator_gift = null
	_taotao_conversation = false
	if player != null:
		player.movement_locked = false
	if game_camera != null:
		game_camera.cinematic_locked = false
	if _ending:
		_ending = false
		_finish_chapter()
		return
	if _after_stuck:
		_after_stuck = false
		_spawn_stuck_valve()
	if _after_rest:
		_after_rest = false
		_finish_valve_beat()
	if _pending_flag != "":
		if _pending_flag == "ch02.farewell_done" and not RunState.has_item("ch02_taotao_farewell_box"):
			RunState.give_item("ch02_taotao_farewell_box")
			RunState.save_progress()
			_announce("获得：陶陶的临别饭盒")
		if _pending_flag == "ch02.farewell_done":
			RunState.collect_gear("ember_lantern")
			if not RunState.has_item("ch02_repair_lamp"):
				RunState.give_item("ch02_repair_lamp")
			_announce("获得：检修灯")
		if _pending_flag == "ch02.station_cart_checked":
			if not RunState.has_item("ch02_wc073_manifest"):
				RunState.give_item("ch02_wc073_manifest")
			Ch02State.set_flag("player_has_transport_record", true)
		if _pending_flag == "ch02.cooking_dialogue_done":
			Ch02State.queue_magic_call("ch02_call_evidence")
			Ch02State.complete_magic_call("ch02_call_evidence")
		if _pending_flag == "ch02.warehouse_signature_read":
			Ch02State.set_flag("ch02.golden_learned", true)
		if _pending_flag == "met_taotao":
			Ch02State.unlock_magic_communicator()
			_announce("获得：旧式魔法通讯仪 · T 联系陶陶")
			Ch02State.set_flag("ch02.wrench_taken", true)
			Ch02State.set_flag("ch02.crash", true)
		Ch02State.set_flag(_pending_flag, true)
		_pending_flag = ""
	# 只认「刚才是跟陶陶说完话」这一种情况：和居民、旧机械说完话不该让她动身。
	var talked_to := _talk_key
	_talk_key = ""
	# 开门看的是「认识陶陶了没有」，不是「这是第几次对话」。
	# 之前只在初遇那次开门，老存档或重进时会永远卡在生活区。
	# 第一次分别：她去照顾生活区居民，不再跟随奶蛙去运输或研究区域。
	if talked_to == "taotao" and Ch02State.has("met_taotao") and not Ch02State.has("ch02.boss_down"):
		_leave_to_residents()
	if not _gate_opened and bool(Ch02State.get_flag("met_taotao", false)):
		_gate_opened = true
		_open_gate()
		_announce("前往熔岩运输站：关闭三个喷气阀，清出运输线。按 T 联系陶陶。")
	if not docked:
		_alarm_active = true
		_show_notice("主炉的压力还在往上走。顺着热管往东，陶陶在餐车边。")


## 停靠模式下用宿主场景的提示条，独立模式用自己那条
func _announce(text: String) -> void:
	if docked:
		# 生活区现在挂在 Zone_Lower_Entrance 下面，所以要一路向上找宿主
		var host := get_parent()
		while host != null:
			if host.has_method("_notice"):
				host.call("_notice", text)
				return
			host = host.get_parent()
		return
	_show_notice(text)


func _on_line_shown(_index: int, line: Dictionary) -> void:
	var fx := String(line.get("fx", ""))
	if fx == "communicator" and not Ch02State.has("magic_communicator_unlocked"):
		AUDIO.play_2d(self, "bell", -8.0)
		_show_communicator_gift()
		return
	if fx == "alarm":
		_alarm_active = true
		# 撞车：先响铃，白汽再翻上来（只挡视线，不挡路）
		_ring_dock_bell()
		# 事故是叙事焦点；不再依赖远处的 3D 金属响，避免被环境音乐盖过。
		AUDIO.play_2d(self, "dock_collapse", -2.0)
		CharacterVoiceManager.play_once("taotao_collapse")
		_show_dock_steam()
		# 新流程：这句旁白就是「车撞了」。写旗标，任务卡从「跟陶陶去最后一户」切到清运输线
		if not docked:
			_show_notice("运输站分流阀损坏。先去关闭三处喷气阀。")
		return
	if fx == "rescue_call":
		CharacterVoiceManager.stop_voice()
		_play_rescue_voice()
		return
	if fx == "map":
		# 摊开地图只把小图亮出来，不抢全屏：玩家还在对话里
		var host := _host_node()
		if host != null and host.has_method("_ch02_reveal_map"):
			host.call("_ch02_reveal_map")
		return
	if fx == "quest":
		var host3 := _host_node()
		if host3 != null and host3.has_method("_ch02_flash_objective"):
			host3.call("_ch02_flash_objective")
		return
	if fx == "bell_cart":
		# 山道上先滚过来的那一辆：比岩壁的卸货铃更远，音量压到 -13dB
		var far := global_position + Vector3(0.0, 6.0, -18.0)
		if _dock_bell != null and is_instance_valid(_dock_bell):
			far = _dock_bell.global_position + Vector3(0.0, 2.0, -10.0)
		AUDIO.play_3d(self, "bell_cart", far, -13.0, 90.0)
		return
	if fx == "bell":
		_ring_dock_bell()
		var host2 := _host_node()
		if host2 != null and host2.has_method("_ch02_note_bell"):
			host2.call("_ch02_note_bell")
		return


func _play_rescue_voice() -> void:
	if is_instance_valid(_rescue_voice) and _rescue_voice.playing:
		return
	if not is_instance_valid(_rescue_voice):
		_rescue_voice = AudioStreamPlayer.new()
		_rescue_voice.name = "RescueVoice"
		_rescue_voice.stream = load("res://assets/Audio/Voice/Chapter2Child/rescue_call.mp3") as AudioStream
		_rescue_voice.volume_db = -1.0
		add_child(_rescue_voice)
	if _rescue_voice.stream != null:
		_rescue_voice.play()


## 往上找火山洞窟宿主（docked 模式时对话层挂在生活区里）
func _host_node() -> Node:
	var host := get_parent()
	while host != null:
		if host.has_method("_ch02_open_map") or host.has_method("_ch02_note_bell"):
			return host
		host = host.get_parent()
	return null


func _on_focus_changed(target: Node) -> void:
	if _prompt_label == null or _prompt_panel == null:
		return
	if target == null or not is_instance_valid(target) or not target.has_method("get_prompt"):
		_prompt_label.text = ""
		_prompt_panel.modulate.a = 0.0
		return
	_prompt_label.text = String(target.call("get_prompt"))
	_prompt_panel.modulate.a = 1.0


# ------------------------------------------------------------------ HUD
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	_card = PanelContainer.new()
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.offset_left = -250.0
	_card.offset_right = 250.0
	_card.offset_top = 30.0
	_card.offset_bottom = 118.0
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel",
			_panel_style(Color(0.10, 0.07, 0.05, 0.90), ORANGE, 16, 2))
	root.add_child(_card)
	var card_label := Label.new()
	card_label.text = "第二章 · 火山工坊\n最后半格的炉火"
	card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card_label.add_theme_font_size_override("font_size", 22)
	card_label.add_theme_color_override("font_color", CREAM)
	_card.add_child(card_label)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_left = -260.0
	_prompt_panel.offset_right = 260.0
	_prompt_panel.offset_top = -132.0
	_prompt_panel.offset_bottom = -92.0
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_theme_stylebox_override("panel",
			_panel_style(Color(0.11, 0.07, 0.04, 0.90), ORANGE, 16, 2))
	_prompt_panel.modulate.a = 0.0
	root.add_child(_prompt_panel)
	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 20)
	_prompt_label.add_theme_color_override("font_color", CREAM)
	_prompt_panel.add_child(_prompt_label)

	_notice_panel = PanelContainer.new()
	_notice_panel.anchor_left = 0.5
	_notice_panel.anchor_right = 0.5
	_notice_panel.offset_left = -300.0
	_notice_panel.offset_right = 300.0
	_notice_panel.offset_top = 130.0
	_notice_panel.offset_bottom = 178.0
	_notice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice_panel.add_theme_stylebox_override("panel",
			_panel_style(Color(0.11, 0.07, 0.04, 0.94), ORANGE, 18, 2))
	_notice_panel.modulate.a = 0.0
	root.add_child(_notice_panel)
	_notice_label = Label.new()
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notice_label.add_theme_font_size_override("font_size", 19)
	_notice_label.add_theme_color_override("font_color", CREAM)
	_notice_panel.add_child(_notice_label)

	var help := Label.new()
	help.text = "WASD 移动    空格 翻滚    左键 挥锅    F 交互    Esc 返回标题"
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.offset_left = 28.0
	help.offset_right = 900.0
	help.offset_top = -34.0
	help.offset_bottom = -10.0
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", Color(0.80, 0.72, 0.58, 0.85))
	help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(help)


func _show_chapter_card() -> void:
	if _card == null:
		return
	var tween := create_tween()
	tween.tween_interval(2.8)
	tween.tween_property(_card, "modulate:a", 0.0, 0.9)


func _show_notice(text: String) -> void:
	if _notice_label == null or _notice_panel == null:
		return
	_notice_label.text = text
	_notice_panel.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(2.4)
	tween.tween_property(_notice_panel, "modulate:a", 0.0, 0.7)


func _panel_style(background: Color, border: Color, radius: int, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	return style


func _return_to_title() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(TITLE_SCENE)


# ------------------------------------------------------------------ 搭建工具
func _solid_box(size: Vector3, center: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = center
	var box := BoxMesh.new()
	box.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = box
	if mat != null:
		instance.material_override = mat
	body.add_child(instance)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	add_child(body)
	return body


## 只加碰撞、不渲染的静态体：形状挂在传入的父节点下，offset 是本地偏移
func _add_box_collider(parent, size: Vector3, offset := Vector3.ZERO) -> void:
	var host := parent as Node3D
	if host == null:
		return
	var body := StaticBody3D.new()
	body.position = offset
	var node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	node.shape = box
	body.add_child(node)
	host.add_child(body)


func _add_cylinder_collider(parent, radius: float, height: float, offset := Vector3.ZERO) -> void:
	var host := parent as Node3D
	if host == null:
		return
	var body := StaticBody3D.new()
	body.position = offset
	var node := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = height
	node.shape = cylinder
	body.add_child(node)
	host.add_child(body)


func _add_capsule_collider(parent, radius: float, height: float, offset := Vector3.ZERO) -> void:
	var host := parent as Node3D
	if host == null:
		return
	var body := StaticBody3D.new()
	body.position = offset
	var node := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	node.shape = capsule
	body.add_child(node)
	host.add_child(body)


func _add_box_part(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _add_mesh_part(parent, box, pos, mat)


func _add_mesh_part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	if mat != null:
		instance.material_override = mat
	parent.add_child(instance)
	return instance


## 按目标高度缩放并落地，避免依赖素材原始尺寸
func _deco_mesh(file: String, pos: Vector3, target_height: float, yaw: float, mat: Material) -> MeshInstance3D:
	var path := MESH_DIR + file
	if not ResourceLoader.exists(path):
		return null
	var mesh := load(path) as Mesh
	if mesh == null:
		return null
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var aabb := mesh.get_aabb()
	var source_height := maxf(aabb.size.y, 0.001)
	var scale_factor := target_height / source_height
	instance.scale = Vector3.ONE * scale_factor
	instance.position = pos + Vector3(0, -aabb.position.y * scale_factor, 0)
	instance.rotation.y = yaw
	if mat != null:
		instance.material_override = mat
	add_child(instance)
	return instance


func _add_omni(pos: Vector3, color: Color, energy: float, range_value: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	# 环境光已经压到 0.32，这里要把地台重新点亮：它是画面里除岩浆外最亮的一块
	light.light_energy = energy * (1.5 if docked else 1.0)
	light.omni_range = range_value
	light.shadow_enabled = false
	add_child(light)
	return light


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


## 生活区闸门后面的三块区域：运输站 → 主炉控制区 → 千席宴炉。
## 房主是 volcano_cave，所以这里把区块挂到父节点上，坐标用世界坐标。
func _build_blocks() -> void:
	if _blocks != null:
		return
	var blocks_script: Script = load("res://scripts/chapter2/ch02_blocks.gd") as Script
	if blocks_script == null:
		return
	var host := get_parent()
	if host == null:
		return
	_blocks = blocks_script.new()
	_blocks.name = "Ch02Blocks"
	host.add_child(_blocks)
	# 闸门是椭圆上的一条弦，弦以东还有一小块地台。
	# 区块必须从**地台东端**开始，否则走廊会插进生活区里。
	# y 低 2 厘米：两者在水平方向有 0.5 米重叠，同高会共面闪烁。
	var world_origin: Vector3 = global_transform * Vector3(_corridor_x, 0.04, 0.0)
	_blocks.setup(world_origin, player)
	_blocks.boss_defeated.connect(_on_boss_defeated)
	_blocks.boss_gate_opened.connect(_on_boss_gate_opened)


## 控制台放行之后，陶陶从通话管里交代千席宴炉的打法（新流程「六、千席宴炉」）。
## 只播一次，读档回来不重复播。
func _on_boss_gate_opened() -> void:
	if bool(Ch02State.get_flag("ch02.boss_briefed", false)):
		return
	Ch02State.set_flag("ch02.boss_briefed", true)
	_start_dialogue(LinesScript.taotao_boss_brief(), "", "remote")


func _on_boss_defeated() -> void:
	_alarm_active = false
	Ch02State.set_flag("ch02.energy", Ch02State.get_flag("ch02.energy_branch", "stove"))
	# 取消提前传送和结束卡：玩家必须自己撤出主炉，完成善后再告别。
	Ch02State.set_flag("ch02.after_choice", true)
	_pause_taotao_walk()
	_stop_taotao_shake()
	if _taotao != null and terrace_d != null:
		_taotao.global_position = to_global(Vector3(1.1, _living_floor_offset(), 4.6))
		_taotao.face_target = player
	_start_dialogue(LinesScript.furnace_escape(), "", "remote")


# 旧调用兼容：战后不再弹出离开 / 留下的选择。
func _ask_after_boss() -> void:
	Ch02State.set_flag("ch02.after_choice", true)
	Ch02State.set_flag("ch02.helped_after", true)
	_announce("先撤回备用小厨房接上应急燃料，再向陶陶告别。")


func _finish_chapter() -> void:
	_ask_after_boss()


func _on_energy_chosen(id: String) -> void:
	Ch02State.set_flag("ch02.energy", id)
	_ask_after_boss()

func _show_ending_card() -> void:
	var layer := CanvasLayer.new()
	layer.name = "EndingCard"
	layer.layer = 21
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -280.0
	panel.offset_right = 280.0
	panel.offset_top = -80.0
	panel.offset_bottom = 80.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.modulate.a = 0.0
	panel.add_theme_stylebox_override("panel",
			_panel_style(Color(0.08, 0.05, 0.03, 0.95), ORANGE, 18, 2))
	root.add_child(panel)
	var label := Label.new()
	label.text = "第二章 · 火山工坊\n完"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", CREAM)
	panel.add_child(label)
	var tween := create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.8)
	await get_tree().create_timer(3.6).timeout
	if is_instance_valid(layer):
		layer.queue_free()


## 通用模型摆放：按包围盒缩放到目标高度、底面落地、可指定朝向。
## GLB 的原始尺寸和朝向我们控制不了，所以一律走这里，不要直接 add_child。
## 同时剥掉模型自带的碰撞体，避免和关卡碰撞打架。
func _place_model(file: String, world_pos: Vector3, target_height: float, yaw := 0.0) -> Node3D:
	var path := MODEL_DIR + file
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var node := packed.instantiate() as Node3D
	if node == null:
		return null
	add_child(node)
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
	# 蒙皮网格的包围盒可能是空的或者离谱的大。宁可这个模型不摆，
	# 也不要摆出一个占满半个场景的怪物。
	if height < 0.01 or height > 200.0:
		push_warning("模型尺寸异常，已跳过：%s (height=%.3f)" % [file, height])
		node.queue_free()
		return null
	var factor := clampf(target_height / height, 0.001, 50.0)
	print("[model] ", file, " raw_h=", snappedf(height, 0.01), " scale=", snappedf(factor, 0.001))
	node.scale = Vector3.ONE * factor
	node.rotation.y = yaw
	# 绕 Y 旋转不改变底面高度，所以可以直接用未旋转的包围盒底
	node.global_position = world_pos + Vector3(0, -aabb.position.y * factor, 0)
	return node


## 模型相对自身根节点的包围盒（含所有子网格）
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


## 种植园：白色矮栅栏围一个长方形，里面整齐排几盆植物。
## 生活区不能只有机器和箱子，得有一块「他们在种东西」的地方。
func _build_garden() -> void:
	# 还是原来那块方形菜畦，只是整体挪到平台东侧、斜 45° 靠边
	var garden := preload("res://scenes/chapter2/living/garden.tscn").instantiate() as Node3D
	# 预制体内容中心大约在原点 + (8, 0, 9)，所以这里写 (5, 0, 6) → 落点 (13, 0, 15)
	# 下车点在南侧、面向营地，这块正好在右手边，且离石屋(17.4,-6.8)和货台(20,5)都远
	garden.position = Vector3(-2.0, _living_floor_offset(), 10.0)
	garden.name = "Garden"
	garden.rotation.y = deg_to_rad(30.0)
	add_child(garden)


## 主炉接口：一段加粗的管接头，一圈发红的接头环，地上丢着扳手。
## 这一段的意义全在「看得见她卡住了」，不用台词解释。
func _build_junction() -> void:
	var body := CylinderMesh.new()
	body.top_radius = 0.5
	body.bottom_radius = 0.56
	body.height = 1.7
	var body_node := MeshInstance3D.new()
	body_node.mesh = body
	body_node.position = _junction_pos + Vector3(0, 0.85, 0)
	body_node.material_override = _metal
	add_child(body_node)

	_junction_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.46
	ring.outer_radius = 0.62
	_junction_ring.mesh = ring
	_junction_ring.rotation.x = PI * 0.5
	_junction_ring.position = _junction_pos + Vector3(0, 1.55, 0)
	var ember := _load_mat("res://assets/chapter2/materials/mat_ember.tres")
	if ember != null:
		_junction_ring.material_override = ember
	add_child(_junction_ring)

	_junction_light = _add_omni(_junction_pos + Vector3(0, 1.5, 0),
			Color(1.0, 0.3, 0.12), 2.2, 7.0)

	# 地上的扳手
	_add_box_part(self, Vector3(0.52, 0.06, 0.1), _junction_pos + Vector3(0.7, 0.05, -0.55), _metal)
	_add_box_part(self, Vector3(0.14, 0.06, 0.22), _junction_pos + Vector3(0.95, 0.05, -0.55), _metal)


## 每帧判断要不要把这一幕推到玩家面前
func _poll_stuck_scene() -> void:
	# 用存档里的旗标判断，否则重进章节这一幕会重播一次
	if _stuck_seen or bool(Ch02State.get_flag("ch02.valve_seen", false)):
		return
	if _taotao == null or player == null or terrace_d == null:
		return
	if not Ch02State.has("ch02.crash") and not Ch02State.has("ch02.area_transport"):
		return
	if bool(Ch02State.get_flag("ch02.boss_down", false)):
		return
	var target: Vector3 = terrace_d.call("junction_position")
	if player.global_position.distance_to(target) < 7.0:
		pass # 已移除独立维修平台任务


## 读档还原用：直接把她放回工位。剧情里她走上去的那段走的是
## _walk_taotao_to_workshop()，这里保留瞬移，因为重进章节不该再演一遍路程。
func _move_taotao_to_junction() -> void:
	if _taotao == null or terrace_d == null:
		return
	_pause_taotao_walk()
	# 不再回头看玩家：她现在只盯着那个接口
	_taotao.face_target = null
	_taotao.global_position = terrace_d.call("get", "taotao_spot")
	_taotao.rotation.y = 0.0
	_start_taotao_junction_pose()


## 陶陶从餐车边走去台地 D 的工位（她说的「工具间」）。
## 路径：营地 → 轴线上的中央大阶梯 → L1 落台 → 台地 D，每个点都用射线贴地，
## 所以上下阶梯时脚是踩在踏面上的，不会浮空也不会陷进石梯。
## 已经在工位上、或已经有一条路在走时直接返回（可重复调用）。
func _walk_taotao_to_workshop() -> void:
	if _taotao == null or terrace_d == null:
		return
	var target: Vector3 = terrace_d.call("get", "taotao_spot")
	if _taotao.global_position.distance_to(target) < 0.9:
		return
	if _taotao_walk_tween != null and _taotao_walk_tween.is_valid():
		return
	# 走路时不能保持「低头跟接口较劲」那个前倾 + 抖动
	_stop_taotao_shake()
	_taotao.face_target = null
	if _taotao_body != null:
		_taotao_body.rotation = Vector3.ZERO
	var path := _taotao_route_to_workshop(_taotao.global_position, target)
	if path.size() < 2:
		return
	_taotao_walk_tween = create_tween()
	_taotao_walk_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i in range(1, path.size()):
		var from: Vector3 = path[i - 1]
		var to: Vector3 = path[i]
		var dist := from.distance_to(to)
		if dist < 0.05:
			continue
		var dur := dist / TAOTAO_WALK_SPEED
		# 模型正面是 -Z，朝向要用 atan2(-dx, -dz)，和 ch02_npc 里转向的算法一致
		var yaw := atan2(-(to.x - from.x), -(to.z - from.z))
		_taotao_walk_tween.tween_property(_taotao, "global_position", to, dur)
		_taotao_walk_tween.parallel().tween_property(_taotao, "rotation:y", yaw,
				minf(dur, 0.45))
	_taotao_walk_tween.tween_callback(_on_taotao_reached_workshop)


## 折线路径：手写的几个拐点（避开餐车、对准梯口、落在落台中央），
## y 交给射线去贴地，改动地形时不用回来重算高度。
func _taotao_route_to_workshop(from: Vector3, target: Vector3) -> PackedVector3Array:
	var raw: Array[Vector3] = [
		Vector3(from.x, 0.0, from.z),
		Vector3(-37.2, 0.0, 12.0),
		Vector3(-38.7, 0.0, 6.4),
		Vector3(-39.0, 0.0, 3.6),
		# 梯口必须有一拐：大阶梯的碰撞是一整块斜楔（z=1.0 → -5.12 升 4.65 m），
		# 直接从平地斜着连到梯顶会让她在梯口悬空一米多。
		Vector3(-39.0, 0.0, 1.0),
		Vector3(-39.0, 0.0, -5.0),
		Vector3(-38.8, 0.0, -8.6),
		Vector3(-37.2, 0.0, -12.4),
		Vector3(target.x, 0.0, target.z),
	]
	var path := PackedVector3Array()
	for p in raw:
		path.append(_ground_point(p))
	return path


## 从上方 6 m 往下打一条射线取脚下的地面高度；打空就退回原高度。
## 起点只取 6 m 是因为台地 D 头顶 8.7 m 处有吊梁，再高会先打到梁上。
func _ground_point(flat: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	if space == null:
		return flat + Vector3(0, 0.02, 0)
	var q := PhysicsRayQueryParameters3D.create(
			Vector3(flat.x, flat.y + 6.0, flat.z),
			Vector3(flat.x, flat.y - 1.2, flat.z), 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return flat + Vector3(0, 0.02, 0)
	return Vector3(flat.x, float(hit.position.y) + 0.02, flat.z)


func _on_taotao_reached_workshop() -> void:
	_taotao_walk_tween = null
	if _taotao == null or terrace_d == null:
		return
	_taotao.global_position = terrace_d.call("get", "taotao_spot")
	_taotao.rotation.y = 0.0
	_start_taotao_junction_pose()


## 站在工位上的姿势：低头、小幅抖动，读成「在跟漏压的接口较劲」
func _start_taotao_junction_pose() -> void:
	_stop_taotao_shake()
	if _taotao_body == null:
		return
	_taotao_body.rotation.x = -0.2
	_shake_tween = create_tween().set_loops()
	_shake_tween.tween_property(_taotao_body, "rotation:z", 0.06, 0.16)
	_shake_tween.tween_property(_taotao_body, "rotation:z", -0.06, 0.16)


func _stop_taotao_shake() -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	if _taotao != null:
		_taotao_body = _taotao.get_node_or_null("Body") as Node3D
	if _taotao_body != null:
		_taotao_body.rotation.z = 0.0


## 打断走路（对话开始、或读档把她直接放回工位时）
func _pause_taotao_walk() -> void:
	if _taotao_walk_tween != null and _taotao_walk_tween.is_valid():
		_taotao_walk_tween.kill()
	_taotao_walk_tween = null


func _try_start_stuck() -> void:
	if _stuck_seen or dialogue == null or dialogue.is_playing():
		return
	_stuck_seen = true
	Ch02State.set_flag("ch02.valve_seen", true)
	_after_stuck = true
	_start_dialogue(LinesScript.taotao_stuck(), "")


func _spawn_stuck_valve() -> void:
	if terrace_d == null or _stuck_valve != null:
		return
	_stuck_valve = terrace_d.call("spawn_valve")
	if _stuck_valve == null:
		return
	_stuck_valve.turned.connect(_on_stuck_valve_turned)
	_announce("她旁边那个支阀还在漏压。")


func _on_stuck_valve_turned() -> void:
	Ch02State.set_flag("ch02.valve_shift", true)
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	if _taotao_body != null:
		_taotao_body.rotation = Vector3.ZERO
	if terrace_d != null:
		terrace_d.call("close_junction_light")
		terrace_d.call("reveal_bench")
	# 她终于坐下，机械过来接手
	if _taotao != null and terrace_d != null:
		_taotao.face_target = null
		_taotao.global_position = terrace_d.call("get", "bench_spot")
		_taotao.rotation.y = PI
		if _taotao_body != null:
			_taotao_body.rotation.x = -0.08
	_after_rest = true
	_start_dialogue(LinesScript.taotao_rested(), "")


## 坐定之后：机器人点一下头，算是「这次接住了」
func _finish_valve_beat() -> void:
	if terrace_d != null:
		terrace_d.call("nod_helper")
func _restore_stuck_state() -> void:
	if Ch02State.has("ch02.boss_down"):
		return
	# 台地 D 由 volcano_cave 在 bind_host 之后才注入，早退出去等它建好再调一次；
	# 否则这里会把 _stuck_seen 标记成已看，支阀就永远不出现了。
	if terrace_d == null:
		return
	if not bool(Ch02State.get_flag("ch02.valve_seen", false)):
		return
	if bool(Ch02State.get_flag("ch02.valve_shift", false)):
		return
	_stuck_seen = true
	_stuck_started = true
	_move_taotao_to_junction()
	_spawn_stuck_valve()


## 读档还原陶陶站哪儿。
## 只有「玩家已经离开生活区、上到中层」时，才把她放到台地 D —— 那时候她确实
## 已经自己走上去过。章节刚开始（玩家还在营地里）必须让她站在餐车边，
## 否则读档一进关她就人间蒸发，营地像被清空了一半。
func _restore_taotao_position() -> void:
	if _taotao == null or terrace_d == null:
		return
	if not bool(Ch02State.get_flag("met_taotao", false)):
		return
	if not bool(Ch02State.get_flag("ch02.area_transport", false)):
		return
	if Ch02State.has("ch02.boss_down"):
		_pause_taotao_walk()
		_stop_taotao_shake()
		_taotao.global_position = to_global(Vector3(1.1, _living_floor_offset(), 4.6))
		return
	if bool(Ch02State.get_flag("ch02.valve_shift", false)):
		_pause_taotao_walk()
		_taotao.face_target = null
		_taotao.global_position = terrace_d.call("get", "bench_spot")
		_taotao.rotation.y = PI
		_stop_taotao_shake()
		if _taotao_body != null:
			_taotao_body.rotation.x = -0.08
		return
	_move_taotao_to_junction()


func _finish_after_card() -> void:
	# 不在这里换场景：章节的出口是 Boss 场的升降平台，
	# 玩家自己走过去乘它，才是规范里「升降台通往第三章」的流程。
	await get_tree().create_timer(3.6).timeout
	var card := get_node_or_null("EndingCard")
	if card != null:
		card.queue_free()
	_announce("升降台已经解锁。去找停在那里的返程空车。")


## 生活区这台只做「第一次教学」：让玩家在出发前知道料理台长什么样。
func _build_cooking_station() -> void:
	var station := CookingStation.new()
	station.name = "HubCookingStation"
	station.station_name = "火山公共灶台"
	station.use_recipe_book = true
	station.interact_range = 2.8
	station.set_heat(true)
	station.position = _public_kitchen_center() + Vector3(0, 0.6 + _living_floor_offset(), 0)
	station.scale = Vector3.ONE * 1.45
	# 这里原本只有一块空地加两片铜挡板，玩家看不出「灶在哪」。
	# 让它自己砌一座能认出来的灶，并把灶体落回地面（节点原点在操作台高度）。
	station.build_prop = true
	station.prop_offset_y = (_living_floor_offset() - station.position.y) / 1.45
	add_child(station)
	_hub_station = station
	# 灶边只放两只筐：玉米和蛋。第一次在这台灶上开锅，做的就是玉米饼。
	# 巧克力 / 奶油 / 黄油 / 糖是第一章的料，设计文档 §9.5 写明火山层一个都不出现，
	# 所以这里不再铺那四样（它们原本被当成「教学用熟悉的料」，直接造成本章食材串味）。
	var spots := {
		"corn": _public_kitchen_center() + Vector3(-2.35, 1.05 + _living_floor_offset(), -0.25),
		"egg": _public_kitchen_center() + Vector3(2.35, 1.05 + _living_floor_offset(), -0.25),
	}
	for id in spots:
		var ingredient := CaveIngredient.new()
		ingredient.name = "Ingredient_" + String(id)
		ingredient.ingredient_id = id
		ingredient.flag_key = "ch02.ing_hub_" + String(id)
		ingredient.position = spots[id]
		add_child(ingredient)

var _communicator_gift: Node3D

func _show_communicator_gift() -> void:
	if is_instance_valid(_communicator_gift):
		return
	var actor := get_tree().get_first_node_in_group("taotao_npc") as Node3D
	if not is_instance_valid(actor):
		actor = _taotao
	if not is_instance_valid(actor) or not is_instance_valid(player):
		return
	_communicator_gift = preload("res://scenes/chapter2/magic_communicator_prop.tscn").instantiate()
	add_child(_communicator_gift)
	var direction := player.global_position - actor.global_position
	direction.y = 0
	if direction.length_squared() < 0.01:
		direction = Vector3.FORWARD
	_communicator_gift.global_position = actor.global_position + direction.normalized() * 0.82 + Vector3.UP * 1.40
	_communicator_gift.look_at(player.global_position + Vector3.UP * 1.4, Vector3.UP, true)
	_communicator_gift.scale = Vector3.ONE * 0.05
	var tween := create_tween()
	tween.tween_property(_communicator_gift, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _ensure_magic_call() -> void:
	if is_instance_valid(magic_call):
		return
	magic_call = preload("res://scenes/ui/MagicCallUI.tscn").instantiate()
	add_child(magic_call)
	magic_call.call_closed.connect(_on_magic_call_closed)

func open_communicator() -> void:
	if not Ch02State.has("magic_communicator_unlocked") or Ch02State.has("ch02.rift_crossed") or is_story_ui_open() or get_tree().paused:
		return
	_ensure_magic_call()
	var id := ""
	var lines: Array = []
	if Ch02State.has("ch02.farewell_done"):
		lines = [{"who":"陶陶","text":"路上小心。等你回来，再告诉我终宴大厅里的故事。"}]
	elif Ch02State.has("ch02.kitchen_record_read") and Ch02State.magic_call_status("ch02_call_evidence") != "completed":
		id = "ch02_call_evidence"
		lines = TaoTaoCallLines.get_lines(id)
	elif not Ch02State.has("ch02.area_transport") and Ch02State.magic_call_status("ch02_call_transport") != "completed":
		id = "ch02_call_transport"
		lines = TaoTaoCallLines.get_lines(id)
	else:
		var stage := Ch02Objective.stage()
		lines = [{"who":"陶陶","text":String(stage.lines[0]) if not stage.lines.is_empty() else "路上小心。"}]
	if not id.is_empty():
		Ch02State.queue_magic_call(id)
	magic_call.accept(id, lines, player)

func _on_magic_call_closed(id: String, completed: bool) -> void:
	if _scripted_call:
		_scripted_call = false
		_on_dialogue_finished()
	elif completed and not id.is_empty():
		Ch02State.complete_magic_call(id)


func _leave_to_residents() -> void:
	if not is_instance_valid(_taotao) or _taotao_walk_tween != null:
		return
	_stop_taotao_shake()
	_taotao.face_target = null
	var destination := to_global(Vector3(-5.0, _living_floor_offset(), 5.5))
	var offset: Vector3 = destination - _taotao.global_position
	if offset.length() < 0.1:
		return
	_taotao_walk_tween = create_tween()
	var duration := maxf(0.5, offset.length() / TAOTAO_WALK_SPEED)
	_taotao_walk_tween.tween_property(_taotao, "global_position", destination, duration)
	_taotao_walk_tween.parallel().tween_property(_taotao, "rotation:y", atan2(-offset.x, -offset.z), 0.35)
	_taotao_walk_tween.tween_callback(func(): _taotao_walk_tween = null)

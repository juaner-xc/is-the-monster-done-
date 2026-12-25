extends Node3D


const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const ENEMY_SCENE: PackedScene = preload("res://scenes/enemy.tscn")
## 战斗数值总表（玩家输出与敌人血量）
const Balance := preload("res://scripts/combat_balance.gd")
const RecipeSystemScript = preload("res://scripts/recipe_system.gd")
const RecipeArrival = preload("res://scripts/recipe_arrival.gd")
const RecipeBook = preload("res://scripts/recipe_book.gd")
const HudScript = preload("res://scripts/hud.gd")
const ThirdPersonCameraScript = preload("res://scripts/third_person_camera.gd")
const FurnaceAftermath = preload("res://scripts/furnace_aftermath.gd")
const FurnaceEncounter = preload("res://scripts/furnace_encounter.gd")
const SnowMapView = preload("res://scripts/snow_map_view.gd")
const SNOW_WORLD: PackedScene = preload("res://scenes/snow_map.tscn")
const DayNightCycle = preload("res://scripts/day_night_cycle.gd")
const FirefliesScript := preload("res://addons/atmolux_fx/nodes_3d/atmolux_fireflies_3d.gd")
const AtmoluxPaletteScript := preload("res://addons/atmolux_fx/core/atmolux_palette.gd")
## lamp_post.tscn 里 Lantern 节点相对灯柱根节点的局部坐标。
const LANTERN_OFFSET: Vector3 = Vector3(-1.45, 3.95, 0.0)
const LAMP_POST: PackedScene = preload("res://scenes/lamp_post.tscn")
const FERRIS_WHEEL: PackedScene = preload("res://scenes/ferris_wheel.tscn")
const SleighRideScript = preload("res://scripts/sleigh_ride.gd")
const LakeBalloonRideScript = preload("res://scripts/lake_balloon_ride.gd")
const SkateboardRideScript = preload("res://scripts/skateboard_ride.gd")
const WallPortalScript = preload("res://scripts/wall_portal.gd")
const IngredientPickupScript = preload("res://scripts/ingredient_pickup.gd")
const GachaCoinPickupScript = preload("res://scripts/gacha_coin_pickup.gd")
const UiSfx = preload("res://scripts/ui_sfx.gd")
const INGREDIENT_IDS := ["chili", "oil", "fruit", "ice", "mushroom", "cream", "flour", "black_salt", "sweet_potato", "caramel"]
const RUN_DURATION := 120.0
const BOSS_TIME := 60.0
const MAX_WILDERNESS_ENEMIES := 8
const WILDERNESS_SPAWN_INTERVAL := 9.0
const WILDERNESS_SPAWN_SPACING := 18.0
const WILDERNESS_DESPAWN_DISTANCE := 90.0
# Chapter-one density is separate from the timed battle mode.
const SNOW_WILD_CAP := 10
const SNOW_WILD_INTERVAL := 6.5
const SNOW_ROAD_TRIGGER := 25.0
# Encounter anchors follow MAIN_PATH, TOWN_PATH and PASS_PATH, away from NPCs.
# The last two packs are only available once the mountain route opens.
const SNOW_ROAD_PACKS := [
	["road_dining_hall", Vector3(30, 0, -16), ["slime", "swelling_dough"], ["flour", "fruit"], false],
	["road_supply_trail", Vector3(46, 0, -47), ["toast", "swelling_dough"], ["chili", "flour"], false],
	["road_hall_turn", Vector3(78, 0, -96), ["swelling_dough", "toast", "mushroom"], ["flour", "oil", "mushroom"], false],
	["road_town_north", Vector3(62, 0, -12), ["cargo_loader", "slime"], ["oil", "ice"], false],
	["road_town_trail", Vector3(47, 0, 16), ["toast", "swelling_dough"], ["chili", "cream"], false],
	["road_windward", Vector3(-27, 0, -20), ["slime", "mushroom"], ["ice", "mushroom"], false],
	["road_pass_east", Vector3(34, 0, -120), ["cargo_loader", "toast", "swelling_dough"], ["oil", "chili", "flour"], true],
	["road_pass_west", Vector3(-12, 0, -125), ["mushroom", "swelling_dough"], ["mushroom", "cream"], true],
]
const SNOWFIELD_SPAWN_EDGE := 390.0 # 地图雪地从 -400 到 400 米。
const TERRAIN_SIZE := 220.0
const TERRAIN_RESOLUTION := 110

const SnowRoute := preload("res://scripts/snow_town_link.gd")
var snow_town := SnowRoute.new()
var snow_guide := preload("res://scripts/ground_arrows.gd").new()
var kitchen = preload("res://scripts/travel_kitchen.gd").new()
var recipe_arrival_active := false
## 卖火柴小姑娘的「食谱合成料理」入口打开期间，屏蔽食堂页面对 Tab/F1 的抢占
var recipe_compose_active := false
var recipe_cook_ui: CanvasLayer = null
var recipe_book: CanvasLayer
var recipe_book_was_paused := false
var recipe_book_mouse_mode := Input.MOUSE_MODE_CAPTURED
var upgrade_mouse_mode := Input.MOUSE_MODE_CAPTURED
var player: CharacterBody3D
var game_camera: Camera3D
var recipe_system: Node
var hud: CanvasLayer
var spawn_timer: Timer
var boss_spawned := false
var finished := false
var time_left := RUN_DURATION
var run_duration := RUN_DURATION
var boss_time := BOSS_TIME
var current_wave := 1
var elite_cooldown := 45.0
var camera_shake_time := 0.0
var camera_shake_strength := 0.0
var rng := RandomNumberGenerator.new()
var terrain_noise := FastNoiseLite.new()
var terrain_detail_noise := FastNoiseLite.new()
var debug_report_position := false
var debug_pass_access := false
var snow_world_active := false
var snow_hot_spring: Node3D
var last_result_won := false
var returning_to_title := false
var cinematic_entry := false
var startup_core_ready := false
var startup_initializing := true
var shelter_active := false
var shelter_dialogue_active := false
var aftermath_active := false
var aftermath_ui: CanvasLayer
var furnace_encounter: Node3D
var ferris_wheel: Node3D
var _ride_button: Button
var _ride_layer: CanvasLayer
var _riding := false
var map_open := false
var map_mini: Control
var map_large: Control
var holiday_presents: Node3D
var snow_coin_activities: Node3D
var snow_exploration_chests: Node3D
var snow_gift_penguins: Node3D
var sleigh_ride: Node3D
# Fixed story encounters supplement, rather than replace, wilderness spawns.
var _chapter_encounters: Dictionary = {}
var _first_gacha_pickup: Node3D
var day_night: Node3D
var fireflies_all: Array[AtmoluxFireflies3D] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cinematic_entry = CinematicFlow.battle_arrival
	CinematicFlow.battle_arrival = false
	rng.randomize()
	_configure_encounter()
	_configure_terrain_noise()
	_ensure_input_actions()
	await _build_world()
	if cinematic_entry:
		CinematicFlow.snow_loading("正在准备奶蛙的旅程…")
		await get_tree().process_frame
	if RunState.chapter_mode:
		_setup_lamps()
		_setup_day_night()
	_start_run()
	if cinematic_entry:
		await get_tree().process_frame
	player.hot_spring = snow_hot_spring
	furnace_encounter = FurnaceEncounter.new()
	furnace_encounter.name = "SnowPassEncounter"
	furnace_encounter.configure(self)
	add_child(furnace_encounter)
	add_child(snow_town)
	snow_coin_activities = preload("res://scripts/snow_coin_activities.gd").new()
	snow_coin_activities.name = "SnowCoinActivities"
	snow_coin_activities.host = self
	add_child(snow_coin_activities)
	snow_exploration_chests = preload("res://scripts/snow_exploration_chests.gd").new()
	snow_exploration_chests.name = "SnowExplorationChests"
	snow_exploration_chests.host = self
	add_child(snow_exploration_chests)
	snow_gift_penguins = preload("res://scripts/snow_gift_penguins.gd").new()
	snow_gift_penguins.name = "SnowGiftPenguins"
	snow_gift_penguins.host = self
	add_child(snow_gift_penguins)
	var ice_cave_chest := preload("res://scripts/ice_cave_chest.gd").new()
	ice_cave_chest.name = "IceCaveChest"
	ice_cave_chest.host = self
	add_child(ice_cave_chest)
	snow_guide.setup(self)
	add_child(snow_guide)
	_setup_death_checkpoints()
	_apply_debug_arguments()
	while not snow_town.startup_ready:
		await get_tree().process_frame
	if cinematic_entry:
		if not snow_town.startup_error.is_empty():
			CinematicFlow.clear_snow()
			CinematicFlow.stop_wind(0.2)
			push_error(snow_town.startup_error)
			get_tree().change_scene_to_file("res://scenes/route_map.tscn")
			return
	startup_core_ready = true
	if cinematic_entry:
		CinematicFlow.snow_loading("正在布置雪林与道路…")
	var layout := get_node_or_null("TreeRingLayout")
	while is_instance_valid(layout) and not layout.landscape_ready:
		await get_tree().process_frame
	startup_initializing = false
	if cinematic_entry:
		CinematicFlow.snow_loading("即将抵达肯德齐的食堂…")
		_finish_cinematic_entry.call_deferred()
	else:
		# Direct chapter entry must also finish loading before starting the wake conversation.
		var house := get_node_or_null("SnowWorld/House")
		if is_instance_valid(house) and house.opening_active():
			house.opening.start()


func _process(delta: float) -> void:
	if startup_initializing:
		return
	_update_fireflies(delta)
	# 摩天轮乘坐按钮显隐（每帧，不受下方早退影响）
	if _ride_button != null and is_instance_valid(_ride_button):
		if _riding and ferris_wheel != null and is_instance_valid(ferris_wheel):
			_ride_button.visible = true
		elif ferris_wheel != null and is_instance_valid(ferris_wheel) \
				and player != null and is_instance_valid(player) and not finished:
			var d := Vector2(player.global_position.x, player.global_position.z).distance_to(
				Vector2(ferris_wheel.position.x, ferris_wheel.position.z))
			_ride_button.visible = d < 9.0
		else:
			_ride_button.visible = false
		if not _riding:
			_ride_button.text = "按 [Enter] 乘坐摩天轮" if RunState.has_item("ferris_ticket") else "暂未解锁 · 需要摩天轮门票"
		if _riding and (player == null or not is_instance_valid(player)):
			_riding = false
			if ferris_wheel != null and ferris_wheel.is_riding():
				ferris_wheel.stop_ride()
	# 乘坐中：奶蛙朝向跟随鼠标（镜头）方向（与平时移动转向同一套约定）
	if _riding and game_camera != null and player != null and is_instance_valid(player):
		var forward := -game_camera.global_basis.z
		forward.y = 0.0
		var pod := player.get_parent() as Node3D
		if forward.length_squared() > 0.0001 and pod != null:
			# 舱相对世界有恒定偏航，先把镜头朝向变到舱的局部空间再取朝向角
			var local_dir: Vector3 = pod.global_transform.basis.inverse() * forward
			local_dir.y = 0.0
			if local_dir.length_squared() > 0.0001:
				var heading := atan2(-local_dir.x, -local_dir.z)
				player.rotation.y = lerp_angle(player.rotation.y, heading, 1.0 - exp(-14.0 * delta))
	_update_camera(delta)
	_update_spring_rest_dialogue(delta)
	_update_quest_hint()
	if snow_town.in_town or (is_instance_valid(player) and player.has_meta("dounai_flight")):
		return
	if cinematic_entry or get_tree().paused or finished or aftermath_active or shelter_active or player.has_meta("opening_combat"):
		return
	if debug_report_position and (Engine.get_process_frames() < 10 or Engine.get_process_frames() % 30 == 0) and player != null:
		print("DEBUG_PLAYER_POSITION=", player.global_position, " TERRAIN=", _terrain_height(player.global_position.x, player.global_position.z))
	_update_story_encounters()
	# Preparation still advances enemy waves; the pass encounter has no expiry.
	time_left = maxf(0.0, time_left - delta)
	elite_cooldown -= delta
	_update_wave()
	if not is_instance_valid(furnace_encounter) and not boss_spawned and time_left <= boss_time:
		boss_spawned = true
		_spawn_enemy("boss_furnace")
		hud.show_notice("最终出餐：暴食烤炉登场！")
		_on_camera_shake_requested(0.55, 0.75)
	if time_left <= 0.0 and not is_instance_valid(furnace_encounter):
		_finish_run(false)
	if player != null and is_instance_valid(player):
		hud.update_status(player, recipe_system, time_left, current_wave, get_tree().get_nodes_in_group("enemies").size())
		if is_instance_valid(furnace_encounter):
			furnace_encounter.update_hud()


func _input(event: InputEvent) -> void:
	if DeathRespawn.active: return
	if is_instance_valid(player) and player.has_meta("dounai_flight"):
		return
	if shelter_dialogue_active or recipe_compose_active:
		return
	if is_instance_valid(aftermath_ui) and aftermath_ui.is_open():
		return
	if cinematic_entry or recipe_arrival_active:
		return
	if kitchen.page != "" or player.cooking: return

	if event.is_action_pressed("interact") and not event.is_echo() and is_instance_valid(snow_hot_spring) and not player.has_meta("steam_pan_trial"):
		if snow_hot_spring.interact_relic():
			get_viewport().set_input_as_handled()
			return
	# M 键：开/收雪原布局图（关闭在暂停态由地图自身处理）
	if event is InputEventKey and event.pressed and not event.echo:
		if (event.keycode == KEY_M or event.physical_keycode == KEY_M) \
				and not finished and (not get_tree().paused or map_open) and not recipe_book.is_open() and not hud.is_upgrade_open():
			get_viewport().set_input_as_handled()
			_toggle_map()
			return
	# Enter 键：乘坐 / 下梯摩天轮（不用鼠标，仅在靠近、按钮可见时生效）
	if event is InputEventKey and event.pressed and not event.echo:
		if (event.keycode == KEY_ENTER or event.physical_keycode == KEY_ENTER) \
				and not get_tree().paused and _ride_button != null and _ride_button.visible:
			get_viewport().set_input_as_handled()
			_on_ride_pressed()
			return
	# 左键点击：收集玩家附近（约 1.8m 内）的食材
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if finished or get_tree().paused or hud.is_upgrade_open() or recipe_book.is_open():
			return
		_try_click_pickup()


func _open_recipe_book() -> void:
	if is_instance_valid(furnace_encounter) and furnace_encounter.intro_running:
		return
	if recipe_arrival_active or aftermath_active or finished or hud.is_upgrade_open() or recipe_book.is_open():
		return
	recipe_book_was_paused = get_tree().paused
	recipe_book_mouse_mode = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	recipe_book.open_book(recipe_system)


## 第一章雪原布局图：右上常驻小图 + M 展开居中大图（暂停游戏，M/Esc 关闭）
func _build_map_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	map_mini = SnowMapView.new()
	map_mini.game = self
	map_mini.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	map_mini.offset_left = -286.0
	map_mini.offset_right = -26.0
	map_mini.offset_top = 70.0
	map_mini.offset_bottom = 356.0
	refresh_snow_minimap()
	layer.add_child(map_mini)
	map_large = SnowMapView.new()
	map_large.game = self
	map_large.accepts_input = true
	map_large.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	map_large.offset_left = -310.0
	map_large.offset_right = 450.0
	map_large.offset_top = -335.0
	map_large.offset_bottom = 335.0
	map_large.visible = false
	map_large.close_requested.connect(_toggle_map)
	layer.add_child(map_large)
	add_child(layer)


func refresh_snow_minimap() -> void:
	map_mini.visible = RunState.has_item("old_transport_map") and not map_open
	map_mini.hall_search = is_hall_investigation_active()


func open_snow_route_map() -> void:
	if not map_open:
		_toggle_map()

func _toggle_map() -> void:
	if not RunState.has_item("old_transport_map") and not map_open:
		hud.show_notice("先到冰堡找豆奶问路，再按 M 查看地图。")
		return
	map_open = not map_open
	map_large.hall_search = is_hall_investigation_active()
	map_large.visible = map_open
	refresh_snow_minimap()
	get_tree().paused = map_open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if map_open else Input.MOUSE_MODE_CAPTURED


func _close_recipe_book() -> void:
	get_tree().paused = recipe_book_was_paused
	Input.mouse_mode = recipe_book_mouse_mode


func _unhandled_input(event: InputEvent) -> void:
	if DeathRespawn.active: return
	if is_instance_valid(player) and player.has_meta("dounai_flight") and not event.is_action_pressed("pause"):
		return
	if shelter_dialogue_active or recipe_compose_active:
		return
	if is_instance_valid(aftermath_ui) and aftermath_ui.is_open():
		return
	if cinematic_entry or recipe_arrival_active:
		return
	if event.is_action_pressed("show_snow_guide") and snow_guide.reveal():
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("snow_journal") and not event.is_echo() \
			and (RunState.magic_recipe_received or RunState.has_item(RunState.FROST_RECIPE_FRAGMENT)) \
			and not is_snow_objective_obscured() and not recipe_book.is_open():
		snow_town.open_snow_journal()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		if (is_instance_valid(snow_gift_penguins) and snow_gift_penguins.interact()) \
				or snow_exploration_chests.interact() \
				or (is_instance_valid(snow_coin_activities) and snow_coin_activities.interact()) \
				or (is_instance_valid(snow_hot_spring) and snow_hot_spring.interact()) \
				or (is_holiday_interaction_available() and holiday_presents.open_nearest(player.global_position, hud)):
			get_viewport().set_input_as_handled()
			return


func is_holiday_interaction_available() -> bool:
	return is_instance_valid(holiday_presents) and not snow_town.in_town and can_use_snow_side_activity()


func can_use_snow_side_activity() -> bool:
	return is_instance_valid(player) and is_instance_valid(hud) \
		and not get_tree().paused and not finished and not _riding and not cinematic_entry \
		and not recipe_arrival_active and not recipe_compose_active and not shelter_dialogue_active and not map_open \
		and kitchen.page == "" and not player.cooking \
		and not hud.is_upgrade_open() and not recipe_book.is_open() \
		and not (is_instance_valid(aftermath_ui) and aftermath_ui.is_open())


func _set_game_paused(paused: bool) -> void:
	get_tree().paused = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	hud.set_paused_hint(paused)


func _return_to_title() -> void:
	if returning_to_title:
		return
	if RunState.save_progress() != OK:
		hud.pause_description.text = "存档失败，请重试后再离开。"
		return
	returning_to_title = true
	# Leaving an unfinished battle must not reset the permanent adventure save.
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var error := get_tree().change_scene_to_file("res://scenes/front_end.tscn")
	if error != OK:
		returning_to_title = false
		_set_game_paused(true)
		hud.pause_description.text = "主界面打开失败，请重试。\n本场战斗仍保留在暂停状态。"


func _start_run() -> void:
	recipe_system = RecipeSystemScript.new()
	add_child(recipe_system)

	player = PLAYER_SCENE.instantiate()
	player.position = Vector3(0.0, _terrain_height(0.0, 0.0) + 0.35, 0.0)
	add_child(player)
	player.camera = game_camera
	if cinematic_entry:
		player.process_mode = Node.PROCESS_MODE_DISABLED
		game_camera.cinematic_locked = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.level_up_requested.connect(_on_level_up_requested)
	player.died.connect(func() -> void: DeathRespawn.fail(player))
	player.camera_shake_requested.connect(_on_camera_shake_requested)

	add_child(kitchen)
	kitchen.setup(self)
	hud = HudScript.new()
	add_child(hud)
	hud.attach_snow_heat(player.pan_heat)
	hud.upgrade_chosen.connect(_on_upgrade_chosen)
	hud.restart_requested.connect(_restart_run)
	hud.route_map_requested.connect(_return_to_route_map)
	hud.resume_requested.connect(func() -> void: _set_game_paused(false))
	hud.title_requested.connect(_return_to_title)
	hud.recipes_requested.connect(_open_recipe_book)
	var lake := get_tree().get_first_node_in_group("water_zone")
	if snow_world_active and lake != null:
		var direction := Vector3(-0.88, 0.0, -0.47).normalized()
		var shore: float = lake.shore_radius(atan2(direction.z, direction.x))
		var location: Vector3 = lake.center + direction * (shore + 1.9)
		var sample := preload("res://scripts/syrup_sample.gd").new()
		sample.name = "LakesideSyrupJar"
		add_child(sample)
		sample.global_position = Vector3(location.x, _terrain_height(location.x, location.z) + 0.08, location.z)
		sample.setup(player, preload("res://scripts/cooking_syrup.gd").SNOW_CACHE_FLAG,
			"取得机关糖浆。罐底刻着一片雪花，旁边画着两只脚印。",
			hud.show_notice, func() -> bool:
				return not is_snow_objective_obscured() and not player.has_meta("opening_combat"))
	_build_map_ui()
	recipe_book = RecipeBook.new()
	add_child(recipe_book)
	recipe_book.closed.connect(_close_recipe_book)
	hud.update_status(player, recipe_system, time_left, current_wave, 0)
	_spawn_ingredient_pickups()
	var encounter_names := {"battle": "普通战斗", "elite": "精英战斗", "boss": "最终 Boss"}
	if RunState.chapter_mode:
		if not cinematic_entry:
			_show_snow_chapter_title()
	else:
		hud.show_notice("雪原遭遇：%s" % encounter_names.get(RunState.selected_type, "普通战斗"))

	spawn_timer = Timer.new()
	spawn_timer.wait_time = SNOW_WILD_INTERVAL if RunState.chapter_mode else WILDERNESS_SPAWN_INTERVAL
	spawn_timer.autostart = not cinematic_entry
	spawn_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	spawn_timer.timeout.connect(_on_spawn_timer)
	add_child(spawn_timer)
	var opening := RunState.chapter_mode and (not RunState.snow_opening_seen or RunState.needs_snowleaf_tutorial())
	for arg in OS.get_cmdline_user_args():
		if arg in ["--boss-now", "--visit-kendeqi"] or arg.begins_with("--start-wave="):
			opening = false
	if opening:
		spawn_timer.stop()
		$SnowWorld/House.begin_opening(self)
	elif not cinematic_entry:
		_spawn_enemy("slime")
	if not opening and RunState.chapter_mode and RunState.snow_opening_seen and RunState.spring_story_stage == RunState.SpringStory.KENDEQI and not RunState.magic_recipe_received:
		$SnowWorld/House.resume_route_conversation(self)
	if cinematic_entry:
		hud.hide()


func _show_snow_chapter_title() -> void:
	const Banner := preload("res://scripts/location_banner.gd")
	Banner.new().announce(self, Banner.ThemeKind.SNOW, "第一章 · 雪原边境")


func _finish_cinematic_entry() -> void:
	# World, collision and follow camera settle behind the opaque curtain.
	await get_tree().physics_frame
	await get_tree().process_frame
	var house: Node3D = get_node_or_null("SnowWorld/House")
	var waking: bool = is_instance_valid(house) and house.opening_active()
	if CinematicFlow.snow_veil.visible and waking:
		# Establish the actual lodge before moving to the bedroom. Keep the
		# authored roof intact for the outside shot; the player stays on the bed.
		var exterior := house.to_global(Vector3(-10.0, 7.6, 21.0))
		var approach := house.to_global(Vector3(-6.5, 6.6, 17.5))
		var focus := house.to_global(Vector3(0.0, 4.8, 0.0))
		game_camera.global_position = exterior
		game_camera.look_at(focus)
		house.update_cutaway(false)
		print("CH01_INTRO dining house exterior")
		var push := create_tween()
		push.tween_method(func(weight: float) -> void:
			game_camera.global_position = exterior.lerp(approach, weight)
			game_camera.look_at(focus)
		, 0.0, 1.0, 3.0).set_trans(Tween.TRANS_SINE)
		await CinematicFlow.snow_reveal(1.25)
		if push.is_running():
			await push.finished
		await CinematicFlow.snow_cover(0.65)
		# 房间内部首次渲染/编译着色器可能停顿数秒：雪幕全白期间保留一行加载提示，
		# 避免主线程忙碌时窗口看起来像“白屏卡死”。
		CinematicFlow.snow_loading("正在准备画面…")
		await get_tree().process_frame
		house.opening.frame_wake_shot()
		print("CH01_INTRO bedroom")
		await get_tree().process_frame
		CinematicFlow.stop_wind(1.4)
		await CinematicFlow.snow_reveal(1.4)
		await get_tree().create_timer(0.65).timeout
	elif CinematicFlow.snow_veil.visible:
		# Returning players retain their usual spawn instead of replaying the tutorial.
		game_camera.follow(player, 0.0, Vector3.ZERO)
		await CinematicFlow.snow_reveal(1.25)
	elif CinematicFlow.hold.visible:
		await CinematicFlow.dissolve_hold(CinematicFlow.hold_dissolve)
	else:
		await CinematicFlow.reveal(1.35)
	while Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ENTER):
		await get_tree().process_frame
	player.process_mode = Node.PROCESS_MODE_INHERIT
	game_camera.cinematic_locked = false
	hud.show()
	hud.show_notice("雪原边境 · WASD 移动，鼠标转向，左键挥锅")
	cinematic_entry = false
	if RunState.chapter_mode:
		_show_snow_chapter_title()
	if waking:
		house.opening.start()
		print("CH01_INTRO wake dialogue: ", house.dialogue_open)
	else:
		spawn_timer.start()
		_spawn_enemy("slime")
	CinematicFlow.stop_wind(2.5)


## 开局随机撒下 8 种食材（位置每局不同），玩家靠近左键拾取
func _spawn_ingredient_pickups() -> void:
	var spots := _random_ingredient_spots()
	for id in spots:
		var spot: Vector2 = spots[id]
		var pickup: Area3D = IngredientPickupScript.new()
		pickup.ingredient_id = id
		pickup.position = Vector3(spot.x, _terrain_height(spot.x, spot.y) + 0.85, spot.y)
		pickup.collected.connect(_on_pickup_collected)
		add_child(pickup)


## 为每种食材随机挑一个合法落点（避开湖、地标、出生点及彼此）
func _random_ingredient_spots() -> Dictionary:
	var spots := {}
	var used: Array[Vector2] = []
	for id in INGREDIENT_IDS:
		spots[id] = _random_spot(used)
		used.append(spots[id])
	return spots


func _random_spot(used: Array[Vector2]) -> Vector2:
	for _attempt in 40:
		var ang := randf() * TAU
		var rad := randf_range(16.0, 80.0)
		var p := Vector2(cos(ang) * rad, sin(ang) * rad)
		if Vector2(129.5, -49.7).distance_to(p) < 44.0:  # 湖
			continue
		if Vector2(88, -34).distance_to(p) < 16.0:  # 灯塔
			continue
		if Vector2(-55, -50).distance_to(p) < 18.0:  # 冰洞
			continue
		var ok := true
		for u in used:
			if u.distance_to(p) < 12.0:
				ok = false
				break
		if ok:
			return p
	return Vector2(cos(randf() * TAU) * randf_range(16.0, 80.0), sin(randf() * TAU) * randf_range(16.0, 80.0))


func _on_pickup_collected(id: String) -> void:
	UiSfx.play_reward(self, "collected_item")
	RunState.cooking_inventory.add_ingredient(id)
	hud.show_notice("+ " + FoodData.ingredient_name(id))

## 左键点击：收集玩家附近（约 1.8m 内）的食材
func _try_click_pickup() -> void:
	if player == null:
		return
	var best: Node3D = null
	var best_d := INF
	for p in get_tree().get_nodes_in_group("ingredient_pickup"):
		var item := p as IngredientPickup
		if item == null:
			continue
		if not item.is_near(player):
			continue
		var d := item.global_position.distance_to(player.global_position)
		if d < best_d:
			best = item
			best_d = d
	if best != null:
		var iid: String = best.ingredient_id
		best.queue_free()
		_on_pickup_collected(iid)


func _restart_run() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _configure_encounter() -> void:
	match RunState.selected_type:
		"elite":
			run_duration = 88.0
			boss_time = 18.0
		"boss":
			run_duration = 118.0
			boss_time = 30.0
		_:
			run_duration = 120.0
			boss_time = 60.0
	time_left = run_duration


func _return_to_route_map() -> void:
	get_tree().paused = false
	if last_result_won:
		RunState.complete_selected()
		if RunState.chapter_mode and RunState.chapter_id == "snow" and RunState.select_chapter("second"):
			RunState.save_progress()
			CinematicFlow.pending_scene = "res://scenes/chapter2/volcano_cave.tscn"
			get_tree().change_scene_to_file("res://scenes/chapter2_film.tscn")
			return
	else:
		RunState.fail_selected()
	get_tree().change_scene_to_file("res://scenes/route_map.tscn")


func _update_wave() -> void:
	if is_instance_valid(furnace_encounter) and (furnace_encounter.observed or furnace_encounter.started):
		return
	var elapsed := run_duration - time_left
	var wave_length := maxf(14.0, (run_duration - boss_time) / 4.0)
	current_wave = clampi(int(elapsed / wave_length) + 1, 1, 4)


# Deterministic combat on the paths players actually follow.
func _update_story_encounters() -> void:
	if not RunState.chapter_mode or not _can_spawn_wilderness_enemies():
		return
	var p := Vector2(player.global_position.x, player.global_position.z)
	if snow_world_active and RunState.snow_opening_seen:
		for pack in SNOW_ROAD_PACKS:
			if pack[4] and not RunState.snow_route_unlocked:
				continue
			var anchor: Vector3 = pack[1]
			if p.distance_to(Vector2(anchor.x, anchor.z)) < SNOW_ROAD_TRIGGER:
				_start_story_encounter(pack[0], anchor, pack[2], pack[3], "")
	if RunState.has_snow_hall_route_clue() and RunState.has_item("snow_transport_manifest") and not RunState.has_item("_snow_puzzle_supply_done"):
		if p.distance_to(Vector2(SnowRoute.KEY.x, SnowRoute.KEY.z)) < 20.0:
			start_supply_ambush(SnowRoute.KEY + Vector3(3.2, 0, 4.8))
	if RunState.snow_route_unlocked:
		if p.distance_to(Vector2(64, -119)) < 17.0:
			_start_story_encounter("pass", Vector3(64, 0, -119), ["toast", "cargo_loader", "swelling_dough"], ["chili", "oil", "flour"], "旧运输道 · 清除失控货物，收集食材再去山口备餐")
		if RunState.snow_town_lights_stage < 4 and p.distance_to(Vector2(SnowRoute.TOWN_JUNCTION.x, SnowRoute.TOWN_JUNCTION.z)) < 15.0:
			_start_story_encounter("town", Vector3(21, 0, 27), ["cargo_loader", "toast"], ["mushroom", "cream"], "小镇外的旧运输道 · 清除失控的搬运机")

func start_supply_ambush(center: Vector3) -> void:
	if not RunState.has_snow_hall_route_clue() or RunState.has_item("_snow_puzzle_supply_done"):
		return
	_start_story_encounter("key", center + Vector3(4.5, 0, 1.0), ["mushroom"], ["mushroom"], "开箱声引来了喷孢蘑菇！蓄孢时用冰沙弹打断，趁它失衡再近身挥锅。")


func _start_story_encounter(id: String, center: Vector3, kinds: Array, rewards: Array, message: String) -> void:
	if _chapter_encounters.has(id): return
	_chapter_encounters[id] = kinds.size()
	for i in kinds.size():
		var at := center + Vector3((i - (kinds.size() - 1) * 0.5) * 5.0, 0, 4.0 if i % 2 == 0 else -3.0)
		at.y = _terrain_height(at.x, at.z) + 0.2
		var foe := ENEMY_SCENE.instantiate()
		foe.position = at
		add_child(foe)
		var hp := Balance.STORY_KEY_HP if id == "key" else Balance.STORY_HP
		if id == "road_dining_hall" or id == "road_windward":
			hp = Balance.WILD_HP_BASE
		foe.setup(player, hp, 2.5, kinds[i])
		foe.set_home()
		foe.killed.connect(_on_enemy_killed)
		foe.killed.connect(_on_story_enemy_killed.bind(id, String(rewards[i])))
	if not message.is_empty():
		hud.show_notice(message)

func reset_interrupted_story_encounters() -> void:
	for id in _chapter_encounters.keys():
		if int(_chapter_encounters[id]) > 0:
			_chapter_encounters.erase(id)

func snow_curio_allowed(id: String) -> bool:
	if not RunState.chapter_mode or cinematic_entry or finished or aftermath_active or shelter_active:
		return false
	if not is_instance_valid(player) or player.has_meta("opening_combat") or player.has_meta("snow_shelter"):
		return false
	if is_instance_valid(furnace_encounter) and (furnace_encounter.observed or furnace_encounter.started):
		return false
	# All curios can travel throughout the snowfield.
	return true

func chapter_key_guard_active() -> bool:
	return int(_chapter_encounters.get("key", 0)) > 0

func _on_story_enemy_killed(_xp: int, at: Vector3, _boss: bool, id: String, ingredient: String) -> void:
	if aftermath_active or finished: return
	var pickup: Area3D = IngredientPickupScript.new()
	pickup.ingredient_id = ingredient
	pickup.position = Vector3(at.x, _terrain_height(at.x, at.z) + 0.85, at.z)
	pickup.collected.connect(_on_pickup_collected)
	add_child(pickup)
	_chapter_encounters[id] = maxi(0, int(_chapter_encounters.get(id, 1)) - 1)
	if int(_chapter_encounters[id]) == 0:
		match id:
			"key":
				if not RunState.has_item("_snow_puzzle_supply_done"):
					RunState.give_item("_snow_puzzle_supply_done")
					RunState.save_progress()
				hud.show_notice("运输车安全了 · 回货箱取出随车运输记录")
			"pass": hud.show_notice("运输道清理完毕 · 记得拾取食材，可在山口灶台备餐")
			"town": hud.show_notice("小镇外的路畅通了 · 广场与居民都很安全")

func _on_spawn_timer() -> void:
	if startup_initializing or not _can_spawn_wilderness_enemies():
		return
	var active_count := 0
	for enemy in get_tree().get_nodes_in_group("wilderness_enemies"):
		if enemy.global_position.distance_to(player.global_position) > WILDERNESS_DESPAWN_DISTANCE:
			enemy.queue_free()
		elif not enemy.is_queued_for_deletion():
			active_count += 1
	if active_count >= (SNOW_WILD_CAP if RunState.chapter_mode else MAX_WILDERNESS_ENEMIES):
		return
	if current_wave >= 2 and elite_cooldown <= 0.0:
		if _spawn_enemy("elite_cooker"):
			elite_cooldown = 42.0
		return
	var pool: Array[String] = ["slime", "swelling_dough", "swelling_dough"]
	if current_wave >= 2:
		pool.append_array(["cargo_loader", "cargo_loader", "fork_imp"])
	if current_wave >= 3:
		pool.append_array(["toast", "toast", "mushroom", "fork_imp"])
	if current_wave >= 4:
		pool.append_array(["cargo_loader", "swelling_dough", "mushroom"])
	_spawn_enemy(pool[rng.randi_range(0, pool.size() - 1)])


func _can_spawn_wilderness_enemies() -> bool:
	if not is_instance_valid(player) or get_tree().paused or finished or aftermath_active or shelter_active:
		return false
	if cinematic_entry or recipe_arrival_active or shelter_dialogue_active or recipe_compose_active or player.has_meta("opening_combat"):
		return false
	if DeathRespawn.active or _riding or player.has_meta("snow_shelter") or player.has_meta("dounai_flight") or player.has_meta("render_driven_motion") or player.has_meta("steam_pan_trial"):
		return false
	if is_instance_valid(furnace_encounter) and (furnace_encounter.observed or furnace_encounter.started):
		return false
	return not snow_town.is_town_position(player.global_position)


func _wilderness_spawn_position() -> Vector3:
	var at := player.global_position
	var enemies := get_tree().get_nodes_in_group("wilderness_enemies")
	for attempt in 16:
		var direction := Vector2.RIGHT.rotated(rng.randf_range(0.0, TAU))
		var offset := direction * (rng.randf_range(15.0, 26.0) if RunState.chapter_mode else rng.randf_range(24.0, 42.0))
		var candidate := Vector3(at.x + offset.x, 0.0, at.z + offset.y)
		if absf(candidate.x) > SNOWFIELD_SPAWN_EDGE or absf(candidate.z) > SNOWFIELD_SPAWN_EDGE:
			continue
		if snow_town.is_town_position(candidate, 4.0) or candidate.distance_to(SnowRoute.DINING_HALL) < 12.0:
			continue
		if RunState.chapter_mode and snow_world_active and not _snow_wild_spawn_allowed(candidate):
			continue
		candidate.y = _terrain_height(candidate.x, candidate.z) + 0.2
		var spaced := true
		for enemy in enemies:
			if enemy.is_queued_for_deletion():
				continue
			if minf(candidate.distance_to(enemy.home_position), candidate.distance_to(enemy.global_position)) < (12.0 if RunState.chapter_mode else WILDERNESS_SPAWN_SPACING):
				spaced = false
				break
		if spaced:
			return candidate
	return Vector3.INF


# Keep random enemies away from chapter services, lake, checkpoints and authored packs.
func _snow_wild_spawn_allowed(candidate: Vector3) -> bool:
	var p := Vector2(candidate.x, candidate.z)
	var safe_zones := [
		[Vector2(10.65, 0), 26.0], [Vector2(110, -137), 28.0],
		[Vector2(57, -76), 18.0], [Vector2(91, 25), 24.0],
		[Vector2(-55, -20), 23.0], [Vector2(129.5, -49.7), 46.0],
		[Vector2(22, -40), 12.0], [Vector2(21, 32), 12.0],
		[Vector2(-39, -168), 37.0],
	]
	for zone in safe_zones:
		if p.distance_to(zone[0]) < float(zone[1]):
			return false
	for pack in SNOW_ROAD_PACKS:
		var anchor: Vector3 = pack[1]
		if p.distance_to(Vector2(anchor.x, anchor.z)) < 15.0:
			return false
	return true


func _spawn_enemy(kind: String) -> bool:
	if kind == "boss_furnace":
		if get_tree().get_nodes_in_group("enemies").any(func(e): return e.is_boss):
			return false
		_spawn_furnace(FurnaceEncounter.PASS + Vector3.UP * 0.2)
		return true
	if not _can_spawn_wilderness_enemies():
		return false
	var spawn_position := _wilderness_spawn_position()
	if spawn_position == Vector3.INF:
		return false
	var enemy := ENEMY_SCENE.instantiate()
	enemy.position = spawn_position
	enemy.add_to_group("wilderness_enemies")
	add_child(enemy)
	var elapsed_ratio := 1.0 - time_left / run_duration
	var enemy_health := Balance.wilderness_hp(elapsed_ratio)
	var enemy_speed := 2.15 + elapsed_ratio * 0.95
	match kind:
		"fork_imp":
			enemy_health *= 0.82
			enemy_speed *= 1.22
		"toast":
			enemy_health *= 1.08
			enemy_speed *= 0.78
		"mushroom":
			enemy_health *= 1.2
			enemy_speed *= 0.68
		"elite_cooker":
			enemy_health *= Balance.ELITE_HP_MULT
			enemy_speed *= 0.92
	enemy.setup(player, enemy_health, enemy_speed, kind)
	enemy.set_home()
	enemy.killed.connect(_on_enemy_killed)
	return true


func _spawn_furnace(at: Vector3) -> Node:
	var enemy := ENEMY_SCENE.instantiate()
	enemy.position = at
	add_child(enemy)
	enemy.setup(player, Balance.FURNACE_HP, 0.0, "boss_furnace")
	enemy.killed.connect(_on_enemy_killed)
	return enemy


func _spawn_gacha_coin(death_position: Vector3) -> Node3D:
	var pickup := GachaCoinPickupScript.new()
	pickup.name = "GachaCoinPickup"
	var ground_y := _terrain_height(death_position.x, death_position.z) + 0.7
	add_child(pickup)
	pickup.global_position = Vector3(death_position.x, ground_y, death_position.z)
	return pickup


func _on_enemy_killed(experience_value: int, death_position: Vector3, was_boss: bool) -> void:
	if aftermath_active or finished or player == null or not is_instance_valid(player):
		return
	var needs_first_coin := not RunState.has_item(RunState.GACHA_COIN_COLLECTED) and not RunState.has_item(RunState.GACHA_COIN)
	if needs_first_coin and not is_instance_valid(_first_gacha_pickup):
		_first_gacha_pickup = _spawn_gacha_coin(death_position)
	elif randf() < 0.5:
		_spawn_gacha_coin(death_position)
	if was_boss:
		_begin_furnace_aftermath()
		# The furnace can also earn an ingredient choice.
		player.gain_experience(experience_value)
		hud.update_status(player, recipe_system, time_left, current_wave, 0)
		hud.show_aftermath()
	else:
		player.gain_experience(experience_value)
		_spawn_defeat_burst(death_position, Color("ffb34e"))
		_on_camera_shake_requested(0.09, 0.12)


func _begin_furnace_aftermath() -> void:
	aftermath_active = true
	spawn_timer.stop()
	if is_instance_valid(furnace_encounter):
		furnace_encounter._finish_encounter()
	get_tree().paused = false
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
		enemy.queue_free()
	# Remove existing hostile and friendly shots before returning control.
	for child in get_children():
		if child is Area3D and child.collision_layer in [4,8]:
			child.set_physics_process(false)
			child.set_deferred("monitoring", false)
			child.queue_free()
	var remains = get_tree().get_first_node_in_group("furnace_remains")
	if remains == null:
		remains = Node3D.new()
		remains.set_script(load("res://scripts/snow_story_remains.gd"))
		add_child(remains)
		remains.global_position = player.global_position + Vector3(0, 0, -2)
	_on_camera_shake_requested(0.5, 0.45)
	aftermath_ui = FurnaceAftermath.new()
	aftermath_ui.configure(player, remains)
	aftermath_ui.completed.connect(func():
		if RunState.chapter_mode and RunState.chapter_id == "snow":
			last_result_won = true
			_return_to_route_map()
		else:
			_finish_run(true))
	add_child(aftermath_ui)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_level_up_requested() -> void:
	var progress = player.magic_progress
	if progress.pending <= 0 or hud.is_upgrade_open():
		return
	if not get_tree().paused:
		upgrade_mouse_mode = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	map_mini.hide()
	UiSfx.play_level_up(self)
	hud.update_condensation(player.experience, player.experience_needed, player.level)
	hud.show_upgrade(recipe_system.get_upgrade_options(3), player.has_meta("opening_combat"),
			progress.level - progress.pending + 1)


func _on_upgrade_chosen(id: String) -> void:
	if not player.magic_progress.consume_choice():
		return
	RunState.cooking_inventory.add_ingredient(id)
	RunState.save_progress()
	if player.magic_progress.pending > 0:
		_on_level_up_requested()
		return
	refresh_snow_minimap()
	Input.mouse_mode = upgrade_mouse_mode
	get_tree().paused = false

func is_hall_investigation_active() -> bool:
	return false # Old hall comparison is optional; first flight opens the pass.


func is_snow_objective_obscured() -> bool:
	return (
		finished or aftermath_active or cinematic_entry or shelter_dialogue_active or recipe_arrival_active
		or recipe_compose_active or get_tree().paused or _riding or not kitchen.page.is_empty()
		or (is_instance_valid(furnace_encounter) and furnace_encounter.intro_running)
	)


var _spring_rest_delay := 0.0

func _update_spring_rest_dialogue(delta: float) -> void:
	if not RunState.chapter_mode or RunState.spring_story_stage != RunState.SpringStory.REST or not can_use_snow_side_activity() or player.health <= 0.0 or DeathRespawn.active:
		return
	_spring_rest_delay -= delta
	if _spring_rest_delay > 0.0:
		return
	match RunState.spring_rest_line:
		0:
			if RunState.mark_spring_rest_line(1):
				hud.show_notice("呼……总算暖和起来了。", "奶蛙")
				_spring_rest_delay = 2.8
		1:
			if RunState.mark_spring_rest_line(2):
				hud.show_notice("咦？两个雪人中间好像挂着只袜子？", "奶蛙")
				_spring_rest_delay = 2.8
		2:
			RunState.advance_spring_story(RunState.SpringStory.TREE)

func _update_quest_hint() -> void:
	if not RunState.chapter_mode or RunState.chapter_id != "snow":
		return
	if is_snow_objective_obscured():
		hud.show_snow_objective("", "")
		hud.show_snow_action([])
		return

	var opening: Node = get_node("SnowWorld/House").opening
	var mounted_deer: bool = player.get("_curio_mode") == "clockwork_deer"
	var hint: PackedStringArray = opening.action_hint() if opening != null else []
	if mounted_deer:
		hint = ["WASD", "移动   Space 跳跃   X 下鹿"]
	elif is_instance_valid(sleigh_ride) and sleigh_ride.is_mounted():
		hint = ["", "自动飞行 · 到达后自动下车"] if sleigh_ride.is_flying_to_town() else ["WASD", "驾驶雪橇   F 下车"]
	hud.show_snow_action(hint)
	if RunState.snow_opening_seen and RunState.spring_story_stage in [RunState.SpringStory.SPRING, RunState.SpringStory.REST, RunState.SpringStory.TREE]:
		match RunState.spring_story_stage:
			RunState.SpringStory.SPRING:
				hud.show_snow_objective("前往温泉", "去雪原深处的温泉休息一下，恢复生命值。")
				if player.health >= player.max_health and snow_hot_spring.is_in_healing_water(player):
					hud.show_snow_action(["", "目前生命值已满 · 受伤后再来泡温泉"])
			RunState.SpringStory.REST:
				hud.show_snow_objective("前往温泉", "在温泉休息片刻")
			RunState.SpringStory.TREE:
				hud.show_snow_objective("拿雪人之间的袜子", "两个雪人之间挂着一只红绒袜，过去拿下来看看吧。")
		return
	if is_instance_valid(sleigh_ride) and sleigh_ride.is_flying_to_town():
		hud.show_snow_objective("前往圣诞小镇", sleigh_ride.flight_status())
		return
	var castle_master := get_node_or_null("SnowWorld/IceCastleMaster")
	if RunState.ice_castle_keys_returned and not RunState.magic_recipe_received:
		var goal := "跟豆奶进冰堡，问问回家的路"
		if castle_master != null and castle_master.awaiting_portrait_dialogue():
			goal = "和画像旁的豆奶聊聊"
		hud.show_snow_objective("冰堡旧藏", goal)
	elif RunState.has_item("_dounai_cook_pending"):
		if RunState.has_item("_dounai_first_cooked"):
			hud.show_snow_objective("首次料理", "与豆奶交谈，准备前往圣诞小镇")
		else:
			hud.show_snow_objective("首次料理", "前往豆奶门口灶台，按 R 试做冰沙弹")
	elif RunState.windward_stage in [1, 2, 3]:
		match RunState.windward_stage:
			1:
				var goal := "到冰堡门口乘坐豆奶的飞行雪橇" if RunState.needs_dounai_town_shuttle() else ("在雪夜奇物当铺购买特殊燃料（热弹）" if snow_town.is_town_position(player.global_position) else "前往圣诞小镇，在雪夜奇物当铺购买热弹")
				hud.show_snow_objective("圣诞小镇", goal)
			2:
				hud.show_snow_objective("旧飞行设备", "前往迎风试飞高台，爬上绳梯查看旧设备")
			3:
				var trial := get_tree().get_first_node_in_group("steam_pan_trial")
				var goal := "Tab 装填热弹，右键瞄准高台积雪，左键发射"
				if player.has_meta("steam_pan_trial"):
					goal = "按空格上升，试飞离开高台"
				elif trial != null and trial.pressure >= trial.MIN_PRESSURE:
					goal = "蒸汽达到 30% · 靠近旧飞行锅按 F 登锅"
				elif RunState.cooking_inventory.dish_count(FoodData.HEAT_SHOT) <= 0:
					goal = "前往圣诞小镇当铺补充热弹"
				hud.show_snow_objective("逐风计划", goal)
	elif is_hall_investigation_active():
		hud.show_snow_objective("冰堡旧藏", "在礼堂里找能辨认旧运输线的线索")
	elif RunState.snow_route_unlocked:
		_show_snow_route_objective()
	elif RunState.has_snow_hall_route_clue():
		var goal := "去找山口旧运输道（07 线）上的雪埋货车"
		if RunState.has_item("_snow_puzzle_supply_done"):
			goal = "回到货箱，取出随车运输记录"
		elif RunState.has_item("snow_transport_manifest"):
			goal = "用冰沙弹打断蓄孢，趁机近身挥锅"
			if chapter_key_guard_active() and not mounted_deer:
				hud.show_snow_action((["右键 + 左键", "瞄准蓄孢的蘑菇，发射冰沙弹"] if player.staff_ammo == "ice_shot" else ["Tab", "在料理背包装填冰沙弹"]) if player.staff_mode
					else ["滚轮 ↑", "切换法杖，打断蘑菇蓄孢"])
		elif RunState.has_item("snow_old_crate_key"):
			goal = "用旧钥匙打开货箱"
		elif RunState.has_item("_snow_puzzle_cart_seen"):
			goal = "检查歪倒的路标，寻找货箱钥匙"
		hud.show_snow_objective("雪里埋着一辆车", goal)
	else:
		var goal: String = opening.objective_hint() if opening != null else ""
		if not goal.is_empty():
			hud.show_snow_objective(opening.objective_title(), goal)
		elif RunState.snow_opening_seen:
			if RunState.has_item("_dounai_key_search") and not RunState.has_item("ice_castle_keys"):
				hud.show_snow_objective("豆奶的钥匙", "前往翻倒的旧运输车，找回掉在车轮下的钥匙")
			else:
				hud.show_snow_objective("回家的路", "继续找豆奶，向她打听回去的旧运输路线。")
		else:
			hud.show_snow_objective("", "")


func _show_snow_route_objective() -> void:
	if furnace_encounter.started:
		hud.show_snow_objective("山口的炉铃", "击败堵住山口的暴食烤炉")
	elif int(_chapter_encounters.get("pass", 0)) > 0:
		hud.show_snow_objective("山口的炉铃", "清理山口旧运输道上的失控货物")
	else:
		hud.show_snow_objective("山口的炉铃", "飞往山口，击败暴食烤炉（M 查看地图）")


func open_recipe_cook(at_lakeside_stove := false, at_hot_spring := false, dounai_first := false) -> void:
	if recipe_compose_active or (not at_hot_spring and not (RunState.magic_recipe_received or RunState.snow_pass_recipe_taught)):
		return
	recipe_compose_active = true
	recipe_cook_ui = preload("res://scripts/recipe_cook_ui.gd").new()
	recipe_cook_ui.choose_dish_directly = at_lakeside_stove
	recipe_cook_ui.shared_heat = player.pan_heat
	recipe_cook_ui.at_hot_spring = at_hot_spring
	recipe_cook_ui.dounai_first_cook = dounai_first
	add_child(recipe_cook_ui)
	recipe_cook_ui.closed.connect(func():
		recipe_compose_active = false
		recipe_cook_ui = null
		if dounai_first:
			var master := get_node_or_null("SnowWorld/IceCastleMaster")
			if is_instance_valid(master):
				master.first_cooking_finished.call_deferred())
	recipe_cook_ui.open()


func _show_recipe_arrival(discovered: Array[String]) -> void:
	recipe_arrival_active = true
	get_tree().paused = true
	var previous_mouse := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.hide()
	var arrival := RecipeArrival.new()
	arrival.recipe_ids = discovered
	add_child(arrival)
	await arrival.completed
	RunState.recipe_arrival_seen = true
	RunState.save_progress()
	arrival.queue_free()
	# Release the continue key before player movement and attacks resume.
	while Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ENTER) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		await get_tree().process_frame
	hud.show()
	recipe_arrival_active = false
	Input.mouse_mode = previous_mouse
	get_tree().paused = false
	hud.show_notice("料理已激活 · 按 Tab 查阅配方与使用方式")


func _finish_run(won: bool) -> void:
	if aftermath_active and not won:
		return
	if finished:
		return
	finished = true
	last_result_won = won
	if not won:
		# 死亡/失败后才解锁复活点墙面的传送阵，避免影响开局剧情。
		RunState.wall_portal_unlocked = true
		RunState.save_progress()
	get_tree().paused = true
	hud.show_end_screen(won)


func _on_camera_shake_requested(strength: float, duration: float) -> void:
	camera_shake_strength = maxf(camera_shake_strength, strength)
	camera_shake_time = maxf(camera_shake_time, duration)


func _update_camera(delta: float) -> void:
	if cinematic_entry or game_camera == null or player == null or not is_instance_valid(player):
		return
	var shake := Vector3.ZERO
	if camera_shake_time > 0.0:
		camera_shake_time -= delta
		shake = ThirdPersonCameraScript.sample_shake(rng, camera_shake_strength)
		camera_shake_strength = move_toward(camera_shake_strength, 0.0, delta * 1.8)
	game_camera.follow(player, delta, shake)


func _spawn_defeat_burst(position: Vector3, color: Color) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = position + Vector3.UP * 0.65
	for index in 7:
		var piece := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.12
		mesh.height = 0.24
		piece.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.emission_enabled = true
		material.emission = color * 0.35
		piece.material_override = material
		root.add_child(piece)
		var direction := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.35, 1.2), rng.randf_range(-1.0, 1.0)).normalized()
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(piece, "position", direction * rng.randf_range(0.8, 1.8), 0.42)
		tween.tween_property(piece, "scale", Vector3.ZERO, 0.42)
	var cleanup := get_tree().create_timer(0.48)
	cleanup.timeout.connect(root.queue_free)


func _place_lake_balloon(parent: Node3D) -> void:
	# 乘坐脚本内部加载 GLB，并负责缩放、中空吊篮碰撞、座位和 F 交互。
	var ride := LakeBalloonRideScript.new()
	ride.name = "LakeHotAirBalloon"
	parent.add_child(ride)
	ride.global_position = Vector3(150.0, 0.0, -8.0)
	ride.rotation.y = -0.55


func _build_world() -> void:
	var snow_world := SNOW_WORLD.instantiate()
	snow_world.name = "SnowWorld"
	add_child(snow_world)
	snow_world_active = true
	snow_hot_spring = snow_world.get_node("SnowHotSpring")
	snow_hot_spring.host = self
	holiday_presents = snow_world.get_node("KendeqiChristmasTree/HolidayPresents")
	holiday_presents.host = self
	if cinematic_entry:
		await get_tree().process_frame
	# 冰堡门口雪橇：模型车头在局部 +Z，旋转 180° 后朝向城堡大门（世界 -Z）。
	sleigh_ride = SleighRideScript.new()
	sleigh_ride.name = "IceCastleSleighRide"
	sleigh_ride.position = Vector3(110.0, 0.0, -128.8)
	sleigh_ride.rotation.y = PI
	# 降落在镇口前的空地，不把长雪橇停在狭窄巷道里面。
	sleigh_ride.town_landing = SnowRoute.TOWN_ENTRANCE + Vector3(0, 0, -5)
	snow_world.add_child(sleigh_ride)
	if cinematic_entry:
		await get_tree().process_frame
	# 初始木屋门口的滑板
	var skateboard := SkateboardRideScript.new()
	skateboard.name = "StarterCabinSkateboard"
	skateboard.position = Vector3(16.5, 0.0, 14.2)
	skateboard.rotation.y = -0.25
	snow_world.add_child(skateboard)
	# 复活点木屋外墙的传送阵：开局就挂到朝出生点的西侧墙，正面朝西。
	var wall_portal := WallPortalScript.new()
	wall_portal.name = "StarterCabinWallPortal"
	snow_world.add_child(wall_portal)
	var house := snow_world.get_node_or_null("House") as Node3D
	if house != null:
		wall_portal.global_position = house.to_global(Vector3(-6.48, 0.28, 0.0))
		wall_portal.global_rotation.y = house.global_rotation.y - PI * 0.5
	else:
		wall_portal.global_position = Vector3(1.45, 1.03, 0.0)
		wall_portal.rotation.y = -PI * 0.5
	if cinematic_entry:
		await get_tree().process_frame
	_place_lake_balloon(snow_world)
	var lake := snow_world.get_node_or_null("WaterZone")
	if lake != null:
		var goddess := preload("res://scripts/lucky_milkfish.gd").new()
		goddess.name = "LuckyMilkfish"
		snow_world.add_child(goddess)
		goddess.setup(self,lake)
		var lakeside_stove := preload("res://scripts/lakeside_stove.gd").new()
		lakeside_stove.name = "LakesideStove"
		snow_world.add_child(lakeside_stove)
		lakeside_stove.setup(self, lake, goddess.global_position)
	if cinematic_entry:
		await get_tree().process_frame
	var embedded_camera := snow_world.get_node_or_null("Camera3D") as Camera3D
	if embedded_camera != null:
		embedded_camera.current = false
		embedded_camera.queue_free()
	var boundary := snow_world.get_node_or_null("BoundaryWall")
	if boundary != null:
		boundary.queue_free()

	game_camera = ThirdPersonCameraScript.new()
	game_camera.name = "ThirdPersonCamera"
	game_camera.position = Vector3(0.0, 2.5, 5.4)
	game_camera.current = true
	game_camera.fov = 65.0
	game_camera.far = 420.0
	add_child(game_camera)
	game_camera.look_at(Vector3(0.0, 1.15, 0.0), Vector3.UP)
	if cinematic_entry:
		await get_tree().process_frame
	_build_ferris_wheel()
	return

	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("4f9bd8")
	sky_material.sky_horizon_color = Color("c9e9f2")
	sky_material.ground_bottom_color = Color("436b55")
	sky_material.ground_horizon_color = Color("b9d6ba")
	sky_material.sun_angle_max = 16.0
	sky_material.sun_curve = 0.08
	sky.sky_material = sky_material
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("fff3d8")
	environment.ambient_light_energy = 0.78
	environment.ambient_light_sky_contribution = 0.58
	environment.fog_enabled = false
	environment.fog_light_color = Color("c7e3e5")
	environment.fog_light_energy = 0.65
	environment.fog_density = 0.0018
	environment.fog_height = 2.0
	environment.fog_height_density = 0.0
	environment_node.environment = environment
	add_child(environment_node)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	light.light_color = Color("fff4d1")
	light.light_energy = 1.15
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 120.0
	add_child(light)

	game_camera = ThirdPersonCameraScript.new()
	game_camera.name = "ThirdPersonCamera"
	game_camera.position = Vector3(0.0, 2.5, 5.4)
	game_camera.current = true
	game_camera.fov = 65.0
	game_camera.far = 360.0
	add_child(game_camera)
	game_camera.look_at(Vector3(0.0, 1.15, 0.0), Vector3.UP)

	_build_terrain()
	_build_water()
	_scatter_forest()
	_scatter_rocks()
	_build_camp_landmark()
	_build_ruin_landmark()


## 第一章：在雪地放 5 盏路灯（照搬 (1)(2) 的坐标，约 60s 后随昼夜控制器点亮）
func _setup_lamps() -> void:
	var snow_world := get_node_or_null("SnowWorld")
	if snow_world == null:
		return
	var placements := [
		{"pos": Vector3(6, 0, 8), "rot": 0.0},
		{"pos": Vector3(-10, 0, -7), "rot": 1.5708},
		{"pos": Vector3(29, 0, -13), "rot": 0.0},
		{"pos": Vector3(16, 0, -43), "rot": 3.1416},
		{"pos": Vector3(65, 0, -46), "rot": -1.5708},
	]
	for p in placements:
		var lamp := LAMP_POST.instantiate() as Node3D
		if lamp == null:
			continue
		lamp.add_to_group("snow_street_lamp")
		lamp.position = p.pos
		lamp.rotation.y = p.rot
		snow_world.add_child(lamp)


## 第一章：挂载循环昼夜控制器（白天/变黑/变白各 2 分钟，夜晚下雨，雨最大时落雷）
func _setup_day_night() -> void:
	day_night = DayNightCycle.new()
	day_night.name = "DayNight"
	day_night.snow_world = get_node_or_null("SnowWorld")
	add_child(day_night)
	_spawn_fireflies()


## 第一章：每盏路灯的灯笼旁挂一簇萤火虫，入夜随雨量淡入，白天消失。
func _spawn_fireflies() -> void:
	var palette := AtmoluxPaletteScript.new() as AtmoluxPalette
	palette.light = Color(1.0, 0.92, 0.45)
	palette.glow = Color(1.0, 0.96, 0.62)
	palette.mote = Color(1.0, 1.0, 0.78)
	palette.haze = Color(0.35, 0.45, 0.30, 0.30)
	palette.particle = Color(1.0, 0.95, 0.35)
	palette.shade = Color(0.08, 0.14, 0.08)
	palette.brightness = 2.0

	for lamp in get_tree().get_nodes_in_group("snow_street_lamp"):
		if not (lamp is Node3D):
			continue
		var ff := FirefliesScript.new() as AtmoluxFireflies3D
		ff.name = "NightFireflies_%s" % lamp.name
		# 作为灯柱子节点，局部坐标即灯笼位置，灯的朝向自动生效。
		ff.position = LANTERN_OFFSET
		ff.box = Vector3(2.2, 2.0, 2.2)
		ff.quality = 3
		ff.count = 80
		ff.blink_period = 2.2
		ff.duty = 0.55
		ff.glow_size = 0.32
		ff.brightness = 2.8
		ff.speed = 0.5
		ff.wander = 0.20
		ff.palette = palette
		ff.use_floor_y = true
		ff.floor_y = 0.0
		ff.floor_soft = 0.7
		ff.amount = 0.0
		lamp.add_child(ff)
		fireflies_all.append(ff)


func _update_fireflies(delta: float) -> void:
	if is_instance_valid(player) and player.has_meta("dounai_flight"):
		return
	if fireflies_all.is_empty() or day_night == null:
		return
	var rain = day_night.get("_rain")
	if rain == null:
		return
	var darkness := clampf(float(rain.amount), 0.0, 1.0)
	var target := clampf((darkness - 0.2) / 0.8, 0.0, 1.0)
	for ff in fireflies_all:
		if is_instance_valid(ff):
			ff.amount = lerpf(float(ff.amount), target, clampf(delta * 0.8, 0.0, 1.0))


func _configure_terrain_noise() -> void:
	terrain_noise.seed = 91827
	terrain_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	terrain_noise.frequency = 0.012
	terrain_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	terrain_noise.fractal_octaves = 5
	terrain_noise.fractal_gain = 0.48
	terrain_noise.fractal_lacunarity = 2.05
	terrain_detail_noise.seed = 4103
	terrain_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	terrain_detail_noise.frequency = 0.055
	terrain_detail_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	terrain_detail_noise.fractal_octaves = 3


func _terrain_height(x: float, z: float) -> float:
	if snow_world_active:
		return 0.0
	var broad := terrain_noise.get_noise_2d(x, z) * 10.5
	var detail := terrain_detail_noise.get_noise_2d(x, z) * 1.65
	var center_blend := smoothstep(7.0, 24.0, Vector2(x, z).length())
	var height := (broad + detail) * center_blend
	var lake_distance := Vector2(x - 42.0, z + 30.0).length()
	var lake_bowl := 1.0 - smoothstep(12.0, 28.0, lake_distance)
	height -= lake_bowl * 8.5
	return height


## 雪原地标：雪花摩天轮（装饰，无碰撞），轮面朝向出生点，方便一眼看到
func _build_ferris_wheel() -> void:
	var base := Vector2(SnowRoute.WHEEL.x, SnowRoute.WHEEL.z)
	var wheel := FERRIS_WHEEL.instantiate() as Node3D
	if wheel == null:
		return
	wheel.name = "FerrisWheel"
	var clear := float(wheel.get("radius")) + float(wheel.get("ground_clearance"))
	wheel.position = Vector3(base.x, _terrain_height(base.x, base.y) + clear, base.y)
	wheel.rotation.y = atan2(-base.x, -base.y)
	add_child(wheel)
	ferris_wheel = wheel
	_build_ride_ui()


## 摩天轮乘坐按钮：靠近轮子底座(9m 内)才出现；乘坐中常驻显示
func _build_ride_ui() -> void:
	_ride_layer = CanvasLayer.new()
	_ride_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_ride_button = Button.new()
	_ride_button.text = "按 [Enter] 乘坐摩天轮"
	_ride_button.custom_minimum_size = Vector2(240, 56)
	_ride_button.add_theme_font_size_override("font_size", 22)
	_ride_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_ride_button.offset_left = -120.0
	_ride_button.offset_right = 120.0
	_ride_button.offset_top = -84.0
	_ride_button.offset_bottom = -28.0
	_ride_button.visible = false
	_ride_button.pressed.connect(_on_ride_pressed)
	_ride_layer.add_child(_ride_button)
	add_child(_ride_layer)


func _on_ride_pressed() -> void:
	if ferris_wheel == null or player == null or not is_instance_valid(player):
		return
	if ferris_wheel.is_riding():
		ferris_wheel.stop_ride()
		var bx := ferris_wheel.position.x
		var bz := ferris_wheel.position.z
		var by := _terrain_height(bx, bz) + 0.35
		player.global_position = Vector3(bx, by, bz + 6.0)
		player.reset_physics_interpolation()   # 落回轮下地面
		_riding = false
		_ride_button.text = "按 [Enter] 乘坐摩天轮"
	else:
		if not RunState.has_item("ferris_ticket"):
			hud.show_notice("摩天轮暂未解锁：和耄耋玩雪球滚桶、三只桶全打响能拿门票", "摩天轮")
			return
		ferris_wheel.ride(player)
		_riding = true
		_ride_button.text = "按 [Enter] 下梯 · 结束乘坐"


func _build_terrain() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := TERRAIN_SIZE * 0.5
	var step := TERRAIN_SIZE / float(TERRAIN_RESOLUTION)
	for z_index in TERRAIN_RESOLUTION:
		for x_index in TERRAIN_RESOLUTION:
			var x0 := -half + float(x_index) * step
			var z0 := -half + float(z_index) * step
			var x1 := x0 + step
			var z1 := z0 + step
			var p00 := Vector3(x0, _terrain_height(x0, z0), z0)
			var p10 := Vector3(x1, _terrain_height(x1, z0), z0)
			var p01 := Vector3(x0, _terrain_height(x0, z1), z1)
			var p11 := Vector3(x1, _terrain_height(x1, z1), z1)
			_add_terrain_triangle(surface, p00, p11, p10, half)
			_add_terrain_triangle(surface, p00, p01, p11, half)
	surface.generate_normals()
	var terrain_mesh := surface.commit()
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "OpenWorldTerrain"
	mesh_instance.mesh = terrain_mesh
	mesh_instance.material_override = _create_terrain_material()
	add_child(mesh_instance)
	var terrain_body := StaticBody3D.new()
	terrain_body.name = "TerrainCollision"
	terrain_body.collision_layer = 1
	terrain_body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var height_shape := HeightMapShape3D.new()
	var collision_resolution := int(TERRAIN_SIZE)
	height_shape.map_width = collision_resolution + 1
	height_shape.map_depth = collision_resolution + 1
	var height_data := PackedFloat32Array()
	for z_index in collision_resolution + 1:
		for x_index in collision_resolution + 1:
			var sample_x := -half + float(x_index)
			var sample_z := -half + float(z_index)
			height_data.append(_terrain_height(sample_x, sample_z))
	height_shape.map_data = height_data
	collision.shape = height_shape
	terrain_body.add_child(collision)
	add_child(terrain_body)


func _add_terrain_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, half: float) -> void:
	for vertex in [a, b, c]:
		surface.set_uv(Vector2((vertex.x + half) / TERRAIN_SIZE, (vertex.z + half) / TERRAIN_SIZE) * 24.0)
		surface.add_vertex(vertex)


func _create_terrain_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_back;

varying vec3 world_position;

float pattern(vec2 p) {
	return fract(sin(dot(floor(p), vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float large_noise = pattern(world_position.xz * 0.18);
	float fine_noise = pattern(world_position.xz * 0.72);
	vec3 grass_dark = vec3(0.18, 0.38, 0.12);
	vec3 grass_light = vec3(0.38, 0.62, 0.20);
	vec3 dirt = vec3(0.38, 0.25, 0.13);
	vec3 stone = vec3(0.38, 0.40, 0.39);
	vec3 color = mix(grass_dark, grass_light, 0.28 + large_noise * 0.48);
	float rocky = smoothstep(5.5, 11.5, world_position.y + fine_noise * 4.0);
	color = mix(color, stone, rocky * 0.72);
	float path_distance = abs(world_position.x - sin(world_position.z * 0.04) * 7.0);
	float path = 1.0 - smoothstep(1.6, 4.0, path_distance);
	color = mix(color, dirt, path * 0.76);
	ALBEDO = color;
	ROUGHNESS = 0.94;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


func _build_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "Lake"
	var plane := PlaneMesh.new()
	plane.size = Vector2(47.0, 39.0)
	water.mesh = plane
	water.position = Vector3(42.0, -2.25, -30.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.16, 0.54, 0.72, 0.78)
	material.metallic = 0.18
	material.roughness = 0.14
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.material_override = material
	add_child(water)


func _scatter_forest() -> void:
	var positions: Array[Vector3] = []
	for index in 150:
		var x := rng.randf_range(-102.0, 102.0)
		var z := rng.randf_range(-102.0, 102.0)
		if Vector2(x, z).length() < 22.0:
			continue
		if Vector2(x - 42.0, z + 30.0).length() < 29.0:
			continue
		if absf(x - sin(z * 0.04) * 7.0) < 5.0:
			continue
		positions.append(Vector3(x, _terrain_height(x, z), z))
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.34
	trunk_mesh.bottom_radius = 0.46
	trunk_mesh.height = 4.2
	trunk_mesh.radial_segments = 7
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.8
	crown_mesh.height = 3.9
	crown_mesh.radial_segments = 10
	crown_mesh.rings = 6
	_create_multimesh("TreeTrunks", trunk_mesh, positions, Vector3(1.0, 1.0, 1.0), Vector3(0.0, 2.1, 0.0), Color("6a4023"))
	_create_multimesh("TreeCrowns", crown_mesh, positions, Vector3(1.0, 1.0, 1.0), Vector3(0.0, 5.0, 0.0), Color("2f6e2f"))


func _scatter_rocks() -> void:
	var positions: Array[Vector3] = []
	for index in 80:
		var x := rng.randf_range(-105.0, 105.0)
		var z := rng.randf_range(-105.0, 105.0)
		if Vector2(x, z).length() < 14.0:
			continue
		positions.append(Vector3(x, _terrain_height(x, z), z))
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.72
	rock_mesh.height = 1.25
	rock_mesh.radial_segments = 8
	rock_mesh.rings = 5
	_create_multimesh("Rocks", rock_mesh, positions, Vector3(1.2, 0.72, 0.95), Vector3(0.0, 0.5, 0.0), Color("747b76"))


func _create_multimesh(node_name: String, mesh: Mesh, positions: Array[Vector3], base_scale: Vector3, offset: Vector3, color: Color) -> void:
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = positions.size()
	for index in positions.size():
		var random_scale := rng.randf_range(0.72, 1.32)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(base_scale * random_scale)
		multimesh.set_instance_transform(index, Transform3D(basis, positions[index] + offset * random_scale))
	instance.multimesh = multimesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	instance.material_override = material
	add_child(instance)


func _build_camp_landmark() -> void:
	var camp := Node3D.new()
	camp.name = "CookingCamp"
	camp.position = Vector3(0.0, _terrain_height(0.0, 0.0), 0.0)
	add_child(camp)
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = Color("5b5148")
	for index in 10:
		var stone := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.32
		mesh.height = 0.5
		stone.mesh = mesh
		var angle := TAU * float(index) / 10.0
		stone.position = Vector3(cos(angle) * 1.25, 0.22, sin(angle) * 1.25)
		stone.material_override = ring_material
		camp.add_child(stone)
	var flame := MeshInstance3D.new()
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.55
	flame_mesh.height = 1.35
	flame.mesh = flame_mesh
	flame.position.y = 0.75
	var flame_material := StandardMaterial3D.new()
	flame_material.albedo_color = Color("ff8b25")
	flame_material.emission_enabled = true
	flame_material.emission = Color("ff5a18") * 1.8
	flame.material_override = flame_material
	camp.add_child(flame)
	var light := OmniLight3D.new()
	light.position.y = 1.4
	light.light_color = Color("ff9d4a")
	light.light_energy = 3.2
	light.omni_range = 9.0
	camp.add_child(light)


func _build_ruin_landmark() -> void:
	var base_position := Vector3(-48.0, _terrain_height(-48.0, -52.0), -52.0)
	var stone_material := StandardMaterial3D.new()
	stone_material.albedo_color = Color("8d8271")
	stone_material.roughness = 0.92
	_create_landmark_block(base_position + Vector3(-3.2, 3.0, 0.0), Vector3(2.2, 6.0, 2.2), stone_material)
	_create_landmark_block(base_position + Vector3(3.2, 3.0, 0.0), Vector3(2.2, 6.0, 2.2), stone_material)
	_create_landmark_block(base_position + Vector3(0.0, 6.5, 0.0), Vector3(8.5, 1.5, 2.2), stone_material)
	_create_landmark_block(base_position + Vector3(7.0, 1.4, 5.0), Vector3(3.0, 2.8, 5.0), stone_material)


func _create_landmark_block(position: Vector3, size: Vector3, material: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = position
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	add_child(body)


func _ensure_input_actions() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("dodge", KEY_SHIFT)
	_add_key_action("jump", KEY_SPACE)
	_add_key_action("interact", KEY_F)
	_add_key_action("show_snow_guide", KEY_G)
	_add_key_action("snow_journal", KEY_J)
	_add_key_action("side_skill_1", KEY_Q)
	_add_key_action("side_skill_2", KEY_E)
	_add_key_action("pause", KEY_ESCAPE)
	_add_mouse_action("basic_attack", MOUSE_BUTTON_LEFT)
	_add_mouse_action("main_skill", MOUSE_BUTTON_RIGHT)


func _apply_debug_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--start-wave="):
			var wave := clampi(int(argument.get_slice("=", 1)), 1, 4)
			time_left = run_duration - float(wave - 1) * maxf(14.0, (run_duration - boss_time) / 4.0) - 1.0
			_update_wave()
		elif argument == "--boss-now":
			debug_pass_access = true
			# Preview enters at observation distance; it still shows the work loop.
			player.position = FurnaceEncounter.PASS + Vector3(0, 0.35, 22)
			game_camera.yaw = 0.0
			game_camera.initialized = false
		elif argument == "--visit-kendeqi":
			player.global_position = $SnowWorld/House.to_global(Vector3(0.0, 0.15, 6.05))
			game_camera.yaw = 0.0
			game_camera.initialized = false
		elif argument == "--report-position":
			debug_report_position = true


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

func _setup_death_checkpoints() -> void:
	DeathRespawn.bind(self, player, Vector3(0, _terrain_height(0, 0) + 0.35, 0), "雪原食堂入口")
	DeathRespawn.add_checkpoint("雪原食堂入口", Vector3(0, 0.3, 0), 9.0)
	var stove := get_node_or_null("SnowWorld/LakesideStove") as Node3D
	if stove != null:
		DeathRespawn.add_checkpoint("湖边灶台", stove.global_position, 7.0)
	DeathRespawn.add_checkpoint("雪原礼堂／冰堡入口", Vector3(110, 0.5, -124), 10.0)
	DeathRespawn.add_checkpoint("迎风试飞高台", Vector3(-55, 13.2, -20), 5.0)

func prepare_checkpoint_respawn() -> void:
	if is_instance_valid(sleigh_ride):
		sleigh_ride.cancel_for_respawn()
	if _riding and is_instance_valid(ferris_wheel):
		ferris_wheel.stop_ride()
		_riding = false
	if is_instance_valid(furnace_encounter):
		furnace_encounter.reset_after_player_death()
	RunState.wall_portal_unlocked = true

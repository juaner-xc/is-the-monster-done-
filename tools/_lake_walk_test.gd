extends SceneTree
## 临时验证：薄冰奔跑破冰、普通冰面奔跑只裂不破、木桥安全、走进泉眼落水、冰洞再冻结。

func _initialize() -> void:
	call_deferred("start")


var _game
var _zone
var _player


func step(frames: int) -> void:
	for i in frames:
		await physics_frame


func report(tag: String) -> void:
	var ice = _zone.lake_ice
	var active_cracks := 0
	for c in ice.cracks:
		if c.w > 0.0:
			active_cracks += 1
	var open_holes := 0
	for i in range(1, ice.holes.size()):
		if ice.holes[i].w > 0.0:
			open_holes += 1
	print("%s pos=%s lake_state=%d cracks=%d holes=%d wet=%.1f" % [tag, str(_player.global_position.snapped(Vector3.ONE * 0.01)), _player._lake_state, active_cracks, open_holes, _player._lake_wet_time])


func start() -> void:
	var state = root.get_node("RunState")
	state.progress_path = "user://lake_walk_test.cfg"
	state.reset_run()
	state.select_chapter("snow")
	state.snow_opening_seen = true
	state.snowleaf_rack_claimed = true
	state.chapter_mode = true
	state.chapter_id = "snow"
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	_game = game
	for i in 10:
		await process_frame
	game.spawn_timer.stop()
	_zone = game.get_node("SnowWorld/WaterZone")
	_player = game.player

	# A. 薄冰区奔跑（从南向北穿过薄冰区 2 中心 (143.5, -41.7)）
	_player.global_position = Vector3(143.5, 0.05, -33.0)
	game.game_camera.yaw = 0.0
	game.game_camera.initialized = false
	await step(4)
	report("A_START")
	Input.action_press("move_forward")
	var frames := 0
	while frames < 180 and _player._lake_state == 0:
		await physics_frame
		frames += 1
	Input.action_release("move_forward")
	report("A_RUN_THIN frames=%d" % frames)
	await step(50)
	report("A_SWIMMING")
	# 跳上岸
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	await step(50)
	report("A_AFTER_CLIMB")

	# B. 普通冰面奔跑（湖心向北）
	_player.global_position = Vector3(129.5, 0.05, -42.0)
	_player._lake_state = 0
	_player.collision_mask = 3
	game.game_camera.initialized = false
	await step(4)
	Input.action_press("move_forward")
	var broke := false
	for i in 150:
		await physics_frame
		if _player._lake_state != 0:
			broke = true
			break
	Input.action_release("move_forward")
	report("B_RUN_NORMAL broke=%s" % str(broke))
	await step(30)

	# C. 木桥：站在桥面/桥上行走不产生裂纹
	var bridge_x := 135.0
	_player.global_position = Vector3(bridge_x, 2.0, -40.0)
	_player.velocity = Vector3.ZERO
	game.game_camera.initialized = false
	await step(20)
	var on_bridge: bool = _zone.is_on_bridge(_player.global_position)
	var before_cracks := 0
	for c in _zone.lake_ice.cracks:
		if c.w > 0.0:
			before_cracks += 1
	Input.action_press("move_forward")
	await step(90)
	Input.action_release("move_forward")
	var after_cracks := 0
	for c in _zone.lake_ice.cracks:
		if c.w > 0.0:
			after_cracks += 1
	report("C_BRIDGE on_bridge=%s cracks %d -> %d" % [str(on_bridge), before_cracks, after_cracks])

	# D. 走进西岸泉眼（奶鱼水面）→ 落水
	var fish_dir := Vector2(-1.0, 0.22).normalized()
	var shore: float = _zone.shore_radius(atan2(fish_dir.y, fish_dir.x))
	var cove_world := Vector2(_zone.center.x, _zone.center.z) + fish_dir * (shore - 2.9)
	# 从泉眼靠湖心一侧往岸边方向走
	var start_pos := cove_world + fish_dir * -3.6
	_player.global_position = Vector3(start_pos.x, 0.05, start_pos.y)
	_player.velocity = Vector3.ZERO
	_player._lake_state = 0
	_player.collision_mask = 3
	game.game_camera.yaw = atan2(-fish_dir.x, -fish_dir.y)
	game.game_camera.initialized = false
	await step(6)
	print("D_COVE start=", _player.global_position, " solid=", _zone.ice_is_solid(_player.global_position), " cove=", cove_world)
	Input.action_press("move_forward")
	var f := 0
	while f < 150 and _player._lake_state == 0:
		await physics_frame
		f += 1
	Input.action_release("move_forward")
	report("D_COVE_WALK frames=%d" % f)

	# E. 冰洞再冻结（把第一个破洞的年龄直接推到寿命末尾）
	_player._cancel_lake_state()
	_player.global_position = Vector3(129.5, 0.05, -49.7)
	var ice = _zone.lake_ice
	var slot := -1
	for i in range(1, ice.holes.size()):
		if ice.holes[i].w > 0.5:
			slot = i
			break
	if slot > 0:
		print("E_HOLE before ", ice.holes[slot])
		ice.hole_age[slot] = ice.HOLE_LIFE + 0.2
		await step(10)
		print("E_HOLE thawing ", ice.holes[slot])
		await step(170)
		print("E_HOLE after ", ice.holes[slot], " solid_at_hole=", _zone.ice_is_solid(Vector3(_zone.center.x + ice.holes[slot].x, 0.05, _zone.center.z + ice.holes[slot].y)))
	quit()

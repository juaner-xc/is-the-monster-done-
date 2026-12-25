extends CharacterBody3D
## 豆奶的飞行雪橇：无需缰绳即可驾驶，完成豆奶料理任务后可飞往圣诞小镇。

const MODEL_PATH := "res://assets/models/santa_sleigh.glb"
const INTERACT_RANGE := 5.0
const MAX_SPEED := 8.0
const REVERSE_SPEED := 4.0
const ACCELERATION := 11.0
const TURN_SPEED := 1.45
const FLIGHT_DURATION := 15.0
const FLIGHT_HEIGHT := 38.0
var town_landing := Vector3(-2.0, 0.0, 68.0)
var _shuttle_complete := false
var _flying := false
var _flight_time := 0.0
var _flight_origin := Vector3.ZERO
var _flight_yaw := 0.0
var _flight_particles: CPUParticles3D
var _ride_layer := 1
var _ride_mask := 3
var _ride_interpolation: Node.PhysicsInterpolationMode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
var _camera_distance := 5.4
var _camera_pitch := -0.22

var _model: Node3D
var _seat: Marker3D
var _prompt: Label3D
var _player: CharacterBody3D
var _player_parent: Node
var _player_transform: Transform3D
var _player_layer := 1
var _player_mask := 3
var _player_interpolation: Node.PhysicsInterpolationMode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
var _near := false
var _mounted := false
var _speed := 0.0


func _ready() -> void:
	add_to_group("sleigh_ride")
	# The scripted flight must update before the game follows its rider each render frame.
	process_priority = -10
	_build_model()
	_build_collision()
	_build_prompt()
	_build_area()
	_build_flight_trail()


func _build_model() -> void:
	var res := load(MODEL_PATH)
	if not (res is PackedScene):
		return
	_model = (res as PackedScene).instantiate() as Node3D
	if _model == null:
		return
	_model.name = "SleighModel"
	add_child(_model)

	# GLB 导入后 Blender +Y 会变成 Godot -Z；坐垫顶面约 y=1.57。
	# 奶龙 BenchRest 坐姿的髋部约在角色原点上方 0.53m，所以原点要落到 y≈1.04 才不会悬空。
	_seat = Marker3D.new()
	_seat.name = "RiderSeat"
	_seat.position = Vector3(0.0, 1.10, -4.70)
	_model.add_child(_seat)


func _build_collision() -> void:
	collision_layer = 1
	collision_mask = 3
	var cs := CollisionShape3D.new()
	cs.name = "SleighCollision"
	var box := BoxShape3D.new()
	box.size = Vector3(2.8, 2.8, 9.0)
	cs.shape = box
	cs.position = Vector3(0.0, 1.4, -1.6)
	add_child(cs)


func _build_prompt() -> void:
	_prompt = Label3D.new()
	_prompt.name = "SleighPrompt"
	_prompt.text = "按 F 乘坐雪橇"
	_prompt.font_size = 38
	_prompt.pixel_size = 0.009
	_prompt.position = Vector3(0.0, 2.75, 0.0)
	_prompt.modulate = Color(1.0, 0.92, 0.72)
	_prompt.visible = false
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.outline_size = 8
	add_child(_prompt)


func _build_area() -> void:
	var area := Area3D.new()
	area.name = "SleighInteractArea"
	area.position.y = 1.2
	var cs := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = INTERACT_RANGE
	cs.shape = shape
	area.add_child(cs)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	add_child(area)


func _on_body_entered(body: Node3D) -> void:
	if body != null and body.is_in_group("Player"):
		_near = true


func _on_body_exited(body: Node3D) -> void:
	if body != null and body.is_in_group("Player"):
		_near = false


func can_offer_shuttle() -> bool:
	return RunState.magic_recipe_received and not RunState.has_item("_dounai_cook_pending") and not _shuttle_complete and not RunState.has_reached_dounai_town()


func is_flying_to_town() -> bool:
	return _flying


func is_mounted() -> bool:
	return _mounted


func flight_status() -> String:
	if _flight_time < 2.4:
		return "雪橇正在升空"
	if _flight_time > FLIGHT_DURATION - 2.8:
		return "即将降落在圣诞小镇入口"
	return "乘坐豆奶的雪橇 · 正在飞越雪原"


func _build_flight_trail() -> void:
	_flight_particles = CPUParticles3D.new()
	_flight_particles.name = "DounaiSnowMagicTrail"
	_flight_particles.position = Vector3(0, 0.45, -5.0)
	_flight_particles.emitting = false
	_flight_particles.amount = 28
	_flight_particles.lifetime = 0.85
	_flight_particles.local_coords = false
	_flight_particles.direction = Vector3(0, -0.4, -1)
	_flight_particles.spread = 30.0
	_flight_particles.gravity = Vector3(0, -1.4, 0)
	_flight_particles.initial_velocity_min = 2.0
	_flight_particles.initial_velocity_max = 4.0
	_flight_particles.scale_amount_min = 0.35
	_flight_particles.scale_amount_max = 1.0
	var spark := SphereMesh.new()
	spark.radius = 0.09
	spark.height = 0.18
	spark.radial_segments = 6
	spark.rings = 3
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("fff5cf")
	glow.emission_enabled = true
	glow.emission = Color("ffe5a1")
	spark.material = glow
	_flight_particles.mesh = spark
	add_child(_flight_particles)


func _process(delta: float) -> void:
	if _flying and not get_tree().paused:
		_advance_flight(delta)
	if _prompt == null:
		return
	var p := get_tree().get_first_node_in_group("Player") as Node3D
	_near = is_instance_valid(p) and p.global_position.distance_to(global_position) <= INTERACT_RANGE
	_prompt.visible = not Engine.is_editor_hint() and not get_tree().paused and not _flying and (_mounted or _near)
	if _mounted:
		_prompt.text = "按 F 下车"
	elif can_offer_shuttle():
		_prompt.text = "F · 乘坐豆奶的飞行雪橇（前往圣诞小镇）"
	else:
		_prompt.text = "按 F 乘坐雪橇"


func _input(event: InputEvent) -> void:
	# 空中不允许触发沿途 NPC 或下车；暂停不受影响。
	if _flying and not get_tree().paused and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if Engine.is_editor_hint() or get_tree().paused:
		return
	if not event.is_action_pressed("interact"):
		return
	if _mounted:
		get_viewport().set_input_as_handled()
		if not _flying:
			_dismount()
		return
	if _near:
		get_viewport().set_input_as_handled()
		_mount()


func _physics_process(delta: float) -> void:
	if not _mounted or _flying or get_tree().paused:
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var throttle := -input.y
	var steer := input.x
	var max_speed := MAX_SPEED if throttle >= 0.0 else REVERSE_SPEED
	var target_speed := throttle * max_speed
	_speed = move_toward(_speed, target_speed, ACCELERATION * delta)
	if absf(_speed) > 0.01:
		var steer_scale := clampf(absf(_speed) / MAX_SPEED, 0.35, 1.0)
		# 雪橇初始 yaw=PI，正向旋转在世界里表现为右转，所以这里取反。
		rotation.y -= steer * TURN_SPEED * steer_scale * delta * signf(_speed)
	var forward := global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	velocity = forward * _speed
	velocity.y = 0.0
	move_and_slide()
	position.y = 0.0


func _get_game() -> Node:
	return get_tree().current_scene


func _mount() -> void:
	if _mounted or _seat == null:
		return
	var shuttle := can_offer_shuttle()
	var game := _get_game()
	if game == null:
		return
	var p := game.get("player") as CharacterBody3D
	if p == null or not is_instance_valid(p) or not p.is_physics_processing():
		return
	if not game.can_use_snow_side_activity() or DeathRespawn.active or p.health <= 0.0 or p.climbing or p.cooking or p.dodge_time > 0.0 or p.in_water or not p.get("_curio_mode").is_empty():
		return
	_player = p
	p.velocity = Vector3.ZERO
	_player_parent = p.get_parent()
	_player_transform = p.transform
	_player_layer = p.collision_layer
	_player_mask = p.collision_mask
	_player_interpolation = p.physics_interpolation_mode

	p.reparent(_seat, true)
	p.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	p.set_physics_process(false)
	p.collision_layer = 0
	p.collision_mask = 0
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	p.reset_physics_interpolation()
	# 用奶龙已有的骨骼坐姿，不要再站着。
	var motion = p.get("hero_motion")
	if motion != null and motion.has_method("perform"):
		motion.perform(&"BenchRest")
	_mounted = true
	_speed = 0.0
	if shuttle:
		_begin_flight()
	else:
		_show_notice("已坐上雪橇：WASD/方向键前进转向，按 F 下车")


func _begin_flight() -> void:
	_flying = true
	_flight_time = 0.0
	_flight_origin = global_position
	_flight_yaw = global_rotation.y
	_ride_layer = collision_layer
	_ride_mask = collision_mask
	_ride_interpolation = physics_interpolation_mode
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_player.set_meta("render_driven_motion", true)
	reset_physics_interpolation()
	# 固定演出航线：升空、巡航、降落，不让车轮卡在树冠或地面碰撞体上。
	collision_layer = 0
	collision_mask = 0
	_player.set_meta("dounai_flight", true)
	_flight_particles.emitting = true
	var camera = _get_game().get("game_camera")
	if is_instance_valid(camera):
		_camera_distance = camera.distance
		_camera_pitch = camera.pitch
		camera.set_meta("dounai_flight", true)
	_show_notice("豆奶的魔法雪橇出发啦！目的地：圣诞小镇")


func _advance_flight(delta: float) -> void:
	_flight_time = minf(_flight_time + delta, FLIGHT_DURATION)
	var lift := 2.4
	var descent := 2.8
	var cruise_end := FLIGHT_DURATION - descent
	var progress := smoothstep(0.0, FLIGHT_DURATION, _flight_time)
	var altitude: float
	if _flight_time < lift:
		var t := smoothstep(0.0, lift, _flight_time)
		altitude = FLIGHT_HEIGHT * t
	elif _flight_time < cruise_end:
		var t := smoothstep(lift, cruise_end, _flight_time)
		altitude = FLIGHT_HEIGHT + sin(t * TAU * 2.0) * 0.55
	else:
		var t := smoothstep(cruise_end, FLIGHT_DURATION, _flight_time)
		altitude = FLIGHT_HEIGHT * (1.0 - t)
	var direction := town_landing - _flight_origin
	var heading := atan2(direction.x, direction.z)
	global_rotation.y = lerp_angle(_flight_yaw, heading, smoothstep(0.0, lift, _flight_time))
	global_position = _flight_origin.lerp(town_landing, progress) + Vector3.UP * altitude
	# 稍稍拉远并从侧后方跟拍，让整辆雪橇与雪原都进入镜头。
	var camera = _get_game().get("game_camera")
	if is_instance_valid(camera):
		var framing := 1.0 - exp(-3.0 * delta)
		camera.yaw = lerp_angle(camera.yaw, heading + PI + 0.48, framing)
		camera.distance = lerpf(camera.distance, 10.5, framing)
		camera.pitch = lerpf(camera.pitch, -0.38, framing)
	if _flight_time >= FLIGHT_DURATION:
		_finish_flight()


func _finish_flight() -> void:
	_flying = false
	_shuttle_complete = true
	RunState.mark_dounai_town_arrived(true)
	_flight_particles.emitting = false
	global_position = town_landing
	collision_layer = _ride_layer
	collision_mask = _ride_mask
	physics_interpolation_mode = _ride_interpolation
	reset_physics_interpolation()
	_dismount(false)
	_show_notice("抵达圣诞小镇！去商铺看看吧。")


func cancel_for_respawn() -> void:
	if not _mounted:
		return
	if _flying:
		_flying = false
		_flight_particles.emitting = false
		global_position = _flight_origin
		global_rotation.y = _flight_yaw
		collision_layer = _ride_layer
		collision_mask = _ride_mask
		physics_interpolation_mode = _ride_interpolation
		reset_physics_interpolation()
	_dismount(false)


func _dismount(notify := true) -> void:
	if not _mounted or _player == null or not is_instance_valid(_player):
		_mounted = false
		return
	var p := _player
	var parent := _player_parent
	if parent == null or not is_instance_valid(parent):
		parent = _get_game()
	if parent == null:
		return
	p.reparent(parent, true)
	p.collision_layer = _player_layer
	p.collision_mask = _player_mask
	p.physics_interpolation_mode = _player_interpolation
	if p.has_meta("render_driven_motion"): p.remove_meta("render_driven_motion")
	if p.has_meta("dounai_flight"):
		p.remove_meta("dounai_flight")
		var camera = _get_game().get("game_camera")
		if is_instance_valid(camera):
			camera.distance = _camera_distance
			camera.pitch = _camera_pitch
			camera.remove_meta("dounai_flight")
			camera.initialized = false
	p.velocity = Vector3.ZERO
	p.global_position = global_position + global_transform.basis.x * 2.4 + Vector3.UP * 0.35
	p.rotation.y = global_rotation.y
	p.reset_physics_interpolation()
	p.set_physics_process(true)
	var motion = p.get("hero_motion")
	if motion != null and motion.has_method("end_dodge"):
		motion.end_dodge()
	_mounted = false
	_speed = 0.0
	_near = false
	if notify:
		_show_notice("已下车")


func _show_notice(text: String) -> void:
	var game := _get_game()
	if game == null:
		return
	var hud := game.get("hud") as Object
	if hud != null and hud.has_method("show_notice"):
		hud.show_notice(text, "豆奶的雪橇")

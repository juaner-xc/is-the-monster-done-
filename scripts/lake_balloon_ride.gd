extends CharacterBody3D
## 冰湖边的热气球：靠近按 F 坐进开口吊篮，缓慢升空；再按 F 降落并下车。
## 吊篮底板和四壁有碰撞，顶面留空。

const MODEL_PATH := "res://assets/models/hot_air_balloon.glb"
const INTERACT_RANGE := 6.0
const TARGET_HEIGHT := 6.5
const MAX_RISE := 14.0
const RISE_SPEED := 1.1
const LAND_SPEED := 2.2
const MOVE_SPEED := 5.0
const TURN_SPEED := 4.0
const BODY_RADIUS := 2.25
const BASKET_TOP_LOCAL := -0.88
const BASKET_FLOOR_LOCAL := -2.38
const BASKET_HALF_LOCAL := 0.82
const WALL_THICK_LOCAL := 0.10

var _model: Node3D
var _model_factor := 1.0
var _seat: Marker3D
var _prompt: Label3D
var _floor_top := 0.0
var _player: CharacterBody3D
var _player_parent: Node
var _player_layer := 1
var _player_mask := 3
var _player_interpolation: Node.PhysicsInterpolationMode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
var _near := false
var _mounted := false
var _landing := false
var _ground_y := 0.0


func _ready() -> void:
	add_to_group("lake_balloon_ride")
	_build_model()
	_build_collision()
	_build_prompt()
	_build_area()


func _combined_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var has_box := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mesh_instance := node as MeshInstance3D
			if mesh_instance.mesh != null:
				var box := mesh_instance.global_transform * mesh_instance.mesh.get_aabb()
				if has_box:
					result = result.merge(box)
				else:
					result = box
					has_box = true
		for child in node.get_children():
			stack.append(child)
	return result


func _build_model() -> void:
	var res := load(MODEL_PATH)
	if not (res is PackedScene):
		return
	_model = (res as PackedScene).instantiate() as Node3D
	if _model == null:
		return
	_model.name = "HotAirBalloonModel"
	add_child(_model)
	var box := _combined_aabb(_model)
	if box.size.y > 0.001:
		_model_factor = TARGET_HEIGHT / box.size.y
		_model.scale = Vector3.ONE * _model_factor
		_model.position.y = -box.position.y * _model_factor
	_floor_top = _model.position.y + BASKET_FLOOR_LOCAL * _model_factor

	_seat = Marker3D.new()
	_seat.name = "RiderSeat"
	_seat.position = Vector3(0.0, _floor_top + 0.02, 0.0)
	add_child(_seat)


func _build_collision() -> void:
	# 整只气球（气囊+吊篮）作为移动碰撞体，只检测世界障碍层 1。
	collision_layer = 0
	collision_mask = 1
	var balloon_shape := CollisionShape3D.new()
	balloon_shape.name = "BalloonBodyShape"
	var box := BoxShape3D.new()
	box.size = Vector3(BODY_RADIUS * 2.0, TARGET_HEIGHT, BODY_RADIUS * 2.0)
	balloon_shape.shape = box
	balloon_shape.position.y = TARGET_HEIGHT * 0.5
	add_child(balloon_shape)

	# 吊篮碰撞单独放第 2 层，玩家能站进去，但不会被气球自身的移动碰撞检测挡住。
	var body := StaticBody3D.new()
	body.name = "BasketCollision"
	body.collision_layer = 2
	body.collision_mask = 0
	add_child(body)

	var outer_half := BASKET_HALF_LOCAL * _model_factor
	var wall_t := WALL_THICK_LOCAL * _model_factor
	var wall_h := (BASKET_TOP_LOCAL - BASKET_FLOOR_LOCAL) * _model_factor
	var wall_y := _floor_top + wall_h * 0.5

	var floor := CollisionShape3D.new()
	floor.name = "BasketFloorShape"
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(outer_half * 2.0, 0.14 * _model_factor, outer_half * 2.0)
	floor.shape = floor_shape
	floor.position = Vector3(0.0, _floor_top - 0.07 * _model_factor, 0.0)
	body.add_child(floor)

	for sx in [-1, 1]:
		var wall_x := CollisionShape3D.new()
		wall_x.name = "BasketWallX%s" % sx
		var shape_x := BoxShape3D.new()
		shape_x.size = Vector3(wall_t, wall_h, outer_half * 2.0)
		wall_x.shape = shape_x
		wall_x.position = Vector3(sx * (outer_half - wall_t * 0.5), wall_y, 0.0)
		body.add_child(wall_x)

		var wall_z := CollisionShape3D.new()
		wall_z.name = "BasketWallZ%s" % sx
		var shape_z := BoxShape3D.new()
		shape_z.size = Vector3(outer_half * 2.0, wall_h, wall_t)
		wall_z.shape = shape_z
		wall_z.position = Vector3(0.0, wall_y, sx * (outer_half - wall_t * 0.5))
		body.add_child(wall_z)


func _build_prompt() -> void:
	_prompt = Label3D.new()
	_prompt.name = "BalloonPrompt"
	_prompt.text = "按 F 乘坐热气球"
	_prompt.font_size = 34
	_prompt.pixel_size = 0.009
	_prompt.position = Vector3(0.0, TARGET_HEIGHT + 0.6, 0.0)
	_prompt.modulate = Color(1.0, 0.92, 0.72)
	_prompt.visible = false
	add_child(_prompt)


func _build_area() -> void:
	var area := Area3D.new()
	area.name = "BalloonInteractArea"
	area.position.y = 1.0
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
	if body != null and body.is_in_group("Player") and not _mounted:
		_near = false


func _process(_delta: float) -> void:
	if _prompt == null:
		return
	_prompt.visible = not Engine.is_editor_hint() and not get_tree().paused and (_mounted or _near)
	if _landing:
		_prompt.text = "正在降落…"
	elif _mounted:
		_prompt.text = "按 F 降落"
	elif not RunState.has_item("fuel"):
		_prompt.text = "暂未解锁 · 需要燃油"
	else:
		_prompt.text = "按 F 乘坐热气球"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if Engine.is_editor_hint() or get_tree().paused:
		return
	if not event.is_action_pressed("interact"):
		return
	if _mounted and not _landing:
		get_viewport().set_input_as_handled()
		_landing = true
		_show_notice("热气球正在降落")
	elif _near and not _mounted:
		get_viewport().set_input_as_handled()
		_mount()


func _physics_process(delta: float) -> void:
	if not _mounted:
		velocity = Vector3.ZERO
		return
	if _landing:
		velocity = Vector3.DOWN * LAND_SPEED
		move_and_slide()
		if global_position.y <= _ground_y + 0.001:
			global_position.y = _ground_y
			velocity = Vector3.ZERO
			_finish_landing()
		return

	velocity = Vector3.ZERO
	if global_position.y < _ground_y + MAX_RISE:
		velocity.y = RISE_SPEED
	# 方向键 / WASD 按镜头方向水平操控气球。
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input.length_squared() > 0.001:
		var forward := Vector3.FORWARD
		var right := Vector3.RIGHT
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			forward = -cam.global_transform.basis.z
			forward.y = 0.0
			forward = forward.normalized()
			right = cam.global_transform.basis.x
			right.y = 0.0
			right = right.normalized()
		var direction := (right * input.x + forward * (-input.y)).normalized()
		velocity.x = direction.x * MOVE_SPEED
		velocity.z = direction.z * MOVE_SPEED
		var target_yaw := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-TURN_SPEED * delta))
	move_and_slide()
	global_position.x = clampf(global_position.x, -380.0, 380.0)
	global_position.z = clampf(global_position.z, -380.0, 380.0)


func _get_game() -> Node:
	return get_tree().current_scene


## 相机看到玩家身上的 snow_shelter 标记会调用这个接口；气球不做室内相机约束。
func constrain_ground_camera(point: Vector3, _focus: Vector3) -> Vector3:
	return point


func _mount() -> void:
	if _mounted or _seat == null:
		return
	if not RunState.has_item("fuel"):
		_show_notice("暂未解锁：需要热气球燃油（扭蛋有概率摇到）")
		return
	var game := _get_game()
	if game == null:
		return
	var p := game.get("player") as CharacterBody3D
	if p == null or not is_instance_valid(p):
		return
	_player = p
	_player_parent = p.get_parent()
	_player_layer = p.collision_layer
	_player_mask = p.collision_mask
	_player_interpolation = p.physics_interpolation_mode
	_ground_y = global_position.y

	p.reparent(_seat, true)
	p.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	p.set_physics_process(false)
	p.collision_layer = 0
	p.collision_mask = 0
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.reset_physics_interpolation()
	p.set_meta("render_driven_motion", true)
	p.set_meta("snow_shelter", self)
	_mounted = true
	_landing = false
	_show_notice("已坐上热气球：方向键 / WASD 控制方向，按 F 降落")


func _finish_landing() -> void:
	if not _mounted or _player == null or not is_instance_valid(_player):
		_mounted = false
		_landing = false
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
	p.remove_meta("render_driven_motion")
	p.remove_meta("snow_shelter")

	var game := _get_game()
	var exit := global_position + global_transform.basis.x * 2.0 + Vector3.UP * 0.35
	if game != null and game.has_method("_terrain_height"):
		exit.y = float(game.call("_terrain_height", exit.x, exit.z)) + 0.35
	p.global_position = exit
	p.rotation.y = global_rotation.y
	p.reset_physics_interpolation()
	p.set_physics_process(true)
	var motion = p.get("hero_motion")
	if motion != null and motion.has_method("end_dodge"):
		motion.end_dodge()

	_mounted = false
	_landing = false
	_near = true
	_show_notice("已降落，可以下去了")


func _show_notice(text: String) -> void:
	var game := _get_game()
	if game == null:
		return
	var hud := game.get("hud") as Object
	if hud != null and hud.has_method("show_notice"):
		hud.show_notice(text, "热气球")

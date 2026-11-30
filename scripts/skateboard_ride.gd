extends CharacterBody3D
## 初始木屋旁的滑板：靠近按 F 站上去，WASD/方向键滑行，再按 F 下来。

const MODEL_PATH := "res://assets/models/skateboard.glb"
const INTERACT_RANGE := 3.2
## GLB 轮子落地后，板面中心在 y=0.355；按板面中心站，不要按翘起的板头算。
const DECK_TOP_Y := 0.36
const MAX_SPEED := 7.0
const ACCELERATION := 9.0
const TURN_SPEED := 6.0

var _model: Node3D
var _seat: Marker3D
var _prompt: Label3D
var _player: CharacterBody3D
var _player_parent: Node
var _player_layer := 1
var _player_mask := 3
var _player_interpolation: Node.PhysicsInterpolationMode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
var _near := false
var _mounted := false


func _ready() -> void:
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
	_model.name = "SkateboardModel"
	add_child(_model)
	var box := _combined_aabb(_model)
	_model.position.y = -box.position.y

	_seat = Marker3D.new()
	_seat.name = "RiderSeat"
	_seat.position = Vector3(0.0, DECK_TOP_Y, 0.0)
	add_child(_seat)


func _build_collision() -> void:
	# 滑板本体是移动碰撞体，只检测世界障碍层 1，不阻挡相机射线。
	collision_layer = 2
	collision_mask = 1
	var cs := CollisionShape3D.new()
	cs.name = "SkateboardCollision"
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.3, DECK_TOP_Y, 0.8)
	cs.shape = shape
	cs.position.y = DECK_TOP_Y * 0.5
	add_child(cs)


func _build_prompt() -> void:
	_prompt = Label3D.new()
	_prompt.name = "SkateboardPrompt"
	_prompt.text = "按 F 站上滑板"
	_prompt.font_size = 38
	_prompt.pixel_size = 0.010
	_prompt.position = Vector3(0.0, 1.45, 0.0)
	_prompt.modulate = Color(1.0, 0.92, 0.72)
	_prompt.visible = false
	add_child(_prompt)


func _build_area() -> void:
	var area := Area3D.new()
	area.name = "SkateboardInteractArea"
	area.position.y = 0.8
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
	# 站上去后不再在滑板上显示常驻文字，操作方式改用一次性提示。
	_prompt.visible = not Engine.is_editor_hint() and not get_tree().paused and _near and not _mounted
	_prompt.text = "按 F 站上滑板" if RunState.has_item("protective_gear") else "暂未解锁 · 需要滑雪护具"


func _physics_process(delta: float) -> void:
	if not _mounted:
		velocity = Vector3.ZERO
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var target := Vector3.ZERO
	if input.length_squared() > 0.001:
		var cam := get_viewport().get_camera_3d()
		var forward := Vector3.FORWARD
		var right := Vector3.RIGHT
		if cam != null:
			forward = -cam.global_transform.basis.z
			forward.y = 0.0
			forward = forward.normalized()
			right = cam.global_transform.basis.x
			right.y = 0.0
			right = right.normalized()
		var direction := (right * input.x + forward * (-input.y)).normalized()
		target = direction * MAX_SPEED
		# 玩家上板时朝滑板的局部 -X；让这个方向对齐实际滑行方向。
		rotation.y = lerp_angle(rotation.y, atan2(direction.z, -direction.x), 1.0 - exp(-TURN_SPEED * delta))
	velocity.x = move_toward(velocity.x, target.x, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCELERATION * delta)
	velocity.y = 0.0
	move_and_slide()
	position.y = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if Engine.is_editor_hint() or get_tree().paused:
		return
	if not event.is_action_pressed("interact"):
		return
	if _mounted:
		get_viewport().set_input_as_handled()
		_dismount()
	elif _near:
		get_viewport().set_input_as_handled()
		_mount()


func _get_game() -> Node:
	return get_tree().current_scene


func _mount() -> void:
	if _mounted or _seat == null:
		return
	if not RunState.has_item("protective_gear"):
		_show_notice("暂未解锁：滑雪护具（扭蛋机有概率摇到）")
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

	p.reparent(_seat, true)
	p.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	p.set_physics_process(false)
	p.collision_layer = 0
	p.collision_mask = 0
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.reset_physics_interpolation()
	p.set_meta("render_driven_motion", true)
	_mounted = true
	velocity = Vector3.ZERO
	_prompt.visible = false
	_show_notice("已站上滑板：WASD/方向键滑行，按 F 下来")


func _dismount() -> void:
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
	p.remove_meta("render_driven_motion")
	p.global_position = global_position + global_transform.basis.z * 1.1 + Vector3.UP * 0.08
	p.reset_physics_interpolation()
	p.set_physics_process(true)
	velocity = Vector3.ZERO
	_mounted = false
	_near = false
	_show_notice("已从滑板下来")


func _show_notice(text: String) -> void:
	var game := _get_game()
	if game == null:
		return
	var hud := game.get("hud") as Object
	if hud != null and hud.has_method("show_notice"):
		hud.show_notice(text, "滑板")

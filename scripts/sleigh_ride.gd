extends CharacterBody3D
## 冰堡门口的圣诞雪橇：靠近按 F 乘坐，WASD/方向键驾驶，再按 F 下车。

const MODEL_PATH := "res://assets/models/santa_sleigh.glb"
const INTERACT_RANGE := 5.0
const MAX_SPEED := 8.0
const REVERSE_SPEED := 4.0
const ACCELERATION := 11.0
const TURN_SPEED := 1.45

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
	_build_model()
	_build_collision()
	_build_prompt()
	_build_area()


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


func _process(_delta: float) -> void:
	if _prompt == null:
		return
	_prompt.visible = not Engine.is_editor_hint() and not get_tree().paused and (_mounted or _near)
	if _mounted:
		_prompt.text = "按 F 下车"
	elif not RunState.has_item("reins"):
		_prompt.text = "暂未解锁 · 需要缰绳"
	else:
		_prompt.text = "按 F 乘坐雪橇"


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
		return
	if _near:
		get_viewport().set_input_as_handled()
		_mount()


func _physics_process(delta: float) -> void:
	if not _mounted:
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
	if not RunState.has_item("reins"):
		_show_notice("暂未解锁：需要驯鹿缰绳（扭蛋有概率摇到）")
		return
	var game := _get_game()
	if game == null:
		return
	var p := game.get("player") as CharacterBody3D
	if p == null or not is_instance_valid(p):
		return
	_player = p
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
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.reset_physics_interpolation()
	p.set_meta("render_driven_motion", true)
	# 用奶龙已有的骨骼坐姿，不要再站着。
	var motion = p.get("hero_motion")
	if motion != null and motion.has_method("perform"):
		motion.perform(&"BenchRest")
	_mounted = true
	_speed = 0.0
	_show_notice("已坐上雪橇：WASD/方向键前进转向，按 F 下车")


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
	_show_notice("已下车")


func _show_notice(text: String) -> void:
	var game := _get_game()
	if game == null:
		return
	var hud := game.get("hud") as Object
	if hud != null and hud.has_method("show_notice"):
		hud.show_notice(text, "圣诞雪橇")

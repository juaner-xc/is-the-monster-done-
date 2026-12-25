extends Node3D
var hud = null
func snow_curio_allowed(_id: String) -> bool:
	return true
func _ready() -> void:
	for action in ["move_left", "move_right", "move_forward", "move_back", "basic_attack", "main_skill", "interact"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	RunState.curio_owned = {"spring_boots": true, "clockwork_deer": true}
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(150, 1, 150)
	col.shape = shape
	floor_body.position.y = -0.5
	floor_body.add_child(col)
	add_child(floor_body)
	var p = load("res://scenes/player.tscn").instantiate()
	add_child(p)
	p.position = Vector3(0, 0.1, 0)
	for i in 35:
		await get_tree().physics_frame
	assert(p.is_on_floor())
	assert(p.use_curio("spring_boots"))
	assert(p._curio_mode == "spring_boots" and is_instance_valid(p._curio_model))
	Input.action_press("jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("jump")
	assert(p.velocity.y > 8.0, "boot jump")
	for i in 15:
		await get_tree().physics_frame
	Input.action_press("jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("jump")
	assert(p._curio_air_jump and p.velocity.y > 5.0, "second jump")
	print("PASS boots high jump and double jump")
	for i in 100:
		await get_tree().physics_frame
	assert(p.is_on_floor())
	assert(p.use_curio("clockwork_deer"))
	assert(p._curio_mode == "clockwork_deer" and is_instance_valid(p._curio_model))
	for i in range(4):
		assert(is_instance_valid(p._deer_motion.hips[i]) and is_instance_valid(p._deer_motion.knees[i]), "deer joint exported")
	assert(is_instance_valid(p._deer_motion.neck) and is_instance_valid(p._deer_motion.tail), "deer secondary joints")
	Input.action_press("jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("jump")
	assert(p.velocity.y > 6.0, "deer jump")
	Input.action_press("move_forward")
	for i in 35:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	assert(absf(p.velocity.z) > 8.0, "deer moves fast")
	print("PASS deer mount, jump and fast movement outside town")
	for i in 60:
		await get_tree().physics_frame
	assert(p.is_on_floor())
	Input.action_press("move_forward")
	for i in 45:
		await get_tree().physics_frame
	var previous_angle: float = p._deer_motion.hips[0].rotation.x
	var moved := false
	for i in 24:
		await get_tree().physics_frame
		if absf(p._deer_motion.hips[0].rotation.x - previous_angle) > 0.2:
			moved = true
	assert(moved, "deer runs with articulated hips")
	Input.action_release("move_forward")
	for i in 85:
		await get_tree().physics_frame
	assert(absf(p._deer_motion.hips[0].rotation.x) < 0.05 and absf(p._deer_motion.knees[0].rotation.x) < 0.05, "deer settles to idle")
	print("PASS articulated deer gait and idle transition")
	var shop = load("res://scripts/town_curio_shop.gd").new()
	add_child(shop)
	shop.global_position = Vector3(30, 0, 0)
	p.global_position = Vector3(32, 0, 5)
	await get_tree().process_frame
	await get_tree().process_frame
	assert(shop._shop_call.playing, "first approach")
	shop._open()
	assert(not shop._shop_call.playing, "stop during trade")
	shop._close()
	p.global_position = Vector3(0, 0, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	p.global_position = Vector3(32, 0, 5)
	await get_tree().process_frame
	await get_tree().process_frame
	assert(shop._shop_call.playing, "repeat approach")
	print("PASS shop voice proximity and restart")
	get_tree().quit()

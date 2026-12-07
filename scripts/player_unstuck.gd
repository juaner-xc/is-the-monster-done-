extends RefCounted
## Shared, local position recovery. Never reloads a scene or changes player stats.
const MAX_HISTORY := 32
const SAMPLE_INTERVAL := 0.24
const SAMPLE_SPACING := 1.25
const MAX_REWIND := 15.0
const RESET_COOLDOWN := 1.5
var history: Array[Vector3] = []
var sample_clock := 0.0
var cooldown := 0.0
var last_position := Vector3.ZERO
var has_last := false
var clearance: CapsuleShape3D
var toast: CanvasLayer
var toast_tween: Tween

func tick(body: CharacterBody3D, delta: float, can_record: bool, can_reset: bool) -> bool:
	cooldown = maxf(0.0, cooldown - delta)
	var pos := body.global_position
	# A scene-controlled relocation (minecart, cutscene, arena entry) invalidates old positions.
	if has_last and pos.distance_to(last_position) > 6.0:
		history.clear()
	last_position = pos
	has_last = true
	if not can_reset:
		return false
	if Input.is_action_just_pressed("recover_position") and cooldown <= 0.0:
		cooldown = RESET_COOLDOWN
		var landing := choose_landing(body)
		if landing == Vector3.INF:
			_notify(body, "附近没有安全落脚点，请稍微移动后再按 H")
			return false
		body.global_position = landing
		body.velocity = Vector3.ZERO
		body.reset_physics_interpolation()
		last_position = landing
		# Remove points ahead of the landing so repeated presses cannot bounce back into the trap.
		while not history.is_empty() and history.back().distance_to(landing) > 0.6:
			history.pop_back()
		_notify(body, "已脱困 · 回到安全位置")
		return true
	if not can_record:
		return false
	sample_clock -= delta
	if sample_clock > 0.0:
		return false
	sample_clock = SAMPLE_INTERVAL
	if not history.is_empty() and pos.distance_to(history.back()) < SAMPLE_SPACING:
		return false
	var safe := _grounded_landing(body, pos, 0.45)
	if safe != Vector3.INF:
		history.append(safe)
		if history.size() > MAX_HISTORY:
			history.pop_front()
	return false

func choose_landing(body: CharacterBody3D) -> Vector3:
	var pos := body.global_position
	# Prefer a previous walked position far enough to step out of NPC/prop collision.
	for i in range(history.size() - 1, -1, -1):
		var point := history[i]
		var dist := Vector2(point.x - pos.x, point.z - pos.z).length()
		if dist < 2.0 or dist > MAX_REWIND:
			continue
		var safe := _grounded_landing(body, point, 0.55)
		if safe != Vector3.INF and _same_side_of_obstacle(body, safe, pos):
			return safe
	# If there is no recorded path (e.g. stuck immediately after spawn), search nearby
	# on the same level, without going through a wall or across a large height change.
	for radius in [1.8, 2.6, 3.4, 4.2]:
		for i in 12:
			var angle := TAU * float(i) / 12.0
			var point := pos + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
			var safe := _grounded_landing(body, point, 0.8)
			if safe != Vector3.INF and _same_side_of_obstacle(body, safe, pos):
				return safe
	return Vector3.INF

func _grounded_landing(body: CharacterBody3D, point: Vector3, vertical_limit: float) -> Vector3:
	var space := body.get_world_3d().direct_space_state
	var floor_query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * (vertical_limit + 0.1), point - Vector3.UP * (vertical_limit + 0.1), 1, [body.get_rid()])
	var floor_hit := space.intersect_ray(floor_query)
	if floor_hit.is_empty() or floor_hit.normal.y < 0.7:
		return Vector3.INF
	if not floor_hit.collider is StaticBody3D or floor_hit.collider.is_in_group("enemies"):
		return Vector3.INF
	var landing: Vector3 = floor_hit.position + Vector3.UP * 0.12
	var scene := body.get_tree().current_scene
	if is_instance_valid(scene) and scene.has_method("_in_lava_block") and scene.call("_in_lava_block", Vector2(landing.x, landing.z)):
		return Vector3.INF
	var water: Node = body.get_tree().get_first_node_in_group("water_zone")
	if is_instance_valid(water) and water.has_method("depth_at") and float(water.call("depth_at", landing)) > 0.1:
		return Vector3.INF
	if clearance == null:
		clearance = CapsuleShape3D.new()
		clearance.radius = 0.86
		clearance.height = 1.9
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = clearance
	q.transform = Transform3D(Basis.IDENTITY, landing + Vector3.UP * 1.0)
	q.exclude = [body.get_rid()]
	q.collision_mask = body.collision_mask | 3
	if not space.intersect_shape(q, 1).is_empty():
		return Vector3.INF
	q.collide_with_bodies = false
	q.collide_with_areas = true
	q.collision_mask = 0xffffffff
	for hit in space.intersect_shape(q, 24):
		var area := hit.collider as Area3D
		if area != null and (area.is_in_group("ch02_hazard") or "lava" in String(area.name).to_lower() or "hazard" in String(area.name).to_lower()):
			return Vector3.INF
	return landing

func _same_side_of_obstacle(body: CharacterBody3D, landing: Vector3, current: Vector3) -> bool:
	# Permit the last metre to be occupied by the obstacle that trapped the player,
	# but do not teleport through walls, gates or across closed doors.
	var start := landing + Vector3.UP * 0.9
	var end := current + Vector3.UP * 0.9
	var q := PhysicsRayQueryParameters3D.create(start, end, 1, [body.get_rid()])
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or (hit.position as Vector3).distance_to(end) < 1.15

func _notify(body: CharacterBody3D, message: String) -> void:
	if toast_tween != null and toast_tween.is_valid():
		toast_tween.kill()
	if is_instance_valid(toast):
		toast.queue_free()
	toast = CanvasLayer.new()
	toast.layer = 90
	body.add_child(toast)
	var label := Label.new()
	label.text = message
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color("ffe4a9"))
	label.add_theme_color_override("font_outline_color", Color("251b15"))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.offset_left = -320
	label.offset_right = 320
	label.offset_top = 98
	label.offset_bottom = 132
	toast_tween = body.create_tween()
	toast_tween.tween_interval(1.5)
	toast_tween.tween_property(label, "modulate:a", 0.0, 0.45)
	toast_tween.tween_callback(toast.queue_free)
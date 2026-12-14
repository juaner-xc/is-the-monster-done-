extends StaticBody3D

const ICE_TARGET_LAYER := 32
const SURFACE_GROUP := &"cooking_syrup_surfaces"
const HEAT_TARGET_GROUP := &"cooking_heat_targets"
const SYRUP_DISH := "dish_caramel_oil"
const SNOW_CACHE_FLAG := "_snow_lake_syrup_sample"
const WIDTH := 2.7
const LENGTH := 3.8
const LIQUID_TIME := 16.0
const SOLID_TIME := 24.0
## 琥珀：冰打在糖浆上，把踩在里面的敌人一起封住。3.5 秒够补一记重击，不够站着白打。
const AMBER_TIME := 3.5
const AMBER_SLOW := 0.6

static func pour(hero: CharacterBody3D) -> void:
	if not hero.is_on_floor():
		return
	var space := hero.get_world_3d().direct_space_state
	var forward := -hero.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var lip := hero.global_position + Vector3.UP * 0.65
	var reach := 3.4
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(lip, lip + forward * reach, 1, [hero.get_rid()]))
	if not wall.is_empty():
		reach = lip.distance_to(wall.position) - 0.45
		if reach < 1.5:
			hero.attack_dish_missing.emit("syrup_blocked")
			return
	var at := hero.global_position + forward * reach
	var floor_query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.55, at - Vector3.UP * 0.30, 1, [hero.get_rid()])
	var floor_hit := space.intersect_ray(floor_query)
	at.y = floor_hit.position.y if not floor_hit.is_empty() else at.y - 0.025
	var tree := hero.get_tree()
	var water := tree.get_first_node_in_group("water_zone")
	if water != null and water.depth_at(at) >= 0.0:
		at.y = maxf(at.y, water.surface_y + 0.09)
	for surface in tree.get_nodes_in_group(SURFACE_GROUP):
		if not surface.is_queued_for_deletion() and absf(surface.global_position.y - at.y) < 0.55:
			var offset: Vector3 = surface.global_position - at
			if Vector2(offset.x, offset.z).length() < 1.65:
				hero.attack_dish_missing.emit("syrup_overlap")
				return
	if not hero.spend_dish(SYRUP_DISH):
		hero.attack_dish_missing.emit(SYRUP_DISH)
		return
	hero._play_pan_swing()
	hero.pan_heat.adjust(-18.0)
	var syrup = load("res://scripts/cooking_syrup.gd").new()
	tree.current_scene.add_child(syrup)
	syrup.global_position = at
	syrup.global_rotation.y = hero.global_rotation.y
	RunState.save_progress()


static func aimed_hit(hero: CharacterBody3D, camera: Camera3D) -> Dictionary:
	var start := camera.global_position
	var end := start - camera.global_basis.z * 60.0
	var query := PhysicsRayQueryParameters3D.create(start, end, 3 | ICE_TARGET_LAYER, [hero.get_rid()])
	return hero.get_world_3d().direct_space_state.intersect_ray(query)


static func supports(hero: CharacterBody3D) -> bool:
	if not hero.is_on_floor():
		return false
	for index in hero.get_slide_collision_count():
		var contact := hero.get_slide_collision(index)
		var body := contact.get_collider() as Node3D
		if body != null and body.is_in_group(SURFACE_GROUP) and contact.get_normal().y >= 0.7:
			return true
	return false


class IceTarget extends StaticBody3D:
	func receive_ice_hit(at: Vector3) -> void:
		get_parent().receive_ice_hit(at)

var frozen := false
var _time_left := LIQUID_TIME
var _liquid: MeshInstance3D
var _plate: MeshInstance3D
var _rim: MeshInstance3D
var _glaze: MeshInstance3D
var _label: Label3D


func _ready() -> void:
	add_to_group(SURFACE_GROUP)
	add_to_group(HEAT_TARGET_GROUP)
	collision_mask = 0

	# The liquid has an ice-projectile target, with a separate floor shape for the solid plate.
	var target := IceTarget.new()
	target.collision_layer = ICE_TARGET_LAYER
	target.collision_mask = 0
	add_child(target)
	var target_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDTH * 0.9, 0.34, LENGTH * 0.9)
	target_shape.shape = box
	target_shape.position.y = 0.11
	target.add_child(target_shape)

	var floor_shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for i in 12:
		var at := _edge(i)
		points.append(at)
		points.append(at + Vector3.DOWN * 0.12)
	hull.points = points
	floor_shape.shape = hull
	add_child(floor_shape)

	_liquid = _mesh(1.0, 0.025, 0.047, Color("9a410e"), Color("b85713"), 0.23)
	_glaze = _mesh(0.78, 0.050, 0.057, Color("d87c25"), Color("eb8128"), 0.16)
	_plate = _mesh(1.0, -0.13, 0.0, Color("d18023"), Color("db7418"), 0.31)
	_rim = _mesh(0.90, -0.015, 0.012, Color("ffcb69"), Color("f6a837"), 0.28)
	_build_frost_pattern()
	_label = Label3D.new()
	_label.font_size = 32
	_label.pixel_size = 0.006
	_label.outline_size = 6
	_label.modulate = Color("ffdc9b")
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 0.55
	add_child(_label)
	_label.hide()
	_update_state()


func _build_frost_pattern() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("fff0bd")
	material.emission_enabled = true
	material.emission = Color("e7f6ff")
	material.emission_energy_multiplier = 0.38
	var line := BoxMesh.new()
	line.material = material
	for i in 6:
		var angle := TAU * float(i) / 6.0
		var spoke := Vector3(sin(angle), 0.0, cos(angle))
		_frost_line(line, spoke * 0.39, angle, 0.78, 0.026)
		for branch in [-0.65, 0.65]:
			var twig := angle + float(branch)
			var tip := Vector3(sin(twig), 0.0, cos(twig))
			_frost_line(line, spoke * 0.48 + tip * 0.12, twig, 0.24, 0.018)


func _frost_line(mesh: BoxMesh, at: Vector3, yaw: float, length: float, width: float) -> void:
	var trace := MeshInstance3D.new()
	trace.mesh = mesh
	trace.position = at + Vector3.UP * 0.018
	trace.rotation.y = yaw
	trace.scale = Vector3(width, 0.008, length)
	_rim.add_child(trace)


func _edge(index: int) -> Vector3:
	var angle := TAU * float(index) / 12.0
	return Vector3(cos(angle) * WIDTH * 0.5, 0.0, sin(angle) * LENGTH * 0.5)


func _mesh(size: float, bottom: float, top: float, color: Color, glow: Color, roughness: float) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var a := _edge(i) * size + Vector3.UP * top
		var b := _edge(i + 1) * size + Vector3.UP * top
		var lower_a := _edge(i) * size * 0.9 + Vector3.UP * bottom
		var lower_b := _edge(i + 1) * size * 0.9 + Vector3.UP * bottom
		for vertex in [Vector3.UP * top, b, a, a, b, lower_b, a, lower_b, lower_a]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	var visual := MeshInstance3D.new()
	visual.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.emission_enabled = true
	material.emission = glow
	material.emission_energy_multiplier = 0.28
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	visual.material_override = material
	add_child(visual)
	return visual


func receive_ice_hit(_at: Vector3) -> void:
	if frozen or is_queued_for_deletion():
		return
	frozen = true
	_time_left = SOLID_TIME
	_update_state()
	_show_reaction("硬糖板 · 可踩踏")
	_freeze_overlapping_enemies()


## 冰打糖浆＝把踩在上面的东西一起封进琥珀。
## 以前这一下只把糖浆自己变成「可踩的板」，对敌人没有任何意义；
## 现在它是一次范围控制 + 一颗待引爆的重击，糖浆才真正有战斗价值。
func _freeze_overlapping_enemies() -> void:
	var caught := 0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy is CharacterBody3D or enemy.is_queued_for_deletion():
			continue
		var at := to_local(enemy.global_position)
		if absf(at.y) > 0.65:
			continue
		if Vector2(at.x / (WIDTH * 0.5), at.z / (LENGTH * 0.5)).length_squared() > 1.0:
			continue
		if not enemy.has_method("apply_amber"):
			continue
		enemy.call("apply_amber", AMBER_TIME, AMBER_SLOW)
		caught += 1
	if caught > 0:
		_show_reaction("琥珀冻结 · %d" % caught)
		_scatter_shards()


func receive_fire_ring() -> void:
	if not frozen or is_queued_for_deletion():
		return
	frozen = false
	_time_left = LIQUID_TIME
	_update_state()
	_show_reaction("糖浆回融")


func _update_state() -> void:
	# The target above remains projectile-only; layer 1 is reserved for solid ground.
	collision_layer = 1 if frozen else 0
	_liquid.visible = not frozen
	_glaze.visible = not frozen
	_plate.visible = frozen
	_rim.visible = frozen


func _show_reaction(message: String) -> void:
	_label.text = message
	_label.show()


func _scatter_shards() -> void:
	for i in 8:
		var shard := MeshInstance3D.new()
		var crystal := BoxMesh.new()
		crystal.size = Vector3(0.15, 0.09, 0.23)
		shard.mesh = crystal
		shard.material_override = _plate.material_override
		get_parent().add_child(shard)
		var direction := global_basis * _edge(i * 3 + i)
		shard.global_position = global_position + direction * 0.35
		shard.rotation.y = float(i)
		var landing := shard.global_position + direction * 0.42 + Vector3.UP * 0.20
		var motion := shard.create_tween()
		motion.tween_property(shard, "global_position", landing, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		motion.tween_property(shard, "scale", Vector3.ONE * 0.02, 0.24)
		motion.tween_callback(shard.queue_free)


func heat_distance(center: Vector3) -> float:
	if not frozen or absf(center.y - global_position.y) > 1.5:
		return INF
	var local := to_local(center)
	var planar := Vector2(local.x, local.z)
	var direction := planar.normalized()
	var edge := 1.0 / maxf(Vector2(direction.x / (WIDTH * 0.5), direction.y / (LENGTH * 0.5)).length(), 0.01)
	return maxf(0.0, planar.length() - edge)


func _physics_process(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		queue_free()
		return
	_label.visible = _time_left >= (SOLID_TIME if frozen else LIQUID_TIME) - 1.8 and not _label.text.is_empty()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy is CharacterBody3D or enemy.is_queued_for_deletion():
			continue
		var at := to_local(enemy.global_position)
		if absf(at.y) > 0.65 or Vector2(at.x / (WIDTH * 0.5), at.z / (LENGTH * 0.5)).length_squared() > 1.0:
			continue
		if frozen:
			if enemy.has_method("try_break_sugar_plate") and enemy.try_break_sugar_plate():
				_scatter_shards()
				queue_free()
				return
		elif enemy.is_on_floor() and enemy.has_method("apply_slow"):
			enemy.apply_slow(0.35, 0.3)

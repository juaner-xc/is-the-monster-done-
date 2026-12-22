extends Node3D
## Fixed-seed clusters of low winter detail; all models from Quaternius MegaKit CC0.
const ASSET_DIR := "res://assets/models/ch01_megakit_winter/"
const SNOW_SHADER := preload("res://assets/shaders/megakit_winter_cover.gdshader")
const MODELS := [
	["Rock_Medium_1", "Rocks_Diffuse.png", false, false],
	["Rock_Medium_2", "Rocks_Diffuse.png", false, false],
	["Rock_Medium_3", "Rocks_Diffuse.png", false, false],
	["Bush_Common", "Leaves_TwistedTree_C.png", true, true],
	["Pebble_Round_1", "PathRocks_Diffuse.png", false, false],
	["Pebble_Square_2", "PathRocks_Diffuse.png", false, false],
	["Grass_Wispy_Short", "Grass.png", true, false],
]
# Playable pockets first: western field, forest clearings, northern/southern paths.
# All dimensions use the chapter's world-unit scale, not the source pack's authoring scale.
const ROCK_HEIGHT := Vector2(2.2, 3.9)
const BUSH_HEIGHT := Vector2(1.65, 2.65)
const PEBBLE_HEIGHT := Vector2(0.50, 1.05)
const GRASS_HEIGHT := Vector2(0.65, 1.15)
const ZONES := [
	[Vector2(-35, 18), Vector2(21, 17), 3],
	[Vector2(-25, -30), Vector2(25, 23), 3],
	[Vector2(-82, 14), Vector2(28, 29), 3],
	[Vector2(-103, -74), Vector2(29, 25), 2],
	[Vector2(37, -38), Vector2(23, 23), 3],
	[Vector2(40, 35), Vector2(19, 18), 3],
	[Vector2(70, 58), Vector2(30, 28), 2],
	[Vector2(122, 40), Vector2(27, 25), 3],
	[Vector2(176, 24), Vector2(31, 28), 2],
	[Vector2(142, -80), Vector2(30, 28), 3],
	[Vector2(45, -119), Vector2(37, 28), 3],
	[Vector2(-30, 84), Vector2(30, 25), 3],
	[Vector2(-98, 96), Vector2(30, 28), 3],
	[Vector2(186, -116), Vector2(30, 28), 3],
	[Vector2(95, -192), Vector2(35, 25), 2],
]
const PENGUINS := preload("res://scripts/snow_gift_penguins.gd").SITES
const LOST_ITEMS := preload("res://scripts/snow_coin_activities.gd").LOST_ITEMS

var placed: Array[Dictionary] = []
var _batches: Array[Array] = []
var _meshes: Array[Mesh] = []
var _rng := RandomNumberGenerator.new()
var _forest: Node3D
var _floor: StaticBody3D
var _lake: WaterZone
var _routes: Dictionary
var _space: PhysicsDirectSpaceState3D

func build(forest: Node3D) -> void:
	_forest = forest
	_rng.seed = 2026122107
	_floor = forest._world.get_node_or_null("Floor") as StaticBody3D
	_lake = forest._world.get_node_or_null("WaterZone") as WaterZone
	if _floor == null:
		return
	_routes = forest._game.snow_town.get_script().get_script_constant_map()
	_space = get_world_3d().direct_space_state
	for model in MODELS:
		var source := load(ASSET_DIR + model[0] + ".gltf") as PackedScene
		if source == null:
			push_error("MegaKit model unavailable: " + model[0])
			return
		var instance := source.instantiate()
		var mesh_node: MeshInstance3D
		if instance is MeshInstance3D:
			mesh_node = instance
		else:
			mesh_node = instance.find_children("*", "MeshInstance3D", true, false)[0]
		_meshes.append(mesh_node.mesh)
		instance.free()
		_batches.append([])
	for zone in ZONES:
		var clusters := 0
		for attempt in 180:
			if clusters >= int(zone[2]):
				break
			var half: Vector2 = zone[1]
			var center: Vector2 = zone[0] + Vector2(_rng.randf_range(-half.x, half.x), _rng.randf_range(-half.y, half.y))
			var kind := _rng.randi_range(0, 3)
			if not _place(center, kind, _height_for(kind), 6.5):
				continue
			clusters += 1
			var satellites := 0
			var target := _rng.randi_range(2, 4)
			for j in 18:
				if satellites >= target:
					break
				var p := center + Vector2.from_angle(_rng.randf_range(0.0, TAU)) * _rng.randf_range(4.5, 9.0)
				var small_kind: int = [3, 4, 5, 6][_rng.randi_range(0, 3)]
				if _place(p, small_kind, _height_for(small_kind), 1.5):
					satellites += 1
	# Add a few low compositions along dry shoreline (never on the ice).
	if _lake != null:
		for i in 24:
			var angle := TAU * float(i) / 24.0
			var p3 := _lake.center + Vector3(cos(angle), 0, sin(angle)) * (_lake.shore_radius(angle) + 9.5)
			var p := Vector2(p3.x, p3.z)
			if _place(p, i % 3, _rng.randf_range(1.75, 2.65), 5.0):
				_place(p + Vector2.from_angle(angle + 1.4) * 4.8, 3, 1.65, 1.5)
	for index in MODELS.size():
		_make_batch(index)
	print("CH01_MEGAKIT_WINTER placed=", placed.size(), " models=", _meshes.size())

func _height_for(kind: int) -> float:
	var span := ROCK_HEIGHT if kind < 3 else (BUSH_HEIGHT if kind == 3 else (GRASS_HEIGHT if kind == 6 else PEBBLE_HEIGHT))
	return _rng.randf_range(span.x, span.y)

func _place(point: Vector2, kind: int, height: float, spacing: float) -> bool:
	var bounds := _meshes[kind].get_aabb()
	var factor := height / bounds.size.y
	# Flat pebble sculpts are very broad at the new height; preserve their silhouette
	# while capping horizontal spread so they remain companion rocks, not boulders.
	var horizontal := factor
	if kind == 4 or kind == 5:
		horizontal = minf(factor, 3.1 / maxf(bounds.size.x, bounds.size.z))
	var radius := 0.5 * maxf(bounds.size.x, bounds.size.z) * horizontal
	if point.length() > 245.0 or not _forest._mixed_site_clear(point, _routes) or _forest._wheel_view_blocked(point):
		return false
	var p := Vector3(point.x, 0, point.y)
	if _forest._layout._blocked(p) or (_lake != null and _lake.shore_offset(p) < radius + 2.5):
		return false
	for site in PENGUINS:
		var q: Vector3 = site[1]
		if point.distance_to(Vector2(q.x, q.z)) < 5.5 + radius:
			return false
	for site in LOST_ITEMS:
		var q: Vector3 = site[2]
		if point.distance_to(Vector2(q.x, q.z)) < 4.0 + radius:
			return false
	for tree in _forest._occupied:
		if point.distance_to(Vector2(tree.x, tree.z)) < radius + 2.4:
			return false
	for item in placed:
		var previous: Vector3 = item.position
		if point.distance_to(Vector2(previous.x, previous.z)) < maxf(spacing, radius + float(item.radius) + 0.5):
			return false
	for offset in [Vector3.ZERO, Vector3(radius, 0, 0), Vector3(-radius, 0, 0), Vector3(0, 0, radius), Vector3(0, 0, -radius)]:
		var edge := point + Vector2(offset.x, offset.z)
		if _forest._layout._blocked(p + offset) or not _forest._mixed_site_clear(edge, _routes) or _forest._wheel_view_blocked(edge):
			return false
		var ray := PhysicsRayQueryParameters3D.create(p + offset + Vector3.UP * 18.0, p + offset - Vector3.UP * 3.0, 1)
		var hit := _space.intersect_ray(ray)
		if hit.is_empty() or hit.collider != _floor or absf(hit.position.y) > 0.5:
			return false
		if offset == Vector3.ZERO:
			p.y = hit.position.y
	var shape := SphereShape3D.new()
	shape.radius = maxf(radius, 0.25)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = p + Vector3.UP * maxf(height * 0.5, 0.2)
	query.exclude = [_floor.get_rid()]
	query.collision_mask = 1
	if not _space.intersect_shape(query, 1).is_empty():
		return false
	var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(horizontal, factor, horizontal))
	var origin := p - basis * Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	origin.y -= 0.025
	_batches[kind].append(Transform3D(basis, origin))
	placed.append({"position": p, "radius": radius, "kind": kind, "height": height})
	return true

func _make_batch(kind: int) -> void:
	if _batches[kind].is_empty():
		return
	var model: Array = MODELS[kind]
	var mesh := _meshes[kind]
	var mat := ShaderMaterial.new()
	mat.shader = SNOW_SHADER
	mat.set_shader_parameter("source_texture", load(ASSET_DIR + model[1]))
	mat.set_shader_parameter("model_base", mesh.get_aabb().position.y)
	mat.set_shader_parameter("model_height", mesh.get_aabb().size.y)
	mat.set_shader_parameter("foliage", model[2])
	mat.set_shader_parameter("alpha_cutout", model[3])
	mat.set_shader_parameter("winter_tint", Color("#536e66") if model[2] else Color("#63747f"))
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = _batches[kind].size()
	for i in multimesh.instance_count:
		multimesh.set_instance_transform(i, _batches[kind][i])
	var instance := MultiMeshInstance3D.new()
	instance.name = model[0] + "_SnowBatch"
	instance.multimesh = multimesh
	instance.material_override = mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	# Low decorative shrubs and pebbles remain walkable. Solid medium rocks get
	# a small conservative collider only when high enough to be an obstacle.
	if kind < 3 or kind == 4 or kind == 5:
		for item in placed:
			if item.kind != kind or item.height < 0.8:
				continue
			var body := StaticBody3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(item.radius * 1.25, item.height * 0.72, item.radius * 1.25)
			var collider := CollisionShape3D.new()
			collider.shape = shape
			body.add_child(collider)
			add_child(body)
			body.position = item.position + Vector3.UP * item.height * 0.36

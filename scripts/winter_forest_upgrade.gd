extends Node3D
## Winter adaptation of Hooray4brains Free Forest Nature Pack. See asset provenance.
const FOREST_BATCHER := preload("res://scripts/winter_forest_batcher.gd")
const GREEN_MARKERS := ["CedarBranches", "HollyBranches", "FirethornBranches"]
const EDGE_POINTS := [Vector2(-146,-62),Vector2(-158,-39),Vector2(-150,-14),Vector2(-147,20),Vector2(-141,43),Vector2(-108,-87),Vector2(-86,-98),Vector2(-65,-102),Vector2(-31,-99),Vector2(-8,-101),Vector2(14,-95),Vector2(40,-94),Vector2(198,-38),Vector2(214,-22),Vector2(217,1),Vector2(220,20),Vector2(204,35),Vector2(190,48)]
const SMALL_POINTS := [Vector2(9,29),Vector2(31,27),Vector2(40,3),Vector2(13,-31),Vector2(36,-31),Vector2(39,-56),Vector2(53,-38),Vector2(6,45),Vector2(29,45)]
const TREE_VARIANTS := 4
const FLIGHT_CANOPY_LAYER := 1 << 21
# 地标小树丛：沿用雪原的蓝云杉 / 白雪松，替换掉原来的 KayKit 圣诞矮树（连同礼盒、灯笼一并移除）。
const GROVE_TREES := [
	preload("res://assets/models/ch01_winter_forest/blue_spruce.res"),
	preload("res://assets/models/ch01_winter_forest/snow_spruce.res"),
]
# Quaternius CC0 original snowy pines, confined to the ice-castle entrance.
const CASTLE_GROVE_TREES := [
	preload("res://assets/models/quaternius_snow_pines/PineTree_Snow_2.res"),
	preload("res://assets/models/quaternius_snow_pines/PineTree_Snow_4.res"),
]
# Small snowy fir groves at populated landmarks; never replace the quest tree.
const GROVE_SITES := [
	[Vector2(-7,24),Vector2(2,35),Vector2(34,36),Vector2(37,42),Vector2(-13,40),Vector2(45,36)],
	[Vector2(25,56),Vector2(-5,57),Vector2(13,70),Vector2(-13,66),Vector2(27,67),Vector2(-19,60)],
	[Vector2(36,-66),Vector2(32,-83),Vector2(84,-74),Vector2(80,-89),Vector2(52,-100),Vector2(32,-55)],
	[Vector2(76,-22),Vector2(73,-37),Vector2(100,-22),Vector2(100,-39),Vector2(67,-32),Vector2(103,-15)],
	[Vector2(76,8),Vector2(106,9),Vector2(107,43),Vector2(76,43),Vector2(69,27),Vector2(111,29)],
	[Vector2(94,-122),Vector2(126,-123),Vector2(129,-112),Vector2(90,-138),Vector2(78,-113),Vector2(128,-137)],
]
# The original five CC0 snow-pine silhouettes, mixed throughout the map.
const MAP_SNOW_PINES := [
	preload("res://assets/models/quaternius_snow_pines/PineTree_Snow_1.res"),
	CASTLE_GROVE_TREES[0],
	preload("res://assets/models/quaternius_snow_pines/PineTree_Snow_3.res"),
	CASTLE_GROVE_TREES[1],
	preload("res://assets/models/quaternius_snow_pines/PineTree_Snow_5.res"),
]
# Per-zone budgets keep the snowfield varied rather than a uniform forest.
const MIXED_FIELD_ZONES := [
	[Vector2(-137, -130), Vector2(55, 44), 10],
	[Vector2(-72, -99), Vector2(46, 37), 9],
	[Vector2(12, -84), Vector2(43, 40), 10],
	[Vector2(152, -113), Vector2(43, 54), 10],
	[Vector2(219, -66), Vector2(42, 53), 9],
	[Vector2(-134, 2), Vector2(54, 48), 10],
	[Vector2(-68, 49), Vector2(40, 45), 10],
	[Vector2(51, 4), Vector2(47, 42), 10],
	[Vector2(125, 49), Vector2(50, 36), 10],
	[Vector2(215, 51), Vector2(45, 50), 9],
	[Vector2(-116, 115), Vector2(55, 51), 9],
	[Vector2(54, 147), Vector2(50, 42), 9],
	[Vector2(155, 148), Vector2(50, 45), 9],
	[Vector2(-24, -219), Vector2(55, 35), 8],
	[Vector2(94, -210), Vector2(44, 38), 8],
]
const MIXED_CLEAR_LANDMARKS := [
	Vector3(57,-76,22), Vector3(110,-155,32), Vector3(-39,-168,36),
	Vector3(23.45,11.95,15), Vector3(13.5,56,14),
	Vector3(91,25,20), Vector3(88,-34,16), Vector3(150,-8,17),
	Vector3(-55,-50,24), Vector3(-55,-20,16),
]
# Landmark composition: keep the wheel itself and all main road sightlines clear.
const WHEEL_CENTER := Vector2(57, -76)
const WHEEL_VIEW_RADIUS := 23.0
const WHEEL_VIEW_APPROACHES := [
	Vector2(48,-47), Vector2(72,-45), Vector2(72,-65), Vector2(78,-96)
]
const CHEST_SITES := preload("res://scripts/snow_exploration_chests.gd").SITES
const TEVY_PINE := preload("res://assets/models/tevy_snowy_pine/snowy_pine.res")
const TEVY_MID_LOD := preload("res://assets/models/tevy_snowy_pine/snowy_pine_mid_lod.res")
# Distance is measured by the renderer from the tree's matched world bounds.
const TEVY_NEAR_END := 16.0
const TEVY_MID_END := 49.0
const TEVY_SHADOW_END := 35.0
# Place in the playable clearings before filling the more remote fields.
const TEVY_GROVES := [
	{"center": Vector2(62, 0), "half": Vector2(20, 22), "spacing": 9.0},
	{"center": Vector2(72, 38), "half": Vector2(20, 19), "spacing": 9.0},
	{"center": Vector2(116, 34), "half": Vector2(21, 23), "spacing": 9.0},
	{"center": Vector2(69, -61), "half": Vector2(20, 22), "spacing": 10.0},
	{"center": Vector2(87, -104), "half": Vector2(24, 22), "spacing": 10.0},
	{"center": Vector2(-42, 39), "half": Vector2(23, 22), "spacing": 10.5},
	{"center": Vector2(177, 40), "half": Vector2(26, 19), "spacing": 10.5},
	{"center": Vector2(-71, -9), "half": Vector2(24, 24), "spacing": 11.0},
]
const TEVY_LIMIT := 76
const TEVY_KEEP_CLEAR := [
	Vector3(91,25,16), Vector3(88,-34,13), Vector3(110,-155,27),
	Vector3(150,-8,14), Vector3(-55,-20,14), Vector3(-55,-50,20),
]
# Extra paths not covered by the original TreeRingLayout clearance.
const TEVY_CORRIDORS := [
	[Vector2(46,16),Vector2(91,25)],
	[Vector2(91,25),Vector2(88,-34)],
	[Vector2(91,25),Vector2(91,56)],
	[Vector2(88,-34),Vector2(78,-66)],
	[Vector2(78,-66),Vector2(90,-100)],
	[Vector2(90,-100),Vector2(110,-130)],
	[Vector2(88,-34),Vector2(116,-52)],
]
const WINTER_MODELS := [
	preload("res://assets/models/ch01_winter_forest/blue_spruce.res"),
	preload("res://assets/models/ch01_winter_forest/snow_spruce.res"),
	preload("res://assets/models/ch01_winter_forest/blue_pine.res"),
	preload("res://assets/models/ch01_winter_forest/snow_pine.res"),
	preload("res://assets/models/ch01_winter_forest/frost_bush.res"),
	preload("res://assets/models/ch01_winter_forest/snow_bush.res"),
]
var _meshes: Array[ArrayMesh] = []
var _occupied: Array[Vector3] = []
var _layout: Node3D
var _game: Node3D
var _world: Node3D
var _rng := RandomNumberGenerator.new()
var landscape_ready := false
var _staged_build := false
var replaced_count := 0
var added_count := 0
var tevy_count := 0
var grove_count := 0
var mixed_count := 0
var mixed_quaternius_count := 0
var mixed_tevy_count := 0
var wheel_relocated_count := 0

func apply(layout: Node3D, game: Node3D, world: Node3D) -> void:
	_layout = layout
	_game = game
	_staged_build = game.cinematic_entry
	_world = world
	_rng.seed = 20261218
	for model in WINTER_MODELS:
		_meshes.append(model)
	for model in MAP_SNOW_PINES:
		_meshes.append(model)
	for tree in game.get_children():
		if not tree is Node3D or tree == self:
			continue
		if tree.get_node_or_null("TrunkCollider") != null:
			_occupied.append(tree.global_position)
		for marker in GREEN_MARKERS:
			if tree.get_node_or_null(marker) != null:
				_replace(tree)
				break
	var old_trees := world.get_node_or_null("Trees")
	if old_trees != null:
		for tree in old_trees.get_children():
			if tree is Node3D:
				for mi in tree.find_children("*", "MeshInstance3D", true, false):
					if mi.is_visible_in_tree():
						_occupied.append(tree.global_position)
						break
	_add_landscaping.call_deferred()

func _replace(tree: Node3D) -> void:
	var bounds := AABB()
	var old_meshes: Array[MeshInstance3D] = []
	for child in tree.get_children():
		if child is MeshInstance3D and child.mesh != null and child.visible:
			var b: AABB = child.transform * child.get_aabb()
			bounds = b if not bounds.has_volume() else bounds.merge(b)
			old_meshes.append(child)
	if not bounds.has_volume():
		return
	# Use world sizing so the ring layout's existing root scale does not shrink the firs.
	var root_scale := tree.global_basis.get_scale().abs()
	var height_world := clampf(bounds.size.y * root_scale.y * 1.8, 8.0, 14.0)
	var width_world := clampf(maxf(bounds.size.x * root_scale.x, bounds.size.z * root_scale.z) * 1.2, height_world * 0.36, 5.8)
	var visual := _make_visual(replaced_count % TREE_VARIANTS, height_world / maxf(root_scale.y, 0.01), width_world / maxf(maxf(root_scale.x, root_scale.z), 0.01))
	visual.position.y = maxf(0.0, bounds.position.y)
	tree.add_child(visual)
	for child in old_meshes:
		child.hide()
	tree.add_to_group("ch01_winter_strike_tree")
	_add_flight_canopy(tree)
	replaced_count += 1

func _add_flight_canopy(tree: Node3D) -> void:
	var visual := tree.get_node_or_null("WinterFirVisual") as MeshInstance3D
	if visual == null or visual.mesh == null:
		return
	var box: AABB = visual.global_transform * visual.get_aabb()
	var h := box.size.y
	if h < 2.0:
		return
	var body := StaticBody3D.new()
	body.name = "FlightCanopyCollider"
	body.collision_layer = FLIGHT_CANOPY_LAYER
	body.collision_mask = 0
	tree.add_child(body)
	body.global_transform = Transform3D(Basis.IDENTITY, box.get_center())
	var shape := CapsuleShape3D.new()
	shape.radius = minf(h * 0.27, maxf(box.size.x, box.size.z) * 0.34)
	shape.height = maxf(shape.radius * 2.0, h * 0.74)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = h * 0.08
	body.add_child(collider)

func _make_visual(index: int, height: float, width: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "WinterFirVisual"
	mi.mesh = _meshes[index]
	var b: AABB = mi.mesh.get_aabb()
	var sy := height / b.size.y
	var horizontal := minf(width / maxf(b.size.x, b.size.z), sy * 1.25)
	mi.scale = Vector3(horizontal, sy, horizontal)
	mi.rotation.y = _rng.randf_range(0.0, TAU)
	return mi

func _add_landscaping() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(_world):
		return
	for p in EDGE_POINTS:
		_try_add(Vector3(p.x,0,p.y), _rng.randf_range(12.5,16.5), 3.6, 7.0)
	for p in SMALL_POINTS:
		_try_add(Vector3(p.x,0,p.y), _rng.randf_range(5.0,7.0), 1.5, 4.8)
	var lake := _world.get_node_or_null("WaterZone") as WaterZone
	if lake != null:
		for i in 18:
			var angle := TAU * float(i) / 18.0
			var dir := Vector2.from_angle(angle)
			var distance := lake.shore_radius(angle) + 4.5
			var p := lake.center + Vector3(dir.x,0,dir.y) * distance
			if absf(p.x - 135.0) < 10.0 or p.distance_to(Vector3(150,0,-8)) < 14.0 or p.distance_to(Vector3(91,0,25)) < 15.0:
				continue
			_try_add(p, _rng.randf_range(0.55,0.90), 1.1, 4.0, false)
	if _staged_build:
		await get_tree().physics_frame
	_add_tevy_groves()
	if _staged_build:
		await get_tree().physics_frame
	_add_grove_sites()
	if _staged_build:
		await get_tree().physics_frame
	await _add_mixed_clearings()
	if _staged_build:
		await get_tree().physics_frame
	_clear_wheel_view()
	# Build low snow details after all tree positions and gameplay anchors settle.
	while not _game.startup_core_ready:
		await get_tree().process_frame
	await get_tree().physics_frame
	var ground_detail := preload("res://scripts/megakit_winter_ground_detail.gd").new()
	ground_detail.name = "MegaKitWinterGroundDetail"
	add_child(ground_detail)
	ground_detail.build(self)
	var batcher := FOREST_BATCHER.new()
	batcher.name = "WinterForestBatcher"
	add_child(batcher)
	batcher.configure(_game, self, _meshes)
	var day_night := _game.get_node_or_null("DayNight")
	if day_night != null and day_night.has_method("register_winter_trees"):
		day_night.register_winter_trees()
	landscape_ready = true
	print("CH01_WINTER replaced=",replaced_count," added=",added_count," tevy=",tevy_count," grove=",grove_count," mixed=",mixed_count," mixed_quaternius=",mixed_quaternius_count," mixed_tevy=",mixed_tevy_count)

func _wheel_view_blocked(p: Vector2) -> bool:
	if p.distance_to(WHEEL_CENTER) < WHEEL_VIEW_RADIUS:
		return true
	for view in WHEEL_VIEW_APPROACHES:
		if _layout.call("_distance_to_segment",p,WHEEL_CENTER,view) < 13.0:
			return true
	return false


# Reposition only the trees actually obscuring the wheel, after the deterministic
# forest pass. All other tree transforms, count, models and collisions stay intact.
func _clear_wheel_view() -> void:
	var roots: Array[Node] = []
	roots.append_array(_game.get_children())
	roots.append_array(get_children())
	var old_trees := _world.get_node_or_null("Trees")
	if old_trees != null:
		roots.append_array(old_trees.get_children())
	var routes: Dictionary = _game.snow_town.get_script().get_script_constant_map()
	var floor_body := _world.get_node_or_null("Floor") as StaticBody3D
	if floor_body == null:
		return
	var space := get_world_3d().direct_space_state
	var candidates: Array[Vector2] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 190676
	# Side and rear pockets, outside both the wheel plaza and castle approach.
	for x in range(-20,133,7):
		for z in range(-148,-36,7):
			var q := Vector2(x,z) + Vector2(rng.randf_range(-2.0,2.0),rng.randf_range(-2.0,2.0))
			if q.distance_to(WHEEL_CENTER) < 29.0 or q.distance_to(WHEEL_CENTER) > 82.0:
				continue
			if q.x > 38.0 and q.x < 93.0 and q.y > -103.0:
				continue
			if _wheel_view_blocked(q) or not _mixed_site_clear(q,routes) or _layout.call("_blocked",Vector3(q.x,0,q.y)):
				continue
			candidates.append(q)
	for tree in roots:
		if not tree is Node3D:
			continue
		if tree.get_node_or_null("TrunkCollider") == null and tree.get_node_or_null("WinterFirVisual") == null and tree.get_parent() != old_trees:
			continue
		var origin: Vector3 = tree.global_position
		var start := Vector2(origin.x,origin.z)
		if not _wheel_view_blocked(start):
			continue
		var visible_mesh := false
		for mi in tree.find_children("*","MeshInstance3D",true,false):
			if mi.is_visible_in_tree():
				visible_mesh = true
				break
		if not visible_mesh:
			continue
		candidates.sort_custom(func(a: Vector2,b: Vector2) -> bool: return a.distance_squared_to(start) < b.distance_squared_to(start))
		var moved := false
		for q in candidates:
			var too_close := false
			for occupied in _occupied:
				if q.distance_to(Vector2(occupied.x,occupied.z)) < 9.0:
					too_close = true
					break
			if too_close:
				continue
			var at := Vector3(q.x,0,q.y)
			var safe := true
			for off in [Vector3.ZERO,Vector3(4,0,0),Vector3(-4,0,0),Vector3(0,0,4),Vector3(0,0,-4)]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+off+Vector3.UP*22.0,at+off-Vector3.UP*3.0,1))
				if hit.is_empty() or hit["collider"] != floor_body or absf(hit["position"].y) > 0.5:
					safe = false
					break
				if off == Vector3.ZERO:
					at.y = hit["position"].y
			if not safe:
				continue
			tree.global_position = at
			_occupied.erase(origin)
			_occupied.append(at)
			var day := _game.get_node_or_null("DayNight")
			if day != null and day._tree_tops.has(tree):
				day._tree_tops[tree] += at-origin
			wheel_relocated_count += 1
			print("WHEEL_TREE_MOVED ",tree.name," ",origin," -> ",at)
			moved = true
			break
		if not moved:
			push_warning("No safe side/rear planting spot for " + String(tree.name))
	print("WHEEL_VIEW_RELOCATED=",wheel_relocated_count)


func _add_tevy_groves() -> void:
	var grove_rng := RandomNumberGenerator.new()
	grove_rng.seed = 182612
	for grove in TEVY_GROVES:
		var center: Vector2 = grove["center"]
		var half: Vector2 = grove["half"]
		var step: float = grove["spacing"]
		var cols := maxi(1, int(half.x * 2.0 / step))
		var rows := maxi(1, int(half.y * 2.0 / step))
		for x in cols:
			for z in rows:
				if tevy_count >= TEVY_LIMIT:
					return
				var point := center - half + Vector2((x + 0.5) * half.x * 2.0 / cols, (z + 0.5) * half.y * 2.0 / rows)
				point += Vector2(grove_rng.randf_range(-1.8,1.8),grove_rng.randf_range(-1.8,1.8))
				if _tevy_blocked(point):
					continue
				var height := grove_rng.randf_range(10.5,16.0)
				# Full source silhouette with a radius-sized ground safety check.
				var radius := height / 12.865 * 4.15
				_try_add(Vector3(point.x,0,point.y),height,radius,7.6,true,true)

func _tevy_blocked(p: Vector2) -> bool:
	for zone in TEVY_KEEP_CLEAR:
		if p.distance_to(Vector2(zone.x,zone.y)) < zone.z:
			return true
	for seg in TEVY_CORRIDORS:
		if _layout.call("_distance_to_segment",p,seg[0],seg[1]) < 7.0:
			return true
	return false

func _add_grove_sites() -> void:
	var grove_rng := RandomNumberGenerator.new()
	grove_rng.seed = 122518
	var routes: Dictionary = _game.snow_town.get_script().get_script_constant_map()
	for site_index in GROVE_SITES.size():
		var site: Array = GROVE_SITES[site_index]
		var castle_grove := site_index == GROVE_SITES.size() - 1
		var before := grove_count
		for p in site:
			if grove_count - before >= 2:
				break
			if not _grove_path_clear(p,routes):
				continue
			var height := grove_rng.randf_range(8.2,10.4)
			_try_add(Vector3(p.x,0,p.y),height,height*0.34,6.1,true,false,true,castle_grove)

func _grove_path_clear(p: Vector2, routes: Dictionary) -> bool:
	if p.distance_to(Vector2(23.45,11.95)) < 15.0 or p.distance_to(Vector2(91,25)) < 15.0:
		return false
	if p.distance_to(Vector2(57,-76)) < 20.0 or p.distance_to(Vector2(88,-34)) < 12.0:
		return false
	if p.distance_to(Vector2(110,-155)) < 23.0:
		return false
	for key in ["MAIN_PATH","PASS_PATH","TOWN_PATH","DINING_TOWN_PATH","SPRING_PATH"]:
		var path: Array = routes.get(key,[])
		for i in range(path.size()-1):
			var a: Vector3 = path[i]
			var b: Vector3 = path[i+1]
			if _layout.call("_distance_to_segment",p,Vector2(a.x,a.z),Vector2(b.x,b.z)) < 5.8:
				return false
	return true

# Sample multiple irregular clumps per region. Reject roads, activity areas,
# close neighbors, lakes and any candidate without actual snow-floor support.
func _add_mixed_clearings() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026121903
	var routes: Dictionary = _game.snow_town.get_script().get_script_constant_map()
	for zone in MIXED_FIELD_ZONES:
		_plant_mixed_zone(zone[0], zone[1], zone[2], false, rng, routes)
		if _staged_build:
			await get_tree().physics_frame
	# Sparse outer belts reach the edge of the snow map without hiding the skyline.
	for sector in 12:
		var angle := TAU * (float(sector) + rng.randf_range(-0.15, 0.15)) / 12.0
		var center := Vector2.from_angle(angle) * rng.randf_range(292.0, 328.0)
		_plant_mixed_zone(center, Vector2(48, 48), 6, true, rng, routes)
		if _staged_build:
			await get_tree().physics_frame


func _plant_mixed_zone(center: Vector2, half: Vector2, budget: int, outer: bool, rng: RandomNumberGenerator, routes: Dictionary) -> void:
	var before := mixed_count
	for attempt in budget * 9:
		if mixed_count - before >= budget:
			break
		var p := center + Vector2(rng.randf_range(-half.x,half.x),rng.randf_range(-half.y,half.y))
		# Leave irregular open pockets and break the straight planting rows.
		if p.length() > 370.0 or not _mixed_site_clear(p,routes):
			continue
		var use_tevy := (mixed_count - before) % 4 == 1
		var variant := rng.randi_range(0,4)
		var height := rng.randf_range(7.0,14.0)
		if use_tevy:
			height = rng.randf_range(10.0,16.5)
		elif rng.randf() < 0.29:
			height = rng.randf_range(4.5,7.4)
		if outer:
			height *= rng.randf_range(0.95,1.17)
		var mesh: ArrayMesh = TEVY_PINE if use_tevy else MAP_SNOW_PINES[variant]
		var bounds := mesh.get_aabb()
		var radius := maxf(bounds.size.x,bounds.size.z) * height / bounds.size.y * 0.5
		var spacing := maxf(8.5 if not outer else 12.0, radius * 2.0 + 3.0)
		_try_add(Vector3(p.x,0,p.y),height,radius,spacing,true,use_tevy,false,false,5 if use_tevy else variant)


func _mixed_site_clear(p: Vector2, routes: Dictionary) -> bool:
	if not _grove_path_clear(p,routes) or _tevy_blocked(p):
		return false
	if _game.snow_town.is_town_position(Vector3(p.x,0,p.y),8.0):
		return false
	for zone in MIXED_CLEAR_LANDMARKS:
		if p.distance_to(Vector2(zone.x,zone.y)) < zone.z:
			return false
	for key in ["MAIN_PATH","PASS_PATH","TOWN_PATH","DINING_TOWN_PATH","SPRING_PATH"]:
		var path: Array = routes.get(key,[])
		for i in range(path.size()-1):
			var a: Vector3 = path[i]
			var b: Vector3 = path[i+1]
			if _layout.call("_distance_to_segment",p,Vector2(a.x,a.z),Vector2(b.x,b.z)) < 9.0:
				return false
	for site in CHEST_SITES:
		for key in ["at","approach","gear_at","escape"]:
			if site.has(key):
				var q: Vector3 = site[key]
				if p.distance_to(Vector2(q.x,q.z)) < 7.0:
					return false
	return true


func _try_add(p: Vector3, height: float, width: float, spacing: float, strikeable: bool = true, tevy: bool = false, grove: bool = false, castle_grove: bool = false, mixed_variant: int = -1) -> void:
	if _layout.call("_blocked", p):
		return
	var lake := _world.get_node_or_null("WaterZone") as WaterZone
	if lake != null and lake.shore_offset(p) < 3.0:
		return
	for q in _occupied:
		if Vector2(p.x-q.x,p.z-q.z).length() < spacing:
			return
	var floor_body := _world.get_node_or_null("Floor") as StaticBody3D
	if floor_body == null:
		return
	var space := get_world_3d().direct_space_state
	for off in [Vector3.ZERO, Vector3(width,0,0), Vector3(-width,0,0), Vector3(0,0,width), Vector3(0,0,-width)]:
		var ray := PhysicsRayQueryParameters3D.create(p+off+Vector3.UP*18.0,p+off-Vector3.UP*3.0,1)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit["collider"] != floor_body:
			return
		if off == Vector3.ZERO:
			p.y = hit["position"].y
			if mixed_variant >= 0 and absf(p.y) > 0.5:
				return
	var sphere := SphereShape3D.new()
	sphere.radius = maxf(0.65,width*0.6)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform.origin = p+Vector3.UP*maxf(0.7,sphere.radius)
	query.exclude = [floor_body.get_rid()]
	query.collision_mask = 1
	if not space.intersect_shape(query,1).is_empty():
		return
	var tree := Node3D.new()
	tree.name = ("SnowGroveFir_%03d" % grove_count) if grove else (("TevySnowPine_%03d" % tevy_count) if tevy else ("WinterFir_%03d" % added_count))
	if mixed_variant >= 0:
		tree.name = "MapMixedPine_%03d" % mixed_count
	add_child(tree)
	tree.global_position = p
	var variant := added_count % TREE_VARIANTS if strikeable else TREE_VARIANTS + added_count % 2
	var visual_width := maxf(width, minf(height * 0.40, 5.6)) if strikeable else width
	if mixed_variant >= 0 and not tevy:
		var pine := MeshInstance3D.new()
		pine.name = "WinterFirVisual"
		pine.mesh = MAP_SNOW_PINES[mixed_variant]
		pine.scale = Vector3.ONE * (height / pine.mesh.get_aabb().size.y)
		pine.rotation.y = _rng.randf_range(0.0,TAU)
		# Keep additional low-poly silhouettes cheap even with snow and combat FX.
		pine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tree.add_child(pine)
	elif grove:
		# 蓝云杉与白雪松交替，高度按整体缩放；共享网格可被远景合批。
		var snowy_fir := MeshInstance3D.new()
		snowy_fir.name = "WinterFirVisual"
		var variants: Array = CASTLE_GROVE_TREES if castle_grove else GROVE_TREES
		snowy_fir.mesh = variants[grove_count % variants.size()]
		snowy_fir.scale = Vector3.ONE * (height / snowy_fir.mesh.get_aabb().size.y)
		snowy_fir.rotation.y = _rng.randf_range(0.0,TAU)
		tree.add_child(snowy_fir)
		grove_count += 1
	elif tevy:
		var real_pine := MeshInstance3D.new()
		real_pine.name = "WinterFirVisual"
		real_pine.mesh = TEVY_PINE
		real_pine.scale = Vector3.ONE * (height / TEVY_PINE.get_aabb().size.y)
		real_pine.rotation.y = _rng.randf_range(0.0,TAU)
		real_pine.lod_bias = 0.65
		tree.add_child(real_pine)
		_add_tevy_distance_lods(real_pine)
		tevy_count += 1
	else:
		tree.add_child(_make_visual(variant,height,visual_width))
	if strikeable:
		var body := StaticBody3D.new()
		body.name = "TrunkCollider"
		tree.add_child(body)
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = maxf(0.22, height * 0.045) if grove else ((0.44 * height / TEVY_PINE.get_aabb().size.y) if tevy else maxf(0.12, width * 0.065))
		shape.height = maxf(0.9,height*0.8)
		col.shape = shape
		col.position.y = shape.height*0.5
		body.add_child(col)
		tree.add_to_group("ch01_winter_strike_tree")
		_add_flight_canopy(tree)
	_occupied.append(p)
	added_count += 1
	if mixed_variant >= 0:
		mixed_count += 1
		if tevy:
			mixed_tevy_count += 1
		else:
			mixed_quaternius_count += 1

func _add_tevy_distance_lods(visual: MeshInstance3D) -> void:
	# The gameplay object's visual and original bounds stay intact for lightning.
	# Visibility ranges are renderer-side; children need no script per frame.
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.visibility_range_end = TEVY_NEAR_END
	var mid := MeshInstance3D.new()
	mid.name = "TevyMidLOD"
	mid.mesh = TEVY_MID_LOD
	for i in TEVY_PINE.get_surface_count():
		mid.set_surface_override_material(i, TEVY_PINE.surface_get_material(i))
	mid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mid.visibility_range_begin = TEVY_NEAR_END
	mid.visibility_range_end = TEVY_MID_END
	visual.add_child(mid)
	# A single cheap snowy pine silhouette beyond the middle range.
	var far := MeshInstance3D.new()
	far.name = "TevyFarLOD"
	far.mesh = _meshes[3]
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.visibility_range_begin = TEVY_MID_END
	far.visibility_range_end = 245.0
	_match_lod_bounds(far, visual.mesh.get_aabb())
	visual.add_child(far)
	# Keep shadows near the player via the light silhouette, rather than submitting
	# five dense source surfaces repeatedly to the directional-light cascades.
	var shadow := MeshInstance3D.new()
	shadow.name = "TevyShadowLOD"
	shadow.mesh = far.mesh
	shadow.scale = far.scale
	shadow.position = far.position
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow.visibility_range_end = TEVY_SHADOW_END
	visual.add_child(shadow)


func _match_lod_bounds(instance: MeshInstance3D, target: AABB) -> void:
	var bounds := instance.mesh.get_aabb()
	instance.scale = target.size / bounds.size
	instance.position = target.get_center() - bounds.get_center() * instance.scale

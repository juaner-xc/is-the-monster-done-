extends Node3D
class_name TreeRingLayout

## 第一章树型环形布局：移除原有松树，其余树按类型分成同心圈。
## 自动避开木屋、正门和道路；外围圈使用低模副本补密。

const CENTER := Vector3.ZERO
const HOUSE_CENTER := Vector2(10.65, 0.0)
const HOUSE_HALF := Vector2(14.0, 14.0)
const DOOR_CENTER := Vector2(10.65, 15.0)
const DOOR_RADIUS := 9.0
const BALLOON_CENTER := Vector2(150.0, -8.0)
const BALLOON_RADIUS := 10.0
const CAVE_CENTER := Vector2(-55.0, -50.0)
const CAVE_RADIUS := 18.0
const ROAD_CLEARANCE := 6.5

var _water_zone: Node = null
var landscape_ready := false

const ROAD_SEGMENTS := [
	[Vector2(15.6, 15.0), Vector2(22.0, 17.0)],
	[Vector2(22.0, 17.0), Vector2(30.0, 15.0)],
	[Vector2(30.0, 15.0), Vector2(31.0, 5.0)],
	[Vector2(31.0, 5.0), Vector2(22.0, -40.0)],
	[Vector2(22.0, -40.0), Vector2(48.0, -47.0)],
	[Vector2(10.65, 15.0), Vector2(14.0, 23.0)],
	[Vector2(14.0, 23.0), Vector2(21.0, 32.0)],
	[Vector2(21.0, 32.0), Vector2(16.0, 45.0)],
	[Vector2(16.0, 45.0), Vector2(5.0, 48.5)],
	[Vector2(5.0, 48.5), Vector2(3.1, 55.0)],
	[Vector2(46.0, 16.0), Vector2(35.0, 25.0)],
	[Vector2(35.0, 25.0), Vector2(21.0, 32.0)],
]

const SPRING_PATH := preload("res://scripts/spring_stone_path.gd").ROUTE

const RINGS := [
	{"marker": "NandinaStems", "radius": 12.0, "scale": 1.30, "offset": 0.20, "count": 2, "scene": "res://assets/models/nandina/nandina_lod.tscn"},
	{"marker": "HollyBranches", "radius": 20.0, "scale": 0.90, "offset": 0.65, "count": 2, "scene": "res://assets/models/holly_tree/holly_tree_model.tscn"},
	{"marker": "FirethornBranches", "radius": 30.0, "scale": 0.90, "offset": 1.10, "count": 3, "scene": "res://assets/models/firethorn_tree/firethorn_tree_lod.tscn"},
	{"marker": "CedarBranches", "radius": 40.0, "scale": 0.90, "offset": 0.35, "count": 4, "scene": "res://assets/models/cedar_tree/cedar_tree_lod.tscn"},
	{"marker": "PlumBranches", "radius": 52.0, "scale": 1.20, "offset": 0.15, "count": 8, "scene": "res://assets/models/plum_tree/plum_tree_lod.tscn"},
	{"marker": "GnarledBranches", "radius": 64.0, "scale": 1.30, "offset": 0.50, "count": 9, "scene": "res://assets/models/plum_tree/plum_tree_gnarled_lod.tscn"},
	{"marker": "SilverBranches", "radius": 76.0, "scale": 1.10, "offset": 0.85, "count": 8, "scene": "res://assets/models/silver_tree/silver_tree_lod.tscn"},
]

const EXTRA_TREE_ZONES := [
	{"center": Vector2(-110.0, -22.0), "half": Vector2(38.0, 42.0), "spacing": 14.0},
	{"center": Vector2(-62.0, -58.0), "half": Vector2(35.0, 22.0), "spacing": 16.0},
	{"center": Vector2(-118.0, 30.0), "half": Vector2(30.0, 25.0), "spacing": 17.0},
	{"center": Vector2(-40.0, -78.0), "half": Vector2(28.0, 18.0), "spacing": 16.0},
	{"center": Vector2(170.0, -18.0), "half": Vector2(28.0, 34.0), "spacing": 14.0},
	{"center": Vector2(160.0, 25.0), "half": Vector2(28.0, 20.0), "spacing": 16.0},
	{"center": Vector2(195.0, 10.0), "half": Vector2(25.0, 30.0), "spacing": 17.0},
]
const EXTRA_TREE_MIN_GAP := 10.0
const EXTRA_RIME_MIN_GAP := 13.0
const EXTRA_RIME_POINTS := [
	Vector3(-26.0, 0.0, 12.0),
	Vector3(-38.0, 0.0, 18.0),
	Vector3(-50.0, 0.0, 6.0),
	Vector3(-32.0, 0.0, -12.0),
	Vector3(-48.0, 0.0, -20.0),
	Vector3(-62.0, 0.0, -6.0),
	Vector3(-20.0, 0.0, 34.0),
	Vector3(-42.0, 0.0, 36.0),
	Vector3(40.0, 0.0, 36.0),
	Vector3(56.0, 0.0, 8.0),
	Vector3(64.0, 0.0, -14.0),
	Vector3(-70.0, 0.0, 20.0),
]
const EXTRA_TREE_KINDS := [
	{"scene": "res://assets/models/plum_tree/plum_tree_lod.tscn", "scale": 1.20, "weight": 0.26},
	{"scene": "res://assets/models/plum_tree/plum_tree_gnarled_lod.tscn", "scale": 1.30, "weight": 0.15},
	{"scene": "res://assets/models/silver_tree/silver_tree_lod.tscn", "scale": 1.10, "weight": 0.15},
	{"scene": "res://assets/models/cedar_tree/cedar_tree_lod.tscn", "scale": 0.90, "weight": 0.13},
	{"scene": "res://assets/models/firethorn_tree/firethorn_tree_lod.tscn", "scale": 0.90, "weight": 0.11},
	{"scene": "res://assets/models/holly_tree/holly_tree_model.tscn", "scale": 0.90, "weight": 0.10},
	{"scene": "res://assets/models/nandina/nandina_lod.tscn", "scale": 1.30, "weight": 0.10},
]


func _ready() -> void:
	call_deferred("_apply")


func _apply() -> void:
	var game: Node = get_parent()
	var staged: bool = game.cinematic_entry
	while staged and not game.startup_core_ready:
		await get_tree().process_frame
	var world: Node3D = game.get_node("SnowWorld") as Node3D
	if world == null:
		landscape_ready = true
		return
	_water_zone = get_tree().get_first_node_in_group("water_zone")
	_purge_pines(world)
	for ring in RINGS:
		var marker: String = ring["marker"] as String
		var radius: float = float(ring["radius"])
		var scale_value: float = float(ring["scale"])
		var offset: float = float(ring["offset"])
		var target: int = int(ring["count"])
		var scene_path: String = ring["scene"] as String
		var nodes: Array[Node3D] = []
		for node in game.find_children("*", "Node3D", true, false):
			if node.get_node_or_null(marker) != null:
				nodes.append(node)
		while nodes.size() < target:
			var packed: PackedScene = load(scene_path) as PackedScene
			if packed == null:
				break
			var inst: Node = packed.instantiate()
			game.add_child(inst)
			nodes.append(inst as Node3D)
			if staged:
				await get_tree().process_frame
		for i in nodes.size():
			var angle: float = TAU * float(i) / float(maxi(1, nodes.size())) + offset
			var pos: Vector3 = CENTER + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
			var tries: int = 0
			while _blocked(pos) and tries < 128:
				angle += 0.18
				pos = CENTER + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
				tries += 1
			var node: Node3D = nodes[i]
			node.global_position = pos
			node.scale = Vector3.ONE * scale_value
			node.rotation.y = angle + PI * 0.5

	var pick_rng := RandomNumberGenerator.new()
	pick_rng.seed = 118
	var scene_cache: Dictionary = {}
	for kind in EXTRA_TREE_KINDS:
		scene_cache[kind["scene"]] = load(kind["scene"] as String) as PackedScene
	for p in _extra_tree_positions():
		var roll: float = pick_rng.randf()
		var acc: float = 0.0
		var chosen: Dictionary = EXTRA_TREE_KINDS[0]
		for kind in EXTRA_TREE_KINDS:
			acc += float(kind["weight"])
			if roll <= acc:
				chosen = kind
				break
		var path: String = chosen["scene"] as String
		var packed: PackedScene = scene_cache[path] as PackedScene
		if packed == null:
			continue
		var inst: Node = packed.instantiate()
		game.add_child(inst)
		var node: Node3D = inst as Node3D
		node.global_position = p
		node.scale = Vector3.ONE * float(chosen["scale"])
		node.rotation.y = pick_rng.randf_range(0.0, TAU)
		if staged:
			await get_tree().process_frame

	var rime_scene: PackedScene = load("res://assets/models/rime_tree/rime_tree_model.tscn") as PackedScene
	if rime_scene != null:
		var placed_rime: Array[Vector3] = []
		for p in EXTRA_RIME_POINTS:
			if _blocked(p):
				continue
			if p.distance_to(Vector3(-10.0, 0.0, 18.0)) < EXTRA_RIME_MIN_GAP:
				continue
			var too_close := false
			for q in placed_rime:
				if p.distance_to(q) < EXTRA_RIME_MIN_GAP:
					too_close = true
					break
			if too_close:
				continue
			placed_rime.append(p)
			var inst: Node = rime_scene.instantiate()
			game.add_child(inst)
			var node: Node3D = inst as Node3D
			node.global_position = p
			node.scale = Vector3.ONE * (0.92 + 0.04 * float(placed_rime.size() % 4))
			node.rotation.y = float(placed_rime.size()) * 0.73
			if staged:
				await get_tree().process_frame


	var winter := preload("res://scripts/winter_forest_upgrade.gd").new()
	winter.name = "WinterForestUpgrade"
	add_child(winter)
	winter.apply(self, game, world)
	if staged:
		while not winter.landscape_ready:
			await get_tree().process_frame
	landscape_ready = true


func _extra_tree_positions() -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 117
	for zone in EXTRA_TREE_ZONES:
		var center: Vector2 = zone["center"]
		var half: Vector2 = zone["half"]
		var spacing: float = float(zone["spacing"])
		var cols: int = maxi(1, int(half.x * 2.0 / spacing))
		var rows: int = maxi(1, int(half.y * 2.0 / spacing))
		var step_x: float = half.x * 2.0 / float(cols)
		var step_y: float = half.y * 2.0 / float(rows)
		for i in cols:
			for j in rows:
				var p := Vector3(
					center.x - half.x + (float(i) + 0.5) * step_x + rng.randf_range(-2.5, 2.5),
					0.0,
					center.y - half.y + (float(j) + 0.5) * step_y + rng.randf_range(-2.5, 2.5)
				)
				if _blocked(p):
					continue
				var too_close := false
				for q in positions:
					if p.distance_to(q) < EXTRA_TREE_MIN_GAP:
						too_close = true
						break
				if not too_close:
					positions.append(p)
	return positions


func _inside_house(pos: Vector3) -> bool:
	return absf(pos.x - HOUSE_CENTER.x) < HOUSE_HALF.x and absf(pos.z - HOUSE_CENTER.y) < HOUSE_HALF.y


func _blocked(pos: Vector3) -> bool:
	if _inside_house(pos):
		return true
	if Vector2(pos.x - DOOR_CENTER.x, pos.z - DOOR_CENTER.y).length() < DOOR_RADIUS:
		return true
	if Vector2(pos.x - BALLOON_CENTER.x, pos.z - BALLOON_CENTER.y).length() < BALLOON_RADIUS:
		return true
	if Vector2(pos.x - CAVE_CENTER.x, pos.z - CAVE_CENTER.y).length() < CAVE_RADIUS:
		return true
	if _water_zone != null and _water_zone.depth_at(pos) >= 0.0:
		return true
	var p: Vector2 = Vector2(pos.x, pos.z)
	for seg in ROAD_SEGMENTS:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		if _distance_to_segment(p, a, b) < ROAD_CLEARANCE:
			return true
	for i in range(SPRING_PATH.size() - 1):
		var a: Vector3 = SPRING_PATH[i]
		var b: Vector3 = SPRING_PATH[i + 1]
		if _distance_to_segment(p, Vector2(a.x,a.z), Vector2(b.x,b.z)) < ROAD_CLEARANCE:
			return true
	return false


func _distance_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var denom: float = maxf(ab.length_squared(), 0.0001)
	var t: float = clampf((p - a).dot(ab) / denom, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _purge_pines(world: Node3D) -> void:
	var pines: Array[MeshInstance3D] = []
	var pine_positions: Array[Vector3] = []
	for node in world.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.name != "Cylinder" or mi.mesh == null:
			continue
		var size: Vector3 = (mi.global_transform * mi.mesh.get_aabb()).size
		if size.y > 5.0 and size.x < 7.0 and size.z < 7.0:
			pines.append(mi)
			pine_positions.append(mi.global_position)
	for mi in pines:
		mi.visible = false
	for node in world.find_children("*", "StaticBody3D", true, false):
		var body: StaticBody3D = node as StaticBody3D
		for p in pine_positions:
			if body.global_position.distance_to(p) < 1.6:
				body.collision_layer = 0
				break

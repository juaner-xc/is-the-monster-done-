extends Node3D
class_name WaterZone

## Sampling the authored lake outline once keeps rendering, wading and the map aligned.
const LakeVisual := preload("res://scripts/snow_lake_visual.gd")

@export var center := Vector3(129.5, 0.0, -49.7)
@export var surface_y := 0.05
@export var max_depth := 1.8
@export var mesh_path := "res://assets/models/lake/water_surface.obj"
@export var mesh_origin := Vector2(135.0, -55.0)
@export var mesh_scale := 0.6
@export var bins := 96

var _r_max := PackedFloat32Array()
var _bridge_rect := Rect2()


func _ready() -> void:
	add_to_group("water_zone")
	_build_profile()
	var visual := LakeVisual.new()
	visual.name = "LakeVisual"
	add_child(visual)
	visual.global_position = Vector3(center.x, 0.0, center.z)
	var bridge := get_node_or_null("../Bridge") as Node3D
	visual.build(self, bridge.global_position.x if bridge != null else mesh_origin.x)
	if bridge != null:
		_cache_bridge(bridge)


func _build_profile() -> void:
	_r_max.resize(bins)
	_r_max.fill(33.0)
	var mesh := load(mesh_path) as Mesh
	if mesh == null:
		return
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var origin := mesh_origin - Vector2(center.x, center.z)
	var sampled := PackedFloat32Array()
	sampled.resize(bins)
	for vertex in vertices:
		var offset := origin + Vector2(vertex.x, vertex.z) * mesh_scale
		var bin := clampi(int((offset.angle() + PI) * bins / TAU), 0, bins - 1)
		sampled[bin] = maxf(sampled[bin], offset.length())
	for i in bins:
		if sampled[i] > 0.0:
			_r_max[i] = sampled[i]
	for i in bins:
		var previous := posmod(i - 1, bins)
		var next := posmod(i + 1, bins)
		if sampled[previous] > 0.0 and sampled[i] > 0.0 and sampled[next] > 0.0:
			_r_max[i] = (sampled[previous] + 2.0 * sampled[i] + sampled[next]) * 0.25


func shore_radius(angle: float) -> float:
	var index := wrapf((angle + PI) * bins / TAU - 0.5, 0.0, float(bins))
	var bin := int(index)
	return lerpf(_r_max[bin], _r_max[(bin + 1) % bins], index - bin)


func shore_offset(world_pos: Vector3) -> float:
	if _r_max.is_empty():
		return INF
	var offset := Vector2(world_pos.x - center.x, world_pos.z - center.z)
	return offset.length() - shore_radius(offset.angle())


## Returns -1 on land, otherwise depth in metres.
func depth_at(world_pos: Vector3) -> float:
	if _r_max.is_empty():
		return -1.0
	var offset := Vector2(world_pos.x - center.x, world_pos.z - center.z)
	var radius := shore_radius(offset.angle())
	var depth := 1.0 - offset.length() / radius
	if depth <= 0.0:
		return -1.0
	return lerpf(0.12, max_depth, depth * depth)


## 桥面覆盖在湖面上，不能触发蹚水效果。
func is_on_bridge(world_pos: Vector3) -> bool:
	if _bridge_rect.size.x <= 0.0 or _bridge_rect.size.y <= 0.0:
		return false
	return _bridge_rect.grow(0.8).has_point(Vector2(world_pos.x, world_pos.z))


func _cache_bridge(bridge: Node3D) -> void:
	var aabb := AABB()
	var first := true
	var meshes: Array[MeshInstance3D] = []
	if bridge is MeshInstance3D:
		meshes.append(bridge as MeshInstance3D)
	for child in bridge.find_children("*", "MeshInstance3D", true, false):
		meshes.append(child as MeshInstance3D)
	for mesh in meshes:
		if mesh == null or mesh.mesh == null:
			continue
		var world_aabb: AABB = mesh.global_transform * mesh.mesh.get_aabb()
		if first:
			aabb = world_aabb
			first = false
		else:
			aabb = aabb.merge(world_aabb)
	if not first:
		_bridge_rect = Rect2(aabb.position.x, aabb.position.z, aabb.size.x, aabb.size.z)

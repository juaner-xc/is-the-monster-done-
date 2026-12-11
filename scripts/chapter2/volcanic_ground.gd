extends Node3D
## The pit lining and terrain cutouts are visual. Existing route collision and hazards stay in place.

const HEAT := preload("res://scripts/chapter2/ch02_heat_haze.gd")
const LAVA_ATMOSPHERE := preload("res://scripts/chapter2/ch02_lava_atmosphere.gd")
const BASALT := preload("res://assets/chapter2/textures/polyhaven/volcanic_rock_tiles_diff_1k.jpg")
const RELIEF := preload("res://assets/chapter2/textures/polyhaven/volcanic_rock_tiles_nor_gl_1k.jpg")
const ROUGHNESS := preload("res://assets/chapter2/textures/polyhaven/volcanic_rock_tiles_rough_1k.jpg")
const VENT_POOLS := [0, 3, 7]
const POOLS := [
	Vector3(-76, 5, 5.2), Vector3(-7, 7, 4.4),
	Vector3(-68, -37, 5.0), Vector3(-9, -37, 4.7),
	Vector3(-64, -64, 6.0), Vector3(-12, -66, 5.5),
	Vector3(-67, -102, 6.0), Vector3(-6, -104, 6.5),
	Vector3(-81, 42, 7.5), Vector3(11, 44, 8.0),
]
const PIT_DEPTHS := [1.7, 1.15, 2.05, 1.45]
const PIT_ASPECTS := [0.91, 0.80, 1.08, 0.90]
const RIM_SEGMENTS := 40

var rocks: Array[Transform3D] = []
var rng := RandomNumberGenerator.new()
var stone: StandardMaterial3D
var lava: ShaderMaterial
var terrain: MeshInstance3D


func _ready() -> void:
	rng.seed = 311104
	terrain = get_parent().get_node("Terrain_Main/Terrain/TerrainMesh")
	stone = StandardMaterial3D.new()
	stone.albedo_texture = BASALT
	stone.albedo_color = Color(0.80, 0.80, 0.82)
	stone.roughness_texture = ROUGHNESS
	stone.normal_texture = RELIEF
	stone.normal_enabled = true
	stone.normal_scale = 0.44
	stone.uv1_triplanar = true
	stone.uv1_world_triplanar = true
	stone.uv1_scale = Vector3.ONE * 0.37
	lava = preload("res://assets/chapter2/materials/mat_lava_pool.tres").duplicate()
	lava.set_shader_parameter("glow_gain", 1.15)
	lava.set_shader_parameter("vein_power", 1.8)

	_clear_courtyard_floor()
	for index in POOLS.size():
		var pool: Vector3 = POOLS[index]
		var at := Vector2(pool.x, pool.y)
		var center := Vector3(at.x, _floor_y(at), at.y)
		_add_hazard(center, pool.z, index)
		if index >= PIT_DEPTHS.size():
			_pool(center, pool.z, index)
	# Static terrain raycasts need a physics step after the scene enters the tree.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_paint_ground()
	for index in PIT_DEPTHS.size():
		var pool: Vector3 = POOLS[index]
		var center := Vector3(pool.x, _floor_y(Vector2(pool.x, pool.y)), pool.y)
		_pool(center, pool.z, index)
	for side in [-1.0, 1.0]:
		for i in 19:
			var at := Vector3(-39 + side * rng.randf_range(62, 85), 0, 32 - i * 9)
			at.y = _floor_y(Vector2(at.x, at.z))
			_rock(at, Vector3(rng.randf_range(3, 7), rng.randf_range(4, 10), rng.randf_range(3, 7)))
	_flush_rocks()


func _paint_ground() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/chapter2/shaders/volcanic_basalt.gdshader")
	material.set_shader_parameter("basalt_color", BASALT)
	material.set_shader_parameter("basalt_normal", RELIEF)
	material.set_shader_parameter("basalt_roughness", ROUGHNESS)
	var cuts := PackedVector4Array()
	for index in PIT_DEPTHS.size():
		var pool: Vector3 = POOLS[index]
		cuts.append(Vector4(pool.x, pool.y, pool.z, pool.z * PIT_ASPECTS[index]))
	material.set_shader_parameter("pits", cuts)
	terrain.material_override = material
	get_parent().get_node("Terrain_Main/LavaCracks").hide()

	var hub := get_parent().get("workshop_hub") as Node3D
	if hub != null:
		var deck := hub.get_node_or_null("HubDeck/Deck_Surface") as MeshInstance3D
		if deck != null:
			deck.material_override = stone


func _pool(center: Vector3, radius: float, index: int) -> void:
	var depth: float = PIT_DEPTHS[index] if index < PIT_DEPTHS.size() else 0.0
	var aspect: float = PIT_ASPECTS[index] if depth > 0.0 else 1.0

	var disk := CylinderMesh.new()
	disk.top_radius = radius
	disk.bottom_radius = radius
	disk.height = 0.08
	disk.radial_segments = RIM_SEGMENTS
	var surface := MeshInstance3D.new()
	surface.name = "MoltenPool_%02d" % index
	surface.mesh = disk
	surface.material_override = lava
	LAVA_ATMOSPHERE.set_pool_rim(surface, radius)
	surface.position = center + Vector3.UP * (0.055 - depth)
	surface.scale.z = aspect
	add_child(surface)

	if depth > 0.0:
		_build_pit_rim(center, radius, aspect, depth, index)
		HEAT.place(self, center + Vector3.UP * 1.0, Vector2(radius * 1.55, 2.8), 3.1, 43.0)
	if index in VENT_POOLS:
		# The particle origin stays above terrain so the intact collision surface stays readable.
		var vent := Node3D.new()
		vent.name = "PitVent_%02d" % index
		vent.position = center
		add_child(vent)
		LAVA_ATMOSPHERE.add_vent(vent, Vector3(radius * 0.24, 0.22, 0.0), radius)
	if index == 0 or index == 3:
		var bounce := OmniLight3D.new()
		bounce.name = "PitBounce_%02d" % index
		bounce.position = center + Vector3.UP * 1.3
		bounce.light_color = Color(1.0, 0.39, 0.15)
		bounce.light_energy = 1.45
		bounce.omni_range = 9.0
		bounce.distance_fade_enabled = true
		bounce.distance_fade_begin = 24.0
		bounce.distance_fade_length = 16.0
		add_child(bounce)
	if depth == 0.0:
		for i in 20:
			var angle := i * TAU / 20.0
			var edge := Vector3(cos(angle), 0.0, sin(angle)) * radius
			_rock(center + edge, Vector3(radius * 0.2, 0.66, radius * 0.17))


func _add_hazard(center: Vector3, radius: float, index: int) -> void:
	var zone := Ch02LavaZone.new()
	zone.name = "MoltenPoolHazard_%02d" % index
	zone.position = center + Vector3.UP * 0.5
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius * 0.88
	cylinder.height = 1.2
	shape.shape = cylinder
	zone.add_child(shape)
	add_child(zone)


func _build_pit_rim(center: Vector3, radius: float, aspect: float, depth: float, index: int) -> void:
	var outer := PackedVector3Array()
	var lip := PackedVector3Array()
	var bottom := PackedVector3Array()
	for segment in RIM_SEGMENTS:
		var angle := TAU * segment / RIM_SEGMENTS
		# Match the terrain shader's cutout so the lining overlaps both meshes.
		var reach := radius * (1.0 + 0.10 * sin(angle * 3.0) + 0.06 * sin(angle * 7.0 + 0.8))
		var direction := Vector3(cos(angle), 0.0, sin(angle) * aspect)
		var outer_point := center + direction * reach * 1.13
		var lip_point := center + direction * reach * rng.randf_range(0.86, 0.96)
		var outer_y := _floor_y(Vector2(outer_point.x, outer_point.z))
		var lip_y := _floor_y(Vector2(lip_point.x, lip_point.z))
		outer.append(Vector3(outer_point.x, outer_y - 0.12, outer_point.z))
		lip.append(Vector3(lip_point.x, lip_y + rng.randf_range(0.13, 0.72), lip_point.z))
		bottom.append(center + direction * reach * 0.74 - Vector3.UP * (depth + 0.22))
		if segment % 4 == 0:
			_rock(lip[-1], Vector3(rng.randf_range(0.43, 0.95), rng.randf_range(0.21, 0.43), 0.51))

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i in RIM_SEGMENTS:
		var next := (i + 1) % RIM_SEGMENTS
		for point in [outer[i], outer[next], lip[i], lip[i], outer[next], lip[next],
				lip[i], lip[next], bottom[i], bottom[i], lip[next], bottom[next]]:
			surface.add_vertex(point)
	surface.generate_normals()
	var lining := MeshInstance3D.new()
	lining.name = "BasaltPitRim_%02d" % index
	lining.mesh = surface.commit()
	lining.material_override = stone
	add_child(lining)


# Keep the volcanic terrain and its collision below the flat workshop deck.
# Blend past the edge so the cave floor still joins the plaza naturally.
func _clear_courtyard_floor() -> void:
	var host := get_parent()
	var hub := host.get("workshop_hub") as Node3D
	if hub == null: return
	var deck := hub.get_node_or_null("HubDeck/Deck_Surface") as MeshInstance3D
	if deck == null: return
	var box := deck.global_transform * deck.get_aabb()
	var center := Vector2(box.get_center().x, box.get_center().z)
	var radii := Vector2(box.size.x, box.size.z) * 0.5
	var cap := box.end.y - 0.18
	var terrain := host.get_node("Terrain_Main/Terrain/TerrainMesh") as MeshInstance3D
	if _lower_courtyard_mesh(terrain, center, radii, cap):
		var collider := terrain.get_parent().get_node("TerrainCollision") as CollisionShape3D
		collider.shape = terrain.mesh.create_trimesh_shape()
	var cracks := host.get_node_or_null("Terrain_Main/LavaCracks") as MeshInstance3D
	if cracks != null:
		_lower_courtyard_mesh(cracks, center, radii, cap + 0.025)

func _lower_courtyard_mesh(instance: MeshInstance3D, center: Vector2, radii: Vector2, cap: float) -> bool:
	var original := instance.mesh as ArrayMesh
	if original == null: return false
	var adjusted := ArrayMesh.new()
	var transform_to_world := instance.global_transform
	var transform_to_local := transform_to_world.affine_inverse()
	var changed := false
	for surface in original.get_surface_count():
		var arrays := original.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var point := transform_to_world * vertices[i]
			if point.y <= cap: continue
			var distance := ((Vector2(point.x, point.z) - center) / radii).length()
			if distance >= 1.22: continue
			point.y = lerpf(cap, point.y, smoothstep(1.04, 1.22, distance))
			vertices[i] = transform_to_local * point
			changed = true
		arrays[Mesh.ARRAY_VERTEX] = vertices
		adjusted.add_surface_from_arrays(original.surface_get_primitive_type(surface), arrays)
		adjusted.surface_set_material(surface, original.surface_get_material(surface))
	if changed:
		instance.mesh = adjusted
	return changed


func _floor_y(at: Vector2) -> float:
	var exclusions: Array[RID] = []
	for i in 8:
		var query := PhysicsRayQueryParameters3D.create(
				Vector3(at.x, 35, at.y), Vector3(at.x, -15, at.y), 1, exclusions)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			break
		if hit.collider == terrain.get_parent():
			return hit.position.y
		exclusions.append(hit.rid)
	return 0.5


func _rock(pos: Vector3, size: Vector3) -> void:
	var rotation := Basis.from_euler(Vector3(
			rng.randf_range(-0.3, 0.3), rng.randf_range(-PI, PI), rng.randf_range(-0.2, 0.2)))
	rocks.append(Transform3D(rotation * Basis.from_scale(size), pos))


func _flush_rocks() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 7
	mesh.rings = 3
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = rocks.size()
	for i in rocks.size():
		instances.set_instance_transform(i, rocks[i])
	var visual := MultiMeshInstance3D.new()
	visual.name = "BasaltOutcrops"
	visual.multimesh = instances
	visual.material_override = stone
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)


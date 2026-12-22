extends Node3D
## 第一章冰湖视觉：冰面网格（共享 LakeIce 材质）、冰下深水层、湖岸积雪岩石、冰晶与岸边碎冰。
## 全部为静态网格 / MultiMesh + 共享材质，不生成实时物理碎片。

const DEEP_SHADER := preload("res://assets/shaders/lake_deep_water.gdshader")
const CRYSTAL_SHADER := preload("res://assets/shaders/lake_ice_crystal.gdshader")
const ROCK_SHADER := preload("res://assets/shaders/lake_rock.gdshader")
const ROCK_DIR := "res://assets/models/lake_rocks/"
const ROCK_TYPES := ["erratic-boulder", "granite-boulder", "snowy-boulder", "half-buried-boulder"]

const SHORE_SEGMENTS := 288
## 冰面径向环：1.0 是岸线，之后两环是盖在岸上的雪檐冰裙
const ICE_RINGS := [0.0, 0.34, 0.62, 0.82, 0.93, 0.975, 1.0, 1.03, 1.075]
## 冰下深水层：略大于湖面，被雪檐冰裙盖住
const DEEP_RINGS := [0.0, 0.45, 0.8, 0.96, 1.04]
const DEEP_Y := 0.018
const ICE_FLOE := Color("8fbdd4")
const ICE_FLOE_TOP := Color("d6ecf5")

const COVE_DIR := Vector2(-1.0, 0.22)
const COVE_RADIUS := 2.8
const COVE_INSET := 2.9
## 岸边固定物（与 game.gd 的摆放一致）：石碑、热气球、糖油罐方向
const STELE_POS := Vector2(139.0, -12.5)
const BALLOON_POS := Vector2(150.0, -8.0)
const JAR_DIR := Vector2(-0.88, -0.47)

var _rng := RandomNumberGenerator.new()


func build(zone, bridge_x: float, ice) -> void:
	_rng.seed = 139201
	_build_ice_surface(zone, ice)
	_build_deep_water(zone)
	_build_shore_rocks(zone, bridge_x)
	_build_ice_crystals(zone, bridge_x)
	_build_shore_floes(zone, bridge_x)


# ---------------------------------------------------------------- 冰面与深水

func _build_ice_surface(zone, ice) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band in range(ICE_RINGS.size() - 1):
		for segment in SHORE_SEGMENTS:
			var angle := TAU * float(segment) / SHORE_SEGMENTS - PI
			var next := TAU * float(segment + 1) / SHORE_SEGMENTS - PI
			_ice_vertex(surface, zone, ICE_RINGS[band], angle)
			_ice_vertex(surface, zone, ICE_RINGS[band + 1], angle)
			_ice_vertex(surface, zone, ICE_RINGS[band + 1], next)
			if band > 0:
				_ice_vertex(surface, zone, ICE_RINGS[band], angle)
				_ice_vertex(surface, zone, ICE_RINGS[band + 1], next)
				_ice_vertex(surface, zone, ICE_RINGS[band], next)
	var part := _add_mesh("LakeIceSurface", surface, ice.material if ice != null else null)
	part.extra_cull_margin = 1.0


func _ice_vertex(surface: SurfaceTool, zone, ratio: float, angle: float) -> void:
	var radius: float = zone.shore_radius(angle)
	var along := Vector2.from_angle(angle) * radius * ratio
	surface.set_normal(Vector3.UP)
	surface.set_uv(Vector2(along.x, along.y))
	surface.set_uv2(Vector2((ratio - 1.0) * radius, ratio))
	surface.add_vertex(Vector3(along.x, zone.surface_y, along.y))


func _build_deep_water(zone) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band in range(DEEP_RINGS.size() - 1):
		for segment in SHORE_SEGMENTS:
			var angle := TAU * float(segment) / SHORE_SEGMENTS - PI
			var next := TAU * float(segment + 1) / SHORE_SEGMENTS - PI
			_deep_vertex(surface, zone, DEEP_RINGS[band], angle)
			_deep_vertex(surface, zone, DEEP_RINGS[band + 1], angle)
			_deep_vertex(surface, zone, DEEP_RINGS[band + 1], next)
			if band > 0:
				_deep_vertex(surface, zone, DEEP_RINGS[band], angle)
				_deep_vertex(surface, zone, DEEP_RINGS[band + 1], next)
				_deep_vertex(surface, zone, DEEP_RINGS[band], next)
	var material := ShaderMaterial.new()
	material.shader = DEEP_SHADER
	var part := _add_mesh("LakeDeepWater", surface, material)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _deep_vertex(surface: SurfaceTool, zone, ratio: float, angle: float) -> void:
	var radius: float = zone.shore_radius(angle)
	var along := Vector2.from_angle(angle) * radius * ratio
	surface.set_normal(Vector3.UP)
	surface.set_uv(Vector2(along.x, along.y))
	surface.add_vertex(Vector3(along.x, DEEP_Y, along.y))


# ---------------------------------------------------------------- 湖岸岩石

func _build_shore_rocks(zone, bridge_x: float) -> void:
	var center := Vector2(zone.center.x, zone.center.z)
	var blocked := _blocked_points(zone, center)
	var placed: Array[Vector2] = []
	var lists := {}
	for type_name in ROCK_TYPES:
		lists[type_name] = []

	# 1) 湖缘大块灰蓝岩石：贴着岸线、半沉在冰水交界
	var edge_types := ["erratic-boulder", "granite-boulder"]
	for i in 30:
		var angle := TAU * float(i) / 30.0 + _rng.randf_range(-0.07, 0.07)
		var dir := Vector2.from_angle(angle)
		var shore: float = zone.shore_radius(angle)
		var offset := _rng.randf_range(-0.55, 0.95)
		var pos := center + dir * (shore + offset)
		var type_name: String = edge_types[i % 2]
		var footprint := 1.35 if type_name == "erratic-boulder" else 1.0
		if _rock_blocked(pos, bridge_x, blocked, placed, footprint * 0.85):
			continue
		var scale := _rng.randf_range(0.85, 1.45) if type_name == "erratic-boulder" else _rng.randf_range(0.95, 1.5)
		lists[type_name].append({
			"pos": pos, "y": -0.16 * scale - _rng.randf_range(0.0, 0.10),
			"scale": Vector3(scale, scale * _rng.randf_range(0.88, 1.05), scale),
			"rot": _rng.randf_range(0.0, TAU), "collide": scale >= 1.1,
		})
		placed.append(pos)

	# 2) 岸边积雪岩石：更靠岸、个头更大，像半埋在雪里
	for i in 24:
		var angle := TAU * float(i) / 24.0 + _rng.randf_range(-0.09, 0.09) + 0.12
		var dir := Vector2.from_angle(angle)
		var shore: float = zone.shore_radius(angle)
		var offset := _rng.randf_range(0.75, 1.85)
		var pos := center + dir * (shore + offset)
		if _rock_blocked(pos, bridge_x, blocked, placed, 1.25):
			continue
		var scale := _rng.randf_range(0.95, 1.75)
		lists["snowy-boulder"].append({
			"pos": pos, "y": -0.05 * scale - _rng.randf_range(0.0, 0.08),
			"scale": Vector3(scale, scale * _rng.randf_range(0.9, 1.08), scale),
			"rot": _rng.randf_range(0.0, TAU), "collide": scale >= 1.25,
		})
		placed.append(pos)

	# 3) 半埋在雪/冰里的小石块：散在岸线内侧
	for i in 26:
		var angle := TAU * float(i) / 26.0 + _rng.randf_range(-0.1, 0.1) + 0.2
		var dir := Vector2.from_angle(angle)
		var shore: float = zone.shore_radius(angle)
		var offset := _rng.randf_range(-0.75, 0.75)
		var pos := center + dir * (shore + offset)
		if _rock_blocked(pos, bridge_x, blocked, placed, 0.55):
			continue
		var scale := _rng.randf_range(1.0, 1.9)
		lists["half-buried-boulder"].append({
			"pos": pos, "y": -0.13 * scale,
			"scale": Vector3(scale, scale * _rng.randf_range(0.9, 1.1), scale),
			"rot": _rng.randf_range(0.0, TAU), "collide": false,
		})
		placed.append(pos)

	for type_name in ROCK_TYPES:
		var items: Array = lists[type_name]
		if items.is_empty():
			continue
		_add_rock_multimesh(type_name, items)


func _add_rock_multimesh(type_name: String, items: Array) -> void:
	var mesh := load(ROCK_DIR + type_name + ".res") as ArrayMesh
	if mesh == null:
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = items.size()
	var colliders := Node3D.new()
	colliders.name = "RockColliders_" + type_name
	add_child(colliders)
	var footprint := minf(mesh.get_aabb().size.x, mesh.get_aabb().size.z)
	for i in items.size():
		var it: Dictionary = items[i]
		var s: Vector3 = it["scale"]
		var pos: Vector2 = it["pos"]
		var world := Vector3(pos.x - global_position.x, it["y"], pos.y - global_position.z)
		var basis := Basis(Vector3.UP, float(it["rot"])).scaled(s)
		multimesh.set_instance_transform(i, Transform3D(basis, world))
		if bool(it["collide"]):
			var body := StaticBody3D.new()
			body.position = world + Vector3(0.0, mesh.get_aabb().size.y * s.y * 0.42, 0.0)
			var col := CollisionShape3D.new()
			var shape := CylinderShape3D.new()
			shape.radius = footprint * maxf(s.x, s.z) * 0.44
			shape.height = mesh.get_aabb().size.y * s.y * 0.9
			col.shape = shape
			body.add_child(col)
			colliders.add_child(body)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "ShoreRocks_" + type_name
	mmi.multimesh = multimesh
	mmi.material_override = _rock_material(mesh, type_name)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mmi)


func _rock_material(mesh: ArrayMesh, type_name: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ROCK_SHADER
	var source := mesh.surface_get_material(0) as StandardMaterial3D
	if source != null:
		if source.albedo_texture != null:
			material.set_shader_parameter("albedo_tex", source.albedo_texture)
		if source.normal_texture != null:
			material.set_shader_parameter("normal_tex", source.normal_texture)
		if source.roughness_texture != null:
			material.set_shader_parameter("orm_tex", source.roughness_texture)
	material.set_shader_parameter("rock_tint", Color(0.86, 0.94, 1.08))
	material.set_shader_parameter("snow_amount", 0.62)
	material.set_shader_parameter("snow_keep", 0.75 if type_name == "snowy-boulder" else 0.25)
	return material


func _blocked_points(zone, center: Vector2) -> Array[Vector2]:
	var points: Array[Vector2] = []
	# 奶鱼泉眼
	var fish_dir := COVE_DIR.normalized()
	var fish_shore: float = zone.shore_radius(atan2(fish_dir.y, fish_dir.x))
	points.append(center + fish_dir * (fish_shore - 1.85))
	# 糖油罐落点（game.gd 的湖岸糖油罐）
	var jar_dir := JAR_DIR.normalized()
	var jar_shore: float = zone.shore_radius(atan2(jar_dir.y, jar_dir.x))
	points.append(center + jar_dir * (jar_shore + 1.9))
	# 奶鱼旁边的岸边灶台
	points.append(center + fish_dir * (fish_shore + 8.05))
	points.append(STELE_POS)
	points.append(BALLOON_POS)
	return points


func _rock_blocked(pos: Vector2, bridge_x: float, blocked: Array[Vector2], placed: Array[Vector2], radius: float) -> bool:
	if absf(pos.x - bridge_x) < 6.5:
		return true
	for p in blocked:
		var limit := COVE_RADIUS + 1.5 if p == blocked[0] else 2.6
		if pos.distance_to(p) < limit + radius * 0.4:
			return true
	for q in placed:
		if pos.distance_to(q) < (radius + 0.75):
			return true
	return false


# ---------------------------------------------------------------- 冰晶

func _build_ice_crystals(zone, bridge_x: float) -> void:
	var center := Vector2(zone.center.x, zone.center.z)
	var blocked := _blocked_points(zone, center)
	var crystal_mesh := _make_crystal_cluster()
	var material := ShaderMaterial.new()
	material.shader = CRYSTAL_SHADER
	var items: Array = []
	var placed: Array[Vector2] = []
	# 湖岸水线附近的冰晶簇
	for i in 30:
		var angle := TAU * float(i) / 30.0 + _rng.randf_range(-0.08, 0.08) + 0.05
		var dir := Vector2.from_angle(angle)
		var shore: float = zone.shore_radius(angle)
		var offset := _rng.randf_range(-0.85, 0.45)
		var pos := center + dir * (shore + offset)
		if _rock_blocked(pos, bridge_x, blocked, placed, 0.35):
			continue
		if _rng.randf() < 0.22:
			continue
		var scale := _rng.randf_range(0.85, 1.65)
		items.append({"pos": pos, "y": zone.surface_y - 0.03, "scale": Vector3(scale, scale * _rng.randf_range(0.85, 1.25), scale), "rot": _rng.randf_range(0.0, TAU)})
		placed.append(pos)
	# 岸上大簇冰晶（少量，做角落点缀）
	for i in 8:
		var angle := TAU * float(i) / 8.0 + _rng.randf_range(-0.2, 0.2) + 0.4
		var dir := Vector2.from_angle(angle)
		var shore: float = zone.shore_radius(angle)
		var pos := center + dir * (shore + _rng.randf_range(1.1, 1.9))
		if _rock_blocked(pos, bridge_x, blocked, placed, 0.6):
			continue
		var scale := _rng.randf_range(1.35, 2.0)
		items.append({"pos": pos, "y": -0.02, "scale": Vector3(scale, scale * _rng.randf_range(0.9, 1.2), scale), "rot": _rng.randf_range(0.0, TAU)})
		placed.append(pos)
	if items.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = crystal_mesh
	multimesh.instance_count = items.size()
	for i in items.size():
		var it: Dictionary = items[i]
		var s: Vector3 = it["scale"]
		var pos: Vector2 = it["pos"]
		var world := Vector3(pos.x - global_position.x, it["y"], pos.y - global_position.z)
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(it["rot"])).scaled(s), world))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "ShoreIceCrystals"
	mmi.multimesh = multimesh
	mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _make_crystal_cluster() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77123
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 7
	for c in count:
		var base := Vector3(rng.randf_range(-0.22, 0.22), -0.02, rng.randf_range(-0.22, 0.22))
		var tilt := Vector3(rng.randf_range(-0.42, 0.42), 0.0, rng.randf_range(-0.42, 0.42))
		var axis := (Vector3.UP + tilt).normalized()
		var length := rng.randf_range(0.38, 1.0) * (1.0 if c > 0 else 1.15)
		var radius := rng.randf_range(0.07, 0.14) * (0.9 if c > 0 else 1.15)
		var sides := 6
		var twist := rng.randf_range(0.0, TAU)
		var side_a := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.FORWARD).normalized()
		var side_b := axis.cross(side_a).normalized()
		var ring_low: Array[Vector3] = []
		var ring_high: Array[Vector3] = []
		for s in sides:
			var a := twist + TAU * float(s) / float(sides)
			var radial := side_a * cos(a) + side_b * sin(a)
			ring_low.append(base + radial * radius)
			ring_high.append(base + axis * length * 0.70 + radial * radius * 0.86)
		var apex := base + axis * length
		for s in sides:
			var n := (s + 1) % sides
			_crystal_tri(surface, ring_low[s], ring_low[n], ring_high[n])
			_crystal_tri(surface, ring_low[s], ring_high[n], ring_high[s])
			_crystal_tri(surface, ring_high[s], ring_high[n], apex)
	surface.generate_normals()
	return surface.commit()


func _crystal_tri(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.set_smooth_group(-1)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)


# ---------------------------------------------------------------- 岸边碎冰

func _build_shore_floes(zone, bridge_x: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector2(zone.center.x, zone.center.z)
	for i in 14:
		var angle := TAU * float(i) / 14.0 + _rng.randf_range(-0.1, 0.1) + 0.1
		var dir := Vector2.from_angle(angle)
		var shore: float = zone.shore_radius(angle)
		var shore_world := center + dir * shore
		if absf(shore_world.x - bridge_x) < 6.0:
			continue
		var blessing_cove := absf(angle_difference(angle, atan2(COVE_DIR.y, COVE_DIR.x))) < 0.24
		if blessing_cove:
			continue
		var floe := dir * (shore - _rng.randf_range(1.9, 3.1))
		var scale_ice := _rng.randf_range(0.55, 1.15)
		_add_ledge(surface, floe, zone.surface_y - 0.03, Vector3(scale_ice, 0.11, scale_ice * 0.56), ICE_FLOE, ICE_FLOE_TOP, false)
		if i % 2 == 0:
			floe += dir.orthogonal() * 1.1 - dir * 0.55
			_add_ledge(surface, floe, zone.surface_y - 0.02, Vector3(0.38, 0.08, 0.26), ICE_FLOE, ICE_FLOE_TOP, false)
	surface.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.32
	material.metallic_specular = 0.6
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh("ShoreIceFloes", surface, material)


func _add_ledge(surface: SurfaceTool, p: Vector2, y: float, bounds: Vector3, side: Color, top: Color, snow_cap: bool) -> void:
	const SIDES := 7
	var lower := PackedVector3Array()
	var ledge := PackedVector3Array()
	var crown := PackedVector3Array()
	var rotation := _rng.randf_range(0.0, TAU)
	for i in SIDES:
		var angle := TAU * float(i) / SIDES
		var shape := Vector2(cos(angle) * bounds.x, sin(angle) * bounds.z).rotated(rotation)
		shape *= _rng.randf_range(0.79, 1.16)
		var lip := p + shape
		var shoulder := p + shape * 0.91
		var peak := p + shape * (0.64 if snow_cap else 0.84)
		lower.append(Vector3(lip.x, y, lip.y))
		ledge.append(Vector3(shoulder.x, y + bounds.y * 0.62, shoulder.y))
		crown.append(Vector3(peak.x, y + bounds.y * _rng.randf_range(0.89, 1.12), peak.y))
	var tip := Vector3(p.x, y + bounds.y * (1.21 if snow_cap else 1.03), p.y)
	for i in SIDES:
		var next := (i + 1) % SIDES
		var shade := side.darkened(_rng.randf_range(0.0, 0.14))
		_triangle(surface, lower[i], ledge[next], lower[next], shade)
		_triangle(surface, lower[i], ledge[i], ledge[next], shade)
		_triangle(surface, ledge[i], crown[next], ledge[next], side.lerp(top, 0.48))
		_triangle(surface, ledge[i], crown[i], crown[next], top)
		_triangle(surface, crown[i], tip, crown[next], top)


func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_smooth_group(-1)
	surface.set_color(color)
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)


func _add_mesh(mesh_name: String, surface: SurfaceTool, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = mesh_name
	part.mesh = surface.commit()
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

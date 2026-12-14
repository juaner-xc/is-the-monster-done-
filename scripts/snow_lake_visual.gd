extends Node3D
## Rebuilds the silhouette from WaterZone's shared shore profile.

const WATER_SHADER := preload("res://assets/shaders/snow_lake.gdshader")
const SHORE_SEGMENTS := 288
const SURFACE_RINGS := [0.0, 0.38, 0.70, 0.86, 0.94, 0.976, 1.0, 1.04, 1.075]
const ROCK := Color("43586b")
const SNOW := Color("c7dce9")
const ICE := Color("77acc1")
const ICE_TOP := Color("adcedb")

var _rng := RandomNumberGenerator.new()


func build(zone, bridge_x: float) -> void:
	_rng.seed = 139201
	_build_water(zone)
	_build_shore_details(zone, bridge_x)


func _build_water(zone) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band in range(SURFACE_RINGS.size() - 1):
		for segment in SHORE_SEGMENTS:
			var angle := TAU * float(segment) / SHORE_SEGMENTS - PI
			var next := TAU * float(segment + 1) / SHORE_SEGMENTS - PI
			_water_vertex(surface, zone, SURFACE_RINGS[band], angle)
			_water_vertex(surface, zone, SURFACE_RINGS[band + 1], angle)
			_water_vertex(surface, zone, SURFACE_RINGS[band + 1], next)
			if band > 0:
				_water_vertex(surface, zone, SURFACE_RINGS[band], angle)
				_water_vertex(surface, zone, SURFACE_RINGS[band + 1], next)
				_water_vertex(surface, zone, SURFACE_RINGS[band], next)
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	_add_mesh("LakeWater", surface, material)


func _water_vertex(surface: SurfaceTool, zone, ratio: float, angle: float) -> void:
	var radius: float = zone.shore_radius(angle)
	var along := Vector2.from_angle(angle) * radius * ratio
	surface.set_normal(Vector3.UP)
	surface.set_uv(Vector2((ratio - 1.0) * radius, ratio))
	surface.add_vertex(Vector3(along.x, zone.surface_y, along.y))


func _build_shore_details(zone, bridge_x: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 25:
		var angle := TAU * float(i) / 25.0 + _rng.randf_range(-0.085, 0.085)
		var direction := Vector2.from_angle(angle)
		var radius: float = zone.shore_radius(angle)
		var shore := direction * radius
		if absf(global_position.x + shore.x - bridge_x) < 6.0:
			continue
		# Leave the western cove open for the Milkfish interaction.
		var blessing_cove := absf(angle_difference(angle, atan2(0.22, -1.0))) < 0.21
		var tangent := direction.orthogonal()
		if not blessing_cove:
			var rock_size := _rng.randf_range(0.42, 1.03)
			var boulder := shore + direction * _rng.randf_range(0.55, 1.6)
			_add_ledge(surface, boulder, -0.06, Vector3(rock_size * 1.22, rock_size * 0.58, rock_size), ROCK, SNOW, true)
			var scatter := boulder + tangent * _rng.randf_range(0.7, 1.45)
			_add_ledge(surface, scatter, -0.02, Vector3(0.52, 0.21, 0.42), ROCK, SNOW, true)
		var floe := shore - direction * _rng.randf_range(1.65, 3.15)
		var scale_ice := _rng.randf_range(0.38, 0.82) if blessing_cove else _rng.randf_range(0.72, 1.5)
		_add_ledge(surface, floe, zone.surface_y - 0.085, Vector3(scale_ice, 0.15, scale_ice * 0.56), ICE, ICE_TOP, false)
		if i % 2 == 0:
			floe += tangent * 1.3 - direction * 0.75
			_add_ledge(surface, floe, zone.surface_y - 0.06, Vector3(0.43, 0.11, 0.28), ICE, ICE_TOP, false)
	surface.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.83
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh("SnowyShoreAndIceFloes", surface, material)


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


func _add_mesh(mesh_name: String, surface: SurfaceTool, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.name = mesh_name
	part.mesh = surface.commit()
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)

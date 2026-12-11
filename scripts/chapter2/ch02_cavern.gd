extends Node3D
## Visual enclosure outside the workshop's collision and traversal space.

const ROCK_SHADER := preload("res://assets/chapter2/shaders/cavern_rock.gdshader")
const ROCK_TEXTURE := preload("res://assets/chapter2/textures/polyhaven/dark_rock_diff_1k.jpg")
const LAVA_FALL := preload("res://assets/chapter2/materials/mat_lava_fall.tres")
const OUTCROPS: Array[Mesh] = [
	preload("res://assets/chapter2/meshes/rock_chunk_1.tres"),
	preload("res://assets/chapter2/meshes/rock_chunk_2.tres"),
	preload("res://assets/chapter2/meshes/rock_chunk_3.tres"),
]
const STALACTITES: Array[Mesh] = [
	preload("res://assets/chapter2/meshes/stalactite_1.tres"),
	preload("res://assets/chapter2/meshes/stalactite_2.tres"),
]
const CENTER := Vector3(-39.0, 0.0, -42.0)
const RADII := Vector2(173.0, 226.0)
const SECTORS := 96
const VENT_ANGLES := [3.94, 4.40, 4.99]
const FALL_WIDTHS := [4.8, 6.4, 5.4]
# Each row gives radius fraction and height, from underground to the high vault.
const PROFILE := [
	Vector2(1.01, -30.0), Vector2(0.98, 1.0), Vector2(1.02, 15.0),
	Vector2(0.96, 24.0), Vector2(0.99, 43.0), Vector2(0.93, 56.0),
	Vector2(0.88, 62.0), Vector2(0.77, 66.0), Vector2(0.65, 66.0),
	Vector2(0.50, 70.0), Vector2(0.35, 72.0), Vector2(0.25, 73.0),
	Vector2(0.17, 74.0), Vector2(0.10, 74.0), Vector2(0.05, 74.0), Vector2(0.024, 74.0),
]

var _stone: ShaderMaterial
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 21871
	_stone = ShaderMaterial.new()
	_stone.shader = ROCK_SHADER
	_stone.set_shader_parameter("rock_texture", ROCK_TEXTURE)
	_build_enclosure()
	_build_relief(OUTCROPS, false)
	_build_relief(STALACTITES, true)
	_build_lava_falls()


func _rock_point(row: int, angle: float) -> Vector3:
	var profile: Vector2 = PROFILE[row]
	var blend := smoothstep(0.24, 0.90, profile.x)
	var ribs := sin(angle * 9.0 + 0.7) * 0.033 + sin(angle * 17.0) * 0.023
	var radius := profile.x * (1.0 + blend * (ribs + 0.07 * sin(angle * 3.0 + 0.9)))
	var xz := Vector2(cos(angle) * RADII.x, sin(angle) * RADII.y) * radius
	var ledge := sin(angle * 7.0 + profile.x * 4.5) * 4.0 + sin(angle * 3.0) * 6.0
	ledge += 1.8 * sin(angle * 29.0 + row * 0.76)
	return CENTER + Vector3(xz.x, profile.y + lerpf(_roof_relief(xz), ledge, blend), xz.y)


func _roof_relief(at: Vector2) -> float:
	var fold := sin(at.x * 0.063 + at.y * 0.077 + sin(at.x * 0.046) * 1.7)
	return fold * 4.5 + sin(at.x * 0.17 - at.y * 0.106) * 2.4 \
			+ sin(at.y * 0.213 + at.x * 0.091) * 1.3


func _build_enclosure() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in PROFILE.size() - 1:
		for sector in SECTORS:
			var angle := TAU * sector / SECTORS
			var next := TAU * ((sector + 1) % SECTORS) / SECTORS
			_add_rock_vertex(surface, row, angle)
			_add_rock_vertex(surface, row + 1, angle)
			_add_rock_vertex(surface, row, next)
			_add_rock_vertex(surface, row, next)
			_add_rock_vertex(surface, row + 1, angle)
			_add_rock_vertex(surface, row + 1, next)
	var top := PROFILE.size() - 1
	for sector in SECTORS:
		_add_rock_vertex(surface, top, TAU * sector / SECTORS)
		surface.set_color(_rock_color(CENTER))
		surface.add_vertex(CENTER + Vector3.UP * (74.0 + _roof_relief(Vector2.ZERO)))
		_add_rock_vertex(surface, top, TAU * ((sector + 1) % SECTORS) / SECTORS)
	surface.index()
	surface.generate_normals()

	var vault := MeshInstance3D.new()
	vault.name = "WallsAndVault"
	vault.mesh = surface.commit()
	vault.material_override = _stone
	vault.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(vault)


func _add_rock_vertex(surface: SurfaceTool, row: int, angle: float) -> void:
	var point := _rock_point(row, angle)
	surface.set_color(_rock_color(point))
	surface.add_vertex(point)


func _rock_color(point: Vector3) -> Color:
	var strata := 0.75 + sin(point.y * 0.25 + sin(point.x * 0.035) * 1.7) * 0.085
	strata += sin(point.z * 0.11 + point.x * 0.15) * 0.045
	return Color(strata, strata, strata)


func _build_relief(meshes: Array[Mesh], hanging: bool) -> void:
	for variant in meshes.size():
		var mesh := meshes[variant]
		var bounds := mesh.get_aabb()
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.use_colors = true
		instances.mesh = mesh
		instances.instance_count = 16
		for i in instances.instance_count:
			var angle := TAU * (i + float(variant) / meshes.size()) / instances.instance_count
			angle += _rng.randf_range(-0.07, 0.07)
			var target: Vector3
			var size: Vector3
			if hanging:
				var root := _rock_point(_rng.randi_range(8, 11), angle)
				var height := _rng.randf_range(10.0, 25.0)
				size = Vector3(height * 0.49, height, height * 0.43)
				target = root - Vector3.UP * (height * 0.34)
			else:
				var foot := _rock_point(1, angle)
				var inset := (CENTER - foot) * _rng.randf_range(0.08, 0.2)
				size = Vector3(_rng.randf_range(20.0, 39.0), _rng.randf_range(40.0, 68.0),
						_rng.randf_range(19.0, 33.0))
				target = foot + Vector3(inset.x, size.y * 0.33, inset.z)
			var basis := Basis(Vector3.UP, angle) * Basis.from_scale(size / bounds.size)
			instances.set_instance_transform(i, Transform3D(basis, target - basis * bounds.get_center()))
			var shade := _rng.randf_range(0.50, 0.93)
			instances.set_instance_color(i, Color(shade, shade, shade))
		var relief := MultiMeshInstance3D.new()
		relief.name = ("Stalactites" if hanging else "Buttresses") + str(variant + 1)
		relief.material_override = _stone
		relief.multimesh = instances
		relief.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(relief)


func _build_lava_falls() -> void:
	var lava := LAVA_FALL.duplicate() as ShaderMaterial
	lava.set_shader_parameter("crust_color", Color("#671a14"))
	lava.set_shader_parameter("hot_color", Color("#ff4e14"))
	lava.set_shader_parameter("core_color", Color("#ffb34d"))
	lava.set_shader_parameter("flow_speed", 0.19)
	lava.set_shader_parameter("repeats", 3.4)
	lava.set_shader_parameter("organic_edges", 1.0)

	var vents := PackedVector3Array()
	for index in VENT_ANGLES.size():
		var angle: float = VENT_ANGLES[index]
		var outlet := _rock_point(9, angle)
		var lip := _rock_point(6, angle)
		var inward := (CENTER - lip).slide(Vector3.UP).normalized()
		var tangent := inward.cross(Vector3.UP)
		var drop := lip + inward * 9.0
		vents.append(to_global(outlet.lerp(drop, 0.60) - Vector3.UP * 12.0))

		var path := PackedVector3Array([
			outlet + inward * 1.1 + Vector3.UP * 0.6,
			_rock_point(8, angle) + inward * 1.5 - Vector3.UP * 1.25,
			_rock_point(7, angle) + inward * 2.2 - Vector3.UP * 0.85,
			drop - Vector3.UP * 3.0,
			drop + tangent * 0.9 - Vector3.UP * 14.0,
			drop + tangent * 0.2 + inward * 1.9 - Vector3.UP * 33.0,
			drop + tangent * 1.2 + inward * 3.8 - Vector3.UP * 48.0,
			Vector3(drop.x, -6.0, drop.z) + inward * 7.0,
		])
		var fall := _lava_ribbon(path, inward, FALL_WIDTHS[index])
		fall.name = "CliffLavaFall%d" % (index + 1)
		fall.material_override = lava
		fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fall)
	_stone.set_shader_parameter("vents", vents)


func _lava_ribbon(path: PackedVector3Array, inward: Vector3, width: float) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tangent := inward.cross(Vector3.UP)
	var distance := 0.0
	var profile := [0.22, 0.46, 0.63, 1.0, 0.85, 0.98, 0.78, 1.2]
	const STRIPS := 4
	for row in path.size():
		if row > 0:
			distance += path[row].distance_to(path[row - 1])
		for column in range(STRIPS + 1):
			var u := float(column) / STRIPS
			var across := u * 2.0 - 1.0
			var curve := (1.0 - across * across) * width * 0.13
			surface.set_uv(Vector2(u, distance / 83.0))
			surface.add_vertex(path[row] + tangent * across * width * profile[row] * 0.5
					+ inward * curve)
	for row in range(path.size() - 1):
		for column in STRIPS:
			var a := row * (STRIPS + 1) + column
			var b := a + STRIPS + 1
			for index in [a, b, a + 1, a + 1, b, b + 1]:
				surface.add_index(index)
	var fall := MeshInstance3D.new()
	fall.mesh = surface.commit()
	return fall

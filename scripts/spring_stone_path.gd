extends Node3D
## Low, non-colliding stepping stones recycled from the CC0 Stylized Nature MegaKit.
## The route branches from the ice-castle road and ends at the dry western spring bank.
const ROUTE: Array[Vector3] = [
	Vector3(30, 0, 15), Vector3(34, 0, 22), Vector3(44, 0, 23),
	Vector3(49, 0, 17), Vector3(60, 0, 18.5), Vector3(70, 0, 22),
	Vector3(78.8, 0, 25),
]
const MODELS: Array[PackedScene] = [
	preload("res://assets/models/ch01_megakit_winter/Pebble_Round_1.gltf"),
	preload("res://assets/models/ch01_megakit_winter/Pebble_Square_2.gltf"),
]
const STONE_SHADER := preload("res://assets/shaders/spring_path_stone.gdshader")
const STONE_TEXTURE := preload("res://assets/models/ch01_megakit_winter/PathRocks_Diffuse.png")
var stone_count := 0

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026122318
	var curve := Curve3D.new()
	for i in ROUTE.size():
		var tangent := Vector3.ZERO
		if i > 0 and i < ROUTE.size() - 1:
			tangent = (ROUTE[i + 1] - ROUTE[i - 1]).normalized() * minf(ROUTE[i].distance_to(ROUTE[i - 1]), ROUTE[i].distance_to(ROUTE[i + 1])) * 0.26
		curve.add_point(ROUTE[i], -tangent, tangent)
	var length := curve.get_baked_length()
	var meshes: Array[Mesh] = []
	var batches: Array[Array] = [[], []]
	for model in MODELS:
		var source: Node = model.instantiate()
		var mesh_node := source as MeshInstance3D
		if mesh_node == null:
			mesh_node = source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		meshes.append(mesh_node.mesh)
		source.free()
	var along := 0.5
	var row := 0
	while along < length - 0.25:
		var center := curve.sample_baked(along)
		var direction := (curve.sample_baked(minf(along + 0.55, length)) - curve.sample_baked(maxf(along - 0.55, 0.0))).normalized()
		var side := direction.cross(Vector3.UP)
		var width_factor := lerpf(0.70, 1.0, clampf(minf(along, length - along) / 5.0, 0.0, 1.0))
		var stagger := 0.19 if row % 2 == 0 else -0.19
		for lane in range(-1, 2):
			if lane != 0 and rng.randf() < 0.13:
				continue
			var p := center + side * ((lane * 1.29 + stagger + rng.randf_range(-0.20, 0.20)) * width_factor)
			p += direction * rng.randf_range(-0.23, 0.23)
			var kind := rng.randi_range(0, MODELS.size() - 1)
			var bounds := meshes[kind].get_aabb()
			var span := rng.randf_range(1.05, 1.6) * width_factor
			var height := rng.randf_range(0.12, 0.23)
			var horizontal := span / maxf(bounds.size.x, bounds.size.z)
			var scale_vector := Vector3(horizontal * rng.randf_range(0.86, 1.12), height / bounds.size.y, horizontal * rng.randf_range(0.87, 1.10))
			var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(scale_vector)
			# Keep the spring cutout (starts at x=80.275) and its rocks/water untouched.
			if p.x + span * 0.65 > 80.275:
				continue
			p.y = -0.025
			var origin := p - basis * Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
			batches[kind].append(Transform3D(basis, origin))
			stone_count += 1
		row += 1
		along += rng.randf_range(1.12, 1.46)
	for kind in MODELS.size():
		var mesh := meshes[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = batches[kind].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, batches[kind][i])
		var mat := ShaderMaterial.new()
		mat.shader = STONE_SHADER
		mat.set_shader_parameter("source_texture", STONE_TEXTURE)
		mat.set_shader_parameter("model_base", mesh.get_aabb().position.y)
		mat.set_shader_parameter("model_height", mesh.get_aabb().size.y)
		var batch := MultiMeshInstance3D.new()
		batch.name = "RoundStones" if kind == 0 else "AngularStones"
		batch.multimesh = mm
		batch.material_override = mat
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
	print("CH01_SPRING_PATH stones=", stone_count, " length=", length)


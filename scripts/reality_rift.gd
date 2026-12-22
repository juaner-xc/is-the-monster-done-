extends Node3D
## A world-space dimensional fracture. No collision or gameplay state.
const RIFT_SHADER = preload("res://shaders/reality_rift.gdshader")
const FX = preload("res://scripts/final_boss_magic_fx.gd")
var surfaces: Array[ShaderMaterial] = []
var shards: Array[MeshInstance3D] = []
var sparks: GPUParticles3D
var lamp: OmniLight3D
var age := 0.0
var strength := 1.0
var fracture_edges: Node3D
var edge_material: StandardMaterial3D

func _ready() -> void:
	name = "RealityFractureFX"
	# Two intersecting animated membranes: visible from oblique angles, not a billboard.
	for i in 2:
		var plane := QuadMesh.new()
		plane.size = Vector2(8.0, 8.2)
		plane.subdivide_width = 12
		plane.subdivide_depth = 20
		var mesh := MeshInstance3D.new()
		mesh.mesh = plane
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = RIFT_SHADER
		mat.set_shader_parameter("layer", float(i))
		mat.set_shader_parameter("reality_view", preload("res://assets/cinematics/opening_town_last.png"))
		mesh.material_override = mat
		mesh.rotation.y = 0.0 if i == 0 else 0.82
		mesh.position.z = -0.12 * i
		add_child(mesh)
		surfaces.append(mat)
	# Solid, irregular emissive edges with real depth. The membranes supply the
	# moving interior; the silhouette and branches remain visible from the side.
	fracture_edges = Node3D.new()
	add_child(fracture_edges)
	edge_material = StandardMaterial3D.new()
	edge_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge_material.albedo_color = Color("d6caff")
	edge_material.emission_enabled = true
	edge_material.emission = Color("9c65ff")
	for side in [-1.0, 1.0]:
		var previous := Vector3(0,-3.9,0)
		for i in range(1, 17):
			var y := -3.9 + i * 7.8 / 16.0
			var taper := pow(maxf(0.0, 1.0 - absf(y)/3.9), 0.65)
			var next := Vector3(side * taper * (1.35 + 0.3*sin(i*2.6)) + 0.32*sin(i*1.6), y, 0.28*sin(i*2.1))
			_edge_segment(previous, next, 0.035)
			if i in [4, 8, 12]:
				var branch := next + Vector3(side*0.62, 0.37, 0.35*cos(i))
				_edge_segment(next, branch, 0.025)
				_edge_segment(branch, branch+Vector3(side*0.78, 0.16, -0.44*sin(i)), 0.017)
			previous = next
	# Existing project flare particles and actual emissive 3D fragments.
	sparks = FX.motes(self, Vector3.ZERO, Color("c7b9ff"), 2.4, 28)
	var shard_mesh := PrismMesh.new()
	shard_mesh.size = Vector3(0.12, 0.38, 0.09)
	var shard_mat := StandardMaterial3D.new()
	shard_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shard_mat.albedo_color = Color("a9baff")
	shard_mat.emission_enabled = true
	shard_mat.emission = Color("a066ff")
	shard_mat.emission_energy_multiplier = 1.5
	for i in 12:
		var shard := MeshInstance3D.new()
		shard.mesh = shard_mesh
		shard.material_override = shard_mat
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shard)
		shards.append(shard)
	lamp = OmniLight3D.new()
	lamp.light_color = Color("a278ff")
	lamp.omni_range = 11.0
	lamp.shadow_enabled = false
	lamp.position.z = 1.0
	add_child(lamp)
	visibility_changed.connect(_sync_visibility)
	_sync_visibility()
	set_strength(strength)

func set_strength(value: float) -> void:
	strength = value
	for mat in surfaces:
		mat.set_shader_parameter("intensity", strength)
	if is_instance_valid(fracture_edges):
		fracture_edges.scale = Vector3.ONE * clampf(strength, 0.25, 1.25)
		fracture_edges.visible = strength >= 0.25

func _edge_segment(a: Vector3, b: Vector3, radius: float) -> void:
	var segment := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = radius * 0.75
	tube.bottom_radius = radius
	tube.height = a.distance_to(b)
	tube.radial_segments = 6
	segment.mesh = tube
	segment.material_override = edge_material
	segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fracture_edges.add_child(segment)
	segment.position = (a+b)*0.5
	segment.basis = Basis(Quaternion(Vector3.UP, (b-a).normalized()))

func _sync_visibility() -> void:
	var active := is_visible_in_tree()
	set_process(active)
	if is_instance_valid(sparks):
		sparks.emitting = active

func _process(delta: float) -> void:
	age += delta
	lamp.light_energy = strength * (1.55 + 0.25 * sin(age * 2.1))
	if edge_material != null:
		edge_material.emission_energy_multiplier = strength * (2.0 + 0.6*sin(age*5.0))
	for i in shards.size():
		var angle := age * (0.30 + float(i % 3) * 0.07) + i * TAU / shards.size()
		var y := sin(angle) * 3.5
		var spread := 1.2 + 1.15 * (1.0 - absf(y) / 3.5)
		shards[i].position = Vector3(cos(angle) * spread, y, sin(angle * 2.0 + i) * 0.7)
		shards[i].rotation = Vector3(angle * 1.3, angle, angle * 0.8)

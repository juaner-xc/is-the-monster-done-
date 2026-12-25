extends RefCounted
## Visual only: no damage, collisions, or combat clocks are owned here.
const FIRE := preload("res://assets/vfx/EmberVFX/effects/explosion_fireball.tscn")
const ICE := preload("res://assets/vfx/EmberVFX/effects/elemental_ice_shatter.tscn")
const ARC := preload("res://assets/vfx/EmberVFX/effects/magic_arcane_burst.tscn")
const CAMP := preload("res://assets/vfx/EmberVFX/effects/fire_campfire.tscn")

static func burst(parent: Node3D, scene: PackedScene, at: Vector3, size: float, tint: Color, power: float = 0.8) -> Node3D:
	var fx := scene.instantiate() as Node3D
	fx.set("autoplay", false)
	fx.set("one_shot", true)
	fx.set("use_lights", false)
	fx.set("intensity", power)
	fx.set("tint", tint)
	fx.set("ground_clip", false)
	fx.scale = Vector3.ONE * size
	if scene == ARC:
		# The original arcane scene remains purple in the asset browser. Recolor only this instance.
		for child in fx.get_children():
			if child is GPUParticles3D:
				var process := child.process_material.duplicate() as ParticleProcessMaterial
				process.color = Color(1.0, 0.80, 0.48)
				child.process_material = process
				var shader := child.material_override.duplicate() as ShaderMaterial
				var old_ramp: Variant = shader.get_shader_parameter("ramp")
				if old_ramp is GradientTexture1D:
					var ramp := GradientTexture1D.new()
					ramp.gradient = Gradient.new()
					ramp.gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
					ramp.gradient.colors = PackedColorArray([Color("57200b"), Color("df621c"), Color("ffb332"), Color("ffe49c"), Color("fff7dd")])
					shader.set_shader_parameter("ramp", ramp)
				child.material_override = shader
	parent.add_child(fx)
	fx.add_to_group("ch02_ember_transient")
	fx.global_position = at
	fx.call("play")
	return fx

static func ice_hit(parent: Node3D, at: Vector3, size: float = 0.57) -> void:
	burst(parent, ICE, at, size, Color(0.72, 0.90, 1.0), 0.78)

static func attach_lava(shot: Node3D, direction: Vector3) -> void:
	# Reuse the campfire flame emitters, not its logs or oversized smoke/ground glow.
	var fx := CAMP.instantiate() as Node3D
	for child in fx.get_children():
		if child.name not in ["Core", "Flames", "Embers"]:
			fx.remove_child(child)
			child.free()
	for child in fx.get_children():
		var p := child as GPUParticles3D
		p.position = Vector3.ZERO
		p.lifetime = 0.25 if p.name != "Embers" else 0.38
		var material := p.process_material.duplicate() as ParticleProcessMaterial
		material.gravity = Vector3.ZERO
		material.initial_velocity_min = 0.05
		material.initial_velocity_max = 0.6
		material.emission_sphere_radius = 0.10
		material.scale_min *= 0.32
		material.scale_max *= 0.32
		p.process_material = material
	fx.set("autoplay", false)
	fx.set("ground_clip", false)
	fx.set("world_space", true)
	fx.set("use_lights", false)
	fx.set("intensity", 0.85)
	shot.add_child(fx)
	fx.position = -direction * 0.12
	fx.call("play")
	# A readable low-poly hot core and tapered tail, even on reduced particle settings.
	var mesh := shot.get_node("Mesh") as MeshInstance3D
	var hot := StandardMaterial3D.new()
	hot.albedo_color = Color("ffcb54")
	hot.emission_enabled = true
	hot.emission = Color("ff751e")
	hot.emission_energy_multiplier = 1.35
	mesh.material_override = hot
	var tail := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.20
	sphere.height = 0.40
	sphere.radial_segments = 8
	sphere.rings = 4
	tail.mesh = sphere
	tail.material_override = glow_mat(Color(1, 0.27, 0.045, 0.78))
	shot.add_child(tail)
	tail.basis = Basis.looking_at(direction, Vector3.UP).scaled(Vector3(0.78, 0.78, 2.3))
	tail.position = -direction * 0.30

static func lava_hit(parent: Node3D, at: Vector3, floor_at: Vector3) -> void:
	burst(parent, FIRE, at, 0.48, Color(1, 0.83, 0.58), 0.75)
	if floor_at.distance_to(at) > 4.0:
		return
	var patch := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = 0.59
	disk.bottom_radius = 0.60
	disk.height = 0.025
	disk.radial_segments = 12
	patch.mesh = disk
	var mat := glow_mat(Color(0.82, 0.16, 0.025, 0.64))
	patch.material_override = mat
	parent.add_child(patch)
	patch.global_position = floor_at + Vector3.UP * 0.035
	patch.add_to_group("ch02_ember_transient")
	# Low-poly pools of hotter lava on the dark orange base, with a shared fade.
	var hot_mat := glow_mat(Color(1.0, 0.53, 0.08, 0.92))
	for i in 6:
		var angle := TAU * i / 6.0
		var cell := MeshInstance3D.new()
		var cell_mesh := CylinderMesh.new()
		cell_mesh.top_radius = 0.13 + 0.04 * sin(i * 2.1)
		cell_mesh.bottom_radius = cell_mesh.top_radius
		cell_mesh.height = 0.012
		cell_mesh.radial_segments = 5
		cell.mesh = cell_mesh
		cell.material_override = hot_mat
		patch.add_child(cell)
		cell.position = Vector3(cos(angle) * 0.28, 0.016, sin(angle) * 0.28)
	var tween := patch.create_tween()
	tween.tween_property(patch, "scale", Vector3(1.25, 1, 1.25), 0.20)
	tween.tween_property(mat, "albedo_color:a", 0.0, 1.15)
	tween.parallel().tween_property(hot_mat, "albedo_color:a", 0.0, 1.15)
	tween.tween_callback(patch.queue_free)

static func pressure_warning(parent: Node3D, at: Vector3, radius: float, seconds: float) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = at + Vector3.UP * 0.10
	var ring := ring_mesh(radius, 0.22, Color(1, 0.40, 0.08, 0.58))
	root.add_child(ring)
	var inner := ring_mesh(radius, 0.12, Color(1, 0.68, 0.16, 0.48))
	inner.scale = Vector3(0.05, 1, 0.05)
	root.add_child(inner)
	inner.name = "FillRing"
	root.set_meta("duration", seconds)
	return root

static func pressure_hit(parent: Node3D, at: Vector3, radius: float) -> void:
	burst(parent, ARC, at + Vector3.UP * 0.15, 1.05, Color(1, 0.64, 0.20), 0.72)
	# Mesh ring matches arena scale without scaling up the entire particle cloud.
	var ring := ring_mesh(radius, 0.34, Color(1, 0.61, 0.16, 0.8))
	parent.add_child(ring)
	ring.add_to_group("ch02_ember_transient")
	ring.global_position = at + Vector3.UP * 0.16
	ring.scale = Vector3(0.035, 1.0, 0.035)
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3.ONE, 0.70).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring.material_override, "albedo_color:a", 0.0, 0.70)
	tween.chain().tween_callback(ring.queue_free)

static func ring_mesh(radius: float, width: float, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - width
	mesh.outer_radius = radius
	mesh.rings = 64
	mesh.ring_segments = 8
	node.mesh = mesh
	node.material_override = glow_mat(color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

static func glow_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	return mat

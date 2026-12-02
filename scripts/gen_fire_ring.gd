extends SceneTree
# 生成：fire_ring.tres（地面发光火圈网格）+ fire_ring_effect.tscn（火圈 + 火花粒子）

const R := 3.2          # 火圈主半径（呼应 4.25m 近身范围）
const TUBE := 0.32      # 圈管半径：比旧版更粗，火圈更夸张
const M := 72           # 主圈分段
const N := 14           # 管分段
const C_RED := Color(1.0, 0.26, 0.04)
const C_YEL := Color(1.0, 0.92, 0.48)
const C_BLUE := Color(0.12, 0.34, 1.0)

func _av(a: Dictionary, v: Vector3, n: Vector3, c: Color) -> int:
	a["verts"].append(v); a["norms"].append(n); a["cols"].append(c)
	return a["verts"].size() - 1

func _tri(a: Dictionary, ia: int, ib: int, ic: int, hint: Vector3) -> void:
	var nrm: Vector3 = (a["verts"][ib] - a["verts"][ia]).cross(a["verts"][ic] - a["verts"][ia])
	var idx: PackedInt32Array = a["idx"]
	if nrm.dot(hint) > 0.0:
		idx.append(ia); idx.append(ic); idx.append(ib)
	else:
		idx.append(ia); idx.append(ib); idx.append(ic)

func _new_a() -> Dictionary:
	return {"verts": PackedVector3Array(), "norms": PackedVector3Array(), "cols": PackedColorArray(), "idx": PackedInt32Array()}

func _arrs(a: Dictionary) -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = a["verts"]
	out[Mesh.ARRAY_NORMAL] = a["norms"]
	out[Mesh.ARRAY_COLOR] = a["cols"]
	out[Mesh.ARRAY_INDEX] = a["idx"]
	return out

func _build_ring_mesh() -> ArrayMesh:
	var a := _new_a()
	var grid := []
	for i in M + 1:
		var u := TAU * float(i) / float(M)
		var cu := cos(u); var su := sin(u)
		var row := PackedInt32Array()
		for j in N + 1:
			var v := TAU * float(j) / float(N)
			var cv := cos(v); var sv := sin(v)
			var rr := R + TUBE * cv
			var p := Vector3(rr * cu, TUBE * sv, rr * su)
			var nrm := Vector3(cv * cu, sv, cv * su).normalized()
			var t := sv * 0.5 + 0.5
			var col: Color
			if sv < -0.35:
				# 圈底压一层蓝紫火，呼应参考图里托住橙色火焰的蓝底
				col = C_BLUE.lerp(C_RED, clampf((sv + 1.0) / 0.65, 0.0, 1.0))
			else:
				col = C_RED.lerp(C_YEL, t)
			row.append(_av(a, p, nrm, col))
		grid.append(row)
	for i in M:
		var row0: PackedInt32Array = grid[i]
		var row1: PackedInt32Array = grid[i + 1]
		for j in N:
			var hint := Vector3(cos(TAU * (float(i) + 0.5) / float(M)), 0, sin(TAU * (float(i) + 0.5) / float(M)))
			var a0: int = row0[j]; var b0: int = row0[j + 1]
			var a1: int = row1[j]; var b1: int = row1[j + 1]
			_tri(a, a0, a1, b1, hint)
			_tri(a, a0, b1, b0, hint)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrs(a))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.12)
	mat.emission_energy_multiplier = 3.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.surface_set_material(0, mat)
	return m

func _build_effect_scene() -> PackedScene:
	var ring_mesh: ArrayMesh = load("res://assets/meshes/fire_ring.tres")
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.12)
	mat.emission_energy_multiplier = 3.4
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.resource_local_to_scene = true

	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	ring.mesh = ring_mesh
	ring.material_override = mat

	var glow_mat := StandardMaterial3D.new()
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow_mat.emission_enabled = true
	glow_mat.emission = C_BLUE
	glow_mat.emission_energy_multiplier = 2.4
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.resource_local_to_scene = true
	var glow := MeshInstance3D.new()
	glow.name = "GlowRing"
	glow.mesh = ring_mesh
	glow.scale = Vector3(1.07, 1.0, 1.07)
	glow.material_override = glow_mat

	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	var sm_blue := SphereMesh.new()
	sm_blue.radius = 0.055
	sm_blue.height = 0.11

	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.vertex_color_use_as_albedo = true
	pmat.emission_enabled = true
	pmat.emission = Color(1.0, 0.55, 0.12)
	pmat.emission_energy_multiplier = 3.6
	pmat.resource_local_to_scene = true

	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.vertex_color_use_as_albedo = true
	bmat.emission_enabled = true
	bmat.emission = C_BLUE
	bmat.emission_energy_multiplier = 3.0
	bmat.resource_local_to_scene = true

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3(0, 1, 0)
	pm.emission_ring_radius = R
	pm.emission_ring_height = 0.45
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 48.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 8.5
	pm.gravity = Vector3(0, -7.0, 0)
	pm.scale_min = 0.35
	pm.scale_max = 1.5
	pm.lifetime_randomness = 0.75
	var grad := Gradient.new()
	grad.add_point(0.0, Color(1.0, 0.98, 0.72, 1.0))
	grad.add_point(0.22, Color(1.0, 0.78, 0.22, 1.0))
	grad.add_point(0.58, Color(1.0, 0.24, 0.03, 0.95))
	grad.add_point(1.0, Color(0.45, 0.02, 0.0, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	pm.color_ramp = ramp

	var sparks := GPUParticles3D.new()
	sparks.name = "Sparks"
	sparks.amount = 120
	sparks.lifetime = 0.75
	sparks.one_shot = false
	sparks.explosiveness = 0.15
	sparks.randomness = 0.8
	sparks.emitting = true
	sparks.process_material = pm
	sparks.draw_pass_1 = sm
	sparks.material_override = pmat

	var bpm := ParticleProcessMaterial.new()
	bpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	bpm.emission_ring_axis = Vector3(0, 1, 0)
	bpm.emission_ring_radius = R
	bpm.emission_ring_height = 0.08
	bpm.direction = Vector3(0, 1, 0)
	bpm.spread = 26.0
	bpm.initial_velocity_min = 0.6
	bpm.initial_velocity_max = 1.8
	bpm.gravity = Vector3(0, -2.0, 0)
	bpm.scale_min = 0.4
	bpm.scale_max = 1.1
	bpm.lifetime_randomness = 0.6
	var bgrad := Gradient.new()
	bgrad.add_point(0.0, Color(0.55, 0.82, 1.0, 1.0))
	bgrad.add_point(0.45, Color(0.16, 0.32, 1.0, 0.9))
	bgrad.add_point(1.0, Color(0.06, 0.04, 0.35, 0.0))
	var bramp := GradientTexture1D.new()
	bramp.gradient = bgrad
	bpm.color_ramp = bramp

	var blue := GPUParticles3D.new()
	blue.name = "BlueSparks"
	blue.amount = 42
	blue.lifetime = 0.5
	blue.one_shot = false
	blue.explosiveness = 0.1
	blue.randomness = 0.7
	blue.emitting = true
	blue.process_material = bpm
	blue.draw_pass_1 = sm_blue
	blue.material_override = bmat

	var light := OmniLight3D.new()
	light.name = "CoreLight"
	light.light_color = Color(1.0, 0.45, 0.15)
	light.light_energy = 4.0
	light.omni_range = 10.0
	light.position = Vector3(0, 0.6, 0)

	var root := Node3D.new()
	root.name = "FireRingEffect"
	root.script = load("res://scripts/fire_ring_effect.gd")
	root.add_child(ring)
	root.add_child(glow)
	root.add_child(sparks)
	root.add_child(blue)
	root.add_child(light)
	# 保持节点树顺序正确
	ring.owner = root
	glow.owner = root
	sparks.owner = root
	blue.owner = root
	light.owner = root

	var scn := PackedScene.new()
	var err := scn.pack(root)
	print("PACK err=", err)
	return scn

func _initialize() -> void:
	var ring_mesh := _build_ring_mesh()
	var e1 := ResourceSaver.save(ring_mesh, "res://assets/meshes/fire_ring.tres")
	print("RING_SAVE err=", e1)
	var scn := _build_effect_scene()
	var e2 := ResourceSaver.save(scn, "res://scenes/fire_ring_effect.tscn")
	print("EFFECT_SAVE err=", e2)
	quit()

extends RefCounted
## Food folk used by the Christmas stage audience.

const MeshBatch := preload("res://scripts/town_stage_mesh_batch.gd")
const WOOD := Color("573327")
const CREAM := Color("ffedcf")
const INK := Color("332022")
const GOLD := Color("cca059")

var _materials: Dictionary = {}
var _cube := BoxMesh.new()
var _round := SphereMesh.new()
var _cone := CylinderMesh.new()
var _disc := CylinderMesh.new()
var _wedge := CylinderMesh.new()


func _init() -> void:
	_cube.size = Vector3.ONE
	_round.radius = 0.5
	_round.height = 1.0
	_round.radial_segments = 12
	_round.rings = 6
	_cone.top_radius = 0.0
	_cone.bottom_radius = 0.5
	_cone.height = 1.0
	_cone.radial_segments = 10
	_disc.top_radius = 0.5
	_disc.bottom_radius = 0.5
	_disc.height = 1.0
	_disc.radial_segments = 10
	_wedge.radial_segments = 3
	_wedge.rings = 0
	_wedge.top_radius = 0.5
	_wedge.bottom_radius = 0.5
	_wedge.height = 1.0


func _part(root: Node3D, mesh: Mesh, at: Vector3, dimensions: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var key := Vector2i(color.to_rgba32(), int(glow))
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.86
		if glow:
			material.emission_enabled = true
			material.emission = color
			material.emission_energy_multiplier = 0.42
		_materials[key] = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _materials[key]
	part.position = at
	part.scale = dimensions
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(part)
	return part


func _box(root: Node3D, at: Vector3, dimensions: Vector3, color: Color, glow := false) -> MeshInstance3D:
	return _part(root, _cube, at, dimensions, color, glow)


func _ball(root: Node3D, at: Vector3, dimensions: Vector3, color: Color) -> MeshInstance3D:
	return _part(root, _round, at, dimensions, color)


func build_resident(index: int, height: float, skin: Color, accent: Color) -> Node3D:
	var guest := Node3D.new()
	var shape := index % 8
	var body: Vector3 = [Vector3(.94,.96,.64), Vector3(.82,1.04,.72), Vector3(.95,.71,.73),
			Vector3(.78,1.17,.63), Vector3(.88,.97,.80), Vector3(.80,.95,.69),
			Vector3(1.03,.77,.63), Vector3(.80,.83,.75)][shape]
	var face_z: float = body.z * 0.45
	match shape:
		0: # Loaf with scoring cuts.
			_box(guest, Vector3(0,.59,0), body * Vector3(.91,.72,.90), skin)
			_ball(guest, Vector3(0,.88,0), body * Vector3(1,.67,1), skin.lightened(.08))
			for x: float in [-.19, .0, .19]:
				_box(guest, Vector3(x,1.04,.23), Vector3(.045,.18,.08), CREAM).rotation.z = -.57
		1: # Pear with a long stem and leaf.
			_ball(guest, Vector3(0,.62,0), body, skin)
			_ball(guest, Vector3(0,.98,0), Vector3(.58,.58,.54), skin)
			_box(guest, Vector3(0,1.32,0), Vector3(.08,.25,.08), WOOD).rotation.z = -.24
			_ball(guest, Vector3(.17,1.37,0), Vector3(.32,.08,.15), Color("61805b")).rotation.z = .31
		2: # Muffin wrapper and scalloped crown.
			_part(guest, _disc, Vector3(0,.49,0), Vector3(.76,.59,.70), accent.darkened(.18))
			_ball(guest, Vector3(0,.94,0), Vector3(1.01,.55,.78), skin)
			for x: float in [-.25, .03, .27]:
				_ball(guest, Vector3(x,1.13,.17), Vector3.ONE * .15, CREAM)
		3: # Tall jar, cap and paper label.
			_part(guest, _disc, Vector3(0,.74,0), body, skin)
			_part(guest, _disc, Vector3(0,1.34,0), Vector3(.84,.16,.69), accent)
			_box(guest, Vector3(0,.50,face_z), Vector3(.46,.25,.05), CREAM)
		4: # Teapot with a spout and a lid knob.
			_ball(guest, Vector3(0,.72,0), body, skin)
			_part(guest, _disc, Vector3(0,1.19,0), Vector3(.63,.12,.59), accent)
			_ball(guest, Vector3(0,1.32,0), Vector3.ONE * .16, GOLD)
			_part(guest, _cone, Vector3(.52,.82,0), Vector3(.24,.45,.25), skin).rotation.z = -1.08
		5: # Chestnut with pointed top and pale bib.
			_ball(guest, Vector3(0,.71,0), body, skin)
			_part(guest, _cone, Vector3(0,1.13,0), Vector3(.46,.48,.48), skin)
			_ball(guest, Vector3(0,.47,.21), Vector3(.65,.47,.34), CREAM)
		6: # Cheese wedge with dimples.
			_part(guest, _wedge, Vector3(0,.59,0), body, skin).rotation.y = PI
			for point: Vector2 in [Vector2(-.29,.46), Vector2(.23,.46), Vector2(-.36,.70)]:
				_ball(guest, Vector3(point.x,point.y,face_z), Vector3(.11,.09,.028), skin.darkened(.31))
		7: # Folded dumpling with pinched ridges.
			_ball(guest, Vector3(0,.65,0), body, skin)
			for i in 5:
				var x := (i - 2) * .125
				_ball(guest, Vector3(x,1.04 - absf(x) * .36,0), Vector3(.16,.25,.28), skin.lightened(.10))

	var face_y: float = [.77, .83, .90, .92, .81, .82, .70, .76][shape]
	for side: float in [-1.0, 1.0]:
		_ball(guest, Vector3(side * .15,face_y,face_z), Vector3(.078,.115,.085), INK)
		_ball(guest, Vector3(side * .15 - .014,face_y + .024,face_z + .038), Vector3.ONE * .023, CREAM)
		_ball(guest, Vector3(side * .25,face_y - .09,face_z - .01), Vector3(.095,.048,.058), skin.lerp(Color("e08477"),.48))
		_ball(guest, Vector3(side * (body.x * .52),.58,.03), Vector3(.24,.26,.22), skin.darkened(.08))
		var foot := _ball(guest, Vector3(side * .22,.13,.09), Vector3(.30,.24,.44), accent.darkened(.24))
		foot.name = "LeftFoot" if side < 0 else "RightFoot"
	_ball(guest, Vector3(0,face_y - .115,face_z + .026), Vector3(.089,.042,.047), INK)
	match index:
		0, 4, 8, 12:
			_box(guest, Vector3(.18,.46,face_z + .055), Vector3(.16,.22,.08), accent).rotation.z = .16
			_ball(guest, Vector3(0,.51,face_z), Vector3(.52,.13,.14), accent)
		1, 5, 9, 13:
			_box(guest, Vector3(-.36,.39,.30), Vector3(.25,.30,.17), accent).rotation.z = -.22
			_box(guest, Vector3(-.36,.39,.40), Vector3(.16,.04,.02), GOLD).rotation.z = -.22
		2, 6, 10, 14:
			_part(guest, _disc, Vector3(-.37,.34,.29), Vector3(.23,.10,.23), WOOD)
			_box(guest, Vector3(-.37,.43,.29), Vector3(.14,.14,.14), accent.lightened(.39), true)
			_ball(guest, Vector3(-.37,.53,.29), Vector3(.21,.095,.21), GOLD)
		_:
			_ball(guest, Vector3(0,.42,face_z), Vector3(.57,.31,.17), accent)
			_box(guest, Vector3(.14,.47,face_z + .087), Vector3(.13,.11,.03), GOLD)

	if index >= 8:
		var top: float = [1.19, 1.19, 1.23, 1.42, 1.41, 1.36, .93, 1.15][shape]
		if shape % 2 == 0:
			_part(guest, _disc, Vector3(.13,top,0), Vector3(.47,.075,.41), accent.darkened(.28)).rotation.z = -.18
			_ball(guest, Vector3(.15,top + .08,0), Vector3(.38,.21,.34), accent).rotation.z = -.18
		else:
			_ball(guest, Vector3(-.32,face_y + .15,.17), Vector3(.16,.20,.16), accent)
			_ball(guest, Vector3(.32,face_y + .15,.17), Vector3(.16,.20,.16), accent)
	guest.scale = Vector3.ONE * (height / 1.35)
	var still_parts: Array[MeshInstance3D] = []
	for part in guest.get_children():
		if part.name not in [&"LeftFoot", &"RightFoot"]:
			still_parts.append(part)
	MeshBatch.combine(guest, still_parts, "Costume")
	guest.get_node("Costume").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return guest

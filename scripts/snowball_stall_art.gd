extends RefCounted
## Shared materials and meshes for the Ferris wheel's wooden snowball stall.

const OAK := preload("res://assets/town_props/stage/Winds_Christmas_Stage_oak.png")
const UI_FONT := preload("res://assets/ui/arcane_ui_font.tres")
const SIDES := 24

var _wood: StandardMaterial3D
var _inner_wood: StandardMaterial3D
var _brass: StandardMaterial3D
var _iron: StandardMaterial3D
var _snow: StandardMaterial3D
var _packed: StandardMaterial3D
var _canvas: StandardMaterial3D
var _light: StandardMaterial3D
var _rivet_mesh := SphereMesh.new()


func _init() -> void:
	_wood = _material("Oak staves", "a27c5b")
	_wood.albedo_texture = OAK
	_wood.vertex_color_use_as_albedo = true
	_wood.roughness = 0.87
	_wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_inner_wood = _material("Smooth inner oak", "79614e")
	_inner_wood.albedo_texture = OAK
	_inner_wood.texture_filter = _wood.texture_filter
	_brass = _material("Aged copper", "bb884c", 0.46)
	_iron = _material("Patinated iron", "4c494b", 0.32)
	_snow = _material("Snow crust", "c9dbdf")
	_packed = _material("Brushed snow", "cad6db")
	_packed.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_packed.vertex_color_use_as_albedo = true
	_canvas = _material("Oxblood dyed wood", "693a39")
	_light = _material("Lantern glass", "ffd493")
	_light.emission_enabled = true
	_light.emission = Color("ffab50")
	_light.emission_energy_multiplier = 1.45
	_rivet_mesh.radius = 0.028
	_rivet_mesh.height = 0.056
	_rivet_mesh.radial_segments = 8
	_rivet_mesh.rings = 4


func build_lane(lane: Node3D, target_x: Array, depth: Array) -> void:
	# A low, scalloped edge keeps snow visually connected to the surrounding field.
	var floor := SurfaceTool.new()
	floor.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(0, 0.035, -3.10)
	for i in 36:
		var a := _lane_edge(float(i) / 36.0 * TAU)
		var b := _lane_edge(float(i + 1) / 36.0 * TAU)
		var inside_a := center.lerp(a, 0.76)
		var inside_b := center.lerp(b, 0.76)
		for point: Vector3 in [center, inside_a, inside_b, inside_a, a, b, inside_a, b, inside_b]:
			floor.set_normal(Vector3.UP)
			floor.set_color(Color(1, 1, 1, 0.68 if point != a and point != b else 0.0))
			floor.add_vertex(point)
	_piece(lane, floor.commit(), _packed, Vector3.ZERO, "PackedSnowLane").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in target_x.size():
		var end := Vector3(target_x[i], 0.047, -depth[i] + 0.38)
		_draw_track(lane, end, i)
	for side: float in [-1, 1]:
		var rail_x := side * 3.83
		var posts := [Vector3(rail_x + side * 0.26, 0, 0.93), Vector3(rail_x, 0, -1.60),
			Vector3(rail_x, 0, -4.44), Vector3(rail_x - side * 0.14, 0, -7.06)]
		for at: Vector3 in posts:
			_post(lane, at, 0.49)
		for i in range(posts.size() - 1):
			var a: Vector3 = posts[i]
			var b: Vector3 = posts[i + 1]
			_rail(lane, a, b, 0.19)
			_drift(lane, a.lerp(b, 0.38) + Vector3.UP * .05, Vector3(.23, .12, .65))
	_lantern(lane, Vector3(-3.78, 0.51, 0.92), 1.8)
	_lantern(lane, Vector3(3.68, 0.51, -7.06), 1.25)
	for side: float in [-1, 1]:
		_box(lane, Vector3(side * .33, 0.091, .37), Vector3(.10, .115, .42), _wood).rotation.y = -side * .25
	_cylinder(lane, Vector3(0, 0.031, .018), .27, .31, .025, _wood)


func _lane_edge(angle: float) -> Vector3:
	var x := cos(angle)
	var z := sin(angle)
	var noise := 1.0 + 0.045 * sin(angle * 7.0) + 0.027 * cos(angle * 13.0)
	return Vector3(signf(x) * pow(absf(x), 0.42) * 3.95 * noise,
		0.008, signf(z) * pow(absf(z), 0.52) * 4.30 * noise - 3.14)


func _draw_track(lane: Node3D, end: Vector3, index: int) -> void:
	var material := _material("Pressed snow line", "9bb9c2")
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 17:
		var start := (j + 0.10) / 17.0
		var finish := (j + 0.85) / 17.0
		var a := _track_point(end, start, index)
		var b := _track_point(end, finish, index)
		var width := .025 + .014 * sin(start * PI)
		for point: Vector3 in [a + Vector3.LEFT * width, b + Vector3.LEFT * width,
				b + Vector3.RIGHT * width, a + Vector3.LEFT * width,
				b + Vector3.RIGHT * width, a + Vector3.RIGHT * width]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(point)
	_piece(lane, surface.commit(), material, Vector3.ZERO, "SnowballTrace")


func _track_point(end: Vector3, t: float, index: int) -> Vector3:
	return Vector3(end.x * t * (0.72 + 0.28 * t) + (index - 1) * sin(t * PI) * .18,
		0.044 - absf(end.x) * t * .002, lerpf(-.53, end.z, t))


func build_bucket(bucket: Node3D, radius: float, index: int) -> Node3D:
	# Steel stays on the cradle. The hollow barrel leans forward on its own axis.
	for side: float in [-1, 1]:
		var runner := _box(bucket, Vector3(side * radius * .80, .12, -.46),
			Vector3(.15, .24, radius * 1.88), _wood)
		runner.rotation.z = side * .10
		_box(bucket, Vector3(side * radius * .79, .32, -.33), Vector3(.15,.50,.17), _wood).rotation.x = -.42
		_piece(bucket, _rivet_mesh, _iron, Vector3(side * radius * .81,.36,-.233))
	_box(bucket, Vector3(0, .16, -.06), Vector3(1.65 * radius,.22,.16), _wood)
	var shell := Node3D.new()
	shell.name = "HollowOakBarrel"
	shell.position = Vector3(0, .40 + radius * .21, -.45)
	shell.rotation = Vector3(1.03, (index - 1) * .11, 0)
	bucket.add_child(shell)
	var height := 1.12 * radius
	# Each stave owns a subtly different color and a narrow engraved edge.
	var profile := [Vector2(radius * .66,-height*.60), Vector2(radius*.74,-height*.46),
		Vector2(radius*.88,-height*.08), Vector2(radius*.95,height*.39),
		Vector2(radius*.915,height*.56), Vector2(radius*.802,height*.56),
		Vector2(radius*.80,height*.38), Vector2(radius*.73,-height*.07),
		Vector2(radius*.62,-height*.51)]
	_lathe(shell, profile.slice(0, 5), _wood, true)
	_lathe(shell, profile.slice(4), _inner_wood)
	_cylinder(shell, Vector3(0,-height*.51,0),radius*.655,radius*.655,.075,_inner_wood)
	for band: Vector2 in [Vector2(radius*.772, -height*.38), Vector2(radius*.949, height*.35)]:
		var w := .058 if band.y < 0 else .086
		_lathe(shell, [Vector2(band.x,band.y-w),Vector2(band.x+.018,band.y-w+.012),
			Vector2(band.x+.018,band.y+w-.012), Vector2(band.x,band.y+w)], _brass)
		_rivets(shell, band.x+.023, band.y, 10, index*.16)
	_snow_rim(shell, radius, height)
	_snowflake(bucket, Vector3(0,.222,.035), .104)

	var hanger := Node3D.new()
	hanger.name = "BellPivot"
	hanger.position = Vector3(-radius*.99, .66+radius*.31, -.02)
	bucket.add_child(hanger)
	_rod(bucket, hanger.position + Vector3(.17,.13,-.12), hanger.position, .026, _iron)
	_rod(hanger, Vector3.ZERO, Vector3(0,-.11,0),.018,_brass)
	_cylinder(hanger, Vector3(0,-.19,0),.052,.108,.167,_brass)
	_cylinder(hanger, Vector3(0,-.273,0),.113,.112,.025,_brass)
	_piece(hanger, _rivet_mesh, _iron, Vector3(0,-.293,0))
	return hanger


func _lathe(parent: Node3D, profile: Array, material: Material, staves := false) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		var a := TAU * i / SIDES
		var b := TAU * (i + 1) / SIDES
		var tone := Color.WHITE
		if staves:
			tone = Color(1, 1, 1) * (0.85 + .16 * sin(i * 2.33))
			tone.a = 1.0
		var rungs := [a,a+.007,b-.007,b] if staves else [a,b]
		for sector in range(rungs.size() - 1):
			var low: float = rungs[sector]
			var high: float = rungs[sector+1]
			var ridge := -.011 if staves and sector != 1 else 0.0
			for j in range(profile.size()-1):
				var first: Vector2 = profile[j]
				var second: Vector2 = profile[j+1]
				var coords := [
					Vector2(low,0),Vector2(high,0),Vector2(high,1),
					Vector2(low,0),Vector2(high,1),Vector2(low,1)]
				for coord: Vector2 in coords:
					var ring := first.lerp(second,coord.y)
					var r := ring.x + ridge
					mesh.set_uv(Vector2(coord.x/TAU*3., ring.y*1.45))
					mesh.set_color(tone)
					mesh.add_vertex(Vector3(cos(coord.x)*r,ring.y,sin(coord.x)*r))
	mesh.generate_normals()
	_piece(parent, mesh.commit(),material,Vector3.ZERO)


func _rivets(parent: Node3D, r: float, y: float, count: int, phase: float) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _rivet_mesh
	multi.instance_count = count
	for i in count:
		var a := phase + TAU * i / count
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(r*cos(a),y,r*sin(a))))
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = multi
	batch.material_override = _iron
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(batch)


func _snow_rim(parent: Node3D, r: float, h: float) -> void:
	for i in 5:
		var a := -2.88 + i * .24
		var at := Vector3(cos(a)*r*.89,h*.56+.017,sin(a)*r*.89)
		var snow := _drift(parent,at,Vector3(.14,.035+(i%3)*.007,.063))
		snow.rotation.y = -a + PI * .5


func build_counter(parent: Node3D) -> void:
	_box(parent, Vector3(0,.46,0), Vector3(1.48,.84,.56), _wood)
	for i in 5:
		var x := (i-2)*.235
		_box(parent, Vector3(x,.43,.295), Vector3(.208,.68,.052), _wood)
	for side: float in [-1,1]:
		_post(parent,Vector3(side*.69,0,.30),.89)
		_post(parent,Vector3(side*.64,0,-.43),1.99)
		_box(parent,Vector3(side*.65,1.34,-.31),Vector3(.097,.58,.092),_wood).rotation.x = -side*.20
	_box(parent, Vector3(0,.91,0.04), Vector3(1.73,.105,.84), _wood)
	_box(parent, Vector3(0,.982,0.05), Vector3(1.64,.043,.74), _wood)
	_box(parent, Vector3(0,.59,.347), Vector3(1.16,.29,.065), _canvas)
	_label(parent, Vector3(0,.59,.388),"摩天轮售票",.0058)
	for i in 7:
		var tile := _box(parent,Vector3((i-3)*.254,2.03,-.19),Vector3(.242,.128,.92),_canvas)
		tile.rotation.x = -.27
		_drift(parent,Vector3((i-3)*.243,2.14,-.29),Vector3(.16,.063,.32))
	_box(parent,Vector3(0,1.936,.263),Vector3(1.79,.105,.11),_wood)
	_lantern(parent,Vector3(-.60,1.011,.215),1.1)
	for i in 3:
		_box(parent,Vector3(.34+i*.035,1.014+i*.008,.19),Vector3(.23,.012,.125),
			_material("Ticket paper","d7c9a5")).rotation.y = .16 + i*.09


func build_sign(parent: Node3D) -> void:
	for side: float in [-1,1]:
		_post(parent,Vector3(side*.46,0,0),.91)
	_box(parent,Vector3(0,.76,0),Vector3(1.18,.34,.12),_wood)
	_box(parent,Vector3(0,.76,.066),Vector3(1.04,.25,.027),_canvas)
	for side: float in [-1,1]:
		_piece(parent,_rivet_mesh,_brass,Vector3(side*.475,.76,.086))
	_label(parent,Vector3(0,.76,.088),"雪球滚桶",.0056)
	_snowflake(parent,Vector3(0,1.00,.029),.082)


func _snowflake(parent: Node3D, center: Vector3, size: float) -> void:
	for i in 6:
		var angle := i * TAU / 6.
		var direction := Vector3(sin(angle),cos(angle),0)
		var tip := center + direction * size
		_rod(parent,center,tip,.008,_brass)
		for side: float in [-1,1]:
			var prong := direction.rotated(Vector3.BACK,side*.68)*.31*size
			_rod(parent,center+direction*.56*size,center+direction*.56*size+prong,.006,_brass)


func reward_label(bucket: Node3D, radius: float) -> Label3D:
	var clear_at := Vector3(radius*.59,.28,.025)
	_box(bucket, clear_at, Vector3(.56,.22,.061),_canvas)
	return _label(bucket, clear_at + Vector3(0,0,.037),"",.0046)


func _label(parent: Node3D, at: Vector3, value: String, size: float) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.text = value
	label.font = UI_FONT
	label.font_size = 48
	label.pixel_size = size * .75
	label.outline_size = 4
	label.modulate = Color("fff0c5")
	label.outline_modulate = Color("3f2720")
	parent.add_child(label)
	return label


func _post(parent: Node3D, at: Vector3, h: float) -> void:
	_box(parent, at + Vector3.UP * h*.47,Vector3(.16,h,.16),_wood)
	_box(parent, at + Vector3.UP * h*.79,Vector3(.182,.042,.182),_iron)
	_drift(parent, at + Vector3.UP * h,Vector3(.095,.045,.093))


func _rail(parent: Node3D, a: Vector3, b: Vector3, h: float) -> void:
	var center := a.lerp(b,.5)
	var direction := b-a
	var span := _box(parent, center + Vector3.UP*(h+.032),Vector3(.11,.158,direction.length()),_wood)
	span.rotation.y = atan2(direction.x,direction.z)
	var trim := _box(parent, center + Vector3.UP*(h+.117),Vector3(.127,.036,direction.length()),_wood)
	trim.rotation.y = span.rotation.y


func _lantern(parent: Node3D, at: Vector3, strength: float) -> void:
	_box(parent,at+Vector3.UP*.04,Vector3(.235,.08,.235),_iron)
	_box(parent,at+Vector3.UP*.195,Vector3(.151,.239,.151),_light)
	for x: float in [-.089,.089]:
		for z: float in [-.089,.089]:
			_box(parent,at+Vector3(x,.195,z),Vector3(.023,.266,.023),_iron)
	_cylinder(parent,at+Vector3.UP*.355,.049,.169,.125,_iron)
	_piece(parent,_rivet_mesh,_brass,at+Vector3.UP*.426)
	var glow := OmniLight3D.new()
	glow.position = at + Vector3.UP*.19
	glow.light_color = Color("ffc186")
	glow.light_energy = strength
	glow.omni_range = 3.3
	parent.add_child(glow)


func _rod(parent: Node3D, start: Vector3, end: Vector3, radius: float, material: Material) -> void:
	var rod := _cylinder(parent,start.lerp(end,.5),radius,radius,start.distance_to(end),material)
	rod.quaternion = Quaternion(Vector3.UP,(end-start).normalized())


func _drift(parent: Node3D, at: Vector3, scales: Vector3) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.
	mesh.height = 2.
	mesh.radial_segments = 12
	mesh.rings = 6
	var piece := _piece(parent,mesh,_snow,at)
	piece.scale = scales
	return piece


func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _piece(parent,mesh,material,at)


func _cylinder(parent: Node3D, at: Vector3, top: float, base: float, height: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = base
	mesh.height = height
	mesh.radial_segments = 16
	return _piece(parent,mesh,material,at)


func _piece(parent: Node3D, mesh: Mesh, material: Material, at: Vector3,
		node_name := "CarvedTimber") -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = node_name
	piece.mesh = mesh
	piece.material_override = material
	piece.position = at
	parent.add_child(piece)
	return piece


func _material(name: String, color: String, metal := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = name
	material.albedo_color = Color(color)
	material.metallic = metal
	material.roughness = .83 - metal * .6
	return material

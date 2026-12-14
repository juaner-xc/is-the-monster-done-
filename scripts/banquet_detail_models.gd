extends RefCounted
## Visual-only artisan props. Geometry is combined by material; interaction roots stay unchanged.
var walnut := mat("67422d",0.0,0.55)
var edge := mat("9c6943",0.0,0.48)
var dark := mat("382923",0.0,0.79)
var bronze := mat("8d693d",0.72,0.39)
var gold := mat("d6b577",0.64,0.28)
var steel := mat("a8aeb1",0.85,0.28)
var iron := mat("3d4249",0.68,0.58)
var velvet := mat("6d2939",0.0,0.91)
var seam := mat("b47c60",0.0,0.85)
var paper := mat("dec8a2",0.0,0.92)
var wax := mat("812d32",0.0,0.63)
var stone := mat("656064",0.0,0.85)
var crystal := mat("3e8186",0.42,0.26)
var ember := mat("ffac50",0.18,0.32,1.2)
var frost := mat("83d5ed",0.16,0.31,0.7)
var black := mat("241c24",0.0,0.95)
var batches: Dictionary = {}
var repeated_meshes: Dictionary = {}
var artisan_scenes: Dictionary = {}

static func mat(hex: String, metal: float, rough: float, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.metallic = metal
	m.roughness = rough
	if glow > 0:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = glow
	return m

func add(mesh: Mesh, material: Material, at: Vector3, rot := Vector3.ZERO, scale_ := Vector3.ONE) -> void:
	if not batches.has(material):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(material)
		batches[material] = st
	var tool: SurfaceTool = batches[material]
	tool.append_from(mesh,0,Transform3D(Basis.from_euler(rot).scaled_local(scale_),at))

func box(at: Vector3, size: Vector3, m: Material, rot := Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	add(mesh,m,at,rot)

func ball(at: Vector3, size: Vector3, m: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 16
	mesh.rings = 8
	add(mesh,m,at,Vector3.ZERO,size)

func cyl(at: Vector3, height: float, radius: float, m: Material, rot := Vector3.ZERO, bottom := -1.0, segments := 24) -> void:
	var mesh := CylinderMesh.new()
	mesh.height = height
	mesh.top_radius = radius
	mesh.bottom_radius = radius if bottom < 0 else bottom
	mesh.radial_segments = segments
	mesh.rings = 1
	add(mesh,m,at,rot)

func hoop(at: Vector3, radius: float, thick: float, m: Material, rot := Vector3.ZERO) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius-thick
	mesh.outer_radius = radius+thick
	mesh.rings = 48
	mesh.ring_segments = 8
	add(mesh,m,at,rot)

func rod(a: Vector3,b: Vector3,r: float,m: Material) -> void:
	var v := b-a
	if v.length() < 0.0001: return
	var mesh := CylinderMesh.new()
	mesh.height = v.length()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.radial_segments = 10
	var orientation := Basis(Quaternion(Vector3.UP,v.normalized()))
	add(mesh,m,(a+b)*0.5,orientation.get_euler())

func lathe(profile: PackedVector2Array, m: Material, at: Vector3, sides := 64) -> void:
	# profile.x = radius, profile.y = height; all profiles bottom to top.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for j in range(profile.size()-1):
		for i in sides:
			var a := TAU*i/sides
			var b := TAU*(i+1)/sides
			var p := profile[j]
			var q := profile[j+1]
			var v0 := Vector3(p.x*cos(a),p.y,p.x*sin(a))
			var v1 := Vector3(p.x*cos(b),p.y,p.x*sin(b))
			var v2 := Vector3(q.x*cos(a),q.y,q.x*sin(a))
			var v3 := Vector3(q.x*cos(b),q.y,q.x*sin(b))
			for v in [v0,v1,v2,v1,v3,v2]: st.add_vertex(v)
	st.generate_normals()
	st.index()
	add(st.commit(),m,at)

func finish(parent: Node3D, label: String) -> MeshInstance3D:
	var combined := ArrayMesh.new()
	for tool in batches.values(): tool.commit(combined)
	batches.clear()
	var visual := MeshInstance3D.new()
	visual.name = label
	visual.mesh = combined
	parent.add_child(visual)
	return visual

func turned_leg(at: Vector3, height: float, r: float) -> void:
	lathe(PackedVector2Array([Vector2(0,0),Vector2(r*1.42,0),Vector2(r*1.42,.07*height),Vector2(r,.11*height),Vector2(r*.58,.20*height),Vector2(r*.82,.34*height),Vector2(r*.93,.48*height),Vector2(r*.55,.66*height),Vector2(r*.77,.80*height),Vector2(r*1.23,.91*height),Vector2(r*1.23,height),Vector2(0,height)]),walnut,at,24)
	for y in [.1,.85,.94]: hoop(at+Vector3.UP*height*y,r*(1.10 if y>.8 else .9),.007,bronze)

func book(at: Vector3, width: float, depth: float, color: Material, angle := 0.0) -> void:
	var rot := Vector3(0,angle,0)
	box(at,Vector3(width,.075,depth),paper,rot)
	for y in [-.043,.043]: box(at+Vector3.UP*y,Vector3(width+.035,.024,depth+.035),color,rot)
	var shift := Basis.from_euler(rot)*Vector3(-width*.47,0,0)
	box(at+shift,Vector3(.05,.12,depth+.03),color,rot)
	for z in [-.29,.29]:
		box(at+Basis.from_euler(rot)*Vector3(-width*.46,.061,depth*z),Vector3(.048,.012,.028),gold,rot)

func chair(parent: Node3D) -> void:
	if attach_artisan(parent, "chair", "CarvedWalnutChair"): return
	if attach_cached(parent,"CarvedWalnutChair"): return
	# Original seat height 0.57 and footprint 0.9 m; back toward +X.
	box(Vector3(0,.46,0),Vector3(.88,.11,.88),walnut)
	box(Vector3(0,.528,0),Vector3(.80,.075,.80),velvet)
	for z in [-.405,.405]: box(Vector3(0,.55,z),Vector3(.77,.018,.018),seam)
	for x in [-.405,.405]: box(Vector3(x,.55,0),Vector3(.018,.018,.77),seam)
	for x in [-.34,.34]:
		for z in [-.34,.34]: turned_leg(Vector3(x,0,z),.43,.068)
	for z in [-.34,.34]:
		box(Vector3(0,.23,z),Vector3(.69,.045,.045),edge)
		turned_leg(Vector3(.36,.52,z),.72,.052)
		ball(Vector3(.36,1.27,z),Vector3(.14,.16,.14),gold)
	box(Vector3(.36,.89,0),Vector3(.12,.49,.68),walnut)
	box(Vector3(.29,.89,0),Vector3(.045,.39,.58),velvet)
	for z in [-.32,.32]: box(Vector3(.265,.9,z),Vector3(.02,.47,.026),gold)
	for y in [.67,1.13]: box(Vector3(.265,y,0),Vector3(.02,.025,.65),gold)
	for z in [-.22,0,.22]:
		for y in [.78,.99]: ball(Vector3(.258,y,z),Vector3(.025,.036,.036),bronze)
	var center := Vector3(.35,1.18,0)
	for i in 12:
		var a := PI*i/12.0
		var b := PI*(i+1)/12.0
		rod(center+Vector3(0,sin(a)*.13,cos(a)*.32),center+Vector3(0,sin(b)*.13,cos(b)*.32),.027,gold)
	ball(center+Vector3(0,.13,0),Vector3(.12,.12,.12),gold)
	repeated_meshes["CarvedWalnutChair"] = finish(parent,"CarvedWalnutChair").mesh

func table_trim(parent: Node3D) -> void:
	if attach_artisan(parent, "table_trim", "CarvedTableInlay"): return
	for side in [-1.0,1.0]:
		for z in [-9.8,-4.2,2.8,10.8]: turned_leg(Vector3(side*1.43,0,z),.85,.13)
		for z in range(-10,12):
			box(Vector3(side*1.86,.96,float(z)),Vector3(.018,.075,.85),edge)
			box(Vector3(side*1.87,.96,float(z)),Vector3(.018,.047,.047),gold,Vector3(PI/4,0,0))
		for z in [-9.6,-6.6,-3.6,-.6,2.4,5.4,8.4,11.4]:
			box(Vector3(side*.50,1.133,z),Vector3(.06,.012,.09),gold,Vector3(0,PI/4,0))
	for z in [-9.94,11.94]:
		box(Vector3(0,.96,z),Vector3(3.68,.092,.035),edge)
		for x in [-1.3,-.65,0,.65,1.3]: box(Vector3(x,.96,z+signf(z)*.023),Vector3(.052,.052,.015),gold,Vector3(0,0,PI/4))
	finish(parent,"CarvedTableInlay")

func cloche(parent: MeshInstance3D) -> void:
	# Keep exact motion root; bell extends upward from the original plate surface.
	parent.mesh = null
	if attach_artisan(parent, "cloche", "EngravedSilverCloche"): return
	if attach_cached(parent,"EngravedSilverCloche"): return
	lathe(PackedVector2Array([Vector2(.0,0.014),Vector2(.345,.014),Vector2(.354,.028),Vector2(.347,.052),Vector2(.318,.060),Vector2(.303,.12),Vector2(.278,.183),Vector2(.235,.24),Vector2(.184,.292),Vector2(.113,.333),Vector2(.049,.344),Vector2(0,.346)]),steel,Vector3.ZERO)
	for y in [.029,.065]: hoop(Vector3(0,y,0),.349 if y<.05 else .318,.009,gold)
	for i in 16:
		var a := TAU*i/16.0
		var points := [Vector3(.322*cos(a),.075,.322*sin(a)),Vector3(.291*cos(a),.16,.291*sin(a)),Vector3(.236*cos(a),.244,.236*sin(a)),Vector3(.15*cos(a),.306,.15*sin(a))]
		for j in 3: rod(points[j],points[j+1],.0035,bronze)
		ball(Vector3(.335*cos(a),.043,.335*sin(a)),Vector3(.019,.019,.019),gold)
	cyl(Vector3(0,.355,0),.027,.068,gold)
	hoop(Vector3(0,.41,0),.053,.012,gold,Vector3(PI/2,0,0))
	repeated_meshes["EngravedSilverCloche"] = finish(parent,"EngravedSilverCloche").mesh

func cabinet_base(width: float, depth: float) -> void:
	for x in [-1.0,1.0]:
		for z in [-1.0,1.0]: turned_leg(Vector3(x*(width*.5-.13),0,z*(depth*.5-.13)),.82,.078)
	box(Vector3(0,.81,0),Vector3(width,.15,depth),dark)
	box(Vector3(0,.94,0),Vector3(width+.07,.12,depth+.07),walnut)
	box(Vector3(0,1.004,0),Vector3(width+.08,.018,depth+.08),edge)
	for z in [-depth*.5,depth*.5]:
		box(Vector3(0,.79,z),Vector3(width-.11,.13,.025),walnut)
		for x in [-width*.32,0,width*.32]: ball(Vector3(x,.8,z+signf(z)*.018),Vector3(.047,.047,.025),gold)

func station(parent: Node3D, id: String) -> void:
	if attach_artisan(parent, id, "Artisan_" + id): return
	cabinet_base(1.65,1.0)
	match id:
		"history":
			# Archive cabinet with individually bound registers and four parchment folders.
			box(Vector3(0,1.39,-.38),Vector3(1.56,.77,.20),walnut)
			for x in [-.76,.76]: box(Vector3(x,1.42,-.27),Vector3(.06,.86,.16),gold)
			for y in [1.09,1.51,1.79]: box(Vector3(0,y,-.31),Vector3(1.57,.065,.31),edge)
			for i in 8:
				var x := -.65+i*.18
				box(Vector3(x,1.31,-.20),Vector3(.14,.34,.12),[velvet,dark,walnut,crystal][i%4])
				for y in [1.20,1.40]: box(Vector3(x,y,-.123),Vector3(.12,.016,.014),gold)
			for i in 4: book(Vector3(-.56+i*.35,1.075,.2),.26,.36,[dark,velvet,walnut,crystal][i],(i-1.5)*.07)
		"laboratory":
			# Twin independent thermal basins. Existing hot/cold/stone nodes stay functional.
			for x in [-.52,.52]:
				cyl(Vector3(x,1.062,.22),.095,.23,iron)
				hoop(Vector3(x,1.12,.22),.198,.019,bronze)
				for i in 8:
					var a := TAU*i/8.0
					ball(Vector3(x+cos(a)*.22,1.09,.22+sin(a)*.22),Vector3(.047,.047,.047),gold)
				rod(Vector3(x,1.05,-.12),Vector3(x,1.29,-.38),.037,bronze)
				cyl(Vector3(x,1.31,-.38),.09,.09,iron)
				hoop(Vector3(x,1.36,-.38),.085,.013,ember if x<0 else frost)
			for x in [-.54,.54]:
				box(Vector3(x,1.035,-.16),Vector3(.39,.032,.34),stone)
			book(Vector3(0,1.05,.37),.23,.16,velvet)
		"origin":
			cyl(Vector3(0,1.095,0),.17,.43,iron)
			cyl(Vector3(0,1.195,0),.08,.36,bronze)
			for i in 3:
				var angle := TAU*i/3.0
				var a := Vector3(cos(angle)*.40,1.12,sin(angle)*.40)
				var b := Vector3(cos(angle)*.49,1.76,sin(angle)*.49)
				rod(a,b,.035,bronze)
				ball(b,Vector3(.11,.11,.11),gold)
			for i in 3: hoop(Vector3(0,1.63,0),.44,.017,gold,Vector3(PI/2,TAU*i/3.0,0))
			hoop(Vector3(0,1.63,0),.50,.018,bronze)
			for i in 12:
				var a := TAU*i/12.0
				box(Vector3(cos(a)*.50,1.63,sin(a)*.50),Vector3(.038,.035,.055),gold,Vector3(0,-a,0))
			for x in [-.63,.63]:
				cyl(Vector3(x,1.10,.25),.16,.09,iron)
				ball(Vector3(x,1.21,.25),Vector3(.11,.09,.11),crystal)
		"revolution":
			# Projection frame, without blocking the existing image plane.
			for x in [-.88,.88]:
				box(Vector3(x,2.02,-.48),Vector3(.10,1.28,.14),walnut)
				box(Vector3(x,2.02,-.39),Vector3(.045,1.27,.027),gold)
			for y in [1.40,2.64]: box(Vector3(0,y,-.43),Vector3(1.88,.095,.13),bronze)
			for x in [-.86,.86]: ball(Vector3(x,2.66,-.41),Vector3(.13,.13,.13),gold)
			cyl(Vector3(0,1.13,.16),.19,.18,bronze)
			cyl(Vector3(0,1.28,.16),.14,.13,iron)
			hoop(Vector3(0,1.38,.16),.11,.018,gold)
	finish(parent,"Artisan_"+id)

func cart(parent: Node3D) -> void:
	if attach_artisan(parent, "cart", "ReturnRailCargoCart"): return
	# The original moving cart root is kept. Real wheel/axle geometry travels with it.
	for x in [-.53,.53]:
		for z in [-.54,.54]:
			var at := Vector3(x,.28,z)
			cyl(at,.12,.26,iron,Vector3(0,0,PI/2))
			hoop(at+Vector3(signf(x)*.07,0,0),.21,.022,bronze,Vector3(0,0,PI/2))
			cyl(at+Vector3(signf(x)*.08,0,0),.06,.08,gold,Vector3(0,0,PI/2))
			for i in 6:
				var a := TAU*i/6.0
				rod(at+Vector3(signf(x)*.077,sin(a)*.07,cos(a)*.07),at+Vector3(signf(x)*.077,sin(a)*.2,cos(a)*.2),.019,bronze)
			rod(Vector3(-.55,.28,z),Vector3(.55,.28,z),.05,iron)
	box(Vector3(0,.60,0),Vector3(1.35,.21,1.65),iron)
	for i in 7: box(Vector3((i-3)*.182,.74,0),Vector3(.176,.105,1.65),walnut)
	for side in [-1.0,1.0]:
		box(Vector3(side*.66,.83,0),Vector3(.07,.23,1.68),bronze)
		for z in [-.72,0,.72]: ball(Vector3(side*.703,.85,z),Vector3(.04,.06,.06),gold)
	for i in 3:
		var x := (i-1)*.36
		box(Vector3(x,.99,.06),Vector3(.32,.37,.68),walnut)
		for z in [-.24,.35]: box(Vector3(x,.99,z),Vector3(.35,.41,.043),iron)
		box(Vector3(x,1.195,.06),Vector3(.34,.035,.69),edge)
		box(Vector3(x,.99,.415),Vector3(.24,.12,.025),paper)
	# wax-sealed manuscript case in the front rack
	book(Vector3(0,.91,-.55),.53,.40,dark)
	ball(Vector3(.08,1.0,-.50),Vector3(.075,.022,.075),wax)
	rod(Vector3(.72,.60,-.62),Vector3(.72,1.09,-.76),.033,iron)
	ball(Vector3(.72,1.09,-.76),Vector3(.10,.10,.10),gold)
	finish(parent,"ReturnRailCargoCart")

func records(parent: Node3D) -> void:
	if attach_artisan(parent, "records", "TransportLedgerDesk"): return
	cabinet_base(1.3,.9)
	book(Vector3(-.20,1.08,0),.39,.47,dark,-.12)
	book(Vector3(.20,1.09,.06),.32,.38,velvet,.08)
	box(Vector3(.14,1.17,.09),Vector3(.28,.015,.32),paper,Vector3(0,.08,0))
	ball(Vector3(.22,1.187,.18),Vector3(.065,.018,.065),wax)
	finish(parent,"TransportLedgerDesk")

func press(parent: Node3D) -> void:
	if attach_artisan(parent, "press", "GoldenEtchingPress"): return
	cabinet_base(1.04,.85)
	for x in [-.43,.43]:
		cyl(Vector3(x,1.28,0),.59,.047,iron)
		cyl(Vector3(x,1.03,0),.08,.09,bronze)
		ball(Vector3(x,1.58,0),Vector3(.14,.14,.14),gold)
	box(Vector3(0,1.56,0),Vector3(1.05,.14,.34),iron)
	cyl(Vector3(0,1.51,0),.20,.075,bronze)
	for i in 8: hoop(Vector3(0,1.41+i*.018,0),.077,.009,iron)
	box(Vector3(0,1.048,0),Vector3(.65,.06,.63),bronze)
	for x in [-.18,0,.18]: hoop(Vector3(x,1.085,.08),.07,.006,gold)
	box(Vector3(0,1.10,.06),Vector3(.45,.012,.43),paper)
	finish(parent,"GoldenEtchingPress")

func lamp(parent: Node3D) -> void:
	if attach_artisan(parent, "lamp", "ManuscriptWarmingLamp"): return
	cabinet_base(.78,.66)
	book(Vector3(0,1.08,0),.43,.40,velvet)
	ball(Vector3(.08,1.17,.12),Vector3(.08,.025,.08),wax)
	lathe(PackedVector2Array([Vector2(0,0),Vector2(.23,0),Vector2(.25,.038),Vector2(.19,.085),Vector2(.15,.13),Vector2(.07,.28),Vector2(.06,.50),Vector2(.10,.55),Vector2(.07,.60),Vector2(0,.60)]),bronze,Vector3(0,1.02,-.17),32)
	lathe(PackedVector2Array([Vector2(.29,0),Vector2(.27,.035),Vector2(.18,.11),Vector2(.10,.17),Vector2(.05,.18),Vector2(0,.18)]),gold,Vector3(0,1.67,-.17),48)
	ball(Vector3(0,1.63,-.17),Vector3(.15,.16,.15),ember)
	for i in 4:
		var a := TAU*i/4.0
		rod(Vector3(.14*cos(a),1.53,-.17+.14*sin(a)),Vector3(.22*cos(a),1.69,-.17+.22*sin(a)),.012,bronze)
	finish(parent,"ManuscriptWarmingLamp")
func attach_cached(parent: Node3D, label: String) -> bool:
	if not repeated_meshes.has(label): return false
	var model := MeshInstance3D.new()
	model.name = label
	model.mesh = repeated_meshes[label]
	parent.add_child(model)
	return true
## Blender-origin GLBs are visual-only; native meshes remain the safe fallback.
func attach_artisan(parent: Node3D, key: String, label: String) -> bool:
	if not artisan_scenes.has(key):
		var path := "res://assets/chapter3/artisan_blender/" + key + ".glb"
		if not ResourceLoader.exists(path, "PackedScene"):
			return false
		var resource := ResourceLoader.load(path) as PackedScene
		if resource == null:
			return false
		artisan_scenes[key] = resource
	var model := (artisan_scenes[key] as PackedScene).instantiate() as Node3D
	if model == null:
		return false
	model.name = label
	model.set_meta("artisan_blender_asset", key)
	parent.add_child(model)
	return true
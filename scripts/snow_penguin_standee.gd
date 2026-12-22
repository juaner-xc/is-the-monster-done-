extends RefCounted
## Maps the supplied image directly onto a silhouette-shaped double-sided sign.
## The input is the original 851 x 1920 reference screenshot, not a redraw.
const REFERENCE_PATH := "res://assets/models/snow_penguin_reference.jpg"
const IMAGE_SIZE := Vector2(851, 1920)
const PX_PER_M := 580.0
const BASE_X := 434.0
const BASE_Y := 1478.0
const FOOT_LIFT := 0.16
const OUTLINE := [
	Vector2(401,474),Vector2(384,469),Vector2(364,470),Vector2(340,479),Vector2(318,493),
	Vector2(296,514),Vector2(278,541),Vector2(264,574),Vector2(249,612),Vector2(233,660),
	Vector2(226,697),Vector2(224,743),Vector2(232,780),Vector2(235,800),Vector2(235,752),
	Vector2(241,715),Vector2(244,770),Vector2(258,812),Vector2(277,842),Vector2(270,813),
	Vector2(283,833),Vector2(289,845),Vector2(281,875),Vector2(262,938),Vector2(245,1001),
	Vector2(227,1071),Vector2(207,1208),Vector2(214,1273),Vector2(226,1337),Vector2(235,1307),
	Vector2(244,1285),Vector2(256,1322),Vector2(288,1398),Vector2(281,1411),Vector2(253,1443),
	Vector2(250,1458),Vector2(263,1459),Vector2(280,1452),Vector2(281,1473),Vector2(308,1475),
	Vector2(325,1463),Vector2(339,1452),Vector2(352,1465),Vector2(377,1477),Vector2(386,1450),
	Vector2(365,1404),Vector2(401,1394),Vector2(420,1391),Vector2(451,1402),Vector2(477,1404),
	Vector2(464,1426),Vector2(452,1465),Vector2(453,1473),Vector2(485,1476),Vector2(523,1476),
	Vector2(551,1466),Vector2(573,1454),Vector2(559,1438),Vector2(543,1412),Vector2(530,1394),
	Vector2(549,1366),Vector2(577,1342),Vector2(586,1323),Vector2(597,1259),Vector2(620,1328),
	Vector2(633,1280),Vector2(649,1219),Vector2(659,1154),Vector2(663,1094),Vector2(642,1057),
	Vector2(609,994),Vector2(581,935),Vector2(560,889),Vector2(548,852),Vector2(548,837),
	Vector2(562,826),Vector2(579,805),Vector2(590,774),Vector2(597,742),Vector2(600,716),
	Vector2(607,741),Vector2(609,773),Vector2(614,751),Vector2(613,714),Vector2(606,671),
	Vector2(592,630),Vector2(577,591),Vector2(557,552),Vector2(535,523),Vector2(510,500),
	Vector2(480,483),Vector2(450,471),Vector2(425,468)
]

static func get_reference() -> Texture2D:
	if ResourceLoader.exists(REFERENCE_PATH, "Texture2D"):
		return load(REFERENCE_PATH) as Texture2D
	# Supports a newly copied local file before the editor has refreshed imports.
	var path := ProjectSettings.globalize_path(REFERENCE_PATH)
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

static func _local(p: Vector2, z: float) -> Vector3:
	return Vector3((p.x - BASE_X) / PX_PER_M, (BASE_Y - p.y) / PX_PER_M + FOOT_LIFT, z)

static func build(texture: Texture2D) -> Node3D:
	var sign := Node3D.new()
	sign.name = "PenguinPhotoStandee"
	var polygon := PackedVector2Array(OUTLINE)
	var indices := Geometry2D.triangulate_polygon(polygon)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Exact supplied image pixels; UVs exclude phone UI and snow background outside the cutout.
	for index in indices:
		var p := polygon[index]
		surface.set_uv(p / IMAGE_SIZE)
		surface.set_normal(Vector3.BACK)
		surface.add_vertex(_local(p, 0.018))
	for j in range(0, indices.size(), 3):
		for index in [indices[j+2], indices[j+1], indices[j]]:
			var p := polygon[index]
			surface.set_uv(p / IMAGE_SIZE)
			surface.set_normal(Vector3.FORWARD)
			surface.add_vertex(_local(p, -0.018))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mesh := MeshInstance3D.new()
	mesh.name = "OriginalImage"
	mesh.mesh = surface.commit()
	mesh.material_override = mat
	sign.add_child(mesh)
	# Thin painted plywood edge, real depth from the side.
	var edge := SurfaceTool.new()
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i+1)%polygon.size()]
		for vert in [_local(a,-0.018),_local(b,-0.018),_local(b,0.018),_local(a,-0.018),_local(b,0.018),_local(a,0.018)]:
			edge.add_vertex(vert)
	edge.generate_normals()
	var edge_mesh := MeshInstance3D.new()
	edge_mesh.mesh = edge.commit()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("634f3d")
	wood.roughness = 0.96
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	edge_mesh.material_override = wood
	sign.add_child(edge_mesh)
	var stand := MeshInstance3D.new()
	var base := BoxMesh.new()
	base.size = Vector3(0.63, 0.13, 0.43)
	stand.mesh = base
	stand.material_override = wood
	stand.position.y = 0.065
	sign.add_child(stand)
	var post := MeshInstance3D.new()
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.11, 0.36, 0.12)
	post.mesh = post_mesh
	post.material_override = wood
	post.position = Vector3(0, 0.20, -0.035)
	sign.add_child(post)
	# Keep the existing gift animation contract; a gift emerges from the printed hand.
	var wing := Node3D.new()
	wing.name = "GiftWing"
	wing.position = _local(Vector2(550,880), 0.04)
	sign.add_child(wing)
	var socket := Node3D.new()
	socket.name = "GiftSocket"
	socket.position = _local(Vector2(620,1265),0.06) - wing.position
	wing.add_child(socket)
	return sign

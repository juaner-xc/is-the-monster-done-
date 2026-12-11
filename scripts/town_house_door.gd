extends Node3D
## The doorway is registered against the actual door vertices in the original village atlas.
## The wall cut and hinged leaf share one oriented coordinate system.

const OPEN_SPEED := 2.0
const NEAR_DIST := 3.1
const LEAF_T := 0.075
# Native GLB bottom corners, top height, outward hint and corresponding atlas corners.
# UV order is bottom A, bottom B, top A, top B. Some source islands are rotated.
const NATIVE := {
	"a01b35b0": [Vector3(-521.02, 7.5, 1310.55), Vector3(-521.02, 7.5, 1271.73), 40.0, Vector3.RIGHT, [Vector2(.54,.33),Vector2(.656,.33),Vector2(.54,.235),Vector2(.656,.235)]],
	"893f3ead": [Vector3(-371.768,6.615,1713.674),Vector3(-355.845,6.615,1729.597),57.557,Vector3(0,0,-1),[Vector2(.7996,.9948),Vector2(.6424,.9948),Vector2(.7996,.7676),Vector2(.6424,.7676)]],
	"bbea186d": [Vector3(-208.193,-9.038,-106.161),Vector3(-172.571,-9.038,-126.727),68.485,Vector3.RIGHT,[Vector2(.7974,.9884),Vector2(.9929,.9884),Vector2(.7974,.7058),Vector2(.9929,.7058)]],
	"5f254460": [Vector3(314.923,.078,-810.23),Vector3(359.089,.078,-811.55),52.935,Vector3(0,0,-1),[Vector2(.6881,.4235),Vector2(.8753,.4235),Vector2(.6881,.2074),Vector2(.8753,.2074)]],
	"6fa79905": [Vector3(45.362,-.272,1891.087),Vector3(72.788,-.272,1891.087),43.5,Vector3(0,0,-1),[Vector2(.9939,.9926),Vector2(.8492,.9926),Vector2(.9939,.7744),Vector2(.8492,.7744)]],
	"b54bb732": [Vector3(2075.995,9.242,256.34),Vector3(2066.627,9.242,276.431),48.017,Vector3.RIGHT,[Vector2(.613,.7205),Vector2(.613,.6167),Vector2(.7937,.7205),Vector2(.7937,.6167)]],
	"e784b820": [Vector3(1396.78,8.79,1295.38),Vector3(1392.61,8.79,1310.92),49.7,Vector3.RIGHT,[Vector2(.304,.85),Vector2(.304,.945),Vector2(.062,.85),Vector2(.062,.945)]],
	"1239c116": [Vector3(721.62,15.05,1846.20),Vector3(737.51,15.05,1846.20),60.4,Vector3(0,0,-1),[Vector2(.304,.85),Vector2(.304,.945),Vector2(.062,.85),Vector2(.062,.945)]],
	"fa7d7f51": [Vector3(-717.868,.058,1457.229),Vector3(-701.468,.058,1485.634),59.6,Vector3(0,0,-1),[Vector2(.9367,.3192),Vector2(.8376,.3192),Vector2(.9367,.0585),Vector2(.8376,.0585)]],
	"07e5c264": [Vector3(1122.52,10.47,-210.13),Vector3(1135.12,10.47,-201.31),55.0,Vector3(0,0,1),[Vector2(.299,.67),Vector2(.299,.575),Vector2(.058,.67),Vector2(.058,.575)]],
}

var _outward := Vector3.FORWARD
var _horiz := Vector3.RIGHT
var _center := Vector3.ZERO
var _door_w := 1.8
var _door_h := 2.5
var _half_w := 0.9
var _basis := Basis.IDENTITY
var _uv: Array = []
var _sliders: Array[Node3D] = [] # existing gift wreath attachment API; holds the hinge
var _block: CollisionShape3D
var _hint: Label3D
var _near := false
var _open := false
var _open_t := 0.0
var _player: Node3D
var _mat_cache: Dictionary = {}


func configure(house: MeshInstance3D) -> void:
	var spec: Array = NATIVE[String(house.name).substr(0, 8)]
	var gt := house.global_transform
	var a: Vector3 = gt * spec[0]
	var b: Vector3 = gt * spec[1]
	var bottom := (a + b) * 0.5
	var top: Vector3 = gt * Vector3((spec[0].x + spec[1].x) * 0.5, spec[2], (spec[0].z + spec[1].z) * 0.5)
	var tangent := (b - a).slide(Vector3.UP).normalized()
	_outward = tangent.cross(Vector3.UP).normalized()
	if _outward.dot(gt.basis * spec[3]) < 0.0:
		_outward = -_outward
	_horiz = Vector3.UP.cross(_outward).normalized()
	_basis = Basis(_horiz, Vector3.UP, _outward)
	_center = bottom
	# Some original door panels extend below the snow and some are on a shallow porch.
	_center.y = maxf(0.0, bottom.y)
	_door_w = maxf(1.34, Vector2(a.x-b.x, a.z-b.z).length())
	_door_h = maxf(2.25, top.y - _center.y)
	_half_w = _door_w * 0.5
	_uv = spec[4].duplicate()
	if tangent.dot(_horiz) < 0.0:
		_uv = [_uv[1], _uv[0], _uv[3], _uv[2]]
	# The leaf is attached directly to the native door plane.
	_split_native_door(house)
	_build_door_block()
	_build_interior()
	_build_hint()
	set_process(true)
	print("NATIVE_HINGE ", house.name, " center=", _center, " outward=", _outward, " size=", Vector2(_door_w,_door_h))


func _split_native_door(house: MeshInstance3D) -> void:
	# Cut across the native frame and the underlying wall only, in the true door orientation.
	var hole := AABB(Vector3(-_half_w - 0.015, -_center.y - 0.07, -1.70),
			Vector3(_door_w + 0.03, _door_h + _center.y + 0.085, 2.10))
	var door_mat := _clip_mesh(house, hole)
	house.create_trimesh_collision()
	_build_hinge(door_mat)


func clear_approach(border: MeshInstance3D) -> void:
	# Open a visible gap in the low snow-covered edging, leaving its ground intact.
	var width := maxf(2.2, _door_w + .35)
	_clip_mesh(border, AABB(Vector3(-width * .5, .045 - _center.y, .60), Vector3(width, 1.03, 6.2)))


func _clip_mesh(house: MeshInstance3D, hole: AABB) -> Material:
	var am := house.mesh as ArrayMesh
	var gt := house.global_transform
	var inverse := _basis.inverse()
	var wall_out := ArrayMesh.new()
	var door_mat: Material
	for surface in am.get_surface_count():
		var arrays := am.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var material := house.get_active_material(surface)
		if door_mat == null:
			door_mat = material
		var sw := SurfaceTool.new()
		sw.begin(Mesh.PRIMITIVE_TRIANGLES)
		sw.set_material(material)
		var count := idx.size() if not idx.is_empty() else verts.size()
		for t in range(0, count, 3):
			var poly: Array = []
			for j in 3:
				var i: int = idx[t+j] if not idx.is_empty() else t+j
				poly.append({"w": inverse * (gt * verts[i] - _center), "l": verts[i],
					"uv": uvs[i] if uvs.size() > i else Vector2.ZERO,
					"n": norms[i] if norms.size() > i else Vector3.UP})
			var bounds := AABB(poly[0]["w"], Vector3.ZERO).expand(poly[1]["w"]).expand(poly[2]["w"])
			if bounds.intersects(hole):
				for piece in _clip_outside(poly, hole):
					_emit(sw, piece, Vector3.ZERO, false)
			else:
				_emit(sw, poly, Vector3.ZERO, false)
		sw.commit(wall_out)
	for i in am.get_surface_count():
		house.set_surface_override_material(i, null)
	house.mesh = wall_out
	return door_mat


func _build_hinge(native_material: Material) -> void:
	var hinge := Node3D.new()
	hinge.name = "NativeDoorHinge"
	hinge.position = _center - _horiz * _half_w + _outward * 0.018
	hinge.basis = _basis
	add_child(hinge)
	_sliders.append(hinge)
	var mat := native_material.duplicate() as StandardMaterial3D
	if mat != null:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var leaf := MeshInstance3D.new()
	leaf.name = "OriginalTexturedDoor"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat if mat != null else native_material)
	var vertices := [Vector3.ZERO, Vector3(_door_w,0,0), Vector3(0,_door_h,0), Vector3(_door_w,_door_h,0)]
	for z in [0.0, -LEAF_T]:
		for i in ([0,2,1,1,2,3] if z == 0.0 else [0,1,2,1,3,2]):
			st.set_normal(Vector3.BACK if z == 0.0 else Vector3.FORWARD)
			st.set_uv(_uv[i])
			st.add_vertex(vertices[i] + Vector3(0,0,z))
	leaf.mesh = st.commit()
	hinge.add_child(leaf)
	var edge := _mat(Color("573320"))
	_box(hinge, "DoorEdge", Vector3(.055,_door_h,LEAF_T), Vector3(_door_w-.025,_door_h*.5,-LEAF_T*.5),edge)
	var brass := _mat(Color("c39756"))
	_sphere(hinge,"Handle",Vector3(.12,.12,.10),Vector3(_door_w-.18,clampf(_door_h*.46,.7,1.2),.075),brass)


func _build_door_block() -> void:
	var body := StaticBody3D.new()
	body.name = "DoorBlockBody"
	add_child(body)
	_block = CollisionShape3D.new()
	_block.name = "DoorBlock"
	var bs := BoxShape3D.new()
	bs.size = Vector3(_door_w + .04, _door_h + _center.y, .16)
	_block.shape = bs
	_block.position = _center + Vector3.UP * ((_door_h - _center.y) * .5)
	_block.basis = _basis
	body.add_child(_block)
	# A shallow threshold makes raised native entries traversable without a floating plank.
	if _center.y > .12:
		var threshold := StaticBody3D.new()
		threshold.name = "DoorThreshold"
		add_child(threshold)
		var ramp := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		var run := maxf(.65, _center.y * 3.0)
		shape.size = Vector3(_door_w, .10, Vector2(run,_center.y).length())
		ramp.shape = shape
		ramp.position = _center - Vector3.UP * (_center.y * .5 + .05) + _outward * (run * .5)
		ramp.basis = _basis * Basis(Vector3.RIGHT, atan2(_center.y,run))
		threshold.add_child(ramp)


func _emit(st: SurfaceTool, poly: Array, origin: Vector3, use_world: bool) -> int:
	if poly.size() < 3:
		return 0
	var added := 0
	for k in range(1, poly.size() - 1):
		for j in [0, k, k + 1]:
			var v: Dictionary = poly[j]
			st.set_normal(v["n"])
			st.set_uv(v["uv"])
			if use_world:
				var w: Vector3 = v["w"]
				st.add_vertex(w - origin)
			else:
				st.add_vertex(v["l"])
		added += 1
	return added


func _clip_inside(poly: Array, box: AABB) -> Array:
	var p := poly
	var lo := box.position
	var hi := box.position + box.size
	for axis in 3:
		if p.size() < 3:
			return []
		p = _clip_half(p, axis, lo[axis], true)
		p = _clip_half(p, axis, hi[axis], false)
	return p


## 凸多边形减去凸盒：按 6 个半空间逐层剥离，得到 <=6 个互不重叠的凸块。
func _clip_outside(poly: Array, box: AABB) -> Array:
	var parts: Array = []
	var cur := poly
	var lo := box.position
	var hi := box.position + box.size
	for axis in 3:
		if cur.size() < 3:
			break
		var outer := _clip_half(cur, axis, lo[axis], false)
		if outer.size() >= 3:
			parts.append(outer)
		cur = _clip_half(cur, axis, lo[axis], true)
		if cur.size() < 3:
			break
		outer = _clip_half(cur, axis, hi[axis], true)
		if outer.size() >= 3:
			parts.append(outer)
		cur = _clip_half(cur, axis, hi[axis], false)
	return parts


func _clip_half(poly: Array, axis: int, value: float, keep_greater: bool) -> Array:
	var out: Array = []
	var n := poly.size()
	for i in n:
		var a: Dictionary = poly[i]
		var b: Dictionary = poly[(i + 1) % n]
		var aw: Vector3 = a["w"]
		var bw: Vector3 = b["w"]
		var da: float = aw[axis] - value
		var db: float = bw[axis] - value
		var ina: bool = da >= 0.0 if keep_greater else da <= 0.0
		var inb: bool = db >= 0.0 if keep_greater else db <= 0.0
		if ina:
			out.append(a)
		if ina != inb:
			out.append(_lerp_vertex(a, b, da / (da - db)))
	return out


func _lerp_vertex(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var aw: Vector3 = a["w"]
	var bw: Vector3 = b["w"]
	var al: Vector3 = a["l"]
	var bl: Vector3 = b["l"]
	var au: Vector2 = a["uv"]
	var bu: Vector2 = b["uv"]
	var an: Vector3 = a["n"]
	var bn: Vector3 = b["n"]
	return {
		"w": aw.lerp(bw, t),
		"l": al.lerp(bl, t),
		"uv": au.lerp(bu, t),
		"n": an.lerp(bn, t).normalized(),
	}


func _mat(c: Color, emission := 0.0) -> Material:
	var key: String = "%s_%.2f" % [c.to_html(), emission]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.78
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emission
	_mat_cache[key] = m
	return m


func _box(parent: Node3D, nm: String, size: Vector3,
		pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, nm: String, sz: Vector3,
		pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	mi.mesh = sm
	mi.scale = sz
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build_interior() -> void:
	# Furnish within the nearest actual room; keep the doorway and exterior clear.
	var room := Node3D.new()
	room.name = "IndoorFurnishings"
	room.position = _center - _outward * 2.2
	room.position.y = .02
	room.basis = _basis
	add_child(room)
	room.add_to_group("snow_shelter_room")
	_box(room,"IndoorFloor",Vector3(2.7,.06,3.0),Vector3(0,.03,0),_mat(Color("714b32")))
	_box(room,"Rug",Vector3(1.65,.025,1.15),Vector3(0,.075,-.20),_mat(Color("7b2938")))
	var lamp := OmniLight3D.new()
	lamp.name = "IndoorWarmLight"
	lamp.position = Vector3(0,2.0,-.5)
	lamp.light_color = Color("ffd09b")
	lamp.light_energy = 1.15
	lamp.omni_range = 3.8
	room.add_child(lamp)


func resident_names_on_door(names: PackedStringArray) -> void:
	var sign := Label3D.new()
	sign.name = "ResidentDoorplate"
	sign.text = "、".join(names) + "的家"
	sign.position = _center + _outward * .12 + Vector3.UP * (_door_h + .15)
	sign.rotation.y = atan2(_outward.x, _outward.z)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	sign.font = font
	sign.font_size = 33
	sign.pixel_size = .0048
	sign.modulate = Color("ffe8b0")
	sign.outline_modulate = Color("503427")
	sign.outline_size = 6
	sign.visibility_range_end = 16.0
	add_child(sign)


func _build_hint() -> void:
	_hint = Label3D.new()
	_hint.name = "DoorHint"
	_hint.font_size = 34
	_hint.pixel_size = .007
	_hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hint.position = _center + _outward * .25 + Vector3.UP * (_door_h + .55)
	_hint.modulate = Color("ffeac0")
	_hint.visible = false
	add_child(_hint)


func _process(delta: float) -> void:
	_open_t = move_toward(_open_t, 1.0 if _open else 0.0, delta * OPEN_SPEED)
	_sliders[0].basis = _basis * Basis(Vector3.UP, smoothstep(0.0,1.0,_open_t) * 1.76)
	var should_disable := _open_t > .84
	if _block.disabled != should_disable:
		_block.set_deferred("disabled", should_disable)
	_near = _player_in_range()
	_hint.visible = _near
	_hint.text = "F · 关门" if _open else "F · 开门"


func _player_in_range() -> bool:
	var player := _find_player()
	if player == null:
		return false
	var at := to_local(player.global_position) - _center
	return absf(at.dot(_outward)) <= NEAR_DIST and absf(at.dot(_horiz)) <= _half_w + .65 and absf(at.y) < 2.0


func _player_in_threshold() -> bool:
	var player := _find_player()
	if player == null:
		return false
	var at := to_local(player.global_position) - _center
	# Keep the door open if the player is standing in the aperture.
	return absf(at.dot(_outward)) < .67 and absf(at.dot(_horiz)) < _half_w + .45 and absf(at.y) < 2.0


func _find_player() -> Node3D:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	return _player


func _unhandled_input(event: InputEvent) -> void:
	if _player_in_range() and event.is_action_pressed("interact") and not event.is_echo():
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	if _open and _player_in_threshold():
		return
	_open = not _open


func open_door() -> void:
	_open = true


func close_door() -> void:
	if not _player_in_threshold():
		_open = false


func is_open() -> bool:
	return _open


func door_position() -> Vector3:
	return to_global(_center)


func door_outward() -> Vector3:
	return global_basis * _outward


func door_horiz() -> Vector3:
	return global_basis * _horiz


func diagnostics() -> Dictionary:
	return {"center": _center, "outward": _outward, "horiz": _horiz,
		"half_w": _half_w, "door_w": _door_w, "door_h": _door_h,
		"near": _near, "open_t": _open_t, "slider_count": _sliders.size()}

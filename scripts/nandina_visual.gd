extends PlumTreeVisual
class_name NandinaVisual

## 南天竺：基部丛生多根细直茎，分层羽状披针形小叶，绿到红橙渐层。
## 复用 PlumTreeVisual 的 Builder / _add_segment / _commit；独立模型场景在 assets/models/nandina。

@export var stem_count: int = 9           ## 从基部丛生的细茎数量
@export var stem_height: float = 2.25     ## 平均株高
@export var stem_radius: float = 0.015    ## 细茎基部半径
@export var tier_count: int = 9           ## 每根茎的叶层数
@export var leaflet_half: float = 0.11    ## 单枚小叶半长

const STEM_COLOR := Color(0.25, 0.27, 0.18)
const GREEN_LEAF := Color(0.18, 0.42, 0.15)
const RUSSET_LEAF := Color(0.78, 0.30, 0.09)
const TIP_LEAF := Color(0.63, 0.10, 0.07)


func _build_tree() -> void:
	var stems := _new_builder()
	var leaves := _new_builder()
	var segment_count: int = 5
	for i in stem_count:
		var phi: float = TAU * float(i) / float(stem_count) + _rng.randf_range(-0.24, 0.24)
		var base: Vector3 = Vector3(
			cos(phi) * _rng.randf_range(0.10, 0.30),
			0.0,
			sin(phi) * _rng.randf_range(0.10, 0.30)
		)
		var lean: Vector3 = Vector3(
			cos(phi) * _rng.randf_range(0.20, 0.40),
			0.0,
			sin(phi) * _rng.randf_range(0.20, 0.40)
		)
		var height: float = stem_height * _rng.randf_range(0.84, 1.06)
		var radius: float = stem_radius * _rng.randf_range(0.85, 1.15)
		var tint: float = _rng.randf_range(-0.02, 0.03)
		var stem_color := Color(
			clampf(STEM_COLOR.r + tint, 0.0, 1.0),
			clampf(STEM_COLOR.g + tint, 0.0, 1.0),
			STEM_COLOR.b
		)
		var prev: Vector3 = base
		for s in segment_count:
			var t: float = float(s + 1) / float(segment_count)
			var next: Vector3 = base + Vector3(lean.x * t * t, height * t, lean.z * t * t)
			_add_segment(stems, prev, next,
				radius * (1.0 - 0.72 * float(s) / float(segment_count)),
				radius * (1.0 - 0.72 * t), stem_color, 6)
			prev = next
		_add_tiers(stems, leaves, base, lean, height, radius, phi, stem_color)

	_commit(stems, _trunk_material(), "NandinaStems")
	_commit(leaves, _leaf_material(), "NandinaLeaves")


func _add_tiers(stems: Dictionary, leaves: Dictionary, base: Vector3, lean: Vector3,
		height: float, radius: float, phi: float, stem_color: Color) -> void:
	for tier in tier_count:
		var t: float = 0.20 + 0.76 * float(tier) / float(maxi(1, tier_count - 1))
		var node: Vector3 = base + Vector3(lean.x * t * t, height * t, lean.z * t * t)
		var fan: int = 3 if tier < 2 else 4
		var stagger: float = 0.5 if tier % 2 == 0 else 0.0
		var rachis_len: float = (0.52 - 0.20 * t) * _rng.randf_range(0.86, 1.14)
		for r in fan:
			var angle: float = phi + TAU * (float(r) + stagger) / float(fan) + _rng.randf_range(-0.12, 0.12)
			var axis: Vector3 = Vector3(cos(angle), 0.55 + 0.18 * (1.0 - t), sin(angle)).normalized()
			var rachis_end: Vector3 = node + axis * rachis_len
			_add_segment(stems, node, rachis_end, radius * 0.34, radius * 0.12, stem_color, 4)
			var pairs: int = 6 if tier >= 3 else 5
			var side: Vector3 = Vector3(-sin(angle), 0.0, cos(angle))
			for p in pairs:
				var f: float = (float(p) + 0.85) / float(pairs + 0.7)
				var attach: Vector3 = node + axis * rachis_len * f
				for s in [-1.0, 1.0]:
					var out: Vector3 = (side * s * 0.92 + axis * 0.26 + Vector3.UP * 0.10).normalized()
					_add_leaflet(leaves, attach + out * 0.015, out, t, f)
			_add_leaflet(leaves, rachis_end, (axis + Vector3.UP * 0.14).normalized(), t, 1.0)


func _add_leaflet(builder: Dictionary, center: Vector3, dir: Vector3, height_t: float, outer_t: float) -> void:
	var along: Vector3 = dir.normalized()
	var ref := Vector3.UP
	if absf(along.dot(ref)) > 0.92:
		ref = Vector3.RIGHT
	var across: Vector3 = along.cross(ref).normalized()
	var half: float = leaflet_half * _rng.randf_range(0.78, 1.22)
	var wide: float = half * _rng.randf_range(0.17, 0.26)
	var warmth: float = clampf(
		(height_t - 0.40) * 1.55 + outer_t * 0.20 + _rng.randf_range(-0.10, 0.10),
		0.0, 1.0)
	var color: Color = GREEN_LEAF.lerp(RUSSET_LEAF, clampf(warmth * 1.55, 0.0, 1.0))
	if warmth > 0.62:
		color = color.lerp(TIP_LEAF, (warmth - 0.62) / 0.38 * 0.75)
	var base_color: Color = color.lerp(GREEN_LEAF, 0.22)
	var tip: Vector3 = center + along * half * 0.85
	var stem_end: Vector3 = center - along * half * 0.45
	var vi: int = int((builder["verts"] as Array).size())
	_push(builder, tip, color)
	_push(builder, center + across * wide + Vector3.UP * 0.005, color)
	_push(builder, stem_end, base_color)
	_push(builder, center - across * wide - Vector3.UP * 0.005, color)
	_tri(builder, vi, vi + 1, vi + 2)
	_tri(builder, vi, vi + 2, vi + 3)


func _build_collider() -> void:
	var body := StaticBody3D.new()
	body.name = "WholePlantCollider"
	add_child(body)
	var shape := CylinderShape3D.new()
	shape.radius = 0.70
	var height: float = stem_height + 0.15
	shape.height = height
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(cs)


func _leaf_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.roughness = 0.85
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

extends Node3D
class_name LakeIce
## 第一章冰湖的冰层状态：踩踏累积裂纹 → 达到阈值破洞落水 → 一段时间后再冻结。
## 同时负责落水反馈：碎冰/水花粒子、涟漪、气泡、蓝色水下滤镜与音效。
## 由 WaterZone 在 _ready 时创建并驱动；玩家侧状态机在 player.gd 的 _update_lake_state()。

signal ice_cracked(world_pos: Vector3, stage: int)
signal ice_broke(world_pos: Vector3, radius: float)

const ICE_SHADER := preload("res://assets/shaders/lake_ice.gdshader")
const OVERLAY_SHADER := preload("res://assets/shaders/lake_underwater_overlay.gdshader")
const ICE_COLOR_TEX := "res://assets/Textures/Ice/lake_ice_color.ktx2"
const ICE_NORMAL_TEX := "res://assets/Textures/Ice/lake_ice_normal.ktx2"
const ICE_ORM_TEX := "res://assets/Textures/Ice/lake_ice_orm.ktx2"
const CRACK_SOUND := preload("res://assets/Audio/sfx-ice-impact.wav")
const BREAK_SOUND := preload("res://assets/Audio/sfx_ice_shatter.wav")
const SPLASH_SOUND := preload("res://assets/Audio/sfx-ice-freeze.mp3")

const CRACK_SLOTS := 20
const HOLE_SLOTS := 8          # 0 号固定留给西岸奶鱼泉眼，1..7 是踩破的冰洞
const THIN_SLOTS := 6
const CELL := 2.2              # 应力格边长（米）
const HOLE_RADIUS := 1.55
const HOLE_LIFE := 22.0        # 破洞保持敞开的时间
const HOLE_FREEZE := 2.6       # 再冻结收缩时间
const STEP_STRESS := 0.17      # 正常冰面每一步的应力
const UNDERFOOT_NORMAL := 0.035
const UNDERFOOT_THIN := 0.20
const LANDING_STRESS := 0.42   # 跳跃/闪避落地的冲击应力（按落地速度缩放）
const THIN_MULT := 3.1         # 薄冰区应力倍率（整片薄冰共同承压）
const SAFE_SHORE := 1.7        # 距岸这么近的冰更厚，不会踩破
const BRIDGE_MARGIN := 2.4     # 桥两侧不生成裂纹/冰洞
const COVE_RADIUS := 2.8       # 西岸奶鱼泉眼（未结冰水面）
const COVE_INSET := 2.9
const COVE_DIR := Vector2(-1.0, 0.22)
const THIN_NO_ANCHOR := Vector2(1.0e9, 1.0e9)
## 薄冰危险区（相对湖心的局部 xz 偏移 + 半径）：避开木桥与奶鱼泉眼
const THIN_ZONES := [
	Vector3(-9.0, 6.0, 4.6),
	Vector3(14.5, 8.0, 4.2),
	Vector3(-13.0, -12.0, 4.6),
	Vector3(15.5, -12.0, 4.0),
	Vector3(-1.0, 14.0, 4.2),
	Vector3(-4.5, -10.0, 3.8),
]

var zone
var material: ShaderMaterial
var cracks := PackedVector4Array()
var holes := PackedVector4Array()
var hole_age := PackedFloat32Array()
var thin_centers: Array[Vector2] = []
var thin_radii := PackedFloat32Array()

var _thin_uniform := PackedVector4Array()
var _thin_stress := PackedFloat32Array()
var _thin_stage := PackedInt32Array()
var _thin_anchor: Array[Vector2] = []
var _cells: Dictionary = {}
var _crack_cursor := 0
var _rng := RandomNumberGenerator.new()
var _dirty := true
var _cove_center := Vector2.ZERO

var _overlay: CanvasLayer
var _overlay_rect: ColorRect
var _overlay_mat: ShaderMaterial
var _overlay_strength := 0.0
var _overlay_target := 0.0
var _bubbles: CPUParticles3D
var _splash: CPUParticles3D
var _burst: CPUParticles3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _ring_tween: Tween
var _sounds: Array[AudioStreamPlayer] = []
var _sound_cursor := 0
var _crack_sfx_cooldown := 0.0
var _swimmer_active := false
var _swimmer_local := Vector2.ZERO
var _crack_stage_total := 0


func setup(water_zone) -> void:
	zone = water_zone
	_rng.seed = 90271
	cracks.resize(CRACK_SLOTS)
	holes.resize(HOLE_SLOTS)
	hole_age.resize(HOLE_SLOTS)
	thin_centers.clear()
	thin_radii.clear()
	var direction := COVE_DIR.normalized()
	var shore: float = zone.shore_radius(atan2(direction.y, direction.x))
	_cove_center = direction * (shore - COVE_INSET)
	# 0 号孔位：奶鱼泉眼，永久敞开
	holes[0] = Vector4(_cove_center.x, _cove_center.y, COVE_RADIUS, 1.0)
	material = ShaderMaterial.new()
	material.shader = ICE_SHADER
	var color_tex := load(ICE_COLOR_TEX)
	if color_tex != null:
		material.set_shader_parameter("ice_color", color_tex)
	var normal_tex := load(ICE_NORMAL_TEX)
	if normal_tex != null:
		material.set_shader_parameter("ice_normal", normal_tex)
	var orm_tex := load(ICE_ORM_TEX)
	if orm_tex != null:
		material.set_shader_parameter("ice_orm", orm_tex)
	for entry in THIN_ZONES:
		var center := Vector2(entry.x, entry.y)
		var world := _world_of(center)
		if zone.shore_offset(world) < -3.0:
			thin_centers.append(center)
			thin_radii.append(entry.z)
	_thin_uniform.resize(THIN_SLOTS)
	_thin_stress.resize(thin_centers.size())
	_thin_stage.resize(thin_centers.size())
	for i in thin_centers.size():
		var c := thin_centers[i]
		_thin_uniform[i] = Vector4(c.x, c.y, thin_radii[i], 1.0)
		_thin_stress[i] = 0.0
		_thin_stage[i] = 0
		_thin_anchor.append(THIN_NO_ANCHOR)
	_push_uniforms()
	_build_overlay()
	_build_bubbles()
	_build_bursts()
	_build_ring()
	_build_sounds()


# ---------------------------------------------------------------- 查询接口

func _local_of(world_pos: Vector3) -> Vector2:
	return Vector2(world_pos.x - zone.center.x, world_pos.z - zone.center.z)


func _world_of(local: Vector2, y: float = 0.0) -> Vector3:
	return Vector3(zone.center.x + local.x, y, zone.center.z + local.y)


func _jagged(angle: float, index: int) -> float:
	return 1.0 + 0.09 * sin(angle * 5.0 + float(index) * 2.1) + 0.05 * sin(angle * 9.0 - float(index) * 1.3)


func _in_cove(local: Vector2) -> bool:
	var rel := local - _cove_center
	var d := rel.length()
	return d < COVE_RADIUS * 0.94 * _jagged(rel.angle(), 0)


func is_solid_local(local: Vector2) -> bool:
	if _in_cove(local):
		return false
	for i in range(1, HOLE_SLOTS):
		var h := holes[i]
		if h.w <= 0.02:
			continue
		var rel := local - Vector2(h.x, h.y)
		var d := rel.length()
		if d > h.z * 1.2:
			continue
		if d < h.z * 0.92 * _jagged(rel.angle(), i) * lerpf(0.42, 1.0, clampf(h.w, 0.0, 1.0)):
			return false
	return true


func is_solid_world(world_pos: Vector3) -> bool:
	if zone == null:
		return true
	if zone.depth_at(world_pos) < 0.0:
		return true
	if zone.is_on_bridge(world_pos):
		return true
	return is_solid_local(_local_of(world_pos))


func thin_at_local(local: Vector2) -> float:
	var m := 0.0
	for i in thin_centers.size():
		var d := local.distance_to(thin_centers[i])
		var r := thin_radii[i]
		m = maxf(m, 1.0 - smoothstep(r * 0.30, r, d))
	return m


func thin_at(world_pos: Vector3) -> float:
	if zone == null:
		return 0.0
	return thin_at_local(_local_of(world_pos))


func _near_bridge(world_pos: Vector3) -> bool:
	var rect: Rect2 = zone._bridge_rect
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return false
	return rect.grow(BRIDGE_MARGIN).has_point(Vector2(world_pos.x, world_pos.z))


# ---------------------------------------------------------------- 应力与破洞

func _cell_center(key: Vector2i) -> Vector2:
	return Vector2((float(key.x) + 0.5) * CELL, (float(key.y) + 0.5) * CELL)


func _stage_of(stress: float) -> int:
	if stress >= 0.66:
		return 2
	if stress >= 0.34:
		return 1
	return 0


func add_stress(world_pos: Vector3, amount: float) -> Dictionary:
	if zone == null:
		return {}
	if zone.depth_at(world_pos) < 0.0 or zone.is_on_bridge(world_pos):
		return {}
	if _near_bridge(world_pos):
		return {}
	var local := _local_of(world_pos)
	if not is_solid_local(local):
		return {}
	var thin := thin_at_local(local)
	var factor := 1.0
	if zone.shore_offset(world_pos) > -SAFE_SHORE:
		factor = 0.12
	var delta := amount * factor
	if delta <= 0.0:
		return {}
	if thin > 0.25:
		var zi := _thin_zone_index(local)
		if zi >= 0:
			return _add_thin_stress(zi, local, delta, thin)
	# 普通冰面：按 2.2m 应力格累积，需要反复踩同一块或重落地才会破
	var key := Vector2i(int(floor(local.x / CELL)), int(floor(local.y / CELL)))
	var cell: Dictionary = _cells.get(key, {})
	if cell.is_empty():
		cell = {"stress": 0.0, "crack": -1, "stage": 0, "pos": local, "key": key}
		_cells[key] = cell
	cell["stress"] = float(cell["stress"]) + delta
	var stress: float = cell["stress"]
	_update_cell_crack(cell, stress, thin)
	if stress >= 1.0:
		return _break_cell(key, cell, local, thin)
	var stage := _stage_of(stress)
	var new_stage := stage > int(cell["stage"])
	cell["stage"] = stage
	return {"stage": stage, "new_stage": new_stage, "thin": thin}


func _thin_zone_index(local: Vector2) -> int:
	var best := -1
	var best_mask := 0.25
	for i in thin_centers.size():
		var d := local.distance_to(thin_centers[i])
		var r := thin_radii[i]
		var m := 1.0 - smoothstep(r * 0.30, r, d)
		if m > best_mask:
			best_mask = m
			best = i
	return best


## 薄冰区没有"格子"：整片薄冰一起承压，跑两步或站几秒就会碎。
func _add_thin_stress(zi: int, local: Vector2, delta: float, thin: float) -> Dictionary:
	_thin_stress[zi] += delta * THIN_MULT
	var stress: float = _thin_stress[zi]
	_update_thin_crack(zi, local, stress)
	if stress >= 1.0:
		var result := _break_at(local, thin)
		_thin_stress[zi] = 0.0
		_thin_stage[zi] = 0
		_thin_anchor[zi] = THIN_NO_ANCHOR
		cracks[zi] = Vector4.ZERO
		_dirty = true
		return result
	var stage := _stage_of(stress)
	var new_stage := stage > _thin_stage[zi]
	_thin_stage[zi] = stage
	return {"stage": stage, "new_stage": new_stage, "thin": thin}


func _update_thin_crack(zi: int, local: Vector2, stress: float) -> void:
	if _thin_anchor[zi] == THIN_NO_ANCHOR:
		_thin_anchor[zi] = local
	var anchor := _thin_anchor[zi]
	var s := clampf(stress, 0.0, 1.0)
	cracks[zi] = Vector4(anchor.x, anchor.y, 0.85 + 0.95 * s, clampf(0.35 + 0.65 * s, 0.0, 1.0))
	_dirty = true


func _update_cell_crack(cell: Dictionary, stress: float, thin: float) -> void:
	var idx: int = cell["crack"]
	var anchor: Vector2 = cell["pos"]
	if idx < 0:
		idx = _alloc_crack_slot(cell)
		cell["crack"] = idx
		cracks[idx] = Vector4(anchor.x, anchor.y, 0.55, 0.0)
	var c := cracks[idx]
	var strength := clampf(stress, 0.0, 1.0)
	var target_r := 0.52 + 0.80 * strength + (0.22 if thin > 0.25 else 0.0)
	var target_w := clampf(0.28 + 0.78 * strength, 0.0, 1.0)
	cracks[idx] = Vector4(c.x, c.y, maxf(c.z, target_r), maxf(c.w, target_w))
	_dirty = true


## 应力格的裂纹槽只使用 THIN_SLOTS..CRACK_SLOTS-1，前 THIN_SLOTS 个留给薄冰区。
func _alloc_crack_slot(owner_cell: Dictionary) -> int:
	var span := CRACK_SLOTS - THIN_SLOTS
	for _attempt in span:
		var idx := THIN_SLOTS + (_crack_cursor % span)
		_crack_cursor = (_crack_cursor + 1) % span
		for cell in _cells.values():
			if cell == owner_cell:
				continue
			if int(cell["crack"]) == idx:
				# 旧主人让出槽位，下次踩踏时重新分配
				cell["crack"] = -1
		return idx
	return THIN_SLOTS


func _free_cell_crack(cell: Dictionary) -> void:
	var idx: int = cell["crack"]
	if idx >= 0:
		cracks[idx] = Vector4.ZERO
		cell["crack"] = -1
		_dirty = true


func _break_cell(key: Vector2i, cell: Dictionary, local: Vector2, thin: float) -> Dictionary:
	_free_cell_crack(cell)
	_cells.erase(key)
	return _break_at(local, thin)


func _break_at(local: Vector2, thin: float) -> Dictionary:
	var slot := -1
	for i in range(1, HOLE_SLOTS):
		if holes[i].w <= 0.0:
			slot = i
			break
	if slot < 0:
		slot = _oldest_hole_slot()
	var radius := HOLE_RADIUS + (0.25 if thin > 0.25 else 0.0) + _rng.randf_range(-0.08, 0.12)
	holes[slot] = Vector4(local.x, local.y, radius, 1.0)
	hole_age[slot] = 0.0
	for other_key in _cells.keys():
		var other: Dictionary = _cells[other_key]
		var other_pos: Vector2 = other["pos"]
		if other_pos.distance_to(local) < radius + 1.2:
			_free_cell_crack(other)
			_cells.erase(other_key)
	_dirty = true
	var world := _world_of(local, zone.surface_y)
	_spawn_burst(world, radius)
	_play_sound("break", 0.0, _rng.randf_range(0.94, 1.06))
	ice_broke.emit(world, radius)
	return {"broke": true, "world": world, "radius": radius, "stage": 3}


func _oldest_hole_slot() -> int:
	var best := 1
	var best_age := -1.0
	for i in range(1, HOLE_SLOTS):
		if hole_age[i] > best_age:
			best_age = hole_age[i]
			best = i
	return best


func footstep(world_pos: Vector3, speed_ratio: float) -> bool:
	var result := add_stress(world_pos, STEP_STRESS * clampf(0.72 + speed_ratio * 0.5, 0.72, 1.25))
	if result.is_empty():
		return false
	if bool(result.get("new_stage", false)):
		_crack_stage_total += 1
		_play_sound("crack", -4.0, 1.25 - 0.18 * float(result.get("stage", 0)))
		ice_cracked.emit(world_pos, int(result.get("stage", 0)))
	return bool(result.get("broke", false))


func underfoot(world_pos: Vector3, delta: float, speed: float, on_floor: bool) -> bool:
	if not on_floor:
		return false
	var thin := thin_at(world_pos)
	var rate := lerpf(UNDERFOOT_NORMAL, UNDERFOOT_THIN, thin) * (0.6 + clampf(speed / 6.2, 0.0, 1.4) * 0.9)
	if rate <= 0.0:
		return false
	var result := add_stress(world_pos, rate * delta)
	if result.is_empty():
		return false
	if bool(result.get("new_stage", false)) and _crack_sfx_cooldown <= 0.0:
		_crack_sfx_cooldown = 0.2
		_play_sound("crack", -7.0, 1.1)
		ice_cracked.emit(world_pos, int(result.get("stage", 0)))
	return bool(result.get("broke", false))


func landing(world_pos: Vector3, impact_speed: float) -> bool:
	var result := add_stress(world_pos, LANDING_STRESS * clampf(impact_speed / 7.2, 0.5, 1.6))
	if result.is_empty():
		return false
	if bool(result.get("new_stage", false)) or bool(result.get("broke", false)):
		_play_sound("crack", -3.0, 0.95)
		ice_cracked.emit(world_pos, int(result.get("stage", 0)))
	return bool(result.get("broke", false))


# ---------------------------------------------------------------- 落水反馈

func player_entered_water(world_pos: Vector3) -> void:
	_show_splash(world_pos, 1.0)
	_play_sound("splash", 0.0, _rng.randf_range(0.92, 1.05))


func set_underwater(active: bool, world_pos: Vector3 = Vector3.ZERO) -> void:
	_overlay_target = 1.0 if active else 0.0
	if _bubbles != null:
		_bubbles.emitting = active
		if active:
			_bubbles.global_position = Vector3(world_pos.x, zone.surface_y - 0.35, world_pos.z)


func set_swimmer(world_pos: Vector3, active: bool) -> void:
	_swimmer_active = active
	if active:
		_swimmer_local = _local_of(world_pos)


func swim_ripple(world_pos: Vector3) -> void:
	_spawn_ring(world_pos, 0.55, 1.7, 0.5)


func _show_splash(world_pos: Vector3, power: float) -> void:
	_spawn_ring(world_pos, 0.7, 3.4 * power, 0.65)
	if _splash != null:
		_splash.global_position = Vector3(world_pos.x, zone.surface_y + 0.03, world_pos.z)
		_splash.restart()
		_splash.emitting = true


func _spawn_burst(world_pos: Vector3, radius: float) -> void:
	_show_splash(world_pos, 0.85)
	if _burst != null:
		_burst.global_position = Vector3(world_pos.x, zone.surface_y + 0.02, world_pos.z)
		_burst.restart()
		_burst.emitting = true


# ---------------------------------------------------------------- 每帧更新

func update(delta: float) -> void:
	_crack_sfx_cooldown = maxf(0.0, _crack_sfx_cooldown - delta)
	var changed := false
	for i in range(1, HOLE_SLOTS):
		var h := holes[i]
		if h.w <= 0.0:
			continue
		# 玩家正在这个冰洞里游时不要冻结合拢
		if _swimmer_active and _swimmer_local.distance_to(Vector2(h.x, h.y)) < h.z * 1.25:
			continue
		hole_age[i] += delta
		if hole_age[i] > HOLE_LIFE:
			var remain := HOLE_LIFE + HOLE_FREEZE - hole_age[i]
			h.w = clampf(remain / HOLE_FREEZE, 0.0, 1.0)
			if h.w <= 0.0:
				holes[i] = Vector4.ZERO
			else:
				holes[i] = h
			changed = true
	if changed:
		_dirty = true
	if absf(_overlay_strength - _overlay_target) > 0.001:
		_overlay_strength = move_toward(_overlay_strength, _overlay_target, delta * 3.2)
		if _overlay_mat != null:
			_overlay_mat.set_shader_parameter("strength", _overlay_strength)
		if _overlay_rect != null:
			_overlay_rect.visible = _overlay_strength > 0.004
	if _dirty:
		_push_uniforms()


func _push_uniforms() -> void:
	_dirty = false
	if material == null:
		return
	material.set_shader_parameter("cracks", cracks)
	material.set_shader_parameter("holes", holes)
	material.set_shader_parameter("thin_zones", _thin_uniform)


# ---------------------------------------------------------------- 节点构建

func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.name = "UnderwaterOverlay"
	# 与 HUD 同层：雪原世界先入树，HUD 后入树，滤镜只盖 3D 画面不会染蓝 HUD
	_overlay.layer = 1
	add_child(_overlay)
	_overlay_rect = ColorRect.new()
	_overlay_rect.name = "BlueFilter"
	_overlay_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_mat = ShaderMaterial.new()
	_overlay_mat.shader = OVERLAY_SHADER
	_overlay_mat.set_shader_parameter("strength", 0.0)
	_overlay_rect.material = _overlay_mat
	_overlay_rect.visible = false
	_overlay.add_child(_overlay_rect)


func _build_bubbles() -> void:
	_bubbles = CPUParticles3D.new()
	_bubbles.name = "SwimBubbles"
	_bubbles.amount = 24
	_bubbles.lifetime = 1.25
	_bubbles.emitting = false
	_bubbles.local_coords = false
	_bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_bubbles.emission_sphere_radius = 0.7
	_bubbles.direction = Vector3.UP
	_bubbles.spread = 34.0
	_bubbles.gravity = Vector3(0.0, 1.3, 0.0)
	_bubbles.initial_velocity_min = 0.45
	_bubbles.initial_velocity_max = 1.05
	_bubbles.scale_amount_min = 0.6
	_bubbles.scale_amount_max = 1.35
	var mesh := SphereMesh.new()
	mesh.radius = 0.058
	mesh.height = 0.116
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.96, 1.0, 0.82)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.85, 1.0)
	mat.emission_energy_multiplier = 0.25
	mesh.material = mat
	_bubbles.mesh = mesh
	add_child(_bubbles)


func _make_burst(particle_name: String, amount: int, size: Vector3, color: Color, speed_min: float, speed_max: float, gravity: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = particle_name
	p.amount = amount
	p.lifetime = 0.85
	p.one_shot = true
	p.explosiveness = 0.92
	p.emitting = false
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.45
	p.direction = Vector3.UP
	p.spread = 58.0
	p.gravity = Vector3(0.0, gravity, 0.0)
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.angular_velocity_min = -220.0
	p.angular_velocity_max = 220.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.22
	mesh.material = mat
	p.mesh = mesh
	add_child(p)
	return p


func _build_bursts() -> void:
	# 碎冰：扁平的白色冰块向上飞溅；水花：细小淡蓝水珠
	_burst = _make_burst("IceShards", 16, Vector3(0.16, 0.045, 0.12), Color(0.80, 0.93, 1.0, 1.0), 2.2, 4.4, -12.0)
	_splash = _make_burst("WaterSplash", 22, Vector3(0.07, 0.09, 0.07), Color(0.72, 0.90, 1.0, 0.85), 1.8, 3.4, -10.0)
	var splash_mat := _splash.mesh.surface_get_material(0) as StandardMaterial3D
	if splash_mat != null:
		splash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


func _build_ring() -> void:
	_ring = MeshInstance3D.new()
	_ring.name = "SplashRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.80
	torus.rings = 24
	torus.ring_segments = 6
	_ring.mesh = torus
	_ring.rotation.x = 0.0
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(0.82, 0.95, 1.0, 0.72)
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(0.72, 0.90, 1.0)
	_ring_mat.emission_energy_multiplier = 0.25
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)


func _spawn_ring(world_pos: Vector3, from_scale: float, to_scale: float, duration: float) -> void:
	if _ring == null:
		return
	if _ring_tween != null and _ring_tween.is_valid():
		_ring_tween.kill()
	_ring.visible = true
	_ring.global_position = Vector3(world_pos.x, zone.surface_y + 0.025, world_pos.z)
	_ring.scale = Vector3.ONE * from_scale
	_ring_mat.albedo_color = Color(0.82, 0.95, 1.0, 0.72)
	_ring_tween = create_tween()
	_ring_tween.set_parallel(true)
	_ring_tween.tween_property(_ring, "scale", Vector3.ONE * to_scale, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_ring_tween.tween_property(_ring_mat, "albedo_color:a", 0.0, duration)
	_ring_tween.chain().tween_callback(func() -> void: _ring.visible = false)


func _build_sounds() -> void:
	var streams := {"crack": CRACK_SOUND, "break": BREAK_SOUND, "splash": SPLASH_SOUND}
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.name = "LakeSfx%d" % i
		p.volume_db = -8.0
		add_child(p)
		_sounds.append(p)


func _play_sound(kind: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _sounds.is_empty():
		return
	var stream: AudioStream = null
	match kind:
		"crack":
			stream = CRACK_SOUND
		"break":
			stream = BREAK_SOUND
		"splash":
			stream = SPLASH_SOUND
	if stream == null:
		return
	var p := _sounds[_sound_cursor]
	_sound_cursor = (_sound_cursor + 1) % _sounds.size()
	p.stream = stream
	p.volume_db = (-6.0 if kind != "crack" else -13.0) + volume_db
	p.pitch_scale = clampf(pitch, 0.55, 1.6)
	p.play()

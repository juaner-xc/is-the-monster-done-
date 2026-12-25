extends Node3D
## 第三章引导：与第一章同源的滑翔星芒。按 G 时从玩家当前位置飞出一枚奥术星芒，
## 拖紫金星尘尾迹，指向当前目标；离目标较近时同时在目标脚下亮起法阵。
## 路径沿用旧版 ch03_magic_guide 的可见图寻路（绕开长桌、走门与过道）。
const FX := preload("res://scripts/final_boss_magic_fx.gd")
const GuideFx := preload("res://scripts/guide_glide_fx.gd")
const COUNT := 16
const GLIDE_DISTANCE := 4.2
const GLIDE_TIME := 2.0
const PAUSE_TIME := 0.32
const REFRESH := 0.24
const MIN_GLIDE := 0.6
const SIGIL_RANGE := 7.0

var hall: Node3D
var target: Node3D
var _fx
var _path: Array[Vector3] = []
var _refresh := 0.0
var _pause := 0.0
var _pulse := 0.0
var _last_at := Vector3.INF
var _last_goal := Vector3.INF
var _target_mark: MeshInstance3D
var _graph := AStar3D.new()
var _graph_phase := -1


func setup(scene: Node3D) -> void:
	hall = scene


func _ready() -> void:
	_fx = GuideFx.new()
	_fx.name = "ArcaneGlide"
	_fx.echo_enabled = true
	add_child(_fx)
	_apply_style()
	_target_mark = FX.sigil(self, 0.78, Color("d6a1ff"), Vector3.ZERO, 0.7)
	_target_mark.name = "GuideDestinationSigil"
	_target_mark.hide()


# ------------------------------------------------------------------ 外观主题

func _apply_style() -> void:
	if _fx == null:
		return
	# 运动参数与第一章一致：悬浮 0.48m，中点抬高 0.25m，左右轻摆。
	_fx.hover_height = 0.48
	_fx.arc_height = 0.25
	_fx.sway_amp = 0.21
	_fx.arrival_snap = 0.85
	_fx.main_scale = 0.90
	_fx.core_scale = 0.56
	_fx.halo_size = 0.66
	_fx.trail_size = 1.0
	_fx.echo_lags = [0.34, 0.62]
	# 星尘尾迹：比火星更轻、更飘，横向散得更开，寿命更长。
	_fx.float_up = Vector2(0.06, 0.28)
	_fx.drift_back = Vector2(0.12, 0.42)
	_fx.side_scatter = 0.30
	_fx.spark_life = Vector2(0.42, 0.88)
	_fx.spark_size = Vector2(0.036, 0.11)
	_fx.spark_twinkle = 16.0
	_fx.apply_theme(
		_build_star_mesh(), _build_star_core_mesh(),
		Color(0.78, 0.58, 1.0, 1.0), Color(1.0, 0.93, 0.72, 1.0), Color(0.66, 0.38, 1.0, 1.0),
		[Color("#b06cff"), Color("#ffd76a"), Color("#f4e8ff")], [0.44, 0.34, 0.22])


## 奥术星芒：四长四短的八尖星 + 中心星环 + 四颗对角星点 + 一圈细碎星尘。
func _build_star_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var dir := Vector2.UP.rotated(TAU * float(i) / 4.0)
		GuideFx.add_diamond(st, Vector2.ZERO, dir, 0.170, 0.030, 0.0)
		GuideFx.add_diamond(st, Vector2.ZERO, dir.rotated(PI * 0.25), 0.086, 0.018, 0.0)
	# 中心星环（镂空环带）
	GuideFx.add_ring(st, Vector2.ZERO, 0.054, 0.038, 20, 0.002)
	# 四颗对角星点
	for i in 4:
		var ang := TAU * (float(i) + 0.5) / 4.0
		var dir := Vector2(cos(ang), sin(ang))
		GuideFx.add_diamond(st, dir * 0.205, dir, 0.032, 0.013, 0.001)
	# 与外圈虚化雪点呼应的细碎星尘
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 10:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(0.225, 0.300)
		var r := rng.randf_range(0.006, 0.012)
		var dir := Vector2(cos(ang), sin(ang))
		GuideFx.add_diamond(st, dir * dist, Vector2.UP.rotated(ang), r * 1.5, r * 0.8, 0.001)
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	return mesh


## 星芯：金白色的小四芒星，压在星环中心。
func _build_star_core_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	GuideFx.add_diamond(st, Vector2.ZERO, Vector2.UP, 0.078, 0.022, 0.006)
	GuideFx.add_diamond(st, Vector2.ZERO, Vector2.RIGHT, 0.078, 0.022, 0.006)
	GuideFx.add_diamond(st, Vector2.ZERO, Vector2.UP.rotated(PI * 0.25), 0.042, 0.013, 0.006)
	GuideFx.add_diamond(st, Vector2.ZERO, Vector2.UP.rotated(-PI * 0.25), 0.042, 0.013, 0.006)
	GuideFx.add_polygon(st, GuideFx.regular_polygon(Vector2.ZERO, 0.022, 12), 0.007)
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	return mesh


# ------------------------------------------------------------------ 触发与推进

func set_target(value: Node3D) -> void:
	if target == value:
		return
	target = value
	_refresh = 0.0
	_pause = 0.0
	_last_at = Vector3.INF
	_last_goal = Vector3.INF
	_hide_all()


func restart() -> void:
	_refresh = 0.0
	_pause = 0.0
	_pulse = 0.0
	_last_at = Vector3.INF
	_last_goal = Vector3.INF
	if _eligible():
		_start_glide()


func _eligible() -> bool:
	return is_instance_valid(hall) and is_instance_valid(target) and target.visible and not get_tree().paused and not DeathRespawn.active and not hall.cinematic_active and not hall.panel.visible and not hall.seated and not hall.map_open and not hall.design_view and hall.travel_menu.page.is_empty() and hall.guide_time > 0.0 and is_instance_valid(hall.player) and hall.player.health > 0


func _hide_all() -> void:
	_pause = 0.0
	if _fx != null:
		_fx.hide_all()
	if is_instance_valid(_target_mark):
		_target_mark.hide()


func visible_spark_count() -> int:
	return _fx.visible_spark_count() if _fx != null else 0


func visible_effect_count() -> int:
	return _fx.visible_effect_count() if _fx != null else 0


func _start_glide() -> void:
	if _fx == null or not is_instance_valid(hall) or not is_instance_valid(hall.player):
		return
	var at := _flat(hall.player.global_position)
	var goal := _goal_point()
	_last_at = at
	_last_goal = goal
	_path = route_points(at, goal)
	_update_sigil()
	if _fx.play_path(_path, GLIDE_TIME, GLIDE_DISTANCE):
		_pause = 0.0
	else:
		_pause = PAUSE_TIME


func _process(delta: float) -> void:
	if not _eligible():
		_hide_all()
		return
	_pulse += delta
	var fade_out := smoothstep(0.0, 0.65, hall.guide_time)
	if _fx.is_playing():
		_fx.advance(delta, fade_out)
	elif _pause > 0.0:
		_pause -= delta
		if _pause <= 0.0:
			_start_glide()
	elif _path.size() >= 2:
		_start_glide()
	if _target_mark.visible:
		_target_mark.material_override.set_shader_parameter("strength", 0.65 * fade_out)


func _physics_process(delta: float) -> void:
	if not _eligible():
		return
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = REFRESH
	var at := _flat(hall.player.global_position)
	var goal := _goal_point()
	# 玩家走远或目标移动后，从新位置重新规划整条路径并起飞。
	if _last_at == Vector3.INF or at.distance_to(_last_at) > 2.4 or goal.distance_to(_last_goal) > 0.25:
		_start_glide()


func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x, 0.0, p.z)


func _goal_point() -> Vector3:
	var goal := _flat(target.global_position)
	var id := String(target.get_meta("interaction_id", ""))
	if id.begins_with("banquet_plate_"):
		# Plate interaction is at x=±2.30; stand in the gap outside the chair.
		goal.x = signf(goal.x) * 3.15
	return goal


func _update_sigil() -> void:
	if not is_instance_valid(_target_mark) or _path.size() < 2:
		if is_instance_valid(_target_mark):
			_target_mark.hide()
		return
	var total := 0.0
	for i in range(_path.size() - 1):
		total += _path[i].distance_to(_path[i + 1])
	if total > SIGIL_RANGE:
		_target_mark.hide()
		return
	var ground := _ground_at(_path[_path.size() - 1])
	if ground == Vector3.INF:
		_target_mark.hide()
		return
	_target_mark.global_position = ground + Vector3.UP * 0.055
	_target_mark.material_override.set_shader_parameter("strength", 0.65)
	_target_mark.show()


func _ray_clear(a: Vector3, b: Vector3) -> bool:
	var direction := (b - a).normalized()
	if a.distance_to(b) < 0.12: return true
	var side := Vector3(-direction.z, 0, direction.x)
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = [hall.player.get_rid()]
	# Keep clearance on both sides; the upper center ray also catches the tabletop.
	for offset in [side * 0.32 + Vector3.UP * 0.60, -side * 0.32 + Vector3.UP * 0.60, Vector3.UP * 1.04]:
		var query := PhysicsRayQueryParameters3D.create(a + offset, b + offset, 1, exclude)
		query.hit_from_inside = true
		if not space.intersect_ray(query).is_empty(): return false
	return true


func route_points(at: Vector3, goal: Vector3) -> Array[Vector3]:
	# Visibility graph through actual doors and the clear aisles on both sides
	# of the long table. Direct routes win when there is no obstacle.
	if _ray_clear(at, goal): return [at, goal]
	var waypoints: Array[Vector3] = [at, goal, Vector3(0,0,37), Vector3(0,0,30), Vector3(0,0,15.5), Vector3(0,0,13.1), Vector3(0,0,-12.0), Vector3(0,0,-26.0), Vector3(0,0,-30.0), Vector3(0,0,-64.0), Vector3(0,0,-68.0)]
	for side in [-1.0, 1.0]:
		for z in [-12.0, -7.0, 0.0, 7.0, 13.1]:
			waypoints.append(Vector3(side * 4.35, 0, z))
		for z in [17.0, 25.0]:
			waypoints.append(Vector3(side * 6.5, 0, z))
			waypoints.append(Vector3(side * 9.5, 0, z))
		waypoints.append(Vector3(side * 15, 0, 20))
		waypoints.append(Vector3(side * 23, 0, 20))
	# Static aisle links are cached per phase. Only test player/target links
	# as they move, avoiding hundreds of repeated physics queries.
	if _graph_phase != int(hall.phase) or _graph.get_point_count() == 0:
		_graph.clear()
		_graph_phase = int(hall.phase)
		for i in range(2, waypoints.size()): _graph.add_point(i, waypoints[i])
		for i in range(2, waypoints.size()):
			for j in range(i+1, waypoints.size()):
				if _ray_clear(waypoints[i], waypoints[j]):
					_graph.connect_points(i, j)
	for i in [0, 1]:
		if _graph.has_point(i): _graph.remove_point(i)
		_graph.add_point(i, waypoints[i])
	for i in [0, 1]:
		for j in range(2, waypoints.size()):
			if _ray_clear(waypoints[i], waypoints[j]):
				_graph.connect_points(i, j)
	var result := _graph.get_point_path(0, 1)
	if result.is_empty():
		# The interaction marker may sit inside furniture. Reach a nearby aisle.
		var best := INF
		for i in range(2, waypoints.size()):
			var distance := waypoints[i].distance_to(goal)
			if distance <= 2.7 and distance < best:
				var candidate := _graph.get_point_path(0, i)
				if candidate.size() > 1:
					best = distance
					result = candidate
	var path: Array[Vector3] = []
	for p in result: path.append(p)
	return path


func _ground_at(p: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.48, p - Vector3.UP * 0.6, 1, [hall.player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y < 0.5: return Vector3.INF
	return hit.position

extends Node3D
## 第二章火山引导：沿用第一章「雪花滑翔」的引导语言（一枚主粒子沿路线飞 2 秒 / 4 米，
## 带光晕、双残影与拖尾），主题换成余烬火种 + 火星尾迹。
## 自动循环滑翔：到达后停顿一下，再从玩家当前位置重新起飞；按 G（refresh_now）立即重播。
## 路线与目标判定沿用旧版 ch02_ember_guide 的 objective_point / route_points。
const OBJECTIVE := preload("res://scripts/chapter2/ch02_objective.gd")
const GuideFx := preload("res://scripts/guide_glide_fx.gd")
const HEIGHTS := [0.58, 5.23, 9.88, 14.53]
const STAIR_Z := [1.0, -18.0, -56.0]
const AXIS := -39.0
const RUN := 6.8
const COUNT := 16
const LENGTH := 4.0
const GLIDE_TIME := 2.0
const PAUSE_TIME := 0.34
const MIN_GLIDE := 1.2
const REFRESH := 0.12
const ECHOES := 2

## 火焰主轮廓（高约 1，宽约 0.58；y 向上，底端在 y≈-0.42）。
const EMBER_OUTLINE := [
	Vector2(0.0, 0.55), Vector2(0.15, 0.26), Vector2(0.27, 0.04), Vector2(0.29, -0.14),
	Vector2(0.20, -0.33), Vector2(0.0, -0.42), Vector2(-0.20, -0.33), Vector2(-0.29, -0.14),
	Vector2(-0.27, 0.04), Vector2(-0.15, 0.26),
]

@export_enum("Ember wisps", "Molten stardust") var guide_style: int = 0:
	set(value):
		guide_style = value
		if _fx != null:
			_apply_style()

var host: Node3D
var enabled := false

var _fx
var _path: Array[Vector3] = []
var _anchors: Array[Vector3] = []
var _directions: Array[Vector3] = []
var _fades: Array[float] = []
var _refresh := 0.0
var _pause := 0.0
var _restart := false
var _stage_id := ""
var _goal := Vector3.INF


func setup(scene: Node3D) -> void:
	host = scene


func _ready() -> void:
	_fx = GuideFx.new()
	_fx.name = "EmberGlide"
	_fx.echo_enabled = true
	add_child(_fx)
	_apply_style()


# ------------------------------------------------------------------ 外观主题

func _apply_style() -> void:
	if _fx == null:
		return
	var ember := guide_style == 0
	# 运动参数与第一章一致：悬浮 0.48m，滑翔中点抬高 0.24m，左右轻摆。
	_fx.hover_height = 0.48
	_fx.arc_height = 0.24
	_fx.sway_amp = 0.20
	_fx.arrival_snap = 0.85
	_fx.main_scale = 1.0
	_fx.core_scale = 0.52
	_fx.halo_size = 0.62 if ember else 0.52
	_fx.trail_size = 1.0
	_fx.echo_lags = [0.34, 0.60]
	# 火星尾迹：贴着火焰尾部向上飘，短命闪烁。
	_fx.float_up = Vector2(0.12, 0.38) if ember else Vector2(0.10, 0.32)
	_fx.drift_back = Vector2(0.12, 0.40)
	_fx.side_scatter = 0.24
	_fx.spark_life = Vector2(0.34, 0.70) if ember else Vector2(0.42, 0.86)
	_fx.spark_size = Vector2(0.050, 0.145) if ember else Vector2(0.040, 0.11)
	_fx.spark_twinkle = 21.0 if ember else 15.0
	if ember:
		_fx.apply_theme(
			_build_ember_mesh(), _build_ember_core_mesh(),
			Color(1.0, 0.50, 0.16, 1.0), Color(1.0, 0.92, 0.68, 1.0), Color(1.0, 0.46, 0.12, 1.0),
			[Color("#ff7a2a"), Color("#ffb85c"), Color("#fff1cf")], [0.46, 0.36, 0.18])
	else:
		_fx.apply_theme(
			_build_stardust_mesh(), _build_stardust_core_mesh(),
			Color(1.0, 0.76, 0.34, 1.0), Color(1.0, 0.96, 0.82, 1.0), Color(1.0, 0.66, 0.24, 1.0),
			[Color("#ffd27a"), Color("#ffe9b0"), Color("#fff7e0")], [0.46, 0.34, 0.20])


## 余烬火舌：中间一簇主火舌 + 左右两片外翻的小火舌 + 四粒飞溅火星。
func _build_ember_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline := PackedVector2Array(EMBER_OUTLINE)
	GuideFx.add_polygon(st, GuideFx.transform_outline(outline, 0.30, 0.0, Vector2(0.0, -0.03)), 0.0)
	GuideFx.add_polygon(st, GuideFx.transform_outline(outline, 0.13, -0.66, Vector2(-0.112, -0.085)), 0.002)
	GuideFx.add_polygon(st, GuideFx.transform_outline(outline, 0.125, 0.62, Vector2(0.110, -0.092)), 0.002)
	# 飞溅的火星（菱形小粒）
	GuideFx.add_diamond(st, Vector2(-0.135, 0.150), Vector2(-0.35, 1.0), 0.030, 0.013, 0.004)
	GuideFx.add_diamond(st, Vector2(0.125, 0.185), Vector2(0.42, 1.0), 0.036, 0.015, 0.004)
	GuideFx.add_diamond(st, Vector2(0.168, 0.090), Vector2(0.80, 0.60), 0.021, 0.009, 0.004)
	GuideFx.add_diamond(st, Vector2(-0.165, 0.045), Vector2(-0.90, 0.45), 0.019, 0.008, 0.004)
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	return mesh


## 火芯：主火舌的亮黄内焰。
func _build_ember_core_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline := PackedVector2Array(EMBER_OUTLINE)
	GuideFx.add_polygon(st, GuideFx.transform_outline(outline, 0.155, 0.0, Vector2(0.0, -0.072)), 0.006)
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	return mesh


## 熔火星尘：菱形晶核 + 六粒散开的熔金碎星。
func _build_stardust_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	GuideFx.add_diamond(st, Vector2(0.0, 0.0), Vector2.UP, 0.085, 0.050, 0.0)
	GuideFx.add_diamond(st, Vector2(0.0, 0.155), Vector2.UP, 0.036, 0.018, 0.002)
	GuideFx.add_diamond(st, Vector2(0.0, -0.150), Vector2.UP, 0.030, 0.016, 0.002)
	GuideFx.add_diamond(st, Vector2(-0.120, 0.030), Vector2(-1.0, 0.25), 0.034, 0.017, 0.002)
	GuideFx.add_diamond(st, Vector2(0.125, -0.020), Vector2(1.0, -0.20), 0.036, 0.018, 0.002)
	GuideFx.add_diamond(st, Vector2(-0.078, -0.100), Vector2(-0.60, -1.0), 0.020, 0.010, 0.002)
	GuideFx.add_diamond(st, Vector2(0.085, 0.105), Vector2(0.60, 1.0), 0.022, 0.011, 0.002)
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	return mesh


func _build_stardust_core_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	GuideFx.add_diamond(st, Vector2.ZERO, Vector2.UP, 0.045, 0.027, 0.006)
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	return mesh


# ------------------------------------------------------------------ 触发与推进

func set_enabled(value: bool) -> void:
	if enabled == value:
		return
	enabled = value
	_refresh = 0.0
	_pause = 0.0
	if not enabled:
		_hide_all()


## 按 G：立即从玩家当前位置重新滑翔一次。
func refresh_now() -> void:
	_refresh = 0.0
	_pause = 0.0
	if not enabled or not is_instance_valid(host):
		return
	var player := _player()
	if not is_instance_valid(player):
		return
	var stage := String(OBJECTIVE.stage().get("id", ""))
	var goal := objective_point(stage, player.global_position)
	if goal == Vector3.INF:
		_hide_all()
		return
	_stage_id = stage
	_goal = goal
	_launch(player)


func _player() -> Node3D:
	if not is_instance_valid(host):
		return null
	return host.get("player") as Node3D


func _hide_all() -> void:
	_goal = Vector3.INF
	_stage_id = ""
	_restart = false
	_path.clear()
	_anchors.clear()
	_directions.clear()
	_fades.clear()
	if _fx != null:
		_fx.hide_all()


func _physics_process(delta: float) -> void:
	if not enabled or not is_instance_valid(host) or _fx == null:
		return
	var player := _player()
	if not is_instance_valid(player):
		_hide_all()
		return
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = REFRESH
	var stage := String(OBJECTIVE.stage().get("id", ""))
	var at := player.global_position
	var goal := objective_point(stage, at)
	if goal == Vector3.INF:
		_hide_all()
		return
	if stage != _stage_id or _goal == Vector3.INF or goal.distance_to(_goal) > 0.5:
		_stage_id = stage
		_goal = goal
		_restart = true


func _process(delta: float) -> void:
	if not enabled or _fx == null or _goal == Vector3.INF or not is_instance_valid(host):
		return
	var player := _player()
	if not is_instance_valid(player):
		return
	if _restart:
		_restart = false
		_launch(player)
	if _fx.is_playing():
		_fx.advance(delta)
		return
	if _pause > 0.0:
		_pause -= delta
		if _pause > 0.0:
			return
	_launch(player)


func _launch(player: Node3D) -> void:
	if not is_instance_valid(player) or _goal == Vector3.INF:
		return
	var path: Array[Vector3] = route_points(player.global_position, _goal)
	var total := _route_length(path)
	if path.size() < 2 or total < MIN_GLIDE:
		_path = path
		_pause = 0.5
		if _fx != null:
			_fx.hide_all()
		return
	_path = path
	_refresh_anchors(total)
	if not _fx.play_path(path, GLIDE_TIME, LENGTH):
		_pause = PAUSE_TIME
		return
	_pause = 0.0


func visible_spark_count() -> int:
	return _fx.visible_spark_count() if _fx != null else 0


func visible_effect_count() -> int:
	return _fx.visible_effect_count() if _fx != null else 0


func _route_length(points: Array[Vector3]) -> float:
	var total := 0.0
	for i in range(points.size() - 1):
		total += points[i].distance_to(points[i + 1])
	return total


## 供调试/自检：记录本次滑翔路径上的采样点与切线（不参与视觉）。
func _refresh_anchors(total: float) -> void:
	_anchors.clear()
	_directions.clear()
	_fades.clear()
	var span := minf(LENGTH, total)
	for i in COUNT:
		var dist := float(i + 1) / float(COUNT) * span
		_anchors.append(_sample_route(_path, dist))
		_directions.append(_route_tangent(_path, dist))
		_fades.append(1.0)


func _sample_route(points: Array[Vector3], dist: float) -> Vector3:
	var remaining := dist
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var seg := a.distance_to(b)
		if seg <= 0.001:
			continue
		if remaining <= seg:
			return a.lerp(b, remaining / seg)
		remaining -= seg
	return points[points.size() - 1]


func _route_tangent(points: Array[Vector3], dist: float) -> Vector3:
	var a := _sample_route(points, maxf(0.0, dist - 0.14))
	var b := _sample_route(points, dist + 0.14)
	var d := b - a
	d.y = 0.0
	return d.normalized() if d.length() > 0.001 else Vector3.FORWARD


# ------------------------------------------------------------------ 目标与路线（沿用旧版逻辑）

func _node_pos(node: Variant) -> Vector3:
	if is_instance_valid(node) and node is Node3D:
		return node.global_position
	return Vector3.INF


func objective_point(stage: String, at: Vector3) -> Vector3:
	var hub: Node = host.get("workshop_hub")
	var blocks: Node = hub.get("_blocks") if is_instance_valid(hub) else null
	match stage:
		"recovery":
			return _node_pos(hub.get_node_or_null("Npc_resident_pipe")) if is_instance_valid(hub) else Vector3.INF
		"meet", "farewell":
			return _node_pos(host.get_node_or_null("TaoTao"))
		"clear":
			if not is_instance_valid(blocks):
				return Vector3.INF
			var candidates: Array = []
			var step := String(OBJECTIVE.stage().get("step", ""))
			var enemies: Array = blocks.get("_enemies")
			if step == "guard" and not enemies.is_empty():
				candidates.append(enemies[0])
			elif step == "valves":
				for valve in blocks.get("_valves"):
					if is_instance_valid(valve) and not valve.closed:
						candidates.append(valve)
			else:
				candidates = enemies

			var best := Vector3(AXIS, HEIGHTS[2], -44.0)
			var distance := INF
			for item in candidates:
				if is_instance_valid(item) and not item.is_queued_for_deletion():
					var d: float = item.global_position.distance_squared_to(at)
					if d < distance:
						distance = d
						best = item.global_position
			return best
		"station_cart":
			if not is_instance_valid(blocks):
				return Vector3.INF
			return _node_pos(blocks.get("_minecart"))
		"warehouse":
			var warehouse: Node = host.get("terrace_c")
			if not is_instance_valid(warehouse):
				return Vector3.INF
			if Ch02State.has("ch02.warehouse_signature_read"):
				for name_ in ["Ingredient_bread", "Ingredient_rice", "WarehouseRationCache"]:
					var item := warehouse.get_node_or_null(name_)
					if is_instance_valid(item) and not item.is_queued_for_deletion():
						return _node_pos(item)
				return _node_pos(warehouse)
			var target := "StorySignatureFile" if Ch02State.has("ch02.warehouse_manifest_read") else "StoryFreightRack"
			return _node_pos(warehouse.get_node_or_null(target))
		"cook":
			var kitchen: Node = host.get("terrace_b")
			return _node_pos(kitchen.get("_cooking_station")) if is_instance_valid(kitchen) else Vector3.INF
		"kitchen":
			# The cave host swaps the B/C script instances; terrace_b is the actual kitchen.
			var kitchen: Node = host.get("terrace_b")
			return _node_pos(kitchen.get("_story_record")) if is_instance_valid(kitchen) else Vector3.INF
		"tent", "soup":
			var tent: Node3D = host.get("tent_marker")
			if not is_instance_valid(tent):
				return Vector3.INF
			var spot := "TentDoorSpot"
			if Ch02State.has("ch02.tent_seen"):
				spot = "TentCookSpot" if Ch02State.has("ch02.diary_read") else "TentDiarySpot"
				if Ch02State.has("ch02.diary_read") and Ch02State.soup_phase == 2:
					spot = "TentSideValve"
			return _node_pos(tent.find_child(spot, true, false))
		"boss":
			if not is_instance_valid(blocks):
				return Vector3.INF
			return _node_pos(blocks.get("_boss") if Ch02State.has("ch02.console") else blocks.get("_console"))
		"elevator":
			return _node_pos(blocks.get("_elevator")) if is_instance_valid(blocks) else Vector3.INF
		"rift":
			return _node_pos(blocks.get("_rift")) if is_instance_valid(blocks) else Vector3.INF
	return Vector3.INF


func _level(y: float) -> int:
	var best := 0
	for i in range(1, HEIGHTS.size()):
		if absf(y - float(HEIGHTS[i])) < absf(y - float(HEIGHTS[best])):
			best = i
	return best


func _append(points: Array[Vector3], point: Vector3) -> void:
	if points[-1].distance_to(point) > 0.12:
		points.append(point)


func route_points(at: Vector3, goal: Vector3) -> Array[Vector3]:
	var points: Array[Vector3] = [at]
	var current := _level(at.y)
	var destination := _level(goal.y)
	# If already on a flight, continue to the correct end instead of changing
	# direction when the midpoint crosses the nominal floor-height threshold.
	for i in STAIR_Z.size():
		var z: float = STAIR_Z[i]
		if absf(at.x - AXIS) < 3.1 and at.z <= z + 0.15 and at.z >= z - RUN - 0.15:
			var t := clampf((z - at.z) / RUN, 0.0, 1.0)
			var expected := lerpf(HEIGHTS[i], HEIGHTS[i + 1] + 0.4, t)
			if absf(at.y - expected) < 1.25:
				if destination > i:
					_append(points, Vector3(AXIS, HEIGHTS[i + 1] + 0.4, z - RUN))
					current = i + 1
				else:
					_append(points, Vector3(AXIS, HEIGHTS[i], z))
					current = i
				break
	while current != destination:
		var up := destination > current
		var stair := current if up else current - 1
		var z: float = STAIR_Z[stair]
		var here := points[-1]
		# Side rooms connect via the central plaza, never diagonally over the edge.
		if current == 1 and absf(here.x - AXIS) > 5.0:
			_append(points, Vector3(here.x, HEIGHTS[1], -14.0))
			_append(points, Vector3(AXIS, HEIGHTS[1], -14.0))
		var low := Vector3(AXIS, HEIGHTS[stair], z)
		var high := Vector3(AXIS, HEIGHTS[stair + 1] + 0.4, z - RUN)
		_append(points, low if up else high)
		_append(points, high if up else low)
		current += 1 if up else -1
		if up:
			_append(points, Vector3(AXIS, HEIGHTS[current], z - RUN - 1.5))
	if destination == 1 and absf(points[-1].x - goal.x) > 7.0:
		_append(points, Vector3(points[-1].x, HEIGHTS[1], -14.0))
		_append(points, Vector3(goal.x, HEIGHTS[1], -14.0))
	# Target interaction nodes may sit on furniture; route to the floor beneath.
	# Tent interiors have their own raised slab, so retain its actual floor height.
	var final_y: float = HEIGHTS[destination]
	if _stage_id in ["tent", "soup"] and destination == 3:
		final_y = goal.y - 1.0
	_append(points, Vector3(goal.x, final_y, goal.z))
	return points

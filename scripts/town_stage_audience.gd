extends Node3D

const Homes := preload("res://scripts/town_audience_homes.gd")
const SPECTATORS := [
	{
		"route": [
			Vector3(-11, 0.06, 7), Vector3(-7, 0.06, 7), Vector3(-4.8, 0.06, 6.8), Vector3(-3.8, 0.06, 4.95),
		],
		"drop": Vector3(-2.75, 0.06, 6.0),
	},
	{
		"route": [
			Vector3(-6, 0.06, 16), Vector3(-5.7, 0.06, 12.4), Vector3(-4.3, 0.06, 9.7), Vector3(-2.58, 0.06, 6.81),
		],
		"drop": Vector3(-0.86, 0.06, 7.1),
	},
	{
		"route": [
			Vector3(5.85, 0.06, 17.5), Vector3(5.85, 0.06, 12.5), Vector3(4.9, 0.06, 10), Vector3(2.64, 0.06, 6.83),
		],
		"drop": Vector3(0.86, 0.06, 7.05),
	},
	{
		"route": [
			Vector3(11, 0.06, 7), Vector3(8, 0.06, 7.6), Vector3(5.7, 0.06, 7.6), Vector3(3.78, 0.06, 5.05),
		],
		"drop": Vector3(2.71, 0.06, 6.24),
	},
]
# Stage-local lane points from the authored Christmas house doors to the square.
const HOUSEHOLDS := [
	["a01b35b0", [4, 8], [
		Vector2(-48.2, 42.6), Vector2(-46.5, 38.6), Vector2(-41.5, 34.5), Vector2(-41.5, 32.5), Vector2(-12, 8),
	]],
	["893f3ead", [10, 14], [
		Vector2(-39.5, 66.8), Vector2(-42.5, 63), Vector2(-34, 38), Vector2(-28.5, 24), Vector2(-12, 11),
	]],
	["bbea186d", [0, 6], [
		Vector2(-29.0, -41.4), Vector2(-24, -38), Vector2(-13, -27), Vector2(-13, 3), Vector2(-12, 4),
		Vector2(-12, 5), Vector2(-11, 6), Vector2(-11, 7),
	]],
	["6fa79905", [1, 12], [
		Vector2(-15, 77.5), Vector2(1, 28.5), Vector2(0.5, 26), Vector2(-6, 16),
	]],
	["e784b820", [5, 9, 15], [
		Vector2(73, 45), Vector2(50, 22), Vector2(40, 22), Vector2(39, 21), Vector2(38, 21),
		Vector2(37, 20), Vector2(36, 20), Vector2(35, 19), Vector2(33, 19), Vector2(32, 18),
		Vector2(31, 18), Vector2(30, 17), Vector2(29, 17), Vector2(28, 16), Vector2(27, 16),
		Vector2(26, 15), Vector2(25, 15), Vector2(24, 14), Vector2(22, 14), Vector2(21, 13),
		Vector2(20, 13), Vector2(19, 12), Vector2(18, 12), Vector2(17, 11), Vector2(16, 11),
		Vector2(15, 10), Vector2(14, 10), Vector2(13, 9), Vector2(12, 9),
	]],
	["1239c116", [2, 11, 13], [
		Vector2(25, 72), Vector2(25, 65), Vector2(7, 47), Vector2(7, 16),
	]],
	["07e5c264", [3, 7], [
		Vector2(48.6, -47.2), Vector2(50.0, -43.5), Vector2(52.5, -43.5), Vector2(13, 6),
	]],
]
const RESIDENT_NAMES := [
	"麦穗", "梨灯", "莓果", "蜜罐", "茶壶", "栗壳", "小乳酪", "团团",
	"黑麦", "青梨", "栗糕", "果酱", "青瓷", "白栗", "金芝", "雪饺",
]
const SKIN_COLORS := [
	Color("c08c53"), Color("ddb943"), Color("d2819d"), Color("b77a48"),
	Color("648d95"), Color("914d3e"), Color("f0c86b"), Color("eddebc"),
	Color("785047"), Color("a5be5b"), Color("a77b5b"), Color("ad5672"),
	Color("87b2a6"), Color("be845e"), Color("e1a653"), Color("d6d2ec"),
]
const CLOTHING_COLORS := [
	Color("5c8568"), Color("795087"), Color("56849b"), Color("72935c"),
	Color("ba745e"), Color("db9c69"), Color("7b536b"), Color("bc6f62"),
	Color("aa645d"), Color("578293"), Color("50716c"), Color("d49d6b"),
	Color("686399"), Color("5e7b9b"), Color("a16b53"), Color("648f80"),
]
const EXTRA_ROUTES := [
	[Vector2(-12.3, 8.4), Vector2(-9.1, 7.9), Vector2(-6.1, 6.3), Vector2(-5.1, 5.15)],
	[Vector2(12.1, 8.7), Vector2(9.3, 8.3), Vector2(6.2, 6.45), Vector2(5.15, 5.15)],
	[Vector2(-13.0, 6.0), Vector2(-8.0, 5.8), Vector2(-5.5, 4.45), Vector2(-2.55, 5.10)],
	[Vector2(13.0, 5.7), Vector2(8.0, 5.85), Vector2(5.55, 4.45), Vector2(2.55, 5.12)],
	[Vector2(-12.4, 10.8), Vector2(-9.0, 10.0), Vector2(-6.3, 8.0), Vector2(-5.32, 7.35)],
	[Vector2(12.2, 10.65), Vector2(9.0, 10.0), Vector2(6.4, 8.4), Vector2(5.37, 7.35)],
	[Vector2(-7.7, 16.1), Vector2(-7.4, 12.4), Vector2(-6.2, 9.2), Vector2(-3.9, 6.85)],
	[Vector2(7.1, 16.5), Vector2(7.1, 12.9), Vector2(6.15, 9.7), Vector2(3.95, 6.85)],
	[Vector2(-3.75, 18.15), Vector2(-3.7, 13.3), Vector2(-2.95, 10.4), Vector2(-2.55, 8.55)],
	[Vector2(5.0, 19.2), Vector2(5.3, 14.4), Vector2(4.5, 11.1), Vector2(2.58, 8.58)],
	[Vector2(-9.35, 14.5), Vector2(-8.8, 11.6), Vector2(-6.4, 10.35), Vector2(-4.0, 8.73)],
	[Vector2(9.6, 14.3), Vector2(8.6, 12.3), Vector2(6.15, 10.75), Vector2(4.08, 8.79)],
]
const HEIGHTS := [1.45, 1.49, 1.43, 1.65, 1.60, 1.30, 1.35, 1.46, 1.19, 1.37, 1.57, 1.53, 1.17, 1.63, 1.55, 1.33]
const PICKUP_RADIUS := 0.76
const COINS_PER_PICKUP := 5
const WALK_SPEED := 4.2
const DISTANT_ARRIVAL_SPEED := 13.0
const CHEER_HOLD := 1.55
const APPLAUSE := preload("res://assets/Audio/town_applause.wav")
const CLAP_START := 0.052
const CLAP_END := 0.285

var overview := Marker3D.new()
var _beat_clap := AudioStreamPlayer3D.new()
var _spectators: Array[Node3D] = []
var _routes: Array[Curve3D] = []
var _route_offsets: Array[float] = []
var _left_feet: Array[Node3D] = []
var _right_feet: Array[Node3D] = []
var _home_yaws: Array[float] = []
var _approach_offsets: Array[float] = []
var _ground_coins: Array[MeshInstance3D] = []
var _coin_mesh := CylinderMesh.new()
var _coin_material := StandardMaterial3D.new()
var _walk_tween: Tween
var _walk_duration := 0.0
var _last_toss: Tween
var _departure_at := 0.0
var _returning := false
var _departure: Tween
var _retry_after := 0
var _player: CharacterBody3D
var _applause := AudioStreamPlayer3D.new()


func _ready() -> void:
	set_process(false)
	overview.name = "AudienceView"
	overview.position = Vector3(0.8, 6.7, 15.8)
	add_child(overview)
	overview.look_at(to_global(Vector3(0, 0.9, 4.8)))
	_spawn_spectators()

	_coin_mesh.top_radius = 0.115
	_coin_mesh.bottom_radius = 0.115
	_coin_mesh.height = 0.048
	_coin_mesh.radial_segments = 12
	_coin_material.albedo_color = Color("ffd064")
	_coin_material.metallic = 0.35
	_coin_material.roughness = 0.36
	_coin_material.emission_enabled = true
	_coin_material.emission = Color("eeb03f")
	_coin_material.emission_energy_multiplier = 0.28
	_applause.stream = APPLAUSE
	# Take the opening clap from the stage's 16-bit applause sample.
	var clap := AudioStreamWAV.new()
	clap.format = APPLAUSE.format
	clap.mix_rate = APPLAUSE.mix_rate
	clap.data = APPLAUSE.data.slice(
		roundi(APPLAUSE.mix_rate * CLAP_START) * 2, roundi(APPLAUSE.mix_rate * CLAP_END) * 2)
	_beat_clap.stream = clap
	_beat_clap.position = Vector3(0, 1, 4)
	_beat_clap.unit_size = 6.0
	_beat_clap.volume_db = -15.0
	add_child(_beat_clap)
	_applause.position = Vector3(0, 1, 6)
	_applause.unit_size = 6.0
	_applause.max_distance = 23.0
	_applause.volume_db = -7.0
	add_child(_applause)

	var remaining := RunState.town_tips_remaining()
	for index in SPECTATORS.size():
		var portion := _portion(remaining, index)
		var count := ceili(float(portion) / COINS_PER_PICKUP)
		for coin_index in count:
			var at := _drop_position(index, coin_index, count)
			var value := mini(COINS_PER_PICKUP, portion - coin_index * COINS_PER_PICKUP)
			_land_coin(_make_coin(at + Vector3.UP * 0.045, value))


func _spawn_spectators() -> void:
	var builder := Homes.new()
	var town := get_parent().get_parent()
	var household_routes: Array[Curve3D] = []
	household_routes.resize(RESIDENT_NAMES.size())
	_home_yaws.resize(RESIDENT_NAMES.size())
	for info in HOUSEHOLDS:
		var door := town.get_node_or_null("OpenableHouse_" + String(info[0])) as Node3D
		if door == null:
			continue
		var members: Array = info[1]
		var points: Array = info[2]
		var direction: Vector2 = (points[1] - points[0]).normalized()
		var door_side: Vector3 = global_basis.inverse() * door.door_horiz()
		var tangent := Vector2(door_side.x, door_side.z).normalized()
		var names := PackedStringArray()
		for slot in members.size():
			var index: int = members[slot]
			names.append(RESIDENT_NAMES[index])
			var offset := -1.65 if slot == 0 else 1.65 + (slot - 1) * 1.10
			var front: Vector2 = points[0] + tangent * offset
			var route := Curve3D.new()
			route.add_point(Vector3(front.x, 0.06, front.y))
			for at: Vector2 in points:
				if front != at:
					route.add_point(Vector3(at.x, 0.06, at.y))
			household_routes[index] = route
			_home_yaws[index] = atan2(direction.x, direction.y)
		door.resident_names_on_door(names)

	for index in RESIDENT_NAMES.size():
		var route := household_routes[index]
		if route == null:
			route = Curve3D.new()
		_approach_offsets.append(route.get_baked_length())
		if index < SPECTATORS.size():
			for at: Vector3 in SPECTATORS[index]["route"]:
				route.add_point(at)
		else:
			for at: Vector2 in EXTRA_ROUTES[index - SPECTATORS.size()]:
				route.add_point(Vector3(at.x, 0.06, at.y))
		var resident := builder.build_resident(index, HEIGHTS[index], SKIN_COLORS[index], CLOTHING_COLORS[index])
		resident.name = "Spectator_%02d" % (index + 1)
		resident.set_meta("resident_name", RESIDENT_NAMES[index])
		add_child(resident)
		_spectators.append(resident)
		_routes.append(route)
		_route_offsets.append(0.0)
		_left_feet.append(resident.get_node("LeftFoot"))
		_right_feet.append(resident.get_node("RightFoot"))
		_finish_walk(index, 0.0, false)


func gather() -> void:
	_returning = false
	if _departure != null:
		_departure.kill()
	_walk(true)


func disperse() -> void:
	if _returning:
		return
	_returning = true
	var delay := 0.35
	if _last_toss != null and _last_toss.is_running():
		delay = maxf(0.35, _departure_at - _last_toss.get_total_elapsed_time())
	_departure = create_tween()
	_departure.tween_interval(delay)
	_departure.tween_callback(_walk.bind(false))


func _walk(gathering: bool) -> void:
	if _walk_tween != null:
		_walk_tween.kill()
	_walk_tween = null
	_walk_duration = 0.0
	for index in _spectators.size():
		var start := _route_offsets[index]
		var target := _routes[index].get_baked_length() if gathering else 0.0
		if is_equal_approx(start, target):
			continue
		if _walk_tween == null:
			_walk_tween = create_tween().set_parallel(true)
		# Front rows head home last so the crowd opens from the back first.
		var stagger := index if gathering else _spectators.size() - 1 - index
		var delay := stagger * 0.115
		var near_start := start
		# Keep the final approach at walking pace while the pianist is waiting.
		var approach := _approach_offsets[index]
		if gathering and start < approach and approach < target:
			var distant_time := (approach - start) / DISTANT_ARRIVAL_SPEED
			_walk_tween.tween_method(_walk_step.bind(index, start, target), start, approach, distant_time).set_delay(delay)
			delay += distant_time
			near_start = approach
		var duration := absf(target - near_start) / WALK_SPEED
		_walk_duration = maxf(_walk_duration, duration + delay)
		_walk_tween.tween_method(_walk_step.bind(index, start, target), near_start, target, duration).set_delay(delay)
		_walk_tween.tween_callback(_finish_walk.bind(index, target, gathering)).set_delay(duration + delay)


func _walk_step(offset: float, index: int, start: float, target: float) -> void:
	var resident := _spectators[index]
	var curve := _routes[index]
	_route_offsets[index] = offset
	var stride := offset * TAU * 1.42
	var blend := clampf(minf(absf(offset - start), absf(offset - target)) / 0.42, 0.0, 1.0)
	var pace := sin(stride) * blend
	resident.position = curve.sample_baked(offset) + Vector3.UP * absf(pace) * 0.032
	_left_feet[index].position = Vector3(-0.22, 0.13 + maxf(pace, 0.0) * 0.11, 0.09 + pace * 0.13)
	_right_feet[index].position = Vector3(0.22, 0.13 + maxf(-pace, 0.0) * 0.11, 0.09 - pace * 0.13)
	var ahead := curve.sample_baked(clampf(offset + 0.35, 0.0, curve.get_baked_length()))
	var behind := curve.sample_baked(maxf(offset - 0.35, 0.0))
	var direction := (ahead - behind) * signf(target - start)
	if direction.length_squared() > 0.0001:
		resident.rotation.y = atan2(direction.x, direction.z)
	resident.rotation.z = pace * 0.042


func _finish_walk(index: int, target: float, gathering: bool) -> void:
	var resident := _spectators[index]
	_route_offsets[index] = target
	resident.position = _routes[index].sample_baked(target)
	resident.rotation.z = 0.0
	_left_feet[index].position = Vector3(-0.22, 0.13, 0.09)
	_right_feet[index].position = Vector3(0.22, 0.13, 0.09)
	if gathering:
		var direction := Vector3(0.0, 0.06, 1.3) - resident.position
		resident.rotation.y = atan2(direction.x, direction.z)
	else:
		resident.rotation.y = _home_yaws[index]


func celebrate(amount: int) -> float:
	if _last_toss != null and _last_toss.is_running():
		for index in SPECTATORS.size():
			var portion := _portion(amount, index)
			var count := ceili(float(portion) / COINS_PER_PICKUP)
			for coin_index in count:
				var at := _drop_position(index, coin_index, count)
				var value := mini(COINS_PER_PICKUP, portion - coin_index * COINS_PER_PICKUP)
				_land_coin(_make_coin(at + Vector3.UP * 0.045, value))
		disperse()
		return maxf(2.7, _departure_at - _last_toss.get_total_elapsed_time() + 0.75)
	var count := _spectators.size()
	var lead_in := 0.43
	if _walk_tween != null and _walk_tween.is_running():
		lead_in = maxf(lead_in, _walk_duration - _walk_tween.get_total_elapsed_time() + 0.08)
	var last_cheer := lead_in + (count - 1) * 0.055
	_departure_at = last_cheer + CHEER_HOLD
	_last_toss = create_tween().set_parallel(true)
	_last_toss.tween_callback(_applause.play).set_delay(lead_in)
	for i in count:
		_last_toss.tween_callback(_cheer.bind(i)).set_delay(lead_in + i * 0.055)
	for i in SPECTATORS.size():
		var portion := _portion(amount, i)
		if portion > 0:
			_last_toss.tween_callback(_throw_coins.bind(i, portion)).set_delay(lead_in + i * 0.11)
	_last_toss.tween_interval(_departure_at)
	disperse()
	return maxf(2.7, _departure_at + 0.75)


func _portion(amount: int, spectator: int) -> int:
	return ceili(float(amount - spectator) / SPECTATORS.size())


func mark_piano_beat() -> void:
	if not _spectators.is_empty() and (_last_toss == null or not _last_toss.is_running()):
		_cheer(0)
		_beat_clap.play()


func _cheer(index: int) -> void:
	var resident := _spectators[index]
	var cheer := create_tween()
	cheer.tween_property(resident, "rotation:x", 0.20, 0.16)
	cheer.tween_property(resident, "rotation:x", -0.07, 0.27)
	cheer.tween_property(resident, "rotation:x", 0.11, 0.16)
	cheer.tween_property(resident, "rotation:x", 0.0, 0.27)


func _throw_coins(index: int, amount: int) -> void:
	var resident := _spectators[index]
	var count := ceili(float(amount) / COINS_PER_PICKUP)
	for i in count:
		var start := resident.position + Vector3.UP * 0.96 + resident.basis.z * 0.31
		var end := _ground_position(_drop_position(index, i, count))
		var coin := _make_coin(start, mini(COINS_PER_PICKUP, amount - i * COINS_PER_PICKUP))
		var arc := create_tween()
		arc.tween_method(_fly_coin.bind(coin, start, end, i), 0.0, 1.0, 0.47 + i * 0.055)
		arc.tween_callback(_land_coin.bind(coin))


func _drop_position(spectator: int, index: int, count: int) -> Vector3:
	var target: Vector3 = SPECTATORS[spectator]["drop"]
	target.x += (index - (count - 1) * 0.5) * 0.44
	return target


func _make_coin(at: Vector3, value: int) -> MeshInstance3D:
	var coin := MeshInstance3D.new()
	coin.mesh = _coin_mesh
	coin.material_override = _coin_material
	coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	coin.position = at
	coin.set_meta("tip_value", value)
	if value > 1:
		coin.scale = Vector3(1.35, 1.0 + 0.25 * (value - 1), 1.35)
	add_child(coin)
	return coin


func _ground_position(target: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(
			to_global(target + Vector3.UP * 0.65), to_global(target - Vector3.UP * 1.5), 1)
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player != null:
		ray.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.normal.y > 0.60:
		target.y = to_local(hit.position).y
	return target + Vector3.UP * 0.045


func _fly_coin(progress: float, coin: MeshInstance3D, start: Vector3, end: Vector3, index: int) -> void:
	coin.position = start.lerp(end, progress) + Vector3.UP * sin(progress * PI) * (0.84 + index * 0.10)
	coin.rotation = Vector3(0.10 + TAU * 2.0 * progress, progress * 4.0, index * 0.12)


func _land_coin(coin: MeshInstance3D) -> void:
	_ground_coins.append(coin)
	set_process(true)


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if _player == null or not _player.is_physics_processing() or _player.health <= 0.0:
		return
	if _player.global_position.distance_squared_to(global_position) > 16.0 * 16.0:
		return
	if Time.get_ticks_msec() < _retry_after:
		return
	var nearby: Array[MeshInstance3D] = []
	for coin in _ground_coins:
		if _player.global_position.distance_squared_to(coin.global_position) < PICKUP_RADIUS * PICKUP_RADIUS:
			nearby.append(coin)
	if nearby.is_empty():
		return
	var amount := 0
	for coin in nearby:
		amount += int(coin.get_meta("tip_value", 1))
	if not RunState.collect_town_tips(amount):
		_retry_after = Time.get_ticks_msec() + 800
		return
	_show_pickup(to_local(_player.global_position), amount)
	for coin in nearby:
		_ground_coins.erase(coin)
		coin.queue_free()
	if _ground_coins.is_empty():
		set_process(false)


func _show_pickup(at: Vector3, amount: int) -> void:
	var label := Label3D.new()
	label.text = "+%d 金币" % amount
	label.position = at + Vector3.UP * 0.68
	label.modulate = Color("ffe19a")
	label.pixel_size = 0.0046
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)
	var rise := create_tween().set_parallel(true)
	rise.tween_property(label, "position:y", label.position.y + 0.66, 0.9)
	rise.tween_property(label, "modulate:a", 0.0, 0.36).set_delay(0.54)
	rise.chain().tween_callback(label.queue_free)


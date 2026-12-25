extends Node3D

const UiSfx := preload("res://scripts/ui_sfx.gd")
const SnowRoute := preload("res://scripts/snow_town_link.gd")
const FreightSite := preload("res://scripts/key_pickup.gd")
const MaodieTicketClerk := preload("res://scripts/maodie_ticket_clerk.gd")
const TICKET_CLERK_MODEL := "res://assets/models/ferris_white_fold.glb"
const StallArt := preload("res://scripts/snowball_stall_art.gd")
const MAODIE_HEIGHT := 1.87
const LOST_ITEMS := [
	["lost_scarf", "红围巾", Vector3(15.8, 0.0, 21.2)],
	["lost_bell", "铜铃", Vector3(17.8, 0.0, 43.8)],
	["lost_spoon", "木勺", Vector3(2.7, 0.0, 59.0)],
]
const BUCKET_X := [-2.5, 0.0, 2.5]
const BUCKET_REWARDS := [3, 5, 8]
const BUCKET_TICKET_REWARD := "snow_bucket_ticket"
const BUCKET_DEPTHS := [6.3, 6.55, 7.0]
const SNOWBALL_RADIUS := 0.29
const SNOWBALL_REST := Vector3(0, 0.34, 0)
const WAGON_REWARD := "wagon_change"

var host
var _lost_props: Array[Node3D] = []
var _return_box: Node3D
var _wagon: Node3D
var _wagon_board: MeshInstance3D
var _wagon_coins: Node3D
var _lane: Node3D
var _ball: MeshInstance3D
var _targets: Array[Node3D] = []
var _bells: Array[Node3D] = []
var _bell_tweens: Array[Tween] = []
var _stall_art := StallArt.new()
var _ball_arriving := false
var _ball_velocity := Vector3.ZERO
var _prompt: Label3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("snow_pan_targets")
	_build_lost_items()
	_build_lane()
	_build_ticket_counter()
	var freight := host.get_node("SnowWorld/KeyPickup") as Node3D
	_wagon = _anchor("LooseWagonBoard", freight.to_global(FreightSite.CART_AT + Vector3(2.45, 0.0, 0.0)))
	_wagon_board = _box(_wagon, Vector3(0, 0.29, 0), Vector3(0.74, 0.09, 0.65), "6e4934")
	_wagon_board.rotation.z = 0.47
	_wagon_coins = _coin_cluster(_wagon, Vector3(0.02, 0.045, 0.20))
	_sync_wagon()
	_prompt = _label(self, Vector3.ZERO, "")
	_prompt.hide()


func _process(_delta: float) -> void:
	_prompt.hide()
	if not _available():
		return
	var goal := _interaction_target(host.player.global_position)
	if goal.is_empty():
		return
	var point: Vector3 = goal.at
	_prompt.global_position = point + Vector3.UP * float(goal.height)
	_prompt.text = goal.text
	_prompt.show()


func _available() -> bool:
	return host.can_use_snow_side_activity() and host.player.is_physics_processing() \
		and host.player.health > 0.0 and not host.player.has_meta("opening_combat")


func _interaction_target(at: Vector3) -> Dictionary:
	for i in _lost_props.size():
		var part := _lost_props[i]
		if part.visible and part.global_position.distance_squared_to(at) < 3.25:
			return {"index": i, "at": part.global_position, "height": 0.96,
				"text": "F  捡起%s" % LOST_ITEMS[i][1]}
	if _return_box.global_position.distance_squared_to(at) < 4.2:
		var action := "F  归还失物" if not RunState.snow_lost_items.is_empty() else "F  查看招领木牌"
		return {"index": -1, "at": _return_box.global_position, "height": 1.55, "text": action}
	if not RunState.snow_side_rewards.has(WAGON_REWARD) and _wagon.global_position.distance_squared_to(at) < 5.0:
		return {"index": -2, "at": _wagon.global_position, "height": 0.80, "text": "左键挥锅 · 敲松木板"}
	if _ball_ready() and _lane.global_position.distance_squared_to(at) < 8.0:
		return {"index": -2, "at": _lane.global_position, "height": 0.98, "text": "挥锅把雪球打进桶里"}
	return {}


func interact() -> bool:
	if not _available():
		return false
	var goal := _interaction_target(host.player.global_position)
	if goal.is_empty() or goal.index == -2:
		return false
	if goal.index == -1:
		if RunState.snow_lost_items.is_empty():
			var message := "围巾、铜铃、木勺都回到主人手里了。" if _all_items_returned() else "风把镇民的围巾、铃铛和木勺吹跑了。沿雪路捡到的话，放进这个箱子吧。"
			host.hud.show_notice(message, "失物招领")
		else:
			var returned := RunState.return_snow_lost_items()
			if returned > 0:
				UiSfx.play_pickup(self)
				host.hud.show_notice("归还了 %d 件失物，收到 %d 枚金币。" % [returned, returned * 6], "镇民的谢礼")
			else:
				host.hud.show_notice("再试一次，失物还在你手里。")
		return true
	var item: Array = LOST_ITEMS[goal.index]
	if RunState.find_snow_lost_item(item[0]):
		_lost_props[goal.index].hide()
		UiSfx.play_pickup(self)
		host.hud.show_notice("捡到了%s。可以送到篝火广场路边的招领箱。" % item[1], "雪路上的失物")
	else:
		host.hud.show_notice("还没捡起来，再试一次。")
	return true


func _all_items_returned() -> bool:
	for item in LOST_ITEMS:
		if not RunState.snow_side_rewards.has(item[0]):
			return false
	return true


func _build_lost_items() -> void:
	_return_box = _anchor("LostPropertyBox", SnowRoute.BONFIRE_SQUARE + Vector3(-6.8, 0, -3.55))
	_box(_return_box, Vector3(0, 0.34, 0), Vector3(0.91, 0.64, 0.58), "5d3e33")
	for x in [-0.33, 0.33]:
		_box(_return_box, Vector3(x, 0.34, -0.30), Vector3(0.10, 0.68, 0.035), "a77f50")
	_box(_return_box, Vector3(0, 0.69, 0), Vector3(1.02, 0.15, 0.67), "8b5c42")
	_box(_return_box, Vector3(0, 1.02, 0), Vector3(0.96, 0.31, 0.085), "6c4736")
	_label(_return_box, Vector3(0, 1.04, -0.062), "失物招领")

	for i in LOST_ITEMS.size():
		var item: Array = LOST_ITEMS[i]
		var prop := _anchor(item[0], item[2])
		_lost_props.append(prop)
		var snow := _sphere(prop, Vector3(0.12, -0.09, 0.10), 0.42, "e2edf0")
		snow.scale = Vector3(1.45, 0.43, 0.91)
		match i:
			0:
				_box(prop, Vector3(0, 0.11, 0), Vector3(0.90, 0.045, 0.25), "a33148").rotation.y = 0.57
				_box(prop, Vector3(-0.19, 0.16, 0.15), Vector3(0.47, 0.046, 0.23), "b54252").rotation.y = -0.43
				for j in 5:
					_box(prop, Vector3(0.38 + j * 0.023, 0.13, -0.27 + j * 0.035), Vector3(0.12, 0.026, 0.023), "ede0b6")
			1:
				_cylinder(prop, Vector3(0, 0.19, 0), 0.12, 0.25, 0.33, "ca9a4c", 0.45).rotation.z = 0.36
				_sphere(prop, Vector3(-0.09, 0.40, 0.02), 0.065, "8a6236")
			2:
				_box(prop, Vector3(0, 0.11, 0), Vector3(0.52, 0.045, 0.083), "9c6441").rotation.y = 0.27
				_sphere(prop, Vector3(0.29, 0.12, -0.08), 0.14, "bd8962").scale = Vector3(1.4, 0.33, 1)
		prop.visible = not RunState.snow_lost_items.has(item[0]) and not RunState.snow_side_rewards.has(item[0])


func _build_lane() -> void:
	_lane = _anchor("SnowballLane", SnowRoute.WHEEL + Vector3(10.5, 0, 1.5))
	_ball = _sphere(_lane, SNOWBALL_REST, SNOWBALL_RADIUS, "dceaf0")
	_ball.name = "PracticeSnowball"
	_stall_art.build_lane(_lane, BUCKET_X, BUCKET_DEPTHS)
	for i in BUCKET_X.size():
		var bucket := Node3D.new()
		bucket.name = "BellBarrel%d" % (i + 1)
		bucket.position = Vector3(BUCKET_X[i], 0.0, -BUCKET_DEPTHS[i])
		_lane.add_child(bucket)
		_targets.append(bucket)
		var radius := _bucket_radius(i)
		_bells.append(_stall_art.build_bucket(bucket, radius, i))
		_bell_tweens.append(null)
		var reward := _stall_art.reward_label(bucket, radius)
		reward.name = "Reward"
		_sync_bucket(i)


func _build_ticket_counter() -> void:
	var counter := _anchor("FerrisTicketCounter", _lane.position + Vector3(-5.07, 0, 1.6))
	counter.rotation.y = .18
	_stall_art.build_counter(counter)

	var notice := _anchor("SnowballGameSign", _lane.position + Vector3(-2.93, 0, 1.03))
	notice.rotation.y = .17
	_stall_art.build_sign(notice)

	# 1.87 m versus the 1.70 m bare-headed hero. Set both feet on the snow.
	var clerk := MaodieTicketClerk.new()
	clerk.name = "FerrisTicketClerk"
	clerk.resident_id = "ferris_ticket_clerk"
	clerk.display_name = "耄耋"
	clerk.model_path = TICKET_CLERK_MODEL
	clerk.target_height = MAODIE_HEIGHT
	clerk.position = _lane.position + Vector3(3.73, 0, 2.27)
	clerk.rotation.y = .26
	clerk.prompt_text = "F · 和耄耋聊聊"
	clerk.dialogue = [
		"叫我耄耋就好。想坐摩天轮？有票就去轮子底下按 Enter。还没买到的话，把我这三只桶全打响，我送你一张。",
		"旁边的雪球滚桶是我开的。等客人时我自己做的，铜铃一响，我在这儿都听得见。",
		"第一回打响一个桶，我就给你金币。三只桶全打响，我送你一张门票。拿锅把雪球往桶里拍就行，玩这个不用买票。",
	]
	add_child(clerk)


func _bucket_radius(index: int) -> float:
	return [0.82, 0.67, 0.51][index]


func _sync_bucket(index: int) -> void:
	var reward := _targets[index].get_node("Reward") as Label3D
	reward.text = "已响铃" if RunState.snow_side_rewards.has("snow_bucket_%d" % index) else "%d 金币" % BUCKET_REWARDS[index]


func receive_pan_swing(player: Node3D, forward: Vector3) -> void:
	if player != host.player or not _available():
		return
	if not RunState.snow_side_rewards.has(WAGON_REWARD) and _in_swing(player, forward, _wagon, 2.2):
		_hit_wagon()
	elif _ball_ready() and _in_swing(player, forward, _ball, 2.05):
		var direction := Vector3(forward.x, 0, forward.z).normalized()
		_ball_velocity = direction * 10.5
		UiSfx.play_enemy_hit(self)


func _in_swing(player: Node3D, forward: Vector3, target: Node3D, reach: float) -> bool:
	var offset := target.global_position - player.global_position
	var flat := Vector3(offset.x, 0, offset.z)
	return absf(offset.y) < 1.22 and flat.length_squared() <= reach * reach \
		and (flat.is_zero_approx() or forward.dot(flat.normalized()) > 0.40)


func _hit_wagon() -> void:
	if not RunState.claim_snow_side_reward(WAGON_REWARD, 6):
		host.hud.show_notice("木板松动了，再敲一下。")
		return
	var motion := create_tween().set_parallel()
	motion.tween_property(_wagon_board, "rotation:z", 1.16, 0.21).set_trans(Tween.TRANS_BACK)
	motion.tween_property(_wagon_coins, "position", Vector3(0.35, 0.24, -0.24), 0.23)
	motion.chain().tween_property(_wagon_coins, "position", _wagon.to_local(host.player.global_position + Vector3.UP * 0.70), 0.32)
	motion.chain().tween_callback(_sync_wagon)
	UiSfx.play_reward(self, "bonus_earned")
	host.hud.show_notice("零钱从轮子旁滚了出来。获得 6 枚金币。", "旧运输车")


func _sync_wagon() -> void:
	if RunState.snow_side_rewards.has(WAGON_REWARD):
		_wagon_board.rotation.z = 1.16
		_wagon_coins.hide()


func _physics_process(delta: float) -> void:
	if _ball_velocity.is_zero_approx():
		return
	var start := _ball.position
	var end := start + _ball_velocity * delta
	var travel := end - start
	_ball.position = end
	var axis := Vector3.UP.cross(travel).normalized()
	if not axis.is_zero_approx():
		_ball.rotate(axis, travel.length() / SNOWBALL_RADIUS)
	for index in BUCKET_X.size():
		var entry := -float(BUCKET_DEPTHS[index])
		if start.z > entry and end.z <= entry:
			var crossing := start.lerp(end, (entry - start.z) / travel.z)
			if absf(crossing.x - BUCKET_X[index]) < _bucket_radius(index):
				_ball.position = crossing
				_finish_shot(index)
				return
	if end.z < -float(BUCKET_DEPTHS.back()) - 0.92 or end.z > 1.65 or absf(end.x) > 3.69:
		_reset_ball()


func _ball_ready() -> bool:
	return not _ball_arriving and _ball_velocity.is_zero_approx()


func _finish_shot(index: int) -> void:
	_ball_arriving = true
	_ball_velocity = Vector3.ZERO
	var bucket := _targets[index]
	var shell := bucket.get_node("HollowOakBarrel") as Node3D
	var height := 1.12 * _bucket_radius(index)
	var mouth := _lane.to_local(shell.to_global(Vector3.UP * (height * 0.56 + 0.09)))
	var inside := _lane.to_local(shell.to_global(Vector3.UP * (height * 0.18)))
	var sink := create_tween()
	sink.tween_property(_ball, "position", mouth, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	sink.tween_callback(_ring_bucket.bind(index))
	sink.tween_property(_ball, "position", inside, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	sink.parallel().tween_property(_ball, "scale", Vector3.ONE * 0.45, 0.16)
	sink.tween_callback(_reset_ball)


func _reset_ball() -> void:
	_ball_arriving = false
	_ball.position = SNOWBALL_REST
	_ball.scale = Vector3.ONE
	_ball.rotation = Vector3.ZERO
	_ball.reset_physics_interpolation()
	_ball_velocity = Vector3.ZERO


func _ring_bucket(index: int) -> void:
	var bucket := _targets[index]
	var bell := _bells[index]
	if _bell_tweens[index] != null and _bell_tweens[index].is_running():
		_bell_tweens[index].kill()
	bell.rotation.z = 0.32
	_bell_tweens[index] = create_tween()
	_bell_tweens[index].tween_property(bell, "rotation:z", 0.0, 0.64).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var reward_id := "snow_bucket_%d" % index
	if RunState.snow_side_rewards.has(reward_id):
		UiSfx.play_one_shot(self, UiSfx.POT_HOVER, -9.0, 0.07)
		return
	if RunState.claim_snow_side_reward(reward_id, BUCKET_REWARDS[index]):
		UiSfx.play_reward(self, "bonus_earned")
		_sync_bucket(index)
		var coins := _coin_cluster(bucket, Vector3.UP * 0.75)
		var bounce := create_tween()
		bounce.tween_property(coins, "position:y", 0.56, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		bounce.tween_property(coins, "scale", Vector3.ZERO, 0.24)
		bounce.tween_callback(coins.queue_free)
		if _grant_bucket_ticket():
			UiSfx.play_reward(self, "bonus_earned")
			host.hud.show_notice("叮！获得 %d 枚金币。三只桶全响过了，再送你一张摩天轮门票！" % BUCKET_REWARDS[index], "耄耋的滚桶奖赏")
		else:
			host.hud.show_notice("叮！获得 %d 枚金币。" % BUCKET_REWARDS[index], "耄耋的滚桶奖赏")
	else:
		host.hud.show_notice("铃响了，再试一次就能领赏。")


func _grant_bucket_ticket() -> bool:
	for i in BUCKET_X.size():
		if not RunState.snow_side_rewards.has("snow_bucket_%d" % i):
			return false
	if RunState.has_item("ferris_ticket"):
		return false
	if not RunState.claim_snow_side_reward(BUCKET_TICKET_REWARD, 0):
		return false
	RunState.give_item("ferris_ticket")
	RunState.save_progress()
	return true


func _coin_cluster(parent: Node3D, at: Vector3) -> Node3D:
	var group := Node3D.new()
	parent.add_child(group)
	for index in 5:
		var coin := _cylinder(group, at + Vector3(0.18, 0.0, 0.0).rotated(Vector3.UP, index * TAU / 5.0),
			0.071, 0.071, 0.024, "e2b451", 0.54)
		coin.rotation = Vector3(0.34 * index, 0, index * 0.28)
	return group


func _anchor(node_name: String, at: Vector3) -> Node3D:
	var anchor := Node3D.new()
	anchor.name = node_name
	anchor.position = at
	add_child(anchor)
	return anchor


func _label(parent: Node3D, at: Vector3, title: String) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.text = title
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 36
	label.pixel_size = 0.0064
	label.outline_size = 8
	label.modulate = Color("ffe7af")
	label.outline_modulate = Color("34251e")
	parent.add_child(label)
	return label


func _box(parent: Node3D, at: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _piece(parent, at, mesh, color)


func _sphere(parent: Node3D, at: Vector3, radius: float, color: String) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2
	mesh.radial_segments = 16
	mesh.rings = 8
	return _piece(parent, at, mesh, color)


func _cylinder(parent: Node3D, at: Vector3, top: float, bottom: float, height: float,
		color: String, metallic := 0.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 16
	return _piece(parent, at, mesh, color, metallic)


func _piece(parent: Node3D, at: Vector3, mesh: Mesh, color: String, metallic := 0.0) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.metallic = metallic
	material.roughness = 0.83 - metallic * 0.55
	model.position = at
	model.mesh = mesh
	model.material_override = material
	parent.add_child(model)
	return model

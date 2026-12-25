extends Node3D
## Six persistent hidden ingredient gifts. Uses the existing snow-side reward save system.
const PENGUIN = preload("res://assets/models/snow_gift_penguin.glb")
const STANDEE = preload("res://scripts/snow_penguin_standee.gd")
const SFX = preload("res://scripts/ui_sfx.gd")
const PICKUP = preload("res://scripts/ingredient_pickup.gd")
const REACH := 2.35
const GREETING_PATH := "res://assets/Audio/Voice/Penguin/greeting.mp3"
const GUGUGAGA_PATH := "res://assets/Audio/Voice/Penguin/gugugaga.mp3"
const GREETING_ENTER := 4.2
const GREETING_EXIT := 6.0
const GREETING_COOLDOWN := 3.0
const SITES := [
	["penguin_lake", Vector3(29, 0, -46), 0.38, "ice", "冰块", 2],
	["penguin_grove", Vector3(39, 0, 18), -1.1, "mushroom", "蘑菇", 2],
	["penguin_wheel", Vector3(71, 0, -88), 2.1, "fruit", "水果", 2],
	["penguin_spring", Vector3(21, 0, 50), -1.7, "sweet_potato", "红薯", 2],
	["penguin_castle", Vector3(102, 0, -114), 0.9, "cream", "奶油", 2],
	["penguin_pass", Vector3(34, 0, -113), -0.5, "caramel", "焦糖", 2],
]
var host
var _birds: Array[Node3D] = []
var _prompt: Label3D
var _busy := false
var _voice_players: Array[AudioStreamPlayer3D] = []
var _greet_inside: Array[bool] = []
var _greet_cooldowns: Array[float] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var reference := STANDEE.get_reference()
	var greeting := load(GREETING_PATH) as AudioStream if ResourceLoader.exists(GREETING_PATH) else null
	var gugugaga := load(GUGUGAGA_PATH) as AudioStream if ResourceLoader.exists(GUGUGAGA_PATH) else greeting
	for i in SITES.size():
		var site: Array = SITES[i]
		var bird := Node3D.new()
		bird.name = site[0]
		add_child(bird)
		bird.position = site[1]
		bird.position.y = host._terrain_height(bird.position.x, bird.position.z) + 0.012
		bird.rotation.y = site[2]
		var model: Node3D = STANDEE.build(reference) if reference != null else PENGUIN.instantiate() as Node3D
		bird.add_child(model)
		model.scale = Vector3.ONE * (0.90 + float(i % 3) * 0.045)
		_birds.append(bird)
		var voice := AudioStreamPlayer3D.new()
		voice.name = "ApproachGreeting"
		# Alternate the six fixed sites: three of each greeting, unchanged between visits.
		voice.stream = greeting if i % 2 == 0 else gugugaga
		voice.position.y = 1.35
		voice.volume_db = -3.0
		voice.unit_size = 4.0
		voice.max_distance = 16.0
		bird.add_child(voice)
		_voice_players.append(voice)
		_greet_inside.append(false)
		_greet_cooldowns.append(0.0)
	_prompt = Label3D.new()
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.font_size = 34
	_prompt.pixel_size = 0.0065
	_prompt.outline_size = 7
	_prompt.modulate = Color("ffefd3")
	_prompt.outline_modulate = Color("30251f")
	_prompt.text = "F  领取企鹅的礼物"
	add_child(_prompt)
	_prompt.hide()

func _available() -> bool:
	return not _busy and host.can_use_snow_side_activity() and not host.snow_town.in_town \
		and host.player.is_physics_processing() and host.player.health > 0.0 \
		and not host.player.has_meta("opening_combat")

func _nearest() -> int:
	var best := REACH * REACH
	var result := -1
	for i in _birds.size():
		if RunState.snow_side_rewards.has(SITES[i][0]):
			continue
		var d := _birds[i].global_position.distance_squared_to(host.player.global_position)
		if d < best:
			best = d
			result = i
	return result

func _process(delta: float) -> void:
	_prompt.hide()
	if not _available():
		return
	_update_greetings(delta)
	var i := _nearest()
	if i >= 0:
		_prompt.text = "F  领取探索礼物 · %d/3" % RunState.snow_penguin_count() if RunState.snow_exploration_open and SITES[i][0] in RunState.SNOW_PENGUIN_IDS else "F  领取企鹅的礼物"
		_prompt.global_position = _birds[i].global_position + Vector3.UP * 2.03
		_prompt.show()

func _update_greetings(delta: float) -> void:
	for i in _birds.size():
		_greet_cooldowns[i] = maxf(0.0, _greet_cooldowns[i] - delta)
		var distance := _birds[i].global_position.distance_to(host.player.global_position)
		if distance > GREETING_EXIT:
			_greet_inside[i] = false
		elif distance <= GREETING_ENTER and not _greet_inside[i] and _greet_cooldowns[i] <= 0.0:
			_greet_inside[i] = true
			var voice := _voice_players[i]
			if voice.stream != null and not voice.playing:
				voice.play()
				_greet_cooldowns[i] = GREETING_COOLDOWN

func interact() -> bool:
	if not _available():
		return false
	var i := _nearest()
	if i < 0:
		return false
	var site: Array = SITES[i]
	if not RunState.claim_snow_side_reward(site[0], 0, site[3], site[5]):
		host.hud.show_notice("礼物暂时无法保存，请再试一次。", "雪原企鹅")
		return true
	_busy = true
	_prompt.hide()
	_present(i)
	return true

func _present(i: int) -> void:
	var bird := _birds[i]
	var site: Array = SITES[i]
	var wing := bird.find_child("GiftWing", true, false) as Node3D
	var socket := bird.find_child("GiftSocket", true, false) as Node3D
	var offset: Vector3 = host.player.global_position - bird.global_position
	var angle := atan2(offset.x, offset.z)
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(bird, "rotation:y", bird.rotation.y + wrapf(angle - bird.rotation.y, -PI, PI), 0.22)
	tw.tween_property(bird, "rotation:z", -0.07, 0.15)
	tw.tween_property(bird, "rotation:z", 0.0, 0.17)
	if is_instance_valid(wing):
		tw.parallel().tween_property(wing, "rotation:x", -1.37, 0.32)
	await tw.finished
	var gift := _make_gift(str(site[3]))
	add_child(gift)
	gift.global_position = socket.global_position if is_instance_valid(socket) else bird.global_position + Vector3.UP
	gift.scale = Vector3.ONE * 0.1
	var offer := create_tween().set_trans(Tween.TRANS_SINE)
	offer.tween_property(gift, "scale", Vector3.ONE, 0.25)
	offer.tween_interval(0.28)
	var from := gift.global_position
	offer.tween_method(func(t: float) -> void:
		if is_instance_valid(host.player) and is_instance_valid(gift):
			var dest: Vector3 = host.player.global_position + Vector3.UP * 0.85
			gift.global_position = from.lerp(dest, t) + Vector3.UP * sin(t * PI) * 0.35
			gift.rotation.y = t * TAU
	, 0.0, 1.0, 0.42)
	await offer.finished
	gift.queue_free()
	SFX.play_reward(self, "collected_item")
	host.hud.show_notice("获得 %s ×%d" % [site[4], site[5]], "企鹅的礼物")
	if is_instance_valid(wing):
		var rest := create_tween()
		rest.tween_property(wing, "rotation:x", 0.0, 0.32)
		await rest.finished
	_busy = false

func _make_gift(id: String) -> Node3D:
	var holder := Node3D.new()
	var path: String = PICKUP.MODEL_PATHS.get(id, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		var mesh := MeshInstance3D.new()
		mesh.mesh = SphereMesh.new()
		mesh.scale = Vector3.ONE * 0.24
		holder.add_child(mesh)
		return holder
	var model := (load(path) as PackedScene).instantiate() as Node3D
	holder.add_child(model)
	for shape in model.find_children("*", "CollisionShape3D", true, false):
		shape.disabled = true
	# Fit each existing ingredient model to a consistent hand-sized silhouette.
	var bounds := AABB()
	var first := true
	for item in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := item as MeshInstance3D
		var xf := mesh.transform
		var parent := mesh.get_parent()
		while parent is Node3D and parent != holder:
			xf = parent.transform * xf
			parent = parent.get_parent()
		var box: AABB = xf * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	if not first:
		var s := 0.42 / maxf(0.01, maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z)))
		model.scale *= s
		model.position = -bounds.get_center() * s
	return holder

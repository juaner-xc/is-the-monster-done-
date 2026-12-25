extends Node3D

const CHEST := preload("res://scenes/kendeqi_supply_chest.tscn")
const UiSfx := preload("res://scripts/ui_sfx.gd")
const Syrup := preload("res://scripts/cooking_syrup.gd")
const REACH := 2.05
const OPEN_ANGLE := -1.85
const HEAT := &"heat"
const ICE := &"ice"
const PAN := &"pan"
const GEAR := &"gear"
const LEVER := &"lever"
const SITES := [
	{"id": "snow_cache_cart", "title": "旧车后的木箱", "coins": 8,
		"approach": Vector3(30, 0, -8), "at": Vector3(42.4, 0, -5.7),
		"ingredient": "flour", "ingredient_label": "面粉", "amount": 2},
	{"id": "snow_cache_wheel", "title": "摩天轮的旧工具箱", "coins": 12,
		"approach": Vector3(65, 0, -80), "at": Vector3(53, 0, -91)},
	{"id": "snow_cache_hall", "title": "礼堂侧的旧运费箱", "coins": 18,
		"approach": Vector3(78, 0, -119), "at": Vector3(68, 0, -140)},
	{"id": "snow_cache_thaw", "title": "冻住的邮差钱匣", "coins": 16,
		"approach": Vector3(35, 0, 25), "at": Vector3(42, 0, 29),
		"locks": [HEAT], "hints": ["锁扣冻死了 · 用爆炒火圈化冰"]},
	{"id": "snow_cache_wheel_brake", "title": "摩天轮备用刹车匣", "coins": 20,
		"approach": Vector3(74, 0, -65), "at": Vector3(81, 0, -69),
		"gear_at": Vector3(83.6, 0.14, -71.4), "locks": [GEAR, LEVER],
		"hints": ["少了一枚齿轮 · 附近雪地里有金属反光", "齿轮装回去了 · 按 F 拉动拉杆"]},
	{"id": "snow_cache_pass_dispatch", "title": "山口邮运双扣箱", "coins": 30,
		"approach": Vector3(14, 0, -120), "at": Vector3(18, 0, -128),
		"locks": [HEAT, ICE],
		"hints": ["外扣被冰封 · 用爆炒火圈化冰", "内扣弹出来了 · 用冰沙弹冷却铜芯"],
		"note": "旧收据：晚到的邮差也留一盏灯。"},
	{"id": "snow_cache_syrup_seal", "title": "糖浆封住的食材箱", "coins": 0,
		"approach": Vector3(72, 0, -65), "at": Vector3(66, 0, -58),
		"locks": [ICE, PAN], "hints": ["糖浆黏住箱盖 · 用冰沙弹冻硬", "糖浆冻脆了 · 靠近用锅敲碎"],
		"syrup": true, "ingredient": "caramel", "ingredient_label": "焦糖", "amount": 2},
	{"id": "snow_cache_trickster", "title": "会溜走的小木箱", "coins": 0, "trickster": true,
		"approach": Vector3(48, 0, -47), "at": Vector3(49, 0, -54),
		"escape": Vector3(45, 0, -60)},
]

class CookingLock extends StaticBody3D:
	var chest_index: int
	var controller: Node3D

	func heat_distance(center: Vector3) -> float:
		return global_position.distance_to(center)

	func receive_fire_ring() -> void:
		controller._apply_cooking(chest_index, HEAT)

	func receive_ice_hit(_at: Vector3) -> void:
		controller._apply_cooking(chest_index, ICE)


var host
var _chests: Array[StaticBody3D] = []
var _gear_pickups: Dictionary = {}
var _trickster_index := -1
var _prompt: Label3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("snow_pan_targets")
	var snow := StandardMaterial3D.new()
	snow.albedo_color = Color("dce8f1")
	snow.roughness = 1.0
	var frost := SphereMesh.new()
	frost.material = snow
	frost.radial_segments = 12
	frost.rings = 6

	var packed_snow := StandardMaterial3D.new()
	packed_snow.albedo_color = Color("a9bbc9")
	packed_snow.roughness = 1.0
	var footprint := CapsuleMesh.new()
	footprint.radius = 0.095
	footprint.height = 0.30
	footprint.radial_segments = 8
	footprint.rings = 4
	footprint.material = packed_snow

	for index in SITES.size():
		var site: Dictionary = SITES[index]
		var chest := CHEST.instantiate() as StaticBody3D
		var at: Vector3 = site.at
		var toward_trail: Vector3 = site.approach - at
		chest.name = site.id
		chest.position = at + Vector3.UP * 0.025
		chest.rotation.y = atan2(toward_trail.x, toward_trail.z)
		add_child(chest)
		_chests.append(chest)

		var lid := chest.get_node("Lid") as Node3D
		_add_mesh(lid, frost, Vector3(-0.20, 0.194, 0.38), Vector3(0.72, 0.085, 0.55))
		_add_mesh(lid, frost, Vector3(0.15, 0.151, 0.17), Vector3(0.43, 0.073, 0.29))
		if site.get("trickster", false):
			_trickster_index = index
			_build_trickster(chest)
			if RunState.snow_side_rewards.has(site.id):
				chest.hide()
				chest.collision_layer = 0
		elif RunState.snow_side_rewards.has(site.id):
			lid.rotation.x = OPEN_ANGLE
		elif site.has("locks"):
			_add_cooking_lock(chest, index)
			if site.has("gear_at"):
				_add_mechanical_parts(chest, index)

		var trail_direction := toward_trail.normalized()
		var sideways := trail_direction.cross(Vector3.UP)
		var track_length := toward_trail.length() - 1.65
		var steps := ceili(track_length / 1.05)
		for step in range(steps + 1):
			var stride := float(step) / steps
			var point: Vector3 = site.approach - trail_direction * track_length * stride
			point += sideways * (0.12 * (1 if step % 2 == 0 else -1) + 0.85 * sin(stride * PI))
			point.y += 0.028
			var print_mesh := _add_mesh(self, footprint, point, Vector3(1.0, 1.0, 0.075))
			print_mesh.rotation = Vector3(PI / 2.0, chest.rotation.y, 0.0)
			print_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_prompt = Label3D.new()
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.modulate = Color("ffebb8")
	_prompt.outline_modulate = Color("261c16")
	_prompt.outline_size = 7
	_prompt.font_size = 34
	_prompt.pixel_size = 0.007
	_prompt.text = "F  打开宝箱"
	_prompt.hide()
	add_child(_prompt)


func _process(_delta: float) -> void:
	if not _available():
		_prompt.hide()
		return
	_try_trickster()
	var gear_index := _nearby_gear()
	if gear_index >= 0:
		_show_prompt(Vector3(_gear_pickups[gear_index].global_position) + Vector3.UP * 0.60, "F  拾取缺失的齿轮")
		return
	var index := _nearest_closed_chest()
	_prompt.visible = index >= 0
	if index >= 0:
		var element := _current_lock(index)
		var text := "F  查看锁扣"
		if element == LEVER:
			text = "F  拉动拉杆"
		elif element.is_empty():
			text = "F  开箱"
		_show_prompt(_chests[index].global_position + Vector3.UP * 1.06, text)


func interact() -> bool:
	if not _available():
		return false
	var gear_index := _nearby_gear()
	if gear_index >= 0:
		_apply_cooking(gear_index, GEAR)
		return true
	var index := _nearest_closed_chest()
	if index < 0:
		return false
	var site: Dictionary = SITES[index]
	var element := _current_lock(index)
	if element == LEVER:
		_apply_cooking(index, LEVER)
		return true
	if not element.is_empty():
		if not RunState.has_item("_milkfish_mechanism_seen") and not RunState.has_item("_milkfish_mechanism_pending"):
			RunState.give_item("_milkfish_mechanism_pending")
		var step := int(RunState.snow_chest_lock_steps.get(site.id, 0))
		host.hud.show_notice(site.hints[step], site.title)
		return true
	if not RunState.claim_snow_side_reward(site.id, site.coins, site.get("ingredient", ""), site.get("amount", 0)):
		host.hud.show_notice("宝箱还没打开，请再试一次。")
		return true

	_prompt.hide()
	var chest := _chests[index]
	var lid := chest.get_node("Lid") as Node3D
	var light := OmniLight3D.new()
	light.position = Vector3(0, 0.64, 0.14)
	light.light_color = Color("ffd48c")
	light.light_energy = 1.25
	light.omni_range = 1.9
	chest.add_child(light)
	var opening := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	opening.tween_property(lid, "rotation:x", OPEN_ANGLE, 0.46).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	opening.parallel().tween_property(light, "light_energy", 0.0, 0.72).set_delay(0.12)
	opening.tween_callback(light.queue_free)
	var rare := site.has("note") or int(site.coins) >= 20
	if rare and not RunState.has_item("_milkfish_rare_seen") and not RunState.has_item("_milkfish_rare_pending"):
		RunState.give_item("_milkfish_rare_pending")
	var opening_sound := "treasure_chest_reveal" if rare else ("material_chest_open" if site.has("locks") else "chest_opening")
	var reward_sound := "reward_notification" if rare else ("collected_item" if site.has("ingredient") else "bonus_earned")
	UiSfx.play_chest(self, opening_sound, reward_sound)
	var rewards: PackedStringArray = []
	if site.coins > 0:
		rewards.append("%d 枚金币" % site.coins)
	if site.has("ingredient"):
		rewards.append("%s ×%d" % [site.ingredient_label, site.amount])
	var reward := "获得 " + "、".join(rewards)
	if site.has("note"):
		reward += "\n" + site.note
	host.hud.show_notice(reward, site.title)
	return true


func _current_lock(index: int) -> StringName:
	var site: Dictionary = SITES[index]
	var locks: Array = site.get("locks", [])
	var step := int(RunState.snow_chest_lock_steps.get(site.id, 0))
	return locks[step] if step >= 0 and step < locks.size() else &""


func _apply_cooking(index: int, element: StringName) -> void:
	if _current_lock(index) != element or not _available():
		return
	var site: Dictionary = SITES[index]
	var step := int(RunState.snow_chest_lock_steps.get(site.id, 0))
	if not RunState.advance_snow_chest_lock(site.id, step + 1):
		host.hud.show_notice("锁扣进度未保存，请再试一次。", site.title)
		return
	var remaining := _current_lock(index)
	_update_cooking_lock(index)
	UiSfx.play_chest_unlock(self)
	if remaining.is_empty():
		host.hud.show_notice("锁扣松开了 · 靠近后按 F 开箱", site.title)
	else:
		host.hud.show_notice(site.hints[step + 1], site.title)


func _add_cooking_lock(chest: StaticBody3D, index: int) -> void:
	var lock := CookingLock.new()
	lock.name = "CookingLock"
	lock.chest_index = index
	lock.controller = self
	lock.position = Vector3(0.0, 0.64, 0.45)
	lock.collision_layer = 0
	lock.collision_mask = 0
	chest.add_child(lock)

	var box := BoxShape3D.new()
	box.size = Vector3(0.68, 0.52, 0.30)
	var target := CollisionShape3D.new()
	target.shape = box
	lock.add_child(target)

	var frozen_latch := Node3D.new()
	frozen_latch.name = "FrozenLatch"
	lock.add_child(frozen_latch)
	var frost := PrismMesh.new()
	frost.material = _seal_material(Color("83c7d9"), Color("467b9a"))
	var shard := _add_mesh(frozen_latch, frost, Vector3(0.0, 0.025, 0.06), Vector3(0.37, 0.32, 0.18))
	shard.rotation.z = 0.24
	shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var splinter := _add_mesh(frozen_latch, frost, Vector3(-0.15, -0.055, 0.11), Vector3(0.17, 0.21, 0.12))
	splinter.rotation.z = -0.42
	splinter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var brake_core := Node3D.new()
	brake_core.name = "BrakeCore"
	lock.add_child(brake_core)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.14
	rim.outer_radius = 0.22
	rim.rings = 16
	rim.ring_segments = 8
	rim.material = _seal_material(Color("b16c42"), Color("ff713d"))
	var spring := _add_mesh(brake_core, rim, Vector3(0.0, 0.08, 0.05), Vector3.ONE)
	spring.rotation.x = PI / 2.0
	spring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var core := BoxMesh.new()
	core.material = _seal_material(Color("75e6fd"), Color("2787a3"))
	var crystal := _add_mesh(brake_core, core, Vector3(0.0, 0.08, 0.09), Vector3(0.19, 0.19, 0.14))
	crystal.rotation.z = PI / 4.0
	crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var syrup := Node3D.new()
	syrup.name = "SyrupSeal"
	lock.add_child(syrup)
	if SITES[index].get("syrup", false):
		var drop := SphereMesh.new()
		drop.radial_segments = 12
		drop.rings = 6
		drop.material = _seal_material(Color("bd771f"), Color("af5913"))
		for i in 3:
			var drip := _add_mesh(syrup, drop, Vector3((i - 1) * 0.18, -0.10, 0.10), Vector3(0.26, 0.30 + 0.09 * (i % 2), 0.18))
			drip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_update_cooking_lock(index)


func _update_cooking_lock(index: int) -> void:
	var lock := _chests[index].get_node("CookingLock") as CookingLock
	var element := _current_lock(index)
	var is_syrup: bool = SITES[index].get("syrup", false)
	lock.get_node("FrozenLatch").visible = element == HEAT or (element == PAN and is_syrup)
	lock.get_node("BrakeCore").visible = element == ICE and not is_syrup
	lock.get_node("SyrupSeal").visible = is_syrup and element in [ICE, PAN]
	if _gear_pickups.has(index):
		_gear_pickups[index].visible = element == GEAR
		var lever := _chests[index].get_node("Lever") as Node3D
		lever.rotation.x = -0.7 if element.is_empty() else 0.33
		lever.get_node("InstalledGear").visible = element != GEAR
	lock.set_deferred("collision_layer", Syrup.ICE_TARGET_LAYER if element == ICE else 0)
	if element == HEAT:
		lock.add_to_group(Syrup.HEAT_TARGET_GROUP)
	else:
		lock.remove_from_group(Syrup.HEAT_TARGET_GROUP)


func _seal_material(color: Color, glow: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.57
	material.emission_enabled = true
	material.emission = glow
	material.emission_energy_multiplier = 0.42
	return material


func _available() -> bool:
	return host.can_use_snow_side_activity() and host.player.is_physics_processing() \
		and host.player.health > 0.0 and not host.player.has_meta("opening_combat")


func _show_prompt(at: Vector3, text: String) -> void:
	_prompt.global_position = at
	_prompt.text = text
	_prompt.show()


func _nearby_gear() -> int:
	for index in _gear_pickups:
		var gear: Node3D = _gear_pickups[index]
		if gear.visible and gear.global_position.distance_squared_to(host.player.global_position) < 1.8 * 1.8:
			return index
	return -1


func _add_mechanical_parts(chest: StaticBody3D, index: int) -> void:
	var gear_material := _seal_material(Color("b5996b"), Color("ffbd58"))
	var gear := Node3D.new()
	gear.name = "MissingBrakeGear"
	gear.position = SITES[index].gear_at
	add_child(gear)
	_gear_pickups[index] = gear
	_build_gear(gear, gear_material)

	var lever := Node3D.new()
	lever.name = "Lever"
	lever.position = Vector3(0.66, 0.59, 0.18)
	chest.add_child(lever)
	var handle := BoxMesh.new()
	handle.material = gear_material
	_add_mesh(lever, handle, Vector3(0, 0.18, 0), Vector3(0.06, 0.36, 0.06))
	_add_mesh(lever, handle, Vector3(0, 0.37, 0), Vector3(0.19, 0.07, 0.10))
	var installed := Node3D.new()
	installed.name = "InstalledGear"
	installed.position = Vector3(0, -0.13, 0.12)
	installed.rotation.x = PI / 2.0
	lever.add_child(installed)
	_build_gear(installed, gear_material)
	_update_cooking_lock(index)


func _build_gear(parent: Node3D, material: StandardMaterial3D) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.075
	ring.outer_radius = 0.19
	ring.rings = 16
	ring.ring_segments = 8
	ring.material = material
	_add_mesh(parent, ring, Vector3.ZERO, Vector3(1, 0.50, 1))
	var tooth := BoxMesh.new()
	tooth.material = material
	for i in 8:
		var angle := TAU * i / 8.0
		var part := _add_mesh(parent, tooth, Vector3(sin(angle), 0, cos(angle)) * 0.20, Vector3(0.095, 0.07, 0.115))
		part.rotation.y = angle


func receive_pan_swing(player: Node3D, forward: Vector3) -> void:
	if player != host.player or not _available():
		return
	var index := _nearest_closed_chest()
	if index < 0 or _current_lock(index) != PAN:
		return
	var offset := _chests[index].global_position - player.global_position
	offset.y = 0.0
	if forward.dot(offset.normalized()) > 0.25:
		_apply_cooking(index, PAN)


func _build_trickster(chest: StaticBody3D) -> void:
	var face := Node3D.new()
	face.name = "TricksterFace"
	chest.add_child(face)
	face.hide()
	var eye := SphereMesh.new()
	eye.radial_segments = 8
	eye.rings = 4
	eye.material = _seal_material(Color("ffe69a"), Color("ffb44c"))
	var boot := BoxMesh.new()
	boot.material = _seal_material(Color("493144"), Color("593654"))
	for side in [-1.0, 1.0]:
		_add_mesh(face, eye, Vector3(side * 0.18, 0.48, 0.43), Vector3(0.12, 0.17, 0.06))
		_add_mesh(face, boot, Vector3(side * 0.32, -0.05, 0.25), Vector3(0.17, 0.16, 0.27))


func _try_trickster() -> void:
	if _trickster_index < 0:
		return
	var site: Dictionary = SITES[_trickster_index]
	var chest := _chests[_trickster_index]
	if RunState.snow_side_rewards.has(site.id) or chest.global_position.distance_squared_to(host.player.global_position) > 3.8 * 3.8:
		return
	if not RunState.claim_snow_side_reward(site.id, 0):
		return
	chest.collision_layer = 0
	chest.get_node("TricksterFace").show()
	host.hud.show_notice("箱子长出小脚，啪嗒啪嗒溜进了雪地。", site.title)
	UiSfx.play_switch(self)
	var start := chest.position
	var destination: Vector3 = site.escape
	var escape := create_tween()
	for hop in 3:
		var landing := start.lerp(destination, float(hop + 1) / 3.0)
		var peak := start.lerp(destination, (float(hop) + 0.5) / 3.0) + Vector3.UP * 0.66
		escape.tween_property(chest, "position", peak, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		escape.tween_property(chest, "position", landing, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	escape.tween_callback(chest.hide)


func _nearest_closed_chest() -> int:
	var player_at: Vector3 = host.player.global_position
	var nearest := -1
	var best := REACH * REACH
	for index in _chests.size():
		if index == _trickster_index or RunState.snow_side_rewards.has(SITES[index].id):
			continue
		var distance := _chests[index].global_position.distance_squared_to(player_at)
		if distance < best:
			best = distance
			nearest = index
	return nearest


func _add_mesh(parent: Node3D, mesh: Mesh, at: Vector3, size: Vector3) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = at
	piece.scale = size
	parent.add_child(piece)
	return piece


extends Node3D
## 雪路旁的翻倒货车，先藏着豆奶的钥匙，回访时还有第 07 线的货箱。
const UiSfx := preload("res://scripts/ui_sfx.gd")
const CART_AT := Vector3(5.5, 0, 3.4)
const CHEST_AT := Vector3(3.2, 0, 4.8)
const KEY_AT := Vector3(0, 0, 0)
const TRACKS_AT := Vector3(3.6, 0, -3.05)
const WHEEL_AT := Vector3(5.8, 0, 0.1)
const JACK_AT := WHEEL_AT + Vector3(2.15, 0, 0)
const CASTLE_KEY_AT := WHEEL_AT + Vector3(0.03, 0.08, -0.87)
const WHEEL_LIFTED := "_snow_castle_wheel_lifted"
const WHEEL_TURNED := "_snow_castle_wheel_turned"

enum Point { CART, CHEST, CRATE_KEY, TRACKS, JACK, WHEEL, CASTLE_KEY }
const POINTS := [CART_AT, CHEST_AT, KEY_AT, TRACKS_AT, JACK_AT, WHEEL_AT, CASTLE_KEY_AT]
const REACH := [2.9, 2.9, 2.9, 1.85, 1.45, 1.55, 1.45]

var _key_mesh: Node3D
var _lid: Node3D
var _lock: MeshInstance3D
var _prompts: Array[Label3D] = []
var _nearest := -1
var _castle_key: Node3D
var _cart: Node3D
var _loose_axle: Node3D
var _loose_wheel: Node3D
var _lever: Node3D
var _puzzle_animating := false

func _ready() -> void:
	_build_site()
	_sync_visuals()

func _host():
	return get_tree().current_scene

func _opened() -> bool:
	return RunState.has_item("snow_transport_manifest")

func castle_key_target() -> Vector3:
	return to_global(CASTLE_KEY_AT)

func task_target() -> Vector3:
	if RunState.has_item("snow_old_crate_key") or _opened():
		return to_global(CHEST_AT)
	return to_global(KEY_AT if RunState.has_item("_snow_puzzle_cart_seen") else CART_AT)

func _mat(color: String, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.roughness = 0.85
	m.metallic = metallic
	return m

func _box(parent: Node3D, at: Vector3, dimensions: Vector3, color: String, tilt := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	part.mesh = mesh
	part.material_override = _mat(color)
	part.position = at
	part.rotation = tilt
	parent.add_child(part)
	return part

func _ice(parent: Node3D, at: Vector3, scale_: Vector3, tint := "a1d9ef") -> void:
	var part := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 7
	mesh.rings = 3
	part.mesh = mesh
	part.material_override = _mat(tint)
	part.position = at
	part.scale = scale_
	parent.add_child(part)

func _obstacle(parent: Node3D, at: Vector3, dims: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	parent.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dims
	collision.shape = shape
	body.add_child(collision)

func _wheel(parent: Node3D, at: Vector3, iced := true) -> Node3D:
	var wheel := Node3D.new()
	wheel.position = at
	wheel.rotation.y = PI * 0.5
	parent.add_child(wheel)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.54
	torus.outer_radius = 0.76
	torus.rings = 16
	torus.ring_segments = 8
	rim.mesh = torus
	rim.rotation.x = PI * 0.5
	rim.material_override = _mat("534134")
	wheel.add_child(rim)
	for i in 6:
		_box(wheel, Vector3.ZERO, Vector3(0.09, 1.18, 0.12), "826346", Vector3(0,0,i * PI / 6.0))
	_box(wheel, Vector3.ZERO, Vector3(0.28,0.28,0.23), "64666a")
	if iced:
		_ice(wheel, Vector3(0,-0.55,0), Vector3(0.95,0.40,0.45))
	return wheel

func _build_site() -> void:
	_cart = Node3D.new()
	_cart.name = "FrozenSupplyWagon"
	_cart.position = CART_AT + Vector3(0,0.68,0)
	_cart.rotation = Vector3(0.12, -0.35, -0.63)
	add_child(_cart)
	# 翻倒的车底、独立木板、铁轴、破损车辕和结冰车轮。
	_box(_cart, Vector3.ZERO, Vector3(2.6,0.24,3.9), "60432a")
	_obstacle(_cart, Vector3(0,0.4,0), Vector3(2.7,1.0,3.8))
	for i in 6:
		_box(_cart, Vector3((i-2.5)*0.42,0.19,0), Vector3(0.39,0.14,3.72), "956c45" if i%2==0 else "775537")
	for side in [-1.0,1.0]:
		for i in 3:
			_box(_cart, Vector3(side*1.28,0.34+i*0.31,0), Vector3(0.11,0.28,3.85), "815d3b")
		for z in [-1.65,1.65]:
			_box(_cart, Vector3(side*1.35,0.62,z), Vector3(0.20,1.34,0.22), "594029")
		_box(_cart, Vector3(side*0.7,0.03,2.4), Vector3(0.18,0.20,2.0), "68492f")
		_wheel(_cart, Vector3(side*1.52,-0.32,-1.0))
		_wheel(_cart, Vector3(side*1.52,-0.32,1.0))
	_box(_cart, Vector3(0,0.61,-1.94), Vector3(2.5,1.05,0.18), "997348")
	for i in 5:
		_box(_cart, Vector3(-1.15+i*0.54,1.17,-1.92), Vector3(0.48,0.10,0.26), "e0f2fa")
	for i in 7:
		_ice(self, CART_AT + Vector3(-1.9+i*0.55,0.12,-1.2+sin(i)*0.4), Vector3(0.75,0.40,0.7), "e5f3f7")
		_ice(self, CART_AT + Vector3(-2.2+i*0.6,0.10,1.7+cos(i)*0.4), Vector3(0.85,0.44,0.7), "eef9fa")
	# 货箱有独立铰链，打开后保持状态。
	var chest := Node3D.new()
	chest.name = "LockedFreightChest"
	chest.position = CHEST_AT
	add_child(chest)
	_box(chest, Vector3(0,0.11,0), Vector3(1.35,0.22,0.92), "765132")
	for x in [-0.61,0.61]:
		_box(chest, Vector3(x,0.43,0), Vector3(0.13,0.66,0.92), "765132")
	for z in [-0.40,0.40]:
		_box(chest, Vector3(0,0.43,z), Vector3(1.20,0.66,0.13), "765132")
	_box(chest, Vector3(0.12,0.26,0.03), Vector3(0.61,0.035,0.42), "d9c59a", Vector3(0,0.16,-0.03))
	_obstacle(chest, Vector3(0,0.36,0), Vector3(1.35,0.72,0.92))
	for i in 3:
		_box(chest, Vector3(0,0.16+i*0.20,0.47), Vector3(1.31,0.17,0.06), "9b7249")
	for x in [-0.48,0.48]:
		_box(chest, Vector3(x,0.36,0.49), Vector3(0.12,0.71,0.07), "5f666a")
	_lid = Node3D.new()
	_lid.position = Vector3(0,0.72,-0.46)
	chest.add_child(_lid)
	_box(_lid, Vector3(0,0.07,0.46), Vector3(1.43,0.20,1.00), "977046")
	for x in [-0.47,0.47]:
		_box(_lid, Vector3(x,0.18,0.46), Vector3(0.11,0.06,0.96), "62686b")
	_lock = _box(chest, Vector3(0,0.62,0.52), Vector3(0.24,0.27,0.13), "bd985c")
	_box(chest, Vector3(0,0.64,0.594), Vector3(0.075,0.11,0.015), "433927")
	_ice(chest, Vector3(-0.62,0.1,0.48), Vector3(0.5,0.28,0.48))
	# 跌倒的路标；钥匙藏在下沿，只有近处才有交互提示。
	var sign := Node3D.new()
	sign.name = "FallenSign"
	sign.position = Vector3(0.5,0.18,0.15)
	sign.rotation.z = deg_to_rad(78)
	add_child(sign)
	_box(sign, Vector3(0,0.45,0), Vector3(0.16,1.6,0.16), "6b4f33")
	_box(sign, Vector3(0,0.80,0.16), Vector3(1.1,0.36,0.10), "98754e")
	_box(sign, Vector3(0,0.79,0.22), Vector3(0.55,0.055,0.025), "5a4330")
	_key_mesh = _build_key("OldCrateKey", KEY_AT + Vector3(-0.15,0.11,0.30), "ddbb72")
	_ice(self, Vector3(0.24,0.045,0.37), Vector3(0.35,0.12,0.30))
	_build_wheel_puzzle()
	for at: Vector3 in POINTS:
		var prompt := Label3D.new()
		prompt.font_size = 48
		prompt.pixel_size = 0.008
		prompt.outline_size = 6
		prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		prompt.modulate = Color("fff0cf")
		prompt.position = at + Vector3.UP * 1.55
		prompt.hide()
		add_child(prompt)
		_prompts.append(prompt)

func _build_wheel_puzzle() -> void:
	var tracks := Node3D.new()
	tracks.name = "SkidMarks"
	tracks.position = TRACKS_AT
	add_child(tracks)
	for i in 6:
		var along := float(i) / 5.0
		var mark := TRACKS_AT.lerp(WHEEL_AT, along)
		_ice(tracks, mark - TRACKS_AT + Vector3(0, -0.015, 0), Vector3(0.34, 0.075, 0.56), "97b4bf")
	for side: float in [-1.0, 1.0]:
		var heel := _box(tracks, Vector3(side * 0.16, 0.026, -0.67 + side * 0.30),
			Vector3(0.12, 0.018, 0.29), "a3bcc4")
		heel.rotation.y = side * 0.35
	# On the road side the wheel has come off its axle and lies against the cart.
	_loose_axle = Node3D.new()
	_loose_axle.name = "JammedWheel"
	_loose_axle.position = WHEEL_AT
	add_child(_loose_axle)
	_loose_wheel = _wheel(_loose_axle, Vector3(0, 0.72, 0), false)
	_loose_wheel.rotation = Vector3(0.06, -0.22, 0.15)
	_box(_loose_axle, Vector3(0.04, 0.21, 0.03), Vector3(1.45, 0.14, 0.17), "574433")
	_ice(self, WHEEL_AT + Vector3(-0.35, 0.02, 0.21), Vector3(0.71, 0.24, 0.54))
	_ice(self, WHEEL_AT + Vector3(0.11, 0.02, -0.22), Vector3(0.53, 0.16, 0.48), "c4e3ec")

	_lever = Node3D.new()
	_lever.name = "WheelLever"
	_lever.position = WHEEL_AT + Vector3(1.17, 0.29, 0.03)
	add_child(_lever)
	_box(self, _lever.position - Vector3.UP * 0.15, Vector3(0.44, 0.26, 0.47), "504d4a")
	_box(_lever, Vector3(-0.04, 0, 0), Vector3(2.28, 0.13, 0.17), "7e583a")
	_box(_lever, Vector3(-1.03, 0, 0), Vector3(0.32, 0.15, 0.22), "535f62")
	for i in 4:
		_box(_lever, Vector3(0.78 + i * 0.062, 0, 0), Vector3(0.035, 0.155, 0.195), "526c70", Vector3(0, 0, 0.26))
	_lever.rotation.z = 0.12

	_castle_key = _build_key("LostIceCastleKey", CASTLE_KEY_AT, "a8e4f1")
	_castle_key.scale = Vector3.ONE * 1.45
	_castle_key.rotation.y = -0.68
	_castle_key.hide()


func _build_key(node_name: String, at: Vector3, tint: String) -> Node3D:
	var key := Node3D.new()
	key.name = node_name
	key.position = at
	add_child(key)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.065
	torus.outer_radius = 0.12
	torus.rings = 12
	torus.ring_segments = 8
	ring.mesh = torus
	ring.material_override = _mat(tint,0.65)
	key.add_child(ring)
	_box(key, Vector3(0.17,0,0), Vector3(0.24,0.035,0.04), tint)
	_box(key, Vector3(0.26,0,0.05), Vector3(0.04,0.035,0.12), tint)
	return key

func _needs_castle_key() -> bool:
	return not RunState.has_item("ice_castle_keys") and not RunState.ice_castle_keys_returned

func _sync_visuals() -> void:
	if RunState.has_item(WHEEL_LIFTED):
		_loose_axle.position.y = WHEEL_AT.y + 0.28
		_lever.rotation.z = -0.25
	if RunState.has_item(WHEEL_TURNED):
		_loose_wheel.rotation.z = -1.20
	_sync_castle_key()
	_key_mesh.visible = not _opened() and not RunState.has_item("snow_old_crate_key")
	_lid.rotation.x = -1.78 if _opened() else 0.0
	_lock.visible = not _opened()

func _sync_castle_key() -> void:
	_castle_key.visible = RunState.snow_opening_seen and _needs_castle_key() and RunState.has_item(WHEEL_TURNED)


func _point_enabled(index: int) -> bool:
	if index <= Point.CRATE_KEY:
		return RunState.has_snow_hall_route_clue() and (index != Point.CRATE_KEY
			or (not _opened() and not RunState.has_item("snow_old_crate_key")))
	if _puzzle_animating or not _needs_castle_key():
		return false
	if RunState.has_item(WHEEL_TURNED):
		return index == Point.CASTLE_KEY
	if RunState.has_item(WHEEL_LIFTED):
		return index == Point.WHEEL
	return index != Point.CASTLE_KEY


func _process(_delta: float) -> void:
	var host = _host()
	if host == null or not is_instance_valid(host.get("player")):
		return
	var player: Node3D = host.player
	_nearest = -1
	var best := INF
	if not _puzzle_animating:
		_sync_castle_key()
	if RunState.snow_opening_seen and not player.has_meta("opening_combat") and not host.is_snow_objective_obscured():
		for i in POINTS.size():
			if not _point_enabled(i):
				continue
			var offset := player.global_position - to_global(POINTS[i])
			if absf(offset.y) > 2.4:
				continue
			var distance := Vector2(offset.x,offset.z).length()
			if distance < REACH[i] and distance < best:
				best = distance
				_nearest = i
	var chest_prompt := "F · 检查货箱"
	if _opened():
		chest_prompt = "F · 查看货单"
		if RunState.has_item("_snow_puzzle_supply_done") and not RunState.has_item("snow_transport_record"):
			chest_prompt = "F · 取出运输记录"
	var wheel_prompt := "F · 转动车轮" if RunState.has_item(WHEEL_LIFTED) else "F · 试着转动车轮"
	var texts := ["F · 检查翻倒的运输车", chest_prompt, "F · 检查歪倒的路标",
		"F · 查看雪地上的擦痕", "F · 压下撬杆", wheel_prompt, "F · 拾起钥匙"]
	for i in POINTS.size():
		_prompts[i].visible = i == _nearest
		_prompts[i].text = texts[i]

func _unhandled_input(event: InputEvent) -> void:
	if _nearest < 0 or get_tree().paused or not event.is_action_pressed("interact") or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	_interact(_nearest)

func _interact(index: int) -> void:
	var host = _host()
	if host == null: return
	if not RunState.snow_opening_seen or not _point_enabled(index):
		return
	if index >= Point.TRACKS:
		_interact_wheel_puzzle(index, host.hud)
		return
	match index:
		Point.CART:
			if not RunState.has_item("_snow_puzzle_cart_seen"):
				RunState.give_item("_snow_puzzle_cart_seen")
			host.hud.show_notice("车轮结冰了。车厢擦痕一直延伸到雪地深处，货箱仍然上着锁。")
		Point.CHEST:
			if _opened():
				if RunState.has_item("_snow_puzzle_supply_done") and not RunState.has_item("snow_transport_record"):
					if host.snow_town.unlock_hall_route():
						host.hud.show_notice("运输记录已收录 · 沿第 07 线前往山口")
					else:
						host.hud.show_notice("运输记录还在箱里 · 再按 F 试一次")
				elif host.chapter_key_guard_active():
					host.hud.show_notice("先击退正在蓄孢的蘑菇，再回来检查箱底")
				else:
					host.hud.show_notice("运输货单：第07线 · 目的地：████（被涂抹）。")
				return
			if not RunState.has_item("snow_old_crate_key"):
				host.hud.show_notice("锁孔完好，货箱打不开。附近也许有能开启它的东西。")
				return
			var inventory := RunState.cooking_inventory
			var previous_ingredients: Dictionary = inventory.ingredients.duplicate()
			RunState.take_item("snow_old_crate_key")
			RunState.give_item("snow_transport_manifest")
			inventory.add_ingredient("fruit",3)
			inventory.add_ingredient("ice",3)
			if RunState.save_progress() != OK:
				inventory.ingredients = previous_ingredients
				inventory.changed.emit()
				RunState.take_item("snow_transport_manifest")
				RunState.give_item("snow_old_crate_key")
				host.hud.show_notice("货箱未开启 · 再按 F 试一次")
				return
			_key_mesh.hide()
			_lock.hide()
			create_tween().tween_property(_lid,"rotation:x",-1.78,0.45)
			UiSfx.play_chest_unlock(self)
			UiSfx.play_chest(self, "material_chest_open", "item_collected")
			host.start_supply_ambush(to_global(CHEST_AT))
			return
		Point.CRATE_KEY:
			if _opened() or RunState.has_item("snow_old_crate_key"): return
			RunState.give_item("snow_old_crate_key")
			if RunState.save_progress() != OK:
				RunState.take_item("snow_old_crate_key")
				host.hud.show_notice("旧钥匙还在木板下 · 再按 F 试一次")
				return
			_key_mesh.hide()
			UiSfx.play_pickup(self)
			host.hud.show_notice("木板下露出了一把旧货箱钥匙。")
			return
	RunState.save_progress()


func _interact_wheel_puzzle(index: int, hud: CanvasLayer) -> void:
	match index:
		Point.TRACKS:
			hud.show_notice("脚印在这里打了个滑，一道细窄的擦痕钻进了车轮底下。")
		Point.JACK:
			if not _save_puzzle_step(WHEEL_LIFTED):
				hud.show_notice("撬杆滑脱了，再试一次。")
				return
			_puzzle_animating = true
			UiSfx.play_door_open(self)
			var lift := create_tween().set_parallel()
			lift.tween_property(_lever, "rotation:z", -0.25, 0.42).set_trans(Tween.TRANS_CUBIC)
			lift.tween_property(_loose_axle, "position:y", WHEEL_AT.y + 0.28, 0.42)
			lift.finished.connect(func() -> void: _puzzle_animating = false)
			hud.show_notice("轮缘离开了冰面。现在也许能推得动了。")
		Point.WHEEL:
			if not RunState.has_item(WHEEL_LIFTED):
				hud.show_notice("轮缘被冰和车轴卡死了。旁边的石头上架着一根撬杆。")
				return
			if not _save_puzzle_step(WHEEL_TURNED):
				hud.show_notice("车轮又卡住了，再试一次。")
				return
			_puzzle_animating = true
			var turn := create_tween()
			turn.tween_property(_loose_wheel, "rotation:z", -1.20, 0.56).set_trans(Tween.TRANS_CUBIC)
			turn.tween_callback(func() -> void:
				_castle_key.position = WHEEL_AT + Vector3(0.15, 0.51, -0.07)
				_castle_key.show()
			)
			turn.tween_property(_castle_key, "position", CASTLE_KEY_AT, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			turn.parallel().tween_property(_castle_key, "rotation:y", -0.68 + TAU, 0.34)
			turn.tween_callback(func() -> void:
				_puzzle_animating = false
				UiSfx.play_one_shot(self, UiSfx.POT_HOVER, -10.0)
				hud.show_notice("咔哒。一把钥匙掉进了车轮旁的雪槽。")
			)
		Point.CASTLE_KEY:
			RunState.give_item("ice_castle_keys")
			if RunState.save_progress() != OK:
				RunState.take_item("ice_castle_keys")
				hud.show_notice("钥匙还在雪槽里 · 再按 F 试一次")
				return
			_sync_castle_key()
			UiSfx.play_pickup(self)
			hud.show_notice("钥匙柄上刻着一座小城堡。")


func _save_puzzle_step(flag: String) -> bool:
	RunState.give_item(flag)
	if RunState.save_progress() == OK:
		return true
	RunState.take_item(flag)
	return false

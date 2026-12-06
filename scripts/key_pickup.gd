extends Node3D
## 谜题一：被雪埋住的运输车。沿路发现翻倒的车、从倒下的路标下取钥匙，再开箱。
const UiSfx := preload("res://scripts/ui_sfx.gd")
const CART_AT := Vector3(5.5, 0, 3.4)
const CHEST_AT := Vector3(3.2, 0, 4.8)
const KEY_AT := Vector3(0, 0, 0)
const CASTLE_KEY_AT := Vector3(8, 0, 30)
const INTERACT_RANGE := 2.9

var _key_mesh: Node3D
var _lid: Node3D
var _lock: MeshInstance3D
var _prompts: Array[Label3D] = []
var _nearest := -1
var _castle_key: Node3D
var _cart: Node3D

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

func _wheel(parent: Node3D, at: Vector3) -> void:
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
	_ice(wheel, Vector3(0,-0.55,0), Vector3(0.95,0.40,0.45))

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
	_castle_key = _build_key("LostIceCastleKey", CASTLE_KEY_AT + Vector3(0,0.32,0), "a8e4f1")
	_castle_key.scale = Vector3.ONE * 1.65
	_ice(self, CASTLE_KEY_AT + Vector3(0,0.10,0), Vector3(0.68,0.28,0.60))
	for at in [CART_AT,CHEST_AT,KEY_AT,CASTLE_KEY_AT]:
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
	_castle_key.visible = RunState.snow_opening_seen and _needs_castle_key()
	_key_mesh.visible = not _opened() and not RunState.has_item("snow_old_crate_key")
	_lid.rotation.x = -1.78 if _opened() else 0.0
	_lock.visible = not _opened()

func _process(_delta: float) -> void:
	var host = _host()
	if host == null or not is_instance_valid(host.get("player")):
		return
	var player: Node3D = host.player
	_nearest = -1
	var best := INTERACT_RANGE
	_castle_key.visible = RunState.snow_opening_seen and _needs_castle_key()
	if RunState.snow_opening_seen and not player.has_meta("opening_combat") and not host.is_snow_objective_obscured():
		for i in 4:
			if i == 3 and not _needs_castle_key(): continue
			if i < 3 and not RunState.has_snow_hall_route_clue(): continue
			if i == 2 and (_opened() or RunState.has_item("snow_old_crate_key")): continue
			var at: Vector3 = to_global([CART_AT,CHEST_AT,KEY_AT,CASTLE_KEY_AT][i])
			var offset := player.global_position - at
			if absf(offset.y) > 2.4: continue
			var distance := Vector2(offset.x,offset.z).length()
			if distance < best:
				best = distance
				_nearest = i
	var chest_prompt := "F · 检查货箱"
	if _opened():
		chest_prompt = "F · 查看货单"
		if RunState.has_item("_snow_puzzle_supply_done") and not RunState.has_item("snow_transport_record"):
			chest_prompt = "F · 取出运输记录"
	var texts := ["F · 检查翻倒的运输车",chest_prompt,"F · 检查歪倒的路标","F · 捡起冰堡钥匙"]
	for i in 4:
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
	if index == 3:
		if not _needs_castle_key() or not RunState.snow_opening_seen: return
		RunState.give_item("ice_castle_keys")
		if RunState.save_progress() != OK:
			RunState.take_item("ice_castle_keys")
			host.hud.show_notice("钥匙还在雪地上 · 再按 F 试一次")
			return
		_castle_key.hide()
		UiSfx.play_pickup(self)
		host.hud.show_notice("捡到冰堡钥匙 · 去冰堡门口找豆奶")
		return
	if not RunState.has_snow_hall_route_clue(): return
	match index:
		0:
			if not RunState.has_item("_snow_puzzle_cart_seen"):
				RunState.give_item("_snow_puzzle_cart_seen")
			host.hud.show_notice("车轮结冰了。车厢擦痕一直延伸到雪地深处，货箱仍然上着锁。")
		1:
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
			UiSfx.play_door_open(self)
			host.start_supply_ambush(to_global(CHEST_AT))
			return
		2:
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

extends Node3D

const Steam := preload("res://scripts/snow_steam.gd")
const MIN_PRESSURE := 30.0
const LOW_PRESSURE := 25.0
const PRESSURE_PER_SHOT := 25.0
const PRESSURE_BURN := 2.4
const HEAT_RANGE := 36.0
const MAX_ALTITUDE := 60.0
const CANOPY_LAYER := 1 << 21
const OUTLETS := [
	Vector3(-0.70, 0.16, -0.56), Vector3(0.64, 0.16, -0.56),
	Vector3(-0.70, 0.16, 0.56), Vector3(0.64, 0.16, 0.56),
]

@onready var _pan: Node3D = $Skiff
@onready var _dock: Vector3 = _pan.position
@onready var _dock_yaw: float = _pan.rotation.y

var pressure := 0.0
var _pending_pressure := 0.0
var _trial_start := Vector3.ZERO
var _snow_cover: Node3D
var _deck_snow: Array[StaticBody3D] = []
var _deck_snow_hint: Label3D
var _jets: Array[CPUParticles3D] = []
var _prompt: Label3D
var _gauge: Label3D
var _rider: CharacterBody3D
var _rider_visual_offset := 0.0
var _rider_collision_mask := 3
var _landing := false
var _flight_collision: CollisionShape3D
var _head_collision: CollisionShape3D
var _hud: PanelContainer
var _bar: ProgressBar
var _fill: StyleBoxFlat
var _status: Label
var _keys: Label
var _ammo: Label

func _ready() -> void:
	add_to_group("steam_pan_trial")
	for outlet: Vector3 in OUTLETS:
		_jets.append(Steam.add_jet(_pan, outlet, Vector3(outlet.x * 0.5, -1.0, outlet.z * 0.46).normalized()))
	_prompt = _world_label(self, _dock + Vector3.UP * 2.68)
	_gauge = _world_label(_pan, Vector3(0, 0.55, -0.88))
	_gauge.font_size = 28
	_build_hud()
	_build_snow_cover()
	_build_deck_snow()

# Separate low snowbanks on the wooden platform; heat rays can hit them,
# but the player and other projectiles do not collide with these soft piles.
func _build_deck_snow() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("edf6ff")
	material.roughness = 0.94
	var mesh := SphereMesh.new()
	mesh.radial_segments = 16
	mesh.rings = 8
	mesh.material = material
	var centers := [Vector3(1.7, 13.0, 1.6), Vector3(-3.2, 13.0, 1.0),
		Vector3(-2.7, 13.0, -1.0), Vector3(0.5, 13.0, -1.5),
		Vector3(3.4, 13.0, -0.2), Vector3(-3.5, 13.0, 3.1)]
	for i in centers.size():
		var pile := StaticBody3D.new()
		pile.name = "DeckSnow_%02d" % i
		pile.position = centers[i]
		pile.collision_layer = Steam.DECK_SNOW_LAYER
		pile.collision_mask = 0
		add_child(pile)
		pile.add_to_group("windward_deck_snow")
		_deck_snow.append(pile)
		for patch in [
			[Vector3(0, 0.13, 0), Vector3(1.45, 0.38, 1.05)],
			[Vector3(-0.45, 0.08, 0.21), Vector3(0.92, 0.25, 0.78)],
			[Vector3(0.43, 0.10, -0.16), Vector3(1.0, 0.29, 0.72)],
			[Vector3(0.12, 0.06, 0.48), Vector3(0.68, 0.19, 0.55)]
		]:
			var mound := MeshInstance3D.new()
			mound.mesh = mesh
			mound.position = patch[0]
			mound.scale = patch[1]
			pile.add_child(mound)
		# A slightly forgiving hit volume closely follows the snowbank silhouette.
		var hitbox := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.65, 0.36, 1.35)
		hitbox.shape = shape
		hitbox.position.y = 0.17
		pile.add_child(hitbox)
	_deck_snow_hint = _world_label(self, centers[0] + Vector3.UP * 0.85)
	_deck_snow_hint.text = "↓ 高台积雪 · 热弹目标"
	_deck_snow_hint.modulate = Color("ffe4a0")
	_deck_snow_hint.font_size = 29
	_deck_snow_hint.hide()

func _restore_deck_snow() -> void:
	for pile in _deck_snow:
		pile.show()
		pile.add_to_group("windward_deck_snow")
		pile.set_deferred("collision_layer", Steam.DECK_SNOW_LAYER)

func _build_snow_cover() -> void:
	_snow_cover = Node3D.new()
	_snow_cover.name = "OldSnowCover"
	_pan.add_child(_snow_cover)
	var snow := StandardMaterial3D.new()
	snow.albedo_color = Color("e8f3fc")
	snow.roughness = 0.92
	for patch in [
		[Vector3(-0.35, 1.13, 0), Vector3(0.38, 0.10, 0.30)],
		[Vector3(-1.05, 0.88, -0.51), Vector3(0.38, 0.10, 0.24)],
		[Vector3(-0.57, 0.89, -0.86), Vector3(0.40, 0.10, 0.19)],
		[Vector3(0.33, 0.89, 0.98), Vector3(0.40, 0.09, 0.18)],
		[Vector3(0.88, 0.86, 0.65), Vector3(0.36, 0.10, 0.20)],
		[Vector3(1.97, 1.16, 0.0), Vector3(0.28, 0.09, 0.16)]
	]:
		var mound := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radial_segments = 12
		sphere.rings = 6
		sphere.material = snow
		mound.mesh = sphere
		mound.position = patch[0]
		mound.scale = patch[1] * 2.0
		_snow_cover.add_child(mound)
	_snow_cover.visible = RunState.windward_stage < 4

func _world_label(parent: Node3D, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 35
	label.outline_size = 8
	label.pixel_size = 0.007
	parent.add_child(label)
	return label

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	_hud = PanelContainer.new()
	layer.add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hud.offset_left = -260
	_hud.offset_right = 260
	_hud.offset_top = -164
	_hud.offset_bottom = -24
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("172d39ed")
	paper.border_color = Color("c2a66c")
	paper.set_border_width_all(1)
	paper.set_corner_radius_all(9)
	paper.content_margin_left = 16
	paper.content_margin_right = 16
	paper.content_margin_top = 10
	paper.content_margin_bottom = 10
	_hud.add_theme_stylebox_override("panel", paper)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 5)
	_hud.add_child(stack)
	_status = _hud_label(stack, 19)
	_bar = ProgressBar.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.custom_minimum_size.y = 12
	_bar.max_value = 100.0
	_bar.show_percentage = false
	var track := StyleBoxFlat.new()
	track.bg_color = Color("354854")
	track.set_corner_radius_all(5)
	_fill = StyleBoxFlat.new()
	_fill.bg_color = Color("83d6c9")
	_fill.set_corner_radius_all(5)
	_bar.add_theme_stylebox_override("background", track)
	_bar.add_theme_stylebox_override("fill", _fill)
	stack.add_child(_bar)
	_keys = _hud_label(stack, 17)
	_ammo = _hud_label(stack, 16)
	_hud.hide()

func _hud_label(stack: VBoxContainer, size: int) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color("f7ecd8"))
	stack.add_child(label)
	return label

func aimed_heat_target(hero: CharacterBody3D, camera: Camera3D) -> Dictionary:
	var game := get_tree().current_scene
	if not _available(game) or game.get("player") != hero or camera == null or RunState.windward_stage < 3 or hero.has_meta("steam_pan_trial"):
		return {}
	var origin := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(origin, origin - camera.global_basis.z * HEAT_RANGE, Steam.HEAT_RAY_MASK, [hero.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not Steam.is_snow_hit(hit):
		return {}
	if RunState.windward_stage == 3 and not hit.collider.is_in_group("windward_deck_snow"):
		return {}
	return hit

# Called only after a real heat projectile hits a valid snow target.
func collect_steam(shooter: RID, hit: Dictionary) -> bool:
	var game := get_tree().current_scene
	if game == null or not is_instance_valid(game.get("player")):
		return false
	var hero: CharacterBody3D = game.get("player")
	if hero.get_rid() != shooter or hero.health <= 0.0 or DeathRespawn.active:
		return false
	if RunState.windward_stage < 3 or not Steam.is_snow_hit(hit):
		return false
	var pile := hit.collider as StaticBody3D
	var deck_hit := _deck_snow.has(pile) and pile.is_in_group("windward_deck_snow")
	if RunState.windward_stage == 3 and not deck_hit:
		return false
	if deck_hit:
		pile.hide()
		pile.remove_from_group("windward_deck_snow")
		pile.set_deferred("collision_layer", 0)
	_pending_pressure = minf(100.0 - pressure, _pending_pressure + PRESSURE_PER_SHOT)
	return true

func _physics_process(delta: float) -> void:
	var game := get_tree().current_scene
	if is_instance_valid(_rider) and _rider.health <= 0.0:
		reset_flight()
	var flying := is_instance_valid(_rider)
	var intake := minf(_pending_pressure, delta * 42.0)
	_pending_pressure -= intake
	pressure = clampf(pressure + intake - (PRESSURE_BURN * delta if flying else 0.0), 0.0, 100.0)
	for jet in _jets:
		jet.emitting = flying and pressure > 0.0
		jet.speed_scale = lerpf(0.55, 1.25, pressure / 100.0)
	_snow_cover.visible = RunState.windward_stage < 4 and pressure <= 0.0 and not flying
	var hero: CharacterBody3D = game.get("player") if game != null else null
	var available := _available(game)
	# If a failed attempt exhausted every pile, let the player try again.
	if RunState.windward_stage == 3 and not flying and pressure + _pending_pressure < MIN_PRESSURE and not _deck_snow.any(func(pile): return pile.visible):
		_restore_deck_snow()
	_deck_snow_hint.hide()
	if available and RunState.windward_stage == 3 and not flying and pressure < MIN_PRESSURE and _on_deck(hero):
		var nearest: StaticBody3D
		for pile in _deck_snow:
			if pile.visible and (nearest == null or pile.global_position.distance_squared_to(hero.global_position) < nearest.global_position.distance_squared_to(hero.global_position)):
				nearest = pile
		if nearest != null:
			_deck_snow_hint.position = nearest.position + Vector3.UP * 0.85
			_deck_snow_hint.show()
	_prompt.visible = available and RunState.windward_stage >= 2 and not flying and _on_deck(hero)
	_prompt.text = "F · 查看被雪覆盖的旧飞行锅" if RunState.windward_stage == 2 else ("F · 登锅" if pressure >= MIN_PRESSURE else ("向高台积雪发射热弹 · 蒸汽至少 30%" if RunState.windward_stage == 3 else "Tab 装填热弹 · 蒸汽至少 30%"))
	var color := Color("fa7772") if pressure <= LOW_PRESSURE else (Color("f2c678") if pressure < MIN_PRESSURE else Color("83d6c9"))
	_gauge.text = "蒸汽 %d%%" % roundi(pressure)
	_gauge.modulate = color
	_hud.visible = available and RunState.windward_stage >= 3 and is_instance_valid(hero) and (flying or _on_deck(hero) or pressure > 0.0 or hero.staff_ammo == FoodData.HEAT_SHOT)
	if _hud.visible:
		_bar.value = pressure
		_fill.bg_color = color
		var state := "正在降落" if _landing else ("低压 · 请准备降落" if flying and pressure <= LOW_PRESSURE else ("飞行中" if flying else ("可以起飞" if pressure >= MIN_PRESSURE else "等待蓄压")))
		_status.text = "逐风计划  |  蒸汽 %d%%  ·  %s" % [roundi(pressure), state]
		_keys.text = "WASD 方向   空格 上升   Ctrl 下降\nF / C 降落   鼠标 控制视角" if flying else ("C 召唤飞行锅   ·   Tab 装填热弹" if RunState.windward_stage >= 4 else ("蒸汽已足够 · F 登锅" if pressure >= MIN_PRESSURE else "Tab 装填热弹 · 向高台上的雪堆发射"))
		var id: String = hero.staff_ammo if hero.staff_mode else ""
		_ammo.text = "骑乘时禁止法杖攻击 · 落地后可发射" if flying else ("法杖：%s  |  Tab 装填 · 右键瞄准 / 左键发射" % ("未装填" if id.is_empty() else "%s ×%d" % [FoodData.dish_name(id), RunState.cooking_inventory.dish_count(id)]))
		if not flying and RunState.cooking_inventory.dish_count(FoodData.HEAT_SHOT) == 0:
			_ammo.text = "热弹不足 · 前往圣诞小镇雪夜奇物当铺购买"
	if not flying:
		_pan.position = _dock
		_pan.rotation = Vector3(0, _dock_yaw, 0)

func _input(event: InputEvent) -> void:
	if not is_instance_valid(_rider) or not _available(get_tree().current_scene) or event.is_echo():
		return
	if event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_C):
		_landing = true
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	var interact := event.is_action_pressed("interact")
	var summon: bool = event is InputEventKey and event.pressed and event.physical_keycode == KEY_C
	if not interact and not summon:
		return
	var game := get_tree().current_scene
	if not _available(game):
		return
	if is_instance_valid(_rider):
		_landing = true
		get_viewport().set_input_as_handled()
		return
	var hero: CharacterBody3D = game.get("player")
	if not hero.can_board_steam_pan():
		return
	if not (interact and _near_dock(hero)) and not (summon and RunState.windward_stage >= 4):
		return
	if RunState.windward_stage < 2:
		return
	if RunState.windward_stage == 2:
		get_viewport().set_input_as_handled()
		if RunState.advance_windward(3):
			game.hud.show_notice("旧飞行锅 · Tab 装填热弹，右键瞄准高台上的雪堆，左键发射；蓄压达到 30% 后按 F 登锅。", "逐风计划")
		return
	get_viewport().set_input_as_handled()
	if pressure < MIN_PRESSURE:
		var target := "高台上的雪堆" if RunState.windward_stage == 3 else "积雪"
		game.hud.show_notice("蒸汽压力不足 · 去圣诞小镇当铺购买热弹，装填后击中%s（至少 30%%）。" % target if RunState.cooking_inventory.dish_count(FoodData.HEAT_SHOT) == 0 else "蒸汽压力不足，请装填热弹并击中%s（至少 30%%）。" % target, "逐风计划")
		return
	_mount(hero)

func _mount(hero: CharacterBody3D) -> void:
	_rider = hero
	_trial_start = hero.global_position
	_landing = false
	_rider_visual_offset = hero.visual_root.position.y
	hero.visual_root.position.y += 0.8
	hero.set_meta("steam_pan_trial", self)
	_rider_collision_mask = hero.collision_mask
	hero.collision_mask |= CANOPY_LAYER
	hero.velocity = Vector3.ZERO
	# Attach collision to the moving CharacterBody, not the decorative skiff.
	_flight_collision = CollisionShape3D.new()
	var hull := CylinderShape3D.new()
	hull.radius = 0.91
	hull.height = 0.42
	_flight_collision.shape = hull
	_flight_collision.position.y = 0.29
	hero.add_child(_flight_collision)
	_head_collision = CollisionShape3D.new()
	var head := SphereShape3D.new()
	head.radius = 0.55
	_head_collision.shape = head
	_head_collision.position.y = 1.98
	hero.add_child(_head_collision)
	_pan.global_position = hero.global_position
	_pan.global_rotation.y = hero.global_rotation.y + PI
	_pan.reset_physics_interpolation()

func fly_step(hero: CharacterBody3D, delta: float) -> void:
	if hero != _rider:
		hero.remove_meta("steam_pan_trial")
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var climb := float(Input.is_action_pressed("jump")) - float(Input.is_physical_key_pressed(KEY_CTRL))
	var camera: Camera3D = hero.camera
	var yaw := atan2(camera.global_basis.z.x, camera.global_basis.z.z) if camera != null else 0.0
	var motion := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)
	if not _available(get_tree().current_scene):
		motion = Vector3.ZERO
		climb = 0.0
	if pressure <= 0.01:
		_landing = true
	var lift := clampf(pressure / LOW_PRESSURE, 0.0, 1.0)
	var speed := lerpf(3.0, 10.0, lift)
	hero.velocity.x = move_toward(hero.velocity.x, motion.x * speed, delta * 13.0)
	hero.velocity.z = move_toward(hero.velocity.z, motion.z * speed, delta * 13.0)
	var desired_y := climb * 4.5 * lift
	if _landing:
		desired_y = -2.2
	elif lift < 1.0:
		desired_y -= (1.0 - lift) * 2.2
	elif hero.global_position.y >= MAX_ALTITUDE and climb > 0.0:
		desired_y = 0.0
	hero.velocity.y = move_toward(hero.velocity.y, desired_y, delta * (12.0 if _landing else 7.0))
	hero.move_and_slide()
	if RunState.windward_stage == 3 and not hero.is_on_floor() and hero.global_position.y >= _trial_start.y + 1.5:
		if RunState.advance_windward(4):
			get_tree().current_scene.hud.show_notice("首次试飞完成 · 已解锁全雪原自由飞行，按 C 随时召唤。", "逐风计划")
	_pan.global_position = hero.global_position
	if motion.length_squared() > 0.015:
		_pan.global_rotation.y = lerp_angle(_pan.global_rotation.y, atan2(motion.x, motion.z), 1.0 - exp(-5.0 * delta))
	hero.rotation.y = _pan.global_rotation.y + PI
	_pan.rotation.x = lerpf(_pan.rotation.x, input.y * 0.09, delta * 6.0)
	_pan.rotation.z = lerpf(_pan.rotation.z, -input.x * 0.09, delta * 6.0)
	if hero.is_on_floor() and (_landing or climb < 0.0 or lift < 0.5):
		# A flight-only tree crown is not a valid floor once we dismount.
		for i in hero.get_slide_collision_count():
			var contact := hero.get_slide_collision(i)
			var body := contact.get_collider() as CollisionObject3D
			if body != null and body.collision_layer & _rider_collision_mask != 0 and contact.get_normal().y > 0.6:
				_end_ride(true)
				break

func _end_ride(touchdown: bool) -> void:
	if is_instance_valid(_rider):
		_rider.remove_meta("steam_pan_trial")
		_rider.collision_mask = _rider_collision_mask
		_rider.visual_root.position.y = _rider_visual_offset
		_rider.velocity = Vector3.ZERO
		if touchdown:
			Steam.burst_on_snow(self, _rider.global_position, Vector3.UP)
	for shape in [_flight_collision, _head_collision]:
		if is_instance_valid(shape):
			shape.set_deferred("disabled", true)
			shape.queue_free()
	_flight_collision = null
	_head_collision = null
	_rider = null
	_landing = false
	for jet in _jets:
		jet.emitting = false
	_pan.position = _dock
	_pan.rotation = Vector3(0, _dock_yaw, 0)
	_pan.reset_physics_interpolation()

func reset_flight() -> void:
	pressure = 0.0
	_pending_pressure = 0.0
	_end_ride(false)
	if RunState.windward_stage < 4:
		_restore_deck_snow()
	_hud.hide()

## 剧情接管（山口烤炉报幕 / 开战）前由外部强制收锅：清骑乘状态、关 HUD，并把玩家安全放到地面。
func force_dismount(hero: CharacterBody3D, ground_y: float = 0.0) -> void:
	if is_instance_valid(_rider) and _rider == hero:
		_end_ride(false)
	pressure = 0.0
	_pending_pressure = 0.0
	_hud.hide()
	_prompt.visible = false
	_deck_snow_hint.hide()
	if not is_instance_valid(hero):
		return
	var game := get_tree().current_scene
	if game != null and game.has_method("_terrain_height"):
		ground_y = game._terrain_height(hero.global_position.x, hero.global_position.z)
	hero.global_position.y = ground_y + 0.12
	hero.velocity = Vector3.ZERO

func _exit_tree() -> void:
	if is_instance_valid(_rider):
		_end_ride(false)

func _near_dock(hero: CharacterBody3D) -> bool:
	return _on_deck(hero) and to_local(hero.global_position).distance_to(_dock) < 2.25

func _on_deck(hero: CharacterBody3D) -> bool:
	if not is_instance_valid(hero):
		return false
	var local := to_local(hero.global_position)
	return absf(local.y - _dock.y) < 1.9 and absf(local.x) < 6.1 and absf(local.z) < 5.0

func _available(game: Node) -> bool:
	if game == null or not game.has_method("can_use_snow_side_activity") or not game.can_use_snow_side_activity() or DeathRespawn.active:
		return false
	# 山口烤炉剧情（观察 / 报幕 / 战斗）与战后检视期间不允许登锅或按 C 召唤。
	if bool(game.get("aftermath_active")):
		return false
	var encounter = game.get("furnace_encounter")
	if is_instance_valid(encounter) and (bool(encounter.get("observed")) or bool(encounter.get("started")) or bool(encounter.get("intro_running"))):
		return false
	return true

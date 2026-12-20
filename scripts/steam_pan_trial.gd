extends Node3D

const Vent := preload("res://scripts/steam_pan_vent.gd")
const Steam := preload("res://scripts/snow_steam.gd")
const UiSfx := preload("res://scripts/ui_sfx.gd")
const MIN_LIFT := 0.18
const PRESSURE_BURN_RATE := 0.035
const PRESSURE_PER_HIT := 0.24
const HEAT_RANGE := 36.0
const HEAT_SHOT_SUPPLY := 20
const HEAT_MASK := 3 | Vent.HEAT_LAYER
const OUTLETS := [
	Vector3(-0.70, 0.16, -0.56), Vector3(0.64, 0.16, -0.56),
	Vector3(-0.70, 0.16, 0.56), Vector3(0.64, 0.16, 0.56),
]

@onready var _ammo_chest: StaticBody3D = $HeatShotChest
@onready var _ammo_prompt: Label3D = $HeatShotChest/HeatShotPrompt
@onready var _ammo_lid: Node3D = $HeatShotChest/Lid
@onready var _pan: Node3D = $Skiff
@onready var _dock: Vector3 = _pan.position
@onready var _dock_yaw: float = _pan.rotation.y

var _vents: Array[Vent] = []
var _jets: Array[CPUParticles3D] = []
var _prompt: Label3D
var _ammo_opening: Tween
var _touchdown: CPUParticles3D
var _purge: CPUParticles3D
var _rider: CharacterBody3D
var _rider_visual_offset := 0.0
var _landing := false
var _heading := 0.0
var _lift := 0.0
var _pressure := 0.0
var _flight_hud: CanvasLayer
var _flight_panel: PanelContainer
var _flight_pressure: ProgressBar
var _flight_status: Label
var _flight_hint: Label
var _low_pressure_notified := false


func _ready() -> void:
	add_to_group("steam_pan_trial")
	for at in [Vector3(-3.45, _dock.y, -2.75), Vector3(3.45, _dock.y, -2.75), Vector3(0, _dock.y, 0.65)]:
		var vent := Vent.new()
		vent.position = at
		vent.build(_vents.size() + 1)
		add_child(vent)
		_vents.append(vent)

	for outlet: Vector3 in OUTLETS:
		var direction := Vector3(outlet.x * 0.5, -1.0, outlet.z * 0.46).normalized()
		_jets.append(Steam.add_jet(_pan, outlet, direction))

	_prompt = Label3D.new()
	_prompt.position = _dock + Vector3.UP * 2.68
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.font_size = 35
	_prompt.outline_size = 9
	_prompt.pixel_size = 0.007
	add_child(_prompt)
	_build_flight_hud()
	_touchdown = Steam.make_plume(true)
	add_child(_touchdown)
	_purge = Steam.make_plume(true)
	_purge.direction = Vector3.DOWN
	_purge.spread = 50.0
	_purge.lifetime = 0.78
	add_child(_purge)


func aimed_heat_target(hero: CharacterBody3D, camera: Camera3D) -> Dictionary:
	var game := get_tree().current_scene
	if not _available(game) or game.get("player") != hero or camera == null:
		return {}
	var origin := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(origin, origin - camera.global_basis.z * HEAT_RANGE, HEAT_MASK, [hero.get_rid()])
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {}
	var vent := hit.collider as Vent
	if Steam.is_snow_hit(hit) or (vent != null and vent in _vents and (_on_deck(hero) or hero == _rider)):
		return hit
	return {}


func _physics_process(delta: float) -> void:
	var game := get_tree().current_scene
	if is_instance_valid(_rider) and (_rider.health <= 0.0 or not _in_trial_volume(_rider)):
		_end_ride(false)
	var flying := is_instance_valid(_rider)
	_pressure = move_toward(_pressure, 0.0, delta * (PRESSURE_BURN_RATE if flying else 0.0))
	var ready_count := 0
	var total := 0.0
	var minimum := 1.0
	for vent in _vents:
		vent.tick(delta, flying)
		ready_count += int(vent.pressure >= Vent.READY_PRESSURE)
		total += vent.pressure
		minimum = minf(minimum, vent.pressure)
	# Uneven pressure across the launch vents reduces how much lift they can supply.
	var vent_pressure := 0.65 * (total / _vents.size()) + 0.35 * minimum
	_lift = maxf(_pressure, vent_pressure)
	for jet in _jets:
		jet.emitting = (flying and _lift > 0.05) or _fuel > 0.0
		jet.speed_scale = lerpf(0.65, 1.2, _lift) if flying else 0.38

	var hero: CharacterBody3D = game.get("player") if _available(game) else null
	_prompt.visible = not flying and _on_deck(hero)
	_flight_hud.visible = flying
	if flying:
		_update_flight_hud()
	_ammo_prompt.visible = not flying and _near_ammo_chest(hero)
	if _ammo_prompt.visible:
		var ammo := RunState.cooking_inventory.dish_count(FoodData.HEAT_SHOT)
		_ammo_prompt.text = "热弹补给箱 · F 补充\n背包 %d / %d" % [ammo, HEAT_SHOT_SUPPLY]
	if flying:
		return
	var ready := _pressure >= MIN_LIFT or ready_count == _vents.size()
	var hover := _lift * 0.22 if ready else 0.0
	var blend := 1.0 - exp(-6.0 * delta)
	_pan.position = _pan.position.lerp(_dock + Vector3.UP * hover, blend)
	_pan.rotation.x = lerpf(_pan.rotation.x, 0.0, blend)
	_pan.rotation.y = lerp_angle(_pan.rotation.y, _dock_yaw, blend)
	_pan.rotation.z = lerpf(_pan.rotation.z, 0.0, blend)
	if _near_dock(hero):
		_prompt.text = "%s\nE 添入备用干柴 · 燃料 %d%%" % [
			"F 登上飞行锅" if ready else "飞行锅 · 蒸汽不足",
			roundi(_pressure * 100.0),
		]
	else:
		_prompt.text = "试飞喷口 %d/%d 就绪 · 也可到锅边添柴\n红果木杖 · 右键瞄准 / 左键发射热弹" % [ready_count, _vents.size()]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	var interact := event.is_action_pressed("interact")
	if not interact:
		return
	var game := get_tree().current_scene
	if not _available(game):
		return
	if is_instance_valid(_rider):
		if interact:
			_landing = true
			get_viewport().set_input_as_handled()
		return
	var hero: CharacterBody3D = game.get("player")
	if not hero.can_board_steam_pan():
		return
	if interact and _near_ammo_chest(hero):
		get_viewport().set_input_as_handled()
		_refill_heat_shots(game)
		return
	if not _near_dock(hero):
		return
	get_viewport().set_input_as_handled()
	if _pressure < MIN_LIFT:
		for vent in _vents:
			if vent.pressure < Vent.READY_PRESSURE:
				game.hud.show_notice("使用法杖发射热弹，击中雪地或试飞喷口收集蒸汽。", "迎风试飞高台")
				return
	_lift = maxf(_lift, _fuel)
	_mount(hero)
	game.hud.show_notice("WASD 移动 · 空格上升 · Ctrl 下降 · F 降落\n右键瞄准 · 左键发射热弹", "迎风试飞高台")


func add_steam(amount: float = PRESSURE_PER_HIT) -> void:
	_pressure = clampf(_pressure + amount, 0.0, 1.0)
	_lift = maxf(_lift, _pressure)
	_low_pressure_notified = false


func _build_flight_hud() -> void:
	_flight_hud = CanvasLayer.new()
	_flight_hud.layer = 30
	_flight_hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_flight_hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flight_hud.add_child(root)
	_flight_panel = PanelContainer.new()
	_flight_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_flight_panel.position = Vector2(-350, 26)
	_flight_panel.custom_minimum_size = Vector2(320, 154)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.105, 0.13, 0.91)
	style.border_color = Color("a7c8d6")
	style.set_border_width_all(2)
	style.set_corner_radius_all(9)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	_flight_panel.add_theme_stylebox_override("panel", style)
	root.add_child(_flight_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	_flight_panel.add_child(column)
	var title := Label.new()
	title.text = "逐风计划  /  蒸汽飞行锅"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("ffe5af"))
	column.add_child(title)
	_flight_pressure = ProgressBar.new()
	_flight_pressure.custom_minimum_size.y = 13
	_flight_pressure.max_value = 100
	_flight_pressure.show_percentage = false
	column.add_child(_flight_pressure)
	_flight_status = Label.new()
	_flight_status.add_theme_font_size_override("font_size", 14)
	_flight_status.add_theme_color_override("font_color", Color("f5f4ef"))
	column.add_child(_flight_status)
	_flight_hint = Label.new()
	_flight_hint.text = "WASD 移动   Space 上升   Ctrl 下降\nF 安全降落   右键瞄准   左键发射热弹"
	_flight_hint.add_theme_font_size_override("font_size", 13)
	_flight_hint.add_theme_color_override("font_color", Color("c6dce5"))
	column.add_child(_flight_hint)
	_flight_hud.hide()


func _update_flight_hud() -> void:
	_flight_pressure.value = _pressure * 100.0
	_flight_status.text = "蒸汽压力  %d%%   ·   %s" % [roundi(_pressure * 100.0), "压力不足，正在下降" if _pressure < MIN_LIFT else "飞行中"]
	_flight_pressure.modulate = Color("e36c58") if _pressure < MIN_LIFT else Color("79c8df")


func _near_ammo_chest(hero: CharacterBody3D) -> bool:
	return _on_deck(hero) and hero.global_position.distance_to(_ammo_chest.global_position) <= 1.85


func _refill_heat_shots(game: Node) -> void:
	var inventory := RunState.cooking_inventory
	var missing := HEAT_SHOT_SUPPLY - inventory.dish_count(FoodData.HEAT_SHOT)
	if missing <= 0:
		game.hud.show_notice("背包里的热弹已满。", "热弹补给箱")
		return
	inventory.add_dish(FoodData.HEAT_SHOT, missing)
	UiSfx.play_pickup(self)
	if _ammo_opening != null:
		_ammo_opening.kill()
	_ammo_opening = create_tween()
	_ammo_opening.tween_property(_ammo_lid, "rotation:x", -1.85, 0.35).set_ease(Tween.EASE_OUT)
	_ammo_opening.tween_property(_ammo_lid, "rotation:x", 0.0, 0.3).set_delay(0.65)
	game.hud.show_notice("获得热弹 ×%d · 已放入背包「料理」" % missing, "热弹补给箱")


func _mount(hero: CharacterBody3D) -> void:
	_rider = hero
	_landing = false
	_heading = hero.global_rotation.y - global_rotation.y + PI
	_rider_visual_offset = hero.visual_root.position.y
	hero.visual_root.position.y += 0.80
	hero.set_meta("steam_pan_trial", self)
	hero.global_position = to_global(_pan.position + Vector3.UP * 0.08)
	hero.reset_physics_interpolation()
	hero.velocity = Vector3.ZERO
	_pan.global_position = hero.global_position
	_pan.rotation.y = _heading
	_pan.reset_physics_interpolation()


func fly_step(hero: CharacterBody3D, delta: float) -> void:
	if hero != _rider:
		hero.remove_meta("steam_pan_trial")
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var climb := float(Input.is_action_pressed("jump")) - float(Input.is_physical_key_pressed(KEY_CTRL))
	var game := get_tree().current_scene
	if _pressure < MIN_LIFT and not _landing:
		_landing = true
		if not _low_pressure_notified and _available(game):
			game.hud.show_notice("蒸汽耗尽，飞行锅正在缓慢下降！", "逐风计划")
			_low_pressure_notified = true
	if not _available(game):
		_landing = true
	var camera: Camera3D = hero.camera
	var yaw := atan2(camera.global_basis.z.x, camera.global_basis.z.z) if camera != null else 0.0
	var motion := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)
	var local := to_local(hero.global_position)
	var local_motion := global_basis.inverse() * motion
	# 自由飞行不再受试飞台范围限制；玩家碰撞体负责阻挡建筑、树木与山体。
	motion = motion.normalized() if motion.length_squared() > 1.0 else motion
	if _landing:
		motion = Vector3.ZERO
	hero.velocity.x = move_toward(hero.velocity.x, motion.x * _lift * 5.0, delta * 9.0)
	hero.velocity.z = move_toward(hero.velocity.z, motion.z * _lift * 5.0, delta * 9.0)
	var desired_y := climb * 3.3 * _lift
	if _landing:
		desired_y = -2.5
	elif local.y < 0.35 and climb <= 0.0:
		desired_y = -0.6
	hero.velocity.y = move_toward(hero.velocity.y, desired_y, delta * 6.5)
	hero.move_and_slide()
	_pan.global_position = hero.global_position
	if motion.length_squared() > 0.015:
		_heading = atan2(motion.x, motion.z) - global_rotation.y
	_pan.rotation.y = lerp_angle(_pan.rotation.y, _heading, 1.0 - exp(-5.0 * delta))
	hero.rotation.y = _pan.global_rotation.y + PI
	var front := (_vents[0].pressure + _vents[1].pressure) * 0.5
	var rear: float = _vents[2].pressure
	var roll: float = (_vents[1].pressure - _vents[0].pressure) * 0.17 - input.x * 0.08
	var levelling := lerpf(3.0, 9.0, _lift)
	_pan.rotation.x = lerpf(_pan.rotation.x, (front - rear) * 0.17 + input.y * 0.08, 1.0 - exp(-levelling * delta))
	_pan.rotation.z = lerpf(_pan.rotation.z, roll, 1.0 - exp(-levelling * delta))
	if hero.is_on_floor() and (_landing or climb < 0.0):
		_end_ride(true)


func _end_ride(on_deck: bool) -> void:
	_rider.remove_meta("steam_pan_trial")
	_rider.visual_root.position.y = _rider_visual_offset
	_rider.velocity = Vector3.ZERO
	if on_deck:
		_touchdown.global_position = _rider.global_position + Vector3.UP * 0.20
		_touchdown.reset_physics_interpolation()
		_touchdown.restart()
		_touchdown.emitting = true
		_purge.global_position = _rider.global_position + Vector3.UP * 0.72
		_purge.reset_physics_interpolation()
		_purge.restart()
		_purge.emitting = true
	for vent in _vents:
		vent.release()
	_rider = null
	_landing = false
	_low_pressure_notified = false
	_flight_hud.visible = false


func _exit_tree() -> void:
	if is_instance_valid(_rider):
		_end_ride(false)


func _near_dock(hero: CharacterBody3D) -> bool:
	return _on_deck(hero) and to_local(hero.global_position).distance_to(_dock) < 2.25 \
		and _pan.position.distance_to(_dock) < 0.85


func _on_deck(hero: CharacterBody3D) -> bool:
	if not is_instance_valid(hero):
		return false
	var local := to_local(hero.global_position)
	return absf(local.y - _dock.y) < 1.9 and absf(local.x) < 6.1 and absf(local.z) < 5.0


func _in_trial_volume(hero: CharacterBody3D) -> bool:
	var local := to_local(hero.global_position)
	return true


func _available(game: Node) -> bool:
	return game != null and game.has_method("can_use_snow_side_activity") and game.can_use_snow_side_activity()

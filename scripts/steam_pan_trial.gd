extends Node3D

const Vent := preload("res://scripts/steam_pan_vent.gd")
const Steam := preload("res://scripts/snow_steam.gd")
const UiSfx := preload("res://scripts/ui_sfx.gd")
const MAX_RISE := 8.0
const MIN_LIFT := 0.36
const FUEL_BURN_RATE := 0.026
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
var _fuel := 0.0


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
	_fuel = move_toward(_fuel, 0.0, delta * (FUEL_BURN_RATE if flying else 0.0))
	var ready_count := 0
	var total := 0.0
	var minimum := 1.0
	for vent in _vents:
		vent.tick(delta, flying)
		ready_count += int(vent.pressure >= Vent.READY_PRESSURE)
		total += vent.pressure
		minimum = minf(minimum, vent.pressure)
	# Uneven pressure across the launch vents reduces how much lift they can supply.
	_lift = maxf(_fuel, 0.65 * (total / _vents.size()) + 0.35 * minimum)
	for jet in _jets:
		jet.emitting = (flying and _lift > 0.05) or _fuel > 0.0
		jet.speed_scale = lerpf(0.65, 1.2, _lift) if flying else 0.38

	var hero: CharacterBody3D = game.get("player") if _available(game) else null
	_prompt.visible = not flying and _on_deck(hero)
	_ammo_prompt.visible = not flying and _near_ammo_chest(hero)
	if _ammo_prompt.visible:
		var ammo := RunState.cooking_inventory.dish_count(FoodData.HEAT_SHOT)
		_ammo_prompt.text = "热弹补给箱 · F 补充\n背包 %d / %d" % [ammo, HEAT_SHOT_SUPPLY]
	if flying:
		return
	var ready := _fuel >= MIN_LIFT or ready_count == _vents.size()
	var hover := _lift * 0.22 if ready else 0.0
	var blend := 1.0 - exp(-6.0 * delta)
	_pan.position = _pan.position.lerp(_dock + Vector3.UP * hover, blend)
	_pan.rotation.x = lerpf(_pan.rotation.x, 0.0, blend)
	_pan.rotation.y = lerp_angle(_pan.rotation.y, _dock_yaw, blend)
	_pan.rotation.z = lerpf(_pan.rotation.z, 0.0, blend)
	if _near_dock(hero):
		_prompt.text = "%s\nE 添入备用干柴 · 燃料 %d%%" % [
			"F 登上飞行锅" if ready else "飞行锅 · 蒸汽不足",
			roundi(_fuel * 100.0),
		]
	else:
		_prompt.text = "试飞喷口 %d/%d 就绪 · 也可到锅边添柴\n红果木杖 · 右键瞄准 / 左键发射热弹" % [ready_count, _vents.size()]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	var interact := event.is_action_pressed("interact")
	var add_fuel: bool = event is InputEventKey and event.pressed and event.physical_keycode == KEY_E
	if not interact and not add_fuel:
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
	if add_fuel:
		if _fuel >= 0.99:
			game.hud.show_notice("锅里的干柴已经装满。", "迎风试飞高台")
		else:
			_fuel = 1.0
			game.hud.show_notice("已往锅里添入甲板备用干柴 · 蒸汽就绪，按 F 登锅", "迎风试飞高台")
		return
	if _fuel < MIN_LIFT:
		for vent in _vents:
			if vent.pressure < Vent.READY_PRESSURE:
				game.hud.show_notice("按 E 给锅添柴，或用热弹加热三处试飞喷口。", "迎风试飞高台")
				return
	_lift = maxf(_lift, _fuel)
	_mount(hero)
	game.hud.show_notice("WASD 移动 · 空格上升 · Ctrl 下降 · F 降落下锅\n按住右键，左键朝雪地发射热弹", "迎风试飞高台")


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
	if _lift < MIN_LIFT and not _landing and _available(game):
		game.hud.show_notice("蒸汽压力不足，飞行锅正在下降。", "迎风试飞高台")
	if _lift < MIN_LIFT or not _available(game):
		_landing = true
	var camera: Camera3D = hero.camera
	var yaw := atan2(camera.global_basis.z.x, camera.global_basis.z.z) if camera != null else 0.0
	var motion := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)
	var local := to_local(hero.global_position)
	var local_motion := global_basis.inverse() * motion
	# Stay over the deck so an empty boiler can always land safely.
	var target := Vector3(clampf(local.x + local_motion.x * 2.0, -3.8, 3.8), local.y,
		clampf(local.z + local_motion.z * 2.0, -3.15, 2.9))
	motion = global_basis * ((target - local) * 0.5)
	if _landing:
		motion = Vector3.ZERO
	hero.velocity.x = move_toward(hero.velocity.x, motion.x * _lift * 5.0, delta * 9.0)
	hero.velocity.z = move_toward(hero.velocity.z, motion.z * _lift * 5.0, delta * 9.0)
	var desired_y := climb * 3.3 * _lift
	if _landing:
		desired_y = -2.5
	elif local.y >= _dock.y + MAX_RISE:
		desired_y = minf(desired_y, -0.35)
	elif local.y < _dock.y + 0.18 and climb <= 0.0:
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
	return absf(local.x) < 5.1 and absf(local.z) < 4.7 and local.y > _dock.y - 0.75 and local.y < _dock.y + MAX_RISE + 2.0


func _available(game: Node) -> bool:
	return game != null and game.has_method("can_use_snow_side_activity") and game.can_use_snow_side_activity()

extends Node3D

const WATER := preload("res://assets/shaders/snow_hot_spring.gdshader")
const STEAM := preload("res://assets/shaders/snow_hot_spring_steam.gdshader")
const GROUND := preload("res://assets/shaders/snow_hot_spring_ground.gdshader")
const SNOW_TEXTURE := preload("res://assets/Textures/Snow/7/7_diffuseOriginal.bmp")
const SFX := preload("res://scripts/ui_sfx.gd")
const SURFACE_Y := -0.13
const HARVEST_FLAG := "_snow_hot_spring_frostberries"
const REACH := 1.65
const VENT_REACH := 0.93
const EFFECT_RANGE := 35.0
const RIPPLE_LIFETIME := 2.4
const THAWABLE_RELIC_SCENE := preload("res://scenes/thawable_golden_relic.tscn")

var host
var _water: ShaderMaterial
var _ripples := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
var _ripple_slot := 0
var _vapour: Array[GPUParticles3D] = []
var _vent_puff: GPUParticles3D
var _splash: GPUParticles3D
var _berry_splash: Node3D
var _prompt: Label3D
var _jump_lock := 0.0
var _bubble_clock := 0.4
var _step_clock := 0.0
var _bubble_pool: Array[MeshInstance3D] = []
var _bubble_ages := PackedFloat32Array()
var _bubble_cursor := 0
var _near_camera := false
var _rng := RandomNumberGenerator.new()
var _thawable_relic: Node3D
var _carried_thawable: Node3D
var _thaw_heat_zone: Area3D
var _relic_prompt: Label3D

@onready var _shelf: Marker3D = $WarmShelf
@onready var _bush: Marker3D = $FrostberryBush
@onready var _vent: Marker3D = $SteamVent


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_rng.seed = 721039
	var basin := $Basin.get_node("BasinTerrain") as MeshInstance3D
	basin.create_trimesh_collision()
	var bank := $Basin.get_node("SnowCrustedSlate") as MeshInstance3D
	bank.create_trimesh_collision()
	var ground := ShaderMaterial.new()
	ground.shader = GROUND
	ground.set_shader_parameter("ground_snow", SNOW_TEXTURE)
	basin.material_override = ground
	for i in bank.mesh.get_surface_count():
		var palette := bank.mesh.surface_get_material(i) as StandardMaterial3D
		if palette != null and palette.resource_name.begins_with("Slate "):
			var stone := ShaderMaterial.new()
			stone.shader = GROUND
			stone.set_shader_parameter("slate", true)
			stone.set_shader_parameter("stone_color", palette.albedo_color.darkened(0.12))
			bank.set_surface_override_material(i, stone)
	$SpringAmbience.center = global_position
	var surface := $Basin.get_node("SpringWater") as MeshInstance3D
	_water = ShaderMaterial.new()
	_water.shader = WATER
	_water.render_priority = -2
	surface.material_override = _water
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.set_shader_parameter("ripples", _ripples)

	# The low sheet, rising wisps and jet have separate launch heights and drift.
	_vapour.append(_steam_at(Vector3(-0.4, -0.07, -0.3), 16, 4.4, Vector3(2.90, 0.045, 1.57), Vector2(3.4, 1.08), 0.31, Vector3(0.62, 0.13, 0.15)))
	_vapour.append(_steam_at(Vector3(0.65, 0.03, -1.05), 11, 3.65, Vector3(1.12, 0.07, 0.55), Vector2(2.15, 1.8), 0.50, Vector3(0.30, 0.66, 0.14)))
	_vapour.append(_steam_at(_shelf.position, 5, 1.8, Vector3(0.16, 0.025, 0.16), Vector2(0.52, 0.84), 0.39, Vector3(0.15, 0.42, 0.08)))
	_vapour.append(_steam_at(_vent.position + Vector3.UP * 0.15, 9, 1.95, Vector3(0.23, 0.03, 0.19), Vector2(1.05, 1.40), 0.64, Vector3(0.39, 0.94, 0.1)))
	_vent_puff = _steam_at(_vent.position + Vector3.UP * 0.13, 13, 1.25, Vector3(0.21, 0.05, 0.18), Vector2(1.65, 1.62), 0.78, Vector3(0.34, 1.0, 0.13))
	_vent_puff.one_shot = true
	_vent_puff.explosiveness = 0.88
	_splash = _build_splash()
	_build_bubbles()
	_build_berries()
	_build_vent_stones()
	_prompt = Label3D.new()
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.font_size = 44
	_prompt.outline_size = 9
	_prompt.pixel_size = 0.0058
	_prompt.modulate = Color("fff3d6")
	_prompt.outline_modulate = Color("233136")
	_prompt.hide()
	add_child(_prompt)
	_setup_thawable_relic()


func surface_height() -> float:
	return global_position.y + SURFACE_Y


func depth_at(point: Vector3) -> float:
	var offset := to_local(point)
	if absf(offset.x) > 5.7 or absf(offset.z) > 3.9:
		return -1.0
	var p := Vector2(offset.x / 4.75, offset.z / 3.10)
	var angle := p.angle()
	var rim := 1.0 + 0.105 * cos(3.0 * angle + 0.55) + 0.062 * sin(5.0 * angle - 0.42) + 0.038 * sin(2.0 * angle)
	var shore := p.length() / rim
	return -1.0 if shore >= 0.995 else 0.79 * (1.0 - smoothstep(0.47, 0.995, shore))


func ripple(point: Vector3, strength: float) -> void:
	var local := to_local(point)
	# Quiet bubbles must not overwrite the entry splash or a swimming wake.
	var slot := _ripple_slot
	for i in _ripples.size():
		var candidate := (_ripple_slot + i) % _ripples.size()
		var active := _ripples[candidate]
		var remaining_strength := active.w * (1.0 - active.z / RIPPLE_LIFETIME)
		if remaining_strength <= strength:
			_ripples[candidate] = Vector4(local.x, local.z, 0.0, strength)
			_ripple_slot = (candidate + 1) % _ripples.size()
			return
		if active.z > _ripples[slot].z:
			slot = candidate
	if strength >= 0.28:
		_ripples[slot] = Vector4(local.x, local.z, 0.0, strength)
		_ripple_slot = (slot + 1) % _ripples.size()


func enter_water(point: Vector3, vertical_speed: float) -> void:
	var impact := clampf(-vertical_speed / 7.5, 0.2, 1.0)
	ripple(point, 0.38 + impact)
	_splash.position = to_local(point)
	_splash.position.y = SURFACE_Y + 0.035
	_splash.speed_scale = 0.78 + 0.40 * impact
	_splash.restart()
	_splash.emitting = true
	for i in 4:
		_make_bubble(_splash.position + Vector3(_rng.randf_range(-0.27, 0.27), 0, _rng.randf_range(-0.24, 0.24)))


func wake(point: Vector3, speed: float, delta: float) -> void:
	_step_clock = maxf(0.0, _step_clock - delta)
	if _step_clock > 0.0:
		return
	var local := to_local(point)
	if speed > 0.45:
		ripple(point, 0.28)
		_make_bubble(local)
		_step_clock = 0.39
	else:
		_make_bubble(local + Vector3(_rng.randf_range(-0.37, 0.37), 0, _rng.randf_range(-0.37, 0.37)))
		_step_clock = 1.35


func launch_at(point: Vector3) -> bool:
	if _jump_lock > 0.0 or not _is_near(point, _vent, VENT_REACH):
		return false
	_jump_lock = 1.35
	_vent_puff.restart()
	_vent_puff.emitting = true
	ripple(to_global(_vent.position - Vector3(0.34, 0.0, 0.8)), 0.76)
	return true


func _process(delta: float) -> void:
	_jump_lock = maxf(0.0, _jump_lock - delta)
	var camera := get_viewport().get_camera_3d()
	var near := camera != null and camera.global_position.distance_squared_to(global_position) < EFFECT_RANGE * EFFECT_RANGE
	if near != _near_camera:
		_near_camera = near
		for cloud in _vapour:
			cloud.emitting = near
		$LanternLight.visible = near
	if not near:
		_prompt.hide()
		return
	for i in _ripples.size():
		_ripples[i].z = minf(_ripples[i].z + delta, RIPPLE_LIFETIME)
	_water.set_shader_parameter("ripples", _ripples)
	_update_bubbles(delta)
	_update_prompt()
	_update_relic_prompt()


func _is_near(point: Vector3, marker: Node3D, radius: float) -> bool:
	var diff := point - marker.global_position
	return absf(diff.y) < 0.67 and Vector2(diff.x, diff.z).length_squared() < radius * radius


func _current_target() -> Marker3D:
	if not is_instance_valid(host) or not host.can_use_snow_side_activity():
		return null
	var player: CharacterBody3D = host.player
	if host.snow_town.in_town or player.has_meta("opening_combat") or player.cooking or player.health <= 0.0:
		return null
	var at := player.global_position
	if _is_near(at, _vent, VENT_REACH):
		return _vent
	if _berry_splash.visible and _is_near(at, _bush, REACH):
		return _bush
	return _shelf if _is_near(at, _shelf, REACH) else null


func _update_prompt() -> void:
	var target := _current_target()
	_prompt.visible = target != null
	if target == null:
		return
	_prompt.position = target.position + Vector3.UP * (0.85 if target == _shelf else 1.05)
	if target == _bush:
		_prompt.text = "F  采摘霜冻浆果"
	elif target == _shelf:
		_prompt.text = "F  使用暖石台"
	else:
		_prompt.text = "空格  蒸汽弹跳" if _jump_lock <= 0.0 else "地热喷口蓄压中"


func interact() -> bool:
	if _interact_with_relic():
		return true
	match _current_target():
		_bush:
			var inv := RunState.cooking_inventory
			var before := inv.ingredients.duplicate()
			RunState.give_item(HARVEST_FLAG)
			inv.add_ingredient(FoodData.FROZEN_SPRING_BERRIES, 4)
			if RunState.save_progress() != OK:
				RunState.take_item(HARVEST_FLAG)
				inv.ingredients = before
				inv.changed.emit()
				host.hud.show_notice("采摘进度未保存，请重试。")
				return true
			_berry_splash.hide()
			_update_prompt()
			SFX.play_pickup(self)
			host.hud.show_notice("霜冻浆果 ×4 · 到池边暖石台解冻")
			return true
		_shelf:
			host.open_recipe_cook(false, true)
			return true
	return false



## --- 通用热源解冻物件：温泉只是其中一种热源 ---
func _setup_thawable_relic() -> void:
	if RunState.has_item("golden_recipe_frost_fragment"):
		return
	_thawable_relic = THAWABLE_RELIC_SCENE.instantiate() as RigidBody3D
	_thawable_relic.name = "FrozenGoldenRecipeRelic"
	get_parent().add_child(_thawable_relic)
	# 放在温泉西侧的雪地上，玩家需要先找到并搬运过来。
	_thawable_relic.global_position = global_position + Vector3(-10.5, 1.0, 1.5)
	_thawable_relic.add_to_group("thawable_objects")

	_thaw_heat_zone = Area3D.new()
	_thaw_heat_zone.name = "ThawHeatZone"
	_thaw_heat_zone.collision_layer = 0
	_thaw_heat_zone.collision_mask = 1
	_thaw_heat_zone.monitoring = true
	var zone_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 4.0
	zone_shape.shape = sphere
	_thaw_heat_zone.add_child(zone_shape)
	add_child(_thaw_heat_zone)
	_thaw_heat_zone.body_entered.connect(_on_thaw_heat_body_entered)
	_thaw_heat_zone.body_exited.connect(_on_thaw_heat_body_exited)

	_relic_prompt = Label3D.new()
	_relic_prompt.name = "RelicInteractionPrompt"
	_relic_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_relic_prompt.font_size = 38
	_relic_prompt.outline_size = 8
	_relic_prompt.pixel_size = 0.0058
	_relic_prompt.modulate = Color("fff3d6")
	_relic_prompt.outline_modulate = Color("233136")
	_relic_prompt.hide()
	add_child(_relic_prompt)


func _on_thaw_heat_body_entered(body: Node3D) -> void:
	if body.is_in_group("thawable_objects") and body.has_method("set_in_hot_spring"):
		body.set_in_hot_spring(true)
		var callback := Callable(self, "_on_relic_thaw_completed")
		if body.has_signal("thaw_completed") and not body.is_connected("thaw_completed", callback):
			body.connect("thaw_completed", callback)


func _on_thaw_heat_body_exited(body: Node3D) -> void:
	if body.is_in_group("thawable_objects") and body.has_method("set_in_hot_spring"):
		body.set_in_hot_spring(false)


func _on_relic_thaw_completed(body: Node) -> void:
	if body == _thawable_relic:
		ripple(body.global_position, 0.9)
		host.hud.show_notice("冰块融化了！里面似乎封存着一页古老食谱。靠近后按 F 查看。")


func _update_relic_prompt() -> void:
	if not is_instance_valid(_relic_prompt) or not is_instance_valid(host) or not is_instance_valid(host.player):
		return
	var player: Node3D = host.player
	var target := _carried_thawable
	if target == null and is_instance_valid(_thawable_relic):
		target = _thawable_relic
	if target == null:
		_relic_prompt.hide()
		return
	var distance := player.global_position.distance_to(target.global_position)
	if distance > 3.4:
		_relic_prompt.hide()
		return
	_relic_prompt.global_position = target.global_position + Vector3.UP * 1.65
	if _carried_thawable != null:
		_relic_prompt.text = "F  放入温泉" if not _thawable_relic.is_thawed else "F  查看遗物"
	elif _thawable_relic.is_thawed:
		_relic_prompt.text = "F  收集黄金食谱残页"
	else:
		_relic_prompt.text = "F  搬起冰封巨块"
	_relic_prompt.show()


func _interact_with_relic() -> bool:
	if not is_instance_valid(host) or not is_instance_valid(host.player):
		return false
	var player: Node3D = host.player
	if is_instance_valid(_thawable_relic) and _thawable_relic.is_thawed and not _thawable_relic.is_collected:
		if player.global_position.distance_to(_thawable_relic.global_position) > 3.4:
			return false
		if _thawable_relic.collect_result():
			var clue := String(_thawable_relic.clue_text)
			host.hud.show_notice("获得隐藏线索：黄金食谱残页\n" + clue)
			SFX.play_pickup(self)
			_thawable_relic.queue_free()
			_thawable_relic = null
			_relic_prompt.hide()
		else:
			host.hud.show_notice("线索保存失败，请重试。")
		return true

	if _carried_thawable != null:
		var local := to_local(player.global_position)
		if absf(local.x) > 6.0 or absf(local.z) > 4.5:
			return false
		_carried_thawable.drop_at(to_global(Vector3(local.x, SURFACE_Y + 0.12, local.z)))
		_carried_thawable = null
		return true

	if not is_instance_valid(_thawable_relic) or _thawable_relic.is_thawed or _thawable_relic.is_carried:
		return false
	if player.global_position.distance_to(_thawable_relic.global_position) > 3.4:
		return false
	if _thawable_relic.pick_up(player):
		_carried_thawable = _thawable_relic
		return true
	return false

func _steam_at(at: Vector3, amount: int, life: float, box: Vector3, size: Vector2, opacity: float, flow: Vector3) -> GPUParticles3D:
	var steam := GPUParticles3D.new()
	steam.position = at
	steam.amount = amount
	steam.lifetime = life
	steam.preprocess = 0.0
	steam.randomness = 0.32
	steam.emitting = false
	steam.visibility_aabb = AABB(Vector3(-5, -2, -4), Vector3(13, 10, 10))
	var puff := ParticleProcessMaterial.new()
	puff.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	puff.emission_box_extents = box
	puff.direction = flow.normalized()
	puff.spread = 18.0
	puff.initial_velocity_min = flow.length() * 0.67
	puff.initial_velocity_max = flow.length() * 1.35
	puff.gravity = Vector3(0.10, 0.05, 0.025)
	puff.angular_velocity_min = -12.0
	puff.angular_velocity_max = 16.0
	puff.angle_min = -16.0
	puff.angle_max = 16.0
	puff.scale_min = 0.62
	puff.scale_max = 1.17
	var scale_over_life := Curve.new()
	scale_over_life.add_point(Vector2(0.0, 0.32))
	scale_over_life.add_point(Vector2(0.42, 0.77))
	scale_over_life.add_point(Vector2(1.0, 1.0))
	var scale_texture := CurveTexture.new()
	scale_texture.curve = scale_over_life
	puff.scale_curve = scale_texture
	var color_fade := Gradient.new()
	color_fade.offsets = PackedFloat32Array([0.0, 0.13, 0.40, 1.0])
	color_fade.colors = PackedColorArray([Color(1,1,1,0), Color(1,1,1,0.87), Color.WHITE, Color(1,1,1,0)])
	var gradient := GradientTexture1D.new()
	gradient.gradient = color_fade
	puff.color_ramp = gradient
	steam.process_material = puff
	var quad := QuadMesh.new()
	quad.size = size
	var material := ShaderMaterial.new()
	material.shader = STEAM
	material.render_priority = 3
	material.set_shader_parameter("tint", Color(0.90, 0.97, 1.0, opacity))
	quad.material = material
	steam.draw_pass_1 = quad
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(steam)
	return steam


func _build_splash() -> GPUParticles3D:
	var splash := GPUParticles3D.new()
	splash.emitting = false
	splash.one_shot = true
	splash.explosiveness = 0.98
	splash.amount = 19
	splash.lifetime = 0.54
	var spray := ParticleProcessMaterial.new()
	spray.direction = Vector3.UP
	spray.spread = 64.0
	spray.initial_velocity_min = 1.5
	spray.initial_velocity_max = 3.35
	spray.gravity = Vector3(0, -9.4, 0)
	spray.scale_min = 0.52
	spray.scale_max = 1.22
	splash.process_material = spray
	var mesh := SphereMesh.new()
	mesh.radius = 0.037
	mesh.height = 0.092
	mesh.radial_segments = 8
	mesh.rings = 4
	mesh.material = _material(Color("a9ede9"), 0.26)
	splash.draw_pass_1 = mesh
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(splash)
	return splash


func _build_bubbles() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.056
	mesh.height = 0.112
	mesh.radial_segments = 8
	mesh.rings = 4
	var material := _material(Color(0.77, 0.97, 0.94, 0.69), 0.22)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.render_priority = 1
	mesh.material = material
	for i in 14:
		var bubble := MeshInstance3D.new()
		bubble.mesh = mesh
		bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bubble.hide()
		add_child(bubble)
		_bubble_pool.append(bubble)
		_bubble_ages.append(0.0)


func _make_bubble(at: Vector3) -> void:
	var index := _bubble_cursor
	_bubble_cursor = (_bubble_cursor + 1) % _bubble_pool.size()
	_bubble_ages[index] = _rng.randf_range(0.46, 0.85)
	_bubble_pool[index].position = Vector3(at.x, SURFACE_Y - _rng.randf_range(0.06, 0.22), at.z)
	_bubble_pool[index].show()


func _update_bubbles(delta: float) -> void:
	_bubble_clock -= delta
	if _bubble_clock <= 0.0:
		var source := Vector3(0.95, 0, -1.6) if _rng.randf() < 0.64 else Vector3(-1.05, 0, 0.27)
		_make_bubble(source + Vector3(_rng.randf_range(-0.75, 0.75), 0, _rng.randf_range(-0.42, 0.42)))
		_bubble_clock = _rng.randf_range(0.25, 0.79)
	for i in _bubble_pool.size():
		if _bubble_ages[i] <= 0.0:
			continue
		_bubble_ages[i] -= delta
		var bubble := _bubble_pool[i]
		bubble.position += Vector3(0.07, 0.39, 0.03) * delta
		bubble.scale = Vector3.ONE * (0.42 + 0.7 * clampf((bubble.position.y - SURFACE_Y + 0.25) / 0.25, 0, 1))
		if bubble.position.y > SURFACE_Y + 0.08 or _bubble_ages[i] <= 0:
			bubble.hide()
			_bubble_ages[i] = 0
			ripple(bubble.global_position, 0.12)


func _build_berries() -> void:
	_berry_splash = Node3D.new()
	_bush.add_child(_berry_splash)
	_berry_splash.visible = not RunState.has_item(HARVEST_FLAG)
	var branch := _material(Color("625b51"), 0.93)
	var berry := _material(Color("98488a"), 0.4)
	var frost := _material(Color("b9e1ee"), 0.55)
	for i in 9:
		var a := float(i) * 2.4
		var p := Vector3(sin(a) * 0.21, 0.15 + i * 0.021, cos(a) * 0.19)
		var twig := _sphere(_bush, p * 0.5, Vector3(0.022, p.length() * 0.56, 0.027), branch)
		twig.quaternion = Quaternion(Vector3.UP, p.normalized())
		_sphere(_berry_splash, p, Vector3(0.048, 0.051, 0.048), berry)
		_sphere(_berry_splash, p + Vector3.UP * 0.035, Vector3(0.048, 0.021, 0.045), frost)


func _build_vent_stones() -> void:
	var stone := _material(Color("5d6767"), 0.87)
	var mineral := _material(Color("738376"), 0.92)
	for i in 7:
		var a := float(i) * TAU / 7.0
		var at := _vent.position + Vector3(cos(a) * 0.37, -0.02, sin(a) * 0.30)
		var chip := _sphere(self, at, Vector3(0.15, 0.11 + 0.039 * sin(i * 3.1), 0.11), stone)
		chip.rotation.y = a
		_sphere(self, at + Vector3.UP * 0.065, Vector3(0.09, 0.028, 0.064), mineral)


func _sphere(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 7
	mesh.rings = 4
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	instance.scale = size * 2.0
	parent.add_child(instance)
	return instance


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

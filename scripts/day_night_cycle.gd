extends Node3D

## 第一章雪地昼夜循环：白天保持 duration → 用 duration 慢慢变黑 → 用 duration 慢慢变白 → 重复。
## 夜晚同步下雨，雨量最大时触发 ARCFLUX 闪电。
## 自动寻找场景里的 "SnowWorld"(或 "World")，及其太阳/环境/路灯灯光。
## 仅在第一章（RunState.chapter_mode）由 game.gd 挂载；试炼场也直接实例化本脚本。

const RainScript := preload("res://addons/nimblux_fx/nodes_3d/nimblux_rain_3d.gd")
const BoltScript := preload("res://addons/arcflux_fx/nodes_3d/arcflux_bolt_3d.gd")
const BluePalette := preload("res://addons/arcflux_fx/palettes/blue.tres")
const LightningWood := preload("res://scenes/lightning_wood.tscn")
const PickupSfx := preload("res://scripts/ui_sfx.gd")
const TREE_RANGE := 55.0
const PLAYER_STRIKE_CHANCE := 0.25
const PLAYER_STRIKE_DAMAGE := 12.0
const WARNING_TIME := 0.9
const STRIKE_RADIUS := 1.55
const PICKUP_REACH := 2.1

@export var duration := 120.0  ## 每段时长（秒）：白天、变黑、变白各这么久
@export var rain_max_drops := 4500
@export var lightning_amount_threshold := 0.92
@export var lightning_interval := 3.0
@export var lightning_interval_jitter := 1.5

var snow_world: Node3D
var _t := 0.0
var _found := false
var _sun: DirectionalLight3D
var _env: Environment
var _sky: ProceduralSkyMaterial
var _lamp_omni: Array = []
var _lamp_spot: Array = []
var _glow_mats: Array = []
var _rain: NimbluxRain3D
var _flight_rain_budget := false
var _flight_ripples_before := true
var _flight_splashes_before := true
var _bolt: ArcfluxBolt3D
var _flash: DirectionalLight3D
var _flash_rect: ColorRect
var _lightning_timer := 0.0
var _castle: Node3D
var _hall_environment: Environment
var _hall_camera: Camera3D
var _previous_camera_environment: Environment
var _warning: MeshInstance3D
var _warning_left := 0.0
var _warning_player_height := 0.0
var _tree_tops: Dictionary[Node3D, Vector3] = {}
var _wood_drops: Dictionary[Node3D, Node3D] = {}
var _wood_prompt: Label3D
var _nearby_wood: Node3D

# 启动时抓取的“当前白天”基准，保证前 60s 与现在雪地完全一致
var _day_top: Color
var _day_hor: Color
var _day_gnd_hor: Color
var _day_gnd_bot: Color
var _day_sun_col: Color
var _day_sun_energy: float

# 过渡目标配色（傍晚 / 夜晚）——夜晚整体提亮，保证任务看得清、不死黑
const SKY_TOP_DUSK  = Color(0.10, 0.14, 0.30, 1)
const SKY_TOP_NIGHT = Color(0.10, 0.14, 0.26, 1)
const SKY_HOR_DUSK  = Color(0.90, 0.52, 0.32, 1)
const SKY_HOR_NIGHT = Color(0.25, 0.32, 0.50, 1)
const GND_HOR_DUSK  = Color(0.30, 0.27, 0.32, 1)
const GND_HOR_NIGHT = Color(0.16, 0.20, 0.32, 1)
const GND_BOT_DUSK  = Color(0.12, 0.12, 0.16, 1)
const GND_BOT_NIGHT = Color(0.10, 0.12, 0.20, 1)
const SUN_DUSK  = Color(1.0, 0.62, 0.42, 1)
const SUN_NIGHT = Color(0.65, 0.74, 0.95, 1)
const AMB_NIGHT = Color(0.45, 0.52, 0.68, 1)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _process(delta: float) -> void:
	if not _found:
		_try_find()
		return
	var phase := maxf(duration, 0.01)
	var whole := phase * 3.0
	_t = fmod(_t + delta, whole)
	var darkness := 0.0
	if _t > phase:
		var into := _t - phase
		if into < phase:
			darkness = into / phase
		else:
			darkness = 1.0 - (into - phase) / phase
	# _apply 用 0.5 表示白天、1.0 表示全黑，沿用原来的过渡配色。
	var sheltered := _is_sheltered()
	_apply(0.5 + 0.5 * clampf(darkness, 0.0, 1.0), sheltered)
	_update_hall_environment(sheltered)
	_update_storm(clampf(darkness, 0.0, 1.0), delta)
	if snow_world != null:
		_update_wood_prompt()


func _try_find() -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var world := root.find_child("SnowWorld", true, false)
	if world == null:
		world = root.find_child("World", true, false)
	var search_root: Node = world if world != null else root

	_sun = search_root.find_child("DirectionalLight3D", true, false) as DirectionalLight3D
	var env_node := search_root.find_child("WorldEnvironment", true, false)
	if env_node is WorldEnvironment:
		_env = env_node.environment
	if _env != null and _env.sky is Sky:
		_sky = _env.sky.sky_material
	for lamp in get_tree().get_nodes_in_group("snow_street_lamp"):
		if search_root.is_ancestor_of(lamp):
			_collect(lamp)

	if _sun != null or _env != null or _sky != null:
		_found = true
		_snapshot_day()
		_castle = get_tree().get_first_node_in_group("ice_castle") as Node3D
		if is_instance_valid(_castle) and _env != null:
			_hall_environment = _env.duplicate(true) as Environment
			_hall_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_hall_environment.ambient_light_color = Color("b7c9e4")
			_hall_environment.ambient_light_energy = 0.9
			_hall_environment.ambient_light_sky_contribution = 0.0
		var sheltered := _is_sheltered()
		_apply(0.5, sheltered)
		_update_hall_environment(sheltered)
		_setup_storm()
		_update_storm(0.0, 0.0)
		if snow_world != null:
			_setup_snow_strikes()


func _snapshot_day() -> void:
	if _sky != null:
		_day_top = _sky.sky_top_color
		_day_hor = _sky.sky_horizon_color
		_day_gnd_hor = _sky.ground_horizon_color
		_day_gnd_bot = _sky.ground_bottom_color
	if _sun != null:
		_day_sun_col = _sun.light_color
		_day_sun_energy = _sun.light_energy


func _collect(root: Node) -> void:
	for c in root.get_children():
		if c.name == "LanternOmniLight":
			_lamp_omni.append(c)
		elif c.name == "LanternSpotLight":
			_lamp_spot.append(c)
		elif c.name == "GlowCore" and c.material_override is StandardMaterial3D:
			_glow_mats.append(c.material_override)
		_collect(c)


func _setup_storm() -> void:
	if _rain == null:
		_rain = RainScript.new() as NimbluxRain3D
		_rain.name = "NightRain"
		_rain.amount = 0.0
		_rain.max_drops = rain_max_drops
		_rain.max_ripples = 350
		_rain.max_splashes = 250
		_rain.splash_radius = 12.0
		_rain.ground_height = 0.0
		_rain.emission = 0.35
		add_child(_rain)
		if is_instance_valid(_castle):
			_castle.shelter_rain(_rain)

	if _bolt == null:
		_bolt = BoltScript.new() as ArcfluxBolt3D
		_bolt.name = "NightLightning"
		_bolt.autoplay = false
		_bolt.one_shot = true
		_bolt.free_on_finish = false
		_bolt.palette = BluePalette
		_bolt.width = 0.55
		_bolt.halo_width = 10.0
		_bolt.intensity = 2.0
		_bolt.flicker_time = 0.45
		_bolt.afterglow = 1.0
		_bolt.light_enabled = true
		_bolt.light_energy = 12.0
		_bolt.light_range = 30.0
		add_child(_bolt)

	if _flash == null:
		_flash = DirectionalLight3D.new()
		_flash.name = "LightningFlash"
		_flash.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		_flash.light_color = Color(0.78, 0.86, 1.0)
		_flash.light_energy = 0.0
		add_child(_flash)

	if _flash_rect == null:
		var layer := CanvasLayer.new()
		layer.name = "LightningFlashLayer"
		_flash_rect = ColorRect.new()
		_flash_rect.name = "LightningFlashRect"
		_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
		layer.add_child(_flash_rect)
		add_child(layer)


func _update_storm(darkness: float, delta: float) -> void:
	if _rain == null:
		return
	var camera := get_viewport().get_camera_3d()
	var flying := camera != null and camera.has_meta("dounai_flight")
	if flying != _flight_rain_budget:
		_flight_rain_budget = flying
		if flying:
			_flight_ripples_before = _rain.ripples
			_flight_splashes_before = _rain.splashes
			_rain.ripples = false
			_rain.splashes = false
		else:
			_rain.ripples = _flight_ripples_before
			_rain.splashes = _flight_splashes_before
	_rain.amount = darkness * (0.45 if flying else 1.0)
	var sheltered := _is_sheltered()
	_bolt.visible = not sheltered
	_flash.visible = not sheltered
	_flash_rect.visible = not sheltered
	if sheltered or (snow_world != null and not _can_target_snow_player()):
		_cancel_warning()
		# Leave any current strike time to expire while the player is under cover.
		_lightning_timer = maxf(_lightning_timer - delta, 0.0)
		return
	if darkness < lightning_amount_threshold:
		_cancel_warning()
		_lightning_timer = 0.0
		return
	if _warning_left > 0.0:
		_warning_left -= delta
		if _warning_left <= 0.0:
			_resolve_player_strike()
		else:
			var pulse := 0.65 + 0.35 * sin(_warning_left * 32.0)
			_warning.material_override.albedo_color = Color(0.60, 0.83, 1.0, pulse)
		return
	_lightning_timer -= delta
	if _lightning_timer > 0.0:
		return
	if snow_world != null:
		_choose_snow_strike()
	else:
		_strike_lightning()
	_lightning_timer = lightning_interval + randf() * lightning_interval_jitter


func _is_sheltered() -> bool:
	if not is_instance_valid(_castle):
		return false
	var player := get_tree().get_first_node_in_group("Player") as Node3D
	var camera := get_viewport().get_camera_3d()
	return (player != null and _castle.contains_hall_point(player.global_position + Vector3.UP)) \
		or (camera != null and _castle.contains_hall_point(camera.global_position))


func _update_hall_environment(sheltered: bool) -> void:
	var camera := get_viewport().get_camera_3d() if sheltered and _hall_environment != null else null
	if camera == _hall_camera:
		return
	if is_instance_valid(_hall_camera) and _hall_camera.environment == _hall_environment:
		_hall_camera.environment = _previous_camera_environment
	_hall_camera = camera
	_previous_camera_environment = null
	if _hall_camera != null:
		_previous_camera_environment = _hall_camera.environment
		_hall_camera.environment = _hall_environment


func _exit_tree() -> void:
	_update_hall_environment(false)


func _strike_lightning() -> void:
	if _bolt == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var forward := -cam.global_transform.basis.z
	var right := cam.global_transform.basis.x
	var ahead := forward * 8.0
	var side := right * randf_range(-6.0, 6.0)
	var from := cam.global_position + Vector3.UP * 20.0 + ahead + side
	var to := cam.global_position + ahead + side
	_show_lightning(from, to)


func _show_lightning(from: Vector3, to: Vector3) -> void:
	_bolt.strike(from, to)

	if _flash != null:
		var tw := create_tween()
		_flash.light_energy = 0.0
		tw.tween_property(_flash, "light_energy", 3.5, 0.02)
		tw.tween_property(_flash, "light_energy", 0.0, 0.28)
	if _flash_rect != null:
		var rect_tw := create_tween()
		_flash_rect.color.a = 0.0
		rect_tw.tween_property(_flash_rect, "color:a", 0.32, 0.02)
		rect_tw.tween_property(_flash_rect, "color:a", 0.0, 0.28)


func _setup_snow_strikes() -> void:
	var trees := snow_world.get_node_or_null("Trees")
	if trees != null:
		for child_node in trees.get_children():
			var tree := child_node as Node3D
			if tree == null:
				continue
			var bounds := AABB()
			for child in tree.find_children("*", "MeshInstance3D", true, false):
				var mesh := child as MeshInstance3D
				if mesh.mesh == null:
					continue
				var mesh_bounds: AABB = mesh.global_transform * mesh.get_aabb()
				bounds = mesh_bounds if not bounds.has_volume() else bounds.merge(mesh_bounds)
			if bounds.has_volume():
				var top := bounds.get_center()
				top.y = bounds.end.y - 0.15
				_tree_tops[tree as Node3D] = top

	register_winter_trees()
	var ring := TorusMesh.new()
	ring.inner_radius = STRIKE_RADIUS - 0.14
	ring.outer_radius = STRIKE_RADIUS
	ring.rings = 36
	ring.ring_segments = 8
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.60, 0.83, 1.0, 0.9)
	_warning = MeshInstance3D.new()
	_warning.name = "LightningWarning"
	_warning.mesh = ring
	_warning.material_override = material
	_warning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_warning.hide()
	add_child(_warning)

	_wood_prompt = Label3D.new()
	_wood_prompt.text = "F  拾取雷击木"
	_wood_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_wood_prompt.font_size = 34
	_wood_prompt.pixel_size = 0.007
	_wood_prompt.outline_size = 7
	_wood_prompt.outline_modulate = Color("14253d")
	_wood_prompt.modulate = Color("cce9ff")
	_wood_prompt.hide()
	add_child(_wood_prompt)


func _can_target_snow_player() -> bool:
	var game := get_parent()
	if not game.can_use_snow_side_activity() or game.is_snow_objective_obscured() or game.snow_town.in_town:
		return false
	var player: CharacterBody3D = game.player
	return not player.has_meta("opening_combat") and not player.has_meta("snow_shelter") \
		and not player.climbing and player.health > 0.0


func register_winter_trees() -> void:
	for tree in get_tree().get_nodes_in_group("ch01_winter_strike_tree"):
		if not tree is Node3D:
			continue
		var visual := tree.get_node_or_null("WinterFirVisual") as MeshInstance3D
		if visual == null or visual.mesh == null:
			continue
		var bounds: AABB = visual.global_transform * visual.get_aabb()
		var top := bounds.get_center()
		top.y = bounds.end.y - 0.15
		_tree_tops[tree as Node3D] = top


func _choose_snow_strike() -> void:
	var player: CharacterBody3D = get_parent().player
	var position_at := player.global_position
	var candidates: Array[Node3D] = []
	for tree in _tree_tops:
		if tree.global_position.distance_squared_to(position_at) <= TREE_RANGE * TREE_RANGE:
			candidates.append(tree)
	if randf() < PLAYER_STRIKE_CHANCE:
		var head := position_at + Vector3.UP * 1.1
		var cover := _ray(head, head + Vector3.UP * 35.0, [player.get_rid()])
		if cover.is_empty():
			var ground := _ray(head, position_at - Vector3.UP * 6.0, [player.get_rid()])
			_warning.global_position = ground.get("position", position_at - Vector3.UP * 0.8) + Vector3.UP * 0.08
			_warning_player_height = position_at.y
			_warning_left = WARNING_TIME
			_warning.show()
			return
	candidates.shuffle()
	for tree in candidates:
		if not _wood_drops.has(tree) and _try_strike_tree(tree, position_at):
			return


func _cancel_warning() -> void:
	if _warning != null:
		_warning.hide()
	_warning_left = 0.0


func _resolve_player_strike() -> void:
	_warning.hide()
	var game := get_parent()
	var player: CharacterBody3D = game.player
	var spot := _warning.global_position
	var offset := player.global_position - spot
	var hit := Vector2(offset.x, offset.z).length_squared() <= STRIKE_RADIUS * STRIKE_RADIUS \
		and absf(player.global_position.y - _warning_player_height) < 1.6
	_show_snow_bolt(player.global_position + Vector3.UP if hit else spot)
	if hit:
		var health_before: float = player.health
		player.take_damage(PLAYER_STRIKE_DAMAGE)
		if player.health < health_before:
			game.hud.show_notice("奶蛙被落雷击中了！")


func _try_strike_tree(tree: Node3D, player_position: Vector3) -> bool:
	var base := tree.global_position
	var toward_player := Vector2(player_position.x - base.x, player_position.z - base.z).angle()
	var lake := snow_world.get_node_or_null("WaterZone") as WaterZone
	var floor_body := snow_world.get_node_or_null("Floor")
	for angle_offset in [0.0, PI * 0.5, -PI * 0.5, PI]:
		var direction := Vector2.from_angle(toward_player + angle_offset)
		var spot := base + Vector3(direction.x, 0.0, direction.y) * 2.15
		if lake != null and lake.shore_offset(spot) < 0.7:
			continue
		var ground := _ray(spot + Vector3.UP * 4.0, spot - Vector3.UP * 3.0)
		if ground.is_empty() or ground["collider"] != floor_body:
			continue
		var drop := LightningWood.instantiate() as Node3D
		add_child(drop)
		drop.global_position = ground["position"]
		drop.rotation.y = -direction.angle()
		_wood_drops[tree] = drop
		_show_snow_bolt(_tree_tops[tree])
		return true
	return false


func _ray(from: Vector3, to: Vector3, exclude: Array[RID] = []) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, exclude)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _show_snow_bolt(impact: Vector3) -> void:
	var origin := impact + Vector3(randf_range(-4.0, 4.0), 24.0, randf_range(-4.0, 4.0))
	_show_lightning(origin, impact)


func _update_wood_prompt() -> void:
	_nearby_wood = null
	var game := get_parent()
	if not _wood_drops.is_empty() and game.can_use_snow_side_activity() \
			and not game.player.has_meta("opening_combat") and not _is_sheltered():
		var distance_squared := PICKUP_REACH * PICKUP_REACH
		for drop in _wood_drops.values():
			var candidate_distance: float = game.player.global_position.distance_squared_to(drop.global_position)
			if candidate_distance < distance_squared:
				distance_squared = candidate_distance
				_nearby_wood = drop
	_wood_prompt.visible = _nearby_wood != null
	if _nearby_wood != null:
		_wood_prompt.global_position = _nearby_wood.global_position + Vector3.UP * 0.85


func _unhandled_input(event: InputEvent) -> void:
	if _wood_prompt == null or not event.is_action_pressed("interact") or event.is_echo():
		return
	_update_wood_prompt()
	if _nearby_wood == null:
		return
	get_viewport().set_input_as_handled()
	var game := get_parent()
	RunState.give_item(RunState.LIGHTNING_WOOD)
	if RunState.save_progress() != OK:
		RunState.take_item(RunState.LIGHTNING_WOOD)
		game.hud.show_notice("雷击木拾取失败 · 按 F 重试")
		return
	_wood_drops.erase(_wood_drops.find_key(_nearby_wood))
	_nearby_wood.queue_free()
	_nearby_wood = null
	_wood_prompt.hide()
	PickupSfx.play_pickup(self)
	game.hud.show_notice("获得雷击木 ×1")


func _apply(k: float, sheltered: bool = false) -> void:
	# k=0.5 白天、k=1 全黑；路灯随变黑渐亮，随变白渐灭。
	var lamp_k := clampf((k - 0.5) / 0.25, 0.0, 1.0)
	for l in _lamp_omni:
		l.visible = lamp_k > 0.001
		l.light_energy = 7.0 * lamp_k
	for l in _lamp_spot:
		l.visible = lamp_k > 0.001
		l.light_energy = 3.5 * lamp_k
	for m in _glow_mats:
		m.emission_energy_multiplier = lerpf(0.3, 3.0, lamp_k)

	# 白天段完全保留雪地原有色彩，不做任何改动
	if k < 0.5:
		return

	# 0.5–0.75 转傍晚；0.75–1 入夜；反向时原路变白
	var day := clampf((k - 0.5) / 0.25, 0.0, 1.0)
	var night := clampf((k - 0.75) / 0.25, 0.0, 1.0)

	if _sky != null:
		_sky.sky_top_color = _day_top.lerp(SKY_TOP_DUSK, day).lerp(SKY_TOP_NIGHT, night)
		_sky.sky_horizon_color = _day_hor.lerp(SKY_HOR_DUSK, day).lerp(SKY_HOR_NIGHT, night)
		_sky.ground_horizon_color = _day_gnd_hor.lerp(GND_HOR_DUSK, day).lerp(GND_HOR_NIGHT, night)
		_sky.ground_bottom_color = _day_gnd_bot.lerp(GND_BOT_DUSK, day).lerp(GND_BOT_NIGHT, night)
		_sky.sky_energy_multiplier = lerpf(1.0, 0.6, night)
		_sky.ground_energy_multiplier = lerpf(1.0, 0.65, night)

	if _sun != null:
		_sun.light_color = _day_sun_col.lerp(SUN_DUSK, day).lerp(SUN_NIGHT, night)
		var e := _day_sun_energy
		if day > 0.0:
			e = lerpf(_day_sun_energy, 0.35, day)
		if night > 0.0:
			e = lerpf(0.35, 0.5, night)
		# 冰堡内由固定的室内灯照明，隔绝室外太阳光与动态阴影。
		_sun.light_energy = 0.0 if sheltered else e

	if _env != null:
		if night <= 0.0:
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_BG
			_env.ambient_light_energy = 1.0
		else:
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_env.ambient_light_color = AMB_NIGHT
			_env.ambient_light_energy = lerpf(0.5, 0.7, night)

extends Node3D

## 第一章雪地昼夜循环：白天保持 duration → 用 duration 慢慢变黑 → 用 duration 慢慢变白 → 重复。
## 夜晚同步下雨，雨量最大时触发 ARCFLUX 闪电。
## 自动寻找场景里的 "SnowWorld"(或 "World")，及其太阳/环境/路灯灯光。
## 仅在第一章（RunState.chapter_mode）由 game.gd 挂载；试炼场也直接实例化本脚本。

const RainScript := preload("res://addons/nimblux_fx/nodes_3d/nimblux_rain_3d.gd")
const BoltScript := preload("res://addons/arcflux_fx/nodes_3d/arcflux_bolt_3d.gd")
const BluePalette := preload("res://addons/arcflux_fx/palettes/blue.tres")

@export var duration := 120.0  ## 每段时长（秒）：白天、变黑、变白各这么久
@export var rain_max_drops := 4500
@export var lightning_amount_threshold := 0.92
@export var lightning_interval := 3.0
@export var lightning_interval_jitter := 1.5

var _t := 0.0
var _found := false
var _sun: DirectionalLight3D
var _env: Environment
var _sky: ProceduralSkyMaterial
var _lamp_omni: Array = []
var _lamp_spot: Array = []
var _glow_mats: Array = []
var _rain: NimbluxRain3D
var _bolt: ArcfluxBolt3D
var _flash: DirectionalLight3D
var _flash_rect: ColorRect
var _lightning_timer := 0.0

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
	_apply(0.5 + 0.5 * clampf(darkness, 0.0, 1.0))
	_update_storm(clampf(darkness, 0.0, 1.0), delta)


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
		_apply(0.5)
		_setup_storm()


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
	_rain.amount = darkness
	if darkness < lightning_amount_threshold:
		_lightning_timer = 0.0
		return
	_lightning_timer -= delta
	if _lightning_timer > 0.0:
		return
	_strike_lightning()
	_lightning_timer = lightning_interval + randf() * lightning_interval_jitter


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


func _apply(k: float) -> void:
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
		_sun.light_energy = e

	if _env != null:
		if night <= 0.0:
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_BG
			_env.ambient_light_energy = 1.0
		else:
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_env.ambient_light_color = AMB_NIGHT
			_env.ambient_light_energy = lerpf(0.5, 0.7, night)

extends Node3D
## Chapter one's outdoor snowfall. All flakes and their collisions run on the GPU.
const FLAKE_SHADER := preload("res://assets/shaders/chapter_one_snowflake.gdshader")
const FOOTPRINTS := preload("res://scripts/snow_footprints.gd")
const SNOW_LAYER := 1 << 19
const WIND_AUDIO := preload("res://assets/cinematics/snow_wind.ogg")
const MAX_SHELTERS := 24
# Toolkit core owns transitions and wind. Keep the chapter's shelter-aware renderer.
const TOOLKIT_CONTROLLER_PATH := "res://addons/weather_atmosphere/core/weather_controller_3d.gd"
const TOOLKIT_GENTLE_PATH := "res://addons/weather_atmosphere/presets/gentle_snow.tres"
const TOOLKIT_HEAVY_PATH := "res://addons/weather_atmosphere/presets/heavy_snow.tres"
const TOOLKIT_BLIZZARD_PATH := "res://addons/weather_atmosphere/presets/blizzard.tres"
const PASS_CENTER := Vector3(-39, 0, -138)

enum Quality { LOW, MEDIUM, HIGH }
@export_group("Atmosphere")
@export var quality := Quality.MEDIUM
@export var regional_weather := true
@export var use_weather_toolkit := false
@export var wind_audio_enabled := true
@export var fog_enabled := false
@export var ground_drift_enabled := false
@export var tree_sway_enabled := true
@export var optimize_3d_resolution := true
@export_range(0.5, 1.0, 0.01) var medium_3d_scale := 0.82
@export var storm_distance_culling := false
@export_range(0.0, 0.025, 0.0005) var calm_fog_density := 0.0025
@export_range(0.0, 0.05, 0.0005) var storm_fog_density := 0.018


@export_group("Snow")
@export_range(0.0, 1.0) var snowfall_intensity := 0.47
## X/Z wind direction in world space.
@export var wind_direction := Vector2(0.9, -0.45)
@export_range(0.0, 6.0, 0.05) var wind_strength := 0.85
@export_range(0.0, 3.0, 0.05) var gust_strength := 0.30

@export_group("Blizzard")
@export var automatic_blizzards := false
@export var blizzard_interval := Vector2(75.0, 135.0)
@export var blizzard_duration := Vector2(7.0, 11.0)
@export_range(0.0, 1.0) var blizzard_intensity := 0.62
@export_range(0.0, 8.0, 0.05) var blizzard_wind_strength := 1.1
@export_range(0.2, 10.0, 0.1) var weather_transition := 2.0

@export_group("Footprints")
@export_range(1.0, 60.0, 0.5) var footprint_lifetime := 18.0
@export_range(8, 128) var footprint_limit := 96

var story_lull := false
var _layers: Array[GPUParticles3D] = []
var _shelters: Array[GPUParticlesCollisionBox3D] = []
var _layer_offsets := PackedFloat32Array([20.0, 8.0, 2.5])
var _layer_wind := PackedFloat32Array([0.45, 1.0, 1.25])
var _rng := RandomNumberGenerator.new()
var _gust := FastNoiseLite.new()
var _elapsed := 0.0
var _blizzard_left := 0.0
var _next_blizzard := 0.0
var _storm_blend := 0.0
var _story_visibility := 1.0
var _floor_height := 0.0
var _has_camera_anchor := false
var _last_camera_position := Vector3.ZERO
var _house: Node3D
var _footprints: FOOTPRINTS
var _drift: GPUParticles3D
var _environment: Environment
var _wind_audio: AudioStreamPlayer
var _town_blend := 0.0
var _pass_blend := 0.0
var _indoor_blend := 0.0
var _effective_storm := 0.0
var _fog_density := 0.0
var _tree_update_left := 0.0
var _tree_discovery_left := 0.0
var _tree_visuals: Array[Node3D] = []
var _tree_rest: Array[Vector3] = []
var _quality_scale := 1.0
var _quality_applied := -1
var _toolkit: Variant
var _toolkit_profiles: Dictionary = {}
var _toolkit_profile_key := ""
var _toolkit_state: Dictionary = {}
var _visual_tick_left := 0.0
var _visual_accumulated := 0.0
var _shelter_anchor := Vector3.INF
var _active_shelter_count := 0
var _original_viewport_scale := 1.0
var _viewport_scale_owned := false
var _native_resolution := false
var _range_camera: Camera3D
var _original_camera_far := 420.0



const HIT_FLASH = preload("res://scripts/ch01_hit_flash.gd")
const HIT_SHADER = preload("res://assets/shaders/ch01_combat_hit.gdshader")
var _hit_pool: Array[MeshInstance3D] = []
var _hit_cursor := 0
var _combat_pressure_left := 0.0
var _combat_weather_scale := 1.0
var _combat_lights: Array[WeakRef] = []

func note_combat_burst() -> void:
	_combat_pressure_left = 1.15

func combat_particle_scale() -> float:
	return [0.45, 0.68, 1.0][quality]

func try_combat_light(owner: Node) -> bool:
	for i in range(_combat_lights.size() - 1, -1, -1):
		if _combat_lights[i].get_ref() == null:
			_combat_lights.remove_at(i)
	if _combat_lights.size() >= [1, 2, 4][quality]:
		return false
	_combat_lights.append(weakref(owner))
	return true

func spawn_combat_hit(at: Vector3) -> Node3D:
	note_combat_burst()
	var flash: MeshInstance3D = _hit_pool[_hit_cursor]
	_hit_cursor = (_hit_cursor + 1) % _hit_pool.size()
	flash.burst(at)
	return flash

func _ready() -> void:
	# Opening dialogue pauses gameplay, but the view through the window can still go quiet.
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("ch01_vfx_budget")
	var hit_mesh := QuadMesh.new()
	hit_mesh.size = Vector2(5.0, 5.0)
	for i in 16:
		var flash := HIT_FLASH.new()
		flash.prepare(hit_mesh, HIT_SHADER)
		add_child(flash)
		_hit_pool.append(flash)
	_original_viewport_scale = get_viewport().scaling_3d_scale
	_rng.randomize()
	_gust.seed = _rng.randi()
	_gust.frequency = 0.17
	_schedule_blizzard()
	var map := get_parent() as Node3D
	_house = map.get_node("House")
	_floor_height = map.global_position.y
	if fog_enabled:
		_optimize_boundary_geometry(map)
	_add_collision_boxes(map)
	_add_town_shelters.call_deferred()
	_warm_combat_rendering.call_deferred()
	var world_environment := map.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_environment != null:
		_environment = world_environment.environment
		_fog_density = calm_fog_density if fog_enabled else 0.0
		if not fog_enabled:
			_environment.fog_enabled = false
			_environment.volumetric_fog_enabled = false
			_environment.fog_density = 0.0
			_environment.fog_height_density = 0.0
	_setup_toolkit()
	_setup_audio()
	_cache_trees.call_deferred()
	# The shared IceCave scene has its own legacy emitter when run on its own.
	var cave_snow := map.get_node_or_null("IceCave/snow_fall")
	if cave_snow != null:
		cave_snow.queue_free()

	_add_layer("FarSnow", 1100, Vector3(37, 9, 37), 8.0, Vector2(1.1, 1.7),
		Vector2(0.08, 0.17), Vector4(7, 14, 48, 65), 0.53)
	_add_layer("MidSnow", 570, Vector3(16, 5, 16), 7.0, Vector2(1.25, 2.3),
		Vector2(0.085, 0.18), Vector4(2, 4.5, 18, 28), 0.71)
	_add_layer("NearSnow", 48, Vector3(5, 3.5, 5), 5.0, Vector2(1.0, 2.1),
		Vector2(0.14, 0.29), Vector4(0.6, 1.65, 5.5, 8.0), 0.72)

	if ground_drift_enabled:
		_add_layer("GroundDrift", 210, Vector3(18, 0.20, 18), 3.5, Vector2(1.8, 4.5),
			Vector2(0.33, 0.75), Vector4(1.6, 4.0, 21.0, 32.0), 0.24)
		_drift = _layers.pop_back()
		var drift_material := _drift.process_material as ParticleProcessMaterial
		drift_material.collision_mode = ParticleProcessMaterial.COLLISION_DISABLED
		drift_material.spread = 11.0
		drift_material.direction = Vector3(wind_direction.x, 0, wind_direction.y).normalized()
		(_drift.material_override as ShaderMaterial).set_shader_parameter("drift_layer", true)
	_apply_quality()

	_footprints = FOOTPRINTS.new()
	_footprints.name = "SnowFootprints"
	_footprints.process_mode = Node.PROCESS_MODE_PAUSABLE
	_footprints.capacity = footprint_limit
	_footprints.lifetime = footprint_lifetime
	_footprints.snow_floor = map.get_node("Floor")
	_footprints.shelters = _shelters
	add_child(_footprints)


# Render the cosmetic variants in a tiny isolated viewport before combat.
# This does not spawn real attacks, hit enemies, play sounds or advance cast_count.
func _warm_combat_rendering() -> void:
	var viewport := SubViewport.new()
	viewport.name = "CombatShaderWarmup"
	viewport.size = Vector2i(64, 64)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.position = Vector3(0.0, 4.0, 7.0)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	var ring_scene := load("res://scenes/fire_ring_effect.tscn") as PackedScene
	if ring_scene != null:
		var ring := ring_scene.instantiate() as Node3D
		viewport.add_child(ring)
		ring.configure(Vector3.ZERO, 0.0, 6.5, 0.45, true, [null], false)
		ring.set_physics_process(false)
		ring.scale = Vector3(0.7, 1.0, 0.7)
	var quad := QuadMesh.new()
	quad.size = Vector2(5.0, 5.0)
	var hit := MeshInstance3D.new()
	hit.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = HIT_SHADER
	material.set_shader_parameter("progress", 0.25)
	hit.material_override = material
	hit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	viewport.add_child(hit)
	hit.position = Vector3(0, 1, 0)
	hit.basis = camera.basis
	# A few frames allow particle allocation and first shader draw to complete.
	for i in 6:
		await get_tree().process_frame
	if is_instance_valid(viewport):
		viewport.queue_free()


## Pass a positive duration in seconds, or use the authored duration range.
func start_blizzard(duration: float = -1.0) -> void:
	_blizzard_left = duration if duration > 0.0 else _sample_range(blizzard_duration)
	_schedule_blizzard()


func clear_blizzard() -> void:
	_blizzard_left = 0.0
	_schedule_blizzard()


func _process(delta: float) -> void:
	story_lull = _house.opening_active() and _house.opening.snow_lull
	if not get_tree().paused:
		_elapsed += delta
		_combat_pressure_left = maxf(0.0, _combat_pressure_left - delta)
		var combat_target := 1.0
		if _combat_pressure_left > 0.0 and _effective_storm > 0.4:
			combat_target = [0.60, 0.72, 0.86][quality]
		_combat_weather_scale = move_toward(_combat_weather_scale, combat_target, delta * (3.0 if combat_target < _combat_weather_scale else 0.65))
		if _blizzard_left > 0.0:
			_blizzard_left = maxf(0.0, _blizzard_left - delta)
		elif automatic_blizzards and not story_lull:
			_next_blizzard -= delta
			if _next_blizzard <= 0.0:
				start_blizzard()
		_storm_blend = move_toward(_storm_blend, float(_blizzard_left > 0.0), delta / weather_transition)
	_story_visibility = move_toward(_story_visibility, float(not story_lull), delta * 2.0)

	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var camera_pos := camera.get_global_transform_interpolated().origin
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var at := player.global_position if is_instance_valid(player) else camera_pos
	var flying := camera.has_meta("dounai_flight")
	_update_regions(at, camera_pos, delta)
	_apply_quality()
	_visual_tick_left -= delta
	_visual_accumulated += delta
	var update_flakes := _visual_tick_left <= 0.0
	if update_flakes:
		_visual_tick_left = 0.065
	_update_near_shelters(camera_pos)
	_effective_storm = maxf(_storm_blend, _pass_blend * 0.66)
	_effective_storm *= 1.0 - _town_blend * 0.63
	var calm := lerpf(snowfall_intensity, 0.31, _town_blend)
	var intensity := lerpf(calm, blizzard_intensity, _effective_storm)
	_update_toolkit(camera, player)
	if not _toolkit_state.is_empty():
		intensity = clampf(float(_toolkit_state["snow_intensity"]), 0.0, 1.0)
		# Mist is also the profile's normalized visual severity, used for snowfall
		# streaks, drift, tree movement response and footprint burial.
		_effective_storm = clampf(inverse_lerp(0.12, 0.78, float(_toolkit_state["mist_intensity"])), 0.0, 1.0)
	# Preserve the original footprint contact/animation system, with weather-dependent burial.
	_footprints.coverage_rate = lerpf(0.56, 3.4, _effective_storm) * lerpf(1.0, 0.72, _town_blend) * _story_visibility
	var forward := -camera.global_basis.z
	var reset_particles := not _has_camera_anchor or camera_pos.distance_squared_to(_last_camera_position) > 40.0 * 40.0
	var airflow := _get_wind()
	for i in _layers.size():
		var flakes := _layers[i]
		flakes.global_position = camera_pos + forward * _layer_offsets[i] + Vector3.UP * 3.5
		if not update_flakes and not reset_particles:
			continue
		flakes.amount_ratio = intensity * _quality_scale * (_combat_weather_scale if i < 2 else 1.0) * (0.45 if flying else 1.0)
		flakes.emitting = intensity > 0.001 and _story_visibility > 0.01
		var material := flakes.process_material as ParticleProcessMaterial
		var fall_factor := 1.0
		if not _toolkit_state.is_empty():
			fall_factor = clampf(float(_toolkit_state["fall_speed_scale"]) / 0.60, 0.65, 1.8)
		material.gravity = Vector3(airflow.x * _layer_wind[i], -0.5 * fall_factor, airflow.y * _layer_wind[i])
		var draw_material := flakes.material_override as ShaderMaterial
		draw_material.set_shader_parameter("story_visibility", _story_visibility)
		draw_material.set_shader_parameter("storm_blend", _effective_storm if fog_enabled or ground_drift_enabled else 0.0)
		draw_material.set_shader_parameter("wind_vector", airflow)
		if reset_particles and flakes.emitting:
			flakes.restart()
	if is_instance_valid(_drift):
		if flying:
			_drift.emitting = false
		else:
			_update_drift(at, forward, airflow, reset_particles, update_flakes)
	if update_flakes or reset_particles:
		if storm_distance_culling:
			_update_camera_range(camera, _visual_accumulated)
		_update_atmosphere(_visual_accumulated)
		_visual_accumulated = 0.0
	if not flying:
		_update_trees(at, airflow, delta)
	_last_camera_position = camera_pos
	_has_camera_anchor = true


# The real toolkit 1.0.1 controller is instantiated without its bundled
# precipitation, audio, lightning or fog renderers: those would duplicate
# chapter-one gameplay/rendering and could interfere with DayNight.
func _setup_toolkit() -> void:
	if not use_weather_toolkit:
		return
	# The vendor license does not allow redistributing the addon as source.
	# A teammate without their own local copy can still play using native weather.
	for path in [TOOLKIT_CONTROLLER_PATH, TOOLKIT_GENTLE_PATH, TOOLKIT_HEAVY_PATH, TOOLKIT_BLIZZARD_PATH]:
		if not ResourceLoader.exists(path):
			push_warning("Weather Atmosphere Toolkit not installed; using native chapter-one weather.")
			return
	var controller_script := load(TOOLKIT_CONTROLLER_PATH) as Script
	var gentle := load(TOOLKIT_GENTLE_PATH) as Resource
	var heavy := load(TOOLKIT_HEAVY_PATH) as Resource
	var blizzard := load(TOOLKIT_BLIZZARD_PATH) as Resource
	if controller_script == null or not controller_script.can_instantiate() or gentle == null or heavy == null or blizzard == null:
		push_warning("Weather Atmosphere Toolkit could not load; using native chapter-one weather.")
		return
	_toolkit_profiles = {
		"town": _adapt_profile(gentle, "Christmas Town", 0.31, wind_strength * 0.48, 0.12, calm_fog_density * 0.43, 0.04, 0.09, 0.0),
		"forest": _adapt_profile(gentle, "Snowfield Forest", snowfall_intensity, wind_strength, 0.27, calm_fog_density, 0.12, 0.25, 0.0),
		"pass": _adapt_profile(heavy, "Snow Pass", lerpf(snowfall_intensity, blizzard_intensity, 0.66), blizzard_wind_strength * 1.12, 0.66, lerpf(calm_fog_density, storm_fog_density, 0.66), 0.555, 0.73, 0.002),
		"storm": _adapt_profile(blizzard, "Blizzard", blizzard_intensity, blizzard_wind_strength * 1.65, 0.93, storm_fog_density, 0.78, 1.0, 0.004),
		"town_storm": _adapt_profile(heavy, "Town Snow Squall", lerpf(0.31, blizzard_intensity, 0.37), blizzard_wind_strength * 0.49, 0.45, lerpf(calm_fog_density, storm_fog_density, 0.37) * 0.43, 0.364, 0.42, 0.0),
	}
	_toolkit = controller_script.new()
	_toolkit.name = "WeatherAtmosphereToolkit"
	_toolkit.manage_environment = false
	_toolkit.duplicate_environment_on_ready = false
	_toolkit.enable_forward_plus_volumetric_fog = false
	_toolkit.initial_profile = _toolkit_profiles["forest"]
	_toolkit.quality = 1
	add_child(_toolkit)
	_toolkit_profile_key = "forest"
	_toolkit_state = _toolkit.get_effective_state()


func _adapt_profile(base: Resource, label: String, intensity: float, wind: float,
		gust: float, density: float, mist: float, wind_audio: float, height_density: float) -> Resource:
	var profile: Variant = base.duplicate(true)
	profile.display_name = label
	profile.precipitation_intensity = intensity
	profile.wind_direction = Vector3(wind_direction.x, 0.0, wind_direction.y).normalized()
	profile.wind_speed = wind
	profile.gust_strength = gust
	profile.turbulence *= lerpf(0.35, 1.0, clampf(gust_strength / 1.5, 0.0, 1.0))
	profile.fog_density = density
	profile.fog_color = Color(0.76, 0.84, 0.94).lerp(Color(0.80, 0.84, 0.89), mist)
	profile.fog_height_density = height_density
	profile.fog_height = _floor_height + 1.0
	profile.mist_intensity = mist
	profile.wind_audio_level = wind_audio
	profile.lightning_enabled = false
	return profile


func _update_toolkit(camera: Camera3D, player: Node3D) -> void:
	if not use_weather_toolkit or not is_instance_valid(_toolkit):
		_toolkit_state.clear()
		return
	if _toolkit.camera != camera:
		_toolkit.set_camera(camera)
	if _toolkit.effect_target != player:
		_toolkit.set_effect_target(player)
	# Keep story/random blizzard scheduling in this scene; the toolkit interpolates profiles.
	var next_key := "forest"
	if _town_blend > 0.5:
		next_key = "town_storm" if _blizzard_left > 0.0 else "town"
	elif _blizzard_left > 0.0:
		next_key = "storm"
	elif _pass_blend > 0.5:
		next_key = "pass"
	if next_key != _toolkit_profile_key:
		_toolkit_profile_key = next_key
		_toolkit.transition_to(_toolkit_profiles[next_key], weather_transition)
	_toolkit_state = _toolkit.get_effective_state()


func _update_regions(at: Vector3, camera_pos: Vector3, delta: float) -> void:
	var town := false
	var game := get_parent().get_parent()
	var route: Variant = game.get("snow_town") if game != null else null
	if regional_weather and is_instance_valid(route) and route.has_method("is_town_position"):
		town = route.is_town_position(at, 2.0)
	var horizontal := Vector2(at.x - PASS_CENTER.x, at.z - PASS_CENTER.z)
	var highland := (1.0 - smoothstep(32.0, 82.0, horizontal.length())) if regional_weather else 0.0
	if town:
		highland = 0.0
	_town_blend = move_toward(_town_blend, float(town), delta / 3.0)
	_pass_blend = move_toward(_pass_blend, highland, delta / 3.0)
	_indoor_blend = move_toward(_indoor_blend, float(_point_sheltered(at + Vector3.UP) or _point_sheltered(camera_pos)), delta / 0.8)


func _point_sheltered(point: Vector3) -> bool:
	for shelter in _shelters:
		if is_instance_valid(shelter) and AABB(-shelter.size * 0.5, shelter.size).has_point(shelter.to_local(point)):
			return true
	return false


func _get_wind() -> Vector2:
	if use_weather_toolkit and is_instance_valid(_toolkit):
		var sampled: Vector3 = _toolkit.get_wind_velocity()
		return Vector2(sampled.x, sampled.z)
	var noise := Vector2(_gust.get_noise_1d(_elapsed), _gust.get_noise_2d(_elapsed, 61.3))
	var base := lerpf(wind_strength, blizzard_wind_strength * 1.65, _effective_storm)
	base *= lerpf(1.0, 0.48, _town_blend)
	return wind_direction.normalized() * base + noise * gust_strength * lerpf(0.75, 2.7, _effective_storm)


func _update_drift(at: Vector3, forward: Vector3, airflow: Vector2, reset: bool, update_visual: bool) -> void:
	var rate := lerpf(0.05, 0.86, _effective_storm) * (1.0 - _town_blend * 0.8) * (1.0 - _indoor_blend)
	var anchor := at + Vector3(forward.x, 0, forward.z) * 7.0
	anchor.y = _floor_height + 0.35
	_drift.global_position = anchor
	if not update_visual and not reset:
		return
	_drift.amount_ratio = rate * _quality_scale * _combat_weather_scale
	_drift.emitting = rate > 0.025 and quality != Quality.LOW
	var mat := _drift.process_material as ParticleProcessMaterial
	mat.direction = Vector3(airflow.x, 0, airflow.y).normalized()
	mat.gravity = Vector3(airflow.x * 0.62, 0.025, airflow.y * 0.62)
	var visual := _drift.material_override as ShaderMaterial
	visual.set_shader_parameter("storm_blend", _effective_storm)
	visual.set_shader_parameter("story_visibility", _story_visibility)
	visual.set_shader_parameter("wind_vector", airflow)
	if reset and _drift.emitting:
		_drift.restart()


func _apply_quality() -> void:
	if _quality_applied == quality:
		return
	_quality_applied = quality
	if optimize_3d_resolution:
		# 2D UI retains its full resolution. Only this scene's 3D buffer is scaled.
		var scale := 0.70 if quality == Quality.LOW else (1.0 if quality == Quality.HIGH else medium_3d_scale)
		get_viewport().scaling_3d_scale = _original_viewport_scale if _native_resolution else minf(_original_viewport_scale, scale)
		_viewport_scale_owned = true
	var sun := get_parent().get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun != null:
		sun.directional_shadow_max_distance = [25.0,38.0,70.0][quality]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality == Quality.HIGH else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if is_instance_valid(_toolkit):
		# Both controller quality enums use LOW=0, MEDIUM=1, HIGH=2.
		_toolkit.set_quality(int(quality))
	_quality_scale = 1.0
	var counts := [340, 170, 28, 80]
	if quality == Quality.LOW:
		counts = [180, 100, 20, 24]
	elif quality == Quality.HIGH:
		counts = [650, 320, 44, 135]
	for i in _layers.size():
		_layers[i].amount = counts[i]
		_layers[i].fixed_fps = 30 if quality == Quality.HIGH else 20
		var material := _layers[i].process_material as ParticleProcessMaterial
		# The billboard shader already masks ground and indoor boxes; only the
		# optional high preset needs simulation collision for these cosmetic flakes.
		material.collision_mode = ParticleProcessMaterial.COLLISION_DISABLED
	if is_instance_valid(_drift):
		_drift.amount = counts[3]
		_drift.fixed_fps = 20


# Settings menu: render resolution is independent from the preset.
func set_graphics_settings(preset: int, native_resolution: bool) -> void:
	var next := clampi(preset,0,2)
	if int(quality) == next and _native_resolution == native_resolution:
		return
	match next:
		0: quality = Quality.LOW
		2: quality = Quality.HIGH
		_: quality = Quality.MEDIUM
	_native_resolution = native_resolution
	_quality_applied = -1
	_apply_quality()


# Previously a transparent 800 x 800 plane shaded the whole viewport even
# where alpha was exactly zero. The same material now shades only the perimeter.
func _optimize_boundary_geometry(map: Node3D) -> void:
	var mist := map.get_node_or_null("BoundaryMist") as MeshInstance3D
	if mist == null or mist.mesh == null:
		return
	var mat := mist.mesh.surface_get_material(0)
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	const SEGMENTS := 64
	for i in SEGMENTS:
		var angle := TAU * float(i) / float(SEGMENTS)
		var direction := Vector2(cos(angle),sin(angle))
		var outside := 400.0 / maxf(absf(direction.x),absf(direction.y))
		vertices.append(Vector3(direction.x * 339.0,0,direction.y * 339.0))
		vertices.append(Vector3(direction.x * outside,0,direction.y * outside))
	for i in SEGMENTS:
		var a := i * 2
		var b := ((i + 1) % SEGMENTS) * 2
		indices.append_array(PackedInt32Array([a,b,a+1,a+1,b,b+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var ring := ArrayMesh.new()
	ring.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	ring.surface_set_material(0,mat)
	mist.mesh = ring


func _update_camera_range(camera: Camera3D, delta: float) -> void:
	if camera != _range_camera:
		if is_instance_valid(_range_camera):
			_range_camera.far = _original_camera_far
		_range_camera = camera
		_original_camera_far = camera.far
	# During dense snow, distant objects are hidden by fog already. Avoid
	# submitting them to the renderer. Restore the original vista in clear weather.
	var target := _original_camera_far
	if storm_distance_culling and quality != Quality.HIGH:
		var storm_limit := 140.0 if quality == Quality.LOW else 175.0
		target = lerpf(_original_camera_far, minf(_original_camera_far, storm_limit), smoothstep(0.35, 0.95, _effective_storm))
	camera.far = lerpf(camera.far, target, 1.0 - exp(-delta * 3.0))


func _exit_tree() -> void:
	if _viewport_scale_owned:
		get_viewport().scaling_3d_scale = _original_viewport_scale
	if is_instance_valid(_range_camera):
		_range_camera.far = _original_camera_far


func _setup_audio() -> void:
	_wind_audio = AudioStreamPlayer.new()
	_wind_audio.name = "RegionalWind"
	var stream := WIND_AUDIO.duplicate() as AudioStreamOggVorbis
	stream.loop = true
	_wind_audio.stream = stream
	_wind_audio.volume_db = -65.0
	add_child(_wind_audio)
	if wind_audio_enabled:
		_wind_audio.play()


func _update_atmosphere(delta: float) -> void:
	var fog_target := lerpf(calm_fog_density, storm_fog_density, _effective_storm)
	fog_target *= lerpf(1.0, 0.43, _town_blend)
	var fog_color := Color(0.76, 0.84, 0.94).lerp(Color(0.75, 0.79, 0.84), _effective_storm)
	var height_density := 0.0
	if not _toolkit_state.is_empty():
		fog_target = float(_toolkit_state["fog_density"])
		fog_color = _toolkit_state["fog_color"]
		height_density = float(_toolkit_state["fog_height_density"])
	fog_target *= (1.0 - _indoor_blend) * _story_visibility
	height_density *= (1.0 - _indoor_blend) * _story_visibility
	_fog_density = lerpf(_fog_density, fog_target, 1.0 - exp(-delta * 1.6)) if fog_enabled else 0.0
	if _environment != null:
		_environment.fog_enabled = fog_enabled and _fog_density > 0.00025
		if not fog_enabled:
			_environment.volumetric_fog_enabled = false
		_environment.fog_density = _fog_density
		_environment.fog_light_color = fog_color
		_environment.fog_height = _floor_height + 1.0
		_environment.fog_height_density = height_density if fog_enabled and quality == Quality.HIGH else 0.0
		_environment.fog_sky_affect = 0.26 + _effective_storm * 0.22
	var db := lerpf(-37.0, -19.0, _effective_storm) - _town_blend * 5.0 - _indoor_blend * 25.0
	if not _toolkit_state.is_empty():
		db = lerpf(-43.0, -19.0, clampf(float(_toolkit_state["wind_audio_level"]), 0.0, 1.0)) - _indoor_blend * 25.0
	var cinematic := get_node_or_null("/root/CinematicFlow")
	if not wind_audio_enabled or story_lull or (cinematic != null and cinematic.wind != null and cinematic.wind.playing):
		db = -65.0
	if wind_audio_enabled and not _wind_audio.playing:
		_wind_audio.play()
	elif not wind_audio_enabled and _wind_audio.volume_db < -62.0:
		_wind_audio.stop()
	_wind_audio.volume_db = lerpf(_wind_audio.volume_db, db, 1.0 - exp(-delta * 2.0))


func _cache_trees() -> void:
	for tree in get_tree().get_nodes_in_group("ch01_winter_strike_tree"):
		var visual := tree.get_node_or_null("WinterFirVisual") as Node3D
		if visual != null and not _tree_visuals.has(visual):
			_tree_visuals.append(visual)
			_tree_rest.append(visual.rotation)


func _update_trees(at: Vector3, airflow: Vector2, delta: float) -> void:
	_tree_discovery_left -= delta
	if _tree_discovery_left <= 0.0:
		_tree_discovery_left = 3.0
		_cache_trees()
	_tree_update_left -= delta
	if _tree_update_left > 0.0:
		return
	_tree_update_left = 0.22
	for i in _tree_visuals.size():
		var visual := _tree_visuals[i]
		if not is_instance_valid(visual):
			continue
		var target := _tree_rest[i]
		if tree_sway_enabled and quality != Quality.LOW and visual.global_position.distance_squared_to(at) < 33.0 * 33.0:
			var phase := _elapsed * 1.45 + visual.global_position.x * 0.18 + visual.global_position.z * 0.13
			var lean := minf(0.024, airflow.length() * 0.0045) * (0.55 + 0.45 * sin(phase))
			var local_wind := visual.get_parent_node_3d().global_basis.inverse() * Vector3(airflow.x, 0, airflow.y).normalized()
			target += Vector3(local_wind.z * lean, 0, -local_wind.x * lean)
		if visual.rotation.distance_squared_to(target) > 0.0000005:
			visual.rotation = visual.rotation.lerp(target, 0.56)


func _schedule_blizzard() -> void:
	_next_blizzard = _sample_range(blizzard_interval)


func _sample_range(bounds: Vector2) -> float:
	return maxf(0.1, _rng.randf_range(minf(bounds.x, bounds.y), maxf(bounds.x, bounds.y)))


func _add_layer(layer_name: String, count: int, extents: Vector3, life: float, speed: Vector2,
		sizes: Vector2, fade: Vector4, opacity: float) -> void:
	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_material.emission_box_extents = extents
	process_material.direction = Vector3.DOWN
	process_material.spread = 19.0
	process_material.initial_velocity_min = speed.x
	process_material.initial_velocity_max = speed.y
	process_material.gravity = Vector3(0, -0.5, 0)
	process_material.damping_min = 0.23
	process_material.damping_max = 0.64
	process_material.angle_min = -180.0
	process_material.angle_max = 180.0
	process_material.angular_velocity_min = -42.0
	process_material.angular_velocity_max = 42.0
	process_material.scale_min = sizes.x
	process_material.scale_max = sizes.y
	process_material.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT

	var material := ShaderMaterial.new()
	material.shader = FLAKE_SHADER
	material.set_shader_parameter("distance_fade", fade)
	material.set_shader_parameter("ground_height", _floor_height)
	material.set_shader_parameter("flake_color", Color(0.93, 0.965, 1.0, opacity))

	var flakes := GPUParticles3D.new()
	flakes.name = layer_name
	flakes.layers = SNOW_LAYER
	flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flakes.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	flakes.local_coords = false
	flakes.amount = count
	flakes.amount_ratio = snowfall_intensity
	flakes.emitting = false
	flakes.lifetime = life
	flakes.preprocess = minf(life * 0.20, 1.1)
	flakes.fixed_fps = 20
	flakes.collision_base_size = 0.04
	flakes.visibility_aabb = AABB(-extents - Vector3(30, 32, 30), extents * 2.0 + Vector3(60, 38, 60))
	flakes.process_material = process_material
	flakes.material_override = material
	flakes.draw_pass_1 = QuadMesh.new()
	add_child(flakes)
	_layers.append(flakes)


func _add_collision_boxes(map: Node3D) -> void:
	_add_box("SnowGround", map, AABB(Vector3(-400, -2, -400), Vector3(800, 2, 800)), false)
	# Lodge volumes follow the existing walk-in room and the upper-floor bay window.
	_add_box("LodgeShelter", _house, AABB(Vector3(-5.72, -0.4, -4.7), Vector3(11.44, 12.85, 9.55)))
	_add_box("LodgeBayShelter", _house, AABB(Vector3(-4.56, 4.0, 4.75), Vector3(1.91, 3.10, 1.13)))
	var castle := map.get_node("IceCastle") as Node3D
	_add_box("CastleHallShelter", castle, castle.RAIN_SHELTER)
	_add_box("CastleGateShelter", castle, castle.GATE_SHELTER)


func _add_town_shelters() -> void:
	# The village is built after SnowWorld. Only use rooms owned by this game instance.
	var game := get_parent().get_parent()
	if game.has_method("_finish_cinematic_entry"):
		while game.cinematic_entry and not game.startup_core_ready:
			await get_tree().process_frame
	for room: Node3D in get_tree().get_nodes_in_group("snow_shelter_room"):
		if not game.is_ancestor_of(room):
			continue
		var floor_mesh := room.get_node("IndoorFloor") as MeshInstance3D
		var bounds := floor_mesh.transform * floor_mesh.get_aabb()
		bounds.position.y -= 0.16
		bounds.size.y = 3.2
		_add_box(String(room.get_parent().name) + "Shelter", room, bounds)
	_shelter_anchor = Vector3.INF
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_update_near_shelters(camera.global_position)


func _add_box(box_name: String, anchor: Node3D, bounds: AABB, shelter := true) -> void:
	var box := GPUParticlesCollisionBox3D.new()
	box.name = box_name
	box.cull_mask = SNOW_LAYER
	box.size = bounds.size * anchor.global_basis.get_scale().abs()
	add_child(box)
	box.global_transform = Transform3D(anchor.global_basis.orthonormalized(), anchor.to_global(bounds.get_center()))
	if shelter:
		_shelters.append(box)


# Compatibility-safe visual clipping, in addition to existing particle collision boxes.
func _update_near_shelters(camera_pos: Vector3) -> void:
	if _shelter_anchor.distance_squared_to(camera_pos) < 64.0:
		return
	_shelter_anchor = camera_pos
	# Far snow fades by 65 m. Include bounding radius and movement margin so
	# no visible indoor point can escape the clip when the camera moves.
	var nearby: Array[GPUParticlesCollisionBox3D] = []
	for shelter in _shelters:
		if is_instance_valid(shelter):
			var radius := 74.0 + shelter.size.length() * 0.5
			if shelter.global_position.distance_squared_to(camera_pos) <= radius * radius:
				nearby.append(shelter)
	_sync_shelter_shader(nearby)


func _sync_shelter_shader(nearby: Array[GPUParticlesCollisionBox3D]) -> void:
	var centers := PackedVector4Array()
	var axes := PackedVector4Array()
	var extents := PackedVector4Array()
	centers.resize(MAX_SHELTERS)
	axes.resize(MAX_SHELTERS)
	extents.resize(MAX_SHELTERS)
	var count := mini(nearby.size(), MAX_SHELTERS)
	_active_shelter_count = count
	for i in count:
		var box := nearby[i]
		var center := box.global_position
		var x := box.global_basis.x.normalized()
		var z := box.global_basis.z.normalized()
		centers[i] = Vector4(center.x, center.y, center.z, 0.0)
		axes[i] = Vector4(x.x, x.z, z.x, z.z)
		extents[i] = Vector4(box.size.x * 0.5, box.size.y * 0.5, box.size.z * 0.5, 0.0)
	var all_layers := _layers.duplicate()
	all_layers.append(_drift)
	for layer in all_layers:
		if not is_instance_valid(layer):
			continue
		var shader := layer.material_override as ShaderMaterial
		shader.set_shader_parameter("shelter_count", count)
		shader.set_shader_parameter("shelter_centers", centers)
		shader.set_shader_parameter("shelter_axes", axes)
		shader.set_shader_parameter("shelter_extents", extents)

extends Node3D
## Chapter one's outdoor snowfall. All flakes and their collisions run on the GPU.
const FLAKE_SHADER := preload("res://assets/shaders/chapter_one_snowflake.gdshader")
const FOOTPRINTS := preload("res://scripts/snow_footprints.gd")
const SNOW_LAYER := 1 << 19

@export_group("Snow")
@export_range(0.0, 1.0) var snowfall_intensity := 0.47
## X/Z wind direction in world space.
@export var wind_direction := Vector2(0.9, -0.45)
@export_range(0.0, 6.0, 0.05) var wind_strength := 0.85
@export_range(0.0, 3.0, 0.05) var gust_strength := 0.75

@export_group("Blizzard")
@export var automatic_blizzards := true
@export var blizzard_interval := Vector2(75.0, 135.0)
@export var blizzard_duration := Vector2(7.0, 11.0)
@export_range(0.0, 1.0) var blizzard_intensity := 0.96
@export_range(0.0, 8.0, 0.05) var blizzard_wind_strength := 3.1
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


func _ready() -> void:
	# Opening dialogue pauses gameplay, but the view through the window can still go quiet.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_gust.seed = _rng.randi()
	_gust.frequency = 0.17
	_schedule_blizzard()
	var map := get_parent() as Node3D
	_house = map.get_node("House")
	_floor_height = map.global_position.y
	_add_collision_boxes(map)
	_add_town_shelters.call_deferred()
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

	_footprints = FOOTPRINTS.new()
	_footprints.name = "SnowFootprints"
	_footprints.process_mode = Node.PROCESS_MODE_PAUSABLE
	_footprints.capacity = footprint_limit
	_footprints.lifetime = footprint_lifetime
	_footprints.snow_floor = map.get_node("Floor")
	_footprints.shelters = _shelters
	add_child(_footprints)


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
		if _blizzard_left > 0.0:
			_blizzard_left = maxf(0.0, _blizzard_left - delta)
		elif automatic_blizzards and not story_lull:
			_next_blizzard -= delta
			if _next_blizzard <= 0.0:
				start_blizzard()
		_storm_blend = move_toward(_storm_blend, float(_blizzard_left > 0.0), delta / weather_transition)
	_story_visibility = move_toward(_story_visibility, float(not story_lull), delta * 2.0)

	var intensity := lerpf(snowfall_intensity, blizzard_intensity, _storm_blend)
	_footprints.coverage_rate = lerpf(0.42, 1.55, intensity * _story_visibility)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var camera_pos := camera.get_global_transform_interpolated().origin
	var forward := -camera.global_basis.z
	var reset_particles := not _has_camera_anchor or camera_pos.distance_squared_to(_last_camera_position) > 40.0 * 40.0
	var airflow := _get_wind()
	for i in _layers.size():
		var flakes := _layers[i]
		flakes.global_position = camera_pos + forward * _layer_offsets[i] + Vector3.UP * 3.5
		flakes.amount_ratio = intensity
		flakes.emitting = intensity > 0.001
		var material := flakes.process_material as ParticleProcessMaterial
		material.gravity = Vector3(airflow.x * _layer_wind[i], -0.5, airflow.y * _layer_wind[i])
		var draw_material := flakes.material_override as ShaderMaterial
		draw_material.set_shader_parameter("story_visibility", _story_visibility)
		draw_material.set_shader_parameter("storm_blend", _storm_blend)
		if reset_particles and flakes.emitting:
			flakes.restart()
	_last_camera_position = camera_pos
	_has_camera_anchor = true


func _get_wind() -> Vector2:
	var drift := Vector2(_gust.get_noise_1d(_elapsed), _gust.get_noise_2d(_elapsed, 61.3))
	return wind_direction.normalized() * lerpf(wind_strength, blizzard_wind_strength, _storm_blend) \
		+ drift * gust_strength * lerpf(1.0, 2.2, _storm_blend)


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
	flakes.preprocess = life * 0.65
	flakes.fixed_fps = 30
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
	for room: Node3D in get_tree().get_nodes_in_group("snow_shelter_room"):
		if not game.is_ancestor_of(room):
			continue
		var floor_mesh := room.get_node("IndoorFloor") as MeshInstance3D
		var bounds := floor_mesh.transform * floor_mesh.get_aabb()
		bounds.position.y -= 0.16
		bounds.size.y = 3.2
		_add_box(String(room.get_parent().name) + "Shelter", room, bounds)


func _add_box(box_name: String, anchor: Node3D, bounds: AABB, shelter := true) -> void:
	var box := GPUParticlesCollisionBox3D.new()
	box.name = box_name
	box.cull_mask = SNOW_LAYER
	box.size = bounds.size * anchor.global_basis.get_scale().abs()
	add_child(box)
	box.global_transform = Transform3D(anchor.global_basis.orthonormalized(), anchor.to_global(bounds.get_center()))
	if shelter:
		_shelters.append(box)

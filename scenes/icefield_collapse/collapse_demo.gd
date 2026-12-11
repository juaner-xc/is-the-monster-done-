extends Node3D

const CameraScript = preload("res://scripts/third_person_camera.gd")
const PassLandscape = preload("res://scripts/snow_pass_landscape.gd")
const Sequence = preload("collapse_sequence.gd")
const ICE_TICK = preload("res://assets/Audio/sfx-ice-impact.ogg")
const ICE_BREAK = preload("res://assets/Audio/sfx_ice_shatter.wav")
const PHASE_TEXT := [
	"风向突然变了。", "裂纹沿冰面扩散。", "雪脊崩落！", "沿着灯光退向旧运输道。"
]

var _rng := RandomNumberGenerator.new()
var _shake_strength := 0.0
var _shake_time := 0.0
var _shot_time := 0.0
var _playing := false

@onready var _audio_enabled := DisplayServer.get_name() != "headless"
@onready var sequence: Sequence = $IcefieldCollapse
@onready var camera: Camera3D = $Camera3D
@onready var sky: WorldEnvironment = $Environment
@onready var storm: AudioStreamPlayer = $Snowstorm
@onready var impact: AudioStreamPlayer = $Impact
@onready var status: Label = $HUD/Margin/Text/Status


func _ready() -> void:
	_rng.seed = 587
	_build_set()
	sequence.phase_changed.connect(_show_phase)
	sequence.shake_requested.connect(_request_shake)
	sequence.escape_ready.connect(_show_handoff)
	_update_shot(0.0)
	if "--icefield-demo-play" in OS.get_cmdline_user_args():
		_start_demo()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	match key:
		KEY_F, KEY_SPACE:
			_start_demo()
		KEY_R:
			_reset_demo()
		_:
			return
	get_viewport().set_input_as_handled()


func _start_demo() -> void:
	if _playing:
		return
	_reset_demo()
	_playing = sequence.start()
	if _playing and _audio_enabled:
		storm.play()


func _reset_demo() -> void:
	sequence.reset_sequence()
	_playing = false
	_shake_strength = 0.0
	_shake_time = 0.0
	_rng.seed = 587
	_shot_time = 0.0
	storm.stop()
	impact.stop()
	status.text = "按 F 或空格触发崩塌"
	_update_shot(0.0)


func _process(delta: float) -> void:
	if _playing:
		_shot_time = sequence.timeline.current_animation_position
	_update_shot(delta)
	storm.volume_db = lerpf(-25.0, -10.0, sequence.wind_level)


func _update_shot(delta: float) -> void:
	var focus := Vector3(-5, 5, -24)
	var shot := Vector3(10, 7, 13)
	if _shot_time < 8.0:
		var glance := smoothstep(1.4, 5.1, _shot_time) * (1.0 - smoothstep(6.0, 8.0, _shot_time))
		focus = focus.lerp(Vector3(-1.8, 0.55, -4.5), glance)
		shot = shot.lerp(Vector3(6.8, 3.55, 7.3), glance)
	elif _shot_time >= 14.0:
		var handoff := smoothstep(14.0, 18.8, _shot_time)
		shot = shot.lerp(Vector3(6.2, 3.5, -7.0), handoff)
		focus = focus.lerp(Vector3(5.0, 2.1, -23.5), handoff)
	var shake := Vector3.ZERO
	if _shake_time > 0.0:
		_shake_time -= delta
		shake = CameraScript.sample_shake(_rng, _shake_strength)
		_shake_strength = move_toward(_shake_strength, 0.0, delta * 1.8)
	camera.position = shot + shake
	camera.look_at(focus)
	sky.environment.fog_density = 0.008 + sequence.powder * 0.012


func _request_shake(strength: float, duration: float) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_time = maxf(_shake_time, duration)
	if _audio_enabled and strength >= 0.18:
		impact.stream = ICE_BREAK if strength >= 0.5 else ICE_TICK
		impact.pitch_scale = lerpf(0.96, 0.69, strength)
		impact.volume_db = lerpf(-20.0, -6.0, strength)
		impact.play()


func _show_phase(next: int) -> void:
	status.text = "%s   [R 重置]" % PHASE_TEXT[next]


func _show_handoff(_exit_transform: Transform3D, duration_seconds: float) -> void:
	_playing = false
	_shot_time = 20.0
	status.text = "逃亡交接 · %d 秒预留   [F / 空格重播]" % roundi(duration_seconds)


func _build_set() -> void:
	var snow := _material("a0b8d2")
	var bank := _material("809cb8")
	var rail := _material("384454")
	var timber := _material("645660")
	var lamp := _material("ffb667")
	lamp.emission_enabled = true
	lamp.emission = Color("ff9a50")
	lamp.emission_energy_multiplier = 1.1
	_box(Vector3(0, -0.48, -22), Vector3(190, 0.92, 190), snow)
	var cliff := PassLandscape.make_pass_cliff()
	add_child(cliff)
	cliff.position = Vector3(-13, -1, -27)
	cliff.scale = Vector3(0.86, 0.9, 0.94)
	_build_ridge(Vector3(-23, -1, -66), 58, 40, 25, 91)
	_build_ridge(Vector3(27, -1, -63), 41, 28, 24, 23)
	_build_ridge(Vector3(-17, -0.2, -39), 28, 15, 17, 57)
	for side in [-1, 1]:
		_box(Vector3(5 + side * 0.69, 0.033, -10.0), Vector3(0.075, 0.07, 31.5), rail)
	for index in 26:
		_box(Vector3(5, 0.011, 5.1 - index * 1.2), Vector3(2, 0.06, 0.22), timber)
	for depth in [-10, -16, -22]:
		for side in [-1, 1]:
			_box(Vector3(5 + side * 2.4, 1.55, depth), Vector3(0.26, 3.1, 0.46), timber)
		_box(Vector3(5, 3.15, depth), Vector3(5.0, 0.24, 0.48), timber)
		_box(Vector3(5, 2.8, depth), Vector3(0.25, 0.26, 0.25), lamp)
	var tunnel_wall := _material("46556d")
	var tunnel_dark := _material("181c2a")
	_box(Vector3(5, 2.15, -28), Vector3(5.50, 4.3, 0.35), tunnel_dark)
	for side in [-1, 1]:
		_box(Vector3(5 + side * 3, 2.15, -26.5), Vector3(1.1, 4.3, 3.8), tunnel_wall)
	_box(Vector3(5, 4.35, -26.5), Vector3(7.0, 0.9, 3.8), tunnel_wall)
	_box(Vector3(5, 4.86, -26.5), Vector3(7.1, 0.19, 3.95), snow)
	for index in 14:
		var side := -1.0 if index % 2 == 0 else 1.0
		var mound := SphereMesh.new()
		mound.radial_segments = 6
		mound.rings = 2
		_add_mesh(mound, bank, Vector3(side * (8 + index % 4 * 1.6), -0.09, 6 - index * 3.1),
			Vector3(4.7, 0.75 + index % 3 * 0.32, 5.2))


func _build_ridge(center: Vector3, width: float, height: float, depth: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var rows: Array[PackedVector3Array] = []
	for row in 4:
		var vertices := PackedVector3Array()
		for index in 9:
			var across := float(index) / 8.0
			var rise := pow(maxf(0.0, sin(across * PI)), 0.68)
			var taper := 1.0 - row * 0.12
			vertices.append(Vector3(
				(across - 0.5) * width * taper + row * 0.85,
				rise * height * row / 3.0 * rng.randf_range(0.76, 1.12),
				-depth * row / 3.0 + rng.randf_range(-1.3, 1.3)
			))
		rows.append(vertices)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for row in 3:
		for index in 8:
			var a := rows[row][index]
			var b := rows[row][index + 1]
			var c := rows[row + 1][index]
			var d := rows[row + 1][index + 1]
			for point in [a, b, c, b, d, c]:
				var is_crest: bool = point.y > height * 0.63
				surface.set_color(Color("c3d8ed") if is_crest else Color("7592b2"))
				surface.add_vertex(point)
	surface.generate_normals()
	var material := _material("ffffff")
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh(surface.commit(), material, center, Vector3.ONE)


func _material(hex: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.roughness = 0.91
	return material


func _box(at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add_mesh(mesh, material, at, Vector3.ONE)


func _add_mesh(mesh: Mesh, material: Material, at: Vector3, size: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)
	instance.position = at
	instance.scale = size

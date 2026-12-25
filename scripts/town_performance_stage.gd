extends Node3D

const PIANO := preload("res://scenes/town_piano.tscn")
const BAND := preload("res://scenes/npcs/winds_of_the_coast.tscn")
const AUDIENCE := preload("res://scripts/town_stage_audience.gd")
const PAVILION := preload("res://assets/town_props/stage/Winds_Christmas_Stage.glb")
const DECK_HEIGHT := 0.46
const ART_SCALE := Vector3(1.0, DECK_HEIGHT / 0.49, 0.94)

var _structure := StaticBody3D.new()


func _ready() -> void:
	add_to_group("snow_exploration_stage")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_structure.name = "WalkableStage"
	_structure.collision_mask = 0
	add_child(_structure)
	var pavilion := PAVILION.instantiate() as Node3D
	pavilion.name = "ChristmasPavilion"
	pavilion.scale = ART_SCALE
	add_child(pavilion)
	var sign := Label3D.new()
	sign.text = "剑湾之风"
	sign.position = Vector3(0, 3.98, 4.23)
	sign.font_size = 40
	sign.pixel_size = 0.0055
	sign.outline_size = 4
	sign.modulate = Color("ffe0a3")
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC"])
	sign.font = font
	add_child(sign)
	_build_collision()
	_build_lighting()

	var audience := AUDIENCE.new()
	audience.name = "StageAudience"
	add_child(audience)

	var band := BAND.instantiate()
	band.position = Vector3(0, DECK_HEIGHT, -1.52)
	add_child(band)
	var piano := PIANO.instantiate()
	piano.position = Vector3(0, DECK_HEIGHT, 0.35)
	piano.performance_started.connect(band.set_piano_performing.bind(true))
	piano.performance_ended.connect(band.set_piano_performing.bind(false))
	piano.performance_started.connect(audience.gather)
	piano.audience_beat.connect(audience.mark_piano_beat)
	piano.performance_ended.connect(audience.disperse)
	piano.performance_completed.connect(band.play_performance_praise)
	piano.performance_completed.connect(func(amount: int) -> void:
		var view_duration := audience.celebrate(amount)
		piano.show_audience_view(audience.overview, view_duration)
	)
	add_child(piano)


func _build_collision() -> void:
	# The Blender deck is flat across the performance area, with a gently curved apron.
	# Use a few boxes for the floor and a smooth ramp under the visual steps.
	var back := -3.65 * ART_SCALE.z
	for i in 12:
		var x := -5.5 + i
		var front := (3.8 + 0.52 * (1.0 - pow((absf(x) + 0.5) / 6.0, 2.0))) * ART_SCALE.z
		_collision(Vector3(x, DECK_HEIGHT * 0.5, (back + front) * 0.5),
				Vector3(1.0, DECK_HEIGHT, front - back))
	var ramp_start := 3.98
	var ramp_end := 5.73
	var ramp_rise := DECK_HEIGHT
	_collision(Vector3(0, ramp_rise * 0.5 - 0.075, (ramp_start + ramp_end) * 0.5),
			Vector3(4.30, 0.15, Vector2(ramp_rise, ramp_end - ramp_start).length()),
			atan2(ramp_rise, ramp_end - ramp_start))
	for x in [-5.55, 5.55]:
		for z in [-2.93 * ART_SCALE.z, 3.18 * ART_SCALE.z]:
			_collision(Vector3(x, 2.15, z), Vector3(0.76, 3.4, 0.76))
		_collision(Vector3(signf(x) * 5.70, 0.85, -0.02), Vector3(0.19, 0.78, 5.4))
	_collision(Vector3(0, 2.10, -3.26 * ART_SCALE.z), Vector3(10.70, 3.28, 0.20))


func _build_lighting() -> void:
	# The mesh already has emissive lanterns and stars. Three local spotlights
	# illuminate the performers beneath the snow-covered roof.
	_spot(Vector3(-3.8, 3.55, 3.6), Vector3(-1.68, 1.18, -0.7), Color("ffcc95"), 1.65, 42.0, true)
	_spot(Vector3(3.8, 3.55, 3.6), Vector3(1.68, 1.18, -0.7), Color("ffe5ba"), 1.45, 43.0, false)
	_spot(Vector3(0, 4.2, -2.65), Vector3(0, 1.2, -0.65), Color("b3cdff"), 0.96, 62.0, false)
	for x in [-4.75, 4.75]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x, 3.14 * ART_SCALE.y, 3.82 * ART_SCALE.z)
		lamp.light_color = Color("ffbe80")
		lamp.light_energy = 0.85
		lamp.omni_range = 4.5
		add_child(lamp)


func _spot(at: Vector3, target: Vector3, color: Color, energy: float, angle: float, shadows: bool) -> void:
	var lamp := SpotLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.spot_range = 11.0
	lamp.spot_angle = angle
	lamp.spot_angle_attenuation = 1.04
	lamp.shadow_enabled = shadows
	add_child(lamp)
	lamp.look_at(to_global(target))


func _collision(at: Vector3, size: Vector3, pitch := 0.0) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = at
	collider.rotation.x = pitch
	_structure.add_child(collider)

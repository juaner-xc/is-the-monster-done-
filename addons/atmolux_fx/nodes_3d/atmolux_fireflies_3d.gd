@tool
@icon("res://addons/atmolux_fx/icons/fireflies.svg")
class_name AtmoluxFireflies3D
extends AtmoluxBoxEffect3D
## Fireflies in a box. Each one wanders its own path and blinks on its own clock: a
## short soft light, a longer dark, never in step with the others. The light is a bright
## core in a soft halo on one camera-facing quad per firefly, additive, so a swarm over
## a shaft or a pond never turns into a white wall.
##
##   var f := AtmoluxFireflies3D.new()
##   f.position = Vector3(0, 1.2, 0)
##   f.box = Vector3(8, 2.5, 8)
##   f.count = 80
##   add_child(f)

const FIREFLIES_SHADER: Shader = preload("res://addons/atmolux_fx/shaders/atmolux_fireflies.gdshader")
const MAX_COUNT: int = 2000

## Fireflies at HIGH quality. 90 in the default 6 x 2.5 x 6 m box leaves about 20 of
## them lit at any moment (the blink duty), which is what reads as "fireflies" at the
## 640 px a store GIF is seen at; step 5's demo had to raise 60 to 170 to carry a whole
## frame, and the presets go from 12 (few) to 300 (dense).
@export_range(1, 2000, 1) var count: int = _default(&"count", 90):
	set(value):
		count = clampi(value, 1, MAX_COUNT)
		_rebuild_queued = true
## Seconds from one light to the next of one firefly (each has its own, 0.7 to 1.3 of
## this).
@export_range(0.5, 20.0, 0.1) var blink_period: float = _default(&"blink_period", 3.0)
## The lit share of the period: 0.32 is light for a short while, dark for twice as long.
@export_range(0.05, 0.9, 0.01) var duty: float = _default(&"duty", 0.32)
## Size of the glow in metres.
@export_range(0.02, 1.0, 0.005) var glow_size: float = _default(&"glow_size", 0.12)
## Brightness of the light.
@export_range(0.0, 3.0, 0.01) var brightness: float = _default(&"brightness", 1.0)
## How fast they fly.
@export_range(0.0, 4.0, 0.01) var speed: float = _default(&"speed", 1.0)
## How far one wanders from its resting point, as a share of the box.
@export_range(0.0, 0.5, 0.01) var wander: float = _default(&"wander", 0.12)

var _lights: ShaderMaterial


func _class_defaults() -> Dictionary:
	var d: Dictionary = super()
	d.merge({
		&"box": Vector3(6.0, 2.5, 6.0),
		&"count": 90,
		&"blink_period": 3.0,
		&"duty": 0.32,
		&"glow_size": 0.12,
		&"brightness": 1.0,
		&"speed": 1.0,
		&"wander": 0.12,
	}, true)
	return d


func _build() -> void:
	_lights = make_layer(FIREFLIES_SHADER, AtmoluxMeshes.quads(count_for(count)), PRIORITY_MOTES)
	_tick(0.0)


func _tick(_delta: float) -> void:
	if _lights == null:
		return
	_push_box()
	var s: float = world_scale()
	_lights.set_shader_parameter("ff_size", glow_size * s)
	_lights.set_shader_parameter("ff_period", blink_period)
	_lights.set_shader_parameter("ff_duty", duty)
	_lights.set_shader_parameter("ff_intensity", brightness)
	_lights.set_shader_parameter("ff_speed", speed)
	_lights.set_shader_parameter("ff_wander", wander)

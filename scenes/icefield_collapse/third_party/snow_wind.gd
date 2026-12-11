extends RefCounted
## Adapted from TCA Weather System's wind_controller.gd.
## Keeps signed gusts, turbulence, and smoothing local to this snow emitter.

const DIRECTION := Vector2(0.9635, 0.2696)
const GUST_PERIOD := 0.9

var _rng := RandomNumberGenerator.new()
var _gust := 0.0
var _gust_timer := 0.0
var _speed := 0.0
var _time := 0.0


func reset() -> void:
	_rng.seed = 1271
	_gust = 0.0
	_gust_timer = 0.0
	_speed = 0.0
	_time = 0.0


func sample(delta: float, intensity: float) -> Vector3:
	_time += delta
	_gust_timer -= delta
	if _gust_timer <= 0.0:
		_gust = _rng.randf_range(-2.0, 2.0)
		_gust_timer = GUST_PERIOD
	var turbulence := sin(_time * 1.8) * 0.5
	var target := 0.8 + intensity * (18.0 + _gust + turbulence)
	_speed = lerpf(_speed, target, 1.0 - exp(-5.0 * delta))
	return Vector3(DIRECTION.x * _speed, 0.0, DIRECTION.y * _speed)

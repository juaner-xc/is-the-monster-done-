extends Node3D
## 宝箱涌出的蝙蝠群：从宝箱飞向玩家，接触造成伤害，持续三秒后消失。

const BAT_SCENE := "res://assets/models/bat/bat_model.tscn"
const DAMAGE := 50.0

var _bats: Array[Node3D] = []
var _starts: Array[Vector3] = []
var _phases: Array[float] = []
var _hit_times: Array[float] = []
var _target: Node3D
var _life := 3.0
var _time := 0.0
var _finished := false


func start(origin: Vector3, target: Node3D, count: int, duration: float) -> void:
	_target = target
	_life = duration
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var packed := load(BAT_SCENE) as PackedScene
	if packed == null:
		return
	for i in count:
		var bat: Node = packed.instantiate()
		bat.set("model_scale", rng.randf_range(0.62, 0.92))
		bat.set("flap_speed", rng.randf_range(12.0, 16.0))
		bat.set("flap_amplitude", rng.randf_range(0.80, 1.15))
		add_child(bat)
		for mesh in bat.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bats.append(bat as Node3D)
		_starts.append(origin + Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(0.0, 0.7), rng.randf_range(-0.3, 0.3)))
		_phases.append(rng.randf_range(0.0, TAU))
		_hit_times.append(0.0)


func _process(delta: float) -> void:
	if _finished:
		return
	_time += delta
	if _time >= _life:
		_finished = true
		queue_free()
		return
	if not is_instance_valid(_target):
		return
	var target_pos: Vector3 = _target.global_position + Vector3.UP * 1.0
	for i in _bats.size():
		var bat: Node3D = _bats[i]
		var t: float = clampf(_time / _life, 0.0, 1.0)
		var desired: Vector3 = _starts[i].lerp(target_pos, clampf(t * 1.8, 0.0, 1.0))
		desired.x += sin(_time * 4.0 + _phases[i]) * 0.55
		desired.y += sin(_time * 5.0 + _phases[i]) * 0.40 + 0.45
		desired.z += cos(_time * 4.0 + _phases[i]) * 0.55
		bat.global_position = bat.global_position.lerp(desired, clampf(delta * 3.5, 0.0, 1.0))
		var to_target: Vector3 = target_pos - bat.global_position
		if to_target.length() > 0.01:
			bat.look_at(bat.global_position + to_target, Vector3.UP)
			bat.rotate_y(PI)
		if _time - _hit_times[i] > 0.6 and bat.global_position.distance_to(target_pos) < 0.95:
			_hit_times[i] = _time
			if _target.has_method("take_damage"):
				_target.take_damage(DAMAGE)

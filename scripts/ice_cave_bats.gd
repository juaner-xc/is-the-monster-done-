extends Node3D
class_name IceCaveBats

## 冰洞口蝙蝠群：分批从洞内飞出，向上散开后循环。

@export var bat_count: int = 7
@export var cycle_seconds: float = 8.0
@export var flight_seconds: float = 4.4

const BAT_SCENE := "res://assets/models/bat/bat_model.tscn"

var _bats: Array[Node3D] = []
var _starts: Array[Vector3] = []
var _ends: Array[Vector3] = []
var _delays: Array[float] = []
var _time: float = 0.0


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 903
	var packed: PackedScene = load(BAT_SCENE) as PackedScene
	if packed == null:
		return
	for i in bat_count:
		var bat: Node = packed.instantiate()
		bat.set("model_scale", rng.randf_range(0.72, 1.00))
		bat.set("flap_speed", rng.randf_range(10.0, 14.0))
		bat.set("flap_amplitude", rng.randf_range(0.75, 1.05))
		add_child(bat)
		for mesh in bat.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var node: Node3D = bat as Node3D
		_bats.append(node)
		_starts.append(Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(1.5, 2.1), rng.randf_range(2.8, 3.8)))
		_ends.append(Vector3(rng.randf_range(-5.5, 5.5), rng.randf_range(3.0, 4.8), rng.randf_range(6.5, 9.5)))
		_delays.append(float(i) * 0.85 + rng.randf_range(0.0, 0.25))


func _process(delta: float) -> void:
	_time += delta
	for i in _bats.size():
		var bat: Node3D = _bats[i]
		var local: float = fmod(_time + _delays[i], cycle_seconds)
		if local >= flight_seconds:
			bat.visible = false
			continue
		bat.visible = true
		var t: float = clampf(local / flight_seconds, 0.0, 1.0)
		var ease: float = t * t * (3.0 - 2.0 * t)
		var start: Vector3 = _starts[i]
		var end: Vector3 = _ends[i]
		var pos: Vector3 = start.lerp(end, ease)
		pos.y += sin(t * PI) * 0.5
		pos.x += sin(t * PI * 3.0 + float(i)) * 0.38
		bat.position = pos
		var tangent: Vector3 = (end - start).normalized() + Vector3.UP * (cos(t * PI) * 0.55)
		var parent: Node3D = bat.get_parent() as Node3D
		bat.look_at(parent.to_global(pos + tangent), Vector3.UP)
		bat.rotate_y(PI)

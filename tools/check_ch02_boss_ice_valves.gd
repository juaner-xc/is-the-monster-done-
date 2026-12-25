extends Node3D

const BOSS = preload("res://scripts/chapter2/ch02_boss.gd")
const VALVE = preload("res://scripts/chapter2/ch02_valve.gd")
const SHOT = preload("res://scenes/projectile.tscn")

var failures := 0

func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	if not ok:
		failures += 1

func _ready() -> void:
	var boss = BOSS.new()
	add_child(boss)
	boss.position = Vector3(15, 0, 0)
	boss.set_process(false)
	var valves: Array = []
	for i in 2:
		var valve = VALVE.new()
		add_child(valve)
		valve.position = Vector3(i * 4, 0, 0)
		valve.turned.connect(boss.on_valve_turned)
		boss.register_valve(valve)
		valves.append(valve)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var first = valves[0]
	var second = valves[1]
	check(first.get("_ice_body").collision_layer == 32 and not first.window_open, "target active outside overload")
	first.interact(null)
	check(not first.closed, "F does not close boss valve")
	var shot = SHOT.instantiate()
	add_child(shot)
	shot.configure(Vector3(0, 1.15, 4), Vector3.FORWARD, 1.0, 0.4)
	await get_tree().create_timer(0.8).timeout
	check(first.closed and first.frozen, "actual ice projectile freezes and closes valve")
	check(boss._valves_used == 1, "closure counted once")
	first.receive_ice_hit(first.global_position)
	check(boss._valves_used == 1, "duplicate hit ignored")
	boss._start_overload()
	check(boss.state == BOSS.State.STAGGER, "preclosed valve blocks overload")
	second.receive_ice_hit(second.global_position)
	check(second.closed and boss._valves_used == 2, "second closure counted")
	boss._start_overload()
	check(boss.state == BOSS.State.STAGGER and first.closed and second.closed, "both remain closed in later cycle")
	boss.reset_after_player_death()
	check(not first.closed and not second.closed and boss._valves_used == 0, "retry resets both")
	boss._start_overload()
	first.receive_ice_hit(first.global_position)
	check(boss.state == BOSS.State.STAGGER and first.closed, "hit during overload interrupts immediately")
	var ordinary = VALVE.new()
	add_child(ordinary)
	ordinary.interact(null)
	check(ordinary.closed, "ordinary F valve unchanged")
	get_tree().quit(failures)

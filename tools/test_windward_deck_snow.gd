extends Node3D

class TestHero extends CharacterBody3D:
	var health := 50.0
	var staff_mode := true
	var staff_ammo := FoodData.HEAT_SHOT

var player: TestHero
var failures := 0

func can_use_snow_side_activity() -> bool:
	return true

func check(condition: bool, message: String) -> void:
	print("PASS " if condition else "FAIL ", message)
	if not condition:
		failures += 1

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	RunState.windward_stage = 3
	player = TestHero.new()
	add_child(player)
	player.position = Vector3(2, 13, 0)
	var camera := Camera3D.new()
	add_child(camera)
	var station := preload("res://scenes/windward_station.tscn").instantiate()
	add_child(station)
	var trial = station.get_node("SteamPanTrial")
	trial.set_physics_process(false)
	var ground := StaticBody3D.new()
	ground.add_to_group("heat_reactive_snow")
	ground.position = Vector3(14, 0, 0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 1, 4)
	shape.shape = box
	ground.add_child(shape)
	add_child(ground)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(trial._deck_snow.size() == 6, "six platform snowbanks")
	camera.position = ground.position + Vector3(0, 3, 1)
	camera.look_at(ground.position)
	check(trial.aimed_heat_target(player, camera).is_empty(), "first flight rejects unrelated terrain")
	for i in range(2):
		var pile: StaticBody3D = trial._deck_snow[i]
		camera.position = pile.global_position + Vector3(0, 2.0, -1.0)
		camera.look_at(pile.global_position + Vector3.UP * 0.12)
		var hit: Dictionary = trial.aimed_heat_target(player, camera)
		check(not hit.is_empty() and hit.get("collider") == pile, "camera aims at platform pile %d" % i)
		var projectile := preload("res://scenes/projectile.tscn").instantiate()
		add_child(projectile)
		projectile.configure_heat_shot(camera.position, camera.position.direction_to(pile.global_position + Vector3.UP * 0.12), player)
		for frame in range(12):
			await get_tree().physics_frame
		check(not pile.visible and not pile.is_in_group("windward_deck_snow"), "real projectile melts pile %d" % i)
		check(is_equal_approx(trial._pending_pressure, 25.0 * (i + 1)), "pressure added once for pile %d" % i)
	trial._physics_process(2.0)
	check(trial.pressure >= trial.MIN_PRESSURE, "two hits allow boarding")
	check(trial._deck_snow[2].visible, "other piles stay visible")
	RunState.windward_stage = 4
	camera.position = ground.position + Vector3(0, 3, 1)
	camera.look_at(ground.position)
	check(not trial.aimed_heat_target(player, camera).is_empty(), "free flight still accepts ordinary snow")
	print("DECK_SNOW_TEST failures=", failures)
	get_tree().quit(1 if failures else 0)

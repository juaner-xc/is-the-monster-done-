extends SceneTree

# Regression test with the actual boss scene and the player's combat capsule.
class HeroBody extends CharacterBody3D:
	var hits := 0
	func take_damage(_amount: float) -> void:
		hits += 1

var failures := 0

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var hero := HeroBody.new()
	hero.collision_layer = 1
	hero.collision_mask = 3
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.56
	capsule.height = 1.76
	col.shape = capsule
	col.position.y = 0.88
	hero.add_child(col)
	world.add_child(hero)
	hero.position = Vector3(0, 0.14, -38)
	var boss = load("res://scenes/final_boss.tscn").instantiate()
	world.add_child(boss)
	boss.start_valve_defense(hero, Vector3(0, 0.1, -48))
	await physics_frame
	await physics_frame
	check(boss.get_collision_exceptions().is_empty(), "no player collision exception")
	check(boss._can_reach(hero.position - boss.position, 1.25), "opponent does not block attack planning")
	boss.move_time = 10.0
	var start: Vector3 = boss.position
	for i in 30:
		await physics_frame
		boss.tick_valve_defense(1.0/60.0)
	check(boss.position.distance_to(start) > 3.6, "faster chase speed")
	for i in 90:
		await physics_frame
		boss.tick_valve_defense(1.0/60.0)
	check(boss.position.distance_to(hero.position) >= 2.20, "chase stops outside hero")
	var blocked := hero.move_and_collide((boss.position - hero.position).normalized() * 6.0)
	check(blocked != null and blocked.get_collider() == boss, "hero cannot dodge through boss body")
	hero.position = Vector3(0, 0.14, -38)
	boss.position = Vector3(0, 0.1, -44)
	await physics_frame
	boss._wind_up_lunge(Vector3(0, 0.1, -38), 0)
	var min_gap := 100.0
	for i in 24:
		await physics_frame
		boss.tick_valve_defense(1.0/60.0)
		min_gap = minf(min_gap, boss.position.distance_to(hero.position))
	check(min_gap >= 2.17, "lunge never crosses hero body")
	check(hero.hits > 0, "solid collision does not suppress hit")
	boss.start_final_duel()
	check(boss._can_reach(hero.position - boss.position, 1.25), "core phase can still attack")
	boss.end_valve_defense()
	check(boss.collision_layer == 1, "story collision restored")
	print("BOSS MOVEMENT FAILURES: ", failures)
	quit(failures)

extends Node
var failures := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	if not ok:
		failures += 1

func run() -> void:
	for script in ["res://scripts/game.gd", "res://scripts/chapter2/volcano_cave.gd", "res://scripts/final_banquet_hall.gd"]:
		var loaded = load(script)
		check(loaded != null and loaded.can_instantiate(), script)
	for script in ["res://scripts/player.gd", "res://scripts/chapter2/cave_player.gd", "res://scripts/final_hall_player.gd"]:
		var host := Node3D.new()
		add_child(host)
		var hero = load(script).new()
		host.add_child(hero)
		hero.set_physics_process(false)
		var next := Vector3(4, 2, -3)
		var before_coins: int = RunState.coins
		var before_dishes: Dictionary = RunState.cooking_inventory.dishes.duplicate(true)
		var before_items: Variant = RunState.quest_items.duplicate(true)
		DeathRespawn.bind(host, hero, Vector3.ZERO, "entry")
		DeathRespawn.activate(hero, "checkpoint", next, false)
		DeathRespawn.activate(hero, "entry", Vector3.ZERO, false)
		DeathRespawn.activate(hero, "checkpoint", next, false)
		if hero.has_signal("died"):
			hero.died.connect(func(): DeathRespawn.fail(hero))
		hero.take_damage(10000)
		check(hero.health == 0 and DeathRespawn.active, script + " lethal hit")
		hero.take_damage(10000)
		await get_tree().create_timer(0.85).timeout
		check(get_tree().paused and DeathRespawn._card.visible, "death card")
		DeathRespawn.revive()
		await get_tree().create_timer(0.7).timeout
		check(not get_tree().paused and not DeathRespawn.active, "resume")
		check(hero.health == hero.max_health and hero.global_position.is_equal_approx(next), "full health and last checkpoint")
		check(RunState.coins == before_coins and RunState.cooking_inventory.dishes == before_dishes and RunState.quest_items == before_items, "inventory and progress preserved")
		hero.take_damage(100)
		check(hero.health == hero.max_health, "respawn protection")
		host.queue_free()
		await get_tree().process_frame
	await real_hall()
	get_tree().quit(failures)

func real_hall() -> void:
	Ch02State.set_flag("ch03.resume_after_battle", true)
	var hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	add_child(hall)
	await get_tree().process_frame
	hall._start_defense()
	hall.pressure_stage = 1
	hall._start_later_act(1)
	hall.player.set_physics_process(false)
	hall.player.take_damage(10000)
	await get_tree().create_timer(0.85).timeout
	check(DeathRespawn.active and DeathRespawn._card.visible, "real boss act 2 death")
	DeathRespawn.revive()
	await get_tree().create_timer(0.7).timeout
	check(hall.panel.visible and hall.panel_title.text == "再次赴宴", "boss retry prompt")
	check(hall.player.global_position.distance_to(Vector3(0, 0.1, 39)) < 0.5, "hall entrance")
	var buttons = hall.actions.get_children().filter(func(node): return node is Button)
	if not buttons.is_empty():
		buttons[0].pressed.emit()
	check(hall.pressure_stage == 0 and is_instance_valid(hall.act1) and not is_instance_valid(hall.later_acts), "boss restarts act 1")
	hall.queue_free()
	await get_tree().process_frame

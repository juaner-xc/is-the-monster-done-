extends Node
func _ready() -> void:
	var hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	add_child(hall)
	await get_tree().process_frame
	RunState.ice_castle_keys_returned = true
	RunState.match_girl_stage = 3
	RunState.snow_town_lights_stage = 4
	RunState.town_leave_light_gift = true
	RunState.snow_core_use = "hearth"
	for id in ["fire_ring","ice_shot","dish_caramel_oil","dish_lava_pudding","cream_guard"]:
		RunState.cooking_inventory.dishes[id] = 10
	hall._start_defense()
	assert(hall.copied_dishes.size() == 4)
	assert(is_instance_valid(hall.act1))
	hall.set_physics_process(false)
	hall.set_process(false)
	hall.player.set_physics_process(false)
	hall.player.invulnerable_time = 100.0
	var act = hall.act1
	act._begin("fire_ring")
	act.tick(1.3)
	assert(act.targets.size()==20)
	act.targets[0].receive_ice_hit(Vector3.ZERO)
	assert(act.targets[0].spent)
	assert(act.countered)
	await get_tree().process_frame
	act._finish()
	act._begin("ice_shot")
	assert(act.targets.size()==3)
	var fire = preload("res://scenes/fire_ring_effect.tscn").instantiate()
	add_child(fire)
	fire.heats_cooking_surfaces = true
	fire.configure(act.targets[0].global_position, 0.0, 4.25, 0.45)
	fire._physics_process(0.2)
	assert(act.targets[0].spent)
	fire.queue_free()
	await get_tree().process_frame
	act._finish()
	act._begin("dish_caramel_oil")
	hall.boss.defense_impact.emit(act.center)
	assert(act.countered)
	await get_tree().process_frame
	act._begin("dish_lava_pudding")
	act.targets[0].receive_ice_hit(Vector3.ZERO)
	assert(act.countered)
	await get_tree().process_frame
	hall.vent_ready=true
	hall._set_phase(hall.Phase.DEFENSE)
	assert(not is_instance_valid(hall.act1))
	print("ACT1_SMOKE_OK: inventory filter, four attacks, counters, cleanup")
	get_tree().quit()

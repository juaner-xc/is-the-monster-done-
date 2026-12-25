extends Node
func _ready() -> void:
	var hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	add_child(hall)
	await get_tree().process_frame
	RunState.ice_castle_keys_returned=true
	RunState.match_girl_stage=3
	RunState.snow_town_lights_stage=4
	RunState.town_leave_light_gift=true
	RunState.snow_core_use="hearth"
	for id in ["fire_ring","ice_shot",FoodData.SYRUP_TOOL]:
		RunState.cooking_inventory.dishes[id]=10
	hall._start_defense()
	assert(is_instance_valid(hall.act1))
	hall.pressure_stage=1
	hall._start_later_act(1)
	assert(not is_instance_valid(hall.act1))
	assert(is_instance_valid(hall.later_acts))
	hall.set_process(false)
	hall.set_physics_process(false)
	hall.player.set_physics_process(false)
	var act=hall.later_acts
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert(act.original_floor.disabled)
	var query:=PhysicsRayQueryParameters3D.create(Vector3(0,2,-47),Vector3(0,-2,-47),1,[hall.player.get_rid(),hall.boss.get_rid()])
	assert(act.get_world_3d().direct_space_state.intersect_ray(query).is_empty())
	hall.player.global_position=Vector3(0,0.15,-44.8)
	assert(act.try_bridge())
	assert(is_instance_valid(act.bridge))
	act.bridge.receive_ice_hit(Vector3.ZERO)
	assert(act.bridge.frozen)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert(not act.get_world_3d().direct_space_state.intersect_ray(query).is_empty())
	act.nodes[0].receive_ice_hit(Vector3.ZERO)
	var fire=preload("res://scenes/fire_ring_effect.tscn").instantiate()
	add_child(fire)
	fire.heats_cooking_surfaces=true
	fire.configure(act.nodes[1].global_position,0.0,4.25,0.45)
	fire._physics_process(0.2)
	fire.queue_free()
	assert(act.nodes[1].spent)
	hall.player.pan_heat.value=75.0
	hall.player.global_position=act.nodes[2].global_position+Vector3(0,0,2)
	act.nodes[2].receive_pan_swing(hall.player,Vector3.FORWARD)
	assert(act._resolved()==3)
	act.ignite_vent()
	assert(act.vent_energy>0)
	act.bridged=true
	hall.player.global_position=Vector3(0,0.2,-52)
	act.tick(0.02)
	assert(act.completed and hall.battle_served==2)
	assert(hall.points.anchor_east.visible)
	hall.pressure_stage=2
	hall.boss.health=100.0
	hall._start_later_act(2)
	assert(is_instance_valid(hall.later_acts))
	act=hall.later_acts
	hall.player.set_physics_process(false)
	for i in range(5):
		hall.player.global_position=act.motes[i].global_position
		act.tick(0.02)
	assert(act.charge==5)
	act.on_boss_hit(10000.0)
	assert(hall.boss.health==30)
	hall.player.global_position=hall.boss.global_position+Vector3(0,0,2)
	hall.player.pan_heat.value=75.0
	act.receive_pan_swing(hall.player,Vector3.FORWARD)
	assert(act.ultimate_time>=0)
	act.tick(0.7)
	act.tick(0.8)
	act.tick(1.1)
	assert(act.completed and hall.vent_ready and hall.boss.health==0)
	assert(hall.points.anchor_north.visible)
	hall._stop_later_acts()
	await get_tree().process_frame
	assert(not hall.council_arena.get_node("ArenaCollision/FinalActFloor").disabled)
	print("ACT23_FULL_PROJECT_SMOKE_OK")
	get_tree().quit()

extends SceneTree
func _initialize():
	run.call_deferred()
func capture(name_: String):
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://backups/ch03_magic_20261218/"+name_+".png")
func run():
	var hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene=hall
	await process_frame
	await process_frame
	hall._finish_cinematic()
	hall._start_defense()
	await create_timer(0.4).timeout
	hall.set_physics_process(false)
	var b = hall.boss
	var a = hall.act1
	b._wind_up_plate((hall.player.global_position-b.global_position).normalized()*8.0)
	await create_timer(0.25).timeout
	await capture("casting")
	b._launch_plate()
	await create_timer(0.2).timeout
	await capture("projectile")
	b._wind_up_lunge(hall.player.global_position,0.8)
	await create_timer(0.3).timeout
	await capture("lunge")
	b._finish_lunge(hall.player.global_position)
	await create_timer(0.25).timeout
	for id in ["fire_ring","ice_shot","dish_caramel_oil","dish_lava_pudding"]:
		a._clear_attack()
		a._begin(id)
		await create_timer(0.25).timeout
		await capture(id)
		if id == "ice_shot":
			a.age=1.3
			a.tick(0.1)
			await create_timer(0.25).timeout
			await capture("ice_impact")
		print("PASS magic cast ",id)
	a._clear_attack()
	await create_timer(2.0).timeout
	print("PASS magic lifecycle")
	hall._on_boss_hit(300)
	hall._use_defense_valve("anchor_west")
	hall._finish_cinematic()
	await create_timer(0.7).timeout
	var acts=hall.later_acts
	acts.pulse_time=0
	acts._tick_pulse(0.016)
	await create_timer(0.35).timeout
	await capture("act2_magic")
	hall.battle_served=2
	hall._use_defense_valve("anchor_east")
	hall._finish_cinematic()
	await create_timer(1.0).timeout
	await capture("act3_rift")
	print("PASS phase two and three render")
	quit()

extends SceneTree
func _initialize():
	run.call_deferred()
func capture(path: String):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
func run():
	var hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene=hall
	await process_frame
	await process_frame
	hall._finish_cinematic()
	await create_timer(1.2).timeout
	await capture("res://backups/ch03_objective_hud_20261218/arrival.png")
	hall._start_defense()
	await create_timer(1.1).timeout
	await capture("res://backups/ch03_objective_hud_20261218/defense.png")
	quit()

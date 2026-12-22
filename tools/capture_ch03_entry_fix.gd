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
	await create_timer(2.2).timeout
	await capture("res://backups/ch03_entry_fix_20261218/entry.png")
	hall._finish_cinematic()
	await create_timer(1.5).timeout
	await capture("res://backups/ch03_entry_fix_20261218/host.png")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F
	ev.keycode = KEY_F
	ev.pressed = true
	root.push_input(ev)
	await create_timer(0.5).timeout
	await capture("res://backups/ch03_entry_fix_20261218/conversation.png")
	quit()

extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var world := (load("res://scenes/snow_map.tscn") as PackedScene).instantiate()
	root.add_child(world)
	root.size = Vector2i(1280, 720)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.position = Vector3(48, 5.6, 18)
	camera.look_at(Vector3(80, 0.5, 24))
	camera.current = true
	camera.fov = 66
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tools/spring_path_preview.png")
	print("SPRING_PATH_PREVIEW_DONE")
	quit()

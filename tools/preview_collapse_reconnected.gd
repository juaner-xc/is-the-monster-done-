extends SceneTree
const Film = preload("res://scripts/icefield_collapse_cutscene.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	root.size = Vector2i(1280,720)
	var film := Film.new()
	root.add_child(film)
	for i in 5:
		await process_frame
	film._demo.sequence.timeline.advance(11.0)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tools/collapse_reconnected_preview.png")
	print("COLLAPSE_RENDER_DONE")
	film._finish()
	quit()

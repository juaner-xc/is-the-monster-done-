extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var packed := load("res://scenes/final_banquet_hall.tscn") as PackedScene
	if packed == null:
		quit(1)
		return
	var hall := packed.instantiate()
	root.add_child(hall)
	current_scene = hall
	await process_frame
	print("CH03_SMOKE: hall loaded ", hall.boss != null)
	var fx = load("res://scripts/final_boss_magic_fx.gd")
	var probe := Node3D.new()
	hall.add_child(probe)
	probe.global_position = hall.player.global_position
	fx.sigil(probe,2.0,Color.ORANGE,Vector3.UP*0.1)
	fx.fracture(probe,Vector3.UP*0.15,Vector2(5,1),Color.PURPLE)
	var sphere := MeshInstance3D.new()
	sphere.mesh = SphereMesh.new()
	probe.add_child(sphere)
	fx.spectral(sphere,Color.PURPLE)
	fx.awakening(probe,hall.player)
	await create_timer(0.35).timeout
	print("CH03_SMOKE: effect nodes created ",probe.get_child_count())
	var first = load("res://scripts/final_act1_cuisine.gd").new()
	hall.add_child(first)
	var copied: Array[String] = ["fire_ring","ice_shot"]
	first.setup(hall, copied)
	first._begin("fire_ring")
	await process_frame
	print("CH03_SMOKE: stage1 targets ",first.targets.size())
	first.stop()
	first.queue_free()
	await process_frame
	var acts = load("res://scripts/final_banquet_acts23.gd")
	var a = acts.new()
	hall.add_child(a)
	a.setup(hall,1)
	await process_frame
	print("CH03_SMOKE: stage2 children ",a.get_child_count())
	a.stop()
	a.queue_free()
	await process_frame
	var b = acts.new()
	hall.add_child(b)
	b.setup(hall,2)
	await process_frame
	print("CH03_SMOKE: stage3 core ",b.orb_material != null)
	if DisplayServer.get_name() != "headless":
		var cam := Camera3D.new()
		hall.add_child(cam)
		cam.global_position = b.orb.global_position + Vector3(5,2,8)
		cam.look_at(b.orb.global_position)
		cam.current = true
		await create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://backups/ch03_visual_preview.png")
	b.stop()
	b.queue_free()
	await process_frame
	print("CH03_SMOKE: completed")
	quit()
extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	var detail: Node3D
	for i in 600:
		await physics_frame
		await process_frame
		detail = game.get_node_or_null("TreeRingLayout/WinterForestUpgrade/MegaKitWinterGroundDetail")
		if detail != null and game.get_node("TreeRingLayout").landscape_ready:
			break
	if detail == null:
		print("MEGAKIT_FAIL no detail node")
		quit(1)
		return
	var counts := {}
	var valid := true
	for item in detail.placed:
		var p: Vector3 = item.position
		counts[item.kind] = counts.get(item.kind, 0) + 1
		valid = valid and not detail._forest._layout._blocked(p)
		valid = valid and detail._forest._mixed_site_clear(Vector2(p.x, p.z), detail._routes)
		valid = valid and absf(p.y) < 0.51
	var instances := 0
	for node in detail.get_children():
		if node is MultiMeshInstance3D:
			instances += node.multimesh.instance_count
			valid = valid and node.material_override is ShaderMaterial
	print("MEGAKIT_RESULT count=", detail.placed.size(), " batches=", counts, " visible_instances=", instances, " valid=", valid)
	quit(0 if valid and instances == detail.placed.size() and counts.size() == 7 and instances >= 55 else 2)

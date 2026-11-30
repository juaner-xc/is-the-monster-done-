extends SceneTree

func _init() -> void:
	call_deferred("_verify")

func _combined_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var has_box := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mesh_instance := node as MeshInstance3D
			if mesh_instance.mesh != null:
				var box := mesh_instance.global_transform * mesh_instance.mesh.get_aabb()
				if has_box:
					result = result.merge(box)
				else:
					result = box
					has_box = true
		for child in node.get_children():
			stack.append(child)
	return result

func _verify() -> void:
	var snow_world := (preload("res://scenes/snow_map.tscn") as PackedScene).instantiate()
	get_root().add_child(snow_world)
	var balloon := (preload("res://assets/models/hot_air_balloon.glb") as PackedScene).instantiate() as Node3D
	balloon.name = "LakeHotAirBalloon"
	snow_world.add_child(balloon)
	var box: AABB = _combined_aabb(balloon)
	var factor := 6.5 / box.size.y
	balloon.scale = Vector3.ONE * factor
	balloon.global_position = Vector3(150.0, -box.position.y * factor, -8.0)
	balloon.rotation.y = -0.55
	print("BALLOON_VERIFY node=", balloon != null)
	print("BALLOON_VERIFY pos=", balloon.global_position, " scale=", balloon.scale)
	print("BALLOON_VERIFY aabb_pos=", box.position, " aabb_size=", box.size)
	var streamer := snow_world.get_node_or_null("TreeStreamer")
	if streamer != null:
		var zones: Array = streamer.get("no_spawn_zones")
		zones.append(Vector3(150.0, -8.0, 10.0))
		streamer.set("no_spawn_zones", zones)
		print("BALLOON_VERIFY zones=", streamer.get("no_spawn_zones"))
	quit()

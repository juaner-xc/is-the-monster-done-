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
	var snow_world := (load("res://scenes/snow_map.tscn") as PackedScene).instantiate()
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
	var forest_clear := true
	for tree in snow_world.get_node("Trees").get_children():
		var offset: Vector3 = tree.global_position - balloon.global_position
		forest_clear = forest_clear and Vector2(offset.x, offset.z).length() >= 10.0
	print("BALLOON_VERIFY forest_clear=", forest_clear)
	quit(0 if forest_clear else 1)

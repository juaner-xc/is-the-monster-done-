extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 12:
		await physics_frame
		await process_frame
	var changed := 0
	var valid := true
	var center := Vector3(110,0,-137)
	for tree in get_nodes_in_group("ch01_winter_strike_tree"):
		if tree.global_position.distance_to(center) < 45.0:
			var v = tree.get_node_or_null("WinterFirVisual")
			if v:
				if v.mesh.resource_path.contains("quaternius_snow_pines"):
					changed += 1
					valid = valid and tree.get_node_or_null("TrunkCollider") != null and tree.get_node("TrunkCollider").get_child_count() == 1 and tree.is_in_group("ch01_winter_strike_tree")
				print("CASTLE_TREE ",tree.name," pos=",tree.global_position," size=", (v.global_transform * v.mesh.get_aabb()).size," mesh=",v.mesh.resource_path)
	for mi in game.find_children("*","MeshInstance3D",true,false):
		if mi.is_visible_in_tree() and mi.global_position.distance_to(center)<40 and mi.mesh:
			var n := String(mi.name).to_lower()
			if "tree" in n or "fir" in n or "pine" in n or "christmas" in n:
				print("CASTLE_MESH ",mi.get_path()," pos=",mi.global_position," mesh=",mi.mesh.resource_path)
	var quest = game.get_node_or_null("SnowWorld/KendeqiChristmasTree/HolidayPresents")
	valid = valid and changed == 2 and quest != null
	print("CASTLE_SWAP_OK=",valid," changed=",changed," quest_preserved=",quest != null)
	quit(0 if valid else 3)

extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	for i in 12:
		await physics_frame
		await process_frame
	var layout=game.get_node("TreeRingLayout")
	var upgrade=layout.get_node_or_null("WinterForestUpgrade")
	if upgrade == null:
		print("FAIL no upgrade")
		quit(1)
		return
	print("RESULT replaced=",upgrade.replaced_count," added=",upgrade.added_count," tevy=",upgrade.tevy_count," grove=",upgrade.grove_count)
	var white=0
	var collide=0
	var heights: Array[float] = []
	for t in game.get_children():
		if t is Node3D and (t.get_node_or_null("RimeBranches") or t.get_node_or_null("SilverBranches") or t.get_node_or_null("PlumBranches")):
			white+=1
			if t.get_node_or_null("WinterFirVisual") != null:
				print("FAIL white replaced ",t.name)
				quit(2)
				return
	for t in get_nodes_in_group("ch01_winter_strike_tree"):
		if t.get_node_or_null("TrunkCollider") != null:
			collide+=1
		var mi = t.get_node("WinterFirVisual")
		var bounds: AABB = mi.global_transform * mi.get_aabb()
		heights.append(bounds.size.y)
		if not mi.mesh.get_aabb().has_volume():
			print("FAIL invalid model")
			quit(3)
			return
	if game.get_node_or_null("DayNight") == null:
		game._setup_day_night()
	var day=game.get_node("DayNight")
	day.register_winter_trees()
	var registered=0
	for t in get_nodes_in_group("ch01_winter_strike_tree"):
		if day._tree_tops.has(t):
			registered+=1
	print("RESULT white=",white," collisions=",collide," registered=",registered)
	heights.sort()
	print("HEIGHTS min=",heights.front()," median=",heights[heights.size()/2]," max=",heights.back())
	quit(0 if upgrade.replaced_count>0 and upgrade.added_count>0 and registered>0 else 4)
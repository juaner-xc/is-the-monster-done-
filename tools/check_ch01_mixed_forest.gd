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
	var forest = game.get_node("TreeRingLayout/WinterForestUpgrade")
	var routes: Dictionary = game.snow_town.get_script().get_script_constant_map()
	var lake = game.get_node("SnowWorld/WaterZone")
	var points: Array[Vector2] = []
	var quadrants := [0,0,0,0]
	var outer_count := 0
	var models := {}
	var valid := true
	if game.get_node_or_null("DayNight") == null:
		game._setup_day_night()
	var day = game.get_node("DayNight")
	day.register_winter_trees()
	for tree in forest.get_children():
		if not String(tree.name).begins_with("MapMixedPine_"):
			continue
		var p: Vector3 = tree.global_position
		var point := Vector2(p.x,p.z)
		var visual = tree.get_node("WinterFirVisual")
		var path: String = visual.mesh.resource_path
		models[path] = models.get(path,0) + 1
		quadrants[(0 if p.x < 0 else 1) + (0 if p.z < 0 else 2)] += 1
		if point.length() > 250:
			outer_count += 1
		valid = valid and forest._mixed_site_clear(point,routes)
		valid = valid and not forest._layout._blocked(p) and lake.shore_offset(p) >= 3.0
		valid = valid and absf(p.y) <= 0.5 and point.length() <= 370.0
		valid = valid and tree.get_node_or_null("TrunkCollider") != null and day._tree_tops.has(tree)
		if path.contains("tevy_snowy_pine"):
			valid = valid and visual.get_node_or_null("TevyMidLOD") != null and visual.get_node_or_null("TevyFarLOD") != null
		for previous in points:
			if previous.distance_to(point) < 8.49:
				valid = false
		points.append(point)
	var wheel_blockers := 0
	var roots: Array[Node] = []
	roots.append_array(game.get_children())
	roots.append_array(forest.get_children())
	roots.append_array(game.get_node("SnowWorld/Trees").get_children())
	for tree in roots:
		if not tree is Node3D:
			continue
		if tree.get_node_or_null("TrunkCollider") == null and tree.get_node_or_null("WinterFirVisual") == null and tree.get_parent().name != "Trees":
			continue
		var point := Vector2(tree.global_position.x,tree.global_position.z)
		if not forest._wheel_view_blocked(point):
			continue
		for mesh in tree.find_children("*","MeshInstance3D",true,false):
			if mesh.is_visible_in_tree():
				wheel_blockers += 1
				print("WHEEL_VIEW_BLOCKER ",tree.name," ",point)
				break
	print("WHEEL_CHECK moved=",forest.wheel_relocated_count," remaining=",wheel_blockers)
	valid = valid and wheel_blockers == 0 and forest.wheel_relocated_count > 0
	var batcher = get_first_node_in_group("snow_forest_batcher")
	valid = valid and models.size() == 6 and points.size() == forest.mixed_count
	valid = valid and outer_count > 30 and quadrants.min() > 20
	valid = valid and batcher != null and batcher.candidate_count >= points.size()
	print("MIXED_FOREST_OK=",valid," new=",points.size()," quadrants=",quadrants," outer=",outer_count," batch_candidates=",batcher.candidate_count)
	print("MIXED_MODELS=",models)
	quit(0 if valid else 2)

extends SceneTree



var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func _run() -> void:
	create_timer(65.0).timeout.connect(func(): quit(1))
	var Session = load("res://scripts/cooking_session.gd")
	var Rules = load("res://scripts/chapter2/dish_combat.gd")
	var rs = root.get_node("RunState")
	var state = root.get_node("Ch02State")
	rs.progress_path = "res://tools/.manuscript_test_%s.cfg" % Time.get_ticks_usec()
	rs.begin_new_adventure("manuscript-test")
	rs.select_chapter("second")
	state.set_flag("ch02.diary_read", true)
	state.set_flag("ch02.recipe_found", true)
	check(not state.recipe_unlocked("kebab") and not state.recipe_unlocked("curry_rice"), "old story cannot unlock new recipes")
	rs.cooking_inventory.add_ingredient("mutton", 2)
	rs.cooking_inventory.add_ingredient("curry", 3)
	rs.cooking_inventory.add_ingredient("rice", 2)
	check(Session.match_pair("mutton", "curry", 2).is_empty(), "locked recipe absent")
	check(not Session.settle(["kebab","dish_kebab","mutton","curry"]).ok and rs.cooking_inventory.ingredient_count("curry") == 3, "locked recipe preserves ingredients")
	var cave := Node3D.new()
	root.add_child(cave)
	current_scene = cave
	var tent = load("res://scripts/chapter2/ch02_tent.gd").new()
	cave.add_child(tent)
	tent.setup(cave, cave, Vector3.ZERO)
	var hero := Node3D.new()
	cave.add_child(hero)
	state.set_flag("ch02.tent_seen", true)
	tent._sync_visuals()
	var spot = tent.get_node_or_null("TentManuscriptSpot")
	check(is_instance_valid(spot) and is_instance_valid(tent.get_node_or_null("OldManuscript")), "physical manuscript and interaction")
	spot.interact(hero)
	var ui = tent._manuscript_ui
	check(is_instance_valid(ui) and ui.is_open() and paused, "opens manuscript UI")
	for i in 180:
		if not ui.is_sequence_playing(): break
		await process_frame
		await create_timer(0.02).timeout
	check(ui.current_page() == 0 and not ui.is_sequence_playing(), "first page stays readable")
	ui.turn_to(1)
	for i in 120:
		if state.manuscript_found(): break
		await create_timer(0.02).timeout
	check(state.manuscript_found() and state.recipe_unlocked("kebab") and state.recipe_unlocked("curry_rice"), "second page unlocks both recipes")
	ui.close()
	await process_frame
	check(not paused, "close restores game")
	spot.interact(hero)
	ui = tent._manuscript_ui
	check(ui.current_page() == 0 and not ui.is_sequence_playing(), "reopen without unlock animation")
	ui.close()
	await process_frame
	var stove = load("res://scripts/chapter2/cooking_station.gd").new()
	stove.name = "KitchenCookingStation"
	stove.station_name = "备用小灶"
	stove.use_recipe_book = true
	stove.build_prop = false
	stove.show_steam = false
	stove.show_ring = false
	stove.show_label = false
	cave.add_child(stove)
	check(is_instance_valid(stove), "existing backup stove")
	stove._open_recipe_book(hero)
	var book = stove._book_ui
	var rows = book._unlocked_chapter_entries()
	check(rows.any(func(row): return row[0] == "kebab") and rows.any(func(row): return row[0] == "curry_rice"), "both available in stove list")
	book._select("mutton")
	book._select("curry")
	book._confirm_cook()
	book._select("rice")
	book._select("curry")
	book._confirm_cook()
	check(rs.cooking_inventory.dish_count("dish_kebab") > 0 and rs.cooking_inventory.dish_count("dish_curry_rice") > 0, "both real stove dishes added to bag")
	book.close()
	rs.load_progress()
	state.load_progress()
	check(state.manuscript_found() and state.recipe_unlocked("kebab") and state.recipe_unlocked("curry_rice") and rs.cooking_inventory.dish_count("dish_kebab") > 0 and rs.cooking_inventory.dish_count("dish_curry_rice") > 0, "save reload preserves recipes and food")
	check(Rules.spec("dish_kebab").shape == "ring" and Rules.spec("dish_curry_rice").targeted, "combat specifications preserved")
	var path: String = ProjectSettings.globalize_path(rs.progress_path)
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix): DirAccess.remove_absolute(path + suffix)
	quit(0 if failures == 0 else 1)
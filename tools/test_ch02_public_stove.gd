extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var run = root.get_node("RunState")
	var flags = root.get_node("Ch02State")
	run.progress_path = "res://tools/.stove_test_%s.cfg" % Time.get_ticks_usec()
	run.begin_new_adventure("灶台测试")
	run.select_chapter("second")
	run.cooking_journal.append("ice_shot")
	flags.set_flag("met_taotao", true)
	flags.set_flag("ch02.crash", true)
	run.second_checkpoint = {"name": "火山工坊入口", "position": Vector3(-39, 0.7, 30)}
	var success := change_scene_to_file("res://scenes/chapter2/volcano_cave.tscn") == OK
	if not success:
		quit(1)
		return
	await scene_changed
	for i in range(8):
		await physics_frame
	var cave = current_scene
	var hub = cave.get("workshop_hub")
	var hero = cave.get("player")
	var stove = hub.get_node_or_null("HubCookingStation")
	var kitchen = hub.get_node_or_null("OpenPublicKitchen")
	success = stove != null and kitchen != null and hub.get_node_or_null("Prop_house_stair") == null and stove.use_recipe_book
	print("NEW_STOVE_LAYOUT: ", success)
	if stove != null and hero != null:
		var corn = hub.get_node_or_null("Ingredient_corn")
		var egg = hub.get_node_or_null("Ingredient_egg")
		if corn != null: corn.interact(hero)
		if egg != null: egg.interact(hero)
		hero.global_position = stove.global_position + Vector3(0, -0.6, 1.85)
		hero.movement_locked = false
		hero.pan_heat.value = 0.0
		hero._update_focus()
		var focus_ok: bool = hero.get("_focus") == stove
		print("STOVE_F_FOCUS: ", focus_ok)
		success = success and focus_ok
		hero._try_interact()
		var ui = stove.get("_book_ui")
		var opened: bool = is_instance_valid(ui) and ui.is_open() and paused
		print("RECIPE_BOOK_OPENED: ", opened)
		success = success and opened
		if opened:
			var prior_recipe: bool = ui._recipes().any(func(row): return row[0] == "ice_shot") and run.cooking_journal.has("ice_shot")
			var late_locked: bool = not ui._recipes().any(func(row): return row[0] == "kebab")
			flags.set_flag("ch02.diary_read", true)
			var late_unlocked: bool = ui._recipes().any(func(row): return row[0] == "kebab")
			print("CARRIED_RECIPE_AND_STORY_UNLOCK: ", prior_recipe and late_locked and research_still_locked and late_unlocked)
			success = success and prior_recipe and late_locked and research_still_locked and late_unlocked
			ui._select("corn")
			ui._select("egg")
			ui._confirm_cook()
			var cooked: bool = run.cooking_inventory.dish_count("dish_corn_tortilla") == 1 and run.cooking_journal.has("corn_tortilla") and run.cooking_inventory.ingredient_count("corn") == 0 and run.cooking_inventory.ingredient_count("egg") == 0
			print("VOLCANO_RECIPE_UNLOCK_AND_CRAFT: ", cooked)
			success = success and cooked
			ui.close()
			await process_frame
			stove.interact(hero)
			var reopened: bool = is_instance_valid(stove.get("_book_ui")) and stove.get("_book_ui").is_open()
			print("REOPEN_STOVE: ", reopened)
			success = success and reopened
			if reopened: stove.get("_book_ui").close()
			print("STOVE_UI_UNPAUSES: ", not paused)
			success = success and not paused
			run.load_progress()
			flags.load_progress()
			var saved: bool = run.cooking_journal.has("corn_tortilla") and run.cooking_inventory.dish_count("dish_corn_tortilla") == 1
			print("RECIPE_SAVE_RELOAD: ", saved)
			success = success and saved
	var path: String = ProjectSettings.globalize_path(run.progress_path)
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix): DirAccess.remove_absolute(path + suffix)
	quit(0 if success else 1)

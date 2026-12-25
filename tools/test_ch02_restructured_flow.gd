extends SceneTree

var failures := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func finish(ui: Node) -> void:
	var i := 0
	while is_instance_valid(ui) and ui.is_playing() and i < 100:
		ui._next_line()
		i += 1
func finish_hub(hub: Node) -> void:
	finish(hub.dialogue)
	if is_instance_valid(hub.magic_call):
		finish(hub.magic_call)

func run() -> void:
	create_timer(70.0).timeout.connect(func(): quit(1))
	var rs = root.get_node("RunState")
	var state = root.get_node("Ch02State")
	rs.progress_path = "res://tools/.magic_flow_test_%s.cfg" % Time.get_ticks_usec()
	rs.begin_new_adventure("chapter2-flow-test")
	rs.select_chapter("second")
	var cave = load("res://scenes/chapter2/volcano_cave.tscn").instantiate()
	root.add_child(cave)
	current_scene = cave
	for i in 5: await physics_frame
	# Use the live chapter actors and their actual action methods rather than writing story flags.
	# Skip physical locomotion and film duration only; all story actions below are real.
	cave._meeting_after_cart = false
	if cave.riding: cave._dismount_from_cart()
	cave._entry_handoff_active = false
	var hub = cave.workshop_hub
	var player = cave.player
	player.set_physics_process(false)
	hub._on_npc_talk(hub._taotao)
	finish_hub(hub)
	check(state.has("met_taotao") and state.has("ch02.wrench_taken") and state.has("magic_communicator_unlocked") and rs.quest_items.get("ch02_magic_communicator",0)==1,"first farewell grants communicator")
	hub.open_communicator()
	check(hub.magic_call.is_playing() and paused,"chapter two communicator opens")
	finish_hub(hub)
	check(state.magic_call_status("ch02_call_transport")=="completed" and not paused,"transport call completed")
	var blocks = hub._blocks
	for enemy in blocks._enemies:
		enemy.take_damage(10000.0)
	for valve in blocks._valves:
		player.global_position = valve.global_position + Vector3(1.0, 0.0, 0.0)
		blocks._tick_station_steam(fposmod(2.5 - blocks._steam_phase, 4.8))
		valve.interact(player)
	check(state.get_flag("ch02.line_kills")==5 and state.get_flag("ch02.valves_closed")==3 and state.has("ch02.area_transport"),"five enemies three valves restoration")
	blocks._enable_station_cart()
	if not is_instance_valid(blocks._station_cart_point):
		quit(1)
		return
	blocks._station_cart_point.interact(player)
	finish_hub(hub)
	check(state.has("ch02.station_cart_checked") and rs.has_item("ch02_wc073_manifest"),"real transport record")
	var warehouse = cave.terrace_c
	warehouse.get_node("StoryFreightRack").interact(player)
	finish_hub(hub)
	warehouse.get_node("StorySignatureFile").interact(player)
	finish_hub(hub)
	warehouse.get_node("Ingredient_bread").interact(player)
	check(state.has("ch02.warehouse_manifest_read") and state.has("ch02.warehouse_signature_read") and state.has("ch02.ing_warehouse_bread"),"warehouse actual documents and pickup")
	var kitchen = cave.terrace_b
	kitchen._story_record.interact(player)
	finish_hub(hub)
	check(state.has("ch02.kitchen_record_read"),"real kitchen briefing")
	kitchen._cooking_station.interact(player)
	var book = kitchen._cooking_station._book_ui
	if not is_instance_valid(book):
		check(false,"recipe book opens")
		quit(1)
		return
	book._select("corn")
	book._select("egg")
	book._confirm_cook()
	check(state.has("ch02.story_cooked") and rs.cooking_inventory.dish_count("dish_corn_tortilla")>0,"actual stove cooking produces dish and advances")
	book.close()
	await process_frame
	finish_hub(hub)
	if cave.magic_hud.is_choice_open():
		cave.magic_hud.chooser.upgrade_overlay.hide()
		cave.magic_hud._choose("corn")
	var tent = cave.tent_marker
	tent._on_door()
	finish(tent._dialogue)
	tent._on_diary()
	finish(tent._dialogue)
	check(state.has("ch02.diary_read") and rs.has_item("ch02_golden_recipe_page"),"manuscript actual pickup")
	tent._on_cook()
	var ingredients = tent.get_node_or_null("SoupIngredientChoice")
	if not is_instance_valid(ingredients):
		check(false,"soup ingredient choice opened")
		quit(1)
		return
	ingredients.close()
	ingredients.chosen.emit("corn_egg")
	finish(tent._dialogue)
	finish(tent._dialogue)
	check(state.soup_phase==2,"soup backdraft")
	tent._valve.interact(player)
	finish(tent._dialogue)
	tent._on_cook()
	finish(tent._dialogue)
	check(state.has("ch02.soup_done") and rs.cooking_inventory.dish_count("dish_tent_soup")>0,"soup success and grant")
	blocks._on_console_used()
	finish_hub(hub)
	check(state.has("ch02.console"),"controller opens arena")
	var boss = blocks._boss
	boss._start_overload()
	boss._valves[0].interact(player)
	boss._valves[1].interact(player)
	check(boss._valves_used==2,"both real boss valves can close within one window")
	boss.take_damage(10000.0)
	finish_hub(hub)
	check(state.has("ch02.boss_down"),"boss defeated signal")
	var resident = hub.get_node("Npc_resident_pipe")
	hub._on_npc_talk(resident)
	finish_hub(hub)
	check(state.has("ch02.recovery_checked"),"living district recovery dialogue")
	hub._on_npc_talk(hub._taotao)
	finish_hub(hub)
	check(state.has("ch02.farewell_done") and state.has("magic_communicator_unlocked") and rs.has_item("ch02_repair_lamp") and rs.has_item("ch02_taotao_farewell_box"),"farewell actual single grants")
	# Simulate resolving the pending real three-choice rewards before interacting with the lift.
	while rs.magic_progress.pending > 0:
		cave.magic_hud.chooser.upgrade_overlay.hide()
		cave.magic_hud._choose("rice")
	blocks._elevator._ride()
	await create_timer(3.6).timeout
	check(state.has("ch02.elevator_used"),"real lift animation finished")
	blocks._rift.interact(player)
	finish(blocks._rift._dialogue)
	check(state.has("ch02.rift_checked"),"rift inspected")
	blocks._rift.interact(player)
	finish(blocks._rift._dialogue)
	for i in 100:
		if current_scene != cave: break
		await create_timer(0.1).timeout
	check(state.has("ch02.rift_crossed") and rs.chapter_id=="third","real chapter transition")
	print("CH02_FLOW_FAILURES=",failures)
	quit(1 if failures else 0)

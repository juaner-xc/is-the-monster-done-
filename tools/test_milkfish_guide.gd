extends SceneTree

class Water extends Node3D:
	var center := Vector3.ZERO
	var surface_y := 0.0
	func shore_radius(_angle: float) -> float:
		return 10.0

class Hero extends Node3D:
	var health := 100.0

class Hud extends CanvasLayer:
	func show_notice(_message: String, _title := "") -> void:
		pass

class Host extends Node3D:
	var player := Hero.new()
	var hud := Hud.new()
	var startup_initializing := false
	var shelter_dialogue_active := false
	func can_use_snow_side_activity() -> bool:
		return not get_tree().paused
	func is_holiday_interaction_available() -> bool:
		return can_use_snow_side_activity()

class House extends Node3D:
	var opening = null

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var state = root.get_node("RunState")
	var failures := 0
	state.chapter_id = "snow"
	state.quest_items.clear()
	state.coins = 0
	state.magic_recipe_received = false
	state.windward_stage = 0
	if not state.award_coins(3) or state.quest_items.get("_milkfish_coin_pending", 0) != 3:
		failures += 1
		push_error("first coin did not enqueue")
	state.award_coins(5)
	if state.quest_items.get("_milkfish_coin_pending", 0) != 3:
		failures += 1
		push_error("second coin overwrote first")
	state.quest_items.erase("_milkfish_coin_pending")
	state.give_item("_milkfish_first_coin_seen")
	state.award_coins(10)
	if state.has_item("_milkfish_coin_pending"):
		failures += 1
		push_error("first coin retriggered")
	for path in ["res://scripts/lucky_milkfish.gd", "res://scripts/kendeqi_holiday_props.gd", "res://scripts/game.gd", "res://scripts/milkfish_hint.gd"]:
		var script = load(path)
		if script == null or not script.can_instantiate():
			failures += 1
			push_error("script cannot instantiate: " + path)
		else:
			print("PASS: ", path)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var hint = load("res://scripts/milkfish_hint.gd").new()
	layer.add_child(hint)
	hint.show_hint("Test", "Test content", 3)
	await process_frame
	await process_frame
	if not hint.visible or hint._fish._ends.size() != 40 or hint._fish._atlas.atlas == null or not hint._coin_art.visible:
		failures += 1
		push_error("hint not displaying a transparent portrait")
	hint._dismiss()
	await process_frame
	var host := Host.new()
	root.add_child(host)
	host.add_child(host.player)
	host.add_child(host.hud)
	var map := Node3D.new()
	map.name = "SnowWorld"
	host.add_child(map)
	var house := House.new()
	house.name = "House"
	map.add_child(house)
	house.position = Vector3(20, 0, 20)
	var water := Water.new()
	map.add_child(water)
	var goddess = load("res://scripts/lucky_milkfish.gd").new()
	map.add_child(goddess)
	goddess.setup(host, water)
	state.snow_opening_seen = true
	state.quest_items.erase("_luck_milkfish_met")
	host.player.global_position = goddess.global_position + Vector3(1, 0, 0)
	goddess._process(0.16)
	if not is_instance_valid(goddess._dialogue) or not paused:
		failures += 1
		push_error("lake encounter did not start")
	else:
		goddess._step = goddess._lines.size()
		goddess._advance()
		if not state.has_item("_luck_milkfish_met") or not state.has_item("lucky_scale") or paused:
			failures += 1
			push_error("lake encounter did not award and restore controls")
		var coins: int = state.coins
		if state.claim_lucky_milkfish() or state.coins != coins:
			failures += 1
			push_error("milkfish reward duplicated")
	host.player.global_position = goddess.global_position + Vector3(25, 0, 0)
	goddess._process(0.16)
	if state.has_item("_milkfish_cooking_seen"):
		failures += 1
		push_error("cooking hint before recipe unlock")
	state.magic_recipe_received = true
	paused = true
	goddess._process(0.16)
	if state.has_item("_milkfish_cooking_seen"):
		failures += 1
		push_error("cooking hint interrupted recipe cinematic")
	paused = false
	goddess._process(0.16)
	if not state.has_item("_milkfish_cooking_seen") or not is_instance_valid(goddess._hint) or goddess._hint._title.text != "料理熟度已解锁":
		failures += 1
		push_error("cooking unlock hint missing")
	else:
		goddess._hint._dismiss()
		await process_frame
		goddess._process(0.16)
		if is_instance_valid(goddess._hint):
			failures += 1
			push_error("cooking unlock hint repeated")
		else:
			print("PASS: cooking unlock hint triggers once after cutscene")
	goddess.queue_free()
	await process_frame
	var holiday = load("res://scripts/kendeqi_holiday_props.gd").new()
	holiday.placement = 2
	holiday.host = host
	map.add_child(holiday)
	holiday._update_door_gift()
	if not is_instance_valid(holiday._door_gift):
		failures += 1
		push_error("door gift missing")
	else:
		host.player.global_position = holiday._door_gift.global_position
		var before: int = state.coins
		holiday.open_nearest(host.player.global_position, host.hud)
		if state.coins != before + 10 or not state.snow_side_rewards.has("kendeqi_door_gift"):
			failures += 1
			push_error("gift reward failed")
		holiday.open_nearest(host.player.global_position, host.hud)
		if state.coins != before + 10:
			failures += 1
			push_error("gift reward duplicated")
	print("MILKFISH_TEST_FAILURES=", failures)
	quit(failures)


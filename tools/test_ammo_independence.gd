extends Node3D

class TestHero extends "res://scripts/player.gd":
	var ice_fired := 0
	func _ready() -> void:
		set_physics_process(false)
	func _fire_projectile() -> void:
		ice_fired += 1

class TestTarget extends Node:
	var queries := 0
	var valid := true
	func aimed_heat_target(_hero, _camera) -> Dictionary:
		queries += 1
		return {"position": Vector3(0, 0, -4), "normal": Vector3.UP} if valid else {}

var hud = self
var notices: Array[String] = []
var failed := 0
var checks := 0

func show_notice(message: String, _title := "") -> void:
	notices.append(message)

func check(ok: bool, label: String) -> void:
	checks += 1
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failed += 1

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	await get_tree().physics_frame
	for action in ["basic_attack", "main_skill", "interact"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var inv = RunState.cooking_inventory
	inv.dishes = {"ice_shot": 4, FoodData.HEAT_SHOT: 0}
	var hero = TestHero.new()
	add_child(hero)
	var station = load("res://scenes/windward_station.tscn").instantiate()
	add_child(station)
	station.process_mode = Node.PROCESS_MODE_DISABLED
	var trial = station.get_node("SteamPanTrial")
	trial.remove_from_group("steam_pan_trial")
	check(not trial.has_node("HeatShotChest") and not trial.has_method("_refill_heat_shots"), "trial has no free heat source")
	var shop = load("res://scripts/town_curio_shop.gd").new()
	add_child(shop)
	shop.set_process(false)
	shop._build_ui()
	shop._panel.show()
	await get_tree().process_frame
	await get_tree().process_frame
	var card: Control = shop._panel.get_child(1).get_child(0)
	var viewport_size := get_viewport().get_visible_rect().size
	print("SHOP_LAYOUT card=", card.size, " viewport=", viewport_size)
	check(card.size.x <= viewport_size.x and card.size.y <= viewport_size.y, "four shop products fit viewport")
	shop._panel.hide()
	RunState.coins = RunState.HEAT_SHOT_PACK_PRICE - 1
	check(not RunState.buy_heat_shot_pack() and inv.dish_count(FoodData.HEAT_SHOT) == 0, "insufficient coins do not grant heat")
	RunState.coins = RunState.HEAT_SHOT_PACK_PRICE * 2
	shop._refresh()
	var heat_row: Dictionary = shop._rows.back()
	check(not heat_row.buy.disabled, "shop offers purchasable heat pack")
	shop._buy(heat_row.data)
	check(RunState.coins == RunState.HEAT_SHOT_PACK_PRICE and inv.dish_count(FoodData.HEAT_SHOT) == RunState.HEAT_SHOT_PACK_SIZE and inv.dish_count("ice_shot") == 4, "shop charges coins and adds heat only")
	check(not heat_row.buy.disabled and heat_row.stock.text.ends_with(str(RunState.HEAT_SHOT_PACK_SIZE)), "shop shows stock and allows repeat purchases")
	shop._buy(heat_row.data)
	check(RunState.coins == 0 and inv.dish_count(FoodData.HEAT_SHOT) == RunState.HEAT_SHOT_PACK_SIZE * 2 and heat_row.buy.disabled, "repeat purchase works and disables when out of coins")
	check(trial.pressure == 0.0 and not RunState.curio_owned.has(FoodData.HEAT_SHOT), "buying heat does not grant pressure or curio ownership")
	# Reset ammo to test explicit selection and zero-stock behavior independently.
	inv.dishes[FoodData.HEAT_SHOT] = 0
	var target = TestTarget.new()
	add_child(target)
	target.add_to_group("steam_pan_trial")
	var missing: Array[String] = []
	hero.attack_dish_missing.connect(func(id): missing.append(id))
	Input.action_press("main_skill")
	var click := InputEventAction.new()
	click.action = "basic_attack"
	click.pressed = true
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	await get_tree().physics_frame

	hero.staff_mode = true
	hero._fire_staff_ammo()
	check(missing.has("staff_unloaded") and hero.ice_fired == 0 and inv.dish_count("ice_shot") == 4, "unloaded staff cannot fire despite ice in backpack")
	check(not hero.load_staff_ammo(FoodData.HEAT_SHOT) and hero.staff_ammo.is_empty(), "cannot load zero-stock heat")
	check(hero.load_staff_ammo("ice_shot") and inv.dish_count("ice_shot") == 4, "loading selects but does not consume ice")
	hero._fire_staff_ammo()
	check(hero.ice_fired == 1 and target.queries == 0 and inv.dish_count("ice_shot") == 3 and inv.dish_count(FoodData.HEAT_SHOT) == 0, "ice fires even when aimed at snow and heat is empty")
	RunState.coins = RunState.HEAT_SHOT_PACK_PRICE * 4
	for i in range(4):
		check(RunState.buy_heat_shot_pack(), "paid heat purchase")
	check(inv.dish_count(FoodData.HEAT_SHOT) == RunState.HEAT_SHOT_PACK_SIZE * 4 and inv.dish_count("ice_shot") == 3, "purchases only add heat")
	check(hero.load_staff_ammo(FoodData.HEAT_SHOT), "explicitly load heat")
	hero._fire_staff_ammo()
	check(inv.dish_count(FoodData.HEAT_SHOT) == 19 and inv.dish_count("ice_shot") == 3 and hero.ice_fired == 1, "selected heat consumes only heat")
	target.valid = false
	hero._fire_staff_ammo()
	check(inv.dish_count(FoodData.HEAT_SHOT) == 19 and inv.dish_count("ice_shot") == 3, "invalid heat target never falls back to ice")
	target.valid = true
	inv.dishes[FoodData.HEAT_SHOT] = 0
	hero._fire_staff_ammo()
	check(missing.has(FoodData.HEAT_SHOT) and inv.dish_count("ice_shot") == 3, "empty heat emits heat-only notice")
	inv.dishes[FoodData.HEAT_SHOT] = 19
	check(hero.load_staff_ammo("ice_shot"), "switch by loading ice")
	hero._fire_staff_ammo()
	check(inv.dish_count("ice_shot") == 2 and inv.dish_count(FoodData.HEAT_SHOT) == 19, "switch back to ice")
	# Mounted state persists through takeoff, flight and landing until touchdown.
	hero.load_staff_ammo(FoodData.HEAT_SHOT)
	hero.set_meta("steam_pan_trial", trial)
	var queries_before: int = target.queries
	hero._fire_staff_ammo()
	check(not hero._try_steam_pan_heat_shot() and inv.dish_count(FoodData.HEAT_SHOT) == 19 and target.queries == queries_before, "mounted heat cannot fire or query target")
	hero.load_staff_ammo("ice_shot")
	hero._fire_staff_ammo()
	check(inv.dish_count("ice_shot") == 2 and hero.ice_fired == 2, "mounted ice cannot fire")
	hero.remove_meta("steam_pan_trial")
	hero.load_staff_ammo(FoodData.HEAT_SHOT)
	hero._fire_staff_ammo()
	check(inv.dish_count(FoodData.HEAT_SHOT) == 18 and inv.dish_count("ice_shot") == 2, "touchdown allows selected heat again")
	hero.load_staff_ammo("ice_shot")
	inv.dishes["ice_shot"] = 0
	hero._fire_staff_ammo()
	check(missing.has("ice_shot") and inv.dish_count(FoodData.HEAT_SHOT) == 18, "empty ice emits ice-only notice even with heat available")
	check(not RunState.buy_heat_shot_pack() and inv.dish_count(FoodData.HEAT_SHOT) == 18, "no free refill when broke")
	# 背包保留零库存弹药入口，且明确显示当前选中类型。
	RunState.gear.append("snowleaf")
	RunState.chapter_mode = false
	var kitchen = load("res://scripts/travel_kitchen.gd").new()
	add_child(kitchen)
	kitchen.set_process(false)
	kitchen.set_process_input(false)
	kitchen.set_physics_process(false)
	kitchen.hero = hero
	kitchen.host = self
	inv.dishes[FoodData.HEAT_SHOT] = 0
	var ammo_entries := {}
	for entry in kitchen._meal_entries():
		if entry.key in ["meal_ice_shot", "meal_heat_shot"]:
			ammo_entries[entry.key] = entry
	check(ammo_entries.size() == 2 and ammo_entries["meal_ice_shot"].action.is_valid() and not ammo_entries["meal_heat_shot"].action.is_valid(), "zero stock cannot be loaded, selected empty ammo can be unloaded")
	check(ammo_entries["meal_ice_shot"].badge.begins_with("法杖空仓"), "backpack shows selected empty ammo and count")
	# Real skinned character attachment and generated geometry.
	var rig_model = load("res://assets/models/nailong_adventure.glb").instantiate()
	add_child(rig_model)
	rig_model.scale = Vector3.ONE * 2.7
	var motion = load("res://scripts/hero_motion.gd").new()
	check(motion.setup(rig_model), "real model rig supports staff attachment")
	var wardrobe = motion.wardrobe
	wardrobe.combat_mode = "staff"
	wardrobe.update(&"Idle", false)
	var display = wardrobe.staff_load_visual
	check(display.get_parent() == wardrobe.staff_hand and not display.visible, "loaded cuisine socket is on the held staff and starts hidden")
	wardrobe.update_staff_ammo("ice_shot", 0.2)
	var crystal := display.get_node("IceSlushPrototype") as Node3D
	var body_mesh := crystal.get_node("SlushBall") as MeshInstance3D
	var ball := body_mesh.mesh as SphereMesh
	check(display.visible and crystal.visible and ball != null and is_equal_approx(ball.height, ball.radius * 2.0), "loaded ice is a round slush ball rather than an ice lance")
	check(body_mesh.position.is_equal_approx(Vector3.ZERO) and crystal.position.is_equal_approx(Vector3.ZERO), "round ice stays centered at the ammo socket")
	check(not crystal is GlaciluxProjectile3D and crystal.get_children().all(func(node): return node is MeshInstance3D), "held ice is visual only with no projectile behavior")
	check(wardrobe.ammo_origin(Vector3.ZERO).is_equal_approx(display.global_position), "shot originates from floating cuisine when visible")
	wardrobe.update_staff_ammo(FoodData.HEAT_SHOT, 0.2)
	check(display.get_node("HeatShotPrototype").visible and not display.get_node("IceSlushPrototype").visible, "heat appearance replaces ice model")
	check(not body_mesh.is_visible_in_tree(), "switching ammo also hides the round ice mesh")
	wardrobe.combat_mode = "pan"
	wardrobe.update(&"Idle", false)
	wardrobe.update_staff_ammo("ice_shot", 0.1)
	check(not display.visible, "model hidden while staff is put away")
	hero.unload_staff_ammo()
	check(hero.staff_ammo.is_empty(), "unloading clears selected type without consuming stock")
	var cave = load("res://scripts/chapter2/cave_player.gd").new()
	var hall = load("res://scripts/final_hall_player.gd").new()
	check(cave.staff_ammo.is_empty() and hall.staff_ammo.is_empty(), "other chapters also start with unloaded staff")
	inv.dishes["ice_shot"] = 1
	inv.dishes[FoodData.HEAT_SHOT] = 1
	check(cave.load_staff_ammo("ice_shot") and hall.load_staff_ammo("ice_shot"), "chapter two and three can load ice")
	check(not cave.load_staff_ammo(FoodData.HEAT_SHOT) and not hall.load_staff_ammo(FoodData.HEAT_SHOT), "snow trial heat does not replace later-chapter ammo")
	cave.free()
	hall.free()
	check(load("res://scripts/game.gd") != null, "chapter one controller compiles")
	kitchen._show_missing_attack_dish("staff_unloaded")
	check(notices.back().begins_with("法杖尚未装填"), "unloaded staff gives loading hint")
	kitchen._show_missing_attack_dish(FoodData.HEAT_SHOT)
	check(notices.back().begins_with("热弹已用完"), "heat notice text matches heat type")
	kitchen._show_missing_attack_dish("ice_shot")
	check(notices.back().begins_with("冰沙弹已用完"), "ice notice text matches ice type")
	Input.action_release("main_skill")
	Input.action_release("basic_attack")
	for field in ["shell", "body", "scroll", "aim_reticle", "backpack", "backdrop"]:
		kitchen.get(field).free()
	print("AMMO_TEST checks=", checks, " failures=", failed)
	get_tree().quit(1 if failed else 0)

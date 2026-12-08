extends Node
var scene: Node
var player: CavePlayer
var site: Node3D
var failures: Array[String] = []
func _ready() -> void:
	scene = load("res://scenes/chapter2/volcano_cave.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(0.8).timeout
	scene.set("riding", false)
	var ride = scene.get("_ride_tween")
	if ride != null and ride.is_valid():
		ride.kill()
	player = scene.get("player")
	player.movement_locked = false
	site = scene.get("abandoned_warehouse")
	if site == null:
		print("FAIL no warehouse")
		get_tree().quit(1)
		return
	print("WAREHOUSE: ", site.global_position)
	# Gate to dock and dry bypass: all sample points have a walkable high surface.
	for p in [Vector3(3.6,0,0),Vector3(1.0,0,0),Vector3(-0.1,0,4.5),Vector3(-0.1,0,8),Vector3(-0.1,0,10.5),Vector3(-4,0,10.5),Vector3(-8,0,10.5),Vector3(-12,0,10.5),Vector3(-16,0,10.5),Vector3(-17.5,0,8.1),Vector3(-17.5,0,6.0),Vector3(-17.5,0,4.3),Vector3(-20,0,0)]:
		ground(p, 0.05, "dry route")
	# Verify no walls across both door openings at standing height.
	line_clear(Vector3(4,1.0,0),Vector3(-1.1,1.0,0),"camp side gate")
	line_clear(Vector3(-17.5,1.1,8.0),Vector3(-17.5,1.1,4.5),"back door")
	# Fire a real ice projectile at the target (same projectile scene used by CavePlayer).
	var target: Node3D = site.get_node("NearCoolingOre")
	var projectile = load("res://scenes/projectile.tscn").instantiate()
	add_child(projectile)
	var muzzle := site.to_global(Vector3(0.5,0.8,-1.9))
	projectile.configure(muzzle,(target.global_position-muzzle).normalized(),14.0,0.4)
	await get_tree().create_timer(1.0).timeout
	check(site.get("_ice_left") > 0.0, "ice projectile activated bridge")
	site.set("_ice_left",0.02)
	await get_tree().create_timer(0.2).timeout
	player.global_position = site.to_global(Vector3(0.5,0.20,-1.9))
	player.velocity = Vector3.ZERO
	player.rotation.y = PI*0.5
	player._fire_projectile()
	await get_tree().create_timer(1.0).timeout
	check(site.get("_ice_left") > 0.0, "legacy right-click aims actual ice shot at the cooling ore")
	for p in [Vector3(-2.6,0,0),Vector3(-5.1,0,0),Vector3(-8.5,0,0),Vector3(-10.9,0,0)]:
		ground(p,0.35,"ice crossing")
	line_clear(Vector3(-10.5,1.25,0),Vector3(-14,1.25,0),"front arch")
	# Actual player's fire ring input (uses one stored dish and expands the terrain).
	player.global_position = site.to_global(Vector3(-0.9,0.22,4.7))
	player.velocity = Vector3.ZERO
	player.staff_mode = false
	player.movement_locked = false
	player.input_latch = false
	player.cooking = false
	player.skill_cooldown = 0
	player.rotation.y = PI*0.5
	player.camera.yaw = PI*0.5
	RunState.cooking_inventory.add_dish("fire_ring", 1)
	Input.action_press("main_skill")
	await get_tree().create_timer(0.22).timeout
	Input.action_release("main_skill")
	await get_tree().create_timer(0.8).timeout
	check(site.get("_dough_active"), "fire ring inflated dough")
	for i in 3:
		ground(Vector3(-3.2-i*2.95,0,4.7),0.75+i*0.51,"dough stepping surface")
	ground(Vector3(-11.7,0,4.7),1.75,"high landing")
	line_clear(Vector3(-10.5,2.7,4.7),Vector3(-14,2.7,4.7),"high loading opening")
	# Rewards and flags: food enters existing inventory, both documents persist as chapter flags.
	var ingredient = site.get_node("WarehouseIngredient_snow_cream")
	var old := RunState.cooking_inventory.ingredient_count("snow_cream")
	ingredient.interact(player)
	check(RunState.cooking_inventory.ingredient_count("snow_cream") == old+1,"rare ingredient pickup")
	site.get_node("GoldRecipePage").interact(player)
	check(Ch02State.has("ch02.side_warehouse_gold_page") and RunState.has_item("ch02_warehouse_gold_page"),"golden page obtained and placed in backpack")
	await get_tree().process_frame
	check(player.movement_locked and site.is_reading(), "reading locks player movement")
	site.get("_dialogue").stop()
	site.get_node("TransportRecord_W_C073").interact(player)
	check(Ch02State.get_flag("ch02.side_warehouse_box_number") == "W-C073" and RunState.has_item("ch02_warehouse_w_c073"),"W-C073 recorded and placed in backpack")
	site.get("_dialogue").stop()
	# Temporary bridge disappears after expiration away from the bridge.
	player.global_position = site.to_global(Vector3(-18,0.5,0))
	site.set("_ice_left",0.02)
	await get_tree().create_timer(0.2).timeout
	check(not site.get_node("IceBridge_0").visible,"bridge expires")
	player.global_position = site.to_global(Vector3(-18,0.25,0))
	player.velocity = Vector3.ZERO
	await get_tree().create_timer(0.3).timeout
	var health_before := player.health
	player.global_position = site.to_global(Vector3(-6,-0.05,2.7))
	player.velocity = Vector3.ZERO
	await get_tree().create_timer(0.25).timeout
	check(player.health < health_before and site.to_local(player.global_position).x < -11.0,"lava damage returns player to dry bank")
	await _check_tunnel_and_lift()
	print("SIDE-WAREHOUSE ", "PASS" if failures.is_empty() else "FAIL: "+str(failures))
	get_tree().quit(0 if failures.is_empty() else 1)
func ground(p: Vector3, minimum: float, label: String) -> void:
	var a := site.to_global(p+Vector3(0,3.6,0))
	var b := site.to_global(p-Vector3.UP)
	var q := PhysicsRayQueryParameters3D.create(a,b,1)
	var h := site.get_world_3d().direct_space_state.intersect_ray(q)
	var top := site.to_local(h.position).y if not h.is_empty() else -99.0
	check(top >= minimum-0.02,label+" "+str(p)+" top="+str(top)+" hit="+(str(h.collider.name) if not h.is_empty() else "none"))
func line_clear(a: Vector3,b: Vector3,label: String) -> void:
	var q := PhysicsRayQueryParameters3D.create(site.to_global(a),site.to_global(b),1)
	var h := site.get_world_3d().direct_space_state.intersect_ray(q)
	check(h.is_empty(),label+(" hit "+str(h.collider.name) if not h.is_empty() else ""))
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures.append(label)

func _check_tunnel_and_lift() -> void:
	var fountain := site.get_node("LavaFountain") as StaticBody3D
	var lift := site.get_node("ThawedCargoLift") as AnimatableBody3D
	var lift_switch := lift.get_node("LiftSwitch")
	check(fountain.visible and fountain.collision_layer == 1, "lava fountain blocks the tunnel")
	check(not lift_switch.is_in_group("interactable"), "frozen lift starts disabled")
	ground(Vector3(-20.7, 0, 10.5), 0.10, "tunnel branch from the bypass")
	ground(Vector3(-21.4, 0, 14.7), 0.17, "fountain entrance")
	player.global_position = site.to_global(Vector3(-20.2, 0.22, 15.95))
	player.velocity = Vector3.ZERO
	player.rotation.y = PI * 0.5
	player._fire_projectile()
	await get_tree().create_timer(0.7).timeout
	check(not fountain.visible and fountain.collision_layer == 0, "ice shot stops fountain and removes collision")
	line_clear(Vector3(-21.4, 1.1, 14.7), Vector3(-25.4, 1.1, 14.7), "revealed tunnel is traversable")
	player.global_position = site.to_global(Vector3(-24.4, 0.25, 14.7))
	player.velocity = Vector3.ZERO
	player.skill_cooldown = 0.0
	player.camera.yaw = PI * 0.5
	Input.action_press("main_skill")
	await get_tree().create_timer(0.20).timeout
	Input.action_release("main_skill")
	check(lift_switch.is_in_group("interactable"), "fire ring thaws lift controls")
	player.global_position = lift.global_position + Vector3.UP * 0.22
	player.velocity = Vector3.ZERO
	await get_tree().create_timer(0.2).timeout
	lift_switch.interact(player)
	await get_tree().create_timer(2.9).timeout
	check(absf(lift.position.y - 3.62) < 0.04 and player.global_position.y > lift.global_position.y, "lift carries player to upper landing")
	lift_switch.interact(player)
	await get_tree().create_timer(2.9).timeout
	check(absf(lift.position.y - 0.09) < 0.04 and absf(player.global_position.y - lift.global_position.y - 0.18) < 0.12, "lift carries player back down")

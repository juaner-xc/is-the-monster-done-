extends SceneTree

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var game := load("res://scenes/main.tscn").instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	await process_frame
	var missing := 0
	for name in ["StarterCabinWallPortal", "IceCastleSleighRide", "LakeHotAirBalloon", "StarterCabinSkateboard", "GachaMachine", "ChristmasPerformanceStage", "SnowNightCurioShop", "LakeAmbience"]:
		var instance := game.find_child(name, true, false)
		print("MERGE_NODE ", name, "=", instance != null)
		if instance == null:
			missing += 1
	var gacha := game.find_child("GachaMachine", true, false)
	if gacha != null:
		var counts := {}
		for i in range(1000):
			var reward: Dictionary = gacha.call("_pick_resident_note")
			var id := String(reward.get("reward_item", "note"))
			counts[id] = int(counts.get(id, 0)) + 1
		print("GACHA_REWARDS=", counts)
	game.call("_spawn_gacha_coin", Vector3(30,0,25))
	await process_frame
	print("GACHA_PICKUP=", game.find_child("GachaCoinPickup", true, false) != null)
	var book: Node = game.get("recipe_book")
	if book != null:
		book.call("open_book")
		book.call("_set_mode", "residents")
		book.call("_select_chapter", "second")
		book.call("_select_chapter", "snow")
		book.call("_set_mode", "recipes")
		book.call("_set_filter", false)
		print("RECIPE_COUNT=", book.get("visible_ids").size())
		book.call("close_book")
	else:
		missing += 1
	print("TEAM_MERGE_RESULT=", "PASS" if missing == 0 else "FAIL")
	quit(0 if missing == 0 else 1)

extends SceneTree
func _initialize() -> void:
	call_deferred("_verify")
func _verify() -> void:
	var shop = load("res://scripts/town_curio_shop.gd").new()
	root.add_child(shop)
	await process_frame
	var voice = shop.get_node_or_null("ChestnutShopCall")
	var started = voice != null and voice.stream.loop and voice.playing
	shop._open()
	var stopped = voice != null and not voice.playing
	shop._close()
	await process_frame
	var stays_stopped = voice != null and not voice.playing
	print("CHESTNUT_LOOP=", started, " STOP_ON_DIALOGUE=", stopped, " NO_RESTART=", stays_stopped)
	quit(0 if started and stopped and stays_stopped else 1)
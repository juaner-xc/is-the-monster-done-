extends SceneTree
func _initialize() -> void:
	call_deferred("_verify")
func _verify() -> void:
	var errors := 0
	for script_path in ["res://scripts/town_level.gd", "res://scripts/town_curio_shop.gd", "res://scripts/player.gd"]:
		var resource := load(script_path) as Script
		if resource == null or not resource.can_instantiate():
			printerr("CURIO_BAD_SCRIPT ", script_path)
			errors += 1
		else:
			print("CURIO_SCRIPT_OK ", script_path)
	var model := load("res://preview_asset/model.glb") as PackedScene
	var original := model.instantiate()
	var old := original.find_child("35a0b803-1c30-4717-9fa1-81f8c1faed0a", true, false)
	print("CURIO_OLD_TENT_FOUND ", old != null)
	original.free()
	var script := load("res://scripts/town_curio_shop.gd") as Script
	if script != null and script.can_instantiate():
		var shop: Node3D = script.new()
		root.add_child(shop)
		await process_frame
		for file in ["snow_night_curio_shop", "chestnut_shopkeeper", "spring_frog_boots", "caramel_clockwork_deer", "windward_flying_pan"]:
			var result := load("res://assets/town_props/curio/" + file + ".glb") as PackedScene
			var instance := result.instantiate()
			var meshes := instance.find_children("*", "MeshInstance3D", true, false)
			print("CURIO_ASSET_OK ", file, " meshes=", meshes.size())
			instance.free()
		shop._open()
		await process_frame
		shop._close()
		print("CURIO_UI_OK")
		shop.queue_free()
	print("CURIO_VERIFY_COMPLETE errors=", errors)
	quit(errors)

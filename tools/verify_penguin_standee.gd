extends SceneTree
class Host extends Node3D:
	func _terrain_height(_x: float, _z: float) -> float:
		return 0.0
	func can_use_snow_side_activity() -> bool:
		return false
func _initialize() -> void:
	call_deferred("_verify")
func _verify() -> void:
	var factory = load("res://scripts/snow_penguin_standee.gd")
	var texture: Texture2D = factory.get_reference()
	if texture == null or texture.get_width() != 851 or texture.get_height() != 1920:
		push_error("Original reference failed to load")
		quit(1)
		return
	var host := Host.new()
	root.add_child(host)
	var controller = load("res://scripts/snow_gift_penguins.gd").new()
	controller.host = host
	host.add_child(controller)
	if controller._birds.size() != 6:
		push_error("Expected six penguin standees")
		quit(1)
		return
	for bird in controller._birds:
		var sign := bird.find_child("PenguinPhotoStandee", true, false) as Node3D
		if sign == null:
			push_error("Old model is still in use")
			quit(1)
			return
		var card := sign.get_node("OriginalImage") as MeshInstance3D
		if card.mesh == null or card.mesh.get_surface_count() == 0 or card.material_override.albedo_texture == null or sign.find_child("GiftSocket",true,false) == null:
			push_error("Standee mesh, reference texture or gift socket failed")
			quit(1)
			return
	print("PASS: original 851x1920 JPG loaded; all six snowfield penguins use cutout standees and gift sockets")
	quit(0)

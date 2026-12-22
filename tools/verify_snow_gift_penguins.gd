extends SceneTree

class Host extends Node3D:
	func _terrain_height(_x: float, _z: float) -> float:
		return 0.0
	func can_use_snow_side_activity() -> bool:
		return false

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var main := load("res://scenes/main.tscn") as PackedScene
	if main == null:
		push_error("Failed to load chapter 1 main scene")
		quit(1)
		return
	var script := load("res://scripts/snow_gift_penguins.gd") as Script
	if script == null or not script.can_instantiate():
		push_error("Penguin gift controller cannot be instantiated")
		quit(1)
		return
	var host := Host.new()
	root.add_child(host)
	var controller = script.new()
	controller.host = host
	host.add_child(controller)
	var count: int = controller._birds.size()
	if count != 6:
		push_error("Expected 6 penguins, got %d" % count)
		quit(1)
		return
	for bird: Node3D in controller._birds:
		if bird.find_child("GiftWing", true, false) == null or bird.find_child("GiftSocket", true, false) == null:
			push_error("Missing gift pivot in " + str(bird.name))
			quit(1)
			return
		var has_texture := false
		for mesh in bird.find_children("*", "MeshInstance3D", true, false):
			for surface in range(mesh.mesh.get_surface_count()):
				var m = mesh.mesh.surface_get_material(surface)
				if m is BaseMaterial3D and m.albedo_texture != null:
					has_texture = true
		if not has_texture:
			push_error("No albedo texture loaded")
			quit(1)
			return
	print("PASS: Chapter 1 scene loads; six textured penguins with gift pivots instantiate.")
	quit(0)

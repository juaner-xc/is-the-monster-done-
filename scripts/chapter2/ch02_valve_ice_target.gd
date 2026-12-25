extends StaticBody3D
## Ice-only ray target. Does not obstruct the player or ordinary melee/projectiles.
func receive_ice_hit(at: Vector3) -> void:
	var valve := get_parent()
	if is_instance_valid(valve) and valve.has_method("receive_ice_hit"):
		valve.call("receive_ice_hit", at)

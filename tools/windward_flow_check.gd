extends Node
func _ready():
	for name in ["run_state", "ice_castle_master", "town_curio_shop", "steam_pan_trial", "windward_station", "game", "ground_arrows"]:
		var script = load("res://scripts/" + name + ".gd")
		if script == null or not script.can_instantiate():
			push_error("FAILED " + name)
			get_tree().quit(1)
			return
		print("OK ", name)
	get_tree().quit()

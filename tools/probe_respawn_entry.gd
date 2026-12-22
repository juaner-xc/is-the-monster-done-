extends Node
func _ready() -> void:
	call_deferred("run")
func run() -> void:
	var map = load("res://scenes/chapter2/volcano_cave.tscn").instantiate()
	get_tree().root.add_child(map)
	get_tree().current_scene = map
	await get_tree().physics_frame
	await get_tree().physics_frame
	var hero = map.player
	for z in [40,38,36,34,32,30,28,26,24]:
		for x in [-39,-42,-36,-45,-33]:
			var p := Vector3(x,2,z)
			var q := PhysicsRayQueryParameters3D.create(p+Vector3.UP*4,p-Vector3.UP*5,1,[hero.get_rid()])
			var hit: Dictionary = hero.get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				var safe: Vector3 = hero.unstuck._grounded_landing(hero, hit.position + Vector3.UP*0.15,0.65)
				if safe != Vector3.INF: print("SAFE ",safe)
	get_tree().quit()

extends Node
var failures := 0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func run() -> void:
	RunState.chapter_mode = true
	RunState.snow_opening_seen = true
	RunState.snowleaf_rack_claimed = true
	var maps := ["res://scenes/main.tscn", "res://scenes/chapter2/volcano_cave.tscn"]
	if "--second-only" in OS.get_cmdline_user_args(): maps.pop_front()
	for path in maps:
		var map = load(path).instantiate()
		get_tree().root.add_child(map)
		get_tree().current_scene = map
		await get_tree().physics_frame
		await get_tree().physics_frame
		var hero = map.player
		hero.set_physics_process(false)
		print("MAP ", path, " initial checkpoint ", DeathRespawn.checkpoint)
		var valid_count := 0
		for marker in DeathRespawn.points:
			var found := Vector3.INF
			for radius in [0.0, 2.0, 4.0, 6.0]:
				if radius >= marker.radius: continue
				for i in 12:
					var angle := TAU * i / 12.0
					var probe: Vector3 = marker.center + Vector3(cos(angle)*radius, 0, sin(angle)*radius)
					var q := PhysicsRayQueryParameters3D.create(probe + Vector3.UP*2.5, probe - Vector3.UP*2.5, 1, [hero.get_rid()])
					var hit: Dictionary = hero.get_world_3d().direct_space_state.intersect_ray(q)
					if not hit.is_empty():
						found = hero.unstuck._grounded_landing(hero, hit.position + Vector3.UP*0.15, 0.65)
						if found != Vector3.INF and not DeathRespawn._enemy_near(found): break
						found = Vector3.INF
				if found != Vector3.INF: break
			print("CHECK ", marker.name, " center ", marker.center, " safe ", found)
			if found != Vector3.INF:
				valid_count += 1
		if valid_count != DeathRespawn.points.size():
			failures += 1
		map.queue_free()
		await get_tree().process_frame
	get_tree().quit(failures)

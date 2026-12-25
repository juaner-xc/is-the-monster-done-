extends Node
var failures := 0

func _ready() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	if not ok:
		failures += 1

func settle() -> void:
	await get_tree().create_timer(0.35).timeout

func run() -> void:
	Ch02State.reset()
	var cave = load("res://scenes/chapter2/volcano_cave.tscn").instantiate()
	add_child(cave)
	await settle()
	cave.riding = false
	cave._entry_handoff_active = false
	if is_instance_valid(cave._ride_tween):
		cave._ride_tween.kill()
	var player: CavePlayer = cave.player
	player.set_physics_process(false)
	player.movement_locked = false
	var guide = cave.get_node("EmberGuide")
	var start := Vector3(-39.0, 0.58, 9.0)
	player.global_position = start
	Ch02State.set_flag("met_taotao", true)
	Ch02State.set_flag("ch02.crash", true)
	await settle()
	var route: Array[Vector3] = guide.route_points(start, Vector3(-39, 9.88, -44))
	check(route.size() >= 5 and route[1].z == 1.0, "route connects transport via first staircase")
	check(guide.enabled, "automatic guide enabled after dismount")
	await settle()
	check(guide._fx.is_playing(), "ember wisp gliding along the route")
	var visible_count: int = guide.visible_effect_count()
	check(visible_count > 5, "ember wisp shows primary + echoes + sparks: %d" % visible_count)
	var sparks: int = guide.visible_spark_count()
	check(sparks > 3, "ember trail sparks emitted: %d" % sparks)
	var primary: Vector3 = guide._fx.primary_position()
	check(primary != Vector3.INF and primary.y - start.y > 0.30 and primary.y - start.y < 0.90,
		"ember wisp hovers above the walkable floor: +%.2f" % (primary.y - start.y))
	guide.refresh_now()
	check(guide._fx.is_playing() and guide._fx.elapsed() < 0.05, "G restart replays the ember glide")
	guide.guide_style = 0
	await settle()
	check(guide.visible_effect_count() > 5, "ember style 0 active")
	var ember_color: Color = guide._fx.main_color
	guide.guide_style = 1
	await settle()
	check(guide.visible_effect_count() > 5, "molten stardust style 1 active")
	check(guide._fx.main_color != ember_color, "style switch changes the ember theme")
	guide.guide_style = 0
	var descending: Array[Vector3] = guide.route_points(Vector3(-39, 12.2, -59.0), Vector3(-39, 5.23, -14))
	check(descending[1].z == -56.0, "descending stair continues toward lower floor")
	Ch02State.set_flag("ch02.area_transport", true)
	var goal: Vector3 = guide.objective_point("kitchen", start)
	check(goal != Vector3.INF and goal.x < -51.0, "kitchen guide targets actual W-C073 in west room")
	Ch02State.set_flag("ch02.kitchen_record_read", true)
	check(guide.objective_point("tent", start) != Vector3.INF, "tent entrance target")
	Ch02State.set_flag("ch02.tent_seen", true)
	check(guide.objective_point("soup", start) != Vector3.INF, "diary target")
	Ch02State.set_flag("ch02.diary_read", true)
	check(guide.objective_point("soup", start) != Vector3.INF, "cooking table target")
	Ch02State.set_flag("ch02.rift_crossed", true)
	await settle()
	check(guide.visible_effect_count() == 0, "complete chapter hides trail")
	print("EMBER_GUIDE_FAILURES=", failures)
	get_tree().quit(failures)

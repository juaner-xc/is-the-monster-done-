extends SceneTree
const FX = preload("res://scripts/final_boss_magic_fx.gd")
var failures := 0
func _initialize() -> void:
	run.call_deferred()
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	current_scene = stage
	stage.position = Vector3(10, 0, 10)
	await process_frame
	FX.hit_spark(stage, Vector3(1, 2, 3), Color.VIOLET)
	FX.hit_spark(stage, Vector3(1, 2, 3), Color.VIOLET)
	FX.arc_slash(stage, Vector3(2, 1, 2), 0.5, 2.4, Color.VIOLET, true)
	FX.burst(stage, Vector3(3, 0, 3), Color.VIOLET, 2.4)
	var hit = stage.get_node_or_null("BanquetVFXHit")
	var slash = stage.get_node_or_null("BanquetVFXSlash")
	var boom = stage.get_node_or_null("BanquetVFXBlast")
	check(hit != null and hit.get_script().resource_path.contains("edgeflux_hit"), "EDGEFLUX hit instance")
	check(slash != null and slash.global_position.is_equal_approx(Vector3(2, 1, 2)), "EDGEFLUX slash world position")
	check(boom != null and boom.global_position.is_equal_approx(Vector3(3, 0, 3)), "PYROLUX blast world position")
	check(hit != null and not hit.light_enabled and not slash.light_enabled and not boom.light_enabled, "No extra effect lights")
	check(stage.get_child_count() == 4, "Hit cooldown")
	for i in 7: FX.burst(stage, Vector3(i, 0, 2), Color.VIOLET, 2.4)
	check(stage.get_children().filter(func(n): return n.has_meta("_banquet_blast")).size() == 4, "Blast cap")
	await create_timer(4.0).timeout
	check(stage.get_child_count() == 0, "Automatic effect cleanup")
	print("FREE_VFX failures=", failures)
	quit(failures)
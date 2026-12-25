extends Node
## 临时截图：烤肉串那圈 360° 油火，在 Boss 房（开阔地）真实跑一遍再拍。
## 走真实入口（main_skill + pan_dish）；相机位置靠射线挑空地，避免被柱子/炉体挡住。

const OUT_DIR := "res://ch02_shots"
const DISH := "dish_kebab"

var _scene: Node
var _player: Node3D


func _ready() -> void:
	var packed: PackedScene = load("res://scenes/chapter2/volcano_cave.tscn")
	_scene = packed.instantiate()
	add_child(_scene)
	await get_tree().create_timer(3.0).timeout
	_scene.set("riding", false)
	_player = _scene.get_node_or_null("CavePlayer") as Node3D
	if _player == null:
		print("[shot] 找不到 CavePlayer")
		get_tree().quit(1)
		return

	var cp := _scene.find_child("Checkpoint_Boss", true, false) as Node3D
	var anchor := Vector3(-39.0, 17.0, -100.0) if cp == null else cp.global_position
	print("[shot] checkpoint=", anchor)

	var spot := _pick_open_spot(anchor)
	print("[shot] spot=", spot)
	_player.global_position = spot + Vector3(0.0, 0.4, 0.0)
	_player.set("velocity", Vector3.ZERO)
	for i in 8:
		await get_tree().physics_frame
	print("[shot] player_after=", _player.global_position)

	var foes := 0
	for n in _scene.find_children("*", "CharacterBody3D", true, false):
		if n == _player:
			continue
		if n.has_method("take_damage") or n.has_method("apply_burn"):
			(n as Node).queue_free()
			foes += 1
	print("[shot] removed_foes=", foes)

	var inv: Variant = RunState.cooking_inventory
	inv.dishes[DISH] = 6
	_player.call("load_pan_dish", DISH)
	_player.set("travel_combat", true)
	print("[shot] pan_dish=", _player.get("pan_dish"), " count=", inv.dishes.get(DISH, 0))

	for n in _scene.find_children("*", "Control", true, false):
		(n as Control).visible = false
	for n in _scene.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0.0)
	sun.light_color = Color(1.0, 0.9, 0.78)
	sun.light_energy = 2.2
	sun.shadow_enabled = false
	add_child(sun)

	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await get_tree().create_timer(0.5).timeout

	# 每张图都重新放一次，保证都是环最满的那一刻（环只烧 0.75 秒）
	await _cast_and_snap("fx_ring_play")

	var p := _player.global_position
	var pcam := _player.get_node_or_null("PlayerCamera") as Camera3D
	if pcam != null:
		pcam.set_process(false)
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.far = 400.0
	add_child(cam)
	cam.current = true

	cam.global_position = p + Vector3(0.0, 4.2, 5.2)
	cam.look_at(p + Vector3(0.0, 0.4, 0.0), Vector3.UP)
	await _cast_and_snap("fx_ring_angle")

	cam.fov = 70.0
	cam.global_position = p + Vector3(0.01, 9.0, 0.0)
	cam.look_at(p, Vector3(0.0, 0.0, -1.0))
	await _cast_and_snap("fx_ring_top")

	get_tree().quit(0)


func _cast_and_snap(name: String) -> void:
	await get_tree().create_timer(0.7).timeout
	Input.action_press("main_skill")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("main_skill")
	print("[shot] cast ", name, " at ", _player.global_position)
	await get_tree().create_timer(0.16).timeout
	await _snap(name)


## 在 Boss 房一带挑一个「地面平、四周空」的点：向下找到地板，再打水平射线与平整度采样。
func _pick_open_spot(anchor: Vector3) -> Vector3:
	var space := _player.get_world_3d().direct_space_state
	var best := Vector3.ZERO
	var best_score := -1.0
	for dx in range(-18, 19, 2):
		for dz in range(-16, 17, 2):
			var x := anchor.x + float(dx)
			var z := anchor.z + float(dz)
			var down := PhysicsRayQueryParameters3D.create(Vector3(x, anchor.y + 6.0, z), Vector3(x, anchor.y - 8.0, z))
			var hit := space.intersect_ray(down)
			if hit.is_empty():
				continue
			var floor_y := float((hit["position"] as Vector3).y)
			# 必须跟检查点同一层，别爬到炉顶/台阶上
			if absf(floor_y - anchor.y) > 1.2:
				continue
			var origin := Vector3(x, floor_y + 1.2, z)
			# 平整度：两圈共 16 个采样点，高度差不超过 0.3
			var flat := true
			for r in [1.6, 3.2]:
				for i in 16:
					var ang := TAU * float(i) / 16.0
					var q := PhysicsRayQueryParameters3D.create(
						Vector3(x + cos(ang) * r, floor_y + 2.2, z + sin(ang) * r),
						Vector3(x + cos(ang) * r, floor_y - 1.2, z + sin(ang) * r))
					var h := space.intersect_ray(q)
					if h.is_empty() or absf(float((h["position"] as Vector3).y) - floor_y) > 0.3:
						flat = false
						break
				if not flat:
					break
			if not flat:
				continue
			# 半径 4 米的环不能被墙咬掉：8 个方向打 5 米
			var clear := 99.0
			for i in 8:
				var ang := TAU * float(i) / 8.0
				var dir := Vector3(cos(ang), 0.0, sin(ang))
				var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 5.0)
				var h := space.intersect_ray(q)
				if not h.is_empty():
					clear = minf(clear, origin.distance_to(h["position"]))
			if clear < 4.6:
				continue
			# 同分选离检查点最近的
			var score := 100.0 - Vector2(x - anchor.x, z - anchor.z).length()
			if score > best_score:
				best_score = score
				best = Vector3(x, floor_y, z)
	print("[shot] spot_score=", best_score)
	return best if best != Vector3.ZERO else anchor


func _snap(name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null:
		print("[shot] 空图 ", name)
		return
	var path := "%s/%s.png" % [OUT_DIR, name]
	image.save_png(path)
	print("[shot] ", ProjectSettings.globalize_path(path))

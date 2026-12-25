extends Node
## 临时截图：只看两件事——营地料理台长什么样、食材筐长什么样。用完可删。
## 运行：Godot --path . res://tools/shot_ch02_stove.tscn

const OUT_DIR := "res://ch02_shots"
const Sample := preload("res://scripts/chapter2/cave_ingredient.gd")

var scene: Node
var cam: Camera3D


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		print("[shot] headless")
		get_tree().quit(1)
		return
	var packed: PackedScene = load("res://scenes/chapter2/ch02_workshop_hub.tscn")
	scene = packed.instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame

	cam = Camera3D.new()
	cam.fov = 62.0
	add_child(cam)
	cam.current = true

	# 章节开场卡片会盖住画面，等它淡掉
	await get_tree().create_timer(4.5).timeout
	if scene.has_method("set_process"):
		scene.set_process(false)

	var station: Node3D = null
	for node in scene.find_children("*", "Node3D", true, false):
		if node is CookingStation:
			station = node
			break
	if station != null:
		print("[shot] station at ", station.global_position)
		await _capture("stove_near", station.global_position + Vector3(2.6, 1.7, 2.4),
				station.global_position + Vector3(0.0, 0.6, 0.0))
		await _capture("stove_far", station.global_position + Vector3(6.0, 3.2, 6.0),
				station.global_position + Vector3(0.0, 0.7, 0.0))
		# 拿四种火山食材在原地排一排，看轮廓认不认得出
		var row := Node3D.new()
		row.name = "TestRow"
		scene.add_child(row)
		var base: Vector3 = station.global_position + Vector3(0.0, 0.0, 2.6)
		row.global_position = base
		var ids := ["tomato", "corn", "bread", "sausage", "cheese", "egg"]
		for i in ids.size():
			var item := Sample.new()
			item.ingredient_id = ids[i]
			item.drop_to_ground = false
			row.add_child(item)
			item.position = Vector3(-1.5 + 0.60 * float(i), 0.0, 0.0)
		await get_tree().process_frame
		await _capture("ingredient_row", base + Vector3(0.0, 1.05, 1.55), base + Vector3(0.0, 0.10, 0.0))
		await _capture("ingredient_row_high", base + Vector3(0.6, 2.2, 2.4), base + Vector3(0.0, 0.0, 0.0))
	get_tree().quit(0)


func _capture(shot_name: String, pos: Vector3, look: Vector3) -> void:
	cam.global_position = pos
	cam.look_at(look, Vector3.UP)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null:
		print("[shot] 截图失败：", shot_name)
		return
	var path := "%s/%s.png" % [OUT_DIR, shot_name]
	image.save_png(path)
	print("[shot] ", ProjectSettings.globalize_path(path))

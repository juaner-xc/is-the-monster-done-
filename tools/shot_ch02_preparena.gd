extends Node
## 临时截图：看千席宴炉进场西侧那台备餐灶。用完可删。
## 运行：Godot --path . res://tools/shot_ch02_preparena.tscn

const OUT_DIR := "res://ch02_shots"

var scene: Node
var cam: Camera3D


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		print("[shot] headless")
		get_tree().quit(1)
		return
	var packed: PackedScene = load("res://scenes/chapter2/volcano_cave.tscn")
	scene = packed.instantiate()
	add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame

	cam = Camera3D.new()
	cam.fov = 62.0
	add_child(cam)
	cam.current = true
	await get_tree().create_timer(5.0).timeout

	var prep: Node3D = null
	for node in scene.find_children("*", "Node3D", true, false):
		if node.name == "ArenaPrepStation":
			prep = node
			break
	if prep == null:
		print("[shot] 没找到 ArenaPrepStation")
		get_tree().quit(1)
		return
	print("[shot] prep at ", prep.global_position)
	await _capture("prep_arena_far", prep.global_position + Vector3(4.5, 3.0, 5.0),
			prep.global_position + Vector3(0.0, 0.8, 0.0))
	await _capture("prep_arena_near", prep.global_position + Vector3(2.2, 1.6, 2.4),
			prep.global_position + Vector3(0.0, 0.7, 0.0))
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

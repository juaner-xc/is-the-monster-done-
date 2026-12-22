extends Node3D

## 冰洞蝙蝠测试场景：只实例化冰洞，配固定镜头，方便直接看出洞效果。

func _ready() -> void:
	var cave: Node = (load("res://scenes/ice_cave.tscn") as PackedScene).instantiate()
	add_child(cave)

	var builtin_camera: Camera3D = cave.get_node_or_null("Camera3D") as Camera3D
	if builtin_camera != null:
		builtin_camera.current = false

	var cam := Camera3D.new()
	cam.name = "TestCamera"
	add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(0.0, 4.5, 16.0), Vector3(0.0, 2.5, 0.5), Vector3.UP)
	cam.fov = 52.0

extends Node
## 直接进入实际第二章旧退货仓库，便于测试三条路线；不修改正式流程。
func _ready() -> void:
	var scene := load("res://scenes/chapter2/volcano_cave.tscn").instantiate() as Node3D
	add_child(scene)
	await get_tree().process_frame
	scene.call("_dismount_from_cart")
	scene.set("_entry_handoff_active", false)
	var fade = scene.get("_fade_rect")
	if fade != null:
		fade.hide()
	var player: CavePlayer = scene.get("player")
	player.global_position = Vector3(-61.7, 0.76, 20.0)
	player.respawn_point = player.global_position
	player.velocity = Vector3.ZERO
	player.rotation.y = PI * 0.5
	player.movement_locked = false
	player.reset_physics_interpolation()
	var camera = scene.get("game_camera")
	camera.yaw = PI * 0.5
	camera.pitch = -0.13
	camera.initialized = false
	camera.follow(player, 1.0, Vector3.ZERO)
	scene.call("_notice", "旧退货仓库 · 右键瞄准冷却矿脉；靠近面团右键加热；也可沿栈道绕行")

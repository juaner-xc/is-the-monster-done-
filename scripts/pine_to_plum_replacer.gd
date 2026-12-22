extends Node3D
class_name PineToPlumReplacer

## 第一章雪原：把指定位置的松树隐藏，并在原位置生成老梅桩。
## 挂在 scenes/main.tscn 的 Game 节点下即可；等世界生成完再执行。

const PLUM := preload("res://assets/models/plum_tree/plum_tree_gnarled.tscn")

const TARGETS := [
	{"pos": Vector3(-16.7, 0.0, -21.6), "scale": 1.40, "seed": 23},
	{"pos": Vector3(3.9, 0.0, -18.7), "scale": 1.30, "seed": 31},
	{"pos": Vector3(-14.0, 0.0, -30.0), "scale": 1.50, "seed": 17},
	{"pos": Vector3(12.0, 0.0, -22.0), "scale": 1.35, "seed": 41},
	{"pos": Vector3(-13.0, 0.0, -12.3), "scale": 1.25, "seed": 9},
	{"pos": Vector3(4.0, 0.0, -35.0), "scale": 1.45, "seed": 33},
	{"pos": Vector3(-18.0, 0.0, -40.0), "scale": 1.30, "seed": 27},
	{"pos": Vector3(-42.3, 0.0, -41.8), "scale": 1.50, "seed": 15},
]


func _ready() -> void:
	call_deferred("_apply")


func _apply() -> void:
	var world: Node3D = get_parent().get_node_or_null("SnowWorld") as Node3D
	if world == null:
		return
	for entry in TARGETS:
		var pos: Vector3 = entry["pos"] as Vector3
		_hide_pine_at(world, pos)
		var tree: Node3D = PLUM.instantiate() as Node3D
		tree.position = pos
		tree.scale = Vector3.ONE * float(entry["scale"])
		tree.set("seed", int(entry["seed"]))
		add_child(tree)


func _hide_pine_at(world: Node3D, pos: Vector3) -> void:
	for mi in world.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = mi as MeshInstance3D
		if mesh.name == "Cylinder" and mesh.global_position.distance_to(pos) < 1.6:
			mesh.hide()
	for body in world.find_children("*", "StaticBody3D", true, false):
		var static_body: StaticBody3D = body as StaticBody3D
		if static_body.global_position.distance_to(pos) < 1.6:
			static_body.collision_layer = 0

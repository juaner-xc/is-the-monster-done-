extends Node3D
## 冰屋（冰洞）内的第一章料理原料：进洞就能看到食材，靠近后左键拾取。
## 由 game.gd 的拾取逻辑统一结算（group: ingredient_pickup）。

const PICKUP := preload("res://scripts/ingredient_pickup.gd")
const STOCK := [
	{"id": "mushroom", "pos": Vector3(-0.7, 1.05, -2.2)},
	{"id": "chili", "pos": Vector3(0.75, 1.05, -2.15)},
	{"id": "ice", "pos": Vector3(-2.05, 1.05, -1.35)},
	{"id": "oil", "pos": Vector3(2.1, 1.05, -1.25)},
	{"id": "cream", "pos": Vector3(-2.05, 1.05, 0.45)},
	{"id": "fruit", "pos": Vector3(2.05, 1.05, 0.45)},
]


func _ready() -> void:
	for entry in STOCK:
		var pickup: Area3D = PICKUP.new()
		pickup.name = "PantryIngredient_" + String(entry["id"])
		pickup.ingredient_id = String(entry["id"])
		pickup.position = entry["pos"]
		add_child(pickup)

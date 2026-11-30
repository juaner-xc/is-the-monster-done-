extends SceneTree
func _initialize() -> void:
	call_deferred("_verify")
func _verify() -> void:
	var center := Vector3(-9.78, 0, 92.43)
	var basis := Basis(Vector3.UP, deg_to_rad(-71.0))
	var bonfire := Vector3(13.5, 0, 56)
	var town := load("res://scenes/town_level.tscn").instantiate() as Node3D
	town.position = center
	root.add_child(town)
	var walk: Array[Vector3] = [Vector3(3.1, 0, 55)-bonfire, Vector3(1.2, 0, 65)-bonfire, Vector3(-2,0,73)-bonfire]
	town.build(load("res://preview_asset/model.glb").instantiate(), Transform3D(basis.inverse(), basis.inverse()*(bonfire-center)), walk)
	town.basis = basis
	await process_frame
	var shop := town.get_node_or_null("SnowNightCurioShop")
	var stage := town.get_node_or_null("ChristmasPerformanceStage")
	var old := town.find_child("35a0b803-1c30-4717-9fa1-81f8c1faed0a", true, false)
	var state := root.get_node("RunState")
	var old_coins: int = state.coins
	var old_items: Dictionary = state.curio_owned.duplicate()
	state.coins = 100
	state.curio_owned.clear()
	var bought: bool = state.trade_curio("spring_boots",25,true)
	var sold: bool = state.trade_curio("spring_boots",25,false)
	print("CURIO_TRADE_OK=",bought and sold and state.coins == 87 and state.curio_owned.is_empty())
	state.coins=old_coins
	state.curio_owned=old_items
	print("CURIO_TOWN_OK=", shop!=null and stage!=null and old==null)
	if shop != null and stage != null:
		print("CURIO_POSITION=", shop.global_position, " distance_stage=",shop.global_position.distance_to(stage.global_position))
		print("CURIO_COLLIDERS=", shop.get_node("CurioSimpleCollisions").get_child_count())
	quit(0 if shop!=null and old==null else 1)

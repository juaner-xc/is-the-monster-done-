class_name CaveIngredient
extends Area3D
## 场景里的可拾取食材预制体：摆在一只浅筐里 + 筐底一圈柔光。
## 只负责「被看见、被拾取、广播 picked_up」，入包交给外部控制器处理。
##
## 曾经是「浮空 + 自转 + 彩色光圈」的掉落球，看起来像别处的战利品，
## 和「番茄在菜筐里、香肠挂在货架上」的火山生活区完全不搭。现在改成：
##   1) 落地：默认射线贴地，不再靠调用方手填的高度浮在半空；
##   2) 有容器：每种食材坐进一只矮筐，视觉上「搁在这儿」而不是「飘在这儿」；
##   3) 有轮廓：按 id 给形状，玉米是棒、番茄带蒂、香肠是肠、奶酪是楔。

signal picked_up(id: String)

const INTERACT_GROUP := "interactable"
const MAT := preload("res://scripts/chapter2/ch02_materials.gd")
## 有模型文件时把模型缩到这个尺寸（最长边）
const TARGET_SIZE := 0.5
## 筐口高度：食材就从这个平面上往上长
const BASKET_TOP := 0.0

@export var ingredient_id := "corn"
@export var interact_range := 2.4
## 非空时按旗标持久化：拿过就写旗标，读档 / 重进场景不再刷新
@export var flag_key := ""
## 大于 0 表示「会长回来的采集点」：拿走之后冷却这么久再冒出来，不写旗标
@export var respawn_seconds := 0.0
## 落地：调用方给的点常是「台面上方 0.7 米」，这里用射线把它放回地面。
## 射线打不到东西时保留原始高度，不会把东西丢进虚空。
@export var drop_to_ground := true

var _visual: Node3D
var _time := 0.0
var _cooling := false
var _ring_mat: StandardMaterial3D


func _ready() -> void:
	if not flag_key.is_empty() and Ch02State.has(flag_key):
		queue_free()
		return
	add_to_group(INTERACT_GROUP)
	_time = randf() * TAU
	_build_basket()
	_build_visual()
	_build_ring()
	if drop_to_ground:
		call_deferred("_drop_to_ground")


func _physics_process(delta: float) -> void:
	_time += delta
	if _visual != null:
		# 只上下呼吸 2 厘米，不再自转——转起来就是「战利品」，不像「筐里的菜」
		_visual.position.y = BASKET_TOP + 0.012 + 0.012 * sin(_time * 1.4)


func get_prompt() -> String:
	if _cooling or is_queued_for_deletion():
		return ""
	if not flag_key.is_empty() and Ch02State.has(flag_key):
		return ""
	return "按 [F] 拾取 %s" % FoodData.ingredient_name(ingredient_id)


func interact(_who: Node) -> void:
	if is_queued_for_deletion() or _cooling:
		return
	if not flag_key.is_empty():
		if Ch02State.has(flag_key):
			return
		Ch02State.set_flag(flag_key, true)
	RunState.cooking_inventory.add_ingredient(ingredient_id)
	RunState.save_progress()
	picked_up.emit(ingredient_id)
	if respawn_seconds > 0.0:
		_begin_cool()
		return
	queue_free()


## 会长回来的点：先藏起来，冷却结束再露出，期间不给交互提示
func _begin_cool() -> void:
	_cooling = true
	visible = false
	monitoring = false
	var tree := get_tree()
	if tree == null:
		return
	# 用信号回调而不是 await：节点在冷却中被释放也不会炸出「resume after free」
	tree.create_timer(respawn_seconds).timeout.connect(_end_cool)


func _end_cool() -> void:
	if is_queued_for_deletion() or not is_inside_tree():
		return
	_cooling = false
	visible = true
	monitoring = true


## 把节点本身落到地面：筐底贴着地，食材从筐口往上长
func _drop_to_ground() -> void:
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			global_position + Vector3(0.0, 1.2, 0.0),
			global_position - Vector3(0.0, 4.0, 0.0), 1))
	if hit.is_empty():
		return
	var ground: Vector3 = hit.position
	# 筐身从 -0.13 到筐口 0，所以原点要抬 0.13 才能让筐底碰到地面
	global_position.y = ground.y + 0.13


# ------------------------------------------------------------------ 外观
## 矮筐：一只八边浅筐 + 一圈筐沿，材质统一用木色
func _build_basket() -> void:
	var body := MeshInstance3D.new()
	body.name = "Basket"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.34
	mesh.bottom_radius = 0.27
	mesh.height = 0.13
	mesh.radial_segments = 8
	body.mesh = mesh
	body.material_override = MAT.wood(Color(0.40, 0.26, 0.14))
	body.position = Vector3(0.0, -0.065, 0.0)
	add_child(body)

	var rim := MeshInstance3D.new()
	rim.name = "BasketRim"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.325
	torus.outer_radius = 0.375
	torus.rings = 16
	torus.ring_segments = 6
	rim.mesh = torus
	rim.material_override = MAT.dark_wood(Color(0.26, 0.15, 0.08))
	rim.position = Vector3(0.0, 0.005, 0.0)
	add_child(rim)


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.position.y = BASKET_TOP
	add_child(_visual)
	var model_path := FoodData.ingredient_model(ingredient_id)
	if not model_path.is_empty() and ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path)
		if packed != null:
			var model: Node3D = packed.instantiate()
			_strip_collisions(model)
			_visual.add_child(model)
			_fit_model(model)
			return
	var material := _food_material()
	for part in _procedural_parts():
		var item: Dictionary = part
		var instance := MeshInstance3D.new()
		instance.mesh = item["mesh"] as Mesh
		instance.material_override = material
		instance.position = item["offset"] as Vector3
		instance.rotation = item["rotation"] as Vector3
		_visual.add_child(instance)


## 程序化外观。先按 id 给能认出来的轮廓，认不出的再退回 shape 归类。
## 所有部件都从筐口（y = 0）往上长，不要再写负的 y。
func _procedural_parts() -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	match ingredient_id:
		"corn":
			parts.append(_part(_sphere_mesh(0.098, 0.34), Vector3(0.0, 0.18, 0.0), Vector3.ZERO))
			parts.append(_part(_box_mesh(Vector3(0.055, 0.30, 0.02)), Vector3(0.088, 0.15, 0.02), Vector3(0.0, 0.0, 0.10)))
			parts.append(_part(_box_mesh(Vector3(0.055, 0.30, 0.02)), Vector3(-0.088, 0.15, -0.02), Vector3(0.0, 0.0, -0.10)))
			parts.append(_part(_box_mesh(Vector3(0.045, 0.26, 0.02)), Vector3(0.0, 0.14, -0.085), Vector3(0.0, 0.35, 0.0)))
			parts.append(_part(_cylinder_mesh(0.010, 0.09), Vector3(0.0, 0.39, 0.01), Vector3.ZERO))
		"tomato":
			parts.append(_part(_sphere_mesh(0.155, 0.28), Vector3(0.0, 0.14, 0.0), Vector3.ZERO))
			parts.append(_part(_cylinder_mesh(0.018, 0.05), Vector3(0.0, 0.30, 0.0), Vector3.ZERO))
			for i in 3:
				var angle := TAU * float(i) / 3.0
				parts.append(_part(_box_mesh(Vector3(0.10, 0.012, 0.045)),
						Vector3(cos(angle) * 0.055, 0.295, sin(angle) * 0.055),
						Vector3(0.0, angle, 0.0)))
		"egg":
			parts.append(_part(_sphere_mesh(0.125, 0.32), Vector3(-0.03, 0.16, 0.0), Vector3.ZERO))
			parts.append(_part(_sphere_mesh(0.112, 0.28), Vector3(0.135, 0.14, 0.05), Vector3(0.0, 0.0, 0.42)))
		"potato":
			parts.append(_part(_sphere_mesh(0.165, 0.24), Vector3(0.0, 0.12, 0.0), Vector3(0.0, 0.5, 0.0)))
			parts.append(_part(_sphere_mesh(0.048, 0.05), Vector3(0.115, 0.20, 0.055), Vector3.ZERO))
			parts.append(_part(_sphere_mesh(0.040, 0.042), Vector3(-0.095, 0.10, 0.105), Vector3.ZERO))
		"bread":
			parts.append(_part(_box_mesh(Vector3(0.36, 0.07, 0.24)), Vector3(0.0, 0.035, 0.0), Vector3.ZERO))
			parts.append(_part(_sphere_mesh(0.20, 0.26), Vector3(0.0, 0.15, 0.0), Vector3.ZERO))
			parts.append(_part(_box_mesh(Vector3(0.28, 0.014, 0.035)), Vector3(0.0, 0.27, 0.0), Vector3(0.22, 0.0, 0.0)))
		"cheese":
			# PrismMesh 默认是左右对称的三角柱，left_to_right 压到 0.12 才像切下来的斜角楔
			var wedge := PrismMesh.new()
			wedge.size = Vector3(0.34, 0.28, 0.28)
			wedge.left_to_right = 0.12
			parts.append(_part(wedge, Vector3(0.0, 0.14, 0.0), Vector3(0.0, 0.60, 0.0)))
			parts.append(_part(_box_mesh(Vector3(0.30, 0.030, 0.25)), Vector3(0.0, 0.015, 0.0), Vector3(0.0, 0.60, 0.0)))
		"mutton":
			parts.append(_part(_sphere_mesh(0.175, 0.24), Vector3(-0.03, 0.12, 0.0), Vector3.ZERO))
			parts.append(_part(_sphere_mesh(0.125, 0.20), Vector3(0.11, 0.10, 0.05), Vector3.ZERO))
			parts.append(_part(_cylinder_mesh(0.028, 0.30), Vector3(0.17, 0.17, -0.02), Vector3(0.0, 0.0, 1.02)))
		"rice":
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(ingredient_id)
			for i in 14:
				var angle := rng.randf() * TAU
				var r := 0.06 + rng.randf() * 0.17
				parts.append(_part(_box_mesh(Vector3(0.075, 0.028, 0.032)),
						Vector3(cos(angle) * r, 0.014 + rng.randf() * 0.075, sin(angle) * r),
						Vector3(0.0, rng.randf() * TAU, rng.randf_range(-0.3, 0.3))))
		"berry":
			for i in 4:
				var angle := TAU * float(i) / 4.0 + 0.6
				parts.append(_part(_sphere_mesh(0.072, 0.072),
						Vector3(cos(angle) * 0.075, 0.06 + 0.045 * float(i % 2), sin(angle) * 0.075),
						Vector3.ZERO))
			parts.append(_part(_box_mesh(Vector3(0.085, 0.010, 0.045)), Vector3(0.02, 0.20, 0.01), Vector3(0.0, 0.7, 0.0)))
		"sausage":
			parts.append(_part(_cylinder_mesh(0.065, 0.36), Vector3(0.0, 0.075, 0.0), Vector3(0.0, 0.0, PI * 0.5)))
			for sx in [-0.115, 0.115]:
				parts.append(_part(_cylinder_mesh(0.070, 0.018), Vector3(float(sx), 0.075, 0.0), Vector3(0.0, 0.0, PI * 0.5)))
		"curry":
			parts.append(_part(_cylinder_mesh(0.115, 0.26), Vector3(0.0, 0.13, 0.0), Vector3.ZERO))
			parts.append(_part(_cylinder_mesh(0.118, 0.10), Vector3(0.0, 0.12, 0.0), Vector3.ZERO))
			parts.append(_part(_cylinder_mesh(0.122, 0.028), Vector3(0.0, 0.274, 0.0), Vector3.ZERO))
		"noodle":
			for i in 5:
				parts.append(_part(_cylinder_mesh(0.016, 0.34),
						Vector3(-0.07 + 0.035 * float(i), 0.17, 0.02 * float(i % 2) - 0.02),
						Vector3(0.04 * float(i - 2), 0.0, 0.0)))
		_:
			parts = _shape_parts()
	return parts


## 没写专属轮廓时的兜底：按 shape 归类，至少不要全是一个方块
func _shape_parts() -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	match FoodData.ingredient_shape(ingredient_id):
		"bar":
			parts.append(_part(_box_mesh(Vector3(0.34, 0.11, 0.22)), Vector3(0.0, 0.055, 0.0), Vector3.ZERO))
		"can":
			parts.append(_part(_cylinder_mesh(0.11, 0.26), Vector3(0.0, 0.13, 0.0), Vector3.ZERO))
			parts.append(_part(_cylinder_mesh(0.116, 0.03), Vector3(0.0, 0.275, 0.0), Vector3.ZERO))
		"crystals":
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(ingredient_id)
			for index in 5:
				var angle := TAU * float(index) / 5.0 + rng.randf() * 0.6
				var spread := 0.04 + rng.randf() * 0.10
				parts.append(_part(
						_cylinder_mesh(0.038, 0.10 + rng.randf() * 0.07),
						Vector3(cos(angle) * spread, 0.06, sin(angle) * spread),
						Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35))))
		"block":
			parts.append(_part(_box_mesh(Vector3(0.30, 0.17, 0.24)), Vector3(0.0, 0.085, 0.0), Vector3.ZERO))
			parts.append(_part(_box_mesh(Vector3(0.22, 0.10, 0.18)), Vector3(0.02, 0.20, 0.01), Vector3(0.0, 0.4, 0.0)))
		_:
			parts.append(_part(_box_mesh(Vector3(0.30, 0.20, 0.26)), Vector3(0.0, 0.10, 0.0), Vector3.ZERO))
	return parts


func _part(mesh: Mesh, offset: Vector3, rotation: Vector3) -> Dictionary:
	return {"mesh": mesh, "offset": offset, "rotation": rotation}


func _box_mesh(size: Vector3) -> Mesh:
	var box := BoxMesh.new()
	box.size = size
	return box


func _cylinder_mesh(radius: float, height: float) -> Mesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 8
	return cylinder


func _sphere_mesh(radius: float, height: float) -> Mesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = maxf(height, radius)
	sphere.radial_segments = 12
	sphere.rings = 6
	return sphere


func _prism_mesh(size: Vector3) -> Mesh:
	var prism := PrismMesh.new()
	prism.size = size
	return prism


func _food_material() -> StandardMaterial3D:
	var color := FoodData.ingredient_color(ingredient_id)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.28
	mat.roughness = 0.65
	return mat


## 筐底一圈柔光：原来是一圈亮环加在悬空的物体下面，现在压扁、调暗、贴到筐底，
## 读法是「这儿有个能捡的」，不再是「天上掉下来的东西」。
func _build_ring() -> void:
	var ring := MeshInstance3D.new()
	ring.name = "GroundGlow"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.36
	torus.outer_radius = 0.44
	torus.rings = 20
	torus.ring_segments = 6
	ring.mesh = torus
	var color := FoodData.ingredient_color(ingredient_id)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(color.r, color.g, color.b, 0.62)
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.emission_enabled = true
	_ring_mat.emission = color
	_ring_mat.emission_energy_multiplier = 0.95
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = _ring_mat
	ring.scale = Vector3(1.0, 0.12, 1.0)
	ring.position = Vector3(0.0, -0.108, 0.0)
	add_child(ring)


func _strip_collisions(model: Node) -> void:
	for child in model.find_children("*", "CollisionShape3D", true, false):
		child.queue_free()


func _fit_model(model: Node3D) -> void:
	var bounds := AABB()
	var found := false
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var instance := child as MeshInstance3D
		if instance == null:
			continue
		var local: AABB = instance.get_aabb()
		bounds = local if not found else bounds.merge(local)
		found = true
	if not found:
		return
	var largest := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	if largest > 0.01:
		model.scale = Vector3.ONE * (TARGET_SIZE / largest)
	model.position.y = 0.02

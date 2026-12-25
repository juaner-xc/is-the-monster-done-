extends Node3D
## 装填中的料理原型。只有杖在手上且有可发射弹药时才显示。
const REST := Vector3(0.032, 0.432, 0.005)
var _ice: Node3D
var _heat: Node3D
var _pizza: Node3D
var _tortilla: Node3D
var _shown := ""
var _phase := 0.0
var _appear := 0.0

func _ready() -> void:
	position = REST
	hide()

func show_ammo(id: String, delta: float) -> void:
	if id not in ["ice_shot", FoodData.HEAT_SHOT, "dish_pizza", "dish_corn_tortilla"]:
		_shown = ""
		hide()
		return
	if id != _shown:
		_shown = id
		_appear = 0.0
		if id == "ice_shot" and _ice == null:
			_ice = _build_ice()
		if id == FoodData.HEAT_SHOT and _heat == null:
			_heat = _build_heat()
		if id == "dish_pizza" and _pizza == null:
			_pizza = _build_pizza()
		if id == "dish_corn_tortilla" and _tortilla == null:
			_tortilla = _build_tortilla()
		if _ice != null:
			_ice.visible = id == "ice_shot"
		if _heat != null:
			_heat.visible = id == FoodData.HEAT_SHOT
		if _pizza != null:
			_pizza.visible = id == "dish_pizza"
		if _tortilla != null:
			_tortilla.visible = id == "dish_corn_tortilla"
		show()
	_appear = minf(1.0, _appear + delta * 8.0)
	_phase += delta
	position = REST + Vector3.UP * sin(_phase * 2.7) * 0.016
	rotation.y = _phase * 0.85
	scale = Vector3.ONE * maxf(0.15, smoothstep(0.0, 1.0, _appear))

func _build_ice() -> Node3D:
	# The loaded slush is a round ammunition orb, not the lance flight VFX.
	var root := Node3D.new()
	root.name = "IceSlushPrototype"
	add_child(root)
	var sphere := SphereMesh.new()
	sphere.radius = 0.085
	sphere.height = sphere.radius * 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	var orb := _mesh(root, sphere, Vector3.ZERO, Color("a9e9ff"), 0.32)
	orb.name = "SlushBall"
	var ice_mat := orb.material_override as StandardMaterial3D
	ice_mat.roughness = 0.3
	ice_mat.metallic = 0.15
	# Small flush frost crystals give the orb a slushy texture without a pointed silhouette.
	var fleck := SphereMesh.new()
	fleck.radius = 0.014
	fleck.height = 0.028
	fleck.radial_segments = 8
	fleck.rings = 4
	for i in range(14):
		var y := 1.0 - 2.0 * (float(i) + 0.5) / 14.0
		var theta := float(i) * 2.39996323
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var at := Vector3(cos(theta) * r, y, sin(theta) * r) * 0.073
		_mesh(root, fleck, at, Color("e0f8ff") if i % 2 == 0 else Color("69c5f2"), 0.18)
	return root

func _build_heat() -> Node3D:
	var root := Node3D.new()
	root.name = "HeatShotPrototype"
	add_child(root)
	var sphere := SphereMesh.new()
	sphere.radius = 0.065
	sphere.height = 0.13
	sphere.radial_segments = 12
	sphere.rings = 6
	_mesh(root, sphere, Vector3.ZERO, Color("ffb23f"), 0.75)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.064
	ring.outer_radius = 0.078
	ring.rings = 16
	ring.ring_segments = 6
	_mesh(root, ring, Vector3.ZERO, Color("ffd68e"), 0.45).rotation.x = 0.72
	return root

func _build_pizza() -> Node3D:
	var root := Node3D.new()
	root.name = "PizzaPrototype"
	add_child(root)
	var crust := CylinderMesh.new()
	crust.top_radius = 0.105
	crust.bottom_radius = 0.098
	crust.height = 0.034
	_mesh(root, crust, Vector3.ZERO, Color("d88a36"), 0.2)
	var cheese := CylinderMesh.new()
	cheese.top_radius = 0.091
	cheese.bottom_radius = 0.091
	cheese.height = 0.012
	_mesh(root, cheese, Vector3.UP * 0.019, Color("ffdc69"), 0.45)
	var topping := CylinderMesh.new()
	topping.top_radius = 0.018
	topping.bottom_radius = 0.018
	topping.height = 0.009
	for i in 5:
		var angle := TAU * float(i) / 5.0
		_mesh(root, topping, Vector3(cos(angle) * 0.055, 0.031, sin(angle) * 0.055), Color("c85230"), 0.15)
	return root


func _build_tortilla() -> Node3D:
	var root := Node3D.new()
	root.name = "TortillaPrototype"
	add_child(root)
	var disk := CylinderMesh.new()
	disk.top_radius = 0.09
	disk.bottom_radius = 0.09
	disk.height = 0.015
	_mesh(root, disk, Vector3.ZERO, Color("edc66b"), 0.35)
	return root


func _mesh(parent: Node3D, shape: Mesh, at: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = shape
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.66
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = glow
	model.material_override = material
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(model)
	model.position = at
	return model

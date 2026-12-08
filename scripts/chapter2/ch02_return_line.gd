extends Node3D
## 火山工坊的可交互道具。模型沿用工坊的铁、铜和深色木材。
const MAT := preload("res://scripts/chapter2/ch02_materials.gd")
const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")

class Point extends Node3D:
	var interact_range := 2.2
	var prompt: Callable
	var action: Callable

	func _ready() -> void:
		add_to_group("interactable")

	func get_prompt() -> String:
		return String(prompt.call())

	func interact(_who: Node) -> void:
		action.call()


var _cart: Node3D
var _page: Node3D
var _lever: Node3D
var _lamp: MeshInstance3D
var _tongues: Node3D
var _cart_point: Point
var _switch_point: Point
var _notice: Callable
var _verified := false
var _moving := false
var _start := Vector3(0.0, 0.09, 2.3)
var _end := Vector3(0.0, 0.09, -1.8)


static func point(root: Node3D, node_name: String, at: Vector3, prompt: Callable, action: Callable) -> Point:
	var target := Point.new()
	target.name = node_name
	target.position = at
	target.prompt = prompt
	target.action = action
	root.add_child(target)
	return target


static func box(root: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(root, mesh, at, material)


static func cylinder(root: Node3D, radius: float, height: float, at: Vector3, material: Material,
		segments := 24) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	return part(root, mesh, at, material)


static func part(root: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	root.add_child(instance)
	return instance


static func rod(root: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var instance := cylinder(root, radius, a.distance_to(b), (a + b) * 0.5, material, 12)
	instance.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	return instance


static func wrench(root: Node3D) -> void:
	var steel := MAT.iron(Color("797d79"))
	var edge := MAT.iron(Color("343736"))
	box(root, Vector3(0.40, 0.033, 0.055), Vector3(-0.04, 0, 0), steel)
	box(root, Vector3(0.25, 0.037, 0.026), Vector3(-0.04, 0.005, 0), edge)
	cylinder(root, 0.079, 0.045, Vector3(0.18, 0, 0), steel, 12)
	for side in [-1.0, 1.0]:
		var jaw := box(root, Vector3(0.10, 0.047, 0.041),
				Vector3(0.244, 0, side * 0.060), steel)
		jaw.rotation.y = side * 0.21
	cylinder(root, 0.058, 0.043, Vector3(-0.26, 0, 0), steel, 12)


static func furnace_door(root: Node3D) -> void:
	var iron := MAT.iron(Color("48403a"))
	var brass := MAT.brass(Color("a27446"))
	var plate := cylinder(root, 0.24, 0.056, Vector3.ZERO, iron, 32)
	plate.name = "CastIronDoor"
	var rim := TorusMesh.new()
	rim.inner_radius = 0.205
	rim.outer_radius = 0.247
	part(root, rim, Vector3(0, 0.019, 0), brass)
	for i in 8:
		var angle := TAU * i / 8.0
		cylinder(root, 0.019, 0.024, Vector3(cos(angle) * 0.19, 0.043, sin(angle) * 0.19), brass, 6)
	for side in [-1.0, 1.0]:
		cylinder(root, 0.027, 0.046, Vector3(side * 0.080, 0.060, 0), iron, 12)
	rod(root, Vector3(-0.08, 0.086, 0), Vector3(0.08, 0.086, 0), 0.025, brass)
	box(root, Vector3(0.11, 0.037, 0.09), Vector3(-0.24, 0, 0), iron)


static func paper(root: Node3D, at: Vector3, gold: bool) -> Node3D:
	var leaf := Node3D.new()
	leaf.position = at
	root.add_child(leaf)
	var parchment := StandardMaterial3D.new()
	parchment.albedo_color = Color("e6c78c")
	parchment.roughness = 0.92
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color("654732")
	ink.roughness = 1.0
	var trim := MAT.brass(Color("bf9054")) if gold else ink
	box(leaf, Vector3(0.32, 0.012, 0.42), Vector3.ZERO, parchment)
	for side in [-1.0, 1.0]:
		box(leaf, Vector3(0.01, 0.004, 0.38), Vector3(side * 0.14, 0.007, 0), trim)
		box(leaf, Vector3(0.28, 0.004, 0.01), Vector3(0, 0.007, side * 0.19), trim)
	for i in 5:
		box(leaf, Vector3(0.20 - i * 0.018, 0.003, 0.008), Vector3(-0.019, 0.008, -0.12 + i * 0.045), ink)
	cylinder(leaf, 0.028, 0.012, Vector3(0.083, 0.01, 0.125), MAT.iron(Color("9d4932")), 16)
	return leaf


func setup(notice: Callable) -> void:
	_notice = notice
	_build_track()
	_build_cart()
	_build_switch()
	_verified = Ch02State.has("ch02.return_line_verified")
	if _verified:
		_cart.position = _end
		_lever.rotation.x = -0.58
		_tongues.rotation.y = 0.0
		_light_signal(true)
	_page.visible = not Ch02State.has("player_has_golden_fragment")
	_cart_point = point(_cart, "InspectReturnCart", Vector3(0, 0.65, 0), _cart_prompt, _inspect_cart)
	_switch_point = point(self, "ThrowReturnSwitch", Vector3(1.25, 0.65, 0.95), _switch_prompt, _throw_switch)
	set_process(true)


func _process(_delta: float) -> void:
	var open := Ch02State.has("ch02.boss_down")
	visible = open
	for target in [_cart_point, _switch_point]:
		if open and not target.is_in_group("interactable"):
			target.add_to_group("interactable")
		elif not open and target.is_in_group("interactable"):
			target.remove_from_group("interactable")


func _cart_prompt() -> String:
	return "按 [F] 检查返程空车" if not Ch02State.has("player_has_golden_fragment") else "按 [F] 查看空车的槽印"


func _inspect_cart() -> void:
	if not Ch02State.has("ch02.after_choice") and not Ch02State.has("player_has_golden_fragment"):
		var cave := get_tree().current_scene
		var hub: Node = cave.get("workshop_hub") if cave != null else null
		if hub != null and not hub.has_node("AfterBossChoice"):
			hub.call("_ask_after_boss")
		return
	if Ch02State.has("player_has_golden_fragment"):
		AUDIO.play_3d(self, "plate_clink", _cart.global_position + Vector3(0, 0.3, 0), -12.0, 12.0)
		_notice.call("黄铜槽口刻着「返程」，轮缘上留着一道灰白石粉。去程栏有一人跟车，回程栏只盖了空车印。")
		return
	Ch02State.set_flag("ch02.got_page", true)
	Ch02State.set_flag("player_has_golden_fragment", true)
	_page.hide()
	AUDIO.play_3d(self, "bell", _cart.global_position, -13.0, 12.0)
	# 车底夹着的那页金边配方被抽出来
	AUDIO.play_3d(self, "paper_take", _cart.global_position + Vector3(0, 0.25, 0), -11.0, 14.0)
	_notice.call("卡槽刻着「返程」。只有车回来了。车底还夹着一页金边配方。")


func _switch_prompt() -> String:
	return "按 [F] 查看返程道岔" if _verified else "按 [F] 扳动返程道岔"


func _throw_switch() -> void:
	if _moving:
		return
	if _verified:
		_notice.call("车轮和岩壁下的旧车辙吻合。")
		return
	if not Ch02State.has("player_has_golden_fragment"):
		_notice.call("先检查空车，确认它是哪条线退回来的。")
		return
	if Ch02State.has("ch02.helped_after") and not Ch02State.has("ch02.fuel_delivered"):
		_notice.call("先回备用小厨房接上答应陶陶的应急燃料。")
		return
	_moving = true
	# 道岔比关喷气阀更闷、更重：同一条棘轮降调用，别让玩家以为自己又关了个阀
	AUDIO.play_3d(self, "valve_turn", _lever.global_position, -8.0, 18.0, 0.82)
	# 尖轨砸到直股上，再扬手推车
	AUDIO.play_3d(self, "clank", _lever.global_position + Vector3(0, -0.2, 0), -14.0, 14.0, 1.35)
	var tween := create_tween().set_parallel()
	tween.tween_property(_lever, "rotation:x", -0.58, 0.42).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(_tongues, "rotation:y", 0.0, 0.42)
	tween.tween_property(_cart, "position", _end, 2.05).set_delay(0.48).set_trans(Tween.TRANS_SINE)
	for wheel in _cart.find_children("Wheel*", "Node3D", false, false):
		tween.tween_property(wheel, "rotation:x", -15.45, 2.05).set_delay(0.48)
	# 车轮压上旧轨：位移 0.48s 后起步，声音跟着一起走，别提前响
	get_tree().create_timer(0.48).timeout.connect(func() -> void:
		AUDIO.play_3d(self, "cart_roll", _cart.global_position, -11.0, 24.0))
	await tween.finished
	Ch02State.set_flag("ch02.return_line_verified", true)
	_verified = true
	_moving = false
	_light_signal(true)
	AUDIO.play_3d(self, "clank", _cart.global_position, -9.0, 20.0)
	_notice.call("道岔切到旧线。车轮正好压在岩壁下的车辙上。")


func _light_signal(open: bool) -> void:
	var color := Color("75bf9c") if open else Color("dd8844")
	var material := MAT.iron(color)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.9
	_lamp.material_override = material


func _build_track() -> void:
	var steel := MAT.iron(Color("6b625b"))
	var wood := MAT.wood(Color("49342c"))
	for i in 9:
		box(self, Vector3(1.48, 0.09, 0.23), Vector3(0, 0.005, -2.7 + i * 0.73), wood)
		for side in [-1.0, 1.0]:
			cylinder(self, 0.032, 0.035, Vector3(side * 0.62, 0.059, -2.7 + i * 0.73), steel, 6)
	for side in [-1.0, 1.0]:
		box(self, Vector3(0.11, 0.085, 6.2), Vector3(side * 0.52, 0.07, 0.18), steel)
	# 断开的支线从尖轨分出，直股指向岩壁。
	for side in [-1.0, 1.0]:
		var spur := box(self, Vector3(0.10, 0.08, 2.70),
			Vector3(side * 0.52 + 0.53, 0.072, -1.16), steel)
		spur.rotation.y = -0.40
		box(self, Vector3(0.14, 0.19, 0.16), Vector3(side * 0.52 + 1.02, 0.12, -2.35), steel)
	_tongues = Node3D.new()
	_tongues.rotation.y = -0.24
	_tongues.position = Vector3(0, 0.12, 0.14)
	add_child(_tongues)
	for side in [-1.0, 1.0]:
		box(_tongues, Vector3(0.055, 0.065, 1.9), Vector3(side * 0.42, 0, -0.65), steel)
	box(_tongues, Vector3(1.05, 0.05, 0.09), Vector3(0, 0.005, 0.21), steel)


func _build_cart() -> void:
	var steel := MAT.iron(Color("49413b"))
	var brass := MAT.brass(Color("aa8053"))
	var wood := MAT.wood(Color("684331"))
	_cart = Node3D.new()
	_cart.name = "ReturnCart"
	_cart.position = _start
	add_child(_cart)
	box(_cart, Vector3(1.04, 0.14, 1.43), Vector3(0, 0.34, 0), steel)
	for i in 5:
		box(_cart, Vector3(0.195, 0.075, 1.40), Vector3(-0.40 + i * 0.20, 0.45, 0), wood)
	for side in [-1.0, 1.0]:
		for i in 3:
			var side_plank := box(_cart, Vector3(0.065, 0.18, 1.49),
					Vector3(side * (0.52 + i * 0.026), 0.52 + i * 0.16, 0), wood)
			side_plank.rotation.z = -side * 0.17
		box(_cart, Vector3(0.09, 0.07, 1.52), Vector3(side * 0.59, 0.92, 0), brass)
		for z in [-0.56, 0.0, 0.56]:
			var brace := box(_cart, Vector3(0.078, 0.48, 0.085), Vector3(side * 0.577, 0.68, z), steel)
			brace.rotation.z = -side * 0.16
			cylinder(_cart, 0.032, 0.025, Vector3(side * 0.62, 0.83, z), brass, 8).rotation.z = PI * 0.5
	for z in [-0.70, 0.70]:
		box(_cart, Vector3(1.05, 0.46, 0.095), Vector3(0, 0.68, z), wood)
		box(_cart, Vector3(1.15, 0.075, 0.11), Vector3(0, 0.91, z), brass)
		box(_cart, Vector3(0.19, 0.13, 0.19), Vector3(0, 0.31, z * 1.22), steel)
		rod(_cart, Vector3(-0.63, 0.22, z * 0.72), Vector3(0.63, 0.22, z * 0.72), 0.058, steel)
		for side in [-1.0, 1.0]:
			var wheel := Node3D.new()
			wheel.name = "Wheel_%d_%d" % [int(side * 2), int(z * 10)]
			wheel.position = Vector3(side * 0.53, 0.24, z * 0.72)
			_cart.add_child(wheel)
			cylinder(wheel, 0.265, 0.14, Vector3.ZERO, steel).rotation.z = PI * 0.5
			cylinder(wheel, 0.19, 0.15, Vector3.ZERO, brass).rotation.z = PI * 0.5
			cylinder(wheel, 0.07, 0.19, Vector3.ZERO, steel, 8).rotation.z = PI * 0.5
			for i in 6:
				var angle := TAU * i / 6.0
				cylinder(wheel, 0.023, 0.021,
						Vector3(side * 0.079, 0.136 * cos(angle), 0.136 * sin(angle)), steel, 6).rotation.z = PI * 0.5
	var plate := box(_cart, Vector3(0.50, 0.18, 0.03), Vector3(0, 0.68, 0.76), brass)
	var label := Label3D.new()
	label.text = "返程"
	label.font_size = 48
	label.pixel_size = 0.0021
	label.modulate = Color("261c16")
	label.outline_size = 0
	label.position.z = 0.019
	plate.add_child(label)
	_page = paper(_cart, Vector3(0.22, 0.50, 0.15), true)
	_page.rotation.y = -0.26


func _build_switch() -> void:
	var steel := MAT.iron(Color("49413b"))
	var brass := MAT.brass(Color("b08354"))
	box(self, Vector3(0.66, 0.16, 0.84), Vector3(1.23, 0.08, 0.95), steel)
	cylinder(self, 0.23, 0.17, Vector3(1.23, 0.23, 0.95), brass)
	for x in [1.00, 1.46]:
		for z in [0.65, 1.25]:
			cylinder(self, 0.044, 0.036, Vector3(x, 0.17, z), brass, 6)
	_lever = Node3D.new()
	_lever.position = Vector3(1.23, 0.29, 0.95)
	_lever.rotation.x = 0.57
	add_child(_lever)
	rod(_lever, Vector3.ZERO, Vector3(0, 0.68, 0), 0.055, steel)
	rod(_lever, Vector3(-0.17, 0.69, 0), Vector3(0.17, 0.69, 0), 0.077, brass)
	rod(self, Vector3(1.2, 0.20, 0.92), Vector3(0.42, 0.14, 0.34), 0.04, steel)
	cylinder(self, 0.09, 0.48, Vector3(1.57, 0.25, 0.61), steel)
	cylinder(self, 0.145, 0.14, Vector3(1.57, 0.53, 0.61), brass)
	_lamp = cylinder(self, 0.10, 0.17, Vector3(1.57, 0.68, 0.61), brass, 12)
	cylinder(self, 0.13, 0.04, Vector3(1.57, 0.79, 0.61), brass)
	_light_signal(false)


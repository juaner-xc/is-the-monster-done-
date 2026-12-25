class_name Ch02Elevator
extends Node3D
## 高层 · 升降平台
##
## 新流程：升降台本身只是「往上走一段」，上去之后是封死的旧闸门，
## 真正的出口是升降台后面那道岩缝（`scripts/chapter2/ch02_rift.gd`，由 Ch02Blocks 摆在场边）。
##  - 初始 Collision 阻挡，不可交互
##  - 击败千席宴炉 Boss 之后脚本解锁
##  - 解锁后按 F 只是乘它上下一次，给玩家「上面没有路」这个信息

const CHAPTER3_SCENE := "res://scenes/final_banquet_hall.tscn"
const PROP_SCRIPT := preload("res://scripts/chapter2/ch02_prop.gd")

## 压力表刻度（0° 朝正上，正角度偏右/顺时针）：
## 绿区 -58°~-22°，黄区 -22°~10°，红区 10°~52°。
## 锁着时表针顶在红区 46°，主炉停下后落回 -32°。
const GAUGE_LOCKED_DEG := 46.0
const GAUGE_REST_DEG := -42.0
const GAUGE_GREEN_FROM := -58.0
const GAUGE_GREEN_TO := -22.0
const GAUGE_AMBER_FROM := -22.0
const GAUGE_AMBER_TO := 10.0
const GAUGE_RED_FROM := 10.0
const GAUGE_RED_TO := 52.0

var _barrier: StaticBody3D
var _lamps: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _unlocked := false
var _riding := false
var _needle_deg := GAUGE_LOCKED_DEG
var _needle_pivot: Node3D
var _gauge_prop: Node
var _gauge_time := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("ch02_elevator")
	_build()
	_refresh()


func _build() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.26, 0.24, 0.23)
	metal.metallic = 0.55
	metal.roughness = 0.45

	# 台面
	var plate := MeshInstance3D.new()
	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(4.4, 0.3, 4.4)
	plate.mesh = plate_mesh
	plate.position = Vector3(0, 0.15, 0)
	plate.material_override = metal
	add_child(plate)

	var plate_body := StaticBody3D.new()
	var plate_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.4, 0.3, 4.4)
	plate_shape.shape = box
	plate_body.add_child(plate_shape)
	add_child(plate_body)

	# 四周的护栏柱
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var post := MeshInstance3D.new()
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(0.14, 0.9, 0.14)
		post.mesh = post_mesh
		post.position = Vector3(corner.x * 2.0, 0.75, corner.y * 2.0)
		post.material_override = metal
		add_child(post)

	# 挡住去路的闸门：解锁前是实心碰撞体
	_barrier = StaticBody3D.new()
	_barrier.name = "Barrier"
	var shutter := MeshInstance3D.new()
	var shutter_mesh := BoxMesh.new()
	shutter_mesh.size = Vector3(4.6, 3.2, 0.4)
	shutter.mesh = shutter_mesh
	shutter.position = Vector3(0, 1.9, -2.3)
	var shutter_mat := StandardMaterial3D.new()
	shutter_mat.albedo_color = Color(0.34, 0.32, 0.30)
	shutter_mat.metallic = 0.4
	shutter_mat.roughness = 0.6
	shutter.material_override = shutter_mat
	_barrier.add_child(shutter)
	var shutter_shape := CollisionShape3D.new()
	var shutter_box := BoxShape3D.new()
	shutter_box.size = Vector3(4.6, 3.2, 0.4)
	shutter_shape.shape = shutter_box
	shutter_shape.position = Vector3(0, 1.9, -2.3)
	_barrier.add_child(shutter_shape)
	add_child(_barrier)

	# 指示灯：锁着是红的，开了是绿的
	for i in 2:
		var lamp := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.12
		sphere.height = 0.24
		lamp.mesh = sphere
		lamp.position = Vector3(-0.9 + 1.8 * float(i), 3.6, -2.3)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.6, 0.12, 0.1)
		mat.emission_enabled = true
		mat.emission = Color(0.9, 0.15, 0.1)
		mat.emission_energy_multiplier = 1.6
		lamp.material_override = mat
		add_child(lamp)
		_lamps.append(lamp)

	_light = OmniLight3D.new()
	_light.position = Vector3(0, 3.0, 0)
	_light.light_color = Color(1.0, 0.4, 0.3)
	_light.light_energy = 1.4
	_light.omni_range = 9.0
	add_child(_light)

	_build_gauge()


## 升降台旁的压力表：主炉还在抽热时表针顶在红区尽头，锁扣就松不开。
## 位置在闸门左前方，表盘朝 Boss 场心，玩家从场地中间过来第一眼就能看见。
func _build_gauge() -> void:
	var gauge := Node3D.new()
	gauge.name = "ElevatorGauge"
	gauge.position = Vector3(-2.7, 0.0, -1.7)
	# 升降台在 Boss 场东南角：朝场心就是朝局部 (-12, 0, -6) 方向
	gauge.rotation.y = atan2(-12.0, -6.0)
	add_child(gauge)

	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.56, 0.43, 0.18)
	brass.metallic = 0.55
	brass.roughness = 0.38
	brass.emission_enabled = true
	brass.emission = Color(0.35, 0.25, 0.08)
	brass.emission_energy_multiplier = 0.25

	var dark_metal := StandardMaterial3D.new()
	dark_metal.albedo_color = Color(0.24, 0.22, 0.2)
	dark_metal.metallic = 0.45
	dark_metal.roughness = 0.55

	# 立柱与底座
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.065
	post_mesh.bottom_radius = 0.08
	post_mesh.height = 1.5
	var post := MeshInstance3D.new()
	post.name = "GaugePost"
	post.mesh = post_mesh
	post.position = Vector3(0, 0.75, -0.04)
	post.material_override = dark_metal
	gauge.add_child(post)
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.26
	base_mesh.bottom_radius = 0.32
	base_mesh.height = 0.08
	var base := MeshInstance3D.new()
	base.mesh = base_mesh
	base.position = Vector3(0, 0.04, -0.04)
	base.material_override = dark_metal
	gauge.add_child(base)

	var dial_y := 1.84
	# 表壳 + 表盘面（自发光，暗场里不用靠灯照）
	var case_mesh := CylinderMesh.new()
	case_mesh.top_radius = 0.47
	case_mesh.bottom_radius = 0.47
	case_mesh.height = 0.14
	var case_node := MeshInstance3D.new()
	case_node.name = "GaugeCase"
	case_node.mesh = case_mesh
	case_node.rotation.x = PI * 0.5
	case_node.position = Vector3(0, dial_y, -0.02)
	case_node.material_override = dark_metal
	gauge.add_child(case_node)

	var face_mat := StandardMaterial3D.new()
	face_mat.albedo_color = Color(0.86, 0.8, 0.64)
	face_mat.roughness = 0.75
	face_mat.emission_enabled = true
	face_mat.emission = Color(0.55, 0.5, 0.38)
	face_mat.emission_energy_multiplier = 0.42
	var face_mesh := CylinderMesh.new()
	face_mesh.top_radius = 0.4
	face_mesh.bottom_radius = 0.4
	face_mesh.height = 0.03
	face_mesh.radial_segments = 32
	var face := MeshInstance3D.new()
	face.mesh = face_mesh
	face.rotation.x = PI * 0.5
	face.position = Vector3(0, dial_y, 0.06)
	face.material_override = face_mat
	gauge.add_child(face)

	# 黄铜外圈
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 0.39
	rim_mesh.outer_radius = 0.47
	rim_mesh.rings = 28
	rim_mesh.ring_segments = 8
	var rim := MeshInstance3D.new()
	rim.mesh = rim_mesh
	rim.rotation.x = PI * 0.5
	rim.position = Vector3(0, dial_y, 0.075)
	rim.material_override = brass
	gauge.add_child(rim)

	# 绿 / 黄 / 红三段刻度弧
	var zones := [
		[GAUGE_GREEN_FROM, GAUGE_GREEN_TO, Color(0.16, 0.55, 0.26), 0.3],
		[GAUGE_AMBER_FROM, GAUGE_AMBER_TO, Color(0.85, 0.6, 0.12), 0.42],
		[GAUGE_RED_FROM, GAUGE_RED_TO, Color(0.92, 0.14, 0.1), 0.75],
	]
	for zone in zones:
		var from_deg := float(zone[0])
		var to_deg := float(zone[1])
		var color: Color = zone[2]
		var energy := float(zone[3])
		var zone_mat := StandardMaterial3D.new()
		zone_mat.albedo_color = color
		zone_mat.roughness = 0.6
		zone_mat.emission_enabled = true
		zone_mat.emission = color
		zone_mat.emission_energy_multiplier = energy
		var segs := maxi(1, int(ceil((to_deg - from_deg) / 7.0)))
		for s in segs:
			var a0 := deg_to_rad(lerpf(from_deg, to_deg, float(s) / float(segs)))
			var a1 := deg_to_rad(lerpf(from_deg, to_deg, float(s + 1) / float(segs)))
			var am := (a0 + a1) * 0.5
			var arc_radius := 0.27
			var seg_len := arc_radius * (a1 - a0) + 0.008
			var bar := BoxMesh.new()
			bar.size = Vector3(seg_len, 0.06, 0.02)
			var bar_node := MeshInstance3D.new()
			bar_node.mesh = bar
			bar_node.material_override = zone_mat
			bar_node.position = Vector3(sin(am) * arc_radius, dial_y + cos(am) * arc_radius, 0.086)
			bar_node.rotation.z = -am
			gauge.add_child(bar_node)

	# 刻度短划：每 22° 一根，红区那几根用深红
	var tick_mat := StandardMaterial3D.new()
	tick_mat.albedo_color = Color(0.16, 0.12, 0.08)
	tick_mat.roughness = 0.8
	for tick_deg in [-58.0, -36.0, -14.0, 8.0, 30.0, 52.0]:
		var ta := deg_to_rad(tick_deg)
		var tick := BoxMesh.new()
		tick.size = Vector3(0.02, 0.07, 0.012)
		var tick_node := MeshInstance3D.new()
		tick_node.mesh = tick
		tick_node.material_override = tick_mat
		tick_node.position = Vector3(sin(ta) * 0.345, dial_y + cos(ta) * 0.345, 0.082)
		tick_node.rotation.z = -ta
		gauge.add_child(tick_node)

	# 指针：0° 朝上，rotation.z 取负角度就是顺时针偏右
	_needle_pivot = Node3D.new()
	_needle_pivot.name = "GaugeNeedle"
	_needle_pivot.position = Vector3(0, dial_y, 0.105)
	gauge.add_child(_needle_pivot)
	var needle_mat := StandardMaterial3D.new()
	needle_mat.albedo_color = Color(0.75, 0.08, 0.06)
	needle_mat.roughness = 0.5
	needle_mat.emission_enabled = true
	needle_mat.emission = Color(0.95, 0.1, 0.06)
	needle_mat.emission_energy_multiplier = 0.85
	var needle := BoxMesh.new()
	needle.size = Vector3(0.045, 0.36, 0.026)
	var needle_node := MeshInstance3D.new()
	needle_node.mesh = needle
	needle_node.position = Vector3(0, 0.13, 0)
	needle_node.material_override = needle_mat
	_needle_pivot.add_child(needle_node)
	var tail := BoxMesh.new()
	tail.size = Vector3(0.06, 0.1, 0.024)
	var tail_node := MeshInstance3D.new()
	tail_node.mesh = tail
	tail_node.position = Vector3(0, -0.09, 0)
	tail_node.material_override = needle_mat
	_needle_pivot.add_child(tail_node)
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.06
	cap_mesh.bottom_radius = 0.06
	cap_mesh.height = 0.05
	var cap := MeshInstance3D.new()
	cap.mesh = cap_mesh
	cap.rotation.x = PI * 0.5
	cap.position = Vector3(0, 0, 0.015)
	cap.material_override = brass
	_needle_pivot.add_child(cap)
	_needle_pivot.rotation.z = -deg_to_rad(_needle_deg)

	# 可查看：锁着与解锁后的文案不同，解锁时在 _unlock 里换 key
	_gauge_prop = PROP_SCRIPT.new()
	_gauge_prop.name = "Prop_elevator_gauge"
	_gauge_prop.set("prop_key", "elevator_gauge")
	_gauge_prop.set("prompt_text", "按 [F] 看看压力表")
	_gauge_prop.set("interact_range", 2.8)
	_gauge_prop.position = Vector3(0, dial_y, 0.2)
	gauge.add_child(_gauge_prop)


## 每帧看一眼：Boss 倒下后就解锁（不依赖外部调用，避免漏接）
func _process(delta: float) -> void:
	_gauge_time += delta
	if not _unlocked and _needle_pivot != null:
		# 锁着时表针顶在红区尽头，还在一阵一阵地抖
		_needle_deg = GAUGE_LOCKED_DEG + sin(_gauge_time * 9.0) * 2.0 \
				+ sin(_gauge_time * 23.0) * 0.8
	if _needle_pivot != null:
		_needle_pivot.rotation.z = -deg_to_rad(_needle_deg)
	if _unlocked or _riding:
		return
	if bool(Ch02State.get_flag("ch02.boss_down", false)):
		_unlock()


func _unlock() -> void:
	_unlocked = true
	_open_gauge()
	if _barrier != null:
		var tween := create_tween()
		tween.tween_property(_barrier, "position:y", _barrier.position.y + 3.4, 1.6) \
				.set_trans(Tween.TRANS_SINE)
		# 闸门升起来之后就别再挡人了
		await tween.finished
		if _barrier != null:
			_barrier.get_child(1).set("disabled", true)
	_set_open_lamps()


## 表针落回绿区，查看文本换成解锁后的那一版
func _open_gauge() -> void:
	if _gauge_prop != null and is_instance_valid(_gauge_prop):
		_gauge_prop.set("prop_key", "elevator_gauge_open")
		_gauge_prop.set("_seen", false)
	if _needle_pivot != null:
		var tween := create_tween()
		tween.tween_property(self, "_needle_deg", GAUGE_REST_DEG, 0.9) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_open_lamps() -> void:
	for lamp in _lamps:
		var material := lamp.material_override as StandardMaterial3D
		if material != null:
			material.albedo_color = Color(0.35, 0.85, 0.4)
			material.emission = Color(0.4, 1.0, 0.45)
	if _light != null:
		_light.light_color = Color(0.6, 1.0, 0.6)


func _refresh() -> void:
	if bool(Ch02State.get_flag("ch02.boss_down", false)):
		_unlocked = true
		if _barrier != null:
			_barrier.position.y += 3.4
		_needle_deg = GAUGE_REST_DEG
		if _needle_pivot != null:
			_needle_pivot.rotation.z = -deg_to_rad(_needle_deg)
		if _gauge_prop != null and is_instance_valid(_gauge_prop):
			_gauge_prop.set("prop_key", "elevator_gauge_open")
		_set_open_lamps()


func get_prompt() -> String:
	if not _unlocked:
		return "升降台锁着：主炉过载"
	if not Ch02State.has("ch02.farewell_done"):
		return "先与陶陶告别"
	return "按 [F] 乘升降台上去"


func interact(_who: Node) -> void:
	if _riding:
		return
	if not _unlocked:
		_announce("主炉过载，升降台锁死了。千席宴炉还在转，旁边压力表的针顶在红区。")
		return
	if not Ch02State.has("ch02.farewell_done"):
		_announce("先与陶陶告别。")
		return
	_ride()


func _ride() -> void:
	if Ch02State.has("ch02.elevator_used"):
		_announce("升降台已通电，前往岩壁裂隙。")
		return
	var hero := get_tree().get_first_node_in_group("player") as Node3D
	var rift := get_tree().get_first_node_in_group("ch02_rift") as Node3D
	if not is_instance_valid(hero) or not is_instance_valid(rift):
		return
	_riding = true
	add_to_group("ch02_transition_active")
	var old_mode := hero.process_mode
	hero.process_mode = Node.PROCESS_MODE_DISABLED
	hero.set("velocity", Vector3.ZERO)
	hero.global_position = global_position + Vector3.UP * 0.4
	var base := position
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var fade := ColorRect.new()
	fade.color = Color(0,0,0,0)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Ch02Audio.play_2d(self, "lift_motor", -10.0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "position", base + Vector3.UP * 2.6, 2.0)
	tween.tween_property(hero, "global_position", hero.global_position + Vector3.UP * 2.6, 2.0)
	tween.tween_property(fade, "color:a", 1.0, 0.8).set_delay(1.2)
	await tween.finished
	position = base
	var toward := global_position - rift.global_position
	toward.y = 0
	hero.global_position = rift.global_position + toward.normalized() * 2.2 + Vector3.UP * 0.2
	hero.reset_physics_interpolation()
	Ch02State.set_flag("ch02.elevator_used", true)
	var reveal := create_tween()
	reveal.tween_property(fade, "color:a", 0.0, 0.9)
	await reveal.finished
	layer.queue_free()
	hero.process_mode = old_mode
	_riding = false
	remove_from_group("ch02_transition_active")
	_announce("升降台抵达。前方就是通往终宴大厅的岩壁裂隙。")


func _announce(text: String) -> void:
	var host := get_parent()
	while host != null:
		if host.has_method("_notice"):
			host.call("_notice", text)
			return
		host = host.get_parent()

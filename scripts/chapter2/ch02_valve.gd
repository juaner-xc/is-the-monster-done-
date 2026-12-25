class_name Ch02Valve
extends Node3D
## 通用阀门：运输站的喷气阀、Boss 战的两个场边阀都用它。
## 普通阀按 F；Boss 侧阀由冰沙弹直接凝结关闭。

const MAT := preload("res://scripts/chapter2/ch02_materials.gd")
const EMBER := preload("res://scripts/chapter2/ch02_ember_vfx.gd")
const ICE_TARGET := preload("res://scripts/chapter2/ch02_valve_ice_target.gd")
const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")

signal turned

@export var interact_range := 2.8
@export var label := "喷气阀"
@export var accent := Color("e2701f")
## 普通剧情阀可设置互动窗口；Boss 冰沙弹阀不受此限制。
@export var gated := false

var window_open := false:
	set(value):
		window_open = value
		_sync_ice_target()
var closed := false
## 窗口外按下时把提示交给场景（Boss 场用它说「它还没开始抽热」）
var hint_target: Node
var block_reason: Callable
var rim_tint := Color.TRANSPARENT
var _ice_body: StaticBody3D
var _frost: Node3D
var _frost_tween: Tween
var frozen := false
var _ember_boss_valve := false
var _ice_active := true
var _ice_hint: Label3D
var _wheel: Node3D
var _spin_tween: Tween
var _light: OmniLight3D
var _indicator: MeshInstance3D
## 运输站分步指引：只有「当前该关的那个阀」亮红轮
var _hint_ring: MeshInstance3D
var _hint_tween: Tween
## 复位用的初始视觉：Boss 每一轮过载都要把「已关闭」的绿光/转轮恢复原样，
## 否则第二轮阀门看着还是关的，玩家不会再去扳。
var _indicator_base: Material
var _wheel_base_z := 0.0
var _light_base_color := Color(1.0, 0.55, 0.2)
var _light_base_energy := 1.0


func _ready() -> void:
	add_to_group("interactable")
	_build()
	set_process(false)


func get_prompt() -> String:
	if _ember_boss_valve:
		return "%s：已关闭" % label if closed else "用冰沙弹凝结 %s" % label
	if gated and not window_open:
		return "%s：现在还扳不动" % label
	if closed:
		return "%s：已关闭" % label
	if block_reason.is_valid():
		var reason := String(block_reason.call(get_tree().get_first_node_in_group("player")))
		if not reason.is_empty():
			return reason
	return "按 [F] 关闭 %s（冰晶已凝结）" % label if frozen else "按 [F] 关闭 %s" % label


func interact(who: Node) -> void:
	if _ember_boss_valve:
		return
	if closed:
		return
	if gated and not window_open:
		if is_instance_valid(hint_target) and hint_target.has_method("_announce"):
			hint_target.call("_announce", "它还没开始抽热。等管子里往回吸，再关侧阀。")
		return
	if block_reason.is_valid() and not String(block_reason.call(who)).is_empty():
		return
	if frozen:
		_break_frost()
	restore_closed()
	_spin()
	AUDIO.play_3d(self, "valve_turn", global_position, -9.0, 18.0)
	turned.emit()


func restore_closed(keep_frost := false) -> void:
	if not keep_frost:
		_clear_frost()
	closed = true
	_sync_ice_target()
	if _light != null:
		_light.light_color = Color(0.35, 1.0, 0.5)
		_light.light_energy = 0.9
	if _indicator != null:
		var ok := StandardMaterial3D.new()
		ok.albedo_color = Color(0.3, 0.9, 0.45)
		ok.emission_enabled = true
		ok.emission = Color(0.25, 0.85, 0.4)
		ok.emission_energy_multiplier = 1.8
		_indicator.material_override = ok

## 新一轮开始前把视觉状态也复位：灯回到橙色、转轮回到初始角度。
## `closed` 由调用方清；这里只管「看起来是不是还关着」。
func reset_visual() -> void:
	_clear_frost()
	closed = false
	_sync_ice_target()
	if _spin_tween != null and _spin_tween.is_valid():
		_spin_tween.kill()
		_spin_tween = null
	if _indicator != null and _indicator_base != null:
		_indicator.material_override = _indicator_base
	if _wheel != null:
		_wheel.rotation.z = _wheel_base_z
	if _light != null:
		_light.light_color = _light_base_color
		_light.light_energy = _light_base_energy


## 分步指引：地面红轮只亮在当前目标上，关掉一个再换下一个。
func set_step_hint(on: bool) -> void:
	if _hint_ring == null:
		return
	if on:
		if _hint_ring.visible:
			return
		_hint_ring.visible = true
		_hint_ring.scale = Vector3.ONE
		_hint_tween = create_tween().set_loops()
		_hint_tween.tween_property(_hint_ring, "scale", Vector3.ONE * 1.12, 0.7) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_hint_tween.tween_property(_hint_ring, "scale", Vector3.ONE, 0.7) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_hint_ring.visible = false
		_hint_ring.scale = Vector3.ONE
		if _hint_tween != null and _hint_tween.is_valid():
			_hint_tween.kill()
		_hint_tween = null


## 转半圈：让「按了 F」这件事有反馈
func _spin() -> void:
	if _wheel == null:
		return
	if _spin_tween != null and _spin_tween.is_valid():
		_spin_tween.kill()
	_spin_tween = create_tween()
	var end_angle := _wheel.rotation.z + PI if _ember_boss_valve else _wheel_base_z + PI
	_spin_tween.tween_property(_wheel, "rotation:z", end_angle, 0.45) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _build() -> void:
	var pipe := CylinderMesh.new()
	pipe.top_radius = 0.12
	pipe.bottom_radius = 0.14
	pipe.height = 1.1
	var pipe_node := MeshInstance3D.new()
	pipe_node.mesh = pipe
	pipe_node.position.y = 0.55
	pipe_node.material_override = _metal()
	add_child(pipe_node)

	# 底座：让阀门看起来是「装在地上」的，不是插在土里
	var base := CylinderMesh.new()
	base.top_radius = 0.34
	base.bottom_radius = 0.4
	base.height = 0.16
	var base_node := MeshInstance3D.new()
	base_node.mesh = base
	base_node.position.y = 0.08
	base_node.material_override = _metal()
	add_child(base_node)
	# 底座法兰与一圈螺栓
	var flange := MeshInstance3D.new()
	var fmesh := CylinderMesh.new()
	fmesh.top_radius = 0.58
	fmesh.bottom_radius = 0.58
	fmesh.height = 0.1
	fmesh.radial_segments = 20
	flange.mesh = fmesh
	flange.position.y = 0.18
	flange.material_override = MAT.brass()
	add_child(flange)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var bolt := MeshInstance3D.new()
		var bs := SphereMesh.new()
		bs.radius = 0.075
		bs.height = 0.13
		bolt.mesh = bs
		bolt.position = Vector3(cos(a) * 0.47, 0.25, sin(a) * 0.47)
		bolt.material_override = MAT.iron()
		add_child(bolt)
	# 阀体：中间一段加粗的管身
	var body := CylinderMesh.new()
	body.top_radius = 0.22
	body.bottom_radius = 0.22
	body.height = 0.5
	var body_node := MeshInstance3D.new()
	body_node.mesh = body
	body_node.position.y = 0.5
	body_node.material_override = _metal()
	add_child(body_node)
	# 两侧伸出的小支管
	for side in [-1.0, 1.0]:
		var stub := CylinderMesh.new()
		stub.top_radius = 0.11
		stub.bottom_radius = 0.11
		stub.height = 0.42
		var stub_node := MeshInstance3D.new()
		stub_node.mesh = stub
		stub_node.rotation.z = PI * 0.5
		stub_node.position = Vector3(0.3 * side, 0.5, 0)
		stub_node.material_override = _metal()
		add_child(stub_node)

	_wheel = Node3D.new()
	_wheel.position.y = 1.15
	add_child(_wheel)
	var hub := CylinderMesh.new()
	hub.top_radius = 0.1
	hub.bottom_radius = 0.1
	hub.height = 0.16
	var hub_node := MeshInstance3D.new()
	hub_node.mesh = hub
	hub_node.rotation.x = PI * 0.5
	hub_node.material_override = _metal()
	_wheel.add_child(hub_node)
	# 轮缘 + 五根辐条 + 一根握把，比四根方条更像手轮
	var rim := TorusMesh.new()
	rim.inner_radius = 0.62
	rim.outer_radius = 0.74
	var rim_node := MeshInstance3D.new()
	rim_node.mesh = rim
	rim_node.rotation.x = PI * 0.5
	var rim_material := MAT.brass() if rim_tint.a == 0.0 else MAT.iron(rim_tint)
	rim_node.material_override = rim_material
	_wheel.add_child(rim_node)
	for i in 5:
		var angle := TAU * float(i) / 5.0
		var spoke := BoxMesh.new()
		spoke.size = Vector3(0.66, 0.06, 0.06)
		var spoke_node := MeshInstance3D.new()
		spoke_node.mesh = spoke
		spoke_node.position = Vector3(cos(angle) * 0.33, sin(angle) * 0.33, 0)
		spoke_node.rotation.z = angle
		spoke_node.material_override = rim_material
		_wheel.add_child(spoke_node)
	var handle := CylinderMesh.new()
	handle.top_radius = 0.065
	handle.bottom_radius = 0.065
	handle.height = 0.22
	var handle_node := MeshInstance3D.new()
	handle_node.mesh = handle
	handle_node.position = Vector3(0.76, 0, 0)
	handle_node.rotation.z = PI * 0.5
	handle_node.material_override = MAT.brass()
	_wheel.add_child(handle_node)

	# 压力表：一块小圆盘，关阀时会亮
	var gauge := CylinderMesh.new()
	gauge.top_radius = 0.13
	gauge.bottom_radius = 0.13
	gauge.height = 0.05
	var gauge_node := MeshInstance3D.new()
	gauge_node.mesh = gauge
	gauge_node.position = Vector3(0, 0.72, -0.26)
	gauge_node.rotation.x = PI * 0.5
	var gauge_mat := StandardMaterial3D.new()
	gauge_mat.albedo_color = Color(0.85, 0.82, 0.7)
	gauge_mat.emission_enabled = true
	gauge_mat.emission = Color(1.0, 0.55, 0.2)
	gauge_mat.emission_energy_multiplier = 0.8
	gauge_node.material_override = gauge_mat
	add_child(gauge_node)

	# 指示灯：没关是橙的，关掉变绿
	_indicator = MeshInstance3D.new()
	var dot := SphereMesh.new()
	dot.radius = 0.09
	dot.height = 0.18
	_indicator.mesh = dot
	_indicator.position = Vector3(0, 1.42, 0)
	var warn := StandardMaterial3D.new()
	warn.albedo_color = accent
	warn.emission_enabled = true
	warn.emission = accent
	warn.emission_energy_multiplier = 2.0
	_indicator.material_override = warn
	add_child(_indicator)

	# 分步指引的红轮：平铺在底座外圈，默认不显示，由场景挑「当前该关的那一个」
	_hint_ring = MeshInstance3D.new()
	_hint_ring.name = "StepHint"
	var hint_mesh := TorusMesh.new()
	hint_mesh.inner_radius = 0.82
	hint_mesh.outer_radius = 1.0
	_hint_ring.mesh = hint_mesh
	_hint_ring.position = Vector3(0, 0.09, 0)
	var hint_mat := StandardMaterial3D.new()
	hint_mat.albedo_color = Color(1.0, 0.24, 0.1, 0.85)
	hint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hint_mat.emission_enabled = true
	hint_mat.emission = Color(1.0, 0.26, 0.1)
	hint_mat.emission_energy_multiplier = 3.0
	hint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hint_ring.material_override = hint_mat
	_hint_ring.visible = false
	add_child(_hint_ring)

	# 指示灯本身就是自发光的，不再额外挂一盏点光源
	_light = null

	# 记下初始状态，供 Boss 每轮过载前复位
	_indicator_base = warn
	_wheel_base_z = _wheel.rotation.z
	if _light != null:
		_light_base_color = _light.light_color
		_light_base_energy = _light.light_energy


func _metal() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.34, 0.32, 0.30)
	material.roughness = 0.55
	material.metallic = 0.4
	return material


func enable_ember_boss_fx() -> void:
	if _ember_boss_valve:
		return
	_ember_boss_valve = true
	remove_from_group("interactable")
	_ice_hint = Label3D.new()
	_ice_hint.position = Vector3(0, 2.15, 0)
	_ice_hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_ice_hint.font_size = 48
	_ice_hint.pixel_size = 0.008
	_ice_hint.outline_size = 8
	add_child(_ice_hint)
	_add_ice_target()
	_sync_ice_target()
	set_process(true)


func _process(delta: float) -> void:
	if window_open and not closed and not frozen and is_instance_valid(_wheel):
		_wheel.rotation.z = fposmod(_wheel.rotation.z + delta * 0.60, TAU)


func _sync_ice_target() -> void:
	if is_instance_valid(_ice_body):
		_ice_body.set_deferred("collision_layer", 32 if _ice_active and not closed else 0)
	if is_instance_valid(_ice_hint):
		_ice_hint.visible = _ice_active
		_ice_hint.text = "%s · 已关闭" % label if closed else "%s · 冰沙弹凝结" % label
		_ice_hint.modulate = Color("9ef8b7") if closed else Color("b6e8ff")


func disable_boss_valve() -> void:
	_ice_active = false
	_sync_ice_target()


func _add_ice_target() -> void:
	var body := ICE_TARGET.new() as StaticBody3D
	body.name = "IceOnlyTarget"
	body.collision_layer = 32 if _ice_active and not closed else 0
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.85, 1.9, 1.05)
	shape.shape = box
	shape.position.y = 0.91
	body.add_child(shape)
	add_child(body)
	_ice_body = body


func receive_ice_hit(_at: Vector3) -> void:
	if not _ember_boss_valve or not _ice_active or closed or frozen or not is_instance_valid(_wheel):
		return
	frozen = true
	if _spin_tween != null and _spin_tween.is_valid():
		_spin_tween.kill()
	_frost = Node3D.new()
	_frost.name = "FrozenWheel"
	_wheel.add_child(_frost)
	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color(0.48, 0.80, 1.0)
	ice.emission_enabled = true
	ice.emission = Color(0.23, 0.63, 0.95)
	ice.emission_energy_multiplier = 0.38
	ice.roughness = 0.38
	for i in 15:
		var angle := TAU * i / 15.0
		var shard := MeshInstance3D.new()
		var crystal := CylinderMesh.new()
		crystal.top_radius = 0.025
		crystal.bottom_radius = 0.13 + 0.035 * sin(i * 3.1)
		crystal.height = 0.29 + 0.12 * cos(i * 2.3)
		crystal.radial_segments = 5
		shard.mesh = crystal
		shard.material_override = ice
		_frost.add_child(shard)
		shard.position = Vector3(cos(angle) * 0.65, sin(angle) * 0.65, 0.06)
		shard.rotation.z = angle - PI * 0.5
		shard.rotation.x = 0.30 * sin(i * 2.1)
		shard.scale = Vector3.ONE * 0.02
	_frost_tween = create_tween().set_parallel(true)
	for i in _frost.get_child_count():
		_frost_tween.tween_property(_frost.get_child(i), "scale", Vector3.ONE, 0.25).set_delay(i * 0.025).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 命中就关闭，保留冰晶和自动转轮动画，不等待 F 或蓄力。
	restore_closed(true)
	_spin()
	AUDIO.play_3d(self, "valve_turn", global_position, -9.0, 18.0)
	turned.emit()
	if is_instance_valid(hint_target) and hint_target.has_method("_announce"):
		hint_target.call("_announce", "%s 已凝结关闭！" % label)


func _break_frost() -> void:
	var root := get_tree().current_scene as Node3D
	if root != null and is_instance_valid(_wheel):
		EMBER.ice_hit(root, _wheel.global_position, 0.72)
	_clear_frost()


func _clear_frost() -> void:
	frozen = false
	if _frost_tween != null and _frost_tween.is_valid():
		_frost_tween.kill()
	_frost_tween = null
	if is_instance_valid(_frost):
		_frost.queue_free()
	_frost = null

extends Area3D

const Steam := preload("res://scripts/snow_steam.gd")

const HEAT_LAYER := 1 << 19
const READY_PRESSURE := 0.72
const MAX_PRESSURE := 1.0

var pressure := 0.0
var _heat_time := 0.0
var _retention := 0.0
var _snow: MeshInstance3D
var _signal_ring: StandardMaterial3D
var _plume: CPUParticles3D
var _gauge: Label3D


func build(index: int) -> void:
	name = "SteamVent%d" % index
	collision_layer = HEAT_LAYER
	collision_mask = 0
	monitoring = false
	input_ray_pickable = false
	var target := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.61
	cylinder.height = 0.66
	target.shape = cylinder
	target.position.y = 0.34
	add_child(target)

	_disk(0.58, 0.22, Color("405570"), 0.13)
	_disk(0.43, 0.10, Color("202c3c"), 0.26)
	var ring := _disk(0.31, 0.07, Color("5badd3"), 0.33)
	_signal_ring = ring.material_override
	_signal_ring.emission_enabled = true
	_snow = _disk(0.47, 0.12, Color("e5f6ff"), 0.39)
	_gauge = Label3D.new()
	_gauge.position.y = 1.22
	_gauge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_gauge.pixel_size = 0.009
	_gauge.font_size = 34
	_gauge.outline_size = 7
	add_child(_gauge)

	_plume = Steam.make_plume(false)
	_plume.position.y = 0.39
	add_child(_plume)
	set_meta("vent_index", index)
	tick(0.0, false)


func receive_heat() -> void:
	_heat_time = 1.25
	_retention = 39.0
	pressure = minf(MAX_PRESSURE, pressure + 0.24)


func tick(delta: float, flying: bool) -> void:
	_retention = maxf(0.0, _retention - delta)
	_heat_time = maxf(0.0, _heat_time - delta)
	if flying:
		pressure = move_toward(pressure, 0.0, delta * 0.044)
	elif _heat_time > 0.0:
		pressure = move_toward(pressure, MAX_PRESSURE, delta * 0.61)
	elif _retention == 0.0:
		pressure = move_toward(pressure, 0.0, delta * 0.18)
	_snow.scale = Vector3.ONE * maxf(1.0 - pressure * 1.75, 0.02)
	_snow.visible = pressure < 0.57
	_signal_ring.emission = Color("7af2ce") if pressure >= READY_PRESSURE else Color("f0a65b").lerp(Color("68b8e6"), 1.0 - pressure)
	_plume.emitting = pressure > 0.09
	_plume.speed_scale = lerpf(0.45, 1.25, pressure)
	_gauge.text = "%d  ·  %d%%" % [int(get_meta("vent_index")), roundi(pressure * 100.0)]


func release() -> void:
	_heat_time = 0.0
	_retention = 0.0


func _disk(radius: float, height: float, color: Color, y: float) -> MeshInstance3D:
	var disk := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	disk.mesh = mesh
	disk.material_override = material
	disk.position.y = y
	add_child(disk)
	return disk

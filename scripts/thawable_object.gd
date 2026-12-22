extends RigidBody3D
## An ice shell that can be carried and thawed by one or more overlapping heat sources.

signal thaw_completed

const HEAT_RECEIVER_LAYER := 1 << 15

const ICE_SHADER := preload("res://assets/shaders/ice_freeze_shell.gdshader")

@export_range(1.0, 120.0, 0.5) var thaw_time := 12.0
@export var thaw_result := ""
@export var result_display_name := ""
@export var carry_offset := Vector3(0.54, 0.86, -1.10)

var thaw_progress := 0.0
var is_thawed := false
var _heat_sources: Dictionary = {}
var _carrier: Node3D
var _ice_material: ShaderMaterial
var _rest_position: Vector3
var _rest_collision_layer: int

@onready var _heat_receiver: Area3D = $HeatReceiver
@onready var _ice: Node3D = $IceVisual
@onready var _result: Node3D = $RelicVisual


func _ready() -> void:
	_heat_receiver.collision_layer = HEAT_RECEIVER_LAYER
	_rest_position = global_position
	_rest_collision_layer = collision_layer
	_ice_material = ShaderMaterial.new()
	_ice_material.shader = ICE_SHADER
	_ice_material.set_shader_parameter("base_alpha", 0.48)
	_ice_material.set_shader_parameter("facet_alpha", 0.34)
	for mesh in _ice.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _ice_material
	_result.hide()


func is_carried() -> bool:
	return is_instance_valid(_carrier)


func is_heating() -> bool:
	return not _heat_sources.is_empty() and not is_carried() and not is_thawed


func set_heat_source(source: Node3D, active: bool) -> void:
	if active and not is_carried() and not is_thawed:
		_heat_sources[source] = true
	else:
		_heat_sources.erase(source)


func pick_up(carrier: Node3D) -> bool:
	if not is_instance_valid(carrier) or is_carried() or is_thawed or is_heating():
		return false
	_carrier = carrier
	_heat_sources.clear()
	_heat_receiver.collision_layer = 0
	collision_layer = 0
	return true


func drop_at(at: Vector3) -> void:
	_carrier = null
	global_position = at
	_ice.scale = Vector3.ONE
	_heat_receiver.collision_layer = HEAT_RECEIVER_LAYER
	collision_layer = _rest_collision_layer


func set_rest_position(at: Vector3) -> void:
	_rest_position = at
	drop_at(at)


func return_to_rest() -> void:
	drop_at(_rest_position)


func _physics_process(delta: float) -> void:
	if not is_carried():
		if collision_layer == 0 and not is_thawed:
			return_to_rest()
		return
	var target := _carrier.global_position + _carrier.global_basis.orthonormalized() * carry_offset
	var blend := 1.0 - exp(-15.0 * delta)
	global_position = global_position.lerp(target, blend)
	_ice.scale = _ice.scale.lerp(Vector3.ONE * 0.68, blend)


func _process(delta: float) -> void:
	if not is_heating():
		return
	thaw_progress = minf(1.0, thaw_progress + delta / thaw_time)
	_ice.scale = Vector3.ONE * lerpf(1.0, 0.56, thaw_progress)
	_ice_material.set_shader_parameter("melt", thaw_progress)
	if thaw_progress >= 1.0:
		is_thawed = true
		_heat_sources.clear()
		_ice.hide()
		_result.show()
		_heat_receiver.collision_layer = 0
		collision_layer = 0
		thaw_completed.emit()

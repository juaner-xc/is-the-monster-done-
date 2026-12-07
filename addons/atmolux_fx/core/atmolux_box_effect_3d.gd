@tool
@icon("res://addons/atmolux_fx/icons/effect.svg")
class_name AtmoluxBoxEffect3D
extends AtmoluxEffect3D
## Base of the airborne nodes (in Lite: the fireflies). The node is a box full of hashed
## elements that drift, wander and wrap (shaders/atmolux_motes.gdshaderinc placed through
## shaders/atmolux_box.gdshaderinc).
## The box is centred on the node and `box` metres wide, high and deep before the root
## scale, so scaling the node scales the box and everything in it.
##
## Nothing is spawned or freed on the CPU: the elements live in one static mesh and the
## vertex shader keeps the box full, which is why 2000 fireflies cost one draw call.

## Size of the box in metres (width, height, depth), before the node scale.
@export var box: Vector3 = _default(&"box", Vector3(6.0, 3.0, 6.0)):
	set(value):
		box = Vector3(maxf(value.x, 0.05), maxf(value.y, 0.05), maxf(value.z, 0.05))
		_on_box_changed()
## How much of the half size an element uses to fade out towards a face, so the box has
## no visible edge.
@export_range(0.0, 1.0, 0.01) var edge_fade: float = _default(&"edge_fade", 0.15)


func _class_defaults() -> Dictionary:
	return {
		&"box": Vector3(6.0, 3.0, 6.0),
		&"edge_fade": 0.15,
	}


func _extent() -> Vector3:
	return box * 0.5 + Vector3.ONE * 0.5


## Called when the box changes size (a node whose count follows the volume rebuilds its
## mesh here; the fireflies carry a count and do not).
func _on_box_changed() -> void:
	pass


## Writes the box uniforms on every layer. Subclasses call it from _tick().
func _push_box() -> void:
	set_all("bx_size", box)
	set_all("bx_fade", edge_fade)

class_name Atmolux
extends RefCounted
## Global settings and one-line helpers for ATMOLUX.
##
##   Atmolux.play(self, "fireflies_meadow", Vector3(0, 1.5, 0))
##   Atmolux.quality = Atmolux.Quality.LOW
##   Atmolux.wind = Vector3(0.3, 0.0, 0.1)
##   Atmolux.sun_direction = -$Sun.global_basis.z
##
## Nothing here touches a light, a fog volume or a particle system: the fireflies are
## unlit geometry moved by a vertex shader, which is why the same picture comes out of
## Forward+, Mobile, Compatibility and the browser. The full pack works the same way.

enum Quality { LOW, MEDIUM, HIGH }

const PRESET_DIR_3D: String = "res://addons/atmolux_fx/presets/3d/"
## What the Compatibility renderer needs to put the same layer on screen as Forward+ /
## Mobile: GLES3 blends 8-bit sRGB values, the other two blend linear HDR and encode
## once. Step 0's probe closed the middle of the range with a flat 1.85; step 2 measured
## the whole beam pixel by pixel against Forward+ and found a curve, not a scalar: the
## strength Compatibility needs is COMPAT_GAIN x s ^ COMPAT_POW (0.85 x s^0.45, close to
## an sRGB encoding of s; two fits gave 0.98 and 0.76). A flat gain left the soft edge
## of a beam three times too dark.
const COMPAT_GAIN: float = 0.85
const COMPAT_POW: float = 0.45

## Default quality for every effect whose own quality is DEFAULT.
static var quality: Quality = Quality.HIGH
## Air movement shared by every effect with use_global_wind on, metres per second.
static var wind: Vector3 = Vector3.ZERO
## The direction the key light comes **from** (towards the sun), world space. A shaft
## placed with no aim of its own points along it, and the airborne layers fake a lit side
## against it. Set it once at startup to match the scene's own sun:
##
##   Atmolux.sun_direction = -$Sun.global_basis.z
##
## The default is the demo stage's sun: 35 degrees up, coming in from the left.
static var sun_direction: Vector3 = Vector3(-0.7660, 0.5736, -0.2900):
	set(value):
		sun_direction = value.normalized() if value.length() > 0.0001 else Vector3.UP
## Where play() parents an effect when no parent is given.
static var effect_parent: Node = null
## Brightness multiplier pushed into every layer as `ax_gain`. Below 0 (the default) it
## is picked from the renderer: COMPAT_GAIN on gl_compatibility, 1.0 elsewhere. Set it
## to 1.0 to switch the correction off, or to any number to grade the whole pack.
static var gain_override: float = -1.0
## The exponent that goes with it (`ax_gain_pow`): COMPAT_POW on gl_compatibility, 1.0
## elsewhere. Below 0 (the default) it follows the renderer; 1.0 switches the curve off.
static var gain_pow_override: float = -1.0

static var _gain_cache: float = -1.0
static var _gain_pow_cache: float = -1.0


## Element count multiplier for a quality level.
static func quality_factor(q: Quality) -> float:
	match q:
		Quality.LOW:
			return 0.35
		Quality.MEDIUM:
			return 0.65
	return 1.0


## The brightness gain for the renderer this process is drawing with (see gain_override).
static func renderer_gain() -> float:
	if gain_override >= 0.0:
		return gain_override
	if _gain_cache < 0.0:
		var method: String = RenderingServer.get_current_rendering_method()
		_gain_cache = COMPAT_GAIN if method == "gl_compatibility" else 1.0
	return _gain_cache


## The exponent on a layer's strength for this renderer (see gain_pow_override).
static func renderer_gain_pow() -> float:
	if gain_pow_override >= 0.0:
		return gain_pow_override
	if _gain_pow_cache < 0.0:
		var method: String = RenderingServer.get_current_rendering_method()
		_gain_pow_cache = COMPAT_POW if method == "gl_compatibility" else 1.0
	return _gain_pow_cache


## True when this process draws with the Compatibility renderer (also the browser).
static func is_compatibility() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


## Instances a preset (a name like "fireflies_meadow", a full res:// path, or a
## PackedScene), adds it to `parent`, places it and starts it. Looping effects start and
## stay: call stop() on them and they free themselves once they have faded. Returns the
## node, or null. `place` may be a Vector3 or a Transform3D.
static func play(parent: Node, preset: Variant, place: Variant = null) -> Node:
	var host: Node = parent if parent != null else effect_parent
	var scene: PackedScene = _find_preset(host, preset)
	if scene == null or host == null:
		push_warning("Atmolux.play: preset not found or no parent: %s" % str(preset))
		return null
	var node: Node = _spawn(host, scene, place)
	if node.has_method(&"play"):
		node.call(&"play")
	return node


## The same as play(), under the name every gennai pack gives its one-line spawner.
static func spawn(parent: Node, preset: Variant, place: Variant = null) -> Node:
	return play(parent, preset, place)


## Instances a scene, makes it free itself when stopped, adds it and places it. It never
## starts the effect.
static func _spawn(parent: Node, scene: PackedScene, place: Variant) -> Node:
	var node: Node = scene.instantiate()
	var e3: AtmoluxEffect3D = node as AtmoluxEffect3D
	if e3 != null:
		e3.autoplay = false
		e3.free_when_done = true
	parent.add_child(node)
	_place(node, place)
	return node


static func _find_preset(_parent: Node, preset: Variant) -> PackedScene:
	if preset is PackedScene:
		return preset
	if not (preset is String or preset is StringName):
		return null
	var path: String = str(preset)
	if not path.begins_with("res://"):
		path = PRESET_DIR_3D + path + ".tscn"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as PackedScene


static func _place(node: Node, place: Variant) -> void:
	var n3: Node3D = node as Node3D
	if place is Transform3D and n3 != null:
		n3.global_transform = place
	elif place is Vector3 and n3 != null:
		n3.global_position = place

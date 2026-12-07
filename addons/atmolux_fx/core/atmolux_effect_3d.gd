@tool
@icon("res://addons/atmolux_fx/icons/effect.svg")
class_name AtmoluxEffect3D
extends Node3D
## Base class for the ATMOLUX 3D effects (in Lite: the fireflies). It owns the clock, the
## fade, the palette, the floor and the layers. Geometry lives in internal child nodes, so
## it is never saved into a scene and never shows up in the scene tree.
##
## Three rules this class exists to keep:
## 1. **Every node gets its own material.** make_layer() builds a fresh ShaderMaterial per
##    layer per node, so four swarms from one preset blink independently. Nothing here
##    ever writes a shared resource.
## 2. **An exported value never reverts at runtime.** Inherited exports are initialised
##    through _default(), which reads _class_defaults(). A property with no constant
##    default is always stored in the scene file, so a saved value survives a reload
##    outside the editor.
## 3. **The same picture on every renderer.** No layer reads a depth or screen texture
##    (step 0: the depth texture is dead for transparent surfaces on 4.4.1 Mobile and
##    Compatibility has none). The contact with the floor is a fade by height above
##    `floor_y`, and the Compatibility renderer gets Atmolux.renderer_gain() through the
##    `ax_gain` uniform so its 8-bit sRGB blending lands where Forward+ does.
##
## This file is the Lite cut of the base class: four layer helpers the full pack's nodes
## use (a layer that keeps the node's transform, a swapped mesh, a layer switched off) are
## not here. Every exported property is the same, with the same default.

## Emitted when stop() has fully faded the effect, or a one-shot has finished.
signal finished

enum QualitySetting { DEFAULT, LOW, MEDIUM, HIGH }

## The priority a layer is drawn at unless it asks for another (step 0, NOTES.md C:
## every renderer obeys render_priority).
const PRIORITY_BEAM: int = 0
## Fireflies and the pack's other airborne elements: drawn last, over everything else of
## the pack.
const PRIORITY_MOTES: int = 4

## Strength of the effect, 0 = off, 1 = full.
@export_range(0.0, 1.0, 0.01) var amount: float = _default(&"amount", 1.0)
## Playback speed.
@export_range(0.0, 4.0, 0.01) var time_scale: float = _default(&"time_scale", 1.0)
## Start when the node enters the tree at runtime. When off, call play().
@export var autoplay: bool = _default(&"autoplay", true)
## Seconds play() and stop() take to fade the effect in and out.
@export_range(0.0, 30.0, 0.01, "or_greater") var fade_time: float = _default(&"fade_time", 1.0)
## Animate inside the editor viewport.
@export var preview_in_editor: bool = true
## Random seed. 0 picks a different one for every instance, so two dust boxes from one
## preset never drift the same way.
@export var random_seed: int = 0
## Colours. Leave empty for the default warm-sun palette.
@export var palette: AtmoluxPalette = _default(&"palette", null):
	set(value):
		palette = value
		_palette_dirty = true
## Element counts. DEFAULT follows Atmolux.quality.
@export var quality: QualitySetting = QualitySetting.DEFAULT:
	set(value):
		quality = value
		_rebuild_queued = true

@export_group("Floor")
## Fade every layer out towards a floor plane, so a shaft, a haze or a bubble column
## meets the ground softly instead of in a line. Off means no floor.
@export var use_floor_y: bool = _default(&"use_floor_y", false)
## World height of the floor plane.
@export var floor_y: float = _default(&"floor_y", 0.0)
## Metres over which a layer fades out above the floor. 0.5 is step 0's number
## (NOTES.md B); stairs and stepped floors pick one height.
@export_range(0.01, 5.0, 0.01, "or_greater") var floor_soft: float = _default(&"floor_soft", 0.5)

@export_group("Air")
## Add Atmolux.wind to this node's own wind.
@export var use_global_wind: bool = true
## Extra air movement for this node, metres per second.
@export var wind: Vector3 = _default(&"wind", Vector3.ZERO)

## Set by Atmolux.play(): free the node when it has faded out.
var free_when_done: bool = false
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var seed_value: int = 1

var _time: float = 0.0
var _level: float = 0.0
var _running: bool = false
var _finished_emitted: bool = true
var _burst_age: float = -1.0
var _layers: Array[GeometryInstance3D] = []
var _layer_materials: Array[ShaderMaterial] = []
var _pixel_angle: float = 0.002
var _rebuild_queued: bool = false
var _palette_dirty: bool = true
var _built: bool = false
var _fallback_palette: AtmoluxPalette


func _ready() -> void:
	if random_seed != 0:
		rng.seed = random_seed
	else:
		rng.randomize()
	seed_value = rng.randi_range(1, 1 << 30)
	_rebuild()
	if Engine.is_editor_hint():
		if preview_in_editor:
			_start_preview()
	elif autoplay:
		if is_one_shot():
			trigger()
		else:
			_running = true
			_level = 1.0
			_finished_emitted = false
	_process(0.0)


func _process(delta: float) -> void:
	if _rebuild_queued:
		_rebuild()
	if Engine.is_editor_hint():
		_palette_dirty = true
	if Engine.is_editor_hint() and not preview_in_editor:
		_set_visible(false)
		return
	var dt: float = delta * time_scale
	# The clock wraps after an hour to keep float precision; every shader reads it
	# through functions that are periodic or hash-based, so nothing jumps at the wrap.
	_time += dt
	if _time >= 3600.0:
		_time -= 3600.0
	if is_one_shot():
		_process_one_shot(dt)
	else:
		var target: float = 1.0 if _running else 0.0
		_level = move_toward(_level, target, delta / maxf(fade_time, 0.001)) if fade_time > 0.0 else target
		if not _running and _level <= 0.0 and not _finished_emitted:
			_finished_emitted = true
			finished.emit()
			if free_when_done and not Engine.is_editor_hint():
				queue_free()
	_set_visible(_is_active())
	_update_pixel_angle()
	_tick(dt)
	_push_common()


func _process_one_shot(dt: float) -> void:
	if _burst_age >= 0.0:
		_burst_age += dt
		_level = 1.0
		if _burst_age > get_duration():
			_burst_age = -1.0
			_level = 0.0
			if not _finished_emitted:
				_finished_emitted = true
				finished.emit()
				if free_when_done and not Engine.is_editor_hint():
					queue_free()


## Starts the effect (fades in over fade_time).
func play() -> void:
	if is_one_shot():
		trigger()
		return
	_running = true
	_finished_emitted = false


## Stops the effect (fades out over fade_time, then emits finished).
func stop() -> void:
	_running = false


func is_playing() -> bool:
	return _burst_age >= 0.0 if is_one_shot() else _running


## Restarts a one-shot from the beginning; on a looping effect it is play().
func trigger() -> void:
	_burst_age = 0.0
	_level = 1.0
	_finished_emitted = false
	if not is_one_shot():
		_running = true
	_on_trigger()


## Puts everything back to the state the node had when it entered the tree: stopped,
## the clock at zero, nothing on screen. This is what a demo's R key calls.
func reset() -> void:
	_burst_age = -1.0
	_level = 0.0
	_running = false
	_finished_emitted = true
	_time = 0.0
	_on_reset()
	_set_visible(false)


## Changes amount smoothly over `seconds`.
func set_amount_smooth(value: float, seconds: float) -> void:
	var tw: Tween = create_tween()
	tw.tween_property(self, "amount", clampf(value, 0.0, 1.0), maxf(seconds, 0.0))


## amount multiplied by the play/stop fade.
func effective_amount() -> float:
	return clampf(amount, 0.0, 1.0) * _level


## The average of the node's three global scale axes, so the root scale scales everything.
func world_scale() -> float:
	var b: Basis = global_basis if is_inside_tree() else basis
	var s: Vector3 = b.get_scale()
	return (s.x + s.y + s.z) / 3.0


## Air movement acting on this effect, in world units per second.
func get_wind() -> Vector3:
	var w: Vector3 = wind
	if use_global_wind:
		w += Atmolux.wind
	return w * world_scale()


## Seconds since the last trigger(), or -1 when a one-shot is idle.
func get_age() -> float:
	return _burst_age


## Effect time in seconds.
func get_time() -> float:
	return _time


# ---------------------------------------------------------------- the floor

## The world height every layer fades out towards, or the node's own height when
## use_floor_y is off (the fade itself is then off).
func floor_height() -> float:
	if use_floor_y:
		return floor_y
	return global_position.y if is_inside_tree() else position.y


## The point on the floor under the node, world space.
func floor_point() -> Vector3:
	var p: Vector3 = global_position if is_inside_tree() else position
	p.y = floor_height()
	return p


## Height of `point` above the floor plane, negative below it.
func height_above_floor(point: Vector3) -> float:
	return point.y - floor_height()


# ---------------------------------------------------------------- palette, quality

func get_palette() -> AtmoluxPalette:
	if palette != null:
		return palette
	if _fallback_palette == null:
		_fallback_palette = AtmoluxPalette.new()
	return _fallback_palette


func quality_factor() -> float:
	match quality:
		QualitySetting.LOW:
			return Atmolux.quality_factor(Atmolux.Quality.LOW)
		QualitySetting.MEDIUM:
			return Atmolux.quality_factor(Atmolux.Quality.MEDIUM)
		QualitySetting.HIGH:
			return Atmolux.quality_factor(Atmolux.Quality.HIGH)
	return Atmolux.quality_factor(Atmolux.quality)


## Element count for a layer, scaled by quality.
func count_for(base: int) -> int:
	return maxi(1, roundi(float(base) * quality_factor()))


## Rebuilds every layer (call after changing counts or shapes from code).
func rebuild() -> void:
	_rebuild_queued = true


func is_built() -> bool:
	return _built


func get_camera() -> Camera3D:
	if not is_inside_tree():
		return null
	if Engine.is_editor_hint():
		if Engine.has_singleton(&"EditorInterface"):
			var ei: Object = Engine.get_singleton(&"EditorInterface")
			var obj: Object = ei.call(&"get_editor_viewport_3d", 0)
			var vp: SubViewport = obj as SubViewport
			if vp != null:
				return vp.get_camera_3d()
		return null
	return get_viewport().get_camera_3d()


# ---------------------------------------------------------------- virtuals

## True for effects that play once (a puff of steam, a burst of sparkles).
func is_one_shot() -> bool:
	return false


## Length of a one-shot in seconds (scaled time).
func get_duration() -> float:
	return 2.0


## Half size of the area the effect can draw in, before node scale (for culling).
func _extent() -> Vector3:
	return Vector3(4.0, 4.0, 4.0)


## Per-class defaults for inherited exports. Subclasses extend this dictionary instead of
## assigning values in _init(). Properties initialised through _default() have no constant
## default, so Godot always stores them in the scene and a saved value never reverts.
func _class_defaults() -> Dictionary:
	return {}


func _default(property: StringName, fallback: Variant) -> Variant:
	return _class_defaults().get(property, fallback)


func _property_can_revert(property: StringName) -> bool:
	return _class_defaults().has(property)


func _property_get_revert(property: StringName) -> Variant:
	return _class_defaults().get(property)


## Create the layers.
func _build() -> void:
	pass


## Advance by a scaled delta and update shader parameters.
func _tick(_delta: float) -> void:
	pass


func _on_trigger() -> void:
	pass


## Extra clean-up for reset().
func _on_reset() -> void:
	pass


# ---------------------------------------------------------------- layers

## Creates an internal, top-level layer driven by `shader`. The material is new for every
## call, so no two nodes and no two layers share one. `priority` is one of the PRIORITY_*
## constants: haze first, beams next, motes last. Nothing in the pack casts a shadow or
## takes part in GI.
func make_layer(shader: Shader, mesh: Mesh, priority: int = PRIORITY_BEAM) -> ShaderMaterial:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	mat.set_shader_parameter("ax_seed", seed_value + _layers.size() * 7919)
	mi.material_override = mat
	add_child(mi, false, Node.INTERNAL_MODE_BACK)
	mi.global_transform = Transform3D.IDENTITY
	_layers.append(mi)
	_layer_materials.append(mat)
	return mat


func layer_count() -> int:
	return _layers.size()


func get_layer_material(i: int) -> ShaderMaterial:
	return _layer_materials[i] if i >= 0 and i < _layer_materials.size() else null


## Sets one shader parameter on every layer.
func set_all(param: StringName, value: Variant) -> void:
	for m in _layer_materials:
		m.set_shader_parameter(param, value)


# ---------------------------------------------------------------- internals

## The node's own frame as the shaders see it: origin, and the three basis directions
## normalised (scale travels separately as ax_scale).
func _frame() -> Transform3D:
	var t: Transform3D = global_transform if is_inside_tree() else transform
	return Transform3D(t.basis.orthonormalized(), t.origin)


func _rebuild() -> void:
	_rebuild_queued = false
	for mi in _layers:
		remove_child(mi)
		mi.queue_free()
	_layers.clear()
	_layer_materials.clear()
	_build()
	_palette_dirty = true
	_built = true


func _start_preview() -> void:
	if is_one_shot():
		trigger()
	else:
		_running = true
		_level = 1.0
		_finished_emitted = false


func _is_active() -> bool:
	if is_one_shot():
		return _burst_age >= 0.0 and amount > 0.0
	return effective_amount() > 0.0005


func _set_visible(on: bool) -> void:
	for mi in _layers:
		mi.visible = on


func _update_pixel_angle() -> void:
	var cam: Camera3D = get_camera()
	if cam != null and cam.projection == Camera3D.PROJECTION_PERSPECTIVE:
		var h: float = 720.0
		if not Engine.is_editor_hint():
			h = float(get_viewport().get_visible_rect().size.y)
		_pixel_angle = 2.0 * tan(deg_to_rad(cam.fov) * 0.5) / maxf(h, 1.0)


func _push_common() -> void:
	var t: Transform3D = _frame()
	var s: float = world_scale()
	var ext: Vector3 = _extent() * s
	var aabb: AABB = AABB(t.origin - ext - Vector3.ONE * 2.0, ext * 2.0 + Vector3.ONE * 4.0)
	var pal: AtmoluxPalette = get_palette()
	var w: Vector3 = get_wind()
	var gain: float = Atmolux.renderer_gain()
	var gain_pow: float = Atmolux.renderer_gain_pow()
	for i in _layers.size():
		var gi: GeometryInstance3D = _layers[i]
		gi.custom_aabb = aabb
		if gi.top_level and gi.global_transform != Transform3D.IDENTITY:
			gi.global_transform = Transform3D.IDENTITY
		var m: ShaderMaterial = _layer_materials[i]
		m.set_shader_parameter("ax_time", _time)
		m.set_shader_parameter("ax_level", effective_amount())
		m.set_shader_parameter("ax_age", _burst_age)
		m.set_shader_parameter("ax_scale", s)
		m.set_shader_parameter("ax_gain", gain)
		m.set_shader_parameter("ax_gain_pow", gain_pow)
		m.set_shader_parameter("ax_origin", t.origin)
		m.set_shader_parameter("ax_gx", t.basis.x)
		m.set_shader_parameter("ax_gy", t.basis.y)
		m.set_shader_parameter("ax_gz", t.basis.z)
		m.set_shader_parameter("ax_wind", w)
		m.set_shader_parameter("ax_sun", Atmolux.sun_direction)
		m.set_shader_parameter("ax_pixel_angle", _pixel_angle)
		m.set_shader_parameter("ax_floor_y", floor_height())
		m.set_shader_parameter("ax_floor_on", 1.0 if use_floor_y else 0.0)
		m.set_shader_parameter("ax_floor_soft", floor_soft * s)
		if _palette_dirty:
			pal.apply_to(m)
	_palette_dirty = false

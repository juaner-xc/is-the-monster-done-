extends MultiMeshInstance3D
## One batch of surface stamps, written only at the rig's two running contacts.
const STAMP_SHADER := preload("res://assets/shaders/chapter_one_footprint.gdshader")
const RUN_CLIP := &"adventure/Run"
const FOOT_BONES := [&"Foot.L", &"Foot.R"]
const CONTACT_PHASES := [0.50, 0.035]

var capacity := 96
var lifetime := 18.0
var snow_floor: StaticBody3D
var shelters: Array[GPUParticlesCollisionBox3D] = []
var coverage_rate := 1.0

var _hero: CharacterBody3D
var _animation: AnimationPlayer
var _skeleton: Skeleton3D
var _run: Animation
var _track := -1
var _pending: Array[int] = []
var _born := PackedFloat32Array()
var _sides := PackedInt32Array()
var _coverage_time := 0.0
var _update_left := 0.0
var _next_stamp := 0


func _ready() -> void:
	process_physics_priority = 10
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_born.resize(capacity)
	_born.fill(-1.0)
	_sides.resize(capacity)
	var material := ShaderMaterial.new()
	material.shader = STAMP_SHADER
	var stamp := QuadMesh.new()
	stamp.size = Vector2(0.46, 0.53)
	stamp.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = stamp
	multimesh.instance_count = capacity
	multimesh.visible_instance_count = 0


func _physics_process(delta: float) -> void:
	var hero := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if hero != _hero or (is_instance_valid(hero) and hero.get("animation_player") != _animation):
		_bind_contacts(hero)
	if is_instance_valid(_hero) and is_instance_valid(_animation) and _animation.current_animation == RUN_CLIP \
			and _hero.is_on_floor() and not bool(_hero.get("in_water")):
		for side in _pending:
			_stamp_contact(side)
	_pending.clear()

	_coverage_time += delta * coverage_rate
	_update_left -= delta
	if _update_left <= 0.0:
		_update_left = 0.10
		_fade_stamps()


func _bind_contacts(hero: CharacterBody3D) -> void:
	_unbind_contacts()
	_hero = hero
	if not is_instance_valid(hero):
		return
	_animation = hero.get("animation_player") as AnimationPlayer
	var motion: Variant = hero.get("hero_motion")
	if _animation == null or motion == null or not _animation.has_animation(RUN_CLIP):
		return
	_skeleton = motion.skeleton
	_run = _animation.get_animation(RUN_CLIP)
	var animation_root := _animation.get_node(_animation.root_node)
	_track = _run.add_track(Animation.TYPE_METHOD)
	_run.track_set_path(_track, animation_root.get_path_to(self))
	for side in CONTACT_PHASES.size():
		_run.track_insert_key(_track, CONTACT_PHASES[side] * _run.length, {
			"method": &"_queue_contact", "args": [side],
		})


func _queue_contact(side: int) -> void:
	if can_process():
		_pending.append(side)


func _unbind_contacts() -> void:
	if _run != null and _track >= 0:
		_run.remove_track(_track)
	_run = null
	_track = -1
	_animation = null
	_skeleton = null
	_pending.clear()


func _exit_tree() -> void:
	_unbind_contacts()


func _stamp_contact(side: int) -> void:
	var travel := _hero.get_real_velocity()
	travel.y = 0.0
	if travel.length_squared() < 0.12 or not is_instance_valid(_skeleton):
		return
	var bone := _skeleton.find_bone(FOOT_BONES[side])
	var foot := _skeleton.to_global(_skeleton.get_bone_global_pose(bone).origin)
	var ray := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.28,
		foot - Vector3.UP * 0.56, _hero.collision_mask, [_hero.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or not _is_snow_surface(hit):
		return
	var normal: Vector3 = hit.normal
	if normal.y < 0.65:
		return
	var forward := travel.slide(normal).normalized()
	var right := forward.cross(normal).normalized()
	var stamp_basis := Basis(right, forward, normal)
	var point: Vector3 = hit.position + normal * 0.018
	var stamp := global_transform.affine_inverse() * Transform3D(stamp_basis, point)
	multimesh.set_instance_transform(_next_stamp, stamp)
	multimesh.set_instance_color(_next_stamp, Color(float(side), 1, 1, 1))
	_born[_next_stamp] = _coverage_time
	_sides[_next_stamp] = side
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, _next_stamp + 1)
	_next_stamp = (_next_stamp + 1) % capacity


func _is_snow_surface(hit: Dictionary) -> bool:
	for shelter in shelters:
		var bounds := AABB(-shelter.size * 0.5, shelter.size)
		if bounds.has_point(shelter.to_local(hit.position)):
			return false
	if hit.collider.is_in_group("snow_footprint_surface"):
		return true
	if hit.collider != snow_floor:
		return false
	var shape: CollisionShape3D = snow_floor.shape_owner_get_owner(snow_floor.shape_find_owner(hit.shape))
	return shape != null and shape.shape is BoxShape3D


func _fade_stamps() -> void:
	for index in multimesh.visible_instance_count:
		if _born[index] < 0.0:
			continue
		var age := (_coverage_time - _born[index]) / lifetime
		var remaining := 1.0 - smoothstep(0.24, 1.0, age)
		multimesh.set_instance_color(index, Color(float(_sides[index]), 1, 1, remaining))
		if remaining <= 0.0:
			_born[index] = -1.0

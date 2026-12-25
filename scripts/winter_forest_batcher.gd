extends Node3D
## Batches only repeated, distant decorative visuals. Gameplay tree nodes,
## collision shapes, lightning targets, and near visual meshes remain intact.
const CELL_SIZE := 96.0
const REGULAR_ENTER := [54.0, 70.0, 100.0]
const TEVY_NEAR := [12.0, 16.0, 30.0]
const TEVY_MID := [39.0, 49.0, 90.0]
const TEVY_SHADOW := [0.0, 35.0, 55.0]
var _entries: Array[Dictionary] = []
var _groups: Dictionary = {}
var _weather: Node
var _last_camera := Vector3.INF
var _last_camera_id := 0
var _quality := -1
var _update_left := 0.0
var active_batches := 0
var batched_trees := 0
var candidate_count := 0

func configure(game: Node3D, forest: Node3D, repeat_meshes: Array[ArrayMesh]) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("snow_forest_batcher")
	_weather = game.get_node_or_null("SnowWorld/SnowWeatherController")
	var roots: Array[Node] = get_tree().get_nodes_in_group("ch01_winter_strike_tree")
	for child in forest.get_children():
		if child is Node3D and not roots.has(child) and child.get_node_or_null("WinterFirVisual") != null:
			roots.append(child)
	for tree in roots:
		var original := tree.get_node_or_null("WinterFirVisual") as MeshInstance3D
		if original == null or original.mesh == null:
			continue
		var far := original.get_node_or_null("TevyFarLOD") as MeshInstance3D
		var source := far if far != null else original
		# Exclude unique holiday trees and anything whose material/mesh isn't shared.
		if not repeat_meshes.has(source.mesh) or source.material_override != null:
			continue
		var pos := source.global_position
		var cell := Vector2i(floori(pos.x / CELL_SIZE), floori(pos.z / CELL_SIZE))
		var key := "%s_%d_%d" % [source.mesh.get_instance_id(),cell.x,cell.y]
		var entry := {"tree":tree, "source":source, "original":original,
			"tevy":far != null, "key":key, "batched":false, "original_visible":source.visible,
			"cast_shadow":original.cast_shadow}
		_entries.append(entry)
		if not _groups.has(key):
			_groups[key] = {"mesh":source.mesh,"entries":[],"instance":null,"members":[]}
		_groups[key]["entries"].append(entry)
	for key in _groups:
		var group: Dictionary = _groups[key]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = group["mesh"]
		multi.instance_count = group["entries"].size()
		multi.visible_instance_count = 0
		var bounds := AABB()
		for entry in group["entries"]:
			var source: MeshInstance3D = entry["source"]
			var local_transform := global_transform.affine_inverse() * source.global_transform
			var box: AABB = local_transform * source.mesh.get_aabb()
			bounds = box if not bounds.has_volume() else bounds.merge(box)
		multi.custom_aabb = bounds.grow(1.0)
		var inst := MultiMeshInstance3D.new()
		inst.name = "FarForestBatch_" + str(_groups[key]["entries"].size())
		inst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		inst.multimesh = multi
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
		group["instance"] = inst
	candidate_count = _entries.size()
	_refresh(true)

func _process(delta: float) -> void:
	_update_left -= delta
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var current_quality := int(_weather.get("quality")) if is_instance_valid(_weather) else 1
	if _update_left > 0.0 and current_quality == _quality and camera.get_instance_id() == _last_camera_id and (camera.has_meta("dounai_flight") or _last_camera.distance_squared_to(camera.global_position) < 9.0):
		return
	_refresh(false)

func _refresh(force: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_update_left = 0.45 if camera.has_meta("dounai_flight") else 0.24
	_last_camera = camera.global_position
	_last_camera_id = camera.get_instance_id()
	var requested := clampi(int(_weather.get("quality")),0,2) if is_instance_valid(_weather) else 1
	if requested != _quality or force:
		_quality = requested
		_apply_tree_quality()
	var inverse := global_transform.affine_inverse()
	active_batches = 0
	batched_trees = 0
	for key in _groups:
		var group: Dictionary = _groups[key]
		var members: Array = []
		var transforms: Array[Transform3D] = []
		for entry in group["entries"]:
			var source: MeshInstance3D = entry["source"]
			var tree: Node3D = entry["tree"]
			if not is_instance_valid(source) or not is_instance_valid(tree):
				continue
			var center: Vector3 = source.global_transform * source.mesh.get_aabb().get_center()
			var distance := center.distance_to(_last_camera)
			var enter: float = float(TEVY_MID[_quality]) + 9.0 if entry["tevy"] else float(REGULAR_ENTER[_quality])
			var threshold := enter - 4.0 if entry["batched"] else enter
			var use_batch: bool = tree.is_visible_in_tree() and entry["original_visible"] and distance >= threshold
			if entry["tevy"] and distance >= 245.0:
				use_batch = false
			entry["batched"] = use_batch
			var desired_visible: bool = entry["original_visible"] and not use_batch
			if source.visible != desired_visible:
				source.visible = desired_visible
			if use_batch:
				members.append(source.get_instance_id())
				transforms.append(inverse * source.global_transform)
		var batch: MultiMeshInstance3D = group["instance"]
		if group["members"] != members or force:
			for i in transforms.size():
				batch.multimesh.set_instance_transform(i,transforms[i])
			batch.multimesh.visible_instance_count = members.size()
			group["members"] = members
		if not members.is_empty():
			active_batches += 1
			batched_trees += members.size()

func _apply_tree_quality() -> void:
	for entry in _entries:
		var original: MeshInstance3D = entry["original"]
		if not is_instance_valid(original):
			continue
		if entry["tevy"]:
			var mid := original.get_node_or_null("TevyMidLOD") as MeshInstance3D
			var far := original.get_node_or_null("TevyFarLOD") as MeshInstance3D
			var shadow := original.get_node_or_null("TevyShadowLOD") as MeshInstance3D
			original.visibility_range_end = TEVY_NEAR[_quality]
			mid.visibility_range_begin = TEVY_NEAR[_quality]
			mid.visibility_range_end = TEVY_MID[_quality]
			far.visibility_range_begin = TEVY_MID[_quality]
			shadow.visible = _quality != 0
			shadow.visibility_range_end = TEVY_SHADOW[_quality]
		else:
			original.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _quality == 0 else entry["cast_shadow"]

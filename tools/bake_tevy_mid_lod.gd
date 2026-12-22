extends SceneTree
## Offline bake of the existing imported LOD index buffers. No modification of the source asset.
func _initialize():
	var source := load("res://assets/models/tevy_snowy_pine/snowy_pine.res") as ArrayMesh
	var packed_surfaces: Array = source.get("_surfaces")
	var mesh := ArrayMesh.new()
	var count := 0
	for i in source.get_surface_count():
		var data: Dictionary = packed_surfaces[i]
		var lods: Array = data["lods"]
		var bytes: PackedByteArray = lods[1]
		var stride := int(data["index_data"].size() / data["index_count"])
		var indices := PackedInt32Array()
		indices.resize(bytes.size() / stride)
		for n in indices.size():
			indices[n] = bytes.decode_u16(n*stride) if stride == 2 else bytes.decode_u32(n*stride)
		var arrays := source.surface_get_arrays(i)
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(source.surface_get_primitive_type(i),arrays)
		count += indices.size()/3
	mesh.custom_aabb = source.get_aabb()
	var path = "res://assets/models/tevy_snowy_pine/snowy_pine_mid_lod.res"
	var err = ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)
	print("LOD_BAKE triangles=",count," result=",err," bounds=",mesh.get_aabb())
	quit(err)

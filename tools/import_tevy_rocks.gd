extends SceneTree
## Converts decoded CC0 Tevy boulder GLBs into standalone ArrayMesh resources for the lake shore.
const NAMES := ["snowy-boulder", "granite-boulder", "half-buried-boulder", "erratic-boulder"]
const OUT_DIR := "res://assets/models/lake_rocks/"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var failed := 0
	for rock_name in NAMES:
		var src := "res://backups/lake_ice_20261218/converted/%s.glb" % rock_name
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(src, state) != OK:
			print("ROCK_FAIL load ", rock_name)
			failed += 1
			continue
		var scene := doc.generate_scene(state)
		var nodes := scene.find_children("*", "MeshInstance3D", true, false)
		var bounds := AABB()
		var first := true
		for node in nodes:
			var n := node as MeshInstance3D
			var b: AABB = n.transform * n.mesh.get_aabb()
			bounds = b if first else bounds.merge(b)
			first = false
		var importer := ImporterMesh.new()
		var tris := 0
		for node in nodes:
			var n := node as MeshInstance3D
			for i in n.mesh.get_surface_count():
				var arrays := n.mesh.surface_get_arrays(i)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				for k in verts.size():
					verts[k] = n.transform * verts[k] - Vector3(0.0, bounds.position.y, 0.0)
				arrays[Mesh.ARRAY_VERTEX] = verts
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				for k in normals.size():
					normals[k] = (n.transform.basis.inverse().transposed() * normals[k]).normalized()
				arrays[Mesh.ARRAY_NORMAL] = normals
				var material := n.mesh.surface_get_material(i)
				if material is StandardMaterial3D:
					print("ROCK_MAT ", rock_name, " albedo=", material.albedo_texture, " normal=", material.normal_texture, " orm=", material.roughness_texture)
				var indices = arrays[Mesh.ARRAY_INDEX]
				tris += int(indices.size() / 3) if indices != null else int(verts.size() / 3)
				importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, material, "%s_%d" % [rock_name, i])
		importer.generate_lods(25.0, 60.0, [])
		var merged := importer.get_mesh()
		var out_path: String = OUT_DIR + String(rock_name) + ".res"
		var err := ResourceSaver.save(merged, out_path, ResourceSaver.FLAG_COMPRESS)
		print("ROCK_OK ", rock_name, " tris=", tris, " bounds=", merged.get_aabb(), " surfaces=", merged.get_surface_count(), " save=", err)
		scene.free()
	quit(failed)

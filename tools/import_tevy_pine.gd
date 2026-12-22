extends SceneTree
func _initialize() -> void:
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	if doc.append_from_file("res://backups/ch01_tevy_pines_20261218/converted/snowy_pine_decoded.glb",state)!=OK:
		quit(1)
		return
	var scene:=doc.generate_scene(state)
	var nodes:=scene.find_children("*","MeshInstance3D",true,false)
	var bounds:=AABB()
	for node in nodes:
		var n:=node as MeshInstance3D
		var b:=n.transform*n.mesh.get_aabb()
		bounds=b if not bounds.has_volume() else bounds.merge(b)
	var pivot_y:=bounds.position.y
	var importer:=ImporterMesh.new()
	var tris:=0
	for node in nodes:
		var n:=node as MeshInstance3D
		for i in n.mesh.get_surface_count():
			var arrays:=n.mesh.surface_get_arrays(i)
			var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			for k in verts.size():
				verts[k]=n.transform*verts[k]-Vector3(0,pivot_y,0)
			arrays[Mesh.ARRAY_VERTEX]=verts
			var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			for k in normals.size():
				normals[k]=(n.transform.basis.inverse().transposed()*normals[k]).normalized()
			arrays[Mesh.ARRAY_NORMAL]=normals
			var material:=n.mesh.surface_get_material(i)
			if material is StandardMaterial3D:
				print("MATERIAL ",material.resource_name," albedo=",material.albedo_texture," normal=",material.normal_texture)
			tris+=int(arrays[Mesh.ARRAY_INDEX].size()/3)
			importer.add_surface(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},material,n.name+"_"+str(i))
	importer.generate_lods(25.0,60.0,[])
	for i in importer.get_surface_count():
		print("LOD_SURFACE ",i," levels=",importer.get_surface_lod_count(i))
	var merged:=importer.get_mesh()
	print("TEVY_MESH tris=",tris," bounds=",merged.get_aabb()," surfaces=",merged.get_surface_count())
	var err:=ResourceSaver.save(merged,"res://assets/models/tevy_snowy_pine/snowy_pine.res",ResourceSaver.FLAG_COMPRESS)
	scene.free()
	print("TEVY_SAVE=",err)
	quit(err)
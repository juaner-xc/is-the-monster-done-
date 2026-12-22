extends SceneTree
func _initialize():
	var mesh = load("res://assets/models/tevy_snowy_pine/snowy_pine.res")
	print("MESH ",mesh," surfaces=",mesh.get_surface_count()," LODS_METHOD=",mesh.has_method("surface_get_lods"))
	for i in mesh.get_surface_count():
		var arrays = mesh.surface_get_arrays(i)
		print("SURFACE ",i," verts=",arrays[Mesh.ARRAY_VERTEX].size()," indices=",arrays[Mesh.ARRAY_INDEX].size()," MATERIAL=",mesh.surface_get_material(i))
		if mesh.has_method("surface_get_lods"):
			for k in mesh.surface_get_lods(i):
				print("LOD ",k," indices=",mesh.surface_get_lods(i)[k].size())
	quit()

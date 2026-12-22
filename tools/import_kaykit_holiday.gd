extends SceneTree
const MODELS = ["christmas_tree","christmas_tree_decorated","present_A_red","present_B_green","present_C_yellow","lantern_decorated"]
func _initialize() -> void:
	for name_ in MODELS:
		var doc:=GLTFDocument.new()
		var state:=GLTFState.new()
		var path: String = "res://backups/ch01_kaykit_holiday_20261218/converted/" + name_ + ".gltf"
		if doc.append_from_file(path,state)!=OK:
			quit(1)
			return
		var scene:=doc.generate_scene(state)
		var nodes:=scene.find_children("*","MeshInstance3D",true,false)
		if scene is MeshInstance3D:
			nodes.push_front(scene)
		if nodes.size()!=1:
			push_error("Unexpected mesh count for "+name_)
			scene.free()
			quit(2)
			return
		var source:Mesh=(nodes[0] as MeshInstance3D).mesh
		var importer:=ImporterMesh.new()
		var tris:=0
		for i in source.get_surface_count():
			var arr:=source.surface_get_arrays(i)
			tris+=int(arr[Mesh.ARRAY_INDEX].size()/3)
			var mat:=source.surface_get_material(i)
			importer.add_surface(Mesh.PRIMITIVE_TRIANGLES,arr,[],{},mat,name_+"_"+str(i))
		if name_.begins_with("christmas_tree"):
			importer.generate_lods(25.0,60.0,[])
		var mesh:=importer.get_mesh()
		var err:=ResourceSaver.save(mesh,"res://assets/models/kaykit_holiday/"+name_+".res",ResourceSaver.FLAG_COMPRESS)
		print("KAYKIT ",name_," tris=",tris," bounds=",mesh.get_aabb()," status=",err)
		scene.free()
		if err!=OK:
			quit(3)
			return
	quit()
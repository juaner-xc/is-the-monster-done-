extends SceneTree
func _initialize() -> void:
	for i in range(1,6):
		var name_ := "PineTree_Snow_%d" % i
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file("res://backups/ch01_quaternius_castle_20261218/" + name_ + ".glb", state) != OK:
			quit(1)
			return
		var scene := doc.generate_scene(state)
		var nodes := scene.find_children("*","MeshInstance3D",true,false)
		if scene is MeshInstance3D:
			nodes.push_front(scene)
		if nodes.size() != 1:
			scene.free()
			quit(2)
			return
		var mesh := (nodes[0] as MeshInstance3D).mesh as ArrayMesh
		var err := ResourceSaver.save(mesh,"res://assets/models/quaternius_snow_pines/" + name_ + ".res", ResourceSaver.FLAG_COMPRESS)
		print("QUATERN_PINE ",name_," bounds=",mesh.get_aabb()," surfaces=",mesh.get_surface_count()," err=",err)
		scene.free()
		if err != OK:
			quit(3)
			return
	quit()

extends SceneTree
const NAMES = ["blue_spruce","snow_spruce","blue_pine","snow_pine","frost_bush","snow_bush"]
func _initialize() -> void:
	for model in NAMES:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var source: String = "res://backups/ch01_forest_pack_20261218/converted/" + model + ".glb"
		var err := doc.append_from_file(source,state)
		if err != OK:
			push_error("GLB load failed: " + model)
			quit(1)
			return
		var scene := doc.generate_scene(state)
		var nodes := scene.find_children("*","MeshInstance3D",true,false)
		if scene is MeshInstance3D:
			nodes.push_front(scene)
		if nodes.size()!=1:
			push_error("Unexpected mesh count: " + model)
			scene.free()
			quit(2)
			return
		var mesh := (nodes[0] as MeshInstance3D).mesh as ArrayMesh
		if mesh == null or not mesh.get_aabb().has_volume():
			push_error("Invalid mesh: " + model)
			scene.free()
			quit(3)
			return
		err = ResourceSaver.save(mesh,"res://assets/models/ch01_winter_forest/" + model + ".res")
		print("FOREST_IMPORT ",model," surfaces=",mesh.get_surface_count()," bounds=",mesh.get_aabb()," status=",err)
		scene.free()
		if err != OK:
			quit(4)
			return
	quit()
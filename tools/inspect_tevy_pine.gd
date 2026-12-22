extends SceneTree
func _initialize() -> void:
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	var err:=doc.append_from_file("res://backups/ch01_tevy_pines_20261218/converted/snowy_pine_decoded.glb",state)
	print("TEVY_LOAD=",err)
	for method in ClassDB.class_get_method_list("ImporterMesh"):
		if method.name in ["generate_lods","add_surface","get_mesh","get_surface_lod_count"]:
			print("METHOD ",method)
	if err!=OK:
		quit(1)
		return
	var scene:=doc.generate_scene(state)
	print("TEVY_ROOT=",scene)
	for n in scene.find_children("*","MeshInstance3D",true,false):
		print("TEVY_MESH ",n.name," ",n.transform," ",n.mesh.get_aabb()," surfaces=",n.mesh.get_surface_count())
	scene.free()
	quit()
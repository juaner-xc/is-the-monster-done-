extends SceneTree
func _initialize():
	var im = ImporterMesh.new()
	for method in im.get_method_list():
		if "lod" in String(method.name) or "surface" in String(method.name):
			print(method.name," ",method.args)
	var mesh = load("res://assets/models/tevy_snowy_pine/snowy_pine.res")
	for prop in mesh.get_property_list():
		if "surface" in String(prop.name):
			print("PROP ",prop.name)
			var value=mesh.get(prop.name)
			if value is Dictionary:
				print("KEYS ",value.keys())
				if value.has("lods"):
					print("LODS ",value.lods.size())
			elif value is Array:
				print("ARRAY ",value.size())
				if value.size()>0 and value[0] is Dictionary:
					print("KEYS ",value[0].keys())
	quit()

extends SceneTree
func _initialize():
	var mesh = load("res://assets/models/tevy_snowy_pine/snowy_pine.res")
	var surfaces = mesh.get("_surfaces")
	for i in surfaces.size():
		var s = surfaces[i]
		print("SURFACE ",i," original=",s.index_count," lod_type=",typeof(s.lods)," lod_len=",s.lods.size())
		for lod in s.lods:
			if lod is Dictionary:
				print("keys=",lod.keys())
				for k in lod:
					var v=lod[k]
					print(k,":",v.size() if v is PackedByteArray or v is PackedInt32Array else v)
			elif lod is PackedByteArray:
				print("bytes=",lod.size())
			else:
				print("lod type=",typeof(lod)," value=",lod)
	quit()

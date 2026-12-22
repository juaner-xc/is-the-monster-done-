extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var node=Node3D.new()
	root.add_child(node)
	var camera=Camera3D.new()
	node.add_child(camera)
	camera.position=Vector3(0,1.2,2)
	camera.look_at(Vector3.ZERO)
	camera.current=true
	var mesh=MeshInstance3D.new()
	var q=QuadMesh.new()
	var m=ShaderMaterial.new()
	m.shader=load("res://assets/shaders/chapter_one_footprint.gdshader")
	q.material=m
	mesh.mesh=q
	node.add_child(mesh)
	var light=DirectionalLight3D.new()
	node.add_child(light)
	light.rotation_degrees=Vector3(-45,30,0)
	for i in 12:
		await process_frame
	print("FOOTPRINT_SHADER_RENDER_OK")
	quit()

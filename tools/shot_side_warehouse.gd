extends Node
var scene: Node
func _ready():
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	scene=load("res://scenes/chapter2/volcano_cave.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1.5).timeout
	scene.set("riding",false)
	var ride=scene.get("_ride_tween")
	if ride != null and ride.is_valid(): ride.kill()
	scene.set_process(false)
	var p: CavePlayer=scene.get("player")
	p.movement_locked=true
	p.global_position=Vector3(-63,0.7,20)
	p.set_physics_process(false)
	for c in scene.find_children("*","CanvasLayer",true,false):
		c.visible=false
	var site:Node3D=scene.get("abandoned_warehouse")
	var cam:=Camera3D.new()
	cam.fov=67
	cam.far=280
	add_child(cam)
	cam.current=true
	var views=[
		["warehouse_approach",Vector3(7,3.4,0),Vector3(-17,1.8,0)],
		["warehouse_overview",Vector3(7,13,14),Vector3(-11,0.0,1.0)],
		["warehouse_inside",Vector3(-12.9,2.2,-0.5),Vector3(-25.0,1.6,0)],
		["warehouse_routes",Vector3(2.0,7.3,10.5),Vector3(-7,0.1,1.4)]]
	for i in views.size():
		var v=views[i]
		if i==3:
			site.freeze_channel()
			site.inflate_dough()
			await get_tree().create_timer(1.2).timeout
		cam.global_position=site.to_global(v[1])
		cam.look_at(site.to_global(v[2]))
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img:=get_viewport().get_texture().get_image()
		if img != null:
			img.save_png("res://ch02_shots/"+str(v[0])+".png")
			print("SHOT "+str(v[0]))
	get_tree().quit(0)

extends SceneTree
const Hero=preload("res://scripts/player.gd")
const Cave=preload("res://scripts/chapter2/cave_player.gd")
func _initialize(): call_deferred("verify")
func solid(parent:Node3D, at:Vector3, size_:Vector3)->void:
 var b=StaticBody3D.new()
 var c=CollisionShape3D.new()
 var s=BoxShape3D.new();s.size=size_;c.shape=s
 parent.add_child(b);b.add_child(c);b.position=at
func verify():
 var world=Node3D.new();root.add_child(world);current_scene=world
 solid(world,Vector3(0,-.5,0),Vector3(30,1,30))
 solid(world,Vector3(5,1,0),Vector3(1,2,1))
 var b=Hero.new();world.add_child(b);b.position=Vector3(0,.12,0)
 await create_timer(.45).timeout
 b.position=Vector3(2.6,.12,0)
 await create_timer(.45).timeout
 b.position=Vector3(4.0,.12,0)
 await create_timer(.15).timeout
 var landing=b.unstuck.choose_landing(b)
 print("HISTORY=",b.unstuck.history," LANDING=",landing)
 var hp=b.health
 var key=InputEventKey.new();key.physical_keycode=KEY_H;key.pressed=true
 Input.parse_input_event(key)
 await create_timer(.22).timeout
 key=InputEventKey.new();key.physical_keycode=KEY_H;key.pressed=false;Input.parse_input_event(key)
 print("AFTER=",b.position," COOLDOWN=",b.unstuck.cooldown," HEALTH=",b.health)
 var ok=landing!=Vector3.INF and Vector2(b.position.x-landing.x,b.position.z-landing.z).length()<.4 and b.unstuck.cooldown>0 and hp==b.health
 b.queue_free()
 await process_frame
 var cave=Cave.new();world.add_child(cave);cave.position=Vector3(0,.12,0)
 await create_timer(.45).timeout
 cave.position=Vector3(2.6,.12,0)
 await create_timer(.45).timeout
 cave.position=Vector3(4.0,.12,0)
 await create_timer(.15).timeout
 landing=cave.unstuck.choose_landing(cave)
 key=InputEventKey.new();key.physical_keycode=KEY_H;key.pressed=true;Input.parse_input_event(key)
 await create_timer(.22).timeout
 print("CAVE_LANDING=",landing," AFTER=",cave.position," COOLDOWN=",cave.unstuck.cooldown)
 ok=ok and landing!=Vector3.INF and Vector2(cave.position.x-landing.x,cave.position.z-landing.z).length()<.4 and cave.unstuck.cooldown>0
 quit(0 if ok else 1)
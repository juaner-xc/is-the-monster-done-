extends Node3D
const MagicFX = preload("res://scripts/final_boss_magic_fx.gd")
const Syrup = preload("res://scripts/cooking_syrup.gd")
const Steam = preload("res://scripts/snow_steam.gd")
const Impact = preload("res://scripts/impact_ring_3d.gd")
const GAP := -47.0
const WIDTH := 2.8
const GOLD := Color("ffe4a0")
const PURPLE := Color("c654e5")

class ReactionNode extends StaticBody3D:
	var controller: Node3D
	var kind := ""
	var spent := false
	func receive_ice_hit(_at: Vector3) -> void:
		if kind == "hot" and not spent:
			controller.resolve_node(self)
	func heat_distance(at: Vector3) -> float:
		return Vector2(at.x-global_position.x,at.z-global_position.z).length()
	func receive_fire_ring() -> void:
		if spent: return
		if kind == "ice": controller.resolve_node(self)
		elif kind == "vent": controller.ignite_vent()
	func receive_pan_swing(hero: Node3D, forward: Vector3) -> void:
		if kind != "shield" or spent: return
		var d := global_position-hero.global_position
		d.y=0.0
		if d.length()<3.4 and forward.dot(d.normalized())> -0.1:
			if hero.pan_heat.has_wok_breath(): controller.resolve_node(self)
			else: controller.host.show_notice("连续挥锅蓄热，在旺火锅气状态下重击节点。")

var host: Node3D
var act := 0
var active := false
var completed := false
var original_floor: CollisionShape3D
var bridge
var nodes: Array[ReactionNode] = []
var vent: ReactionNode
var vent_energy := 0.0
var jump_lock := 0.0
var bridged := false
var crossed := false
var age := 0.0
var pulse_time := 6.0
var pulse: MeshInstance3D
var pulse_z := -64.0
var pulse_hit := false
var pulse_windup := 0.0
var plates: Array[Node3D] = []
var motes: Array[Node3D] = []
var snapshots: Array = []
var orb: Node3D
var orb_material: ShaderMaterial
var table_fragments: Array[Node3D] = []
var charge := 0
var ultimate_time := -1.0
var cue := ""

func setup(hall: Node3D,stage: int) -> void:
	host=hall
	act=stage
	active=true
	name="FinalAct%d" % (stage+1)
	host.player.set_meta("final_acts",self)
	var light := OmniLight3D.new()
	light.light_color=Color("f15bae") if act==1 else GOLD
	light.light_energy=1.15
	light.omni_range=21.0
	add_child(light)
	light.global_position=Vector3(0,5,-50)
	_make_plates()
	if act==1: _begin_act2()
	else: _begin_act3()

func allow_reserve(id: String) -> bool:
	return active and not completed and id in ["fire_ring","ice_shot"]

func _begin_act2() -> void:
	# Split banquet tabletop, suspended over the broken floor. Purely visual.
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var fragment := Node3D.new()
		add_child(fragment)
		fragment.global_position = Vector3(side*2.7,2.1,-47.5)
		_box(fragment,Vector3.ZERO,Vector3(1.9,0.24,5.4),Color("764d37"))
		_box(fragment,Vector3(0,0.16,0),Vector3(0.4,0.04,5.4),Color("a24c4e"))
		for j in 3:
			_box(fragment,Vector3(side*(0.8+0.15*j),0.02,(j-1)*1.2),Vector3(0.5,0.2,0.8),Color("58362b"))
		fragment.rotation.z = side*0.18
		table_fragments.append(fragment)
		create_tween().tween_property(fragment,"position",Vector3(side*6.8,4.2,-49.0),3.5).set_trans(Tween.TRANS_SINE)
	host.boss.resume_valve_defense()
	host.boss.global_position=Vector3(0,0.12,-61)
	host.boss.reset_physics_interpolation()
	_teleport_player(Vector3(0,0.15,-41))
	MagicFX.fracture(self,Vector3(0,0.17,GAP),Vector2(40,2.6),PURPLE)
	for side in [-1.0,1.0]:
		var tear := MagicFX.fracture(self,Vector3(side*17.7,2.8,-53),Vector2(12,3.1),PURPLE)
		tear.rotation = Vector3(0,PI*0.5,0.32*side)
	MagicFX.sound(self,host.boss.global_position,"cast")
	crossed = true
	cue="第二阶段 · 跳跃或闪避冲击波，反击末席"
	host.show_notice("第二阶段 · 倾覆")
	host.battle_subtitle("末席","他把魔法交给了你们！可你们还是在不断地丢弃别人！")

func _teleport_player(at: Vector3) -> void:
	host.player.global_position=at
	host.player.velocity=Vector3.ZERO
	host.player.reset_physics_interpolation()

func _open_gap() -> void:
	original_floor=host.council_arena.get_node_or_null("ArenaCollision/FinalActFloor")
	if original_floor!=null:
		original_floor.set_deferred("disabled",true)
		var floor:=StaticBody3D.new()
		add_child(floor)
		for extent in [Vector2(-65,GAP-WIDTH/2),Vector2(GAP+WIDTH/2,-28)]:
			var shape:=CollisionShape3D.new()
			var box:=BoxShape3D.new()
			box.size=Vector3(42.8,0.8,extent.y-extent.x)
			shape.shape=box
			floor.add_child(shape)
			shape.position=Vector3(0,-0.4,(extent.x+extent.y)/2)
	_box(self,Vector3(0,0.065,GAP),Vector3(42,0.06,WIDTH),Color("15081d"))
	for side in [-1.0,1.0]:
		for i in 26:
			var x:= -20.0+i*1.6
			var z: float=GAP+side*(WIDTH/2+0.13*sin(i*2.2))
			var crack:=_box(self,Vector3(x,0.12,z),Vector3(1.66,0.045,0.14),Color("ea57b9"))
			crack.rotation.y=0.16*sin(i*3.0)
		var fragment:=_box(self,Vector3(side*9,0.65,GAP+side*3.4),Vector3(5,0.25,1.8),Color("653736"))
		fragment.rotation.z=side*0.25

func try_bridge() -> bool:
	if crossed or not active or act!=1 or completed: return false
	var at: Vector3=host.player.global_position
	if absf(at.x)>3.5 or absf(at.z-GAP)>4 or absf(at.z-GAP)<WIDTH/2: return false
	if is_instance_valid(bridge) and not bridge.is_queued_for_deletion():
		host.show_notice("糖浆已经铺好 · 使用冰沙弹凝固")
		return true
	if not host.player.spend_dish(FoodData.SYRUP_TOOL): return false
	host.player._play_pan_swing()
	bridge=Syrup.new()
	add_child(bridge)
	bridge.global_position=Vector3(0,0.14,GAP)
	host.show_notice("糖浆已倒入裂隙 · 冰沙弹凝固后可踩踏")
	return true

func _target(kind: String,at: Vector3,c: Color,caption: String) -> ReactionNode:
	var t:=ReactionNode.new()
	t.controller=self
	t.kind=kind
	t.collision_layer=32
	t.collision_mask=0
	add_child(t)
	t.global_position=at
	var shape:=CollisionShape3D.new()
	var bs:=BoxShape3D.new()
	bs.size=Vector3(1.5,1.8,1.5)
	shape.shape=bs
	shape.position.y=0.8
	t.add_child(shape)
	var crystal:=PrismMesh.new()
	crystal.size=Vector3(1.3,1.9,1.3)
	var m:=_mesh(t,crystal,c,Vector3.UP*0.8)
	m.rotation.y=PI/4
	_ring(t,Vector3.UP*0.07,1.17,c)
	MagicFX.sigil(t,1.6,c,Vector3.UP*0.10,1.1)
	MagicFX.motes(t,Vector3.UP*0.9,c,0.55,24)
	MagicFX.glow(t,Vector3.UP*0.9,2.65,Color(c,0.45))
	_label(t,caption,Vector3.UP*2.1,c)
	if kind in ["ice","vent"]: t.add_to_group("cooking_heat_targets")
	if kind=="shield": t.add_to_group("snow_pan_targets")
	if kind!="vent": nodes.append(t)
	return t

func try_heat_shot(hero: Node3D,camera: Camera3D) -> bool:
	if not active or act!=1 or completed or not is_instance_valid(vent) or camera==null or not Input.is_action_pressed("main_skill"): return false
	var a:=camera.global_position
	var dest:=vent.global_position+Vector3.UP*0.65
	var dir:=dest-a
	if dir.length()>28 or (-camera.global_basis.z).angle_to(dir.normalized())>deg_to_rad(13): return false
	var query:=PhysicsRayQueryParameters3D.create(a,dest,33,[hero.get_rid()])
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider!=vent: return false
	_beam(hero.staff_shot_origin(),dest,Color("ff9955"))
	hero.play_hero_action(&"Cast")
	ignite_vent()
	return true

func ignite_vent() -> void:
	if active and act==1 and not completed and is_instance_valid(vent):
		vent_energy=7.0
		Steam.burst_on_snow(self,vent.global_position,Vector3.UP)
		host.show_notice("蒸汽口已激活 · 接近被托举，躲避横扫")

func resolve_node(t: ReactionNode) -> void:
	if not active or act!=1 or completed or t.spent: return
	t.spent=true
	t.hide()
	t.set_deferred("collision_layer",0)
	_burst(t.global_position+Vector3.UP,GOLD,3.0)
	Steam.burst_on_snow(self,t.global_position,Vector3.UP)
	host.pressure=maxf(0.0,host.pressure-9.0)
	host.boss.health=maxf(100.0,host.boss.health-42.0)
	host.show_notice("魔力节点已断开 · %d/3" % _resolved())

func _resolved() -> int:
	var count:=0
	for t in nodes:
		if t.spent: count+=1
	return count

func _tick_act2(delta: float) -> void:
	_tick_pulse(delta)
	cue = "第二阶段 · 被遗弃的盛宴 | 跳跃或闪避冲击波，反击末席"


func _begin_act3() -> void:
	host.boss.start_final_duel()
	host.boss.global_position=Vector3(0,0.12,-54)
	host.boss.reset_physics_interpolation()
	_teleport_player(Vector3(0,0.15,-40))
	for child in host.boss.model.get_children():
		if child is Node3D:
			snapshots.append([child,child.visible])
			child.hide()
	orb=Node3D.new()
	add_child(orb)
	orb.global_position=host.boss.global_position+Vector3.UP*1.85
	var ball:=SphereMesh.new()
	ball.radius=1.1
	ball.height=2.2
	var core_mesh := _mesh(orb,ball,Color("7236af"),Vector3.ZERO)
	orb_material = MagicFX.spectral(core_mesh,Color("c77aff"),1.0)
	MagicFX.glow(orb,Vector3.ZERO,5.3,Color(0.35,0.08,0.82,0.46))
	MagicFX.motes(orb,Vector3.ZERO,Color("bd8eff"),1.5,28)
	for i in 3:
		var r:=_ring(orb,Vector3.ZERO,1.6+i*0.4,GOLD if i==1 else PURPLE)
		r.rotation=Vector3(i*0.7,i*0.5,i*0.9)
	charge = 5
	for i in 0:
		var angle:=TAU*i/5
		var m:=Node3D.new()
		add_child(m)
		m.global_position=Vector3(cos(angle)*11,0.8,-48+sin(angle)*9.5)
		var sphere:=SphereMesh.new()
		sphere.radius=0.27
		sphere.height=0.54
		_mesh(m,sphere,GOLD,Vector3.ZERO)
		_ring(m,Vector3.ZERO,0.57,Color("bbeaff"))
		MagicFX.glow(m,Vector3.ZERO,1.4,Color("fff0a3"))
		MagicFX.sigil(m,0.8,GOLD,Vector3.DOWN*0.62,0.8)
		_label(m,["雪原 · 愿望","火山 · 互助","料理 · 创造","旅程 · 选择","奶蛙 · 自己"][i],Vector3.UP*0.85,GOLD)
		motes.append(m)
	add_to_group("snow_pan_targets")
	cue="第三阶段 · 百年长夜 | 攻击魔力核心"
	host.show_notice("第三阶段 · 百年长夜")
	host.battle_subtitle("末席","他明明说过，那天晚上会回来吃饭的……")

func on_boss_hit(amount: float) -> void:
	if not active or completed or ultimate_time >= 0: return
	if act == 1:
		host.boss.health = maxf(100.0, host.boss.health - amount)
		if host.boss.health <= 100.0:
			completed = true
			host.boss.hold_defense()
			host.pressure_stage = 2
			host.pressure = 15.0
			host._start_later_act.call_deferred(2)
	elif act == 2:
		# Elemental reactions and ordinary attacks both wear down the exposed core.
		host.boss.health = maxf(0.0, host.boss.health - amount)
		if host.boss.health <= 0.0:
			ultimate_time = 0.0
			MagicFX.awakening(self, host.player)
			_clear_pulse()
			host.boss.hold_defense()
			host.player.invulnerable_time = 5.0
			host.battle_subtitle("奶蛙", "我不知道他为什么没有回来。但我不想让你继续一个人留在这里。")


func receive_pan_swing(_hero: Node3D, _forward: Vector3) -> void:
	# The last strike is handled by the normal damage signal, without a heat gate.
	pass


func _tick_act3(delta: float) -> void:
	var hero=host.player
	orb.global_position=host.boss.global_position+Vector3.UP*1.85
	orb.rotation.y+=delta*0.8
	if ultimate_time>=0:
		var last:=ultimate_time
		ultimate_time+=delta
		hero.invulnerable_time=maxf(hero.invulnerable_time,0.3)
		if last<0.65 and ultimate_time>=0.65:
			Steam.burst_on_snow(self,hero.global_position,Vector3.UP)
			_burst(hero.global_position,Color("a6eaff"),5)
			hero.velocity.y=10.0
		if last<1.4 and ultimate_time>=1.4:
			_beam(hero.global_position+Vector3.UP,host.boss.global_position+Vector3.UP*1.8,GOLD)
			_burst(host.boss.global_position+Vector3.UP*1.5,GOLD,8)
			_burst(host.boss.global_position+Vector3.UP*0.4,Color("8adfff"),6)
			host.boss.health=0
			MagicFX.sound(self,orb.global_position,"gold")
			var dissolve_tween := create_tween().set_parallel(true)
			dissolve_tween.tween_method(func(value: float):
				if is_instance_valid(orb_material): orb_material.set_shader_parameter("dissolve", value), 0.0, 1.0, 0.9)
			dissolve_tween.tween_property(orb,"scale",Vector3.ONE*0.05,0.9)
			host.hall_music.stop()
			host.stop_boss_music(1.6)
			host.plate_clink.global_position=host.boss.global_position
			host.plate_clink.play()
		if ultimate_time>=2.5:
			completed=true
			host.vent_ready=true
			host.final_gambit=true
			host.boss.hold_defense()
			host.pressure=0
			cue="终击成功 · 魔力连接已切断"
			host._set_phase(host.Phase.DEFENSE)
			host.show_notice("无名之宴 · 魔力连接已切断")
			host._finish_defense_story.call_deferred()
		return
	for i in motes.size():
		var m:=motes[i]
		if not is_instance_valid(m): continue
		m.position.y=0.8+sin(age*2.5+i)*0.2
		if hero.global_position.distance_to(m.global_position)<1.6:
			charge+=1
			_burst(m.global_position,GOLD,1.5)
			m.queue_free()
			motes[i]=null
			host.show_notice("逸散魔力回应 · %d/5" % charge)
	_tick_pulse(delta)
	cue="第三阶段 · 百年长夜 | 反制裸露的魔力核心"
	if age>4:
		for i in range(mini(int((age-4)/0.75)+1,14)):
			if is_instance_valid(plates[i]):
				_burst(plates[i].global_position,PURPLE,1.8)
				plates[i].queue_free()
				plates[i]=null

func tick(delta: float) -> void:
	if not active or completed: return
	age+=delta
	if act==1: _tick_act2(delta)
	else: _tick_act3(delta)
	for i in plates.size():
		var p:=plates[i]
		if not is_instance_valid(p): continue
		var a:=TAU*i/14+age*0.24
		p.global_position=Vector3(cos(a)*13,3.5+sin(age+i)*0.5+minf(age*0.2,1.7),-48+sin(a)*10)
		p.rotation.y=a
		p.rotation.z=sin(a)*0.25

func _tick_pulse(delta: float) -> void:
	if is_instance_valid(pulse):
		if pulse_windup>0:
			pulse_windup-=delta
			if pulse_windup <= 0.0:
				MagicFX.burst(self, Vector3(0, 0.12, pulse_z), PURPLE, 3.5)
			return
		pulse_z+=12*delta
		pulse.position.z=pulse_z
		var hero=host.player
		if not pulse_hit and absf(hero.global_position.z-pulse_z)<0.9 and hero.global_position.y<1.55:
			pulse_hit=true
			hero.take_damage(20)
		if pulse_z> -28:
			_clear_pulse()
			pulse_time=5.2
		return
	pulse_time-=delta
	if pulse_time>0: return
	pulse_z=-64
	pulse_windup=1.4
	pulse_hit=false
	pulse=_box(self,Vector3(0,0.43,pulse_z),Vector3(41,0.65,0.6),PURPLE)
	var mat := pulse.material_override as StandardMaterial3D
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color=Color(PURPLE,0.24)
	var wave := MagicFX.lane(pulse,0.95,41.0,PURPLE)
	wave.rotation.y=PI/2.0
	var vertical := MagicFX.quad(pulse,Vector2(41.0,1.3),Vector3.ZERO,preload("res://shaders/final_magic_lane.gdshader"),PURPLE)
	vertical.rotation.x=0.0
	for i in 9:
		MagicFX.glow(pulse,Vector3(-19.0+i*4.75,0,0),2.6,Color(PURPLE,0.38))
	host.show_notice("横扫魔力冲击波 · 蒸汽升空或及时闪避" if act==1 else "魔力冲击波 · 跳跃或闪避")

func _clear_pulse() -> void:
	if is_instance_valid(pulse): pulse.queue_free()
	pulse=null

func _restore_floor() -> void:
	if is_instance_valid(original_floor): original_floor.set_deferred("disabled",false)
	original_floor=null

func stop() -> void:
	active=false
	_restore_floor()
	_clear_pulse()
	if is_instance_valid(host.player) and host.player.has_meta("final_acts") and host.player.get_meta("final_acts")==self:
		host.player.remove_meta("final_acts")
	for entry in snapshots:
		if is_instance_valid(entry[0]): entry[0].visible=entry[1]
	snapshots.clear()
	remove_from_group("snow_pan_targets")
	hide()

func _make_plates() -> void:
	for i in 14:
		var p:=Node3D.new()
		add_child(p)
		p.global_position=Vector3(cos(TAU*i/14)*13,3.5,-48+sin(TAU*i/14)*10)
		var disk:=CylinderMesh.new()
		disk.top_radius=0.63
		disk.bottom_radius=0.51
		disk.height=0.11
		_mesh(p,disk,Color("d3b68d"),Vector3.ZERO)
		_ring(p,Vector3.UP*0.07,0.57,GOLD)
		var lid:=SphereMesh.new()
		lid.radius=0.48
		lid.height=0.65
		_mesh(p,lid,PURPLE,Vector3.UP*0.35)
		if i%3==0:
			MagicFX.sigil(p,0.85,PURPLE,Vector3.DOWN*0.15,0.72)
		plates.append(p)

func _mesh(parent: Node3D,mesh: Mesh,c: Color,at: Vector3) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=c
	mat.emission_enabled=true
	mat.emission=c
	mat.emission_energy_multiplier=0.6
	m.mesh=mesh
	m.material_override=mat
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.position=at
	return m

func _box(parent: Node3D,at: Vector3,size_: Vector3,c: Color) -> MeshInstance3D:
	var mesh:=BoxMesh.new()
	mesh.size=size_
	return _mesh(parent,mesh,c,at)

func _ring(parent: Node3D,at: Vector3,radius: float,c: Color) -> MeshInstance3D:
	var mesh:=TorusMesh.new()
	mesh.inner_radius=maxf(0.01,radius-0.09)
	mesh.outer_radius=radius
	mesh.rings=48
	mesh.ring_segments=6
	return _mesh(parent,mesh,c,at)

func _label(parent: Node3D,caption: String,at: Vector3,c: Color) -> Label3D:
	var label:=Label3D.new()
	label.text=caption
	label.font=preload("res://assets/ui/fonts/SourceHanSerifCN-Regular.otf")
	label.font_size=36
	label.outline_size=8
	label.pixel_size=0.008
	label.modulate=c
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)
	label.position=at
	return label

func _beam(a: Vector3,b: Vector3,c: Color) -> void:
	MagicFX.bolt(self,a,b,c,0.14)
	var root:=Node3D.new()
	add_child(root)
	var beam:=_box(root,(a+b)*0.5,Vector3(0.18,0.18,a.distance_to(b)),c)
	beam.look_at(b)
	var tween:=root.create_tween()
	tween.tween_property(beam,"scale",Vector3(0.01,0.01,1.0),0.35)
	tween.tween_callback(root.queue_free)

func _burst(at: Vector3,c: Color,radius: float) -> void:
	MagicFX.burst(self,at,c,radius)
	var shock:=Impact.new()
	shock.color=c
	shock.radius=0.7
	shock.expand=radius/0.7
	add_child(shock)
	shock.burst(at)
	var root:=Node3D.new()
	add_child(root)
	root.global_position=at
	var tween:=root.create_tween().set_parallel(true)
	for i in 12:
		var a:=TAU*i/12
		var shard:=_box(root,Vector3.ZERO,Vector3(0.1,0.32,0.1),c)
		tween.tween_property(shard,"position",Vector3(cos(a)*radius,1.2+sin(a*3)*0.4,sin(a)*radius),0.45)
		tween.tween_property(shard,"scale",Vector3.ZERO,0.55)
	tween.chain().tween_callback(root.queue_free)


# Run only the decorative motion during a phase transition; never advance damage timers.
func cinematic_visuals(delta: float) -> void:
	for i in plates.size():
		var p := plates[i]
		if not is_instance_valid(p): continue
		var a: float = TAU*i/14 + float(host.clock) * 0.24
		p.global_position = Vector3(cos(a)*13,4.2+sin(host.clock+i)*0.4,-48+sin(a)*10)
		p.rotation.y = a
		p.rotation.z = sin(a)*0.25
	if is_instance_valid(orb):
		orb.rotation.y += delta*0.8

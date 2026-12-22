extends Node3D
const MagicFX = preload("res://scripts/final_boss_magic_fx.gd")
## First act only. All hit tests use the same heat/ice contracts as the travel kitchen.
const ImpactRing = preload("res://scripts/impact_ring_3d.gd")
const Steam = preload("res://scripts/snow_steam.gd")
const Arena = preload("res://scripts/final_hall_arena.gd")
const Syrup = preload("res://scripts/cooking_syrup.gd")
const DISHES := ["fire_ring", "ice_shot", "dish_caramel_oil", "dish_lava_pudding"]
const NAMES := ["爆炒火圈", "冰沙弹", "焦糖油", "熔岩布丁"]
const CUES := ["火候失控。冰沙弹可以熄灭环上的火焰", "温度不合标准。爆炒火圈可以融化冰晶", "配比错误。引末席攻击油污，立即闪开", "毫无章法。远离布丁，冰沙弹可提前引爆"]

class ReactionTarget extends StaticBody3D:
	var kind := ""
	var on_reaction: Callable
	var spent := false
	func receive_ice_hit(_at: Vector3) -> void:
		if kind in ["fire_ring", "dish_lava_pudding"]:
			react()
	func heat_distance(at: Vector3) -> float:
		return Vector2(global_position.x-at.x, global_position.z-at.z).length()
	func receive_fire_ring() -> void:
		if kind == "ice_shot":
			react()
	func react() -> void:
		if spent or is_queued_for_deletion():
			return
		spent = true
		on_reaction.call(self)

var host: Node3D
var available: Array[String] = []
var order := 0
var delay := 2.6
var age := 0.0
var skill := ""
var center := Vector3.ZERO
var targets: Array[ReactionTarget] = []
var visual: Node3D
var countered := false
var counter_count := 0
var wave_hit := false
var active := false
var cue := ""
var evaluation: Label3D
var cast_light: OmniLight3D

func setup(hall: Node3D, copied: Array[String]) -> void:
	host = hall
	available.assign(copied)
	order = 0
	delay = 2.6
	active = true
	host.boss.defense_impact.connect(_on_boss_impact)
	cast_light = OmniLight3D.new()
	cast_light.light_color = Color("a66cff")
	cast_light.light_energy = 0.7
	cast_light.omni_range = 9.0
	add_child(cast_light)
	evaluation = Label3D.new()
	evaluation.font = preload("res://assets/ui/fonts/SourceHanSerifCN-Regular.otf")
	evaluation.font_size = 48
	evaluation.outline_size = 10
	evaluation.pixel_size = 0.012
	evaluation.modulate = Color("e5b9ff")
	evaluation.outline_modulate = Color("210b34")
	evaluation.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	evaluation.hide()
	add_child(evaluation)

func stop() -> void:
	active = false
	_clear_attack()
	if is_instance_valid(host) and is_instance_valid(host.boss) and host.boss.defense_impact.is_connected(_on_boss_impact):
		host.boss.defense_impact.disconnect(_on_boss_impact)

func tick(delta: float) -> void:
	if not active or available.is_empty():
		return
	cast_light.global_position = host.boss.global_position + Vector3.UP * 2.0
	cast_light.light_energy = lerpf(cast_light.light_energy, 1.8 if not skill.is_empty() else 0.55, minf(1.0, delta*5.0))
	evaluation.global_position = host.boss.global_position + Vector3.UP * 4.25
	evaluation.visible = not skill.is_empty() and age < 1.9
	if skill.is_empty():
		delay -= delta
		if delay <= 0.0:
			_begin(available[order % available.size()])
			order += 1
		return
	age += delta
	match skill:
		"fire_ring":
			var radius := 2.0 + maxf(0.0, age - 1.1) * 5.3
			for i in targets.size():
				var t := targets[i]
				if is_instance_valid(t) and not t.spent:
					var angle := TAU * i / targets.size()
					t.global_position = center + Vector3(cos(angle)*radius, 0.55, sin(angle)*radius)
					t.rotation.y = -angle
					var span := TAU * radius / targets.size()
					var body := t.get_child(1) as MeshInstance3D
					body.scale.z = span + 0.12
					(t.get_child(0).shape as BoxShape3D).size.z = span
					if age >= 1.1 and not wave_hit and absf(_distance(center,host.player.global_position)-radius) < 0.85 and _distance(t.global_position,host.player.global_position) <= span * 0.5 + 0.28 and host.player.global_position.y < 1.5:
						wave_hit = true
						host.player.take_damage(19.0)
			if radius >= 13.0:
				_finish()
		"ice_shot":
			if age >= 1.35 and not wave_hit:
				wave_hit = true
				for t in targets:
					if is_instance_valid(t) and not t.spent:
						_burst(t.global_position, Color("9cdfff"))
						if _distance(t.global_position, host.player.global_position) < 2.15:
							host.player.take_damage(23.0)
			if age >= 3.0:
				_finish()
		"dish_caramel_oil":
			if age >= 6.0:
				_finish()
		"dish_lava_pudding":
			if age >= 3.1:
				_explode(center, 3.5, Color("d47aef"), false)
				_finish()

func _begin(id: String) -> void:
	skill = id
	age = 0.0
	countered = false
	wave_hit = false
	visual = Node3D.new()
	add_child(visual)
	var idx := DISHES.find(id)
	cue = NAMES[idx] + " · " + CUES[idx]
	evaluation.text = "「" + CUES[idx].get_slice("。", 0) + "。」"
	cast_light.light_energy = 1.8
	var cast_color: Color = [Color("ff6c37"),Color("8bdfff"),Color("c37dff"),Color("ffb068")][idx]
	cast_light.light_color = cast_color
	MagicFX.sound(self,host.boss.global_position,"cast")
	MagicFX.sigil(visual,2.8,cast_color,host.boss.global_position+Vector3.UP*0.12,1.4)
	host.battle_subtitle("末席", CUES[idx].get_slice("。", 0) + "。")
	center = _clamp_floor(host.player.global_position)
	MagicFX.bolt(self,host.boss.global_position+Vector3.UP*3.1,center+Vector3.UP*0.24,Color("c47cff"),0.12)
	match id:
		"fire_ring":
			center = _clamp_floor(host.boss.global_position)
			_marker(center, 2.0, Color("ff7847"))
			for i in 20:
				var angle := TAU * i / 20.0
				var t := _target(center + Vector3(cos(angle)*2.0, 0.55, sin(angle)*2.0), id, Color("ff5a35"), Vector3(0.7, 1.1, 1.0))
				t.rotation.y = -angle
		"ice_shot":
			for p in [center, _clamp_floor(center+Vector3(3.5,0,0)), _clamp_floor(center+Vector3(-3.5,0,0))]:
				_marker(p, 2.15, Color("8ccaff"))
				var t := _target(p + Vector3.UP * 0.65, id, Color("6095e8"), Vector3(0.8,1.3,0.8))
				for j in 3:
					var spike := PrismMesh.new()
					spike.size = Vector3(0.44,1.25+0.24*j,0.44)
					var m := _mesh(t, spike, Color("a5dfff"), Vector3(cos(j*2.1)*0.38,0.3,sin(j*2.1)*0.38))
					m.rotation.z = (j-1)*0.32
		"dish_caramel_oil":
			_marker(center, 3.4, Color("d78941"))
			var puddle := CylinderMesh.new()
			puddle.top_radius = 3.2
			puddle.bottom_radius = 3.2
			puddle.height = 0.035
			_mesh(visual,puddle,Color("61304a"),center+Vector3.UP*0.03)
			for i in 10:
				var a := TAU*i/10.0
				_marker(center+Vector3(cos(a)*2.0,0.02,sin(a)*2.0),0.36,Color("b9529e"))
		"dish_lava_pudding":
			_marker(center,3.5,Color("ed8659"))
			_target(center+Vector3.UP*0.72,id,Color("bc4f99"),Vector3(1.15,1.45,1.15))

func _target(at: Vector3, id: String, tint: Color, size_: Vector3) -> ReactionTarget:
	var t := ReactionTarget.new()
	t.kind = id
	t.on_reaction = _react
	t.collision_layer = Syrup.ICE_TARGET_LAYER
	t.collision_mask = 0
	visual.add_child(t)
	t.global_position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size_
	shape.shape = box
	t.add_child(shape)
	if id == "ice_shot":
		t.add_to_group(Syrup.HEAT_TARGET_GROUP)
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	var body := _mesh(t,mesh,tint,Vector3.ZERO)
	var corrupt := ShaderMaterial.new()
	corrupt.shader = preload("res://shaders/final_act1_corruption.gdshader")
	corrupt.set_shader_parameter("dish_color", tint)
	body.material_override = corrupt
	body.scale = size_
	var veins := TorusMesh.new()
	veins.inner_radius = 0.37
	veins.outer_radius = 0.51
	var band := _mesh(t,veins,Color("37124e"),Vector3.ZERO)
	band.rotation.z = 0.68
	band.scale = size_
	if id=="fire_ring":
		body.hide()
		band.hide()
		MagicFX.flame(t,Color("ff633a"),float(targets.size())*0.71)
	elif id=="dish_lava_pudding":
		MagicFX.flame(t,Color("ff7953"),2.0)
	else:
		MagicFX.glow(t,Vector3.ZERO,2.8,Color(tint,0.82))
	if id != "fire_ring":
		MagicFX.motes(t,Vector3.ZERO,tint,0.6,18)
	targets.append(t)
	return t

func _react(t: ReactionTarget) -> void:
	if not active or skill != t.kind:
		return
	var at := t.global_position
	t.hide()
	t.set_deferred("collision_layer",0)
	if skill == "dish_lava_pudding":
		_explode(at,3.5,Color("ffa86a"),true)
		_finish.call_deferred()
	else:
		_burst(at,Color("d5f9ff") if skill == "fire_ring" else Color("ffcd91"))
		Steam.burst_on_snow(self, at, Vector3.UP)
		_reward("反制成功 · 火环出现缺口" if skill == "fire_ring" else "反制成功 · 冰晶融化")
		# Leave the array slots intact so the remaining fire sectors do not shift.

func _on_boss_impact(at: Vector3) -> void:
	if not active or countered or skill != "dish_caramel_oil" or _distance(at,center)>3.4:
		return
	_explode(center,3.4,Color("ffad54"),true)
	_finish.call_deferred()

func _explode(at: Vector3, radius: float, tint: Color, is_counter: bool) -> void:
	_burst(at,tint)
	_marker(at,radius,tint)
	if _distance(at,host.player.global_position) < radius:
		host.player.take_damage(15.0 if is_counter else 25.0)
	if is_counter:
		_reward("反制成功 · 油污被引燃" if skill=="dish_caramel_oil" else "反制成功 · 提前引爆布丁")

func _reward(message: String) -> void:
	if countered:
		return
	countered = true
	host.show_notice(message)
	counter_count += 1
	var replies := {"fire_ring":"侥幸。","ice_shot":"再来。","dish_caramel_oil":"……","dish_lava_pudding":"……"}
	host.battle_subtitle("末席", "谁教你的？" if counter_count >= 3 else replies.get(skill,"……"))
	host.act1_impact = 0.20
	host.call_deferred("_on_boss_hit",14.0)

func _finish() -> void:
	_clear_attack()
	delay = 2.8

func _clear_attack() -> void:
	for t in targets:
		if is_instance_valid(t):
			t.spent = true
			t.set_deferred("collision_layer",0)
	targets.clear()
	if is_instance_valid(visual):
		visual.hide()
		visual.queue_free()
	visual = null
	skill = ""
	cue = ""

func _clamp_floor(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x,-Arena.HALF_WIDTH+4.0,Arena.HALF_WIDTH-4.0),0.11,clampf(p.z,Arena.NORTH+4.0,Arena.SOUTH-4.0))

func _distance(a: Vector3,b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func _mesh(parent: Node3D, mesh: Mesh, c: Color, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = 0.8
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.position = at
	return m

func _marker(at: Vector3,radius: float,c: Color) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = maxf(0.02,radius-0.12)
	ring.outer_radius = radius
	ring.rings = 48
	ring.ring_segments = 8
	_mesh(visual,ring,c,Vector3(at.x,0.12,at.z))
	MagicFX.sigil(visual,radius,c,Vector3(at.x,0.16,at.z),1.0)

func _burst(at: Vector3,c: Color) -> void:
	MagicFX.burst(self,Vector3(at.x,0.18,at.z),c,2.15)
	MagicFX.sound(self,at,"ice" if c.b > c.r*1.1 else "fire")
	if c.b > c.r*1.1:
		MagicFX.ice(self,Vector3(at.x,0.14,at.z))
	var shock := ImpactRing.new()
	shock.color = c
	shock.radius = 0.7
	shock.expand = 3.0
	shock.echo_ring = 0.35
	add_child(shock)
	shock.burst(at)
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	var tween := root.create_tween().set_parallel(true)
	for i in 7:
		var shard := BoxMesh.new()
		shard.size = Vector3(0.09,0.26,0.09)
		var m := _mesh(root,shard,c,Vector3.ZERO)
		var a := TAU*i/14.0
		tween.tween_property(m,"position",Vector3(cos(a)*1.8,0.7+sin(a*3.0)*0.4,sin(a)*1.8),0.35)
		tween.tween_property(m,"scale",Vector3.ZERO,0.45)
	tween.chain().tween_callback(root.queue_free)
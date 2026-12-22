extends RefCounted
# Compatibility-renderer visuals only: all damage remains in the combat controllers.
const SPECTRAL = preload("res://shaders/final_spectral_core.gdshader")
const FRACTURE = preload("res://shaders/final_hall_fracture.gdshader")
const SIGIL = preload("res://shaders/final_magic_sigil.gdshader")
const LANE = preload("res://shaders/final_magic_lane.gdshader")
const FLAME = preload("res://shaders/final_magic_flame.gdshader")
const FLAME_TEX = preload("res://assets/vfx/projectile01/Flame01.png")
const FLARE = preload("res://assets/vfx/projectile02/Flare02.png")
const SMOKE = preload("res://assets/vfx/steam/smoke_05.png") # Kenney CC0
const IMPACT = preload("res://scripts/impact_ring_3d.gd")
const BOLT = preload("res://addons/arcflux_fx/nodes_3d/arcflux_bolt_3d.gd")
const PALETTE = preload("res://addons/arcflux_fx/core/arcflux_palette.gd")
const ICE = preload("res://addons/glacilux_fx/nodes_3d/glacilux_impact_3d.gd")
static func quad(parent: Node3D, size_: Vector2, at: Vector3, shader: Shader, tint: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size_
	m.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("magic_color", tint)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.position = at
	m.rotation.x = -PI/2.0
	return m

static func sigil(parent: Node3D, radius: float, tint: Color, at: Vector3, strength := 1.0) -> MeshInstance3D:
	var m := quad(parent, Vector2.ONE*radius*2.0, at, SIGIL,tint)
	m.material_override.set_shader_parameter("strength",strength)
	return m

static func lane(parent: Node3D, width: float, length_: float, tint: Color) -> MeshInstance3D:
	return quad(parent,Vector2(width,length_),Vector3.UP*0.04,LANE,tint)

static func glow(parent: Node3D, at: Vector3, size_: float, tint: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE*size_
	m.mesh=q
	var mat := StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture=SMOKE
	mat.albedo_color=tint
	m.material_override=mat
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.position=at
	return m

static func flame(parent: Node3D, tint: Color, seed_: float) -> void:
	for i in 2:
		var m := quad(parent,Vector2(1.9,2.35),Vector3.UP*0.5,FLAME,tint)
		m.rotation=Vector3(0,float(i)*PI*0.5,0)
		m.material_override.set_shader_parameter("flame_tex",FLAME_TEX)
		m.material_override.set_shader_parameter("seed",seed_)

static func motes(parent: Node3D, at: Vector3, tint: Color, radius: float, count: int, one_shot := false) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount=clampi(count,1,32)
	particles.lifetime=1.5 if one_shot else 2.7
	particles.one_shot=one_shot
	particles.explosiveness=0.95 if one_shot else 0.0
	particles.local_coords=not one_shot
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius=radius
	proc.direction=Vector3.UP
	proc.spread=180.0 if one_shot else 34.0
	proc.initial_velocity_min=2.0 if one_shot else 0.6
	proc.initial_velocity_max=5.0 if one_shot else 1.65
	proc.gravity=Vector3(0,-2.4 if one_shot else 0.12,0)
	proc.scale_min=0.25
	proc.scale_max=0.8
	proc.color=tint
	particles.process_material=proc
	var mesh := QuadMesh.new()
	mesh.size=Vector2.ONE*0.38
	var mat := StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo=true
	mat.albedo_texture=FLARE
	mesh.material=mat
	particles.draw_pass_1=mesh
	particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb=AABB(Vector3(-12,-6,-12),Vector3(24,22,24))
	parent.add_child(particles)
	particles.position=at
	particles.emitting=true
	return particles

static func bolt(parent: Node3D, a: Vector3, b: Vector3, tint: Color, width := 0.10) -> void:
	if a.distance_to(b)<0.2: return
	var effect := BOLT.new()
	var palette := PALETTE.new()
	palette.core_color=Color("f6deff")
	palette.glow_color=tint
	palette.light_color=tint
	palette.spark_color=tint
	effect.palette=palette
	effect.autoplay=false
	effect.free_on_finish=true
	effect.width=width
	effect.branches=3.0
	effect.branch_depth=1
	effect.segment_length=0.42
	effect.impact_sparks=10
	effect.light_energy=0.9
	effect.light_range=5.0
	effect.afterglow=0.38
	parent.add_child(effect)
	effect.top_level=true
	effect.strike(a,b)

static func ice(parent: Node3D, at: Vector3) -> void:
	var effect := ICE.new()
	effect.autoplay=false
	effect.free_when_done=true
	effect.radius=1.6
	effect.shards=18
	effect.crown=10
	effect.mist=10
	effect.sparkles=14
	parent.add_child(effect)
	effect.burst_at(at)

static func burst(parent: Node3D, at: Vector3, tint: Color, radius: float) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.top_level=true
	root.global_position=at
	var mark := sigil(root,maxf(radius,0.7),tint,Vector3(0,-0.02,0))
	var g := glow(root,Vector3.UP*0.5,radius*1.7,Color(tint,0.75))
	motes(root,Vector3.UP*0.4,tint,0.18,26,true)
	var shock := IMPACT.new()
	shock.radius=0.5
	shock.expand=radius/0.5
	shock.color=tint
	shock.echo_ring=0.4
	root.add_child(shock)
	shock.burst(at)
	var anim := root.create_tween().set_parallel(true)
	anim.tween_property(mark,"scale",Vector3.ONE*1.28,0.52)
	anim.tween_property(mark.material_override,"shader_parameter/strength",0.0,0.65)
	anim.tween_property(g,"scale",Vector3.ONE*1.7,0.38)
	anim.tween_property(g.material_override,"albedo_color:a",0.0,0.45)
	anim.chain().tween_interval(1.0)
	anim.tween_callback(root.queue_free)

static func aura(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name="BanquetMagicAura"
	parent.add_child(root)
	sigil(root,3.0,Color("c76cff"),Vector3.UP*0.105,1.0)
	var orbit := sigil(root,2.2,Color("a04aff"),Vector3.UP*1.5,0.58)
	orbit.rotation.z=0.75
	orbit.name="OrbitSigil"
	motes(root,Vector3.UP*1.2,Color("e7a0ff"),1.7,22)
	var mist := glow(root,Vector3.UP*0.7,3.5,Color(0.44,0.10,0.9,0.36))
	mist.name="MagicMist"
	var light := OmniLight3D.new()
	light.name="MagicLight"
	light.light_color=Color("ba63ff")
	light.light_energy=0.8
	light.omni_range=6.0
	light.position.y=2.2
	root.add_child(light)
	return root


# Lightweight visual-only effects for Compatibility. No extra collision objects.
static func spectral(mesh: MeshInstance3D, tint: Color, opacity := 0.8) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SPECTRAL
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("opacity", opacity)
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mat

static func fracture(parent: Node3D, at: Vector3, size_: Vector2, tint: Color) -> MeshInstance3D:
	return quad(parent, size_, at, FRACTURE, tint)

static func sound(parent: Node3D, at: Vector3, kind: String) -> void:
	var now := Time.get_ticks_msec()
	if now-int(parent.get_meta("_banquet_sfx_time",-9999)) < 125: return
	parent.set_meta("_banquet_sfx_time",now)
	var fx := AudioStreamPlayer3D.new()
	match kind:
		"fire": fx.stream = preload("res://assets/Audio/sfx_fire_hit.wav")
		"ice": fx.stream = preload("res://assets/Audio/sfx_ice_shatter.wav")
		"gold": fx.stream = preload("res://assets/Audio/achievements/sfxmint-gem-collect-03.mp3")
		_: fx.stream = preload("res://assets/Audio/sfxbrew-whoosh.wav")
	fx.volume_db = -12.0
	fx.max_distance = 30.0
	parent.add_child(fx)
	fx.global_position = at
	fx.finished.connect(fx.queue_free)
	fx.play()

static func awakening(parent: Node3D, hero: Node3D) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = hero.global_position
	var gold := Color("ffe6a0")
	var ring := sigil(root, 4.3, gold, Vector3.UP*0.12, 1.6)
	var halo := sigil(root, 3.2, gold, Vector3.UP*1.7, 1.25)
	var tween := root.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3.ONE*0.22, 0.64)
	tween.tween_property(halo, "scale", Vector3.ONE*0.12, 0.64)
	tween.tween_property(halo, "position:y", 0.75, 0.64)
	for i in 14:
		var a := TAU*i/14.0
		var point := glow(root, Vector3(cos(a)*4.0,0.8+sin(a*3.0)*0.5,sin(a)*4.0),0.35,gold)
		point.material_override.albedo_texture=FLARE
		tween.tween_property(point,"position",Vector3.UP*0.9,0.64).set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(point,"scale",Vector3.ONE*0.2,0.64)
	tween.chain().tween_callback(root.queue_free)
	sound(parent,hero.global_position,"gold")
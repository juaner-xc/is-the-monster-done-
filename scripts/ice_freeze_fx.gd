extends Node3D
## 冻结的表现层：一层半透明冰晶外壳 + 冻结瞬间的一次冰晶绽放。
##
## 挂在敌人身下，尺寸按敌人实际的视觉包围盒自动量出来，所以胖的瘦的都能合身。
## 用法（enemy.gd / ch02_enemy.gd）：
##   首次冻结  IceFreezeFx.new() → add_child → setup(duration)
##   再次冻结  对已有外壳调 refresh(duration)，不叠加第二层壳
## 融化靠 shader 的 melt 参数推进，外壳自己收尾并 queue_free，敌人脚本不必管。

const SHELL_SHADER := preload("res://assets/shaders/ice_freeze_shell.gdshader")
const SPARK_TEX := preload("res://assets/vfx/projectile02/Flare02.png")
const NEEDLE_TEX := preload("res://assets/vfx/projectile01/Beam01.png")

## 绽放之后到开始融化之间的余温，太短会看起来刚冻上就化了。
const MELT_TIME := 0.32
const POP_TIME := 0.14

var _shell: MeshInstance3D
var _shell_mat: ShaderMaterial
var _pop_root: Node3D
var _light: OmniLight3D
var _tween: Tween
var _duration := 2.0
var _melt_value := 0.0
var _bursts: Array[GPUParticles3D] = []


## 量好主人身体、壳裹上去、放一次绽放。
func setup(owner_node: Node3D, duration := 2.0) -> void:
	_duration = maxf(duration, 0.2)
	var bounds := _visual_bounds(owner_node)
	var center := bounds.get_center()
	var size := bounds.size

	_pop_root = Node3D.new()
	_pop_root.name = "FreezePopRoot"
	_pop_root.position = center
	add_child(_pop_root)

	_build_shell(size)
	_build_shards(size)
	_build_burst(size)
	_build_light(size)
	_play(_duration)


## 已经冻着又吃到一发：只把壳重新"崩"一下、把融化计时推回去，不叠第二层。
## replay_burst = false 时连绽也省掉，只续时间（比如面团连吃几发普通冰沙）。
func refresh(duration := 2.0, replay_burst := true) -> void:
	_duration = maxf(duration, 0.2)
	if not is_instance_valid(_shell_mat):
		return
	if is_instance_valid(_tween):
		_tween.kill()
	_shell_mat.set_shader_parameter("melt", 0.0)
	_melt_value = 0.0
	if replay_burst:
		for burst in _bursts:
			if is_instance_valid(burst):
				burst.restart()
	_play(_duration)


## 冻结被提前打断（比如火圈敲碎面团的冰壳）：当场化掉，别让壳留在已经能动的人身上。
func melt_now() -> void:
	if is_instance_valid(_tween):
		_tween.kill()
	if not is_instance_valid(_shell_mat):
		queue_free()
		return
	_tween = create_tween()
	_tween.tween_method(_set_melt, _melt_value, 1.0, 0.18)
	_tween.tween_callback(queue_free)


## 外壳按包围盒做成一个低面数椭球：胖的宽的就扁，高的就竖着，
## 不会像胶囊那样被 max(x,z) 撑成一个罩住半张地图的圆顶。
const SHELL_FIT := 0.55

func _build_shell(size: Vector3) -> void:
	var radii := _radii(size)
	# 7 段 4 环：够低面数才看得出晶面，再高就回到光滑胶囊了。
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 7
	mesh.rings = 4

	_shell_mat = ShaderMaterial.new()
	_shell_mat.shader = SHELL_SHADER

	_shell = MeshInstance3D.new()
	_shell.name = "IceShell"
	_shell.mesh = mesh
	_shell.material_override = _shell_mat
	_shell.scale = radii
	_shell.rotation.y = randf() * TAU
	_pop_root.add_child(_shell)


func _radii(size: Vector3) -> Vector3:
	return Vector3(
		maxf(size.x, 0.28) * SHELL_FIT,
		maxf(size.y, 0.42) * SHELL_FIT,
		maxf(size.z, 0.28) * SHELL_FIT
	)


func _build_shards(size: Vector3) -> void:
	# 几根贴着壳长出来的碎晶。外壳是规整椭球，靠这几根破掉"气泡"的形状。
	var radii := _radii(size)
	var count := 8
	for i in count:
		var angle := TAU * (float(i) / float(count)) + randf_range(-0.28, 0.28)
		var shard := MeshInstance3D.new()
		var box := BoxMesh.new()
		var thin := randf_range(0.030, 0.055)
		var length := randf_range(0.18, 0.36)
		box.size = Vector3(thin, length, thin)
		shard.mesh = box
		shard.material_override = _shell_mat
		# 沿着椭球表面往外长，所以 x/z 用各自的半径算，不能统一用最大值。
		var y := randf_range(-radii.y * 0.34, radii.y * 0.46)
		var lean := 1.0 - clampf(absf(y) / maxf(radii.y, 0.01), 0.0, 0.92)
		shard.position = Vector3(
			cos(angle) * radii.x * lean * 0.94,
			y,
			sin(angle) * radii.z * lean * 0.94
		)
		# 立起来往外倒，看起来是刺出冰面而不是贴在表面。
		shard.rotation = Vector3(
			cos(angle) * randf_range(0.35, 0.85),
			angle,
			sin(angle) * randf_range(-0.85, -0.35)
		)
		_pop_root.add_child(shard)


func _build_burst(size: Vector3) -> void:
	var radii := _radii(size)
	var spread_radius := maxf((radii.x + radii.y + radii.z) / 3.0 * 0.9, 0.2)

	# 冰棱：真的射出几十个小棱柱。贴图做不出针的形状——软边beam会糊成一团棉。
	_bursts.append(_make_shard_emitter(spread_radius))
	# 闪：几下短促的亮片，负责崩开的那一瞬。
	_bursts.append(_make_emitter(
		"Flash", SPARK_TEX, Color(3.4, 6.0, 8.0, 1.0), 6, 0.28,
		spread_radius * 0.5, 0.6, 1.8, 0.42, 0.78
	))


func _make_shard_emitter(spread_radius: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = spread_radius
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 90.0
	pm.initial_velocity_min = 2.8
	pm.initial_velocity_max = 6.5
	pm.gravity = Vector3(0.0, -6.0, 0.0)
	pm.scale_min = 0.7
	pm.scale_max = 1.5
	pm.angular_velocity_min = -260.0
	pm.angular_velocity_max = 260.0

	# 三棱而不是方块：随机翻滚时每片都有不同的晶面朝向，才不像一根根小棍。
	var mesh := PrismMesh.new()
	mesh.size = Vector3(0.09, 0.28, 0.07)

	# 用受光材质：受光才有明暗面，unshaded 的片子会显得是贴图而不是冰。
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.68, 0.87, 0.99)
	mat.roughness = 0.22
	mat.metallic = 0.0
	mat.emission_enabled = true
	mat.emission = Color(0.26, 0.55, 0.95)
	mat.emission_energy_multiplier = 0.55

	var particles := GPUParticles3D.new()
	particles.name = "IceShards"
	particles.amount = 28
	particles.lifetime = 0.62
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.randomness = 0.6
	particles.fixed_fps = 60
	particles.local_coords = false
	particles.process_material = pm
	particles.draw_pass_1 = mesh
	particles.material_override = mat
	particles.emitting = true
	_pop_root.add_child(particles)
	return particles


func _make_emitter(node_name: String, tex: Texture2D, tint: Color, amount: int, lifetime: float, spread_radius: float, speed_min: float, speed_max: float, scale_min: float, scale_max: float) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = spread_radius
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 88.0
	pm.initial_velocity_min = speed_min
	pm.initial_velocity_max = speed_max
	pm.gravity = Vector3(0.0, -3.0, 0.0)
	pm.scale_min = scale_min
	pm.scale_max = scale_max
	pm.color = tint

	var ramp := Gradient.new()
	ramp.add_point(0.0, Color(1.0, 1.0, 1.0, 1.0))
	ramp.add_point(0.35, Color(0.58, 0.85, 1.0, 0.9))
	ramp.add_point(1.0, Color(0.16, 0.42, 0.95, 0.0))
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	pm.color_ramp = ramp_tex

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	var particles := GPUParticles3D.new()
	particles.name = node_name
	particles.amount = amount
	particles.lifetime = lifetime
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.randomness = 0.7
	particles.fixed_fps = 60
	particles.local_coords = false
	particles.process_material = pm
	particles.draw_pass_1 = quad
	particles.material_override = _spark_material(tex, tint)
	particles.emitting = true
	_pop_root.add_child(particles)
	return particles


func _build_light(size: Vector3) -> void:
	_light = OmniLight3D.new()
	_light.name = "FreezeFlash"
	_light.light_color = Color(0.45, 0.78, 1.0)
	_light.light_energy = 0.0
	_light.omni_range = maxf(3.0, size.length() * 1.6)
	_light.shadow_enabled = false
	_pop_root.add_child(_light)


func _spark_material(tex: Texture2D, tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = tex
	mat.vertex_color_use_as_albedo = true
	# BILLBOARD_PARTICLES 会按速度方向转，长条贴图因此读成"飞出去的针"。
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 3.4
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat


## 时间轴：崩一下 → 冻着不动 → 化开 → 自己走人。
## 用 tween 而不是 _process，是因为外壳只在冻结这两秒里存在，没必要每帧查表。
func _play(duration: float) -> void:
	if is_instance_valid(_tween):
		_tween.kill()
	if not is_instance_valid(_shell):
		return
	_burst_light()

	_shell.scale = Vector3(0.72, 0.94, 0.72)
	_shell_mat.set_shader_parameter("melt", 0.0)
	_melt_value = 0.0

	_tween = create_tween()
	_tween.tween_property(_shell, "scale", Vector3.ONE, POP_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 光闪跟着崩的那一下一起走，别拖到壳都站住了才暗。
	_tween.parallel().tween_method(_set_light_energy, 3.2, 0.0, 0.3)

	var hold := maxf(duration - MELT_TIME - POP_TIME, 0.05)
	_tween.tween_interval(hold)
	_tween.tween_method(_set_melt, 0.0, 1.0, MELT_TIME)
	_tween.tween_callback(queue_free)


func _burst_light() -> void:
	if is_instance_valid(_light):
		_light.light_energy = 3.2


func _set_light_energy(value: float) -> void:
	if is_instance_valid(_light):
		_light.light_energy = value


func _set_melt(value: float) -> void:
	_melt_value = value
	if is_instance_valid(_shell_mat):
		_shell_mat.set_shader_parameter("melt", value)


## 敌人自己的视觉包围盒（换算到敌人本地空间）。
## 敌人根节点在脚底，所以不能拿 root 当中心——壳会一半埋进地里。
func _visual_bounds(root: Node3D) -> AABB:
	var result := AABB()
	var found := false
	var root_inv := root.global_transform.affine_inverse()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		var mi := node as MeshInstance3D
		if mi == null or not mi.visible or mi.mesh == null:
			continue
		var local_xf := root_inv * mi.global_transform
		var box := mi.get_aabb()
		for i in 8:
			var point := local_xf * box.get_endpoint(i)
			if found:
				result = result.expand(point)
			else:
				result = AABB(point, Vector3.ZERO)
				found = true
	if not found:
		return AABB(Vector3(0.0, 0.8, 0.0), Vector3(0.9, 1.6, 0.9))
	return result

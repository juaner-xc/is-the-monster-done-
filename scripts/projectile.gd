extends Area3D
const EMBER := preload("res://scripts/chapter2/ch02_ember_vfx.gd")
const CombatSfx := preload("res://scripts/combat_sfx.gd")
const Syrup := preload("res://scripts/cooking_syrup.gd")
const Steam := preload("res://scripts/snow_steam.gd")

const DishVisual := preload("res://scripts/chapter2/dish_fx.gd")

const ICE_SPEAR_SCENE: PackedScene = preload("res://assets/models/ice_spear.glb")
# 惰性加载冰矛预设，避免引擎全局 class_name 注册完成前 preload 触发循环依赖报错
const LANCE_PATH := "res://addons/glacilux_fx/presets/3d/projectile_ice_lance.tscn"


var direction := Vector3.FORWARD
var speed := 16.0
var damage := 14.0
var slow_strength := 0.0
var lifetime := 2.2
var _hits_left := 1
var _hit_targets: Dictionary = {}
var _heat_shot := false
var _heat_shooter: RID

## 这一发是章二哪道料理打出来的（空串表示第一章的普通弹/冰沙弹）。
## 命中时按它决定命中的火花颜色，飞行外观也按它换。
var dish_id := ""
var mesh_instance: MeshInstance3D
var _ice_node: Node3D = null
static var _lance_scene: PackedScene = null
static var _shatter_scene: PackedScene = null
var _glacilux_lance: Node3D = null


func _ready() -> void:
	add_to_group("death_clear_projectiles")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 4
	collision_mask = 2
	monitoring = true
	_build_visuals()
	body_entered.connect(_on_body_entered)


# 保留当前项目的 wok_breath（普通球的锅气穿透）；冰沙弹走 Glacilux 冰矛，
# 与旧项目一致：冰矛预设自带 impact_shards，命中处自动播碎冰。
func configure(start_position: Vector3, travel_direction: Vector3, new_damage: float, new_slow: float, wok_breath := false) -> void:
	global_position = start_position
	direction = travel_direction.normalized()
	damage = new_damage
	slow_strength = new_slow
	if wok_breath:
		_hits_left = 2
		lifetime += 1.2 / speed
	var is_ice := slow_strength > 0.0
	# 普通球（非冰沙弹）保持可见；冰沙弹则隐藏球、由冰矛绘制飞行体
	if mesh_instance != null:
		mesh_instance.visible = not is_ice
		if not is_ice:
			var material := StandardMaterial3D.new()
			material.albedo_color = Color("ffb23f")
			material.emission_enabled = true
			material.emission = material.albedo_color * 0.65
			mesh_instance.material_override = material
	if is_ice:
		var budget := get_tree().get_first_node_in_group("ch01_vfx_budget")
		if is_instance_valid(budget):
			budget.note_combat_burst()
		monitoring = false  # 关闭旧 Area3D 检测，避免与冰矛 raycast 重复结算
		_enable_glacilux_lance(direction)


## 能穿透几个目标：玉米饼 3（打穿两个，第三个不掉血），普通弹 1。
## 必须在 configure 之后调，否则会被 wok_breath 的 2 覆盖回去。
func set_pierce(count: int) -> void:
	_hits_left = maxi(1, count)


## 这一发是哪道菜：换外观 + 记住菜名，命中时交给 dish_fx 演。
## 必须在 configure 之后调（configure 会把球体材质刷成普通锅气的橙色）。
func set_dish(id: String) -> void:
	dish_id = id
	var look := DishVisual.ammo_look(id)
	if look.is_empty() or mesh_instance == null:
		return
	var tint := DishVisual.tint_of(id)
	mesh_instance.visible = true
	if look == "pizza":
		var ball := SphereMesh.new()
		ball.radius = 0.35
		ball.height = 0.7
		mesh_instance.mesh = ball
	elif look == "tortilla":
		# 薄圆盘立起来，盘面正对飞行方向
		var disk := CylinderMesh.new()
		disk.top_radius = 0.44
		disk.bottom_radius = 0.44
		disk.height = 0.07
		mesh_instance.mesh = disk
		mesh_instance.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.emission_enabled = true
	material.emission = tint * 0.85
	material.emission_energy_multiplier = 1.2
	mesh_instance.material_override = material
	_add_trail(tint)


## 飞行段的尾迹：一颗沿飞行方向拉长的椭球，跟着弹体走。
## 用 CPUParticles3D 试过，在兼容渲染器下十几个 billboard 面片叠在出膛口，
## 会变成一块贴在镜头上的黄方块——不如老老实实挂一个网格可靠。
func _add_trail(tint: Color) -> void:
	var tail := MeshInstance3D.new()
	tail.name = "Trail"
	var ellipsoid := SphereMesh.new()
	ellipsoid.radius = 0.16
	ellipsoid.height = 0.32
	tail.mesh = ellipsoid
	tail.basis = Basis.looking_at(direction, Vector3.UP).scaled(Vector3(1.0, 1.0, 2.4))
	tail.position = -direction * 0.42
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.42)
	tail.material_override = mat
	add_child(tail)


## 命中演出：有菜名才演，普通弹/冰沙弹不额外加东西（它们本来就有自己的碎冰/锅气）。
func _dish_hit(at: Vector3, normal: Vector3) -> void:
	if dish_id.is_empty():
		return
	DishVisual.ammo_hit(dish_id, at, normal)


## 旧冰锥网格（旧项目保留的兼容实现，冰沙弹现由 Glacilux 冰矛绘制）func _enable_ice_visual() -> void:
	if _ice_node == null:
		_ice_node = ICE_SPEAR_SCENE.instantiate()
		add_child(_ice_node)
		_tune_ice_materials(_ice_node)
	_ice_node.global_transform.basis = Basis.looking_at(direction, Vector3.UP) \
		* Basis(Vector3(0, 0, 1), deg_to_rad(90.0)) \
		* Basis.from_scale(Vector3(2.0, 2.0, 2.0))
	_ice_node.visible = true


## 提亮冰锥材质：饱和青蓝 + 自发光
func _tune_ice_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var src := mi.get_active_material(s)
				var m: StandardMaterial3D
				if src is StandardMaterial3D:
					m = (src as StandardMaterial3D).duplicate()
				else:
					m = StandardMaterial3D.new()
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color = Color(0.25, 0.6, 1.0)
				m.albedo_color.a = 1.0
				m.emission_enabled = true
				m.emission = Color(0.2, 0.6, 1.0)
				m.emission_energy_multiplier = 0.4
				mi.set_surface_override_material(s, m)
	for child in node.get_children():
		_tune_ice_materials(child)


## 冰沙弹（旧项目的升级版）：Glacilux 冰矛负责飞行与命中处碎冰，
## 伤害/减速由 hit 回调施加，finished 回调销毁投射物。
func _enable_glacilux_lance(dir: Vector3) -> void:
	if _lance_scene == null:
		_lance_scene = load(LANCE_PATH) as PackedScene
	if _lance_scene == null:
		return
	_glacilux_lance = _lance_scene.instantiate()
	add_child(_glacilux_lance)
	# 敌方(2) + 地形/墙体(1)：打偏时冰矛扎在地面上碎开，而不是一路钻到地下
	_glacilux_lance.collision_mask = 3 | Syrup.ICE_TARGET_LAYER
	# 插件的 _spawn_impact 把碎冰挂到 get_parent()（即本投射物）下，
	# 而 finished 会 queue_free 投射物，碎冰要播 1~2s 却被 0.35s 腰斩。
	# 关掉预设自带的碎冰，改由 hit 回调生成到场景根、独立播完。
	_glacilux_lance.impact_preset = ""
	_glacilux_lance.finished.connect(_on_lance_finished)
	_glacilux_lance.hit.connect(_on_lance_hit)
	_glacilux_lance.fire(dir)


func _on_lance_hit(pos: Vector3, normal: Vector3, collider: Object) -> void:
	if collider == null:
		return
	# 打到东西才破碎；打空（飞到 max_distance / timeout）collider 为 null，不生成碎冰
	_spawn_shatter(pos + normal * 0.15, normal)
	_dish_hit(pos, normal)
	if collider.has_method("receive_ice_hit"):
		collider.call("receive_ice_hit", pos)
	if collider.is_in_group("enemies") and collider.has_method("take_damage"):
		_apply_hit(collider)


func _apply_hit(enemy: Node) -> void:
	var knockback := direction * 4.0
	if slow_strength > 0.0 and enemy.has_method("take_ice_shot_hit"):
		enemy.take_ice_shot_hit(damage, knockback, slow_strength)
	else:
		enemy.take_damage(damage, knockback)
		if slow_strength > 0.0 and enemy.has_method("apply_slow"):
			enemy.apply_slow(slow_strength, 2.5)


## 命中处生成碎冰，挂在 current_scene 下独立存活，播完自行释放。
func _spawn_shatter(pos: Vector3, normal: Vector3) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	# Keep Chapter 1 and non-arena ice visuals untouched.
	var boss := get_tree().get_first_node_in_group("ch02_ember_boss")
	if root is Node3D and is_instance_valid(boss) and boss.is_engaged_at(pos):
		EMBER.ice_hit(root, pos)
		CombatSfx.play_ice_shatter(root, pos)
		return
	if _shatter_scene == null:
		_shatter_scene = load("res://addons/glacilux_fx/presets/3d/impact_shards.tscn") as PackedScene
	if _shatter_scene == null:
		return
	var fx: Node = _shatter_scene.instantiate()
	fx.set("free_when_done", true)
	root.add_child(fx)
	if fx.has_method("burst_at"):
		fx.call("burst_at", pos, normal)
	CombatSfx.play_ice_shatter(root, pos)


func _on_lance_finished() -> void:
	queue_free()


func configure_heat_shot(start: Vector3, heading: Vector3, shooter: CharacterBody3D) -> void:
	_heat_shot = true
	_heat_shooter = shooter.get_rid()
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	lifetime = 1.45
	speed = 28.0
	configure(start, heading, 0.0, 0.0)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if _glacilux_lance != null:
		return  # 冰沙弹：飞行与生命周期由 Glacilux 冰矛接管
	var next := global_position + direction * speed * delta
	if _heat_shot:
		var query := PhysicsRayQueryParameters3D.create(global_position, next, Steam.HEAT_RAY_MASK, [_heat_shooter])
		query.hit_from_inside = true
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			if Steam.is_snow_hit(hit):
				var trial := get_tree().get_first_node_in_group("steam_pan_trial")
				var normal: Vector3 = Vector3.UP if hit.collider.is_in_group("windward_deck_snow") else hit.normal
				if is_instance_valid(trial) and trial.collect_steam(_heat_shooter, hit):
					Steam.burst_on_snow(get_parent(), hit.position, normal)
			queue_free()
			return
	global_position = next
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	# 非冰沙弹的普通球：保留当前项目的锅气穿透与去重复结算
	if _hits_left > 0 and not _hit_targets.has(body.get_instance_id()) and body.is_in_group("enemies") and body.has_method("take_damage"):
		_hit_targets[body.get_instance_id()] = true
		_hits_left -= 1
		_dish_hit(global_position, -direction)
		_apply_hit(body)
		if _hits_left == 0:
			queue_free()


func _build_visuals() -> void:
	var shape := SphereShape3D.new()
	shape.radius = 0.28
	var collision := CollisionShape3D.new()
	collision.shape = shape
	add_child(collision)

	var sphere := SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	mesh_instance = MeshInstance3D.new()
	mesh_instance.mesh = sphere
	# 默认隐藏，由 configure() 按是否为冰沙弹决定显示
	mesh_instance.visible = false
	add_child(mesh_instance)

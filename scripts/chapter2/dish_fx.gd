class_name DishFx
extends RefCounted
## 第二章战斗料理的表现层：把 dish_combat 算出来的结果演出来。
##
## 三段素材各管一段：
##   EDGEFLUX —— 锅气弧（水平挥砍的弧光）、打击火花（命中点）
##   PYROLUX  —— 油火（烤肉串那圈火）、小爆（锅气炸开）、蒸汽（补给）
##   自绘     —— 地面上的扇形与环：这两样必须精确对上判定范围，插件给的形状对不上
##
## 约定：
##   - 插件节点一律 `light_enabled = false`。本工程是 gl_compatibility，全场只有 4 盏灯，
##     火山洞窟的炉火占着位置，特效再挂灯会把场景里原有的灯挤掉。
##   - 一次性特效一律 `free_when_finished`，或者自己 tween 收掉，不留空节点。
##   - 这里不写任何数值结算，伤害/命中全在 dish_combat，特效只读结果。
##   - **不写 `PyroluxFire3D` 这类全局类名**，一律按脚本路径 `load()` 再 `new()`：
##     全新 clone 的机器上没有 .godot 的全局类缓存，直接写类名会在启动时报未声明。

const DishRules = preload("res://scripts/chapter2/dish_combat.gd")
const AUDIO = preload("res://scripts/chapter2/ch02_audio.gd")

const SLASH_PATH := "res://addons/edgeflux_fx/nodes_3d/edgeflux_slash_3d.gd"
const HIT_PATH := "res://addons/edgeflux_fx/nodes_3d/edgeflux_hit_3d.gd"
const FIRE_PATH := "res://addons/pyrolux_fx/nodes_3d/pyrolux_fire_3d.gd"
const BOOM_PATH := "res://addons/pyrolux_fx/nodes_3d/pyrolux_explosion_3d.gd"
const EDGE_PALETTE_PATH := "res://addons/edgeflux_fx/core/edgeflux_palette.gd"
const FIRE_PALETTE_PATH := "res://addons/pyrolux_fx/core/pyrolux_palette.gd"
# 保留预设路径备查：默认 orange 的 core 偏白，暗场里像白火，改用 _fire_pal() 自己调

## 两个插件的枚举取值（用整数，避免依赖全局类名）
const SLASH_CRESCENT := 0
const SLASH_SPIN := 2
const HIT_SPARK := 0
const HIT_CRITICAL := 1
const HIT_BLUNT := 2
const HIT_MAGIC := 3
## PYROLUX 的形状：POINT / DISK / LINE / RING / BOX
const FIRE_POINT := 0
const FIRE_RING := 3
## PYROLUX 爆炸的样式：GROUND / AIR / MUSHROOM / NAPALM
const BOOM_GROUND := 0

## 每次施放最多点几个命中特效：一群怪时只演最近的几个，别一帧建十几个节点。
const MAX_HIT_FX := 4

## 每道菜的配色。和背包图标的色系对得上，改这里就全变。
const TINT := {
	"dish_kebab": "f2762e",
	"dish_curry_rice": "e8a02a",
	"dish_pizza": "f0c02a",
	"dish_corn_tortilla": "e8c46a",
}

static var _edge_palettes: Dictionary = {}
static var _fire_palette: Resource = null


# ------------------------------------------------------------------ 近身

## 近身料理挥出去：地面范围 + 锅气弧（+ 烤肉串那圈油火）。
static func melee_cast(hero: Node3D, dish_id: String) -> void:
	var root := _root(hero)
	if root == null:
		return
	var entry := DishRules.spec(dish_id)
	if entry.is_empty():
		return
	var tint := tint_of(dish_id)
	var radius := float(entry.get("radius", 2.4))
	var origin := hero.global_position
	var yaw := _yaw(hero)
	if String(entry.get("shape", "ring")) == "ring":
		_arc_ground(root, origin, yaw, radius, 360.0, tint)
		# 360° 的锅气弧只做「一圈边」：带子按半径 0.2 走，太宽会变成一层玻璃罩
		_slash(root, origin + Vector3.UP * 0.55, yaw, SLASH_SPIN, radius, 0.0, tint, 0.44, 0.2)
		if dish_id == "dish_kebab":
			_fire_ring(root, origin, radius, 0.75)
	else:
		var arc := float(entry.get("angle", 90.0))
		_arc_ground(root, origin, yaw, radius, arc, tint)
		_slash(root, origin + Vector3.UP * 0.9, yaw, SLASH_CRESCENT, radius, arc, tint, 0.3)
	AUDIO.play_3d(hero, "dish_swing", origin, -10.0, 26.0)
	if dish_id == "dish_kebab":
		AUDIO.play_3d(hero, "dish_sizzle", origin, -12.0, 22.0)


## 指定地面区域施放（魔法咖喱饭）：先在地面落点亮出判定圆，再炸开一圈油火。
## 半径直接取 SPEC 的 radius，和 DishCombat.cast_area 的判定是同一个数。
static func ground_cast(hero: Node3D, dish_id: String, center: Vector3) -> void:
	var root := _root(hero)
	if root == null:
		return
	var entry := DishRules.spec(dish_id)
	if entry.is_empty():
		return
	var tint := tint_of(dish_id)
	var radius := float(entry.get("radius", 3.5))
	_area_ground(root, center, radius, tint)
	_shock_ring(root, center, radius, tint)
	_burst(root, center + Vector3.UP * 0.04, minf(1.1, radius * 0.32), 0.3)
	AUDIO.play_3d(hero, "dish_swing", center, -10.0, 28.0)
	AUDIO.play_3d(hero, "dish_sizzle", center, -12.0, 24.0)


## 命中：在被打到的敌人身上各演一次。points 是 dish_combat 给的落点。
static func melee_hit(hero: Node3D, dish_id: String, points: Array) -> void:
	var root := _root(hero)
	if root == null or points.is_empty():
		return
	var tint := tint_of(dish_id)
	var style := HIT_SPARK
	if dish_id == "dish_curry_rice" or dish_id == "dish_kebab":
		style = HIT_CRITICAL
	var played := 0
	for raw in points:
		if played >= MAX_HIT_FX:
			break
		var at := raw as Vector3
		_hit(root, at + Vector3.UP * 0.55, Vector3.UP, style, 0.95, tint)
		if dish_id == "dish_kebab":
			_burn_mark(root, at)
		played += 1
	if played > 0:
		AUDIO.play_3d(hero, "dish_thud", points[0] as Vector3, -11.0, 26.0)


## 残留：灼烧在地面留一小片焦红，0.5 秒淡掉。
static func burn_mark(hero: Node3D, at: Vector3) -> void:
	_burn_mark(_root(hero), at)


static func _burn_mark(root: Node, at: Vector3) -> void:
	if root == null:
		return
	var mark := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = 0.42
	disk.bottom_radius = 0.42
	disk.height = 0.02
	mark.mesh = disk
	mark.position = at + Vector3.UP * 0.06
	var mat := _glow(Color("c8401a"), 0.5)
	mark.material_override = mat
	root.add_child(mark)
	var tween := mark.create_tween()
	tween.set_parallel(true)
	tween.tween_property(mark, "scale", Vector3(1.6, 1.0, 1.6), 0.5)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.5)
	tween.chain().tween_callback(mark.queue_free)


# ------------------------------------------------------------------ 远程

## 远程起手：法杖口的一小团暖光，和第一章的冰沙弹明显不是一个色。
static func ammo_cast(hero: Node3D, dish_id: String) -> void:
	var root := _root(hero)
	if root == null:
		return
	var tint := tint_of(dish_id)
	var muzzle: Vector3 = hero.call("staff_shot_origin") if hero.has_method("staff_shot_origin") else hero.global_position + Vector3.UP * 0.95
	var flash := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.26
	sphere.height = 0.52
	flash.mesh = sphere
	var mat := _glow(tint, 0.85)
	flash.material_override = mat
	root.add_child(flash)
	flash.global_position = muzzle
	var tween := flash.create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash, "scale", Vector3(0.1, 0.1, 0.1), 0.14)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.14)
	tween.chain().tween_callback(flash.queue_free)
	AUDIO.play_3d(hero, "dish_shot", muzzle, -11.0, 22.0)


## 远程命中：披萨是奶酪拉丝的钝击加一小爆，玉米饼干脆一下。
static func ammo_hit(dish_id: String, at: Vector3, normal: Vector3) -> void:
	var root := _scene_root()
	if root == null:
		return
	var tint := tint_of(dish_id)
	var style := HIT_BLUNT
	if dish_id == "dish_pizza":
		style = HIT_SPARK
	_hit(root, at, normal, style, 1.15, tint)
	if dish_id == "dish_pizza":
		_burst(root, at, 0.5, 0.35)
	AUDIO.play_3d(root, "dish_thud", at, -10.0, 24.0)


## 弹体的外观标记：披萨是浑圆的暖球，玉米饼是薄圆盘。空串表示沿用原来的球。
static func ammo_look(dish_id: String) -> String:
	match dish_id:
		"dish_pizza":
			return "pizza"
		"dish_corn_tortilla":
			return "tortilla"
	return ""


# ------------------------------------------------------------------ 防护 / 补给

## 装上防护菜：脚下一圈护环扩散开。一次性，不做常驻光环
## ——常驻要么带一盏灯，要么常驻一个节点，两样都不划算。
static func guard_equip(hero: Node3D, dish_id: String) -> void:
	var root := _root(hero)
	if root == null:
		return
	var tint := tint_of(dish_id)
	var origin := hero.global_position
	_shock_ring(root, origin, 1.6, tint)
	_hit(root, origin + Vector3.UP * 0.9, Vector3.UP, HIT_MAGIC, 0.8, tint)
	AUDIO.play_2d(hero, "dish_sip", -14.0)


## 兼容接口：吃下补给时播放蒸汽。
static func supply_use(hero: Node3D, dish_id: String) -> void:
	var root := _root(hero)
	if root == null:
		return
	var tint := tint_of(dish_id)
	var strength := 0.9
	_steam(root, hero.global_position, tint, strength)
	AUDIO.play_2d(hero, "dish_sip", -13.0)


# ------------------------------------------------------------------ 颜色

static func tint_of(dish_id: String) -> Color:
	return Color(String(TINT.get(dish_id, "f0d0a0")))


# ------------------------------------------------------------------ 插件封装

## 锅气弧：EDGEFLUX 的弧光是水平的（XZ 平面，0 度朝 -Z），正好当横扫。
static func _slash(root: Node, at: Vector3, yaw: float, shape: int,
		radius: float, degrees: float, tint: Color, duration: float,
		band_scale: float = 0.42) -> void:
	var slash := _new_node(SLASH_PATH)
	if slash == null:
		return
	slash.set("light_enabled", false)
	slash.set("autoplay", false)
	slash.set("free_when_finished", true)
	slash.set("shape", shape)
	slash.set("radius", radius)
	if degrees > 1.0:
		slash.set("arc_degrees", degrees)
	slash.set("duration", duration)
	# 弧带宽度按半径走：半径 3.5 的扇形如果还留默认 0.85，远看就是一根细光丝
	slash.set("band", maxf(0.6, radius * band_scale))
	slash.set("thickness", 1.25)
	slash.set("trail_length", 0.95)
	slash.set("edge_width", 0.12)
	slash.set("streaks", 0.75)
	slash.set("dissolve", 0.45)
	slash.set("palette", _edge_palette(tint))
	slash.position = at
	slash.rotation.y = yaw
	root.add_child(slash)
	slash.call("slash")


static func _hit(root: Node, at: Vector3, normal: Vector3, style: int, size: float, tint: Color) -> void:
	var hit := _new_node(HIT_PATH)
	if hit == null:
		return
	hit.set("light_enabled", false)
	hit.set("autoplay", false)
	hit.set("free_when_finished", true)
	hit.set("style", style)
	hit.set("size", size)
	hit.set("palette", _edge_palette(tint))
	root.add_child(hit)
	hit.call("hit", at, normal)


## 环火：烤肉串那一圈。烧 0.75 秒就收，不留常驻火。
static func _fire_ring(root: Node, at: Vector3, radius: float, seconds: float) -> void:
	var fire := _new_node(FIRE_PATH)
	if fire == null:
		return
	fire.set("light_enabled", false)
	fire.set("autoplay", false)
	fire.set("shape", FIRE_RING)
	fire.set("size", Vector3(radius, 0.2, radius))
	# 火焰得压得住地面那圈光：高度 0.9、舌数按周长给，不然只是一圈小蜡烛
	fire.set("flame_height", 0.92)
	fire.set("flame_width", 0.4)
	fire.set("tongues", 112)
	fire.set("puffs", 56)
	fire.set("embers", 6)
	fire.set("smoke", 0)
	fire.set("heat", 1.45)
	fire.set("palette", _fire_pal())
	fire.position = at + Vector3.UP * 0.05
	root.add_child(fire)
	fire.call("ignite")
	_fade_out(fire, seconds, 0.45)


## 小爆：命中处炸开一下。焦痕必须关掉，默认它要在地上留 10 秒。
static func _burst(root: Node, at: Vector3, radius: float, seconds: float) -> void:
	var boom := _new_node(BOOM_PATH)
	if boom == null:
		return
	boom.set("light_enabled", false)
	boom.set("autoplay", false)
	boom.set("free_when_done", true)
	boom.set("style", BOOM_GROUND)
	boom.set("radius", radius)
	boom.set("fireball", 16)
	boom.set("smoke", 8)
	boom.set("smoke_time", maxf(0.3, seconds))
	boom.set("smoke_opacity", 0.45)
	boom.set("sparks", 10)
	boom.set("debris", 0)
	boom.set("dust", false)
	boom.set("shockwave", false)
	boom.set("scorch", false)
	boom.set("burn_time", 0.2)
	boom.set("palette", _fire_pal())
	boom.position = at
	root.add_child(boom)
	boom.call("explode_at", at)


## 蒸汽：补给吃下去的那口热气。火苗几乎为零，只留烟和几点火星。
static func _steam(root: Node, at: Vector3, tint: Color, strength: float) -> void:
	var steam := _new_node(FIRE_PATH)
	if steam == null:
		return
	steam.set("light_enabled", false)
	steam.set("autoplay", false)
	steam.set("shape", FIRE_POINT)
	steam.set("size", Vector3(0.35, 0.1, 0.35))
	steam.set("flame_height", 0.55 * strength)
	steam.set("flame_width", 0.4)
	steam.set("tongues", 3 if strength > 0.7 else 0)
	steam.set("puffs", 12)
	steam.set("embers", 6)
	steam.set("smoke", 16)
	steam.set("smoke_opacity", 0.35)
	steam.set("smoke_height", 1.9 * strength)
	steam.set("heat", 0.55)
	steam.set("palette", _steam_pal(tint))
	steam.position = at
	root.add_child(steam)
	steam.call("ignite")
	_fade_out(steam, 0.5, 0.6)


# ------------------------------------------------------------------ 自绘的地面提示

## 地面扇形：判定的那个角度一眼能看出来。半透明面片，0.3 秒淡出。
static func _arc_ground(root: Node, at: Vector3, yaw: float,
		radius: float, degrees: float, tint: Color) -> void:
	var patch := MeshInstance3D.new()
	patch.mesh = _fan_mesh(radius, degrees)
	patch.position = at + Vector3.UP * 0.07
	patch.rotation.y = yaw
	var mat := _glow(tint, 0.26 if degrees >= 359.0 else 0.34)
	patch.material_override = mat
	root.add_child(patch)
	if degrees >= 359.0:
		var rim := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = radius - 0.11
		torus.outer_radius = radius + 0.11
		rim.mesh = torus
		rim.position = at + Vector3.UP * 0.075
		var rim_mat := _glow(tint, 0.62)
		rim.material_override = rim_mat
		root.add_child(rim)
		var rim_tween := rim.create_tween()
		rim_tween.set_parallel(true)
		rim_tween.tween_property(rim_mat, "albedo_color:a", 0.0, 0.34)
		rim_tween.chain().tween_callback(rim.queue_free)
	var tween := patch.create_tween()
	tween.set_parallel(true)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tween.tween_property(patch, "scale", Vector3(1.04, 1.0, 1.04), 0.3)
	tween.chain().tween_callback(patch.queue_free)


## 地面圆形范围：半透明面片 + 一圈描边，0.46 秒淡出。半径就是判定半径，不缩水。
static func _area_ground(root: Node, at: Vector3, radius: float, tint: Color) -> void:
	var patch := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = radius
	disk.bottom_radius = radius
	disk.height = 0.012
	disk.radial_segments = 48
	patch.mesh = disk
	patch.position = at + Vector3.UP * 0.075
	var mat := _glow(tint, 0.32)
	patch.material_override = mat
	root.add_child(patch)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.1
	torus.outer_radius = radius + 0.1
	rim.mesh = torus
	rim.position = at + Vector3.UP * 0.08
	var rim_mat := _glow(tint.lightened(0.25), 0.85)
	rim.material_override = rim_mat
	root.add_child(rim)
	var tween := patch.create_tween()
	tween.set_parallel(true)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.46)
	tween.tween_property(rim_mat, "albedo_color:a", 0.0, 0.46)
	tween.tween_property(patch, "scale", Vector3(1.03, 1.0, 1.03), 0.46)
	tween.tween_property(rim, "scale", Vector3(1.03, 1.0, 1.03), 0.46)
	tween.chain().tween_callback(func() -> void:
		patch.queue_free()
		rim.queue_free())


## 地面扩散环：防护菜装上、或单纯的强调。
static func _shock_ring(root: Node, at: Vector3, radius: float, tint: Color) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.09
	torus.outer_radius = radius + 0.09
	ring.mesh = torus
	ring.position = at + Vector3.UP * 0.08
	ring.scale = Vector3(0.25, 1.0, 0.25)
	var mat := _glow(tint, 0.7)
	ring.material_override = mat
	root.add_child(ring)
	var tween := ring.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector3.ONE, 0.45)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.55)
	tween.chain().tween_callback(ring.queue_free)


## 扇形网格：中心一个点，按角度切 20 段拉开。0 度朝 -Z，和刀光的弧同一个朝向约定。
static func _fan_mesh(radius: float, degrees: float) -> ArrayMesh:
	var segments := 20
	var half := deg_to_rad(degrees) * 0.5
	var span := deg_to_rad(degrees)
	var verts := PackedVector3Array()
	verts.resize(segments * 3)
	for i in segments:
		var a0 := -half + span * float(i) / float(segments)
		var a1 := -half + span * float(i + 1) / float(segments)
		var base := i * 3
		verts[base] = Vector3.ZERO
		verts[base + 1] = Vector3(sin(a0), 0.0, -cos(a0)) * radius
		verts[base + 2] = Vector3(sin(a1), 0.0, -cos(a1)) * radius
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# ------------------------------------------------------------------ 小工具

static func _glow(tint: Color, alpha: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint.r, tint.g, tint.b, alpha)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	return mat


## 让一个循环特效自己淡出并释放：先播满 seconds，再用 fade 秒把 amount 压到 0。
static func _fade_out(fx: Node, seconds: float, fade: float) -> void:
	if not fx.is_inside_tree():
		return
	var tween := fx.create_tween()
	tween.tween_interval(seconds)
	tween.tween_property(fx, "amount", 0.0, fade)
	tween.tween_callback(fx.queue_free)


## 按脚本路径造节点：绕开全局类名，全新 clone 的机器上也能跑。
static func _new_node(path: String) -> Node3D:
	var script := load(path) as Script
	if script == null:
		return null
	var node := script.new() as Node3D
	return node


static func _edge_palette(tint: Color) -> Resource:
	var key := tint.to_html(false)
	if _edge_palettes.has(key):
		return _edge_palettes[key] as Resource
	var script := load(EDGE_PALETTE_PATH) as Script
	if script == null:
		return null
	var palette: Resource = script.new()
	palette.set("core_color", tint.lightened(0.55))
	palette.set("glow_color", tint)
	palette.set("tail_color", tint.darkened(0.55))
	palette.set("spark_color", tint.lightened(0.3))
	palette.set("light_color", tint)
	palette.set("core_energy", 2.2)
	palette.set("glow_energy", 1.3)
	_edge_palettes[key] = palette
	return palette


## 火色：默认 orange.tres 的 core 是 (1, 0.9, 0.55)，暗场里看成一团白火；
## 这里把核心压到橙黄、外焰压到橙红，远看才像油锅里的火。
static func _fire_pal() -> Resource:
	if _fire_palette == null:
		var script := load(FIRE_PALETTE_PATH) as Script
		if script == null:
			return null
		var palette: Resource = script.new()
		palette.set("cool", Color(0.62, 0.10, 0.02))
		palette.set("hot", Color(1.0, 0.36, 0.06))
		palette.set("core", Color(1.0, 0.66, 0.20))
		palette.set("smoke", Color(0.2, 0.17, 0.16, 0.7))
		palette.set("light", Color(1.0, 0.5, 0.16))
		palette.set("emission", 1.3)
		_fire_palette = palette
	return _fire_palette


## 蒸汽用一份近白的调色板：火苗是淡淡的白黄，烟是浅灰。
static func _steam_pal(tint: Color) -> Resource:
	var script := load(FIRE_PALETTE_PATH) as Script
	if script == null:
		return null
	var palette: Resource = script.new()
	palette.set("cool", tint.darkened(0.25))
	palette.set("hot", tint)
	palette.set("core", tint.lightened(0.6))
	palette.set("smoke", Color(0.78, 0.78, 0.8, 0.55))
	palette.set("light", tint)
	palette.set("emission", 0.7)
	return palette


## 朝向：EDGEFLUX 的弧以 -Z 为 0 度，这里把「面朝哪」换算成绕 Y 的角度。
static func _yaw(hero: Node3D) -> float:
	var forward := -hero.global_transform.basis.z
	return atan2(-forward.x, -forward.z)


static func _root(hero: Node3D) -> Node:
	if hero == null or not is_instance_valid(hero) or not hero.is_inside_tree():
		return null
	return hero.get_tree().current_scene


static func _scene_root() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	if loop == null:
		return null
	return loop.current_scene

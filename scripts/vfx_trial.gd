extends Node3D
## 可操作的小平台特效试炼场：真实玩家 + 跟随相机 + 无敌静止靶。
## 操作与 effect_test 沙盒一致：WASD 移动、Shift 闪避、空格跳跃、
## 左键火圈、右键冰沙弹，并沿用玩家脚本里的每三次强化规则。

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const RecipeSystemScript = preload("res://scripts/recipe_system.gd")
const ThirdPersonCameraScript = preload("res://scripts/third_person_camera.gd")
const DayNightScript := preload("res://scripts/day_night_cycle.gd")
const FirefliesScript := preload("res://addons/atmolux_fx/nodes_3d/atmolux_fireflies_3d.gd")
const AtmoluxPaletteScript := preload("res://addons/atmolux_fx/core/atmolux_palette.gd")
const LAMP_POSITIONS: Array[Vector3] = [
    Vector3(-3.4, 0.0, -2.0),
    Vector3(3.4, 0.0, -2.0),
]
## lamp_post.tscn 里 Lantern 节点相对灯柱根节点的局部坐标。
const LANTERN_OFFSET: Vector3 = Vector3(-1.45, 3.95, 0.0)

class DummyTarget extends StaticBody3D:
    var is_boss := false

    func take_damage(_amount: float, _knockback: Vector3 = Vector3.ZERO) -> void:
        pass

    func take_fire_ring_hit(_amount: float, _knockback: Vector3 = Vector3.ZERO) -> void:
        pass

    func take_ice_shot_hit(_amount: float, _knockback: Vector3 = Vector3.ZERO, _slow: float = 0.0) -> void:
        pass

    func receive_ice_hit(_pos: Vector3) -> void:
        pass

    func apply_slow(_strength: float, _duration: float) -> void:
        pass


var player: CharacterBody3D
var game_camera: Camera3D
var recipe_system: Node
var day_night: Node
var fireflies: AtmoluxFireflies3D
var fireflies_all: Array[AtmoluxFireflies3D] = []


func _ready() -> void:
    _setup_input()
    _build_world()
    _spawn_player()
    _setup_recipes()
    _spawn_targets()
    _setup_day_night()
    _add_hint_label()
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    print("=== 特效试炼场已就绪 ===")
    print("WASD 移动 | Shift 闪避 · 空格跳跃 | 左键火圈 | 右键冰沙弹 | F 模拟受击 | ESC 退出")


func _setup_input() -> void:
    _add_key("move_forward", KEY_W)
    _add_key("move_back", KEY_S)
    _add_key("move_left", KEY_A)
    _add_key("move_right", KEY_D)
    _add_key("dodge", KEY_SHIFT)
    _add_key("jump", KEY_SPACE)
    _add_key("pause", KEY_ESCAPE)
    _add_key("interact", KEY_F)
    _add_mouse("basic_attack", MOUSE_BUTTON_LEFT)
    _add_mouse("main_skill", MOUSE_BUTTON_RIGHT)


func _add_key(action: StringName, key: Key) -> void:
    if InputMap.has_action(action):
        return
    InputMap.add_action(action)
    var event := InputEventKey.new()
    event.physical_keycode = key
    InputMap.action_add_event(action, event)


func _add_mouse(action: StringName, button: MouseButton) -> void:
    if InputMap.has_action(action):
        return
    InputMap.add_action(action)
    var event := InputEventMouseButton.new()
    event.button_index = button
    InputMap.action_add_event(action, event)


func _build_world() -> void:
    # 第一章同款天空与落雪，让试炼场保持真实雪原天气。
    var env := WorldEnvironment.new()
    env.name = "WorldEnvironment"
    var environment := Environment.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_horizon_color = Color(0.64625, 0.65575, 0.67075, 1)
    sky_material.ground_bottom_color = Color(0.86, 0.9, 0.94, 1)
    sky_material.ground_horizon_color = Color(0.86, 0.9, 0.94, 1)
    var sky := Sky.new()
    sky.sky_material = sky_material
    environment.sky = sky
    environment.background_mode = Environment.BG_SKY
    environment.tonemap_mode = 2
    environment.fog_enabled = false
    env.environment = environment
    add_child(env)

    var sun := DirectionalLight3D.new()
    sun.name = "DirectionalLight3D"
    add_child(sun)
    sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
    sun.light_color = Color(0.674815, 0.674815, 0.674815, 1)
    sun.light_energy = 0.5
    sun.sky_mode = 1
    sun.shadow_enabled = true

    var snowfall := (preload("res://scenes/snow_fall.tscn") as PackedScene).instantiate()
    snowfall.name = "snow_fall"
    add_child(snowfall)

    var ground := StaticBody3D.new()
    ground.name = "TrialGround"
    ground.position = Vector3(0.0, -0.2, 0.0)
    var shape := BoxShape3D.new()
    shape.size = Vector3(12.0, 0.4, 12.0)
    var collision := CollisionShape3D.new()
    collision.shape = shape
    ground.add_child(collision)
    var box := BoxMesh.new()
    box.size = Vector3(12.0, 0.4, 12.0)
    var floor_mesh := MeshInstance3D.new()
    floor_mesh.mesh = box
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.78, 0.82, 0.86)
    floor_mesh.material_override = mat
    ground.add_child(floor_mesh)
    add_child(ground)

    game_camera = ThirdPersonCameraScript.new()
    game_camera.name = "ThirdPersonCamera"
    game_camera.position = Vector3(0.0, 2.5, 5.4)
    game_camera.fov = 65.0
    game_camera.far = 200.0
    add_child(game_camera)
    game_camera.current = true
    game_camera.look_at(Vector3(0.0, 1.15, 0.0), Vector3.UP)


func _spawn_player() -> void:
    player = PLAYER_SCENE.instantiate()
    player.set_script(load("res://scripts/vfx_trial_player.gd"))
    player.position = Vector3(0.0, 0.35, 0.0)
    add_child(player)
    player.camera = game_camera
    # 试炼场保持锅气充足，避免冷锅导致火圈/冰沙弹配方判定失效。
    player.pan_heat.value = 65.0
    player.pan_heat.cooling_rate = 0.0


func _setup_recipes() -> void:
    recipe_system = RecipeSystemScript.new()
    add_child(recipe_system)
    for id in ["chili", "oil", "ice", "fruit", "flour", "cream", "mushroom", "black_salt"]:
        recipe_system.add_upgrade(id)
    # 试炼场默认同时装配酥皮护盾与烤红薯：进场即可看到水波护盾和头顶绿色加号。
    for id in ["pastry_shield", "baked_sweet_potato"]:
        if not RunState.guards.has(id):
            if RunState.guards.size() >= 2:
                RunState.guards.pop_back()
            RunState.guards.append(id)
    var active = recipe_system.get_active_recipes()
    player.configure_build(recipe_system.get_modifiers(), active)
    print("激活配方=", active)


func _setup_day_night() -> void:
    # 与第一章共用同一个循环控制器：白天、变黑、变白，并在夜雨最大时落雷。
    var lamp_scene := preload("res://scenes/lamp_post.tscn") as PackedScene
    for pos in LAMP_POSITIONS:
        var lamp := lamp_scene.instantiate() as Node3D
        lamp.add_to_group("snow_street_lamp")
        lamp.position = pos
        add_child(lamp)

    var controller := Node3D.new()
    controller.name = "DayNight"
    controller.set_script(DayNightScript)
    controller.set("duration", 120.0)
    add_child(controller)
    day_night = controller
    _spawn_fireflies()


func _spawn_fireflies() -> void:
    # 夜晚才出现的萤火虫：两盏路灯旁各散布一簇，白天 amount=0，随夜色淡入。
    var palette := AtmoluxPaletteScript.new() as AtmoluxPalette
    palette.light = Color(1.0, 0.92, 0.45)
    palette.glow = Color(1.0, 0.96, 0.62)
    palette.mote = Color(1.0, 1.0, 0.78)
    palette.haze = Color(0.35, 0.45, 0.30, 0.30)
    palette.particle = Color(1.0, 0.95, 0.35)
    palette.shade = Color(0.08, 0.14, 0.08)
    palette.brightness = 2.0

    for i in LAMP_POSITIONS.size():
        # 簇心直接对齐灯笼本体（而不是灯柱旁的空地），让光点罩住灯。
        var center := LAMP_POSITIONS[i] + LANTERN_OFFSET
        var cluster := _make_firefly_cluster(palette, center, "NightFireflies%d" % (i + 1))
        add_child(cluster)
        fireflies_all.append(cluster)
    fireflies = fireflies_all[0]


func _make_firefly_cluster(palette: AtmoluxPalette, center: Vector3, node_name: String) -> AtmoluxFireflies3D:
    var ff := FirefliesScript.new() as AtmoluxFireflies3D
    ff.name = node_name
    ff.position = center
    ff.box = Vector3(2.2, 2.0, 2.2)
    ff.quality = 3
    ff.count = 80
    ff.blink_period = 2.2
    ff.duty = 0.55
    ff.glow_size = 0.32
    ff.brightness = 2.8
    ff.speed = 0.5
    ff.wander = 0.20
    ff.palette = palette
    ff.use_floor_y = true
    ff.floor_y = 0.0
    ff.floor_soft = 0.7
    ff.amount = 0.0
    return ff


func _update_fireflies(delta: float) -> void:
    if fireflies_all.is_empty() or day_night == null:
        return
    var rain = day_night.get("_rain")
    if rain == null:
        return
    var darkness := clampf(float(rain.amount), 0.0, 1.0)
    var target := clampf((darkness - 0.2) / 0.8, 0.0, 1.0)
    for ff in fireflies_all:
        ff.amount = lerpf(float(ff.amount), target, clampf(delta * 0.8, 0.0, 1.0))


func _spawn_targets() -> void:
    var spots: Array[Vector3] = [
        Vector3(1.6, 0.7, -0.4),
        Vector3(2.5, 0.7, 0.6),
    ]
    for i in spots.size():
        var target := DummyTarget.new()
        target.name = "InvincibleTarget%d" % (i + 1)
        target.position = spots[i]
        target.collision_layer = 2
        target.collision_mask = 0
        target.add_to_group("enemies")

        var shape := CapsuleShape3D.new()
        shape.radius = 0.32
        shape.height = 1.0
        var collision := CollisionShape3D.new()
        collision.shape = shape
        target.add_child(collision)

        var mesh := CapsuleMesh.new()
        mesh.radius = 0.32
        mesh.height = 1.0
        var body := MeshInstance3D.new()
        body.mesh = mesh
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(0.25, 0.60, 0.95)
        mat.emission_enabled = true
        mat.emission = Color(0.10, 0.30, 0.70)
        body.material_override = mat
        target.add_child(body)

        add_child(target)


func _add_hint_label() -> void:
    var layer := CanvasLayer.new()
    var label := Label.new()
    label.text = "WASD 移动 · Shift 闪避 · 空格跳跃 · 左键火圈 · 右键冰沙弹\nF 模拟受击 · ESC 退出 · 入夜下雨、萤火虫，雨最大时落雷"
    label.position = Vector2(12, 12)
    label.add_theme_color_override("font_color", Color.WHITE)
    label.add_theme_font_size_override("font_size", 16)
    layer.add_child(label)
    add_child(layer)


func _process(delta: float) -> void:
    _update_fireflies(delta)
    if is_instance_valid(player):
        player.pan_heat.value = maxf(player.pan_heat.value, 65.0)
    if game_camera != null and is_instance_valid(player):
        game_camera.follow(player, delta, Vector3.ZERO)


func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("pause"):
        get_tree().quit()
    elif event.is_action_pressed("interact") and is_instance_valid(player):
        player.take_damage(6.0)

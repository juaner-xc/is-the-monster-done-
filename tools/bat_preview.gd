extends Node3D
## 蝙蝠模型独立预览（tools 下，不进正式流程）：四只蝙蝠 + 相机 + 灯光，运行即可看到挥翅。

@onready var bats: Array = [$BatTop, $BatMid, $BatBig, $BatDusk]


func _ready() -> void:
	_setup_world()
	_setup_camera()
	_setup_lights()
	var speeds := [6.4, 7.2, 8.0, 5.6]
	for i in bats.size():
		bats[i].set("flap_speed", speeds[i])
		bats[i].set("auto_flap", true)
	$BatDusk.rotation.y = -0.32


func _setup_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.82, 0.85, 0.91)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.75)
	env.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)


func _setup_camera() -> void:
	var cam := Camera3D.new()
	cam.look_at_from_position(Vector3(0.0, 0.1, 6.4), Vector3(0.0, 0.05, 0.0), Vector3.UP)
	cam.fov = 55.0
	cam.current = true
	add_child(cam)


func _setup_lights() -> void:
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, -28, 0)
	key.light_energy = 1.15
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18, 155, 0)
	fill.light_energy = 0.45
	add_child(fill)

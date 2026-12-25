extends Node3D

const EMBER := preload("res://scripts/chapter2/ch02_ember_vfx.gd")
const SHOT := preload("res://scenes/enemy_projectile.tscn")
const BASE := "res://assets/vfx/EmberVFX/effects/"
const EFFECTS := ["explosion_fireball", "elemental_ice_shatter", "magic_arcane_burst", "fire_campfire", "elemental_lightning_strike", "magic_heal_aura"]
var camera: Camera3D
var valve: Node3D
var active: Node3D
var chooser: OptionButton
var path_label: Label
var repeat_box: CheckBox
var yaw := 0.0
var pitch := -0.35
var playing := true
var replay_time := 0.0

func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("20242d")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b8c6dd")
	env.environment.ambient_light_energy = 0.65
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -25, 0)
	sun.light_energy = 0.85
	add_child(sun)
	var slab := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 15.0
	mesh.bottom_radius = 15.0
	mesh.height = 0.25
	slab.mesh = mesh
	slab.position.y = -0.125
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("343944")
	slab.material_override = mat
	add_child(slab)
	var ground := StaticBody3D.new()
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(28, 0.25, 28)
	ground_shape.shape = ground_box
	ground.position.y = -0.125
	ground.add_child(ground_shape)
	add_child(ground)
	valve = load("res://scripts/chapter2/ch02_valve.gd").new()
	valve.position = Vector3(3.0, 0, 0)
	valve.gated = true
	valve.window_open = true
	add_child(valve)
	valve.call("enable_ember_boss_fx")
	camera = Camera3D.new()
	add_child(camera)
	_reset_camera()
	camera.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "Ember VFX / 千席宴炉特效实验室"
	box.add_child(title)
	chooser = OptionButton.new()
	for id in EFFECTS:
		chooser.add_item(id)
	for label in ["Boss / 熔岩弹", "Boss / 冰沙冻结", "Boss / 关阀碎冰", "Boss / 高压冲击"]:
		chooser.add_item(label)
	chooser.item_selected.connect(func(_index: int) -> void: _play())
	box.add_child(chooser)
	path_label = Label.new()
	box.add_child(path_label)
	var row := HBoxContainer.new()
	box.add_child(row)
	for entry in [["播放", _play], ["停止", _stop], ["重置", _reset]]:
		var button := Button.new()
		button.text = entry[0]
		button.pressed.connect(entry[1])
		row.add_child(button)
	repeat_box = CheckBox.new()
	repeat_box.text = "循环播放"
	repeat_box.button_pressed = true
	repeat_box.toggled.connect(func(_on: bool) -> void: _play())
	row.add_child(repeat_box)
	var hint := Label.new()
	hint.text = "右键拖动视角 / WASD 飞行 / Q E 升降 / R 重置 / F 关阀"
	box.add_child(hint)
	_play()
	if "--ember-survey" in OS.get_cmdline_user_args():
		await _survey()
	elif "--ember-integration" in OS.get_cmdline_user_args():
		await _integration()

func _reset_camera() -> void:
	camera.position = Vector3(0, 3.9, 8.4)
	yaw = 0.0
	pitch = -0.40
	camera.rotation = Vector3(pitch, yaw, 0)

func _process(delta: float) -> void:
	if playing and chooser != null and chooser.selected >= EFFECTS.size() and repeat_box.button_pressed:
		replay_time -= delta
		if replay_time <= 0.0:
			_play()
	var movement := Vector3(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	camera.position += camera.basis * movement.normalized() * 7.0 * delta

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		yaw -= event.relative.x * 0.004
		pitch = clampf(pitch - event.relative.y * 0.004, -1.45, 1.45)
		camera.rotation = Vector3(pitch, yaw, 0)
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		_reset()
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F:
		valve.call("interact", self)

func _play() -> void:
	_stop()
	if chooser.selected >= EFFECTS.size():
		_play_integrated(chooser.selected - EFFECTS.size())
		return
	valve.call("reset_visual")
	var file: String = BASE + EFFECTS[chooser.selected] + ".tscn"
	path_label.text = file
	active = load(file).instantiate()
	active.set("repeat", repeat_box.button_pressed)
	active.set("autoplay", false)
	active.set("use_lights", false)
	add_child(active)
	active.call("play")
	playing = true

func _stop() -> void:
	for effect in get_tree().get_nodes_in_group("ch02_ember_transient"):
		if is_ancestor_of(effect):
			effect.queue_free()
	if is_instance_valid(valve):
		valve.call("reset_visual")
	if is_instance_valid(active):
		active.queue_free()
	active = null
	playing = false

func _reset() -> void:
	_reset_camera()
	valve.call("reset_visual")
	_play()

func _survey() -> void:
	for i in EFFECTS.size():
		chooser.select(i)
		_play()
		await get_tree().create_timer(0.45).timeout
		await RenderingServer.frame_post_draw
		var args := OS.get_cmdline_user_args()
		var folder := args[args.find("--ember-survey") + 1]
		var image := get_viewport().get_texture().get_image()
		if image != null:
			image.save_png(folder.path_join(EFFECTS[i] + ".png"))
		print("EMBER_SURVEY ", EFFECTS[i])
	get_tree().quit()


func _play_integrated(index: int) -> void:
	active = Node3D.new()
	add_child(active)
	playing = true
	replay_time = 4.0
	match index:
		0:
			path_label.text = BASE + "fire_campfire / explosion_fireball.tscn"
			var shot := SHOT.instantiate() as Node3D
			active.add_child(shot)
			shot.call("configure", Vector3(-3, 1.0, 0), Vector3.RIGHT, 8.0, 9.0, Color.ORANGE_RED)
			shot.call("enable_ember_lava")
			shot.set_physics_process(false)
			var move := active.create_tween()
			move.tween_property(shot, "position", Vector3(0.5, 0.7, 0), 0.65)
			move.tween_callback(func() -> void:
				shot.call("_lava_impact")
				shot.queue_free())
		1, 2:
			path_label.text = BASE + "elemental_ice_shatter.tscn"
			var at := valve.global_position + Vector3.UP * 1.15
			EMBER.ice_hit(active, at)
			valve.call("receive_ice_hit", at)
			if index == 2:
				var seq := active.create_tween()
				seq.tween_interval(0.9)
				seq.tween_callback(func() -> void: valve.call("interact", self))
		3:
			path_label.text = BASE + "magic_arcane_burst.tscn"
			var warning := EMBER.pressure_warning(active, Vector3.ZERO, 4.5, 0.8)
			var fill := warning.get_node("FillRing") as Node3D
			var seq := active.create_tween()
			seq.tween_property(fill, "scale", Vector3.ONE, 0.8)
			seq.tween_callback(func() -> void:
				warning.queue_free()
				EMBER.pressure_hit(active, Vector3.ZERO, 4.5))

func _integration() -> void:
	repeat_box.button_pressed = false
	for i in 4:
		chooser.select(EFFECTS.size() + i)
		_play()
		await get_tree().create_timer([0.95, 0.65, 1.20, 1.08][i]).timeout
		await RenderingServer.frame_post_draw
		var args := OS.get_cmdline_user_args()
		var folder := args[args.find("--ember-integration") + 1]
		var image := get_viewport().get_texture().get_image()
		if image != null:
			image.save_png(folder.path_join("integrated_%d.png" % i))
		print("EMBER_INTEGRATION ", i, " frozen=", valve.get("frozen"), " closed=", valve.get("closed"))
	get_tree().quit()

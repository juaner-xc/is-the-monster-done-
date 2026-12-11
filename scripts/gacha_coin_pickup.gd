extends Node3D
## 敌人掉落的可拾取扭蛋币：按 F 收进背包。

const MODEL_PATH := "res://assets/models/gold_clover_coin.glb"
const UiSfx := preload("res://scripts/ui_sfx.gd")
const INTERACT_RANGE := 3.2
const TARGET_SIZE := 0.45

var _model: Node3D
var _prompt: Label3D
var _player_near := false
var _taken := false
var _bob_time := 0.0


func _ready() -> void:
	_build_model()
	_build_prompt()
	var area := Area3D.new()
	area.name = "GachaCoinArea"
	var cs := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = INTERACT_RANGE
	cs.shape = shape
	area.add_child(cs)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	add_child(area)


func _build_model() -> void:
	var res := load(MODEL_PATH)
	if not (res is PackedScene):
		return
	_model = (res as PackedScene).instantiate() as Node3D
	if _model == null:
		return
	_model.name = "CoinModel"
	for c in _model.find_children("*", "CollisionShape3D", true, false):
		c.queue_free()

	# GLB 的高金属材质在没有环境贴图的 Godot 场景里会发暗，这里换成明亮的扭蛋币金。
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("f6c945")
	gold.metallic = 0.25
	gold.roughness = 0.34
	gold.emission_enabled = true
	gold.emission = Color("6b3d00")
	gold.emission_energy_multiplier = 0.35
	var groove := StandardMaterial3D.new()
	groove.albedo_color = Color("8a5a12")
	groove.metallic = 0.15
	groove.roughness = 0.5
	for mesh in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		mi.material_override = groove if String(mi.name).contains("Groove") else gold

	add_child(_model)
	_fit_model(_model)
	_model.rotation.x = -0.45


func _fit_model(model: Node3D) -> void:
	var aabb := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = (mi as MeshInstance3D).get_aabb()
		if first:
			aabb = box
			first = false
		else:
			aabb = aabb.merge(box)
	if first:
		return
	var max_dim: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	var s := 1.0
	if max_dim > 0.01:
		s = TARGET_SIZE / max_dim
		model.scale = Vector3.ONE * s
	model.position.y = -(aabb.position.y + aabb.size.y * 0.5) * s


func _build_prompt() -> void:
	_prompt = Label3D.new()
	_prompt.name = "PickupPrompt"
	_prompt.text = "按 F 拾取扭蛋币"
	_prompt.font_size = 42
	_prompt.pixel_size = 0.011
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.position = Vector3(0.0, 1.05, 0.0)
	_prompt.modulate = Color(1.0, 0.91, 0.58)
	_prompt.visible = false
	add_child(_prompt)


func _on_body_entered(body: Node3D) -> void:
	if body != null and body.is_in_group("Player"):
		_player_near = true


func _on_body_exited(body: Node3D) -> void:
	if body != null and body.is_in_group("Player"):
		_player_near = false


func _process(delta: float) -> void:
	if _prompt != null:
		_prompt.visible = _player_near and not _taken and not get_tree().paused and not Engine.is_editor_hint()
	if _model == null or _taken:
		return
	_bob_time += delta
	_model.rotation.y += delta * 1.6
	_model.position.y = sin(_bob_time * 2.4) * 0.08


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if Engine.is_editor_hint() or _taken or not _player_near or get_tree().paused:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_take()


func _take() -> void:
	_taken = true
	UiSfx.play_pickup(self)
	RunState.give_gacha_coin()
	RunState.save_progress()
	var game := get_tree().current_scene
	if game != null:
		var hud := game.get("hud") as Object
		if hud != null and hud.has_method("show_notice"):
			hud.show_notice("捡到扭蛋币 ×1 · 按 Tab 查看背包", "扭蛋币")
	queue_free()

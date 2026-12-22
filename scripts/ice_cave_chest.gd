extends Node3D

const UiSfx := preload("res://scripts/ui_sfx.gd")
## 第一章雪原·冰洞宝箱：由 game.gd 注入 host，借用主场景玩家与相机。
## 洞口蝙蝠开局藏匿；靠近宝箱按 F 打开后，蝙蝠从洞口扑出攻击，三秒消失。

const BatSwarmScript = preload("res://scripts/chest_bat_swarm.gd")
const REACH := 3.4
## 洞口在冰洞场景内的局部坐标，用来定位蝙蝠涌出的位置。
const MOUTH_LOCAL := Vector3(0.0, 2.0, 3.6)

var host
var _chest: Node3D
var _cave: Node3D
var _prompt: Label3D
var _opened := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var world: Node = host.get_node_or_null("SnowWorld") if host != null else null
	if world == null:
		return
	_cave = world.get_node_or_null("IceCave") as Node3D
	if _cave == null:
		return
	_chest = _cave.get_node_or_null("TreasureChest") as Node3D
	# 洞内蝙蝠开局藏匿并停摆，只有开箱后才从洞口扑出。
	var cave_bats := _cave.get_node_or_null("CaveBats")
	if cave_bats != null:
		cave_bats.set_process(false)
		for c in cave_bats.get_children():
			if c is Node3D:
				c.visible = false
	_prompt = Label3D.new()
	_prompt.name = "IceCaveChestPrompt"
	_prompt.text = "F · 打开宝箱"
	_prompt.font_size = 48
	_prompt.pixel_size = 0.008
	_prompt.outline_size = 6
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.modulate = Color("fff0cf")
	add_child(_prompt)
	if _chest != null:
		_prompt.global_position = _chest.global_position + Vector3.UP * 2.2
	_prompt.hide()


func _process(_delta: float) -> void:
	if _prompt == null or _opened or host == null or not is_instance_valid(host.player):
		if is_instance_valid(_prompt):
			_prompt.hide()
		return
	if _chest == null:
		return
	var offset: Vector3 = host.player.global_position - _chest.global_position
	_prompt.visible = Vector2(offset.x, offset.z).length() < REACH and absf(offset.y) < 3.0


func _unhandled_input(event: InputEvent) -> void:
	if _opened or event.is_echo() or not event.is_action_pressed("interact"):
		return
	if host == null or not is_instance_valid(host.player) or _chest == null:
		return
	var offset: Vector3 = host.player.global_position - _chest.global_position
	if Vector2(offset.x, offset.z).length() >= REACH:
		return
	get_viewport().set_input_as_handled()
	_open_chest()


func _open_chest() -> void:
	if _opened:
		return
	_opened = true
	UiSfx.play_chest(self, "material_chest_open")
	if is_instance_valid(_prompt):
		_prompt.hide()
	if is_instance_valid(_chest):
		var tween := create_tween()
		tween.tween_property(_chest, "scale", Vector3.ONE * 0.74, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(_chest, "scale", Vector3.ONE * 0.62, 0.24).set_trans(Tween.TRANS_QUAD)
	var origin: Vector3 = _cave.to_global(MOUTH_LOCAL) if is_instance_valid(_cave) else Vector3(-55.0, 2.0, -46.4)
	var swarm = BatSwarmScript.new()
	swarm.name = "IceCaveBatSwarm"
	add_child(swarm)
	swarm.call("start", origin, host.player, 9, 3.0)

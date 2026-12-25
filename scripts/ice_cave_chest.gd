extends Node3D

const UiSfx := preload("res://scripts/ui_sfx.gd")
## 第一章雪原·冰洞宝箱：由 game.gd 注入 host，借用主场景玩家与相机。
## 洞口蝙蝠开局藏匿；靠近宝箱按 F 打开后，蝙蝠从洞口扑出攻击，三秒消失。

const BatSwarmScript = preload("res://scripts/chest_bat_swarm.gd")
const REACH := 3.4
const Syrup := preload("res://scripts/cooking_syrup.gd")
var _frost: MeshInstance3D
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
	_opened = RunState.snow_side_rewards.has("snow_cave_treasure")
	if _chest != null:
		# The former exterior chest becomes the final treasure in the same cave.
		_chest.position = Vector3(0, 0, -1.1)
		_chest.scale = Vector3.ONE * 0.43
	if _opened and _chest != null:
		_mark_open_visual()
		var lid := _chest.find_child("Lid", true, false) as Node3D
		if lid != null: lid.rotation.x = -1.85
	if _chest != null:
		add_to_group(Syrup.HEAT_TARGET_GROUP)
		_frost = MeshInstance3D.new()
		var ice := PrismMesh.new()
		ice.size = Vector3(0.72, 0.62, 0.43)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("a7dff5")
		mat.emission_enabled = true
		mat.emission = Color("478aab")
		mat.emission_energy_multiplier = 0.4
		_frost.mesh = ice
		_frost.material_override = mat
		_chest.add_child(_frost)
		_frost.position = Vector3(0, 1.4, 1.22)
		_frost.visible = _locked()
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


func _locked() -> bool:
	return RunState.snow_exploration_open and not _opened and int(RunState.snow_chest_lock_steps.get("snow_cave_treasure", 0)) == 0

func heat_distance(center: Vector3) -> float:
	return _chest.global_position.distance_to(center) if is_instance_valid(_chest) and _locked() else INF

func receive_fire_ring() -> void:
	if _locked() and host.can_use_snow_side_activity() and RunState.advance_snow_chest_lock("snow_cave_treasure", 1):
		if is_instance_valid(_frost): _frost.hide()
		UiSfx.play_chest_unlock(self)
		host.hud.show_notice("冰封锁扣已融化 · 按 F 开箱", "洞窟里的宝藏")

func _process(_delta: float) -> void:
	if is_instance_valid(_frost): _frost.visible = _locked()
	if is_instance_valid(_cave) and is_instance_valid(host.player) and host.can_use_snow_side_activity():
		var local := _cave.to_local(host.player.global_position)
		if absf(local.x) < 6.0 and local.z < 3.6 and local.z > -5.0 and absf(local.y) < 3.0:
			RunState.mark_snow_cave_entered()
	if _prompt == null or _opened or host == null or not is_instance_valid(host.player):
		if is_instance_valid(_prompt):
			_prompt.hide()
		return
	if _chest == null:
		return
	var offset: Vector3 = host.player.global_position - _chest.global_position
	_prompt.text = "F · 查看冰封锁扣" if _locked() else "F · 打开宝箱"
	_prompt.visible = host.can_use_snow_side_activity() and Vector2(offset.x, offset.z).length() < REACH and absf(offset.y) < 3.0


func _unhandled_input(event: InputEvent) -> void:
	if _opened or event.is_echo() or not event.is_action_pressed("interact"):
		return
	if host == null or not is_instance_valid(host.player) or _chest == null:
		return
	var offset: Vector3 = host.player.global_position - _chest.global_position
	if not host.can_use_snow_side_activity() or absf(offset.y) >= 3.0 or Vector2(offset.x, offset.z).length() >= REACH:
		return
	get_viewport().set_input_as_handled()
	if _locked():
		host.hud.show_notice("用爆炒火圈融化冰封锁扣。", "洞窟里的宝藏")
		return
	_open_chest()


func _mark_open_visual() -> void:
	var aura := _chest.get_node_or_null("GoldenFlameAura") as Node3D
	if aura != null: aura.hide()
	var sparkles := _chest.get_node_or_null("Sparkles") as Node3D
	if sparkles != null: sparkles.hide()

func _open_chest() -> void:
	if _opened or _locked():
		return
	if not RunState.claim_snow_side_reward("snow_cave_treasure", 30, "caramel", 2):
		return
	RunState.mark_snow_cave_entered()
	_opened = true
	_mark_open_visual()
	host.hud.show_notice("金币 +30 · 焦糖 ×2", "洞窟里的宝藏")
	var lid := _chest.find_child("Lid", true, false) as Node3D
	if lid != null: create_tween().tween_property(lid, "rotation:x", -1.85, 0.35)
	UiSfx.play_chest(self, "material_chest_open")
	if is_instance_valid(_prompt):
		_prompt.hide()
	if is_instance_valid(_chest):
		var tween := create_tween()
		tween.tween_property(_chest, "scale", Vector3.ONE * 0.50, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(_chest, "scale", Vector3.ONE * 0.43, 0.24).set_trans(Tween.TRANS_QUAD)
	var origin: Vector3 = _cave.to_global(MOUTH_LOCAL) if is_instance_valid(_cave) else Vector3(-55.0, 2.0, -46.4)
	var swarm = BatSwarmScript.new()
	swarm.name = "IceCaveBatSwarm"
	add_child(swarm)
	swarm.call("start", origin, host.player, 9, 3.0)

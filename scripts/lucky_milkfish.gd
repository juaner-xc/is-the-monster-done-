extends Node3D
## 湖中隐藏居民：幸运女神·奶鱼。无需进入深水便可从湖岸交谈。
const Portrait := preload("res://scripts/milkfish_portrait.gd")
const Hint := preload("res://scripts/milkfish_hint.gd")
const Book := preload("res://scripts/book_ui.gd")
const Sfx := preload("res://scripts/ui_sfx.gd")
const MODEL_PATH := "res://assets/models/lucky_milkfish.glb"
const FLOAT_HEIGHT := -0.14
const PORTRAIT_ANGLE := 0.82
const REACH := 5.6
var _game
var _water: Node3D
var _visual: Node3D
var _prompt: Label3D
var _ring: MeshInstance3D
var _base := Vector3.ZERO
var _clock := 0.0
var _dialogue: CanvasLayer
var _text: Label
var _last_mouse := Input.MOUSE_MODE_CAPTURED
var _step := 0
var _lines: Array[String] = []
var _near := false
var _giving_stove_hint := false
var _hint: Control
var _hint_layer: CanvasLayer
var _ripples: Array[MeshInstance3D] = []
var _revealed := false
var _speaker: Label

func setup(game,water: Node3D) -> void:
	_game = game
	_water = water
	process_mode = Node.PROCESS_MODE_ALWAYS
	# 根据水域真实轮廓选择西岸浅滩，放在水面以内但玩家站岸边可交互。
	var center: Vector3 = _water.center
	var direction := Vector3(-1.0,0,0.22).normalized()
	var shore: float = _water.shore_radius(atan2(direction.z, direction.x))
	_base = center + direction * (shore - 1.85)
	_base.y = _water.surface_y
	global_position = _base
	_build_model()
	_build_ripples()
	_prompt = Label3D.new()
	_prompt.text = "幸运女神 · 奶鱼\nF  交谈"
	_prompt.font_size = 32
	_prompt.pixel_size = 0.0065
	_prompt.outline_size = 6
	_prompt.modulate = Color("ffe6a8")
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.position = Vector3(0,2.55,0)
	_prompt.hide()
	add_child(_prompt)

func _build_model() -> void:
	var scene: PackedScene = load(MODEL_PATH) as PackedScene if ResourceLoader.exists(MODEL_PATH) else null
	if scene == null:
		# GLB 尚未被编辑器导入时仍能在运行环境读取。
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(MODEL_PATH),state)==OK:
			_visual = doc.generate_scene(state) as Node3D
	else:
		_visual = scene.instantiate() as Node3D
	if _visual == null: return
	_visual.name = "MilkfishModel"
	_visual.scale = Vector3.ONE * 0.91
	add_child(_visual)
	_visual.position.y = FLOAT_HEIGHT
	# Use an explicit body material so the golden palette also survives GLB import in Compatibility mode.
	var body := _visual.find_child("MilkfishBody*", true, false) as MeshInstance3D
	if body != null:
		var skin := StandardMaterial3D.new()
		skin.albedo_color = Color("e9bd56")
		skin.roughness = 0.69
		skin.emission_enabled = true
		skin.emission = Color("bb7721")
		skin.emission_energy_multiplier = 0.09
		body.material_override = skin

func _build_ripples() -> void:
	_ring = MeshInstance3D.new()
	_ring.name = "BlessingRipple"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.78
	torus.outer_radius = 0.82
	torus.rings = 32
	torus.ring_segments = 6
	_ring.mesh = torus
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.83, 1.0, 0.60)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = Color("8de9ff")
	m.emission_energy_multiplier = 0.23
	_ring.material_override = m
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = 0.015
	add_child(_ring)
	_ripples.append(_ring)
	for i in 2:
		var extra := _ring.duplicate() as MeshInstance3D
		extra.material_override = _ring.material_override.duplicate()
		add_child(extra)
		_ripples.append(extra)

func _process(delta: float) -> void:
	if not is_instance_valid(_game) or not is_instance_valid(_game.get("player")): return
	var player: Node3D = _game.player
	var dist := Vector2(player.global_position.x-global_position.x,player.global_position.z-global_position.z).length()
	_near = dist <= REACH and absf(player.global_position.y-global_position.y)<4.0
	var safe: bool = not _game.startup_initializing and _game.can_use_snow_side_activity() and not player.has_meta("opening_combat") and not player.has_meta("dounai_flight") and not player.has_meta("steam_pan_trial") and not DeathRespawn.active and player.health > 0.0
	var house = _game.get_node_or_null("SnowWorld/House")
	var ready_to_meet: bool = RunState.snow_opening_seen and (house == null or house.opening == null or not house.opening.ice_hint_pending)
	var met := RunState.has_item("_luck_milkfish_met")
	var revealed := ready_to_meet and (dist < 12.0 or met)
	if revealed and not _revealed:
		_clock = 0.0
	_revealed = revealed
	if is_instance_valid(_visual):
		_visual.visible = revealed
	for ripple in _ripples:
		ripple.visible = revealed
	_prompt.visible = _near and safe and ready_to_meet
	if safe and not is_instance_valid(_hint):
		if RunState.has_item("_milkfish_coin_pending") or (RunState.coins > 0 and not RunState.has_item("_milkfish_first_coin_seen") and not met):
			var amount := int(RunState.quest_items.get("_milkfish_coin_pending", 0))
			RunState.quest_items.erase("_milkfish_coin_pending")
			RunState.give_item("_milkfish_first_coin_seen")
			RunState.save_progress()
			_show_hint("金币系统已解锁", "哦？你找到金币啦！它是这里通用的货币，圣诞小镇的商铺有很多好东西。对了……想知道更多的话，就来湖边找我哦！", amount)
			Sfx.play_reward(self, "item_collected")
		elif RunState.magic_recipe_received and not RunState.has_item("_milkfish_cooking_seen"):
			RunState.give_item("_milkfish_cooking_seen")
			RunState.save_progress()
			_show_hint("料理熟度已解锁", "看，锅气下方多了熟度条！随身烹饪时左键翻炒，等指针进入绿色区域、火候合适，就右键出餐哦！")
		elif (RunState.windward_stage >= 2 or RunState.has_item("_milkfish_shop_pending")) and not RunState.has_item("_milkfish_shop_seen"):
			RunState.quest_items.erase("_milkfish_shop_pending")
			RunState.give_item("_milkfish_shop_seen")
			RunState.save_progress()
			_show_hint("小镇购物", "买到好东西啦！记得在背包里查看哦。金币还可以留着买食材和补给。")
		elif RunState.windward_stage >= 4 and not RunState.has_item("_milkfish_flight_seen"):
			RunState.give_item("_milkfish_flight_seen")
			RunState.save_progress()
			_show_hint("逐风计划", "飞起来啦！注意剩余蒸汽，快耗尽时记得提前找个安全的地方降落。")
		elif RunState.has_item("_milkfish_rare_pending"):
			RunState.quest_items.erase("_milkfish_rare_pending")
			RunState.give_item("_milkfish_rare_seen")
			RunState.save_progress()
			_show_hint("意外的发现", "哇，这个宝箱可不常见！里面的纸条和奖励都值得留意哦。")
		elif RunState.has_item("_milkfish_mechanism_pending"):
			RunState.quest_items.erase("_milkfish_mechanism_pending")
			RunState.give_item("_milkfish_mechanism_seen")
			RunState.save_progress()
			_show_hint("奇怪的机关", "这个锁扣好特别！先看看它的提示，也许手里的料理能帮上忙。")
		elif _near and ready_to_meet and not met:
			_open()
			return
	if get_tree().paused or dist > 36: return
	_clock += delta
	if _visual != null:
		# The lake already has a permanently open spring hole for the milkfish.
		# Swim underneath its edge before approaching the original encounter.
		var swimming := not met and dist > REACH and RunState.snow_exploration_open
		var swim_weight := smoothstep(REACH, REACH + 3.0, dist) if swimming else 0.0
		_visual.position.x = sin(_clock * 1.1) * 0.50 * swim_weight
		_visual.position.z = cos(_clock * 1.1) * 0.55 * swim_weight
		_visual.position.y = FLOAT_HEIGHT + sin(_clock*1.8)*0.065 - 0.9 * (1.0 - smoothstep(0.0, 0.8, _clock)) - 0.46 * swim_weight
		if dist < 12 and dist > 0.2:
			var off := player.global_position-global_position
			var desired := atan2(-off.x,-off.z) + PORTRAIT_ANGLE
			_visual.rotation.y = lerp_angle(_visual.rotation.y,desired,minf(delta*2.4,1.0))
	for i in _ripples.size():
		var t := fmod(_clock * 0.55 + i / 3.0, 1.0)
		var ripple := _ripples[i]
		ripple.scale = Vector3.ONE * (0.45 + 2.3 * t)
		var m := ripple.material_override as StandardMaterial3D
		m.albedo_color.a = (1.0 - t) * 0.58

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or event.is_echo() or not _near: return
	if not _prompt.visible or is_instance_valid(_hint) or not _game.can_use_snow_side_activity(): return
	if _game.player.has_meta("opening_combat"): return
	get_viewport().set_input_as_handled()
	_open()

func _open() -> void:
	if is_instance_valid(_dialogue): return
	_last_mouse = Input.mouse_mode
	_game.shelter_dialogue_active = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_step = 0
	_giving_stove_hint = false
	if RunState.has_item("_luck_milkfish_met"):
		_giving_stove_hint = not RunState.has_item(RunState.MILKFISH_STOVE_HINT)
		if RunState.has_item(RunState.LAKESIDE_STOVE_LIT):
			_lines = ["这儿有个旧灶台，和你的食谱很搭哦！炉子已经暖了，靠近按 F，就能照着食谱备餐。"]
		elif RunState.has_item(RunState.LAKESIDE_FIREWOOD):
			_lines = ["这儿有个旧灶台，和你的食谱很搭哦！把你捡来的柴火放进去，点着后就能用它备餐。"]
		else:
			_lines = ["这儿有个旧灶台，和你的食谱很搭哦！","岸边往里走，几棵树旁边有一捆干柴。捡回来放进灶台，点着后再按 F，就能照着食谱备餐了。"]
		if _giving_stove_hint:
			_lines.append("这座灶台火力稳。选好料理，做完就直接装进背包，留着打架时用。")
	else:
		_lines = ["嘿！你终于来啦！", "奶蛙：咦？你就是之前那个声音？" if RunState.has_item("_milkfish_first_coin_seen") else "奶蛙：咦？你是谁呀？", "嘿嘿，我一直都在这片湖附近哦。至于我是谁……现在还不能告诉你！", "以后发现什么有趣的东西，或者遇到不懂的事情，都可以来找我。说不定我能帮上忙呢！", "奶蛙：好吧，谢谢你！", "送你一枚幸运鳞片和50枚金币吧！下一次成功做出料理，会额外多出一份哦。"]
	_dialogue = CanvasLayer.new()
	_dialogue.layer = 83
	add_child(_dialogue)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialogue.add_child(root)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -390
	panel.offset_right = 390
	panel.offset_top = -210
	panel.offset_bottom = -32
	panel.add_theme_stylebox_override("panel",Book.style(Color("203932f5"),Color("d3b77a"),18))
	root.add_child(panel)
	var portrait := Portrait.new()
	portrait.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	portrait.offset_left = -525
	portrait.offset_right = -380
	portrait.offset_top = -230
	portrait.offset_bottom = -56
	root.add_child(portrait)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",8)
	panel.add_child(col)
	_speaker = Book.label("幸运女神 · 奶鱼",25,Color("f1d692"))
	col.add_child(_speaker)
	_text = Book.paragraph(_lines[0],21,Book.CREAM)
	_text.custom_minimum_size.y = 50
	col.add_child(_text)
	col.add_child(Book.label("F / Enter · 继续     Esc · 跳过",15,Book.MUTED))
	CharacterVoiceManager.begin_dialogue(self)
	_play_greeting_after_display(_dialogue)

func _play_greeting_after_display(dialogue: CanvasLayer) -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	if not is_instance_valid(dialogue) or _dialogue != dialogue or _step != 0:
		return
	if is_instance_valid(_text) and _text.is_visible_in_tree():
		CharacterVoiceManager.speak_line(self, "奶鱼")


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_dialogue) or event.is_echo() or _game.kitchen.page != "": return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_step = _lines.size()
		_advance()
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		_advance()

func _advance() -> void:
	_step += 1
	if _step < _lines.size():
		var line := _lines[_step]
		var is_hero := line.begins_with("奶蛙：")
		_speaker.text = "奶蛙" if is_hero else "幸运女神 · 奶鱼"
		_text.text = line.trim_prefix("奶蛙：")
		return
	var received := RunState.claim_lucky_milkfish()
	if _giving_stove_hint:
		RunState.give_item(RunState.MILKFISH_STOVE_HINT)
		if RunState.save_progress() != OK:
			RunState.take_item(RunState.MILKFISH_STOVE_HINT)
	CharacterVoiceManager.end_dialogue(self)
	_dialogue.queue_free()
	_dialogue = null
	_game.shelter_dialogue_active = false
	get_tree().paused = false
	Input.mouse_mode = _last_mouse
	if received:
		Sfx.play_pickup(self)
		_game.hud.show_notice("幸运女神的祝福 · 幸运鳞片 ×1 · 金币 +50")


func _exit_tree() -> void:
	CharacterVoiceManager.end_dialogue(self)

func _show_hint(title: String, message: String, amount := 0) -> void:
	_hint_layer = CanvasLayer.new()
	_hint_layer.layer = 38
	add_child(_hint_layer)
	_hint = Hint.new()
	_hint_layer.add_child(_hint)
	_hint.dismissed.connect(func() -> void:
		if is_instance_valid(_hint_layer): _hint_layer.queue_free()
		_hint = null)
	_hint.show_hint(title, message, amount)

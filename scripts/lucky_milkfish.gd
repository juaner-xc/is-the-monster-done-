extends Node3D
## 湖中隐藏居民：幸运女神·奶鱼。无需进入深水便可从湖岸交谈。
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
	m.albedo_color = Color(0.98, 0.85, 0.56, 0.38)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = Color("ffd376")
	m.emission_energy_multiplier = 0.23
	_ring.material_override = m
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = 0.015
	add_child(_ring)

func _process(delta: float) -> void:
	if not is_instance_valid(_game) or not is_instance_valid(_game.get("player")): return
	var player: Node3D = _game.player
	var dist := Vector2(player.global_position.x-global_position.x,player.global_position.z-global_position.z).length()
	_near = dist <= REACH and absf(player.global_position.y-global_position.y)<4.0
	_prompt.visible = _near and _game.can_use_snow_side_activity() and not player.has_meta("opening_combat")
	if get_tree().paused or dist > 36: return
	_clock += delta
	if _visual != null:
		_visual.position.y = FLOAT_HEIGHT + sin(_clock*1.8)*0.045
		if dist < 12 and dist > 0.2:
			var off := player.global_position-global_position
			var desired := atan2(-off.x,-off.z) + PORTRAIT_ANGLE
			_visual.rotation.y = lerp_angle(_visual.rotation.y,desired,minf(delta*2.4,1.0))
	_ring.scale = Vector3.ONE*(1.04+0.10*sin(_clock*1.4))

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or event.is_echo() or not _near: return
	if not _game.can_use_snow_side_activity(): return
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
		_lines = ["咦，是一位远道而来的小厨师。","我是这片湖的幸运女神。你看，冰雪再厚，湖水底下仍有温暖。","收下这枚幸运鳞片吧。下一次成功做出料理，会额外多出一份。","还有50枚金币。愿你在找回家的路上，也能遇到好事。"]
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
	panel.offset_top = -184
	panel.offset_bottom = -32
	panel.add_theme_stylebox_override("panel",Book.style(Color("203932f5"),Color("d3b77a"),18))
	root.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",8)
	panel.add_child(col)
	col.add_child(Book.label("幸运女神 · 奶鱼",25,Color("f1d692")))
	_text = Book.paragraph(_lines[0],21,Book.CREAM)
	_text.custom_minimum_size.y = 50
	col.add_child(_text)
	col.add_child(Book.label("F / Enter · 继续",15,Book.MUTED))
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
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_advance()

func _advance() -> void:
	_step += 1
	if _step < _lines.size():
		_text.text = _lines[_step]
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

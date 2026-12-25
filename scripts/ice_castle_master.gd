extends Node3D

## 冰堡主人交互（doubao 模型，女性）。支持：
##  · 初始按 F 问路，带着路上捡到的钥匙时可以顺便归还。
##  · 还钥匙 → 门开 → 豆包经门洞走人大厅（多路点+随坡爬升高度），到画像前站定
##  · 还钥匙后进堡，豆奶赠送旧食谱和雪原路线图。
##  · 食谱解锁后回到门房，保留可选买火柴支线。
##  · 普通对话面板样式同食堂肯德齐，F/Enter 逐句推进，对话期间暂停游戏
const INTERACT_RANGE := 3.4
const WALK_SPEED := 4.2
const TURN_SPEED := 8.0
const PORTRAIT_FACE_RANGE := 5.0
const STRIDE_LENGTH := 1.35
const WALK_SHADER := preload("res://assets/shaders/dounai_walk.gdshader")

var _prompt: Label3D
var _walk_material: ShaderMaterial
var _castle: Node3D

# 对话 UI（与 snow_dining_house 同款样式）
var _overlay: CanvasLayer
var _panel: PanelContainer
var _name_label: Label
var _text_label: Label
var _hint_label: Label
var _lines: PackedStringArray = []
var _speakers: PackedStringArray = []
var _index := 0
var _voice_revision := 0
var _open := false
var _saved_mouse := Input.MOUSE_MODE_VISIBLE

# 门开后演出
var _after_key := false
var _walking := false
var _waypoints: Array[Vector3] = []   # 世界坐标路径点（含各自目标高度）
var _wp_index := 0
var _walk_distance := 0.0
var _walk_done := false
var _dialogue_kind := ""
var _choices: HBoxContainer
var _hearth_fire: OmniLight3D
var _stove: Node3D
var _stove_prompt: Label3D
var _doorway := Vector3.ZERO
var _reward_layer: CanvasLayer
var _reward_video: VideoStreamPlayer
var _reward_playback: ColorRect
var _reward_clock := 0.0

# 画像/喷泉前站位（冰堡本地坐标，由 _castle.global_position 换算到世界）
# 喷泉碰撞半径 4.0（中心 z=-6.15），站位取 z=-1.6 保证站在泉外
const PORTRAIT_STAND_LOCAL := Vector3(-2.1, 1.2, -1.5)
const HALL_APPROACH_LOCAL := Vector3(0.0, 1.2, 5.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_after_key = RunState.ice_castle_keys_returned
	_doorway = global_position
	if _after_key and not RunState.magic_recipe_received:
		_restore_portrait_position.call_deferred()
	_build_door_hearth.call_deferred()
	_setup_walk_material()
	_build_prompt()
	_build_ui()


func _setup_walk_material() -> void:
	var body := $Body as MeshInstance3D
	var surface := body.material_override as StandardMaterial3D
	_walk_material = ShaderMaterial.new()
	_walk_material.shader = WALK_SHADER
	_walk_material.set_shader_parameter("coat_color", surface.albedo_texture)
	_walk_material.set_shader_parameter("coat_normal", surface.normal_texture)
	_walk_material.set_shader_parameter("coat_roughness", surface.roughness_texture)
	_walk_material.set_shader_parameter("coat_metalness", surface.metallic_texture)
	body.material_override = _walk_material
	body.extra_cull_margin = 0.2


func _restore_portrait_position() -> void:
	_resolve_castle()
	if is_instance_valid(_castle):
		global_position = _castle.to_global(PORTRAIT_STAND_LOCAL)
		_face_portrait_visitor(PI)
		reset_physics_interpolation()
	_walk_done = true


func _build_prompt() -> void:
	_prompt = Label3D.new()
	_prompt.text = "按 F 与冰堡主人交谈"
	_prompt.font_size = 48
	_prompt.pixel_size = 0.012
	_prompt.position = Vector3(0, 2.44, 0)
	_prompt.modulate = Color(0.85, 0.95, 1.0)
	_prompt.visible = false
	add_child(_prompt)


func _build_ui() -> void:
	_overlay = CanvasLayer.new()
	_overlay.name = "MasterConversation"
	_overlay.layer = 28
	add_child(_overlay)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(root)
	var skin := Theme.new()
	skin.default_font_size = 18
	root.theme = skin
	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label.add_theme_font_size_override("font_size", 15)
	_hint_label.add_theme_color_override("font_color", Color("fff2d3"))
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = preload("res://scripts/snow_dialogue_panel.gd").new()
	_panel.offset_left = 0
	_panel.offset_right = 0
	_panel.offset_top = 0
	_panel.offset_bottom = 0
	root.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	_panel.add_child(column)
	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 22)
	_name_label.add_theme_color_override("font_color", Color("efd9a8"))
	preload("res://scripts/snow_dialogue_panel.gd").decorate_name(_name_label)
	column.add_child(_name_label)
	_text_label = Label.new()
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.add_theme_font_size_override("font_size", 20)
	_text_label.add_theme_constant_override("line_spacing", 3)
	preload("res://scripts/snow_dialogue_panel.gd").decorate_text(_text_label)
	column.add_child(_text_label)
	_choices = HBoxContainer.new()
	column.add_child(_choices)
	_choices.hide()
	column.add_child(_hint_label)
	_panel.minimum_size_changed.connect(_fit_dialogue)
	root.resized.connect(_fit_dialogue)
	_panel.hide()
	_hint_label.hide()


## 对话框按台词长度自适应：底部居中，最大宽 620，高度随内容收缩
func _fit_dialogue() -> void:
	if not is_instance_valid(_panel):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var width := minf(640.0, viewport_size.x * 0.84)
	_panel.size = Vector2(width, 0.0)
	_panel.position = Vector2(
		(viewport_size.x - _panel.size.x) * 0.5,
		viewport_size.y - _panel.size.y - 24.0
	).round()


func _resolve_castle() -> void:
	if _castle == null or not is_instance_valid(_castle):
		_castle = get_tree().get_first_node_in_group("ice_castle") as Node3D


func _player_in_talk_range() -> bool:
	var player := get_tree().get_first_node_in_group("Player") as Node3D
	return player != null and global_position.distance_squared_to(player.global_position) <= INTERACT_RANGE * INTERACT_RANGE


func _process(delta: float) -> void:
	if is_instance_valid(_reward_video):
		_reward_clock += delta
		if _reward_clock > 22.0 or (_reward_clock > 4.0 and _reward_video.stream_position < 0.01):
			_finish_recipe_video()
	_update_prompts()
	if is_instance_valid(_stove_prompt):
		_stove_prompt.visible = RunState.has_item("_dounai_cook_pending") and not RunState.has_item("_dounai_first_cooked") and not get_tree().paused and near_cooking_stove()
	if _walking and not get_tree().paused:
		_advance_walk(delta)
	elif awaiting_portrait_dialogue() and not get_tree().paused:
		_face_portrait_visitor(delta * TURN_SPEED)


func task_target() -> Vector3:
	return global_position


func cooking_target() -> Vector3:
	return _stove.global_position if is_instance_valid(_stove) else _doorway + Vector3(4.3, 0, 1)


func near_cooking_stove() -> bool:
	var hero := get_tree().get_first_node_in_group("Player") as Node3D
	return is_instance_valid(hero) and hero.global_position.distance_to(cooking_target()) < 3.0


func prepare_first_cooking() -> void:
	var inv := RunState.cooking_inventory
	for ingredient in ["fruit", "ice"]:
		if inv.ingredient_count(ingredient) < 1:
			inv.add_ingredient(ingredient)
	RunState.save_progress()


func first_cooking_finished() -> void:
	if RunState.has_item("_dounai_first_cooked") and RunState.has_item("_dounai_cook_pending") and not _open:
		_start_town_invitation()


func _set_wok_preview(enabled: bool) -> void:
	var hero := get_tree().get_first_node_in_group("Player")
	if is_instance_valid(hero) and hero.get("pan_heat") != null:
		hero.pan_heat.set_wok_preview(enabled)


func _start_town_invitation() -> void:
	_set_wok_preview(true)
	_dialogue_kind = "town_invite"
	_start_dialogue([
		"哇！看起来不错嘛！看来你很有天赋呢！",
		"嘿嘿，谢谢！",
		"对了，圣诞小镇最近可热闹了！那里有不少商铺，卖着各种各样有趣的东西。",
		"如果你还需要什么，不妨去那里逛逛，说不定能找到惊喜呢！",
		"圣诞小镇？听起来不错！",
		"正好，我的车就在门口。要不要我送你过去？",
		"那就麻烦你啦！",
	], ["豆奶", "奶蛙", "豆奶", "豆奶", "奶蛙", "豆奶", "奶蛙"])



func awaiting_portrait_dialogue() -> bool:
	return _walk_done and not _walking and not _open and not RunState.magic_recipe_received


func _update_prompts() -> void:
	if _prompt != null:
		_prompt.text = "F · 与豆奶交谈"
		if not _after_key and RunState.has_item("ice_castle_keys"):
			_prompt.text = "F · 将钥匙还给豆奶"
		_prompt.visible = not _open and not _walking and not Engine.is_editor_hint() and _player_in_talk_range()


func head_to_door() -> void:
	_resolve_castle()
	if not is_instance_valid(_castle):
		return
	_waypoints = [
		_castle.to_global(HALL_APPROACH_LOCAL),
		_castle.to_global(Vector3(0, 1.2, 14.9)),
		_castle.to_global(Vector3(0, 1.2, 19.78)),
		_castle.to_global(Vector3(0, 0.6, 20.22)),
		_castle.to_global(Vector3(0, 0.6, 21.0)),
		_doorway,
	]
	_start_walk()


func _build_door_hearth() -> void:
	var hearth := Node3D.new()
	get_parent().add_child(hearth)
	hearth.global_position = _doorway + Vector3(4.3, 0, 1)
	_stove = hearth
	_stove_prompt = Label3D.new()
	_stove_prompt.text = "门口灶台 · R 备餐"
	_stove_prompt.position = Vector3(0, 1.65, 0)
	_stove_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_stove_prompt.font_size = 40
	_stove_prompt.pixel_size = 0.008
	_stove_prompt.hide()
	hearth.add_child(_stove_prompt)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.18, 1.04, 0.82)
	var base := MeshInstance3D.new()
	base.mesh = mesh
	base.position.y = 0.52
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("40444a")
	base.material_override = iron
	hearth.add_child(base)
	var opening := MeshInstance3D.new()
	var grille := BoxMesh.new()
	grille.size = Vector3(0.63, 0.47, 0.04)
	opening.mesh = grille
	opening.position = Vector3(0, 0.48, 0.43)
	var ember := StandardMaterial3D.new()
	var lit := RunState.match_girl_stage == 3 or RunState.has_item("_dounai_cook_pending") or RunState.has_item("_dounai_first_cooked")
	ember.albedo_color = Color("e48a42") if lit else Color("22272b")
	ember.emission_enabled = lit
	ember.emission = Color("ff852a")
	opening.material_override = ember
	hearth.add_child(opening)
	_hearth_fire = OmniLight3D.new()
	_hearth_fire.light_color = Color("ff9a54")
	_hearth_fire.omni_range = 5.0
	_hearth_fire.light_energy = 1.4
	_hearth_fire.visible = lit
	hearth.add_child(_hearth_fire)
	_hearth_fire.position = Vector3(0, 0.55, 0.65)
	_hearth_fire.set_meta("ember", ember)


func _start_walk() -> void:
	_wp_index = 0
	_walk_distance = 0.0
	_walk_done = false
	_walking = true


func _advance_walk(delta: float) -> void:
	var target := _waypoints[_wp_index]
	var offset := target - global_position
	var distance := Vector2(offset.x, offset.z).length()
	var step_distance := minf(WALK_SPEED * delta, distance)
	if distance > 0.0001:
		_face_direction(offset, delta * TURN_SPEED)
		global_position += offset * (step_distance / distance)
	_walk_distance += step_distance
	var weight := smoothstep(0.0, 0.23, _walk_distance)
	if _wp_index == _waypoints.size() - 1:
		weight *= smoothstep(0.0, 0.28, distance - step_distance)
	_walk_material.set_shader_parameter("gait_weight", weight)
	_walk_material.set_shader_parameter("gait_phase", fposmod(_walk_distance / STRIDE_LENGTH, 1.0))
	if step_distance >= distance:
		global_position = target
		_wp_index += 1
		_walking = _wp_index < _waypoints.size()
		_walk_done = not _walking


func _face_portrait_visitor(max_turn: float) -> void:
	var player := get_tree().get_first_node_in_group("Player") as Node3D
	if player != null:
		var offset := player.global_position - global_position
		if offset.length_squared() <= PORTRAIT_FACE_RANGE * PORTRAIT_FACE_RANGE:
			_face_direction(offset, max_turn)
			return
	if is_instance_valid(_castle):
		_face_direction(_castle.to_global(HALL_APPROACH_LOCAL) - global_position, max_turn)


func _face_direction(offset: Vector3, max_turn: float) -> void:
	if Vector2(offset.x, offset.z).length_squared() < 0.0001:
		return
	# 豆奶网格的脸朝本地 +X。
	var target_yaw := atan2(-offset.z, offset.x)
	global_rotation.y = rotate_toward(global_rotation.y, target_yaw, max_turn)


func _input(event: InputEvent) -> void:
	if not _open and not is_instance_valid(_reward_layer):
		return
	var game := get_tree().current_scene
	if game != null and game.get("kitchen") != null and not game.kitchen.page.is_empty():
		return
	if event is InputEventKey and event.echo:
		return
	if is_instance_valid(_reward_layer):
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			if is_instance_valid(_reward_video):
				_finish_recipe_video()
			else:
				_close_recipe_reward()
		return
	if _open:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			if _dialogue_kind == "offer":
				_choose_offer(false)
			else:
				_close(true)
			return
		if _choices.visible:
			return
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			get_viewport().set_input_as_handled()
			_advance()
		return


func _unhandled_input(event: InputEvent) -> void:
	if _open or is_instance_valid(_reward_layer):
		return
	if Engine.is_editor_hint() or get_tree().paused or not _player_in_talk_range():
		return
	if event is InputEventKey:
		var ek := event as InputEventKey
		if ek.pressed and not ek.echo and ek.keycode == KEY_F:
			get_viewport().set_input_as_handled()
			_talk()


func _talk() -> void:
	if _walking:
		return
	if not _after_key:
		if RunState.chapter_mode and not RunState.holiday_coins_claimed:
			_dialogue_kind = ""
			var reminder := "先和肯德齐聊聊吧。" if RunState.spring_story_stage == RunState.SpringStory.KENDEQI else ("去雪原温泉休息一下，再继续赶路吧。" if RunState.spring_story_stage < RunState.SpringStory.TREE else "两个雪人之间好像挂着只红绒袜，先去拿下来看看吧！")
			_start_dialogue([reminder], ["豆奶"])
			return
		if RunState.has_item("ice_castle_keys"):
			_dialogue_kind = "return"
			_start_dialogue([
				"你好，这是你的钥匙吗？",
				"哇哦！是我的！谢谢你！你不是这个世界的人吧？",
				"嗯，我正在寻找回家的路。请问你知道哪里能找到旧运输路线图吗？",
				"原来如此！我叫豆奶！不介意的话，先进来坐坐吧！我这里正好有一张旧运输路线图。",
			], ["奶蛙", "豆奶", "奶蛙", "豆奶"])
		else:
			_dialogue_kind = "key_search"
			_start_dialogue([
				"你好，请问你是豆奶吗？我正在寻找回家的路。请问你知道哪里能找到旧运输路线图吗？",
				"是我。旧图挂在礼堂里，我带你去看……糟了。我巡夜回来，在翻倒的运输车旁滑了一跤，还听见车轮底下响了一声。钥匙大概是那时候掉的。",
			], ["奶蛙", "豆奶"])
		return
	if not RunState.magic_recipe_received:
		if not RunState.has_item("old_transport_map"):
			_start_map_dialogue()
		else:
			_start_recipe_dialogue()
		return
	if RunState.has_item("_dounai_cook_pending"):
		if RunState.has_item("_dounai_first_cooked"):
			_start_town_invitation()
		else:
			_dialogue_kind = "stove"
			_start_dialogue(["对了，既然有了食谱，不如试着做一道料理吧！门口刚好有个灶台。", "好呀！我试试看。"], ["豆奶", "奶蛙"])
		return
	match RunState.match_girl_stage:
		0, 4:
			_dialogue_kind = "offer"
			_start_dialogue([
				"刚才多亏你找回了钥匙。门房还有柴，火柴倒是一根也没了。",
				"圣诞镇是大家拿旧运输车和废木料建起来的，今夜过节。广场有个卖火柴的小姑娘，你若从那儿过，帮我捎一盒？",
			], ["豆奶", "豆奶"])
		1:
			_dialogue_kind = ""
			_start_dialogue(["沿摩天轮旁的小路往北走。她在广场上，公共灶台的对面。"], ["豆奶"])
		2:
			_dialogue_kind = "delivery"
			_start_dialogue([
				"豆奶接过火柴，蹲在门房的炉子前。第一根没擦着，第二根亮起来。柴火渐渐噼啪作响。",
				"终于暖和起来啦！多亏你帮忙，奶蛙。",
				"奶蛙！你是要从山口过吧？洞口那台烤炉早就疯了，铃倒还响。你离炉门远点。",
			], ["旁白", "豆奶", "豆奶"])
			_light_hearth()
		_:
			_dialogue_kind = ""
			_start_dialogue(["山口洞口的烤炉早就疯了。听见铃也别去揭炉门。"], ["豆奶"])


func _light_hearth() -> void:
	if is_instance_valid(_hearth_fire):
		_hearth_fire.show()
		var ember: StandardMaterial3D = _hearth_fire.get_meta("ember")
		ember.albedo_color = Color("e48a42")
		ember.emission_enabled = true


func _start_dialogue(lines: PackedStringArray, speakers: PackedStringArray) -> void:
	_lines = lines
	_speakers = speakers
	_index = 0
	_open = true
	var game := get_tree().current_scene
	if game != null and game.get("kitchen") != null:
		game.shelter_dialogue_active = true
	CharacterVoiceManager.begin_dialogue(self)
	_saved_mouse = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_line()


func _update_line() -> void:
	_text_label.text = _lines[_index]
	var sp: String = _speakers[_index] if _index < _speakers.size() else ""
	var voice_id := "naiwa_hello" if sp == "奶蛙" and _lines[_index].begins_with("你好，") else ""
	_voice_revision += 1
	var revision := _voice_revision
	if sp.is_empty():
		_name_label.text = "旁白"
		_name_label.add_theme_color_override("font_color", Color("cfd9e0"))
	else:
		_name_label.text = sp
		_name_label.add_theme_color_override("font_color", Color("efd9a8"))
	if _index < _lines.size() - 1:
		_hint_label.text = "Space / 左键 · 下一句    ESC · 跳过对话"
	else:
		_hint_label.text = "Space / 左键 · 结束    ESC · 跳过对话"
	_hint_label.show()
	_panel.show()
	_fit_dialogue()
	_fit_dialogue.call_deferred()
	_play_line_after_display(revision, sp, voice_id)


func _play_line_after_display(revision: int, speaker: String, voice_id: String) -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	if not _open or revision != _voice_revision or not _panel.is_visible_in_tree():
		return
	CharacterVoiceManager.speak_line(self, speaker, voice_id)


func _advance() -> void:
	_index += 1
	if _index < _lines.size():
		_update_line()
	elif _dialogue_kind == "offer":
		_show_choices()
	else:
		_close()


func _show_choices() -> void:
	_voice_revision += 1
	CharacterVoiceManager.speak_line(self, "")
	_hint_label.text = "选择接下委托，或继续前往山口"
	for label in ["接下零钱，去买火柴", "先沿路线去山口"]:
		var button := Button.new()
		button.text = label
		_choices.add_child(button)
		button.pressed.connect(_choose_offer.bind(_choices.get_child_count() == 1))
	_choices.show()
	_choices.get_child(0).grab_focus()
	_fit_dialogue()
	_fit_dialogue.call_deferred()


func _choose_offer(accept: bool) -> void:
	RunState.match_girl_stage = 1 if accept else 4
	if accept:
		RunState.give_item("coins", 3)
	RunState.save_progress()
	for button in _choices.get_children():
		_choices.remove_child(button)
		button.queue_free()
	_choices.hide()
	_close()


func _close(skipped := false) -> void:
	_voice_revision += 1
	CharacterVoiceManager.end_dialogue(self)
	_open = false
	_panel.hide()
	_hint_label.hide()
	get_tree().paused = false
	Input.mouse_mode = _saved_mouse
	var game := get_tree().current_scene
	if game != null and game.get("kitchen") != null:
		game.shelter_dialogue_active = false
	var kind := _dialogue_kind
	_dialogue_kind = ""
	match kind:
		"key_search":
			if not RunState.has_item("_dounai_key_search"):
				RunState.give_item("_dounai_key_search")
				RunState.save_progress()
		"return":
			_resolve_castle()
			if RunState.take_item("ice_castle_keys"):
				if is_instance_valid(_castle):
					_castle.open_by_key()
				RunState.ice_castle_keys_returned = true
				RunState.save_progress()
				_begin_after_key_walk()
		"map":
			RunState.give_item("old_transport_map")
			RunState.snow_portrait_seen = true
			if RunState.save_progress() != OK:
				RunState.take_item("old_transport_map")
				RunState.snow_portrait_seen = false
				game.hud.show_notice("路线图尚未领取，请再与豆奶交谈")
				return
			game.refresh_snow_minimap()
			game.hud.show_notice("获得旧运输路线图 · 地图已解锁，按 M 查看")
			_start_recipe_dialogue()
		"stove":
			_light_hearth()
			if not _walking and global_position.distance_to(_doorway) > 3.0:
				head_to_door()
		"town_invite":
			_set_wok_preview(false)
			var old_stage := RunState.windward_stage
			RunState.take_item("_dounai_cook_pending")
			RunState.give_item("_dounai_town_invited")
			RunState.windward_stage = 1
			if RunState.save_progress() != OK:
				RunState.give_item("_dounai_cook_pending")
				RunState.take_item("_dounai_town_invited")
				RunState.windward_stage = old_stage
				game.hud.show_notice("请再与豆奶交谈，保存出发进度")
			else:
				game.hud.show_notice("锅气：挥锅蓄热，趁热备餐可加快制作并增加产量。", "首次料理完成")
		"recipe":
			if not RunState.magic_recipe_received:
				var inventory := RunState.cooking_inventory
				var previous_ingredients: Dictionary = inventory.ingredients.duplicate()
				var previous_journal := RunState.cooking_journal.duplicate()
				var portrait_seen := RunState.snow_portrait_seen
				var previous_stage := RunState.windward_stage
				var previous_coins := RunState.coins
				var had_map := RunState.has_item("old_transport_map")
				RunState.give_item("old_recipe_book")
				if not had_map:
					RunState.give_item("old_transport_map")
				RunState.magic_recipe_received = true
				RunState.give_item("_dounai_cook_pending")
				RunState.coins += RunState.HEAT_SHOT_PACK_PRICE
				RunState.snow_portrait_seen = true
				inventory.add_ingredient("fruit",2)
				inventory.add_ingredient("ice",2)
				if not RunState.cooking_journal.has("ice_shot"):
					RunState.cooking_journal.append("ice_shot")
				if RunState.save_progress() == OK:
					if skipped:
						_start_stove_dialogue()
					else:
						_show_recipe_reward()
				else:
					RunState.take_item("old_recipe_book")
					if not had_map:
						RunState.take_item("old_transport_map")
					RunState.magic_recipe_received = false
					RunState.take_item("_dounai_cook_pending")
					RunState.windward_stage = previous_stage
					RunState.coins = previous_coins
					RunState.snow_portrait_seen = portrait_seen
					RunState.cooking_journal.assign(previous_journal)
					inventory.ingredients = previous_ingredients
					inventory.changed.emit()
					get_tree().current_scene.hud.show_notice("食谱和路线图还在豆奶手里 · 再按 F 交谈")
		"delivery":
			if RunState.take_item("matches"):
				RunState.match_girl_stage = 3
				RunState.save_progress()
				if game != null and game.get("hud") != null:
					game.hud.show_notice("火柴已交给豆奶 · 门房的炉火暖起来了")

func _start_map_dialogue() -> void:
	_face_portrait_visitor(PI)
	_dialogue_kind = "map"
	_start_dialogue([
		"对了，你看那幅画。那是初代的画像，据说这座礼堂就是为了纪念他而建造的。",
		"初代？",
		"嗯！不过说起来，你和画像里的人好像有点像呢！",
		"诶？是吗？",
		"嘿嘿，可能是我看错啦！",
		"对了，你说的运输路线图在哪里？",
		"在这里！",
	], ["豆奶", "奶蛙", "豆奶", "奶蛙", "豆奶", "奶蛙", "豆奶"])


func _start_recipe_dialogue() -> void:
	_dialogue_kind = "recipe"
	_start_dialogue([
		"咦？你是厨师？",
		"嗯……不过，我还只是个见习厨师。",
		"那你应该会喜欢这个！这是我收藏的一本旧食谱，据说已经有上百年历史了。送给你吧！",
		"真的可以吗？谢谢你！",
	], ["豆奶", "奶蛙", "豆奶", "奶蛙"])


func _start_stove_dialogue() -> void:
	_dialogue_kind = "stove"
	_start_dialogue(["对了，既然有了食谱，不如试着做一道料理吧！门口刚好有个灶台。", "好呀！我试试看。"], ["豆奶", "奶蛙"])


func _show_recipe_reward() -> void:
	var game := get_tree().current_scene
	game.recipe_arrival_active = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_reward_layer = CanvasLayer.new()
	_reward_layer.layer = 105
	add_child(_reward_layer)
	# 原始 MP4 对应的 Theora/Vorbis 转码，保留原片和音轨。
	_reward_playback = ColorRect.new()
	_reward_playback.color = Color.BLACK
	_reward_playback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reward_layer.add_child(_reward_playback)
	_reward_video = VideoStreamPlayer.new()
	_reward_video.expand = true
	_reward_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reward_playback.add_child(_reward_video)
	_reward_playback.resized.connect(_layout_recipe_video)
	_layout_recipe_video()
	var skip := Button.new()
	skip.text = "跳过动画  →"
	skip.add_theme_font_size_override("font_size", 20)
	_reward_playback.add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.offset_left = -208.0
	skip.offset_top = -70.0
	skip.offset_right = -22.0
	skip.offset_bottom = -22.0
	skip.pressed.connect(_finish_recipe_video)
	_reward_clock = 0.0
	_reward_video.finished.connect(_finish_recipe_video)
	_reward_video.stream = load("res://assets/cinematics/recipe_arrival.ogv") as VideoStream
	if _reward_video.stream == null:
		_finish_recipe_video()
	else:
		_reward_video.play()


func _layout_recipe_video() -> void:
	if not is_instance_valid(_reward_video):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var width := minf(viewport_size.x, viewport_size.y * 16.0 / 9.0)
	_reward_video.size = Vector2(width, width * 9.0 / 16.0)
	_reward_video.position = (viewport_size - _reward_video.size) * 0.5


func _finish_recipe_video() -> void:
	if not is_instance_valid(_reward_video):
		return
	_reward_video.stop()
	_reward_playback.hide()
	_reward_playback.queue_free()
	_reward_playback = null
	_reward_video = null
	_show_recipe_reward_card()


func _show_recipe_reward_card() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.035, 0.045, 0.9)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reward_layer.add_child(shade)
	var book := preload("res://scripts/recipe_book_surface.gd").new()
	book.size = Vector2(1160, 630)
	shade.add_child(book)
	var viewport_size := get_viewport().get_visible_rect().size
	var fit := minf(viewport_size.x / 1160.0, viewport_size.y / 630.0) * 0.92
	book.scale = Vector2.ONE * fit
	book.position = (viewport_size - book.size * fit) * 0.5
	_reward_text(book, "获得新物品", Vector2(150, 95), Vector2(420, 45), 26)
	_reward_text(book, "旧食谱·旅途料理手札", Vector2(150, 152), Vector2(420, 70), 32)
	_reward_text(book, "一本尚未写完的料理手札，\n能够记录旅途中发现的料理配方。", Vector2(150, 260), Vector2(420, 120), 22)
	_reward_text(book, "食谱系统已解锁", Vector2(635, 95), Vector2(420, 55), 32)
	_reward_text(book, "已收录配方：冰沙弹", Vector2(635, 178), Vector2(420, 50), 25)
	var icon := preload("res://scripts/recipe_illustration.gd").new()
	icon.position = Vector2(775, 235)
	icon.size = Vector2(145, 110)
	book.add_child(icon)
	icon.set_kind("ice_shot")
	_reward_text(book, "魔法水果 + 冰块", Vector2(635, 355), Vector2(420, 35), 22)
	_reward_text(book, "故事还没有写完，\n剩下的每一页，都由你亲手书写。", Vector2(635, 399), Vector2(420, 80), 21)
	_reward_text(book, "旧运输路线图已收好\n地图已解锁 · 按 M 打开", Vector2(150, 360), Vector2(420, 80), 24)
	_reward_text(book, "[F / Enter / Esc] 继续旅途", Vector2(300, 585), Vector2(570, 40), 22, Color("e9ce97"))
	book.modulate.a = 0.0
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(book, "modulate:a", 1.0, 0.25)



func _reward_text(parent: Control, value: String, at: Vector2, box: Vector2, font_size: int, color := Color("493a2c")) -> void:
	var label := Label.new()
	label.text = value
	label.position = at
	label.size = box
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)


func _close_recipe_reward() -> void:
	if is_instance_valid(_reward_video):
		_reward_video.stop()
		_reward_video = null
		_reward_playback = null
	_reward_layer.queue_free()
	_reward_layer = null
	var game := get_tree().current_scene
	game.recipe_arrival_active = false
	get_tree().paused = false
	Input.mouse_mode = _saved_mouse
	game.refresh_snow_minimap()
	game.hud.show_notice("获得旧食谱 · 旅费 +5 金币")
	_start_stove_dialogue()


## 门开后：豆包经门洞走人大厅到喷泉/画像前（无骨骼，整体滑行+颠簸）
## 路径：门前台阶对正 → 踏上基座 → 过门洞 → 厅中央 → 喷泉/画像前
## 高度按实测地形：模型脚底=节点原点，门前台阶顶 0.6 → 基座/大厅地板 1.2（HALL_FLOOR）
func _begin_after_key_walk() -> void:
	_after_key = true
	_resolve_castle()
	if _castle != null and is_instance_valid(_castle):
		_waypoints = [
			_castle.to_global(Vector3(0.0, 0.6, 21.0)),
			_castle.to_global(Vector3(0.0, 0.6, 20.22)),
			_castle.to_global(Vector3(0.0, 1.2, 19.78)),
			_castle.to_global(Vector3(0.0, 1.2, 14.9)),
			_castle.to_global(HALL_APPROACH_LOCAL),
			_castle.to_global(PORTRAIT_STAND_LOCAL),
		]
	else:
		_waypoints = [
			global_position + Vector3(0.0, 0.0, -4.0),
			global_position + Vector3(0.0, 0.0, -10.0),
		]
	_start_walk()


func _exit_tree() -> void:
	CharacterVoiceManager.end_dialogue(self)
	if _open or is_instance_valid(_reward_layer):
		get_tree().paused = false

extends Control
## 游戏开场：古埃及壁画开场动画，播完或按 Esc 跳过直接进入书屋。
const MuralHandoff := preload("res://scripts/mural_handoff.gd")
const HOME := "res://scenes/front_end.tscn"
const PANEL_SHADER := preload("res://shaders/entry_mural_panels.gdshader")
const MURAL_DIR := "res://assets/cinematics/entry/murals/"
const PANEL_TIMES := [0.0,5.8,14.2,22.0,30.5,40.6]
const DURATION := 51.0
const PANEL_FADE := 1.15
const MUSIC_PATH := "res://assets/cinematics/entry/sun_god_ra_opening.mp3"
@export_range(-30.0, 0.0, 0.5) var music_level_db := -18.0
@export var narration_stream: AudioStream
@export_range(-30.0, 6.0, 0.5) var narration_volume_db := 0.0
var narration_player: AudioStreamPlayer
var opening_music: AudioStreamPlayer
var music_length := 0.0
var mural: ColorRect
var mural_material: ShaderMaterial
var murals: Array[Texture2D] = []
var time_elapsed := 0.0
var panel_index := -1
var idle := 0.0
var paused := false
var leaving := false
var skip_button: Button
var pause_button: Button

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	var ui_theme := Theme.new()
	ui_theme.default_font = preload("res://assets/ui/fonts/LXGWWenKaiScreen.ttf")
	theme = ui_theme
	var dark := ColorRect.new()
	dark.color = Color("101710")
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dark)
	folio = Control.new()
	folio.size = Vector2(1280,720)
	add_child(folio)
	folio.clip_contents = true
	for i in range(1,7):
		var path := MURAL_DIR + "plate_%02d.jpg" % i
		var tex := load(path) as Texture2D if ResourceLoader.exists(path,"Texture2D") else CinematicFlow.load_frame_texture(path)
		if tex != null: murals.append(tex)
	if murals.size() != 6:
		push_warning("开场壁画缺失，跳过开场。")
		get_tree().change_scene_to_file.call_deferred(HOME)
		return
	mural = ColorRect.new()
	mural.name = "OriginalMuralPanels"
	mural.position = Vector2.ZERO
	mural.size = folio.size
	mural.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mural_material = ShaderMaterial.new()
	mural_material.shader = PANEL_SHADER
	mural.material = mural_material
	folio.add_child(mural)
	_update_panel(0.0)
	_build_caption()
	pause_button = _control("暂停  Space",_pause)
	skip_button = _control("跳过  Esc",_skip_home)
	resized.connect(_layout)
	_layout()
	ResourceLoader.load_threaded_request(HOME, "PackedScene")
	var audio_config := ConfigFile.new()
	audio_config.load("user://study_ui.cfg")
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, float(audio_config.get_value("audio", "volume", 0.8)))))
	_build_opening_music()
	_build_narration()
	if is_instance_valid(opening_music): opening_music.play()
	if is_instance_valid(narration_player): narration_player.play()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.5)

func _layout() -> void:
	if not is_instance_valid(folio): return
	var bounds := get_viewport_rect().size
	var factor := minf(bounds.x/1280.0, bounds.y/720.0)
	folio.scale = Vector2.ONE * factor
	folio.position = (bounds-folio.size*factor)*0.5
	pause_button.position = Vector2(982,18)
	skip_button.position = Vector2(1126,18)

func _control(words: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.size = Vector2(134,33)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_color_override("font_color",Color("f3e2bd"))
	b.add_theme_color_override("font_hover_color",Color("fff6dc"))
	b.add_theme_color_override("font_pressed_color",Color("d9ad66"))
	# 半透明深棕底，压在金色壁画边饰上也看得清
	for state in ["normal","hover","pressed"]:
		var box := StyleBoxFlat.new()
		var alpha := 0.58
		if state == "hover": alpha = 0.82
		elif state == "pressed": alpha = 0.92
		box.bg_color = Color(0.09, 0.06, 0.04, alpha)
		box.set_corner_radius_all(5)
		box.content_margin_left = 10.0
		box.content_margin_right = 10.0
		b.add_theme_stylebox_override(state, box)
	b.pressed.connect(action)
	folio.add_child(b)
	return b

func _pause() -> void:
	if leaving or not is_instance_valid(mural): return
	paused = not paused
	if is_instance_valid(opening_music): opening_music.stream_paused = paused
	if is_instance_valid(narration_player): narration_player.stream_paused = paused
	pause_button.text = "继续  Space" if paused else "暂停  Space"

func _skip_home() -> void:
	_return_home(true)

func _return_home(skipped := false) -> void:
	if leaving: return
	leaving = true
	pause_button.hide()
	skip_button.hide()
	if skipped and is_instance_valid(opening_music):
		if paused: opening_music.stop()
		else: create_tween().tween_property(opening_music, "volume_db", -80.0, 0.5)
	if is_instance_valid(narration_player):
		if paused: narration_player.stop()
		else: create_tween().tween_property(narration_player, "volume_db", -80.0, 0.2)
	# Keep the last original mural on screen while the destination is prepared.
	if skipped:
		await CinematicFlow.cover(0.3)
	else:
		await create_tween().tween_property(caption, "modulate:a", 0.0, 0.24).finished
		var handoff := MuralHandoff.new()
		handoff.name = "MuralHandoff"
		get_tree().root.add_child(handoff)
		handoff.prepare(murals.back(), opening_music)
	var packed: PackedScene
	while ResourceLoader.load_threaded_get_status(HOME) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	if ResourceLoader.load_threaded_get_status(HOME) == ResourceLoader.THREAD_LOAD_LOADED:
		packed = ResourceLoader.load_threaded_get(HOME) as PackedScene
	else:
		packed = load(HOME) as PackedScene
	if packed == null:
		var overlay := get_tree().root.get_node_or_null("MuralHandoff")
		if overlay != null: overlay.queue_free()
		CinematicFlow.reveal(0.3)
		leaving = false
		skip_button.show()
		return
	var tree := get_tree()
	var result := tree.change_scene_to_packed(packed)
	if result != OK:
		var overlay := tree.root.get_node_or_null("MuralHandoff")
		if overlay != null: overlay.queue_free()
		CinematicFlow.reveal(0.3)
		leaving = false
		skip_button.show()
	elif skipped:
		CinematicFlow.reveal(0.5)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not leaving:
		idle = 0.0
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_skip_home()
		elif event.keycode == KEY_SPACE:
			get_viewport().set_input_as_handled()
			_pause()

const CUES := [
	[0.0, "在这个世界里，魔法并不只是力量。"],
	[2.8, "料理，是人们传递愿望的一种方式。"],
	[5.8, "一锅热汤，寄托健康的祝愿；"],
	[8.3, "一块面包，承载饱腹的心意；"],
	[10.8, "一道料理，也可以成为人与人之间情感的传递。"],
	[14.2, "但随着时间推移，人们开始追求更强大的料理、"],
	[17.8, "更高的厨师等级，以及能够实现更多愿望的华美作品。"],
	[22.0, "无法达到标准的料理、失败的魔法实验，"],
	[24.9, "旧厨具，失去用途的机械，"],
	[27.0, "以及那些没有得到回应的愿望……都被人们遗弃。"],
	[30.5, "然而，这些东西并没有真正消失。"],
	[33.0, "它们仍保留着创造时的魔力，"],
	[35.2, "连同残留的愿望，汇入世界的裂境，"],
	[37.7, "逐渐形成了一个独立的世界——饥饿异界。"],
	[40.6, "而现实世界的奶蛙，这一次的评选依然失败。"],
	[43.9, "带着不甘与些许失落，它回到了自己的小房子书屋。"],
	[47.5, "这一次，它想做出一道真正属于自己的料理……"],
]
var folio: Control
var caption: Label
func _build_caption() -> void:
	caption = Label.new()
	caption.position = Vector2(60,626)
	caption.size = Vector2(1160,86)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font := FontVariation.new()
	font.base_font = preload("res://assets/ui/fonts/SourceHanSerifCN-Regular.otf")
	font.spacing_glyph = 3
	font.variation_embolden = 0.25
	caption.add_theme_font_override("font",font)
	caption.add_theme_font_size_override("font_size",32)
	caption.add_theme_color_override("font_color",Color("ffedc4"))
	caption.add_theme_color_override("font_shadow_color",Color("1c0c04"))
	caption.add_theme_constant_override("shadow_offset_y",3)
	caption.add_theme_constant_override("outline_size",4)
	caption.add_theme_color_override("font_outline_color",Color("311b0cbc"))
	caption.modulate.a = 0.0
	folio.add_child(caption)

func _build_opening_music() -> void:
	var clip := load(MUSIC_PATH) as AudioStreamMP3
	if clip == null: return
	clip.loop = false
	clip.loop_offset = 0.0
	music_length = clip.get_length()
	opening_music = AudioStreamPlayer.new()
	opening_music.name = "OpeningMusic"
	opening_music.bus = &"BGM"
	opening_music.stream = clip
	opening_music.volume_db = -80.0
	add_child(opening_music)

func _build_narration() -> void:
	if narration_stream == null: return
	narration_player = AudioStreamPlayer.new()
	narration_player.name = "OpeningNarration"
	narration_player.bus = &"SFX"
	narration_player.stream = narration_stream
	narration_player.volume_db = narration_volume_db
	add_child(narration_player)

func _update_panel(t: float) -> void:
	var index := 0
	for i in range(1,PANEL_TIMES.size()):
		if t >= PANEL_TIMES[i]: index = i
	var previous := maxi(0,index-1)
	var local_time := t-float(PANEL_TIMES[index])
	var end := float(PANEL_TIMES[index+1]) if index+1 < PANEL_TIMES.size() else DURATION
	var span := end-float(PANEL_TIMES[index])
	if panel_index != index:
		panel_index = index
		mural_material.set_shader_parameter("image_a",murals[previous])
		mural_material.set_shader_parameter("image_b",murals[index])
	mural_material.set_shader_parameter("blend_amount",1.0 if index == 0 else clampf(local_time/PANEL_FADE,0.0,1.0))
	var motion := smoothstep(0.0,span,local_time)
	if index == 5: motion = 1.0-motion
	mural_material.set_shader_parameter("zoom_a",1.035)
	mural_material.set_shader_parameter("zoom_b",1.0+motion*0.035)
	mural_material.set_shader_parameter("pan_a",0.006 if previous%2 == 0 else -0.006)
	mural_material.set_shader_parameter("pan_b",motion*0.006*(1.0 if index%2 == 0 else -1.0))
	mural_material.set_shader_parameter("elapsed",t)
	mural_material.set_shader_parameter("veil",1.0-smoothstep(50.4,DURATION,t))

func _process(delta: float) -> void:
	if not is_instance_valid(mural) or leaving: return
	idle += delta
	var opacity := 1.0 if paused else 1.0-smoothstep(1.8,2.4,idle)
	for button in [pause_button,skip_button]:
		button.visible = opacity > .005
		button.modulate.a = opacity
	if paused: return
	time_elapsed += delta
	var t := minf(time_elapsed,DURATION)
	_update_panel(t)
	if t >= DURATION:
		_return_home()
		return
	if is_instance_valid(opening_music) and music_length > 0.0:
		var pos := opening_music.get_playback_position()
		var gain := smoothstep(0.0, 0.5, pos) * smoothstep(0.0, 0.8, music_length - pos)
		var voice_duck_db := -5.0 if is_instance_valid(narration_player) and narration_player.playing else 0.0
		var section_trim := -4.0 * smoothstep(15.0, 16.4, pos)
		opening_music.volume_db = music_level_db + section_trim + voice_duck_db + linear_to_db(maxf(gain, 0.0001))
	var until := 51.0
	for i in range(CUES.size()-1, -1, -1):
		var start: float = CUES[i][0]
		if t >= start:
			if caption.text != CUES[i][1]:
				caption.text = CUES[i][1]
			caption.modulate.a = smoothstep(0.0,0.29,t-start)*smoothstep(0.0,0.29,until-t)
			return
		until = start

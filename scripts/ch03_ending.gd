extends CanvasLayer
## Shared ending sequence: ending card, letter, credits, and the greed retry choice.
const Book = preload("res://scripts/book_ui.gd")
const FONT = preload("res://assets/ui/fonts/SourceHanSerifCN-Regular.otf")
var root: Control
var finished := false
var finish_callback: Callable
var restart_callback: Callable
var reselect_callback: Callable
var greed_screen: Control
var greed_error: Label
var greed_buttons: Array[Button] = []
var choosing := false
var title_text := ""
var ending_id := ""
var credits_page: Control
## 片尾谢幕音乐（渚）：从 1:07 起播到曲终，制作人员名单在曲终前保持定格。
const CREDITS_MUSIC_PATH := "res://assets/Audio/chapter3_credits_nagisa.mp3"
const CREDITS_MUSIC_START := 67.0
const CREDITS_MUSIC_DB := -4.0
var credits_music: AudioStreamPlayer
var credits_music_tween: Tween
var credits_music_remaining := 0.0

func play(id: String, callback: Callable, restart: Callable = Callable(), reselect: Callable = Callable()) -> void:
	layer = 150
	process_mode = Node.PROCESS_MODE_ALWAYS
	finish_callback = callback
	restart_callback = restart
	reselect_callback = reselect
	ending_id = id
	# 终宴只有两个结局：接受交易「贪婪的奴隶」（opening）与拒绝交易「正直善良」（upright）。
	title_text = {"opening":"开席","upright":"正直善良"}.get(id,"正直善良")
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var skin := Theme.new()
	skin.default_font = FONT
	skin.default_font_size = 20
	root.theme = skin
	var background := ColorRect.new()
	background.color = Color("0d0b0b")
	root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_after_recap()

func _after_recap() -> void:
	if finished or is_instance_valid(greed_screen):
		return
	# 两个结局都直接进入结局卡；「尾声 · 归来」小剧场已从流程中删除。
	_show_credits()

func _show_credits() -> void:
	if finished: return
	finished = true
	# Keep the original branch-specific ending statement before the new farewell.
	var page = preload("res://scenes/frog_farewell/CreditsPage.gd").new()
	page.name = "EndingSummary"
	page.heading = "结局 · " + title_text
	page.body = {"opening":"生活供能未能恢复。奶蛙留在终宴，成为新的囚徒。","upright":"奶蛙留下魔力，帮助异界继续生活。末席终于解脱。"}.get(ending_id,"")
	# The opening ending goes straight from the ending card to the greed retry choice;
	# the farewell letter and rolling credits belong to the endings that leave the banquet.
	var next: Callable = _show_greed_choice if ending_id == "opening" and reselect_callback.is_valid() else _show_farewell_letter
	_mount_credits_page(page, next)

func _mount_credits_page(page: Control, next: Callable) -> void:
	if is_instance_valid(credits_page):
		credits_page.hide()
		credits_page.queue_free()
	credits_page = page
	root.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.completed.connect(next, CONNECT_ONE_SHOT)

## Closing sequence: the team's letter to players (dynamic ink text), then the
## scrolling credits card that rests on THE END. The credits music starts with
## the letter and plays through to the end of the track.
func _show_farewell_letter() -> void:
	_start_credits_music()
	var page = preload("res://scenes/frog_farewell/FarewellLetter.tscn").instantiate()
	page.action_text = "继续" if ending_id == "opening" and reselect_callback.is_valid() else "返回冒险时序"
	_mount_credits_page(page, _show_team_credits)

func _show_team_credits() -> void:
	var page = preload("res://scenes/frog_farewell/CreditsRoll.tscn").instantiate()
	# Keep the rested THE END card until the credits track has played out; the
	# player can still press to leave early.
	page.hold_gate = func() -> bool: return credits_music_remaining <= 0.0
	page.on_leave = func() -> void: _fade_credits_music(0.8)
	_mount_credits_page(page, _after_credits)

func _process(delta: float) -> void:
	if credits_music_remaining > 0.0:
		credits_music_remaining = maxf(0.0, credits_music_remaining - delta)

func _start_credits_music() -> void:
	if is_instance_valid(credits_music):
		return
	if not ResourceLoader.exists(CREDITS_MUSIC_PATH, "AudioStream"):
		return
	var track := ResourceLoader.load(CREDITS_MUSIC_PATH) as AudioStreamMP3
	if track == null:
		return
	track.loop = false
	credits_music_remaining = maxf(0.0, track.get_length() - CREDITS_MUSIC_START)
	if credits_music_remaining <= 0.0:
		return
	credits_music = AudioStreamPlayer.new()
	credits_music.name = "CreditsMusic"
	credits_music.stream = track
	credits_music.process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("BGM") >= 0:
		credits_music.bus = "BGM"
	credits_music.volume_db = -40.0
	add_child(credits_music)
	credits_music.play(CREDITS_MUSIC_START)
	credits_music_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	credits_music_tween.tween_property(credits_music, "volume_db", CREDITS_MUSIC_DB, 1.4)

func _fade_credits_music(duration: float) -> void:
	credits_music_remaining = 0.0
	if not is_instance_valid(credits_music):
		return
	if credits_music_tween != null:
		credits_music_tween.kill()
	credits_music_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	credits_music_tween.tween_property(credits_music, "volume_db", -60.0, maxf(0.05, duration))
	credits_music_tween.tween_callback(credits_music.stop)

func _after_credits() -> void:
	if ending_id == "opening" and reselect_callback.is_valid():
		_show_greed_choice()
	else:
		_return()


func _label(parent: Control, words: String, size: int, tint: Color) -> void:
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if not finished and event.physical_keycode in [KEY_ESCAPE, KEY_F, KEY_SPACE, KEY_ENTER]:
			_after_recap()
			get_viewport().set_input_as_handled()

func _return() -> void:
	get_tree().paused = false
	if finish_callback.is_valid(): finish_callback.call()

## Only the existing opening ending receives this retry interaction; the ending
## card ("结局 · 开席") jumps straight here instead of showing the letter and credits.
func _show_greed_choice() -> void:
	if is_instance_valid(greed_screen):
		return
	var old_children := root.get_children()
	greed_screen = Control.new()
	greed_screen.name = "GreedEndingChoice"
	root.add_child(greed_screen)
	greed_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dark := ColorRect.new()
	dark.color = Color("100c17")
	greed_screen.add_child(dark)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dust := ColorRect.new()
	dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	greed_screen.add_child(dust)
	dust.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void fragment() {
	vec2 uv=UV;
	vec2 p=uv*vec2(22.0,13.0)+vec2(0.03,0.12)*TIME;
	vec2 cell=floor(p);
	vec2 local=fract(p)-vec2(hash(cell+2.0),hash(cell+8.0));
	float d=length(local);
	float spark=(1.0-smoothstep(0.015,0.055,d))*step(0.88,hash(cell));
	float glow=(1.0-smoothstep(0.02,0.15,d))*step(0.88,hash(cell))*0.18;
	float pulse=0.55+0.45*sin(TIME*1.2+hash(cell)*6.28);
	vec3 color=mix(vec3(0.64,0.34,0.84),vec3(0.94,0.71,0.31),step(0.5,hash(cell+3.0)));
	float haze=max(0.0,1.0-length((uv-vec2(0.5,0.3))*vec2(1.7,2.0)));
	COLOR=vec4(vec3(0.15,0.07,0.22)*haze*0.5+color*(spark+glow)*pulse, 1.0);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	dust.material = mat
	var frame := Panel.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := StyleBoxFlat.new()
	border.bg_color = Color.TRANSPARENT
	border.border_color = Color("866d4c")
	border.set_border_width_all(1)
	frame.add_theme_stylebox_override("panel", border)
	greed_screen.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 24
	frame.offset_right = -24
	frame.offset_top = 24
	frame.offset_bottom = -24
	var center := CenterContainer.new()
	greed_screen.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = minf(690.0, root.size.x - 80.0)
	column.add_theme_constant_override("separation", 16)
	center.add_child(column)
	_label(column, "你成为了贪婪的奴隶", 46, Color("eac582"))
	_label(column, "THE SLAVE OF GREED", 18, Color("b99867"))
	column.add_child(Book.rule())
	_label(column, "黄金食谱给予了你渴望的一切，\n却也夺走了你原本拥有的东西。", 24, Color("e8dfdc"))
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 12
	column.add_child(spacer)
	_greed_action(column, "重新踏上旅途", "重新开始游戏，从最初的旅程出发。", restart_callback, false)
	_greed_action(column, "洗心革面，重新选择", "回到最后的交易，不必重新游玩前三章。", reselect_callback, true)
	greed_error = Label.new()
	greed_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	greed_error.add_theme_color_override("font_color", Color("edb3a8"))
	column.add_child(greed_error)
	greed_screen.modulate.a = 0.0
	column.modulate.a = 0.0
	for btn in greed_buttons:
		btn.disabled = true
	var reveal := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	reveal.tween_property(greed_screen, "modulate:a", 1.0, 0.8)
	reveal.tween_callback(func():
		for child in old_children:
			if is_instance_valid(child): child.hide())
	reveal.tween_property(column, "modulate:a", 1.0, 0.75)
	reveal.tween_callback(func():
		for btn in greed_buttons: btn.disabled = false)

func _greed_action(column: VBoxContainer, title: String, detail: String, action: Callable, primary: bool) -> void:
	var btn := Book.button(title, primary)
	btn.custom_minimum_size.y = 54
	column.add_child(btn)
	greed_buttons.append(btn)
	btn.pressed.connect(_choose_greed_action.bind(action))
	_label(column, detail, 17, Color("bfb2b7"))

func _choose_greed_action(action: Callable) -> void:
	if choosing or not action.is_valid():
		return
	choosing = true
	for btn in greed_buttons: btn.disabled = true
	action.call()

func show_choice_error(message: String) -> void:
	choosing = false
	if is_instance_valid(greed_error): greed_error.text = message
	for btn in greed_buttons: btn.disabled = false

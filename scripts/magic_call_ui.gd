extends Ch02Dialogue
## Display adapter only: Ch02Dialogue still owns lines, voice, typewriter and advance.
signal call_closed(id: String, completed: bool)

var call_id := ""
var incoming_id := ""
var natural_end := false
var _saved_pause := false
var _frozen_player: Node
var _saved_player_mode := Node.PROCESS_MODE_INHERIT

func _ready() -> void:
	super._ready()
	layer = 170
	process_mode = Node.PROCESS_MODE_ALWAYS
	$Incoming.hide()
	finished.connect(_on_call_finished)

func _build_ui() -> void:
	_thought_shade = $DimBackground
	_panel = $CallWindow
	_name_label = $CallWindow/OrnateFrame/Content/DialoguePanel/Dialogue/CharacterName
	_text_label = $CallWindow/OrnateFrame/Content/DialoguePanel/Dialogue/DialogueText
	_hint = $CallWindow/OrnateFrame/Footer/ContinueHint
	_style = _skin(Color("302016"), Color("bb9755"), 22)
	_panel.add_theme_stylebox_override("panel", _style)
	var parchment := StyleBoxTexture.new()
	parchment.texture = preload("res://assets/ui/achievements/paper.png")
	parchment.modulate_color = Color(0.40, 0.28, 0.18, 1)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		parchment.set_content_margin(side, 20)
	$CallWindow/OrnateFrame/Content/DialoguePanel.add_theme_stylebox_override("panel", parchment)
	$Incoming.add_theme_stylebox_override("panel", _skin(Color("291b12"), Color("d2ac61"), 12))
	_name_label.add_theme_color_override("font_color", Color("e6b970"))
	for l in [$CallWindow/OrnateFrame/Header/Title, $CallWindow/OrnateFrame/Header/Status, _hint, $Incoming/Text]:
		l.add_theme_color_override("font_color", Color("f0d7a1"))
	var hangup: Button = $CallWindow/OrnateFrame/Footer/HangupButton
	hangup.add_theme_stylebox_override("normal", _skin(Color("69352d"), Color("ae7652"), 7))
	hangup.add_theme_stylebox_override("hover", _skin(Color("874439"), Color("e1a76d"), 7))
	hangup.pressed.connect(hang_up)
	$CallWindow.mouse_filter = Control.MOUSE_FILTER_PASS
	_set_mouse_pass($CallWindow/OrnateFrame)

func _set_mouse_pass(n: Node) -> void:
	if n is Control and not n is Button:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_set_mouse_pass(c)

func _skin(bg: Color, gold: Color, inset: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = gold
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, inset)
	return style

func _position_line() -> void:
	pass

func _frame_nearby_speaker() -> void:
	pass

func _set_visible_panel(value: bool) -> void:
	if is_instance_valid(_panel):
		_panel.visible = value
	if is_instance_valid(_thought_shade):
		_thought_shade.visible = value

func _process(delta: float) -> void:
	super._process(delta)
	if is_playing():
		_thought_shade.show()

func ring(id: String) -> void:
	if is_playing() or incoming_id == id:
		return
	incoming_id = id
	$Incoming/Text.text = "◇  陶陶正在联系你  ◇\nT 接听"
	$Incoming.show()
	Ch02Audio.play_2d(self, "bell", -9.0)

func silence() -> void:
	incoming_id = ""
	$Incoming.hide()

func accept(id: String, lines: Array, hero: Node = null) -> void:
	if is_playing() or lines.is_empty():
		return
	silence()
	call_id = id
	natural_end = false
	_saved_pause = get_tree().paused
	_frozen_player = hero
	if is_instance_valid(hero):
		_saved_player_mode = hero.process_mode
		hero.process_mode = Node.PROCESS_MODE_DISABLED
	add_to_group("magic_call_active")
	get_tree().paused = true
	play(lines)

func _next_line() -> void:
	if _index + 1 >= _lines.size():
		natural_end = true
	super._next_line()

func _input(event: InputEvent) -> void:
	if not is_playing():
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		hang_up()
		return
	# Consume advance before gameplay or paused menus can see the same key.
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode in [KEY_F, KEY_SPACE, KEY_ENTER] or event.keycode in [KEY_F, KEY_SPACE, KEY_ENTER]):
		get_viewport().set_input_as_handled()
		if _reveal < float(_length):
			_reveal = float(_length)
			_text_label.visible_characters = -1
		else:
			_next_line()

func hang_up() -> void:
	if is_playing():
		natural_end = false
		stop()

func _on_call_finished() -> void:
	var id := call_id
	call_id = ""
	remove_from_group("magic_call_active")
	if is_instance_valid(_frozen_player):
		_frozen_player.process_mode = _saved_player_mode
	get_tree().paused = _saved_pause
	call_closed.emit(id, natural_end)

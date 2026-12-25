extends SceneTree
## Runtime regression probe: use -- --skip to exercise the original bypass.
var failures: Array[String] = []
var seen_panels: Dictionary = {}
var seen_cues: Dictionary = {}
var welcome_count := 0
var captured := false
var resized_capture := false
var skip_mode := false
var intro_seen := false
var welcome_seen := false
var time := 0.0
var menu_wait := 0.0
var audio_logged := false
var fast_mode := false
var skip_welcome := false
var welcome_skip_sent := false
var input_sent := false
var menu_action_wait := 0.0
var settings_tested := false

func _initialize() -> void:
	skip_mode = "--skip" in OS.get_cmdline_user_args()
	fast_mode = "--fast" in OS.get_cmdline_user_args()
	skip_welcome = "--skip-welcome" in OS.get_cmdline_user_args()
	call_deferred("_start")

func _start() -> void:
	change_scene_to_file("res://scenes/entry_prologue.tscn")

func _assert(value: bool, message: String) -> void:
	if not value:
		failures.append(message)
		push_error("WELCOME_TEST: " + message)

func _process(delta: float) -> bool:
	time += delta
	if time > 115:
		_assert(false, "Timed out")
		quit(1)
		return false
	var scene := current_scene
	if not is_instance_valid(scene): return false
	if scene.name == "EntryPrologue":
		if not intro_seen:
			intro_seen = true
			_assert(scene.murals.size() == 6, "Six murals loaded")
			_assert(scene.CUES.size() == 17, "17 original captions")
			print("WELCOME_TEST intro audio duration=", scene.music_length)
		if fast_mode and not scene.leaving: scene._process(0.34)
		seen_panels[scene.panel_index] = true
		if is_instance_valid(scene.caption) and not scene.caption.text.is_empty():
			seen_cues[scene.caption.text] = true
		if skip_mode and scene.time_elapsed > 0.7 and not scene.leaving:
			var key := InputEventKey.new()
			key.keycode = KEY_ESCAPE
			key.pressed = true
			Input.parse_input_event(key)
		return false
	if scene.name != "FrontEnd": return false
	var handoff := root.get_node_or_null("MuralHandoff")
	if is_instance_valid(handoff):
		_assert(not skip_mode, "Skip unexpectedly made a handoff")
		var welcome = handoff.welcome
		if welcome.running:
			if not welcome_seen:
				welcome_seen = true
				welcome_count += 1
				_assert(not handoff.sheet.visible, "Welcome begins only after page curl")
				_assert(welcome.RIBBON_COUNT == 3, "Three light ribbons")
				_assert(is_instance_valid(welcome.ribbon_field) and welcome.ribbon_field.material is ShaderMaterial, "Ribbon light field")
				_assert(is_instance_valid(welcome.dust_field) and welcome.dust_field.material is ShaderMaterial, "Dust field")
				_assert(is_instance_valid(welcome.backdrop_field) and welcome.backdrop_field.material is ShaderMaterial, "Ambient backdrop")
				_assert(welcome.labels[0].text == "THE WORLD OF MAGIC", "English heading")
				_assert(welcome.labels[1].text == "欢迎来到料理与魔法的世界", "Chinese welcome")
				_assert(welcome.labels[2].text == "《怪物熟了没》", "Game title")
				_assert(welcome.labels[3].text == "WHERE COOKING MEETS MAGIC", "English tagline")
				_assert(scene.transitioning, "Menu blocked during welcome")
				print("WELCOME_TEST welcome begins at ",time)
			if skip_welcome and not welcome_skip_sent and welcome.progress > 0.6:
				welcome_skip_sent = true
				var key := InputEventKey.new()
				key.keycode = KEY_ESCAPE
				key.pressed = true
				Input.parse_input_event(key)
			if not audio_logged and welcome.progress > 3.2:
				audio_logged = true
				print("WELCOME_TEST audio opening=",is_instance_valid(handoff.opening_track) and handoff.opening_track.playing," menu=",handoff.menu_track.playing," menu_db=",handoff.menu_track.volume_db)
				_assert(handoff.menu_track.playing, "Menu music running")
			if not captured and welcome.progress > 3.55:
				captured = true
				_assert(welcome.labels[2].modulate.a > 0.99, "Title fully visible")
				_assert(float(welcome.ribbon_material.get_shader_parameter("reveal")) > 0.99, "Ribbons fully revealed")
				if DisplayServer.get_name() != "headless":
					root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://tools/naiwa_welcome_full.png"))
					root.size = Vector2i(960, 720)
			if captured and not resized_capture and welcome.progress > 4.5:
				resized_capture = true
				if DisplayServer.get_name() != "headless":
					root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://tools/naiwa_welcome_resized.png"))
				_assert(welcome.design.position.x >= -0.1 and welcome.design.position.y >= -0.1, "Safe area remains inside viewport")
		return false
	if scene.transitioning: return false
	menu_wait += delta
	if menu_wait < 0.35: return false
	_assert(is_instance_valid(scene.get_node_or_null("MenuCursorLayer/FireworksCursor")), "Original menu cursor")
	_assert(scene.targets.has("pot") and scene.targets.has("settings") and scene.targets.has("clock"), "Original menu hotspots")
	_assert(scene.get_node("ThemeMusic").playing, "Menu music still playing")
	if skip_mode:
		_assert(welcome_count == 0, "Skip bypassed welcome")
	else:
		_assert(seen_panels.size() == 6, "All 6 mural panels played")
		_assert(seen_cues.size() == 17, "All 17 captions played")
		_assert(welcome_count == 1, "Exactly one welcome")
		if skip_welcome: _assert(welcome_skip_sent, "Welcome skip was exercised")
	# Exercise the existing recipe-book shortcut and close it again.
	if not input_sent:
		input_sent = true
		var tab := InputEventKey.new()
		tab.keycode = KEY_TAB
		tab.pressed = true
		Input.parse_input_event(tab)
		return false
	menu_action_wait += delta
	if menu_action_wait < 0.25: return false
	if not settings_tested:
		settings_tested = true
		_assert(scene.recipe_book.is_open(), "Original Tab recipe-book shortcut")
		scene.recipe_book.close_book()
		return false
	if scene.recipe_book.is_open(): return false
	scene.targets["settings"].pressed.emit()
	_assert(is_instance_valid(scene.modal), "Original settings button opens its modal")
	scene._close_modal()
	print("WELCOME_TEST panels=",seen_panels.size()," cues=",seen_cues.size()," welcomes=",welcome_count," menu_ready=",not scene.transitioning," elapsed=",time," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
	return false

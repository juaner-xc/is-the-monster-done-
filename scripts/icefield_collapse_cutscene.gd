extends CanvasLayer
## The original avalanche scene plays in a separate world, without replacing the
## chapter or resetting the player's position, inventory, quests or boss aftermath.
signal finished
const DEMO := preload("res://scenes/icefield_collapse/collapse_demo.tscn")
const Book := preload("res://scripts/book_ui.gd")
const PHASE_TEXT := [
	"奶蛙：风向突然变了……",
	"冰面裂纹正在向山口蔓延。",
	"雪脊崩落了！",
	"奶蛙：快，沿着旧运输道离开这里！",
]
var _done := false
var _paused_before := false
var _mouse_before := Input.MOUSE_MODE_CAPTURED
var _demo: Node3D
var _caption: Label

func _ready() -> void:
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS
	_paused_before = get_tree().paused
	_mouse_before = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var screen := SubViewportContainer.new()
	screen.stretch = true
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.gui_disable_input = true
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	screen.add_child(viewport)
	_demo = DEMO.instantiate()
	_demo.process_mode = Node.PROCESS_MODE_ALWAYS
	viewport.add_child(_demo)
	_demo.get_node("HUD").hide()
	_demo.set_process_unhandled_key_input(false)
	_demo.sequence.phase_changed.connect(_phase_changed)
	_demo.sequence.escape_ready.connect(_on_escape_ready)
	_caption = Book.label(PHASE_TEXT[0], 26, Color("f6f8ff"))
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.add_theme_color_override("font_outline_color", Color("182839"))
	_caption.add_theme_constant_override("outline_size", 7)
	add_child(_caption)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_caption.offset_left = -500
	_caption.offset_right = 500
	_caption.offset_top = -108
	_caption.offset_bottom = -45
	var skip := Book.label("Esc 跳过演出", 15, Color("dbe6f2"))
	skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -190
	skip.offset_right = -30
	skip.offset_top = 25
	skip.offset_bottom = 50
	_demo._start_demo()

func _phase_changed(phase: int) -> void:
	if is_instance_valid(_caption) and phase >= 0 and phase < PHASE_TEXT.size():
		_caption.text = PHASE_TEXT[phase]

func _on_escape_ready(_exit_transform: Transform3D, _duration: float) -> void:
	_finish.call_deferred()

func _input(event: InputEvent) -> void:
	if not _done and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_finish()

func _finish() -> void:
	if _done:
		return
	_done = true
	hide()
	if is_instance_valid(_demo):
		_demo.storm.stop()
		_demo.impact.stop()
	get_tree().paused = _paused_before
	Input.mouse_mode = _mouse_before
	finished.emit()
	queue_free()

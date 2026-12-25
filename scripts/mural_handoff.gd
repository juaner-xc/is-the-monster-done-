extends CanvasLayer
## Keep the final illustration over the welcome layer until the original corner lifts.
const PAPER := preload("res://shaders/entry_papyrus.gdshader")
const Welcome := preload("res://scripts/magical_welcome.gd")
var sheet := ColorRect.new()
var ink := ShaderMaterial.new()
var welcome: CanvasLayer
var opening_track: AudioStreamPlayer
var menu_track: AudioStreamPlayer
var menu_level := -12.0
var opening_level := -18.0
var mixing := false

func _ready() -> void:
	set_process(false)

func prepare(frame: Texture2D, music: AudioStreamPlayer = null) -> void:
	layer = 121
	welcome = Welcome.new()
	welcome.name = "MagicalWelcome"
	add_child(welcome)
	if is_instance_valid(music) and music.playing:
		var position := music.get_playback_position()
		opening_level = music.volume_db
		music.reparent(self)
		if not music.playing: music.play(position)
		opening_track = music
	var guard := Control.new()
	guard.mouse_filter = Control.MOUSE_FILTER_STOP
	guard.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(guard)
	ink.shader = PAPER
	ink.set_shader_parameter("plate",frame)
	sheet.material = ink
	guard.add_child(sheet)
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	var bounds := get_viewport().get_visible_rect().size
	sheet.size = Vector2(1280,720)*minf(bounds.x/1280.,bounds.y/720.)
	sheet.position = (bounds-sheet.size)*.5

func reveal(quiet: bool) -> void:
	ink.set_shader_parameter("quiet",quiet)
	var tween := create_tween()
	tween.tween_method(_turn,0.0,1.0,0.5 if quiet else 2.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	sheet.hide()
	welcome.begin(quiet)

func bind_menu_music(track: AudioStreamPlayer) -> void:
	menu_track = track
	if not is_instance_valid(menu_track): return
	menu_level = menu_track.volume_db
	if is_instance_valid(opening_track) and opening_track.playing:
		menu_track.volume_db = -80.0
		set_process(true)

func _process(_delta: float) -> void:
	if mixing or not is_instance_valid(menu_track): return
	if not is_instance_valid(opening_track) or not opening_track.playing:
		_crossfade(0.35)
	elif opening_track.stream.get_length() - opening_track.get_playback_position() < 1.4 or welcome.progress >= 5.1:
		_crossfade(1.25)

func _crossfade(duration: float) -> void:
	if mixing or not is_instance_valid(menu_track): return
	mixing = true
	set_process(false)
	var fade := create_tween()
	fade.tween_method(_mix, 0.0, 1.0, duration)

func _mix(weight: float) -> void:
	if is_instance_valid(menu_track):
		menu_track.volume_db = menu_level + linear_to_db(maxf(0.0001, weight))
	if is_instance_valid(opening_track):
		opening_track.volume_db = opening_level + linear_to_db(maxf(0.0001, 1.0 - weight))

func finish_welcome() -> void:
	if not welcome.completed: await welcome.finished
	if is_instance_valid(menu_track): menu_track.volume_db = menu_level
	if is_instance_valid(opening_track): opening_track.stop()
	queue_free()

func _turn(value: float) -> void:
	ink.set_shader_parameter("turn",value)

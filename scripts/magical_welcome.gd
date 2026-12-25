extends CanvasLayer
## One-shot title layer between the original page curl and the live bookroom.
## 欢迎界面的魔法由三层叠成：
##   1. 主光带（welcome_light_ribbon.gdshader）：细、柔、连续，会流动会呼吸；另有伴光带与下方托底光带。
##   2. 光尘（welcome_light_dust.gdshader）：贴着光带轨迹缓慢漂浮、明灭的细碎金点。
##   3. 环境泛光（welcome_backdrop.gdshader）：墨色底上缓慢起伏的暖光，让魔法融进背景。
## 不加入任何交互，只负责让玩家看完壁画后第一次感到这个世界的魔法，然后自然落入主菜单。
signal finished

const DURATION := 6.7
const DESIGN := Vector2(1280, 720)
const SERIF := preload("res://assets/ui/fonts/SourceHanSerifCN-Regular.otf")
const RIBBON := preload("res://shaders/welcome_light_ribbon.gdshader")
const DUST := preload("res://shaders/welcome_light_dust.gdshader")
const BACKDROP := preload("res://shaders/welcome_backdrop.gdshader")
const FLOW := preload("res://assets/Audio/sfxbrew-whoosh.wav")
const CHIME := preload("res://assets/Audio/sfx-pickup.wav")
const RIBBON_COUNT := 3

var root_control: Control
var design: Control
var backdrop_field: ColorRect
var ribbon_field: ColorRect
var dust_field: ColorRect
var backdrop_material: ShaderMaterial
var ribbon_material: ShaderMaterial
var dust_material: ShaderMaterial
var labels: Array[Label] = []
var divider: Line2D
var animation_player: AnimationPlayer
var progress := 0.0
var running := false
var completed := false
var reduced_motion := false
var sound_stage := 0
var audio: AudioStreamPlayer

func _ready() -> void:
	layer = 120
	root_control = Control.new()
	root_control.name = "Background"
	add_child(root_control)
	root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_STOP
	_build_backdrop()
	design = Control.new()
	design.name = "SafeArea"
	design.size = DESIGN
	design.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.add_child(design)
	_build_magic()
	_build_text()
	_build_animation()
	audio = AudioStreamPlayer.new()
	audio.name = "WelcomeSFX"
	audio.bus = &"SFX"
	add_child(audio)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_update_visuals()
	set_process(false)
	set_process_input(false)

func _layout() -> void:
	var bounds := get_viewport().get_visible_rect().size
	var factor := minf(bounds.x / DESIGN.x, bounds.y / DESIGN.y)
	design.scale = Vector2.ONE * factor
	design.position = (bounds - DESIGN * factor) * 0.5

func _build_backdrop() -> void:
	backdrop_field = ColorRect.new()
	backdrop_field.name = "AmbientBackdrop"
	backdrop_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop_material = ShaderMaterial.new()
	backdrop_material.shader = BACKDROP
	backdrop_field.material = backdrop_material
	root_control.add_child(backdrop_field)

func _build_magic() -> void:
	ribbon_material = ShaderMaterial.new()
	ribbon_material.shader = RIBBON
	ribbon_field = _make_field("RibbonField", ribbon_material)
	dust_material = ShaderMaterial.new()
	dust_material.shader = DUST
	dust_material.set_shader_parameter("density", 0.76)
	dust_field = _make_field("DustField", dust_material)

func _make_field(node_name: String, material: ShaderMaterial) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = node_name
	rect.position = Vector2.ZERO
	rect.size = DESIGN
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = material
	design.add_child(rect)
	return rect

func _build_text() -> void:
	var holder := Control.new()
	holder.name = "WelcomeText"
	holder.size = DESIGN
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	design.add_child(holder)
	var lines := ["THE WORLD OF MAGIC", "欢迎来到料理与魔法的世界", "《怪物熟了没》", "WHERE COOKING MEETS MAGIC"]
	var sizes := [19, 37, 64, 17]
	var y := [242, 284, 342, 465]
	var heights := [28, 48, 88, 30]
	for i in range(4):
		var label := Label.new()
		label.name = ["EnglishHeading", "ChineseWelcome", "GameTitle", "EnglishTagline"][i]
		label.text = lines[i]
		label.position = Vector2(140, y[i])
		label.size = Vector2(1000, heights[i])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var font := FontVariation.new()
		font.base_font = SERIF
		font.spacing_glyph = 4 if i == 0 or i == 3 else 2
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", sizes[i])
		label.add_theme_color_override("font_color", Color("e8c477") if i == 0 or i == 3 else Color("fff0c4"))
		holder.add_child(label)
		labels.append(label)
	divider = Line2D.new()
	divider.name = "GoldDivider"
	divider.width = 1.2
	divider.antialiased = true
	divider.default_color = Color("b88a42")
	holder.add_child(divider)

func _build_animation() -> void:
	animation_player = AnimationPlayer.new()
	animation_player.name = "AnimationPlayer"
	add_child(animation_player)
	var animation := Animation.new()
	animation.length = DURATION
	var track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, NodePath(".:progress"))
	animation.track_insert_key(track, 0.0, 0.0)
	animation.track_insert_key(track, DURATION, DURATION)
	var library := AnimationLibrary.new()
	library.add_animation("welcome", animation)
	animation_player.add_animation_library("", library)
	animation_player.animation_finished.connect(func(_name: StringName) -> void: _finish())

func begin(quiet: bool) -> void:
	if running or completed: return
	reduced_motion = quiet
	running = true
	set_process(true)
	set_process_input(true)
	animation_player.play("welcome")

func _process(_delta: float) -> void:
	_update_visuals()
	if progress >= 0.28 and sound_stage == 0:
		sound_stage = 1
		_play_sfx(FLOW, -30.0, 0.85)
	if progress >= 1.25 and sound_stage == 1:
		sound_stage = 2
		_play_sfx(CHIME, -25.0, 1.05)
	if progress >= 5.25 and sound_stage == 2:
		sound_stage = 3
		_play_sfx(FLOW, -33.0, 1.15)

func _play_sfx(stream: AudioStream, level: float, pitch: float) -> void:
	audio.stream = stream
	audio.volume_db = level
	audio.pitch_scale = pitch
	audio.play()

func _update_visuals() -> void:
	var reveal := smoothstep(0.16, 1.85, progress)
	var converge := smoothstep(5.30, 6.40, progress)
	var fade := 1.0 - smoothstep(5.15, 5.85, progress)
	var drift := progress * (0.25 if reduced_motion else 1.0)

	ribbon_material.set_shader_parameter("clock", drift)
	ribbon_material.set_shader_parameter("reveal", reveal)
	ribbon_material.set_shader_parameter("converge", converge)
	ribbon_material.set_shader_parameter("energy", smoothstep(0.04, 0.75, progress))

	dust_material.set_shader_parameter("clock", drift)
	dust_material.set_shader_parameter("reveal", reveal)
	dust_material.set_shader_parameter("converge", converge)
	dust_material.set_shader_parameter("energy", smoothstep(0.5, 1.7, progress) * fade)

	backdrop_material.set_shader_parameter("clock", drift)
	backdrop_material.set_shader_parameter("glow", 0.55 + 0.45 * smoothstep(0.05, 1.7, progress) + 0.22 * converge)

	var starts := [0.83, 1.23, 1.75, 2.3]
	for i in range(labels.size()):
		labels[i].modulate.a = smoothstep(starts[i], starts[i] + 0.65, progress) * fade
	var half := 160.0 * smoothstep(2.25, 3.0, progress)
	divider.points = PackedVector2Array([Vector2(640.0 - half, 442), Vector2(640.0 + half, 442)])
	divider.modulate.a = smoothstep(2.25, 2.85, progress) * fade
	root_control.modulate.a = 1.0 - smoothstep(5.9, DURATION, progress)

func _input(event: InputEvent) -> void:
	if running and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		animation_player.stop()
		_finish()

func _finish() -> void:
	if completed: return
	completed = true
	running = false
	set_process(false)
	set_process_input(false)
	audio.stop()
	root_control.hide()
	finished.emit()

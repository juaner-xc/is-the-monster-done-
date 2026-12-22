extends CanvasLayer
## Transient cinematic state; never written to the adventure save.
var from_film := false
var battle_arrival := false
# 转场影片播完后的落点；为空则影片用默认落点
var pending_scene := ""
var wind: AudioStreamPlayer
var wind_tween: Tween
var curtain: ColorRect
var hold: TextureRect
var snow_veil: ColorRect
var snow_tween: Tween
var snow_loading_label: Label
var _snow_render_suspended := false
var _old_disable_3d := false
# 末帧溶解时长：0 表示切过去即完全直接显示
var hold_dissolve := 0.8

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	curtain = ColorRect.new()
	curtain.color = Color("071018")
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.modulate.a = 0.0
	add_child(curtain)
	# 末帧保持层：转场影片结束时顶住画面，避免切场出现黑屏
	hold = TextureRect.new()
	hold.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hold.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hold.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold.modulate.a = 1.0
	hold.hide()
	add_child(hold)
	# A single screen-space pass, independent from the world weather system.
	snow_veil = ColorRect.new()
	snow_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	snow_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	snow_veil.modulate.a = 0.0
	var snow_shader := Shader.new()
	snow_shader.code = """
shader_type canvas_item;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453); }
float flakes(vec2 uv, float density, float speed) {
    vec2 p = vec2(uv.x * 1.78, uv.y) * density;
    p += vec2(TIME * speed, -TIME * speed * 0.27);
    p.y += p.x * 0.27;
    vec2 cell = floor(p);
    vec2 f = fract(p) - vec2(hash(cell), hash(cell + 19.4));
    return (1.0 - smoothstep(0.05, 0.50, length(f * vec2(0.45, 3.1)))) * step(0.23, hash(cell + 7.0));
}
void fragment() {
    float a = COLOR.a;
    float streaks = clamp(flakes(UV, 26.0, 17.0) + flakes(UV, 62.0, 29.0) * 0.5, 0.0, 1.0);
    float wind_band = sin(UV.y * 19.0 + UV.x * 2.0 + TIME * 3.0) * 0.5 + 0.5;
    vec3 base = mix(vec3(0.79, 0.86, 0.91), vec3(0.96, 0.98, 1.0), wind_band * 0.45 + streaks * 0.55);
    COLOR = vec4(base, clamp(a + streaks * a * (1.0 - a), 0.0, 1.0));
}
"""
	var snow_material := ShaderMaterial.new()
	snow_material.shader = snow_shader
	snow_veil.material = snow_material
	snow_veil.hide()
	add_child(snow_veil)
	snow_loading_label = Label.new()
	snow_loading_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	snow_loading_label.offset_top = -86.0
	snow_loading_label.offset_bottom = -30.0
	snow_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	snow_loading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	snow_loading_label.add_theme_font_size_override("font_size", 22)
	snow_loading_label.add_theme_color_override("font_color", Color("#334b5e"))
	snow_loading_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	snow_loading_label.hide()
	add_child(snow_loading_label)
	wind = AudioStreamPlayer.new()
	add_child(wind)

func start_wind() -> void:
	wind.stream_paused = false
	if wind.playing:
		return
	var stream := load("res://assets/cinematics/snow_wind.ogg") as AudioStreamOggVorbis
	if stream == null:
		return
	stream.loop = true
	wind.stream = stream
	wind.volume_db = -45.0
	wind.play()
	if wind_tween != null:
		wind_tween.kill()
	wind_tween = create_tween()
	wind_tween.tween_property(wind, "volume_db", -17.0, 2.0)

func stop_wind(duration: float = 1.5) -> void:
	if wind_tween != null:
		wind_tween.kill()
	wind_tween = create_tween()
	wind_tween.tween_property(wind, "volume_db", -55.0, duration)
	wind_tween.tween_callback(wind.stop)

func cover(duration: float = 0.65) -> void:
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(curtain, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_SINE)
	await tween.finished

func reveal(duration: float = 1.2) -> void:
	# Keep input blocked until the destination has really become visible.
	var tween := create_tween()
	tween.tween_property(curtain, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_SINE)
	await tween.finished
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE

func hold_frame(path: String) -> void:
	# 用影片最后一帧顶住画面；切场后由目标场景调用 dissolve_hold 溶解掉
	var texture := load_frame_texture(path)
	if texture == null:
		return
	hold.texture = texture
	hold.modulate.a = 1.0
	hold.show()

func dissolve_hold(duration: float = 0.8) -> void:
	if hold.texture == null or not hold.visible:
		return
	var tween := create_tween()
	tween.tween_property(hold, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_SINE)
	await tween.finished
	hold.hide()
	hold.texture = null

func clear_hold() -> void:
	hold.hide()
	hold.texture = null


func load_frame_texture(path: String) -> Texture2D:
	if FileAccess.file_exists(path + ".import"):
		return load(path) as Texture2D
	# New cinematic stills also work before the editor has imported the PNGs.
	var picture := Image.load_from_file(ProjectSettings.globalize_path(path))
	if picture == null or picture.is_empty():
		return null
	return ImageTexture.create_from_image(picture)


func snow_cover(duration: float = 0.9) -> void:
	if snow_tween != null:
		snow_tween.kill()
	snow_veil.show()
	snow_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	snow_tween = create_tween()
	snow_tween.tween_property(snow_veil, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_SINE)
	await snow_tween.finished

func snow_reveal(duration: float = 1.3) -> void:
	if _snow_render_suspended:
		_restore_snow_rendering()
		# Prime the actual destination camera behind the opaque snow veil.
		await get_tree().process_frame
		await get_tree().process_frame
	snow_loading_label.hide()
	if snow_tween != null:
		snow_tween.kill()
	snow_tween = create_tween()
	snow_tween.tween_property(snow_veil, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_SINE)
	await snow_tween.finished
	clear_snow()

func clear_snow() -> void:
	_restore_snow_rendering()
	snow_loading_label.hide()
	if snow_tween != null and snow_tween.is_running():
		snow_tween.kill()
	snow_veil.modulate.a = 0.0
	snow_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	snow_veil.hide()

func snow_loading(message: String) -> void:
	if not snow_veil.visible:
		return
	if not _snow_render_suspended:
		_old_disable_3d = get_viewport().disable_3d
		get_viewport().disable_3d = true
		_snow_render_suspended = true
	snow_loading_label.text = message
	snow_loading_label.visible = not message.is_empty()

func _restore_snow_rendering() -> void:
	if _snow_render_suspended:
		get_viewport().disable_3d = _old_disable_3d
		_snow_render_suspended = false

extends "res://scripts/front_end.gd"
## Spatial bookroom menu. Original front-end remains available as the base class.

const ART := "res://assets/ui/study/"
const STUDY_EDGE_SHADER := preload("res://shaders/study_art_edge.gdshader")
const HOVER_FONT := preload("res://assets/ui/arcane_display_font.tres")
const ScrollMagic := preload("res://scripts/adventure_scroll_magic.gd")
const PotGuideSwirl := preload("res://scripts/pot_guide_swirl.gd")
## 锅旁金色引导光粒的椭圆轨道（StudyCanvas 坐标，锅体约在 270..590 × 450..610）。
const POT_GUIDE_CENTER := Vector2(429.0, 538.0)
const POT_GUIDE_RADIUS := Vector2(205.0, 82.0)
const SCROLL_TITLE := "冒险时序"
const SCROLL_HEIGHT := 240.0
const CLOCK_UNROLL_TIMEOUT := 1.35
const SCROLL_CLOCK_CENTER := Vector2(110, -240)
const CHAPTER_COLORS := [Color("99def7"), Color("ffac68"), Color("d6adfb")]
const FRAME := Vector2(1672, 941)
const ARCHIVE_ANIMATION_RECT := Rect2(656,395,710,426)
const RECIPE_ANIMATION_RECT := Rect2(369,557,585,311)
var room: Control
var room_backdrop: TextureRect
var room_stage: Control
var chapter_scroll: PanelContainer
var scroll_tween: Tween
var scroll_open := false
var scroll_committing := false
var scroll_title: Label
var scroll_invocation: Label
var scroll_magic: ScrollMagic
var hover_label: Label
var hovered := ""
var targets: Dictionary = {}
var actors: Dictionary = {}
var modal: Control
var pot_video: VideoStreamPlayer
var clock_video: VideoStreamPlayer
var clock_open_still: TextureRect
var clock_animating := false
var clock_open_elapsed := 0.0
var pot_still: TextureRect
var pot_guide_back: Control
var pot_guide_front: Control
var pot_guide_alpha := 0.0
## 本局里玩家已经点过锅（或已经开始过第一道料理）：引导不再出现
var pot_guide_done := false
var archive_video: VideoStreamPlayer
var archive_still: TextureRect
var archive_hover_end: TextureRect
var archive_pointer_over := false
var archive_hover_active := false
var recipe_video: VideoStreamPlayer
var recipe_still: TextureRect
var recipe_hover_end: TextureRect
var recipe_pointer_over := false
var recipe_hover_active := false
var clock_actor: TextureRect
var clock_origin := Vector2.ZERO
var room_time := 0.0
var reduced_motion := false
var video_enabled := true
var room_config := ConfigFile.new()
var room_status: Label

func _build_backdrop() -> void:
	room_config.load("user://study_ui.cfg")
	reduced_motion = bool(room_config.get_value("display", "reduced_motion", false))
	video_enabled = bool(room_config.get_value("display", "pot_animation", true))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, float(room_config.get_value("audio", "volume", 0.8)))))
	var ui_theme := Theme.new()
	ui_theme.default_font_size = 20
	theme = ui_theme
	var dark := ColorRect.new()
	dark.color = Color("101410")
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	room_backdrop = TextureRect.new()
	room_backdrop.texture = load(ART + "background.png")
	room_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	room_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	room_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	room_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(room_backdrop)
	resized.connect(_fit_room)

func _render_screen(target: String) -> void:
	_set_archive_hover(false)
	archive_video = null
	archive_still = null
	archive_hover_end = null
	_set_recipe_hover(false)
	recipe_video = null
	recipe_still = null
	recipe_hover_end = null
	if target != "title":
		room = null
		room_stage = null
		pot_video = null
		pot_guide_back = null
		pot_guide_front = null
		pot_guide_alpha = 0.0
		clock_video = null
		clock_open_still = null
		clock_animating = false
		scroll_committing = false
		super._render_screen(target)
		room_backdrop.modulate = Color(0.38, 0.38, 0.38)
		return
	screen_name = "title"
	model_turntable = null
	for child in screen_root.get_children():
		screen_root.remove_child(child)
		child.queue_free()
	chapter_buttons.clear()
	targets.clear()
	actors.clear()
	scroll_open = false
	scroll_committing = false
	modal = null
	hovered = ""
	room_backdrop.modulate = Color.WHITE
	room = Control.new()
	room.name = "StudyRoom"
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_root.add_child(room)
	room_stage = Control.new()
	room_stage.name = "StudyCanvas"
	room_stage.size = FRAME
	room_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.add_child(room_stage)
	_actor("door", Rect2(1002,270,204,336), Rect2(1002,270,204,336))
	pot_still = _actor("pot", Rect2(269,452,320,193), Rect2(270,450,320,193))
	_build_pot_video()
	_build_pot_guide()
	clock_actor = _actor("clock", Rect2(1257,126,376,402), Rect2(1257,126,376,402))
	clock_origin = clock_actor.position
	_build_clock_video()
	recipe_still = _actor("recipes", Rect2(269,632,735,284), Rect2(409,664,503,194))
	_build_recipe_hover_video()
	archive_still = _actor("archive", Rect2(500,247,907,584), Rect2(878,501,404,260))
	_build_archive_hover_video()
	_actor("settings", Rect2(1144,651,322,193), Rect2(1144,651,322,193))
	_branding()
	_hotspot("door", "离开书屋", Rect2(1010,292,185,310), _confirm_exit)
	_hotspot("pot", "继续旅程" if RunState.has_profile() else "开始旅程", Rect2(260,443,345,208), _start_from_pot)
	_hotspot("clock", SCROLL_TITLE + " · 展开章节", Rect2(1260,130,365,397), _toggle_chapters)
	_hotspot("recipes", "料理手记 · Tab", Rect2(412,665,497,193), _open_recipe_book)
	_hotspot("archive", "旅人档案", Rect2(878,501,404,260), _open_archive)
	_hotspot("settings", "设置", Rect2(1140,650,330,196), _open_settings)
	_build_scroll()
	hover_label = _label("", 44, Color("f0e2bd"))
	hover_label.add_theme_font_override("font", HOVER_FONT)
	hover_label.add_theme_color_override("font_outline_color", Color("21180d"))
	hover_label.add_theme_constant_override("outline_size", 4)
	hover_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_label.z_index = 2
	hover_label.hide()
	room_stage.add_child(hover_label)
	room_status = _label("轻触锅、时钟与桌上物件，翻开你的旅程。", 16, Color("aaa48e"))
	room_status.position = Vector2(100,895)
	room_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_stage.add_child(room_status)
	chapter_info = room_status
	_fit_room()

func _fit_room() -> void:
	if not is_instance_valid(room_stage): return
	var factor := minf(size.x / FRAME.x, size.y / FRAME.y)
	room_stage.scale = Vector2.ONE * factor
	room_stage.position = (size - FRAME * factor) * 0.5

func _actor(id: String, crop: Rect2, placement: Rect2) -> TextureRect:
	var atlas := AtlasTexture.new()
	atlas.atlas = load(ART + id + ".png")
	atlas.region = crop
	var image := TextureRect.new()
	image.name = id.capitalize() + "Artwork"
	image.texture = atlas
	image.material = _study_art_material()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.position = placement.position
	image.size = placement.size
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_stage.add_child(image)
	actors[id] = image
	return image

func _study_art_material(packed_video := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = STUDY_EDGE_SHADER
	mat.set_shader_parameter("packed_video", packed_video)
	return mat

func _build_pot_video() -> void:
	if not ResourceLoader.exists(ART + "pot_idle.ogv"): return
	pot_video = VideoStreamPlayer.new()
	pot_video.name = "PotIdleAnimation"
	pot_video.stream = load(ART + "pot_idle.ogv")
	pot_video.expand = true
	pot_video.position = Vector2(208,366)
	pot_video.size = Vector2(455,256)
	pot_video.volume_db = -80.0
	pot_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment(){
 vec4 c = texture(TEXTURE, UV);
 float brightness = max(c.r,max(c.g,c.b));
 float alpha = smoothstep(0.018,0.09,brightness);
 float edge = smoothstep(0.0,0.055,UV.x)*smoothstep(0.0,0.055,1.0-UV.x)
              * smoothstep(0.0,0.16,UV.y)*smoothstep(0.0,0.07,1.0-UV.y);
 COLOR = vec4(c.rgb,alpha*edge);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	pot_video.material = mat
	room_stage.add_child(pot_video)
	pot_video.finished.connect(func() -> void:
		if video_enabled and not reduced_motion: pot_video.play()
	)
	_refresh_video()

## 开局引导：绕锅旋转的金色光粒。拆成前后两层——后层垫在锅图下面，
## 前半圈由前层（z_index 1）画在锅上面，粒子才会像真的绕着锅转。
func _build_pot_guide() -> void:
	pot_guide_alpha = 0.0
	# 每次重新进入书屋标题都重新引导；真正点过锅（_dismiss_pot_guide）后本屏不再出现。
	pot_guide_done = false
	pot_guide_back = _make_pot_guide_layer(false)
	room_stage.add_child(pot_guide_back)
	room_stage.move_child(pot_guide_back, pot_still.get_index())
	pot_guide_front = _make_pot_guide_layer(true)
	pot_guide_front.z_index = 1
	room_stage.add_child(pot_guide_front)

func _make_pot_guide_layer(front: bool) -> Control:
	var layer := PotGuideSwirl.new()
	layer.name = "PotGuideFront" if front else "PotGuideBack"
	layer.layer_front = front
	layer.center = POT_GUIDE_CENTER
	layer.radius = POT_GUIDE_RADIUS
	layer.size = FRAME
	layer.position = Vector2.ZERO
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.visible = false
	return layer

## 只在「刚开局、还没开始过旅程」时引导：没有存档，或第一道料理（origin）还没做完。
## 子类（story_bookroom）可扩展条件。
func _should_show_pot_guide() -> bool:
	return not RunState.has_profile()

func _dismiss_pot_guide() -> void:
	pot_guide_done = true
	pot_guide_alpha = 0.0
	for layer in [pot_guide_back, pot_guide_front]:
		if is_instance_valid(layer):
			layer.visible = false
			layer.modulate.a = 0.0

func _update_pot_guide(delta: float) -> void:
	if not is_instance_valid(pot_guide_back) or not is_instance_valid(pot_guide_front):
		return
	var target := 0.0
	var blocked: bool = transitioning or loading_chapter or is_instance_valid(modal) \
			or (is_instance_valid(recipe_book) and bool(recipe_book.is_open()))
	if not blocked and not pot_guide_done and _should_show_pot_guide():
		target = 1.0
		# 鼠标已经移到锅上（或键盘焦点落在锅上）：光粒让路变淡，不再抢视线。
		if hovered == "pot":
			target = 0.3
	pot_guide_alpha = move_toward(pot_guide_alpha, target, delta * (0.95 if target > pot_guide_alpha else 3.2))
	var shown := pot_guide_alpha > 0.004
	for layer in [pot_guide_back, pot_guide_front]:
		layer.visible = shown
		layer.modulate.a = pot_guide_alpha
		layer.motion_enabled = not reduced_motion

func _build_clock_video() -> void:
	clock_animating = false
	clock_video = null
	clock_open_still = null
	if not ResourceLoader.exists(ART + "clock_unroll_fast.ogv"): return
	clock_open_still = TextureRect.new()
	clock_open_still.name = "ClockUnrolledStill"
	clock_open_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	clock_open_still.texture = load(ART + "clock_open.png")
	clock_open_still.position = Vector2(1280,487)
	clock_open_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	clock_open_still.size = Vector2(320,349)
	clock_open_still.z_index = 1
	clock_open_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_open_still.hide()
	room_stage.add_child(clock_open_still)
	clock_open_still.set_deferred("size", Vector2(320,349))
	clock_video = VideoStreamPlayer.new()
	clock_video.name = "ClockUnrollAnimation"
	clock_video.expand = true
	clock_video.stream = load(ART + "clock_unroll_fast.ogv")
	clock_video.expand = true
	clock_video.z_index = 1
	clock_video.position = clock_open_still.position
	clock_video.size = Vector2(320,349)
	clock_video.volume_db = -80.0
	clock_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment(){
 vec3 rgb = texture(TEXTURE, vec2(UV.x * 0.5, UV.y)).rgb;
 float alpha = texture(TEXTURE, vec2(0.5 + UV.x * 0.5, UV.y)).r;
 COLOR = vec4(rgb, smoothstep(0.04, 0.96, alpha));
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	clock_video.material = mat
	clock_video.hide()
	room_stage.add_child(clock_video)
	clock_video.set_deferred("size", Vector2(320,349))
	clock_video.finished.connect(_finish_clock_open)

func _finish_clock_open() -> void:
	if not scroll_open or loading_chapter or transitioning or not is_instance_valid(clock_video): return
	clock_animating = false
	clock_video.stop()
	clock_open_still.show()
	clock_video.hide()
	_reveal_chapters()

func _build_recipe_hover_video() -> void:
	recipe_hover_active = false
	if not ResourceLoader.exists(ART + "recipes_hover.ogv") or not ResourceLoader.exists(ART + "recipes_hover_end.png"): return
	recipe_hover_end = TextureRect.new()
	recipe_hover_end.name = "RecipeHoverFinalFrame"
	recipe_hover_end.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	recipe_hover_end.texture = load(ART + "recipes_hover_end.png")
	recipe_hover_end.material = _study_art_material()
	recipe_hover_end.position = RECIPE_ANIMATION_RECT.position
	recipe_hover_end.size = RECIPE_ANIMATION_RECT.size
	recipe_hover_end.mouse_filter = Control.MOUSE_FILTER_IGNORE
	recipe_hover_end.hide()
	room_stage.add_child(recipe_hover_end)
	recipe_hover_end.set_deferred("size", RECIPE_ANIMATION_RECT.size)
	recipe_video = VideoStreamPlayer.new()
	recipe_video.name = "RecipeHoverAnimation"
	recipe_video.expand = true
	recipe_video.stream = load(ART + "recipes_hover.ogv")
	recipe_video.position = RECIPE_ANIMATION_RECT.position
	recipe_video.size = RECIPE_ANIMATION_RECT.size
	recipe_video.volume_db = -80.0
	recipe_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	recipe_video.material = _study_art_material(true)
	recipe_video.hide()
	room_stage.add_child(recipe_video)
	recipe_video.set_deferred("size", RECIPE_ANIMATION_RECT.size)
	recipe_video.finished.connect(_finish_recipe_hover)

func _set_recipe_hover(active: bool) -> void:
	recipe_pointer_over = active
	_refresh_recipe_hover()

func _refresh_recipe_hover() -> void:
	if not is_instance_valid(recipe_video) or not is_instance_valid(recipe_still): return
	var active := recipe_pointer_over and screen_name == "title" and video_enabled and not reduced_motion and not transitioning and not loading_chapter and not is_instance_valid(modal)
	if is_instance_valid(recipe_book) and recipe_book.is_open(): active = false
	if active == recipe_hover_active: return
	recipe_hover_active = active
	recipe_still.visible = not active
	recipe_hover_end.hide()
	if active:
		recipe_video.show()
		recipe_video.play()
	else:
		recipe_video.stop()
		recipe_video.hide()

func _finish_recipe_hover() -> void:
	if not recipe_hover_active or not is_instance_valid(recipe_hover_end): return
	recipe_hover_end.show()
	recipe_video.hide()

func _build_archive_hover_video() -> void:
	archive_hover_active = false
	if not ResourceLoader.exists(ART + "archive_hover.ogv") or not ResourceLoader.exists(ART + "archive_hover_end.png"): return
	archive_hover_end = TextureRect.new()
	archive_hover_end.name = "ArchiveHoverFinalFrame"
	archive_hover_end.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	archive_hover_end.texture = load(ART + "archive_hover_end.png")
	archive_hover_end.material = _study_art_material()
	archive_hover_end.position = ARCHIVE_ANIMATION_RECT.position
	archive_hover_end.size = ARCHIVE_ANIMATION_RECT.size
	archive_hover_end.mouse_filter = Control.MOUSE_FILTER_IGNORE
	archive_hover_end.hide()
	room_stage.add_child(archive_hover_end)
	archive_hover_end.set_deferred("size", ARCHIVE_ANIMATION_RECT.size)
	archive_video = VideoStreamPlayer.new()
	archive_video.name = "ArchiveHoverAnimation"
	archive_video.expand = true
	archive_video.stream = load(ART + "archive_hover.ogv")
	archive_video.position = ARCHIVE_ANIMATION_RECT.position
	archive_video.size = ARCHIVE_ANIMATION_RECT.size
	archive_video.volume_db = -80.0
	archive_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	archive_video.material = _study_art_material(true)
	archive_video.hide()
	room_stage.add_child(archive_video)
	archive_video.set_deferred("size", ARCHIVE_ANIMATION_RECT.size)
	archive_video.finished.connect(_finish_archive_hover)

func _set_archive_hover(active: bool) -> void:
	archive_pointer_over = active
	_refresh_archive_hover()

func _refresh_archive_hover() -> void:
	if not is_instance_valid(archive_video) or not is_instance_valid(archive_still): return
	var active := archive_pointer_over and screen_name == "title" and video_enabled and not reduced_motion and not transitioning and not loading_chapter and not is_instance_valid(modal)
	if is_instance_valid(recipe_book) and recipe_book.is_open(): active = false
	if active == archive_hover_active: return
	archive_hover_active = active
	archive_still.visible = not active
	archive_hover_end.hide()
	if active:
		archive_video.show()
		archive_video.play()
	else:
		archive_video.stop()
		archive_video.hide()

func _finish_archive_hover() -> void:
	if not archive_hover_active or not is_instance_valid(archive_hover_end): return
	archive_hover_end.show()
	archive_video.hide()

func _open_recipe_book() -> void:
	_set_recipe_hover(false)
	super._open_recipe_book()

func _reveal_chapters() -> void:
	if not scroll_open or loading_chapter or transitioning: return
	var clip := chapter_scroll.get_parent() as Control
	if clip.visible: return
	clip.size.y = SCROLL_HEIGHT
	clip.show()
	scroll_magic.set_parchment(true)
	if reduced_motion:
		_enable_chapters()
		return
	scroll_title.visible_characters = 0
	scroll_title.modulate.a = 0.0
	for button in chapter_buttons:
		button.modulate.a = 0.0
	scroll_magic.cast_spell(Vector2(109, 39), Vector2(109, 39), Color("ffe5a4"), 92.0, 0.28)
	scroll_tween = create_tween().set_parallel(true)
	scroll_tween.tween_property(scroll_title, "modulate:a", 1.0, 0.10)
	scroll_tween.tween_property(scroll_title, "visible_characters", SCROLL_TITLE.length(), 0.15)
	for i in chapter_buttons.size():
		scroll_tween.tween_property(chapter_buttons[i], "modulate:a", 1.0, 0.13).set_delay(0.04 + i * 0.025)
	scroll_tween.chain().tween_callback(_enable_chapters)


func _enable_chapters() -> void:
	if not scroll_open or loading_chapter or transitioning or chapter_buttons.is_empty(): return
	for button in chapter_buttons:
		button.disabled = false
	if not recipe_book.is_open() and not is_instance_valid(modal):
		chapter_buttons[0].grab_focus()

func _refresh_video() -> void:
	_refresh_archive_hover()
	var active := video_enabled and not reduced_motion
	if is_instance_valid(pot_video):
		pot_video.visible = active
		pot_still.visible = not active
		if active and not pot_video.is_playing(): pot_video.play()
		elif not active: pot_video.stop()
	if scroll_open and is_instance_valid(clock_video) and not active:
		clock_video.stop()
		_finish_clock_open()
	_refresh_recipe_hover()

func _branding() -> void:
	var eyebrow := _label("T H E   G O L D E N   R E C I P E", 15, Color("d9cfb5"))
	eyebrow.position = Vector2(100,73)
	room_stage.add_child(eyebrow)
	var title := _label("Is the Monster\nDone?", 57, Color("efe9d8"))
	title.name = "GameTitle"
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "Times New Roman"])
	title.add_theme_font_override("font", serif)
	title.position = Vector2(96,103)
	room_stage.add_child(title)
	var subtitle := _label("一部尚未写完的魔法食谱", 19, Color("c9bea4"))
	subtitle.position = Vector2(102,251)
	room_stage.add_child(subtitle)
	for node in [eyebrow,title,subtitle]: node.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _hotspot(id: String, caption: String, rect: Rect2, action: Callable) -> void:
	var button := Button.new()
	button.name = "Interact_" + id
	button.position = rect.position
	button.size = rect.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.focus_mode = Control.FOCUS_ALL
	var empty := StyleBoxEmpty.new()
	for state in ["normal","hover","pressed","disabled"]: button.add_theme_stylebox_override(state, empty)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(0,0,0,0)
	focus.border_color = Color(0.78,0.66,0.41,0.45)
	focus.set_border_width_all(1)
	focus.set_corner_radius_all(8)
	button.add_theme_stylebox_override("focus", focus)
	button.mouse_entered.connect(_highlight.bind(id,caption,rect))
	button.focus_entered.connect(_highlight.bind(id,caption,rect))
	button.mouse_exited.connect(_unhighlight.bind(id))
	button.focus_exited.connect(_unhighlight.bind(id))
	if id == "archive":
		button.mouse_entered.connect(_set_archive_hover.bind(true))
		button.mouse_exited.connect(_set_archive_hover.bind(false))
	if id == "recipes":
		button.mouse_entered.connect(_set_recipe_hover.bind(true))
		button.mouse_exited.connect(_set_recipe_hover.bind(false))
	button.pressed.connect(func() -> void:
		if transitioning or loading_chapter or scroll_committing or is_instance_valid(modal) or recipe_book.is_open(): return
		if scroll_open and id != "clock":
			_set_scroll(false)
		action.call()
	)
	room_stage.add_child(button)
	targets[id] = button

func _highlight(id: String, caption: String, rect: Rect2) -> void:
	if transitioning or is_instance_valid(modal) or not is_instance_valid(hover_label): return
	if is_instance_valid(recipe_book) and recipe_book.is_open(): return
	hovered = id
	hover_label.text = caption
	hover_label.reset_size()
	hover_label.position = Vector2(
		clampf(rect.get_center().x - hover_label.size.x * 0.5, 24.0, FRAME.x - hover_label.size.x - 24.0),
		rect.position.y - hover_label.size.y - 8.0
	)
	hover_label.show()
	if actors.has(id): actors[id].modulate = Color(1.12,1.10,1.04)

func _unhighlight(id: String) -> void:
	if actors.has(id): actors[id].modulate = Color.WHITE
	if hovered == id:
		hovered = ""
		if is_instance_valid(hover_label): hover_label.hide()

func _build_scroll() -> void:
	var clip := Control.new()
	clip.name = "ChapterScrollClip"
	clip.z_index = 2
	clip.position = Vector2(1335,550)
	clip.size = Vector2(218,0)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_stage.add_child(clip)

	chapter_scroll = PanelContainer.new()
	chapter_scroll.name = "ChapterScroll"
	chapter_scroll.size = Vector2(218,SCROLL_HEIGHT)
	chapter_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color.TRANSPARENT if is_instance_valid(clock_video) else Color("dcc49b")
	paper.content_margin_left = 13
	paper.content_margin_right = 13
	paper.content_margin_top = 9
	paper.content_margin_bottom = 15
	chapter_scroll.add_theme_stylebox_override("panel", paper)
	clip.add_child(chapter_scroll)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	chapter_scroll.add_child(col)
	scroll_title = _label(SCROLL_TITLE, 39, Color("40251b"))
	scroll_title.name = "AdventureScrollTitle"
	scroll_title.custom_minimum_size.y = 43
	scroll_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scroll_title.add_theme_font_override("font", HOVER_FONT)
	scroll_title.add_theme_color_override("font_shadow_color", Color("ffe6a7"))
	scroll_title.add_theme_constant_override("shadow_offset_y", 1)
	scroll_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(scroll_title)

	var roman := ["I", "II", "III"]
	var chapter_names := ["雪原边境", "火山洞窟", "终宴大厅"]
	var can_resume := Ch02State.has("ch03.after_battle_unlocked")
	for i in chapter_names.size():
		var id := String(RunState.CHAPTERS[i]["id"])
		var title := String(chapter_names[i])
		var button := _make_scroll_button("ChapterButton_" + id, "%s   %s" % [roman[i], title],
				"直接试玩 · " + title, CHAPTER_COLORS[i], 37.0 if can_resume else 48.0)
		button.set_meta("chapter_id", id)
		button.pressed.connect(_seal_chapter.bind(button, title, CHAPTER_COLORS[i], _open_debug_chapter.bind(id)))
		col.add_child(button)
		chapter_buttons.append(button)
	if can_resume:
		var title := "欠一味"
		var button := _make_scroll_button("ChapterButton_third_aftermath", "继续 · " + title,
				"回到末席停手以后", CHAPTER_COLORS[2], 37.0)
		button.pressed.connect(_seal_chapter.bind(button, title, CHAPTER_COLORS[2], _resume_final_banquet))
		col.add_child(button)
		chapter_buttons.append(button)

	scroll_magic = ScrollMagic.new()
	scroll_magic.name = "AdventureScrollMagic"
	scroll_magic.position = clip.position
	scroll_magic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll_magic.z_index = 3
	room_stage.add_child(scroll_magic)
	scroll_invocation = _label("", 32, Color("ffecd0"))
	scroll_invocation.name = "AdventureInvocation"
	scroll_invocation.position = Vector2(-12, -90)
	scroll_invocation.size = Vector2(242, 40)
	scroll_invocation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scroll_invocation.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scroll_invocation.add_theme_font_override("font", HOVER_FONT)
	var invocation_plate := StyleBoxFlat.new()
	invocation_plate.bg_color = Color(0.13, 0.07, 0.04, 0.90)
	invocation_plate.border_color = Color("c39a56")
	invocation_plate.set_border_width_all(1)
	invocation_plate.set_corner_radius_all(8)
	invocation_plate.shadow_color = Color(0.10, 0.06, 0.025, 0.70)
	invocation_plate.shadow_size = 6
	scroll_invocation.add_theme_stylebox_override("normal", invocation_plate)
	scroll_invocation.add_theme_color_override("font_outline_color", Color("2a170d"))
	scroll_invocation.add_theme_constant_override("outline_size", 6)
	scroll_invocation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll_magic.add_child(scroll_invocation)
	scroll_invocation.hide()
	clip.hide()


func _make_scroll_button(id: String, title: String, hint: String, tint: Color, height: float) -> Button:
	var button := Button.new()
	button.name = id
	button.text = title
	button.tooltip_text = hint
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(192, height)
	button.disabled = true
	button.add_theme_font_override("font", HOVER_FONT)
	button.add_theme_font_size_override("font_size", 27)
	button.add_theme_color_override("font_color", Color("f5e5c6"))
	button.add_theme_color_override("font_hover_color", Color("fff1cb"))
	button.add_theme_color_override("font_pressed_color", Color("fff6df"))
	button.add_theme_color_override("font_focus_color", Color("fff1cb"))
	button.add_theme_color_override("font_disabled_color", Color("f5e5c6"))
	var idle := StyleBoxFlat.new()
	idle.bg_color = Color(0.24, 0.125, 0.065, 0.89)
	idle.border_color = Color("b5874f").lerp(tint, 0.20)
	idle.set_border_width_all(1)
	idle.set_corner_radius_all(4)
	idle.content_margin_left = 28.0
	idle.content_margin_right = 9.0
	var lit := idle.duplicate() as StyleBoxFlat
	lit.bg_color = Color("40281e").lerp(tint.darkened(0.72), 0.5)
	lit.border_color = Color("ffdf9d").lerp(tint, 0.55)
	lit.shadow_color = Color(tint, 0.44)
	lit.shadow_size = 5
	var focus := lit.duplicate() as StyleBoxFlat
	focus.draw_center = false
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("normal", idle)
	button.add_theme_stylebox_override("disabled", idle)
	button.add_theme_stylebox_override("hover", lit)
	button.add_theme_stylebox_override("pressed", lit)
	button.add_theme_stylebox_override("focus", focus)
	var glyph := Control.new()
	glyph.position = Vector2(15.0, height * 0.5)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.draw.connect(_draw_chapter_glyph.bind(glyph, id, tint))
	button.add_child(glyph)
	return button


func _draw_chapter_glyph(glyph: Control, id: String, tint: Color) -> void:
	glyph.draw_circle(Vector2.ZERO, 9.0, Color(tint, 0.12), true, -1.0, true)
	if id == "ChapterButton_snow":
		for i in 6:
			var at := Vector2.from_angle(i * TAU / 6.0) * 5.5
			glyph.draw_line(Vector2.ZERO, at, tint, 1.2, true)
			glyph.draw_circle(at, 1.0, tint, true, -1.0, true)
	elif id == "ChapterButton_second":
		glyph.draw_colored_polygon(PackedVector2Array([
			Vector2(1, -7), Vector2(5, 1), Vector2(2, 5), Vector2(-3, 5), Vector2(-5, 1), Vector2(-2, -3), Vector2(-1, 0),
		]), tint)
	else:
		glyph.draw_arc(Vector2.ZERO, 5.5, 0.5, TAU - 0.5, 18, tint, 1.1, true)
		glyph.draw_colored_polygon(PackedVector2Array([
			Vector2(0, -4), Vector2(2, 0), Vector2(0, 4), Vector2(-2, 0),
		]), Color("fff0d2"))


func _seal_chapter(button: Button, title: String, tint: Color, open_chapter: Callable) -> void:
	if scroll_committing or not scroll_open or transitioning or loading_chapter or recipe_book.is_open(): return
	scroll_invocation.text = "启封 · " + title
	scroll_invocation.add_theme_color_override("font_color", tint.lerp(Color("ffedca"), 0.40))
	scroll_invocation.visible_characters = -1
	scroll_invocation.show()
	if reduced_motion:
		_set_scroll(false, false)
		open_chapter.call()
		return
	scroll_committing = true
	for entry in chapter_buttons:
		entry.release_focus()
		entry.disabled = true
		entry.add_theme_stylebox_override("disabled", entry.get_theme_stylebox("normal"))
		entry.add_theme_color_override("font_disabled_color", entry.get_theme_color("font_color"))
	button.add_theme_stylebox_override("disabled", button.get_theme_stylebox("pressed"))
	button.add_theme_color_override("font_disabled_color", button.get_theme_color("font_pressed_color"))
	var origin := scroll_magic.get_global_transform_with_canvas().affine_inverse() * (
			button.get_global_transform_with_canvas() * Vector2(button.size.x * 0.74, button.size.y * 0.5))
	scroll_magic.cast_spell(origin, SCROLL_CLOCK_CENTER, tint, 92.0, 0.20)
	scroll_invocation.visible_characters = 0
	scroll_tween = create_tween()
	scroll_tween.tween_property(scroll_invocation, "visible_characters", scroll_invocation.text.length(), 0.11)
	scroll_tween.tween_interval(0.06)
	scroll_tween.tween_callback(func() -> void:
		scroll_tween = null
		_set_scroll(false, false)
		open_chapter.call()
	)


func _toggle_chapters() -> void:
	_set_scroll(not scroll_open)


func _set_scroll(opened: bool, play_sound := true) -> void:
	if play_sound: UiSfx.play_page_turn(self)
	scroll_open = opened
	scroll_committing = false
	if is_instance_valid(scroll_tween): scroll_tween.kill()
	var clip := chapter_scroll.get_parent() as Control
	clip.hide()
	clip.size.y = 0
	scroll_magic.reset()
	scroll_invocation.hide()
	if is_instance_valid(hover_label): hover_label.hide()
	scroll_title.modulate.a = 1.0
	scroll_title.visible_characters = -1
	for button in chapter_buttons:
		button.modulate.a = 1.0
		button.disabled = true
		button.add_theme_stylebox_override("disabled", button.get_theme_stylebox("normal"))
		button.add_theme_color_override("font_disabled_color", button.get_theme_color("font_color"))
	clock_animating = false
	clock_open_elapsed = 0.0
	if is_instance_valid(clock_video):
		clock_video.stop()
		clock_video.hide()
		clock_open_still.hide()
	if not opened: return
	if not reduced_motion:
		scroll_magic.cast_spell(SCROLL_CLOCK_CENTER, SCROLL_CLOCK_CENTER, Color("ffd88a"), 132.0, 0.30)
	if is_instance_valid(clock_video):
		if video_enabled and not reduced_motion:
			clock_animating = true
			clock_video.show()
			clock_video.play()
		else:
			_finish_clock_open()
	else:
		_reveal_chapters()


func _start_from_pot() -> void:
	_dismiss_pot_guide()
	if RunState.has_profile(): _open_debug_chapter(RunState.chapter_id, RunState.chapter_id == "snow" and not RunState.snow_opening_seen)
	else: _transition_to("identity")

func _new_modal(title_text: String) -> VBoxContainer:
	_set_archive_hover(false)
	if is_instance_valid(modal): modal.queue_free()
	if is_instance_valid(hover_label): hover_label.hide()
	modal = Control.new()
	modal.name = "StudyModal"
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	room.add_child(modal)
	var shade := ColorRect.new()
	shade.color = Color(0.025,0.035,0.03,0.76)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = minf(500,size.x-50)
	panel.add_theme_stylebox_override("panel",Book.style(Color("20271f"),Color("8d7950"),28))
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",18)
	panel.add_child(col)
	col.add_child(_label(title_text,28,Color("eee1bd")))
	return col

func _close_modal() -> void:
	if is_instance_valid(modal):
		modal.queue_free()
		modal = null

func _modal_button(col: VBoxContainer, caption: String, action: Callable) -> Button:
	var b := Book.button(caption,false)
	b.add_theme_font_size_override("font_size",19)
	b.pressed.connect(action)
	col.add_child(b)
	return b

func _open_archive() -> void:
	var col := _new_modal("旅人档案")
	col.add_child(_label("署名：" + RunState.player_name if RunState.has_profile() else "这本手记，正等待你的署名。",20,Color("cbbf9f")))
	if RunState.has_profile():
		col.add_child(_label("当前章节：" + String(RunState.get_chapter(RunState.chapter_id).get("title", "")),18,Color("cbbf9f")))
		if RunState.chapter_id == "second" and not RunState.second_checkpoint.is_empty():
			col.add_child(_label("记录地点：" + String(RunState.second_checkpoint.get("name", "")),18,Color("cbbf9f")))
		_modal_button(col,"继续旅程",func() -> void: _close_modal(); _start_from_pot())
		_modal_button(col,"修改署名",func() -> void: _close_modal(); _transition_to("rename"))
		_modal_button(col,"开始新的旅程",_confirm_new)
	else:
		_modal_button(col,"写下名字",func() -> void: _close_modal(); _transition_to("identity"))
	_modal_button(col,"旅途成就  [F8]",AchievementBook.open)
	_modal_button(col,"合上档案",_close_modal).grab_focus()

func _confirm_new() -> void:
	var col := _new_modal("重新翻开第一页？")
	col.add_child(_paragraph("新旅程会重置现有远征记录。你可以先取消，继续当前章节。",18,Color("cbbf9f"),65))
	_modal_button(col,"取消，保留当前旅程",_close_modal).grab_focus()
	_modal_button(col,"开始新旅程",func() -> void: _close_modal(); _transition_to("identity"))

func _open_settings() -> void:
	var col := _new_modal("书屋设置")
	col.add_child(_label("主音量",18,Color("cbbf9f")))
	var volume := HSlider.new()
	volume.max_value = 1.0
	volume.step = 0.01
	volume.value = db_to_linear(AudioServer.get_bus_volume_db(0))
	volume.custom_minimum_size = Vector2(360,32)
	col.add_child(volume)
	volume.value_changed.connect(func(value: float) -> void:
		AudioServer.set_bus_volume_db(0,linear_to_db(maxf(value,0.001)))
		room_config.set_value("audio","volume",value)
		room_config.save("user://study_ui.cfg")
	)
	var fullscreen := CheckButton.new()
	fullscreen.text = "全屏显示"
	fullscreen.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen.toggled.connect(func(on: bool) -> void: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED))
	col.add_child(fullscreen)
	var motion := CheckButton.new()
	motion.text = "减少动态效果"
	motion.button_pressed = reduced_motion
	motion.toggled.connect(func(on: bool) -> void:
		reduced_motion = on
		room_config.set_value("display","reduced_motion",on)
		room_config.save("user://study_ui.cfg")
		_refresh_video()
	)
	col.add_child(motion)
	var video_toggle := CheckButton.new()
	video_toggle.text = "书屋物件动画"
	video_toggle.button_pressed = video_enabled
	video_toggle.toggled.connect(func(on: bool) -> void:
		video_enabled = on
		room_config.set_value("display","pot_animation",on)
		room_config.save("user://study_ui.cfg")
		_refresh_video()
	)
	col.add_child(video_toggle)
	_modal_button(col,"返回书屋",_close_modal).grab_focus()

func _confirm_exit() -> void:
	UiSfx.play_door_open(self)
	var col := _new_modal("离开书屋？")
	var message := "已保存的旅程记录会保留。" if RunState.PERSIST_PROGRESS else "退出后，本次试玩进度会清除。"
	col.add_child(_label(message,18,Color("cbbf9f")))
	_modal_button(col,"再待一会儿",_close_modal).grab_focus()
	_modal_button(col,"退出游戏",func() -> void: get_tree().quit())

func _build_reveal(column: VBoxContainer) -> void:
	column.add_child(_label("%s，第一页已为你留好。" % RunState.player_name,36,PAPER))
	column.add_child(_paragraph("一道料理，一次意外。去看看裂缝另一边的世界。",21,Book.MUTED,70))
	var enter := Book.button("翻开序章 · 开始旅程")
	enter.pressed.connect(_open_route)
	column.add_child(enter)
	var back := Book.button("返回书屋",false)
	back.pressed.connect(func() -> void: _transition_to("title"))
	column.add_child(back)

func _top_line() -> Control:
	var row := HBoxContainer.new()
	row.add_child(_label("THE GOLDEN RECIPE  /  旅人手记",15,COPPER))
	return row

func _input(event: InputEvent) -> void:
	if loading_chapter or transitioning or scroll_committing: return
	if event.is_action_pressed("ui_cancel") and screen_name == "title":
		if is_instance_valid(recipe_book) and recipe_book.is_open(): return
		if is_instance_valid(modal): _close_modal()
		elif scroll_open: _set_scroll(false)
		else: _confirm_exit()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and scroll_open and is_instance_valid(room_stage):
		var point := room_stage.get_global_transform_with_canvas().affine_inverse() * (event as InputEventMouseButton).position
		if not Rect2(1245,115,400,730).has_point(point): _set_scroll(false)
	super._input(event)

func _process(delta: float) -> void:
	super._process(delta)
	if screen_name != "title" or not is_instance_valid(room_stage): return
	_update_pot_guide(delta)
	if loading_chapter or transitioning: return
	if clock_animating:
		clock_open_elapsed += delta
		if clock_open_elapsed >= CLOCK_UNROLL_TIMEOUT: _finish_clock_open()
	room_time += delta
	_refresh_archive_hover()
	_refresh_recipe_hover()
	if not reduced_motion and is_instance_valid(clock_actor):
		clock_actor.modulate = Color(1.03,1.02,1.0) if hovered == "clock" else Color(1,1,1,0.97+0.03*sin(room_time*0.7))

extends CanvasLayer
## 初代魔法师的料理手稿：紫色魔法师帐篷旧木桌上的复古魔法食谱界面。
##
## 用法：new → add_child(host) → open(first_time)；关闭发 closed，首次解锁发 unlocked。
## 首次调查：封面翻开（翻阅动画）→ 第一页（正文 + 魔法烤肉串）→ 玩家翻到第二页（魔法咖喱饭 + 批注）
##           → 播放解锁特效 → 发 unlocked（帐篷写旗标 / 写存档 / 排 HUD 通知）。
## 再次调查：直接摊开在手稿页上，只展示已解锁内容，不再放解锁特效、不再发 unlocked。
## 操作：← →（或 A D / 空格）翻页，底部按钮翻页，Esc / R / Tab / F / Enter 或「合上手稿」关闭。
## 表现：泛黄羊皮纸 + 手写体料理名 + 食材图标插画 + 紫色手写批注 + 适量紫色魔法粒子；
##      书页框沿用游戏现有的 RecipeBookSurface，和旅行手记/料理合成界面是同一套视觉。

signal unlocked
signal closed

const Book := preload("res://scripts/book_ui.gd")
const Surface := preload("res://scripts/recipe_book_surface.gd")
const Sfx := preload("res://scripts/ui_sfx.gd")
const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")

const DESIGN := Vector2(1160, 630)
const PAGE_COUNT := 2
const HAND_FONT_PATH := "res://assets/ui/fonts/LXGWWenKaiScreen.ttf"
const ICON_DIR := "res://assets/ui/inventory_icons/"

const INK := Color("3a2c20")
const SOFT_INK := Color("5c4730")
const MUTED := Color("8a7350")
const HAND_PURPLE := Color("5a3491")
const DEEP_PURPLE := Color("4a2a78")
const GOLD := Color("c9a568")
const PARCHMENT := Color("f4e6c4")
const PARCHMENT_BORDER := Color("b9955a")

## 手稿正文（固定文案，来自任务书，不改字）
const BODY_LINES := [
	"料理不只是为了填饱肚子。",
	"火焰可以让食材获得力量，魔力也可以让普通的料理拥有不同的形态。",
	"这些是我曾经研究过的几道料理。",
	"如果有一天还有人愿意继续尝试，希望它们能派上用场。",
]

const DISHES := [
	{
		"recipe": "kebab", "dish": "dish_kebab", "name": "魔法烤肉串", "ordinal": "失传料理 · 壹",
		"effect": "360° 范围攻击",
		"formula": ["mutton", "curry"], "formula_text": "岩羊肉 + 咖喱粉",
		"desc": "以自己为圆心燃起 4 米火圈，\n灼烧范围内的敌人 2 秒。",
		"note": "批注：被围住的时候最好用——\n火圈不用瞄准，放完就闪开。",
		"name_color": Color("8a3320"),
	},
	{
		"recipe": "curry_rice", "dish": "dish_curry_rice", "name": "魔法咖喱饭", "ordinal": "失传料理 · 贰",
		"effect": "指定地面区域",
		"formula": ["rice", "curry"], "formula_text": "大米 + 咖喱粉",
		"desc": "瞄准地面后左键释放，先亮起 3.5 米范围圈；\n范围内的敌人受伤，并被黏住脚步 2 秒。",
		"note": "批注：落点会先亮起范围圈，\n看准了再按左键。",
		"name_color": Color("9a5a14"),
	},
]

const INGREDIENT_SKETCHES := [
	["mutton", "岩羊肉", "耐炖的火山肉"],
	["curry", "咖喱粉", "一罐能用很久"],
	["rice", "大米", "宴席的主食"],
]

const WISE_NOTES := [
	"「火焰让羊肉与咖喱粉缠在一起，\n　烤出的油脂会自己烧成一圈火。」",
	"「咖喱要收得浓，落点要选得准；\n　先在地面画好圈，再让魔力落下去。」",
	"「别怕失败，糊锅也是味道的一种。\n　只是别让火候过了头。」",
]

var _opened := false
var _first_time := false
var _unlock_emitted := false
var _sequence := false
var _turning := false
var _pending_unlock := false
var _page_index := 0
var _paused_before := false
var _mouse_before := Input.MOUSE_MODE_CAPTURED
var _hand_font: Font
var _seq_tween: Tween

var _stage: Control
var _surface: Control
var _page_root: Control
var _cover_root: Control
var _prev_btn: Button
var _next_btn: Button
var _close_btn: Button
var _page_label: Label
var _ambient_motes: CPUParticles2D
var _burst_motes: CPUParticles2D
var _seal_card: Control


func _ready() -> void:
	layer = 86
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hand_font = load(HAND_FONT_PATH) as Font
	var root := Control.new()
	root.name = "ManuscriptRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.theme = Theme.new()
	root.theme.default_font = preload("res://assets/ui/arcane_ui_font.tres")
	var dim := ColorRect.new()
	dim.name = "ManuscriptDim"
	dim.color = Color(0.03, 0.035, 0.06, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	_stage = Control.new()
	_stage.name = "OpenManuscript"
	_stage.size = DESIGN
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(_stage)
	_surface = Surface.new()
	_surface.size = DESIGN
	_stage.add_child(_surface)
	_page_root = Control.new()
	_page_root.name = "ManuscriptPages"
	_page_root.size = DESIGN
	_page_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_page_root)
	_build_cover()
	_build_particles()
	_build_nav()
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	if _stage == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var factor := clampf(minf((viewport_size.x - 24.0) / DESIGN.x, (viewport_size.y - 24.0) / DESIGN.y), 0.2, 1.4)
	_stage.scale = Vector2.ONE * factor
	_stage.position = (viewport_size - DESIGN * factor) * 0.5


# ------------------------------------------------------------------ 对外接口
func open(first_time: bool) -> void:
	if _opened:
		return
	_opened = true
	_first_time = first_time
	_unlock_emitted = not first_time
	_paused_before = get_tree().paused
	_mouse_before = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ambient_motes.emitting = true
	_burst_motes.emitting = false
	_play_open(first_time)


func is_open() -> bool:
	return _opened


func current_page() -> int:
	return _page_index


func is_sequence_playing() -> bool:
	return _sequence


func is_turning() -> bool:
	return _turning


func cover_visible() -> bool:
	return _cover_root != null and _cover_root.visible


func seal_visible() -> bool:
	return is_instance_valid(_seal_card) and _seal_card.visible


## 程序化翻页（底部按钮 / 方向键 / 自检用）。翻页途中再调用会被忽略。
func turn_to(index: int) -> void:
	if not _opened or _sequence or _turning:
		return
	_turn_to(index)


func close() -> void:
	if not _opened:
		return
	# 玩家在自动演出途中就把手稿合上：解锁事实照发，不能因为提前关掉界面而没解锁
	if _first_time and not _unlock_emitted:
		_unlock_emitted = true
		unlocked.emit()
	_opened = false
	_sequence = false
	_turning = false
	if _seq_tween != null and _seq_tween.is_valid():
		_seq_tween.kill()
	if _ambient_motes != null:
		_ambient_motes.emitting = false
	get_tree().paused = _paused_before
	Input.mouse_mode = _mouse_before
	Sfx.play_page_turn(self)
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not _opened:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if key in [KEY_ESCAPE, KEY_R, KEY_TAB, KEY_F, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		close()
	elif key in [KEY_LEFT, KEY_A]:
		get_viewport().set_input_as_handled()
		if not _sequence and not _turning:
			_turn_to(_page_index - 1)
	elif key in [KEY_RIGHT, KEY_D, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		if not _sequence and not _turning:
			_turn_to(_page_index + 1)


# ------------------------------------------------------------------ 开场与翻页
func _play_open(first_time: bool) -> void:
	if not first_time:
		_cover_root.visible = false
		_page_root.visible = true
		_page_root.modulate.a = 1.0
		_page_index = 0
		_show_page(0)
		_update_nav()
		return
	_sequence = true
	_page_root.visible = false
	_cover_root.visible = true
	_cover_root.scale = Vector2.ONE
	_cover_root.modulate.a = 1.0
	_seq_tween = create_tween()
	_seq_tween.tween_interval(0.55)
	_seq_tween.tween_callback(_on_cover_flip_start)
	_seq_tween.tween_property(_surface, "turn_amount", 0.5, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_seq_tween.parallel().tween_property(_cover_root, "scale:x", 0.03, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_seq_tween.parallel().tween_property(_cover_root, "modulate:a", 0.0, 0.52)
	_seq_tween.tween_callback(_on_cover_flip_done)
	_seq_tween.tween_property(_page_root, "modulate:a", 1.0, 0.2)
	_seq_tween.parallel().tween_property(_surface, "turn_amount", 1.0, 0.24)
	_seq_tween.tween_callback(func() -> void:
		_sequence = false
		_surface.set("turn_amount", 0.0)
		_update_nav())


func _on_cover_flip_start() -> void:
	Sfx.play_page_turn(self)
	AUDIO.play_2d(self, "paper_take", -9.0)


func _on_cover_flip_done() -> void:
	_cover_root.visible = false
	_page_root.visible = true
	_page_root.modulate.a = 0.0
	_page_index = 0
	_show_page(0)
	_surface.set("turn_amount", 0.5)
	_update_nav()


func _turn_to(index: int) -> void:
	if _turning or index == _page_index or index < 0 or index >= PAGE_COUNT:
		return
	_turning = true
	_pending_unlock = _first_time and not _unlock_emitted and index == 1
	Sfx.play_page_turn(self)
	AUDIO.play_2d(self, "paper_take", -10.0)
	_update_nav()
	var page := _page_root
	var turn := create_tween()
	_surface.set("turn_amount", 0.0)
	turn.set_parallel(true)
	turn.tween_property(page, "modulate:a", 0.0, 0.12)
	turn.tween_property(_surface, "turn_amount", 0.5, 0.16)
	turn.chain().tween_callback(func() -> void:
		_page_index = index
		_show_page(index)
		_update_nav())
	turn.chain().set_parallel(true)
	turn.tween_property(page, "modulate:a", 1.0, 0.16)
	turn.tween_property(_surface, "turn_amount", 1.0, 0.16)
	turn.chain().tween_callback(func() -> void:
		_surface.set("turn_amount", 0.0)
		_turning = false
		_update_nav()
		if _pending_unlock:
			_pending_unlock = false
			_play_unlock_fx())


func _play_unlock_fx() -> void:
	if _unlock_emitted:
		return
	_unlock_emitted = true
	_burst_motes.restart()
	_burst_motes.emitting = true
	Sfx.play_level_up(self)
	AUDIO.play_2d(self, "lid_knock", -9.0)
	if is_instance_valid(_page_root):
		_page_root.modulate = Color(1.22, 1.1, 1.38, 1.0)
		var glow := create_tween()
		glow.tween_property(_page_root, "modulate", Color.WHITE, 0.55)
	if is_instance_valid(_seal_card):
		_seal_card.visible = true
		_seal_card.modulate.a = 0.0
		_seal_card.pivot_offset = _seal_card.size * 0.5
		_seal_card.scale = Vector2(1.7, 1.7)
		var stamp := create_tween()
		stamp.set_parallel(true)
		stamp.tween_property(_seal_card, "modulate:a", 1.0, 0.28)
		stamp.tween_property(_seal_card, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	unlocked.emit()


# ------------------------------------------------------------------ 静态装饰：封面 / 粒子 / 底部按钮
func _build_cover() -> void:
	_cover_root = Control.new()
	_cover_root.name = "ManuscriptCover"
	_cover_root.size = DESIGN
	_cover_root.pivot_offset = Vector2(595, 0)
	_cover_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_cover_root)
	_panel(_cover_root, Rect2(96, 38, 1010, 548), Color("33204c"), Color("c9a568"), 16)
	_panel(_cover_root, Rect2(122, 62, 958, 500), Color("3d2859"), Color("a4865a"), 10, false)
	# 封面上的旧书角与紫金压纹
	_panel(_cover_root, Rect2(146, 86, 910, 452), Color(0, 0, 0, 0), Color(0.79, 0.65, 0.41, 0.45), 6, false)
	_label(_cover_root, "初代魔法师", Rect2(140, 146, 900, 42), 28, Color("e8cf9a"), true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(_cover_root, "的料理手稿", Rect2(140, 188, 900, 76), 54, Color("f7e7c0"), true, HORIZONTAL_ALIGNMENT_CENTER)
	# 紫色魔法封蜡徽记（不用特殊符号字形，避免字体缺字）
	var seal := _panel(_cover_root, Rect2(553, 292, 86, 86), Color("5b3494"), Color("d0b2ff"), 43, false)
	var halo := _panel(_cover_root, Rect2(543, 282, 106, 106), Color(0, 0, 0, 0), Color(0.78, 0.62, 1.0, 0.45), 53, false)
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label(_cover_root, "魔", Rect2(553, 308, 86, 54), 38, Color("f1e4ff"), true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(_cover_root, "失传料理 · 残卷", Rect2(140, 404, 900, 36), 24, Color("d9c6f5"), true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(_cover_root, "轻轻翻开……", Rect2(140, 494, 900, 28), 18, Color("b9a9d6"), true, HORIZONTAL_ALIGNMENT_CENTER)


func _make_mote_texture() -> Texture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 32
	tex.height = 32
	return tex


func _build_particles() -> void:
	var tex := _make_mote_texture()
	_ambient_motes = CPUParticles2D.new()
	_ambient_motes.name = "ManuscriptMotes"
	_ambient_motes.texture = tex
	_ambient_motes.amount = 26
	_ambient_motes.lifetime = 5.5
	_ambient_motes.preprocess = 4.0
	_ambient_motes.position = Vector2(595, 300)
	_ambient_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_ambient_motes.emission_rect_extents = Vector2(440, 215)
	_ambient_motes.direction = Vector2(0, -1)
	_ambient_motes.spread = 35.0
	_ambient_motes.gravity = Vector2(0, -10)
	_ambient_motes.initial_velocity_min = 6.0
	_ambient_motes.initial_velocity_max = 20.0
	_ambient_motes.scale_amount_min = 0.35
	_ambient_motes.scale_amount_max = 0.9
	_ambient_motes.color = Color(0.72, 0.5, 1.0, 0.55)
	_ambient_motes.emitting = false
	_stage.add_child(_ambient_motes)
	_burst_motes = CPUParticles2D.new()
	_burst_motes.name = "ManuscriptUnlockBurst"
	_burst_motes.texture = tex
	_burst_motes.amount = 56
	_burst_motes.lifetime = 1.3
	_burst_motes.one_shot = true
	_burst_motes.explosiveness = 0.82
	_burst_motes.position = Vector2(595, 300)
	_burst_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_burst_motes.emission_sphere_radius = 170.0
	_burst_motes.direction = Vector2(0, -1)
	_burst_motes.spread = 180.0
	_burst_motes.gravity = Vector2(0, 26)
	_burst_motes.initial_velocity_min = 40.0
	_burst_motes.initial_velocity_max = 175.0
	_burst_motes.scale_amount_min = 0.3
	_burst_motes.scale_amount_max = 1.0
	_burst_motes.color = Color(0.79, 0.58, 1.0, 0.95)
	_burst_motes.emitting = false
	_stage.add_child(_burst_motes)


func _build_nav() -> void:
	_prev_btn = _button(_stage, "‹ 上一页", Rect2(300, 566, 112, 36), _on_prev_pressed)
	_prev_btn.name = "ManuscriptPrevButton"
	_prev_btn.add_theme_font_size_override("font_size", 17)
	_page_label = _label(_stage, "— / —", Rect2(420, 570, 76, 28), 17, Color("e6d6b0"), false, HORIZONTAL_ALIGNMENT_CENTER)
	_page_label.name = "ManuscriptPageLabel"
	_next_btn = _button(_stage, "下一页 ›", Rect2(504, 566, 112, 36), _on_next_pressed)
	_next_btn.name = "ManuscriptNextButton"
	_next_btn.add_theme_font_size_override("font_size", 17)
	_close_btn = _button(_stage, "合上手稿  Esc", Rect2(920, 562, 160, 40), close, true)
	_close_btn.name = "ManuscriptCloseButton"
	_hint_reset()


func _hint_reset() -> void:
	var hint := _label(_stage, "← → 翻阅手稿 · 空格翻页 · Esc / R 合上", Rect2(300, 604, 500, 22), 15, Color("d7c8a3"), false, HORIZONTAL_ALIGNMENT_CENTER)
	hint.name = "ManuscriptHint"


func _on_prev_pressed() -> void:
	if not _sequence and not _turning:
		_turn_to(_page_index - 1)


func _on_next_pressed() -> void:
	if not _sequence and not _turning:
		_turn_to(_page_index + 1)


func _update_nav() -> void:
	if _prev_btn == null:
		return
	var busy := _sequence or _turning
	if not _page_root.visible:
		_page_label.text = "— / —"
	else:
		_page_label.text = "%d / %d" % [_page_index + 1, PAGE_COUNT]
	_prev_btn.disabled = busy or not _page_root.visible or _page_index <= 0
	_next_btn.disabled = busy or not _page_root.visible or _page_index >= PAGE_COUNT - 1


# ------------------------------------------------------------------ 两页手稿
func _show_page(index: int) -> void:
	for child in _page_root.get_children():
		_page_root.remove_child(child)
		child.queue_free()
	_seal_card = null
	match index:
		0:
			_build_spread_one()
		1:
			_build_spread_two()
	_update_nav()


## 第一页：左页手稿正文与食材插画，右页魔法烤肉串
func _build_spread_one() -> void:
	var left := 124.0
	_label(_page_root, "初代魔法师 · 手稿残卷", Rect2(left + 24, 62, 420, 24), 16, MUTED, false)
	_label(_page_root, "初代魔法师的料理手稿", Rect2(left + 22, 88, 440, 46), 31, INK, true)
	_rule(Rect2(left + 24, 140, 412, 2))
	var body := _label(_page_root, "\n".join(BODY_LINES), Rect2(left + 26, 158, 412, 200), 21, INK, true, HORIZONTAL_ALIGNMENT_LEFT, true)
	body.add_theme_constant_override("line_spacing", 9)
	body.name = "ManuscriptBodyText"
	# 紫色手写批注（正文下方，微微斜着压一行）
	var note := _label(_page_root, "—— 火候到了，油脂自己会唱歌。", Rect2(left + 40, 356, 400, 30), 20, HAND_PURPLE, true)
	note.rotation = -0.02
	note.name = "ManuscriptHandNote"
	_label(_page_root, "手稿里提到的食材", Rect2(left + 24, 400, 320, 22), 15, MUTED, false)
	for i in INGREDIENT_SKETCHES.size():
		var entry: Array = INGREDIENT_SKETCHES[i]
		var chip := _panel(_page_root, Rect2(left + 24 + float(i) * 140.0, 426, 128, 96), Color("f5e8c8"), Color("c2a977"), 8, false)
		_icon(chip, String(entry[0]), Rect2(40, 6, 48, 48))
		_label(chip, String(entry[1]), Rect2(4, 54, 120, 22), 16, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
		_label(chip, String(entry[2]), Rect2(4, 74, 120, 18), 12, MUTED, false, HORIZONTAL_ALIGNMENT_CENTER)
	_build_dish_card(DISHES[0], Rect2(626, 82, 454, 452), 0)


## 第二页：左页魔法咖喱饭，右页魔法师批注与收录印章
func _build_spread_two() -> void:
	_build_dish_card(DISHES[1], Rect2(140, 82, 446, 452), 1)
	var right := 614.0
	_label(_page_root, "魔法师的批注", Rect2(right + 26, 70, 420, 40), 29, INK, true)
	_rule(Rect2(right + 28, 114, 420, 2))
	for i in WISE_NOTES.size():
		var note := _label(_page_root, String(WISE_NOTES[i]), Rect2(right + 34, 130 + float(i) * 72.0, 430, 64), 19, HAND_PURPLE, true, HORIZONTAL_ALIGNMENT_LEFT, true)
		note.add_theme_constant_override("line_spacing", 4)
	# 收录印章：首次调查时由解锁特效盖上去；再次调查直接就是盖好的状态
	_seal_card = _panel(_page_root, Rect2(768, 368, 248, 112), Color(0.53, 0.33, 0.82, 0.14), Color("6a3fb5"), 12, false)
	_seal_card.name = "ManuscriptSeal"
	_seal_card.rotation = -0.05
	_seal_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label(_seal_card, "已收录 · 食谱图鉴", Rect2(0, 14, 248, 36), 26, DEEP_PURPLE, true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(_seal_card, "两道失传料理已加入食谱图鉴", Rect2(6, 56, 236, 24), 15, HAND_PURPLE, true, HORIZONTAL_ALIGNMENT_CENTER)
	_label(_seal_card, "失传料理 · 重现火山", Rect2(0, 80, 248, 22), 15, HAND_PURPLE, true, HORIZONTAL_ALIGNMENT_CENTER)
	_seal_card.visible = _unlock_emitted
	_label(_page_root, "手稿到此为止。合上它，去小厨房把火点起来吧。", Rect2(right + 20, 494, 460, 26), 16, MUTED, true, HORIZONTAL_ALIGNMENT_CENTER)


func _build_dish_card(data: Dictionary, rect: Rect2, _slot: int) -> void:
	var card := _panel(_page_root, rect, Color(0.965, 0.92, 0.81, 0.94), PARCHMENT_BORDER, 10)
	card.name = "ManuscriptDish_" + String(data["recipe"])
	var ox := rect.position.x
	var oy := rect.position.y
	# 左上：食谱编号 + 料理图标
	_label(card, String(data["ordinal"]), Rect2(24, 16, 240, 24), 16, HAND_PURPLE, true)
	_icon(card, String(data["dish"]), Rect2(22, 44, 122, 122))
	# 手写料理名称
	var title := _label(card, String(data["name"]), Rect2(158, 48, 272, 54), 38, data["name_color"], true)
	title.name = "DishName_" + String(data["recipe"])
	# 战斗效果标签
	var chip := _panel(card, Rect2(160, 108, 220, 34), Color(0.45, 0.27, 0.72, 0.12), Color(0.45, 0.27, 0.72, 0.55), 17, false)
	_label(chip, String(data["effect"]), Rect2(0, 4, 220, 26), 19, DEEP_PURPLE, true, HORIZONTAL_ALIGNMENT_CENTER)
	# 食材插画 → 料理
	var formula: Array = data["formula"]
	var row_y := 190.0
	_icon(card, String(formula[0]), Rect2(26, row_y, 54, 54))
	_label(card, "+", Rect2(84, row_y + 8, 26, 34), 26, SOFT_INK, false, HORIZONTAL_ALIGNMENT_CENTER)
	_icon(card, String(formula[1]), Rect2(112, row_y, 54, 54))
	_label(card, "=", Rect2(170, row_y + 8, 26, 34), 26, SOFT_INK, false, HORIZONTAL_ALIGNMENT_CENTER)
	_icon(card, String(data["dish"]), Rect2(198, row_y, 54, 54))
	_label(card, String(data["formula_text"]), Rect2(264, row_y + 4, 180, 28), 19, INK, true)
	_label(card, "→ " + String(data["name"]), Rect2(264, row_y + 30, 180, 24), 15, MUTED, true)
	_rule(Rect2(ox + 26, oy + 262, rect.size.x - 52, 2))
	# 效果说明与手写批注
	var desc := _label(card, String(data["desc"]), Rect2(26, 276, rect.size.x - 52, 70), 20, INK, true, HORIZONTAL_ALIGNMENT_LEFT, true)
	desc.add_theme_constant_override("line_spacing", 5)
	var note := _label(card, String(data["note"]), Rect2(34, 356, rect.size.x - 60, 70), 19, HAND_PURPLE, true, HORIZONTAL_ALIGNMENT_LEFT, true)
	note.add_theme_constant_override("line_spacing", 4)
	note.name = "DishNote_" + String(data["recipe"])
	# 卡片底部小字：食材取自现有食材库
	_label(card, "食材：%s" % String(data["formula_text"]), Rect2(26, rect.size.y - 30, rect.size.x - 52, 22), 14, MUTED, false)


# ------------------------------------------------------------------ 小部件
func _rule(rect: Rect2) -> ColorRect:
	var line := ColorRect.new()
	line.color = Color(0.52, 0.4, 0.22, 0.42)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page_root.add_child(line)
	line.position = rect.position
	line.size = rect.size
	return line


func _label(parent: Control, text: String, rect: Rect2, font_size: int, color: Color,
		hand := false, align := HORIZONTAL_ALIGNMENT_LEFT, wrap := false) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	if hand and _hand_font != null:
		node.add_theme_font_override("font", _hand_font)
	node.horizontal_alignment = align
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size
	return node


func _panel(parent: Control, rect: Rect2, fill: Color, border: Color, radius := 10, shadow := true) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	if shadow:
		box.shadow_color = Color(0, 0, 0, 0.22)
		box.shadow_size = 8
		box.shadow_offset = Vector2(0, 3)
	panel.add_theme_stylebox_override("panel", box)
	parent.add_child(panel)
	panel.position = rect.position
	panel.size = rect.size
	return panel


func _btn_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := Book.style(fill, border, 4)
	style.shadow_size = 0
	style.set_corner_radius_all(8)
	return style


func _button(parent: Control, text: String, rect: Rect2, action: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 18)
	var fill := Color("6a3fb5") if primary else Color("ead6ac")
	var ink := Color("fff0cf") if primary else INK
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_color_override("font_disabled_color", Color("9a8a72"))
	button.add_theme_stylebox_override("normal", _btn_style(fill, Color("8d744b")))
	button.add_theme_stylebox_override("hover", _btn_style(fill.lightened(0.12), Color("8d744b")))
	button.add_theme_stylebox_override("pressed", _btn_style(fill.darkened(0.12), Color("8d744b")))
	button.add_theme_stylebox_override("disabled", _btn_style(Color("d8c8a6"), Color("bcae92")))
	button.pressed.connect(action)
	parent.add_child(button)
	button.position = rect.position
	button.size = rect.size
	return button


func _icon(parent: Control, id: String, rect: Rect2, fallback := "ingredient") -> TextureRect:
	var art := TextureRect.new()
	var path := ICON_DIR + id + ".png"
	if not ResourceLoader.exists(path):
		path = ICON_DIR + fallback + ".png"
	if ResourceLoader.exists(path):
		art.texture = load(path) as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	art.position = rect.position
	art.size = rect.size
	return art

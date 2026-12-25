extends Control

signal close_requested

const Catalog := preload("res://scripts/achievement_catalog.gd")
const Art := preload("res://scripts/achievement_art.gd")
const CursorEffect := preload("res://scripts/menu_fireworks_cursor.gd")
const SERIF := preload("res://assets/ui/fonts/SourceHanSerifCN-Regular.otf")
const COLLAGE := preload("res://assets/ui/achievements/collage.jpg")
const PAPER := preload("res://assets/ui/achievements/paper.png")
const UNLOCK_BADGE := preload("res://assets/ui/achievements/frog_badge.png")
const BADGE_GLOW := preload("res://assets/ui/achievements/badge_glow.gdshader")
const FRAME := Vector2(900, 600)
const PAGE_SIZE := Vector2(226, 346)
const CREAM := Color("f1e2c5")
const INK := Color("3e2a21")
const BRASS := Color("bd9965")
const TITLES := ["冰堡旧钥", "工坊货单", "终宴来信"]
const REST := [Vector2(102, 216), Vector2(570, 215), Vector2(337, 362)]
const OPEN := [Vector2(111, 69), Vector2(563, 68), Vector2(337, 176)]
const TABS := [Rect2(116, 222, 197, 24), Rect2(587, 221, 198, 24), Rect2(354, 370, 193, 26)]
const FOLDS := [
	[Vector2(94, 211), Vector2(195, 262), Vector2(235, 262), Vector2(334, 212)],
	[Vector2(563, 212), Vector2(662, 260), Vector2(709, 260), Vector2(805, 212)],
	[Vector2(311, 355), Vector2(411, 405), Vector2(489, 405), Vector2(586, 355)],
]

var _sheet: ColorRect
var _cursor: CursorEffect
var _frame: Control
var _close: Button
var _count: Label
var _masks: Array[Polygon2D] = []
var _pages: Array[Control] = []
var _rows: Dictionary = {}
var _animations: Array[Tween] = [null, null, null]
var _active := -1
var _pinned := -1
var _reduced_motion := false
var _pointer := Vector2(-1, -1)
var _using_mouse := true


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_sheet = ColorRect.new()
	_sheet.color = Color("100c0b")
	add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_frame = Control.new()
	_frame.size = FRAME
	_frame.mouse_filter = MOUSE_FILTER_IGNORE
	_sheet.add_child(_frame)
	_texture(_frame, COLLAGE, FRAME)
	for index in TITLES.size():
		_build_page(index)

	var title := _label("旅途成就", 31, CREAM)
	title.position = Vector2(0, 13)
	title.size.x = FRAME.x
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frame.add_child(title)
	_count = _label("", 14, BRASS)
	_count.position = Vector2(330, 52)
	_count.size.x = 240
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frame.add_child(_count)
	_close = _button("合上档案  [Esc]", close_requested.emit)
	_close.position = Vector2(734, 20)
	_close.size = Vector2(138, 36)
	_close.z_index = 20
	_frame.add_child(_close)
	# Keep the shared cursor above the entire collage and all interactive pages.
	_cursor = CursorEffect.new()
	_cursor.name = "AchievementFireworksCursor"
	_cursor.overlay_mode = true
	_cursor.z_index = 100
	_sheet.add_child(_cursor)
	resized.connect(_layout)
	get_window().mouse_exited.connect(_clear_pointer)
	_layout()
	_sheet.hide()
	set_process(false)


func _layout() -> void:
	var ratio := minf(size.x / FRAME.x, size.y / FRAME.y)
	_frame.scale = Vector2.ONE * ratio
	_frame.position = (size - FRAME * ratio) * 0.5


func book_visible() -> bool:
	return _sheet.visible


func open_book(unlocked: Dictionary) -> void:
	_reduced_motion = _reduced_motion_enabled()
	_cursor.overlay_reduced_motion = _reduced_motion
	_sheet.show()
	_cursor.refresh_activation()
	refresh(unlocked)
	_pointer = get_viewport().get_mouse_position()
	_close.grab_focus()
	set_process(true)


func close_book() -> void:
	_cursor.set_overlay_blocked(true)
	_sheet.hide()
	_cursor.set_overlay_blocked(false)
	set_process(false)
	_active = -1
	_pinned = -1
	for index in _pages.size():
		if _animations[index] != null:
			_animations[index].kill()
			_animations[index] = null
		_apply_pull(0.0, index)
		_masks[index].z_index = 1


func _input(event: InputEvent) -> void:
	if not book_visible():
		return
	if event is InputEventMouse:
		_pointer = event.position
		_using_mouse = true
		if event is InputEventMouseMotion:
			_pinned = -1
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_using_mouse = false


func _clear_pointer() -> void:
	_pointer = Vector2(-1, -1)


func _process(_delta: float) -> void:
	var pointer := _frame.get_global_transform_with_canvas().affine_inverse() * _pointer
	var over_tab := -1
	for index in TABS.size():
		if _over_edge(index, pointer):
			over_tab = index
			break
	# The moving page and its original paper edge share one hover target.
	var over_page := _active >= 0 and Rect2(Vector2.ZERO, PAGE_SIZE).has_point(
		_pages[_active].get_global_transform_with_canvas().affine_inverse() * _pointer)
	if over_tab >= 0 and over_tab != _active and not over_page:
		_pinned = -1
		_set_active(over_tab)
	elif _pinned >= 0:
		_set_active(_pinned)
	elif not over_page:
		_set_active(over_tab)


func _over_edge(index: int, pointer: Vector2) -> bool:
	var origin: Vector2 = REST[index]
	var fold: Array = FOLDS[index]
	if pointer.x < origin.x or pointer.x >= origin.x + PAGE_SIZE.x or pointer.y < origin.y:
		return false
	for segment in range(1, fold.size()):
		var left: Vector2 = fold[segment - 1]
		var right: Vector2 = fold[segment]
		if pointer.x <= right.x:
			return pointer.y <= lerpf(left.y, right.y, inverse_lerp(left.x, right.x, pointer.x))
	return false


func _toggle_page(index: int) -> void:
	if _using_mouse:
		return
	_pinned = -1 if _pinned == index else index
	_set_active(_pinned)


func _set_active(index: int) -> void:
	if index == _active:
		return
	var previous := _active
	_active = index
	if previous >= 0:
		_masks[previous].z_index = 2
		_animate_page(previous, 0.0)
	if index >= 0:
		_masks[index].z_index = 3
		_animate_page(index, 1.0)


func _animate_page(index: int, target: float) -> void:
	if _animations[index] != null:
		_animations[index].kill()
	if _reduced_motion:
		_apply_pull(target, index)
		_masks[index].z_index = 1 if target == 0.0 else 3
		return
	var page := _pages[index]
	var start := inverse_lerp(float(REST[index].y), float(OPEN[index].y), page.position.y)
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_animations[index] = tween
	tween.tween_method(_apply_pull.bind(index), start, target, 0.32 if target > 0.0 else 0.26)
	if target == 0.0:
		tween.finished.connect(func() -> void: _masks[index].z_index = 1)


func _apply_pull(progress: float, index: int) -> void:
	var page := _pages[index]
	page.position = REST[index].lerp(OPEN[index], progress)
	page.rotation = progress * [-0.035, 0.033, -0.019][index]
	var fold: Array = FOLDS[index]
	var reveal := smoothstep(0.12, 0.84, progress)
	var mask := PackedVector2Array([Vector2.ZERO, Vector2(FRAME.x, 0)])
	mask.append(Vector2(FRAME.x, lerpf(float(fold[3].y), FRAME.y, reveal)))
	for i in range(fold.size() - 1, -1, -1):
		var point: Vector2 = fold[i]
		point.y = lerpf(point.y, FRAME.y, reveal)
		mask.append(point)
	mask.append(Vector2(0, lerpf(float(fold[0].y), FRAME.y, reveal)))
	_masks[index].polygon = mask


func _build_page(index: int) -> void:
	var mask := Polygon2D.new()
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.z_index = 1
	_frame.add_child(mask)
	_masks.append(mask)
	var page := Control.new()
	page.name = "ArchivePage%d" % index
	page.size = PAGE_SIZE
	page.pivot_offset = Vector2(PAGE_SIZE.x / 2.0, 40)
	page.mouse_filter = MOUSE_FILTER_IGNORE
	mask.add_child(page)
	_pages.append(page)
	var shadow := _texture(page, PAPER, PAGE_SIZE)
	shadow.position = Vector2(2, 5)
	shadow.modulate = Color(0.08, 0.035, 0.02, 0.65)
	_texture(page, PAPER, PAGE_SIZE)
	var border := Panel.new()
	border.position = Vector2(8, 9)
	border.size = PAGE_SIZE - Vector2(16, 18)
	border.mouse_filter = MOUSE_FILTER_IGNORE
	border.add_theme_stylebox_override("panel", _style(Color.TRANSPARENT, Color("96714c"), 0, 0))
	page.add_child(border)

	var heading := _label(TITLES[index], 21, INK)
	heading.position = Vector2(14, 10)
	heading.size.x = PAGE_SIZE.x - 28
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(heading)
	var chapter := _label(Catalog.SECTIONS[index], 12, Color("79503d"))
	chapter.position = Vector2(14, 39)
	chapter.size.x = PAGE_SIZE.x - 28
	chapter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(chapter)
	var line := ColorRect.new()
	line.color = Color("98754f")
	line.position = Vector2(23, 58)
	line.size = Vector2(180, 1)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	page.add_child(line)

	var row_index := 0
	for id in Catalog.ENTRIES:
		var entry: Array = Catalog.ENTRIES[id]
		if entry[0] != index:
			continue
		var row_y := 65 + row_index * 45
		var badge := Art.new()
		badge.position = Vector2(14, row_y + 1)
		badge.size = Vector2(27, 29)
		badge.mouse_filter = MOUSE_FILTER_IGNORE
		page.add_child(badge)
		var label := _label("", 14, INK)
		label.position = Vector2(46, row_y)
		page.add_child(label)
		var details := _label("", 11, Color("493125"))
		details.position = Vector2(46, row_y + 18)
		details.size.x = 165
		details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_theme_constant_override("line_spacing", -6)
		page.add_child(details)
		_rows[id] = [badge, label, details]
		row_index += 1

	var tab := _button("", _toggle_page.bind(index))
	tab.name = "ArchiveTab%d" % index
	tab.flat = true
	tab.position = TABS[index].position
	tab.size = TABS[index].size
	tab.tooltip_text = TITLES[index]
	tab.z_index = 5
	tab.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, CREAM, 0, 0))
	tab.focus_entered.connect(func() -> void:
		if not _using_mouse:
			_pinned = index
			_set_active(index))
	_frame.add_child(tab)
	_apply_pull(0.0, index)


func refresh(unlocked: Dictionary) -> void:
	_count.text = "已归档 %d / %d" % [unlocked.size(), Catalog.ENTRIES.size()]
	for id in _rows:
		var entry: Array = Catalog.ENTRIES[id]
		var collected := unlocked.has(id)
		var hidden: bool = entry[4] and not collected
		var row: Array = _rows[id]
		row[0].motif = entry[3] if collected else "lock"
		row[0].patch_color = Catalog.COLORS[entry[0]] if collected else Color("8b7461")
		row[0].queue_redraw()
		row[1].text = "隐藏成就" if hidden else entry[1]
		row[2].text = "它的线索还藏在旅途中。" if hidden else entry[2]


func _texture(parent: Control, art: Texture2D, dimensions: Vector2) -> TextureRect:
	var texture := TextureRect.new()
	texture.texture = art
	texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.size = dimensions
	texture.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(texture)
	return texture




func present(id: String) -> Tween:
	var entry: Array = Catalog.ENTRIES[id]
	var notice := Control.new()
	notice.name = "AchievementBadge"
	notice.mouse_filter = MOUSE_FILTER_IGNORE
	notice.z_index = 30
	add_child(notice)
	notice.anchor_left = 0.5
	notice.anchor_right = 0.5
	notice.anchor_top = 0.83
	notice.anchor_bottom = 0.83

	var badge_size := Vector2(60, 60)
	var title := _label(entry[1], 22, CREAM)
	title.add_theme_color_override("font_outline_color", Color("1f170f"))
	title.add_theme_constant_override("outline_size", 3)
	var title_size := title.get_combined_minimum_size()
	var gap := 8.0
	var row_width := badge_size.x + gap + title_size.x
	var badge_position := Vector2(-row_width * 0.5, -badge_size.y * 0.5)

	var glow_material := ShaderMaterial.new()
	glow_material.shader = BADGE_GLOW
	var glow := ColorRect.new()
	glow.mouse_filter = MOUSE_FILTER_IGNORE
	glow.material = glow_material
	glow.size = Vector2(96, 96)
	glow.position = badge_position + (badge_size - glow.size) * 0.5
	notice.add_child(glow)

	var badge := _texture(notice, UNLOCK_BADGE, badge_size)
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.position = badge_position

	title.size = title_size
	title.position = Vector2(badge_position.x + badge_size.x + gap, -title_size.y * 0.5)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notice.add_child(title)

	notice.modulate.a = 0.0
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(notice, "modulate:a", 1.0, 0.18)
	tween.tween_interval(1.45)
	tween.tween_property(notice, "modulate:a", 0.0, 0.25)
	tween.finished.connect(notice.queue_free, CONNECT_ONE_SHOT)
	return tween


func _reduced_motion_enabled() -> bool:
	var config := ConfigFile.new()
	config.load("user://study_ui.cfg")
	return bool(config.get_value("display", "reduced_motion", false))


func _button(caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 42
	button.add_theme_font_override("font", SERIF)
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", CREAM)
	button.add_theme_color_override("font_pressed_color", CREAM)
	button.add_theme_stylebox_override("normal", _style(Color("3e2c27"), Color("7c5f4c"), 8, 4))
	button.add_theme_stylebox_override("hover", _style(Color("563933"), BRASS, 8, 4))
	button.add_theme_stylebox_override("pressed", _style(Color("703b37"), BRASS, 8, 4))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, CREAM, 8, 4))
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	return button


func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", SERIF)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _style(fill: Color, edge: Color, horizontal: int, vertical: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	return style

extends Node3D

const BAR_WIDTH := 90
const BAR_HEIGHT := 5
const GOLD := Color("ffe4a6")
const MINT := Color("baf6ce")
static var _bar_texture: ImageTexture

var _status_label: Label3D
var _bar_fill: Sprite3D
var _reaction_label: Label3D
var _reaction_tween: Tween


func configure(enemy_name: String) -> void:
	var name_label := _make_label(26, Vector2(0, 20), GOLD)
	name_label.text = enemy_name
	_make_bar(Color("36272a"))
	_bar_fill = _make_bar(Color("e57760"))
	_status_label = _make_label(22, Vector2(0, -24), GOLD)
	_status_label.hide()


func update_health(fraction: float) -> void:
	var width := roundi(clampf(fraction, 0.0, 1.0) * BAR_WIDTH)
	_bar_fill.visible = width > 0
	if width > 0:
		_bar_fill.region_rect.size.x = width


func update_status(message: String, color: Color) -> void:
	if _status_label.text != message:
		_status_label.text = message
		_status_label.modulate = color
		_status_label.visible = not message.is_empty()


func show_reaction(message: String) -> void:
	if _reaction_label == null:
		_reaction_label = _make_label(28, Vector2(0, 49), MINT)
	if _reaction_tween != null:
		_reaction_tween.kill()
	_reaction_label.text = message
	_reaction_label.modulate = MINT
	_reaction_label.outline_modulate.a = 0.95
	_reaction_label.offset.y = 49.0
	_reaction_label.show()
	_animate_reaction(_reaction_label)


func finish_defeat() -> void:
	var enemy := get_parent()
	if is_visible_in_tree() and is_instance_valid(_reaction_label) and _reaction_label.visible:
		_reaction_tween.kill()
		# A finishing blow should leave the reaction readable after the enemy disappears.
		var label := _reaction_label
		label.reparent(enemy.get_parent(), true)
		_animate_reaction(label, true)
		_reaction_label = null
	hide()


func _animate_reaction(label: Label3D, detached := false) -> void:
	_reaction_tween = label.create_tween().set_parallel()
	_reaction_tween.tween_property(label, "offset:y", label.offset.y + 16.0, 1.15)
	_reaction_tween.tween_property(label, "modulate:a", 0.0, 0.38).set_delay(0.77)
	_reaction_tween.tween_property(label, "outline_modulate:a", 0.0, 0.38).set_delay(0.77)
	_reaction_tween.chain().tween_callback(label.queue_free if detached else label.hide)


func _make_label(size_px: int, offset_px: Vector2, color: Color) -> Label3D:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.01
	label.font_size = size_px
	label.outline_size = 8
	label.outline_modulate = Color("242022f2")
	label.modulate = color
	label.offset = offset_px
	add_child(label)
	return label


func _make_bar(color: Color) -> Sprite3D:
	if _bar_texture == null:
		var pixels := Image.create_empty(BAR_WIDTH, BAR_HEIGHT, false, Image.FORMAT_RGBA8)
		pixels.fill(Color.WHITE)
		_bar_texture = ImageTexture.create_from_image(pixels)
	var bar := Sprite3D.new()
	bar.texture = _bar_texture
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.pixel_size = 0.01
	bar.centered = false
	bar.offset = Vector2(-BAR_WIDTH * 0.5, -BAR_HEIGHT * 0.5)
	bar.region_enabled = true
	bar.region_rect = Rect2(0, 0, BAR_WIDTH, BAR_HEIGHT)
	bar.modulate = color
	bar.render_priority = get_child_count()
	add_child(bar)
	return bar

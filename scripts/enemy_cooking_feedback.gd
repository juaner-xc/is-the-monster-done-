extends Node3D
## 轻量的世界空间料理反应提示：有明确的属性图标、状态窗口、反应浮字与效果说明。
## 图标纹理全怪物共享，只有触发反应时才创建动画节点。
const BAR_WIDTH := 108
const BAR_HEIGHT := 6
const PIXEL := 0.011
const GOLD := Color("ffe4a6")
const REACTIONS := {
	"焦边回香": {"icon":"wok", "color":"ffe2a0", "detail":"伤害 +30%"},
	"烘干孢子": {"icon":"spore_fire", "color":"ffb57b", "detail":"打断喷孢"},
	"脆皮碎裂": {"icon":"shatter", "color":"bcf3ff", "detail":"伤害 +50%"},
	"冷却卡轴": {"icon":"gear_ice", "color":"91d8ff", "detail":"冲锋中断"},
	"冰封孢子": {"icon":"spore_ice", "color":"c2d9ff", "detail":"打断喷孢"},
	"琥珀脆壳": {"icon":"shatter", "color":"ffcf7a", "detail":"下一击碎裂"},
	"琥珀碎裂": {"icon":"shatter", "color":"ffcf7a", "detail":"重击 ×1.5"},
}
static var _bar_texture: ImageTexture
static var _icon_cache: Dictionary = {}

var _status_label: Label3D
var _status_icon: Sprite3D
var _status_timer: Sprite3D
var _bar_fill: Sprite3D
var _reaction_root: Node3D
var _reaction_label: Label3D
var _reaction_detail: Label3D
var _reaction_icon: Sprite3D
var _spark_left: Sprite3D
var _spark_right: Sprite3D
var _reaction_tween: Tween
var _status_kind := ""


## `compact`：杂兵用。不挂名字和血条，只留头顶的状态图标与文字
## （第二章的史莱姆本来就不显示血量，硬加一条血条会改变整片场地的观感）。
func configure(enemy_name: String, compact := false) -> void:
	if not compact:
		var name_label := _make_label(self,24,Vector2(0,21),GOLD)
		name_label.text = enemy_name
		_make_bar(Color("30262b"),Vector2(-BAR_WIDTH * 0.5,-3))
		_bar_fill = _make_bar(Color("e87869"),Vector2(-BAR_WIDTH * 0.5,-3))
	_status_label = _make_label(self,22,Vector2(12,-25),GOLD)
	_status_icon = _make_icon(self,0.0068)
	if not compact:
		_status_timer = _make_bar(Color("e1c79b"),Vector2(-BAR_WIDTH * 0.5,-41))
	_status_label.hide()
	_status_icon.hide()
	if _status_timer != null:
		_status_timer.hide()


func update_health(fraction: float) -> void:
	if _bar_fill == null:
		return
	var width := roundi(clampf(fraction,0.0,1.0)*BAR_WIDTH)
	_bar_fill.visible = width > 0
	if width > 0:
		_bar_fill.region_rect.size.x = width


func update_status(message: String, color: Color, kind := "", progress := -1.0) -> void:
	if _status_label == null:
		return
	if _status_label.text != message or _status_kind != kind:
		_status_label.text = message
		_status_label.modulate = color
		_status_label.visible = not message.is_empty()
		_status_kind = kind
		_status_icon.visible = not message.is_empty() and not kind.is_empty()
		if _status_icon.visible:
			_status_icon.texture = _icon_texture(kind)
			# 按文字宽度向左排图标，仍与名称、血条保持独立。
			_status_icon.offset = Vector2(-(float(message.length()) * 10.0 + 11.0)*PIXEL/_status_icon.pixel_size,-25.0*PIXEL/_status_icon.pixel_size)
	if _status_timer == null:
		return
	_status_timer.visible = not message.is_empty() and progress >= 0.0
	if _status_timer.visible:
		_status_timer.modulate = color
		_status_timer.region_rect.size.x = maxf(1.0,clampf(progress,0.0,1.0)*BAR_WIDTH)


func show_reaction(message: String) -> void:
	if _reaction_root == null:
		_reaction_root = Node3D.new()
		_reaction_root.name = "CookingReaction"
		add_child(_reaction_root)
		_reaction_icon = _make_icon(_reaction_root,PIXEL)
		_reaction_icon.offset = Vector2(-91,3)
		_reaction_label = _make_label(_reaction_root,38,Vector2(17,4),Color.WHITE)
		_reaction_label.outline_size = 10
		_reaction_detail = _make_label(_reaction_root,20,Vector2(10,-29),Color.WHITE)
		_spark_left = _make_icon(_reaction_root,0.005)
		_spark_right = _make_icon(_reaction_root,0.005)
		_spark_left.texture = _icon_texture("spark")
		_spark_right.texture = _spark_left.texture
	if is_instance_valid(_reaction_tween):
		_reaction_tween.kill()
	var data: Dictionary = REACTIONS.get(message,{"icon":"spark","color":"e6f2c6","detail":""})
	var tint := Color(data["color"])
	_reaction_label.text = message
	_reaction_label.modulate = tint
	_reaction_label.outline_modulate.a = 0.95
	_reaction_detail.text = data["detail"]
	_reaction_detail.modulate = Color("fff3d9")
	_reaction_detail.outline_modulate.a = 0.95
	_reaction_icon.texture = _icon_texture(data["icon"])
	_reaction_icon.modulate = Color.WHITE
	_spark_left.modulate = tint
	_spark_right.modulate = tint
	_spark_left.offset = Vector2(-155,55)
	_spark_right.offset = Vector2(175,25)
	_reaction_root.position = Vector3(0,0.78,0)
	_reaction_root.scale = Vector3.ONE * 0.76
	_reaction_root.show()
	_animate_reaction(false,true)


func finish_defeat() -> void:
	var enemy := get_parent()
	if is_visible_in_tree() and is_instance_valid(_reaction_root) and _reaction_root.visible:
		if is_instance_valid(_reaction_tween):
			_reaction_tween.kill()
		# 致命一击的反应连图标一起保留，怪物消失不会吞掉浮字。
		var root := _reaction_root
		root.reparent(enemy.get_parent(),true)
		_animate_reaction(true,false)
		_reaction_root = null
	hide()


func _animate_reaction(detached: bool, pop: bool) -> void:
	var root := _reaction_root
	_reaction_tween = root.create_tween().set_parallel(true)
	_reaction_tween.tween_property(root,"position:y",root.position.y + 0.46,1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if pop:
		_reaction_tween.tween_property(root,"scale",Vector3.ONE*1.13,0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_reaction_tween.tween_property(root,"scale",Vector3.ONE,0.19).set_delay(0.16)
	for label in [_reaction_label,_reaction_detail]:
		_reaction_tween.tween_property(label,"modulate:a",0.0,0.42).set_delay(1.08)
		_reaction_tween.tween_property(label,"outline_modulate:a",0.0,0.42).set_delay(1.08)
	_reaction_tween.tween_property(_reaction_icon,"modulate:a",0.0,0.42).set_delay(1.08)
	_reaction_tween.tween_property(_spark_left,"offset",_spark_left.offset+Vector2(-45,65),0.55)
	_reaction_tween.tween_property(_spark_right,"offset",_spark_right.offset+Vector2(50,75),0.55)
	_reaction_tween.tween_property(_spark_left,"modulate:a",0.0,0.40).set_delay(0.15)
	_reaction_tween.tween_property(_spark_right,"modulate:a",0.0,0.40).set_delay(0.15)
	_reaction_tween.chain().tween_callback(root.queue_free if detached else root.hide)


func _make_label(parent: Node3D,size_px: int,offset_px: Vector2,color: Color) -> Label3D:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = PIXEL
	label.font_size = size_px
	label.outline_size = 8
	label.outline_modulate = Color("221d26f2")
	label.modulate = color
	label.offset = offset_px
	label.render_priority = 4
	parent.add_child(label)
	return label


func _make_icon(parent: Node3D,pixel: float) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size = pixel
	sprite.render_priority = 5
	parent.add_child(sprite)
	return sprite


func _make_bar(color: Color,at: Vector2) -> Sprite3D:
	if _bar_texture == null:
		var pixels := Image.create_empty(BAR_WIDTH,BAR_HEIGHT,false,Image.FORMAT_RGBA8)
		pixels.fill(Color.WHITE)
		_bar_texture = ImageTexture.create_from_image(pixels)
	var bar := Sprite3D.new()
	bar.texture = _bar_texture
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.pixel_size = PIXEL
	bar.centered = false
	bar.offset = at
	bar.region_enabled = true
	bar.region_rect = Rect2(0,0,BAR_WIDTH,BAR_HEIGHT)
	bar.modulate = color
	bar.render_priority = get_child_count()
	add_child(bar)
	return bar


static func _icon_texture(kind: String) -> Texture2D:
	if _icon_cache.has(kind):
		return _icon_cache[kind]
	var inner := ""
	var color := "#ffe2a0"
	match kind:
		"wok":
			color = "#ffd18a"
			inner = '<path d="M9 25 Q20 40 32 25 Z" fill="#d28c59" stroke="#fff0c4" stroke-width="2"/><path d="M31 27 L40 21" stroke="#fff0c4" stroke-width="3"/><path d="M18 23 C8 16 22 13 18 6 C30 12 19 16 26 21 M25 21 C33 17 27 12 29 9" stroke="#ffe09a" stroke-width="2.7" fill="none" stroke-linecap="round"/>'
		"spore_fire":
			color = "#ffae75"
			inner = '<path d="M20 36 C8 26 24 22 16 8 C34 19 29 21 33 26 Q35 34 25 37 Z" fill="#f7a05d" stroke="#fff0c0" stroke-width="1.8"/><path d="M21 33 Q18 28 25 22 Q30 30 25 34" fill="#fff0b8"/><circle cx="9" cy="13" r="3" fill="#e3c4fa"/><circle cx="34" cy="11" r="3" fill="#e3c4fa"/>'
		"shatter":
			color = "#b6eeff"
			inner = '<path d="M20 5 L33 14 30 34 19 39 9 27 10 13 Z" fill="#74bde1" stroke="#e0f8ff" stroke-width="1.9"/><path d="M20 5 L18 19 26 23 15 36 M18 19 L10 13 M26 23 L33 14" stroke="#ffffff" stroke-width="2" fill="none"/><path d="M34 23 L40 18 39 28 34 30 Z M6 6 L12 9 5 11 Z" fill="#ffda96" stroke="#fff2d1" stroke-width="1"/>'
		"gear_ice":
			color = "#86cefa"
			inner = '<path d="M22 5 L26 10 32 8 35 14 33 19 38 22 35 28 30 29 28 36 21 37 17 32 10 33 7 27 10 22 6 17 10 11 16 12 Z" fill="#708fae" stroke="#d3f4ff" stroke-width="1.7"/><path d="M22 11 V32 M13 16 L31 27 M13 27 L31 16 M18 13 L22 17 26 13 M18 30 L22 26 26 30" stroke="#e4faff" stroke-width="2" fill="none" stroke-linecap="round"/>'
		"spore_ice":
			color = "#c5dfff"
			inner = '<circle cx="11" cy="12" r="3.5" fill="#d6c2ff"/><circle cx="33" cy="13" r="3" fill="#d6c2ff"/><path d="M22 8 V36 M10 15 L34 29 M10 29 L34 15 M17 12 L22 17 27 12 M17 32 L22 27 27 32" stroke="#dcf6ff" stroke-width="2.5" fill="none" stroke-linecap="round"/>'
		"spore":
			color = "#e9b7ff"
			inner = '<path d="M8 25 C6 10 36 10 36 25 Q22 31 8 25Z" fill="#a97bc7" stroke="#f6ddff" stroke-width="2"/><path d="M18 27 L16 34 Q22 39 28 34 L26 27" fill="#dfc4e8"/><circle cx="13" cy="12" r="3" fill="#f2d9ff"/><circle cx="23" cy="7" r="2.7" fill="#f2d9ff"/><circle cx="32" cy="13" r="2.6" fill="#f2d9ff"/>'
		"charge":
			color = "#ffcf93"
			inner = '<path d="M10 33 L19 22 13 22 26 8 23 19 32 19 19 35 22 24 Z" fill="#ffd17b" stroke="#fff0c4" stroke-width="1.5"/><path d="M32 8 L37 12 32 16" stroke="#ffdeaf" stroke-width="2" fill="none"/>'
		"ice":
			color = "#b8ecff"
			inner = '<path d="M22 7 V37 M9 14 L35 30 M9 30 L35 14 M17 10 L22 15 27 10 M17 34 L22 29 27 34 M10 19 L16 18 15 12 M29 32 L28 26 34 25" stroke="#d7f6ff" stroke-width="2.7" fill="none" stroke-linecap="round"/>'
		"burn":
			color = "#ffa468"
			inner = '<path d="M22 5 C15 15 9 20 9 27 Q9 38 22 38 Q35 38 35 27 C35 21 31 17 28 11 C27 18 23 20 22 24 Q17 18 22 5 Z" fill="#ff7a3a" stroke="#ffd6ac" stroke-width="1.7"/><path d="M22 22 Q17 28 22 34 Q27 28 22 22" fill="#ffe6ae"/><circle cx="33" cy="10" r="2.6" fill="#ffcf8a"/>'
		"sticky":
			color = "#ffcf8a"
			inner = '<path d="M22 6 C30 16 34 21 34 27 Q34 37 22 37 Q10 37 10 27 C10 21 14 16 22 6 Z" fill="#e0a03c" stroke="#ffedc4" stroke-width="1.8"/><path d="M17 26 Q22 23 27 26 Q30 31 22 32 Q14 31 17 26 Z" fill="#ffe0a0"/><path d="M22 12 V18" stroke="#fff3d0" stroke-width="2.2" stroke-linecap="round"/>'
		_:
			color = "#fff5d8"
			inner = '<path d="M22 3 L26 18 41 22 26 26 22 41 18 26 3 22 18 18 Z" fill="#ffffff" stroke="#ffe7b0" stroke-width="1.4"/>'
	var background := '<circle cx="22" cy="22" r="19" fill="#222634" fill-opacity=".91" stroke="' + color + '" stroke-width="1.7"/><circle cx="22" cy="22" r="16" fill="none" stroke="' + color + '" stroke-opacity=".34" stroke-width="1"/>'
	if kind == "spark": background = ""
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="44" height="44" viewBox="0 0 44 44">' + background + inner + '</svg>'
	var img := Image.new()
	img.load_svg_from_string(svg,1.0)
	var texture := ImageTexture.create_from_image(img)
	_icon_cache[kind] = texture
	return texture

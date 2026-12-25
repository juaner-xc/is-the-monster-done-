extends Control
## First currency discovery: layered snowfield reward card with the original two animated assets.
const Portrait := preload("res://scripts/milkfish_portrait.gd")
const COIN_FRAMES := preload("res://assets/ui/inventory_icons/gacha_coin_loop.png")
const FLARE := preload("res://assets/vfx/projectile02/Flare02.png")
const SNOWFLAKE := preload("res://assets/PNG/SNOWFLAKE.png")
const FRAME_ENDS := [0.04,0.08,0.13,0.17,0.21,0.25,0.29,0.33,0.38,0.42,0.46,0.50,0.54,0.58,0.62]
const DESIGN := Vector2(1280,720)
const GOLD := Color("e6c78b")
const ICE := Color("b8eafa")
var _clock := 0.0
var _time := 0.0
var _body: Label
var _title: Label
var _speaker: Label
var _coin: Label
var _card: Control
var _fish: TextureRect
var _coin_art: TextureRect
var _coin_atlas := AtlasTexture.new()
var _button: Button
var _has_coins := false
var _is_reward := false
var _factor := 1.0
var _origin := Vector2.ZERO
var _frame := StyleBoxFlat.new()
var _dialog_frame := StyleBoxFlat.new()
signal dismissed

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card = Control.new()
	_card.size = DESIGN
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_title = _label(32, Color("fff2ce"), HORIZONTAL_ALIGNMENT_CENTER)
	_speaker = _label(21, GOLD)
	_body = _label(21, Color("e6f1f6"))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_coin = _label(31, Color("ffe8aa"), HORIZONTAL_ALIGNMENT_CENTER)
	_coin_art = TextureRect.new()
	_coin_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coin_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_coin_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_coin_atlas.atlas = COIN_FRAMES
	_coin_atlas.filter_clip = true
	_coin_atlas.region = Rect2(0,0,192,192)
	_coin_art.texture = _coin_atlas
	_card.add_child(_coin_art)
	_fish = Portrait.new()
	_fish.flip_h = true
	_card.add_child(_fish)
	_button = Button.new()
	_button.text = "K / ESC   知道啦"
	_button.focus_mode = Control.FOCUS_NONE
	_button.add_theme_font_size_override("font_size",18)
	_button.add_theme_color_override("font_color",Color("f3e3bd"))
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color("263f53")
	btn.border_color = Color("c6ac70")
	btn.set_border_width_all(1)
	btn.set_corner_radius_all(6)
	_button.add_theme_stylebox_override("normal",btn)
	var hover := btn.duplicate() as StyleBoxFlat
	hover.bg_color = Color("41647a")
	_button.add_theme_stylebox_override("hover",hover)
	_button.add_theme_stylebox_override("pressed",hover)
	_button.pressed.connect(_dismiss)
	_card.add_child(_button)
	_frame.bg_color = Color(0.055,0.13,0.20,0.96)
	_frame.border_color = Color("9bc6d5")
	_frame.set_border_width_all(2)
	_frame.set_corner_radius_all(24)
	_frame.shadow_color = Color(0.02,0.08,0.16,0.5)
	_frame.shadow_size = 18
	_frame.shadow_offset = Vector2(0,8)
	_dialog_frame.bg_color = Color(0.065,0.15,0.22,0.95)
	_dialog_frame.border_color = Color(0.68,0.78,0.76,0.55)
	_dialog_frame.set_border_width_all(1)
	_dialog_frame.set_corner_radius_all(14)
	resized.connect(_layout)
	_layout()

func _label(font_size: int, color: Color, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	l.horizontal_alignment = alignment
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(l)
	return l

func _place(node: Control, rect: Rect2) -> void:
	node.position = rect.position
	node.size = rect.size

func _layout() -> void:
	_factor = maxf(0.1,minf(size.x / DESIGN.x,size.y / DESIGN.y))
	_origin = (size - DESIGN * _factor) * 0.5
	_card.position = _origin
	_card.scale = Vector2.ONE * _factor
	if _is_reward:
		_place(_title,Rect2(340,115,600,50))
		_place(_coin_art,Rect2(541,174,198,198))
		_place(_coin,Rect2(490,383,300,47))
		_place(_fish,Rect2(293,425,140,187))
		_place(_speaker,Rect2(451,445,500,30))
		_place(_body,Rect2(451,481,506,91))
		_place(_button,Rect2(817,579,142,34))
	else:
		_place(_title,Rect2(405,475,535,34))
		_place(_fish,Rect2(265,473,125,166))
		_place(_speaker,Rect2(405,515,530,25))
		_place(_body,Rect2(405,545,552,77))
		_place(_button,Rect2(819,631,138,31))
	_coin_art.visible = _is_reward
	_coin.visible = _is_reward
	queue_redraw()

func show_hint(title_text: String, body_text: String, amount := 0) -> void:
	_is_reward = title_text == "金币系统已解锁" or amount > 0
	_has_coins = amount > 0
	_title.text = title_text
	_body.text = body_text
	_speaker.text = "奶鱼女神"
	_coin.text = "金币  ×%d" % amount if amount > 0 else "金币"
	_clock = 0
	_time = 18.0 if _is_reward else 12.0
	_layout()
	modulate.a = 0
	show()
	create_tween().tween_property(self,"modulate:a",1.0,0.42)
	CharacterVoiceManager.play_milkfish_appearance()

func _process(delta: float) -> void:
	if _time <= 0: return
	_clock += delta
	_time -= delta
	if _is_reward:
		var i: int = FRAME_ENDS.bsearch(fposmod(_clock,0.62),false)
		_coin_atlas.region = Rect2(Vector2(i % 5,floori(i / 5.0)) * 192,Vector2(192,192))
		_coin_art.position.y = 174 + sin(_clock*2.1)*6.0
		_coin_art.pivot_offset = Vector2(99,99)
		_coin_art.scale = Vector2.ONE * lerpf(0.68,1.0,smoothstep(0.0,0.55,_clock))
	queue_redraw()
	if _time <= 0: _dismiss()

func _draw() -> void:
	draw_set_transform(_origin,0.0,Vector2.ONE * _factor)
	if _is_reward:
		_draw_reward()
	else:
		_draw_small()

func _draw_reward() -> void:
	# Light vignette allows a glimpse of the original world; no hard black full-screen overlay.
	draw_rect(Rect2(Vector2.ZERO,DESIGN),Color(0.025,0.055,0.1,0.40))
	var box := Rect2(278,92,724,537)
	draw_style_box(_frame,box)
	# Three nested edges and a thin inner brass rule.
	draw_rect(box.grow(-9),Color(0.58,0.82,0.90,0.26),false,1.0)
	draw_line(Vector2(365,168),Vector2(500,168),Color(0.88,0.75,0.48,0.65),1.0,true)
	draw_line(Vector2(780,168),Vector2(915,168),Color(0.88,0.75,0.48,0.65),1.0,true)
	for side in [-1,1]:
		_corner(Vector2(640+side*326,119),-side,1)
		_corner(Vector2(640+side*326,602),-side,-1)
		_frost_branch(Vector2(640+side*305,194),side)
		_frost_branch(Vector2(640+side*311,355),side)
	# Soft concentric ice-blue luminous reward stage and an existing magical flare.
	var c := Vector2(640,273)
	for i in range(17,0,-1):
		draw_circle(c, float(i)*10.0,Color(0.28,0.76,0.91,0.0095))
	draw_texture_rect(FLARE,Rect2(c-Vector2(205,205),Vector2(410,410)),false,Color(0.68,0.88,1.0,0.33))
	for radius in [106.0,120.0,133.0]:
		draw_arc(c,radius,-1.02,1.02,40,Color(0.72,0.86,0.89,0.40 if radius==106.0 else 0.18),1.1,true)
		draw_arc(c,radius,PI-1.02,PI+1.02,40,Color(0.72,0.86,0.89,0.40 if radius==106.0 else 0.18),1.1,true)
	for i in 24:
		var a := i*TAU/24.0
		var v := Vector2.from_angle(a)
		draw_line(c+v*120,c+v*(128.0 if i%2==0 else 124.0),Color(0.87,0.80,0.60,0.57),1.3,true)
	var coin_center := Vector2(640,273+sin(_clock*2.1)*6.0)
	draw_circle(coin_center,92.0,Color(0.27,0.20,0.10,0.92))
	draw_arc(coin_center,91.5,0,TAU,80,Color("b67b29"),5.5,true)
	draw_arc(coin_center,93.5,PI*0.93,PI*1.93,64,Color("ffe7a0"),2.1,true)
	draw_arc(coin_center,89.0,0,TAU,80,Color("f4ca68"),1.2,true)
	_magic(c)
	# Personal message card; the transparent fish sits partly outside the message surface.
	draw_style_box(_dialog_frame,Rect2(426,435,553,188))
	draw_line(Vector2(453,475),Vector2(954,475),Color(0.91,0.76,0.48,0.45),1,true)
	_snow_cap(Vector2(304,93),672,1.30)
	_snow_cap(Vector2(301,626),674,0.74)
	_snowfall(Rect2(287,108,706,510),26)

func _draw_small() -> void:
	draw_style_box(_frame,Rect2(247,466,741,209))
	_snow_cap(Vector2(271,468),689,0.75)
	draw_line(Vector2(402,511),Vector2(960,511),Color(0.85,0.74,0.47,0.48),1,true)
	_corner(Vector2(272,488),1,1)
	_corner(Vector2(962,651),-1,-1)
	_snowfall(Rect2(250,469,730,199),13)

func _corner(p: Vector2,sx: int,sy: int) -> void:
	var a := Vector2(sx,0)
	var b := Vector2(0,sy)
	draw_polyline(PackedVector2Array([p+a*51,p+a*10+b*10,p+b*51]),GOLD,1.5,true)
	draw_polyline(PackedVector2Array([p+a*32,p+a*7+b*7,p+b*32]),ICE,1.0,true)
	_star(p+a*15+b*15,5.5,GOLD)

func _frost_branch(p: Vector2,side: int) -> void:
	var base := p + Vector2(-side*1,20)
	for i in 3:
		var angle := -PI/2.0 + (i-1)*0.55 + side*0.17
		var direction := Vector2.from_angle(angle)
		var length := 15.0+float(i)*9.0
		var tip := base+direction*length
		var normal := Vector2(-direction.y,direction.x)
		var facet := base+direction*length*0.46
		draw_colored_polygon(PackedVector2Array([base-normal*3.2,facet-normal*6.0,tip,facet+normal*6.0,base+normal*3.2]),Color(0.51,0.78,0.91,0.38))
		draw_colored_polygon(PackedVector2Array([base,facet-normal*6.0,tip]),Color(0.80,0.94,1.0,0.44))
		draw_line(base,tip,Color(0.88,0.97,1.0,0.58),1.0,true)
	draw_texture_rect(SNOWFLAKE,Rect2(p+Vector2(-side*42-13,-30),Vector2(28,28)),false,Color(0.84,0.97,1.0,0.44))
	draw_texture_rect(SNOWFLAKE,Rect2(p+Vector2(-side*16-9,31),Vector2(17,17)),false,Color(0.84,0.97,1.0,0.34))
	_star(p+Vector2(-side*52,23),4.0,Color(0.85,0.94,1.0,0.72))

func _snow_cap(p: Vector2,w: float,depth: float) -> void:
	# Sinuous layered snow lip, with little droops and blue-shadowed edges.
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for i in 73:
		var f := i/72.0
		var x := p.x+f*w
		var end := sin(PI*f)
		var n := sin(f*TAU*6.0+0.9)*2.7+sin(f*TAU*11.0)*1.6
		var y := p.y + (n-8)*depth*end - 1.0
		upper.append(Vector2(x,y))
		lower.append(Vector2(x,p.y+(11+sin(f*TAU*5.0)*5+sin(f*TAU*9.0+1)*3)*depth*end + 1.0))
	var shape := upper.duplicate()
	lower.reverse()
	shape.append_array(lower)
	draw_colored_polygon(shape,Color("88bfd6"))
	var top := shape.duplicate()
	for i in range(73,top.size()):
		top[i] = top[i].lerp(upper[72-(i-73)],0.28)
	draw_colored_polygon(top,Color("e4f4fa"))
	draw_polyline(upper,Color("f9fdff"),2.0*depth,true)

func _magic(c: Vector2) -> void:
	for i in 18:
		var a := i*TAU/18.0 + _clock*0.23
		var r := 112.0+14*sin(i*1.91+_clock)
		var p := c+Vector2.from_angle(a)*r
		var pulse := 0.4+0.6*pow(0.5+0.5*sin(_clock*3.2+i*2.2),2)
		_star(p,3.5+float(i%4),Color(1.0,0.83,0.45,pulse))
	for i in 3:
		var k := fmod(_clock*0.45+i*0.33,1.0)
		draw_arc(c,60+k*104,0,TAU,64,Color(0.56,0.87,1.0,0.22*(1-k)),1.4,true)

func _star(p: Vector2,r: float,color: Color) -> void:
	var points := PackedVector2Array([p+Vector2(0,-r),p+Vector2(r*0.20,-r*0.20),p+Vector2(r,0),p+Vector2(r*0.20,r*0.20),p+Vector2(0,r),p+Vector2(-r*0.20,r*0.20),p+Vector2(-r,0),p+Vector2(-r*0.20,-r*0.20)])
	draw_colored_polygon(points,color)

func _snowfall(r: Rect2,count: int) -> void:
	for i in count:
		var x := fmod(i*137.41+sin(i+_clock*0.8)*12.0+r.size.x,r.size.x)
		var y := fmod(i*68.37+_clock*(9.0+float(i%4)*3.0),r.size.y)
		var p := r.position+Vector2(x,y)
		var a := 0.16+float(i%4)*0.09
		draw_circle(p,1.1+float(i%3)*0.5,Color(0.83,0.95,1.0,a))

func _dismiss() -> void:
	if not visible: return
	_time = 0
	hide()
	dismissed.emit()
	queue_free()

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_K, KEY_ESCAPE, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		_dismiss()



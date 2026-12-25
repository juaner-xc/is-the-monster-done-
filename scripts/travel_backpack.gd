extends Control
## Unified travel satchel: leather folio, category bookmarks, inventory and object inspection.
const Book = preload("res://scripts/book_ui.gd")
const ICON_DIR := "res://assets/ui/inventory_icons/"
const GACHA_COIN_FRAMES := preload("res://assets/ui/inventory_icons/gacha_coin_loop.png")
const GACHA_COIN_FRAME_SIZE := 192
const GACHA_COIN_COLUMNS := 5
const GACHA_COIN_FRAME_ENDS := [
	0.04, 0.08, 0.13, 0.17, 0.21,
	0.25, 0.29, 0.33, 0.38, 0.42,
	0.46, 0.50, 0.54, 0.58, 0.62,
]
const DESIGN := Vector2(1160,650)
const TITLES := ["全部物品","食材","装备","料理","任务物品"]
const CAPTIONS := ["行囊一览","野外采集","随身穿戴","魔法烹饪","旅途线索"]
const TAB_ICONS := ["old_recipe_book","fruit","staff","ice_shot","snow_hall_half_tag"]
const ACCENTS := [Color("c6aa77"),Color("b7ce88"),Color("93c6c6"),Color("d2afe1"),Color("ecc88c")]
const SLOT_SIZE := Vector2(125,128)
const COLUMNS := 4
const INK := Color("e9dfc7")
const MUTED := Color("a9a18a")
const GOLD := Color("c9a971")
const SURFACE := Color("202a25")

var _frame: Control
var _grid: GridContainer
var _scroll: ScrollContainer
var _count_label: Label
var _category_title: Label
var _category_caption: Label
var _empty_label: Label
var _coins: Label
var _detail_art: TextureRect
var _detail_title: Label
var _detail_text: Label
var _detail_reader: ScrollContainer
var _detail_meta: Label
var _detail_caption: Label
var _action: Button
var _secondary_action: Button
var _prep: Button
var _station: Button
var _tab_buttons: Array[Button] = []
var _tab_counts: Array[Label] = []
var _tab_titles: Array[Label] = []
var _icon_cache: Dictionary = {}
var _groups: Array = [[],[],[],[]]
var _entries: Dictionary = {}
var _slots: Dictionary = {}
var _selected := ""
var _category := 0
var _group := ButtonGroup.new()
var _detail_tween: Tween
var _detail_coin_frame := AtlasTexture.new()
var _detail_coin_time := 0.0

class Folio extends Control:
	var accent := Color("c9a971")
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO,size)
		# Genuine layered leather cover, inset stitching and aged brass corners.
		var cover := StyleBoxFlat.new()
		cover.bg_color = Color("111c1a")
		cover.set_corner_radius_all(14)
		cover.border_color = Color("796345")
		cover.set_border_width_all(2)
		cover.shadow_color = Color(0,0,0,.55)
		cover.shadow_size = 18
		draw_style_box(cover,r)
		draw_rect(r.grow(-11),Color("8c7650"),false,1)
		draw_rect(r.grow(-16),Color("3a4435"),false,1)
		for i in range(18,int(size.x)-18,13):
			draw_line(Vector2(i,17),Vector2(i+5,17),Color("62563d"),1)
			draw_line(Vector2(i,size.y-17),Vector2(i+5,size.y-17),Color("62563d"),1)
		for i in range(18,int(size.y)-18,13):
			draw_line(Vector2(17,i),Vector2(17,i+5),Color("62563d"),1)
			draw_line(Vector2(size.x-17,i),Vector2(size.x-17,i+5),Color("62563d"),1)
		for corner in [Vector2(22,22),Vector2(size.x-22,22),Vector2(22,size.y-22),Vector2(size.x-22,size.y-22)]:
			var sx := 1.0 if corner.x < size.x/2 else -1.0
			var sy := 1.0 if corner.y < size.y/2 else -1.0
			var a: Vector2 = corner + Vector2(44*sx,0)
			var b: Vector2 = corner + Vector2(0,44*sy)
			draw_polyline(PackedVector2Array([a,corner+Vector2(8*sx,0),corner+Vector2(0,8*sy),b]),Color("b39459"),2,true)
			draw_circle(corner+Vector2(9*sx,9*sy),3,Color("d6b779"))

class InspectArt extends Control:
	var accent := Color("c9a971")
	func _draw() -> void:
		var c := size*0.5
		var r := minf(size.x,size.y)*0.42
		for i in 12:
			var alpha := 0.018+0.008*(1.0-float(i)/12)
			draw_circle(c,r*(1.0-float(i)*0.047),Color(accent,alpha))
		for rad in [r,r-9,r-24]:
			draw_arc(c,rad,0,TAU,100,Color(accent,0.30 if rad==r else 0.12),1.0,true)
		for i in 24:
			var v := Vector2.from_angle(i*TAU/24)
			draw_line(c+v*(r-7),c+v*r,Color(accent,0.44),1,true)
		for i in 4:
			var v := Vector2.from_angle(i*PI/2)
			var p := c+v*r
			draw_colored_polygon(PackedVector2Array([p+Vector2(0,-5),p+Vector2(3,0),p+Vector2(0,5),p+Vector2(-3,0)]),Color(accent,.75))

func setup(on_close: Callable, on_prep: Callable, on_station: Callable, _on_quest: Callable) -> void:
	_frame = Control.new()
	_frame.size = DESIGN
	add_child(_frame)
	resized.connect(_fit_frame)
	_fit_frame.call_deferred()
	var folio := Folio.new()
	_place(_frame,folio,Rect2(Vector2.ZERO,DESIGN))
	folio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_make_surface(_frame,Rect2(20,20,1120,610),false)
	var top_glow := ColorRect.new()
	top_glow.color = Color(0.10,0.17,0.14,0.70)
	_place(_frame,top_glow,Rect2(20,20,1120,76))
	top_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label(_frame,"旅人背包",33,Color("f2e2b8"),Rect2(43,29,360,43))
	_label(_frame,"THE GOLDEN RECIPE   /   旅途收藏",11,GOLD,Rect2(45,70,430,18))
	var coin := _image("coins")
	_place(_frame,coin,Rect2(884,34,42,42))
	_coins = _label(_frame,"0",22,Color("ebcc8b"),Rect2(930,38,96,36))
	_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var close := _button("关闭 [Tab]",on_close)
	_place(_frame,close,Rect2(1026,37,98,36))
	_rule(_frame,Rect2(38,98,1084,1))
	# Left bookmarks.
	var nav := Panel.new()
	nav.add_theme_stylebox_override("panel",_style(Color("18231f"),Color("39473c"),7))
	_place(_frame,nav,Rect2(38,114,188,470))
	_label(nav,"行囊索引",17,GOLD,Rect2(14,14,160,25))
	for i in TITLES.size():
		_build_tab(nav,i)
	_label(nav,"每格代表一类物品",12,MUTED,Rect2(14,433,160,22))
	# Center inventory. Only one active grid, so items are larger and empty space is restrained.
	_category_title = _label(_frame,"全部物品",26,INK,Rect2(248,117,340,35))
	_category_caption = _label(_frame,"行囊一览",13,MUTED,Rect2(250,154,360,21))
	_count_label = _label(_frame,"",14,GOLD,Rect2(680,125,110,27))
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rule(_frame,Rect2(248,181,542,1))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.follow_focus = true
	_place(_frame,_scroll,Rect2(248,193,542,390))
	# 滚动条要看得见：火山篇一进料理页就是二十多格，只露三行，
	# 没有条就等于告诉玩家「下面没有了」。
	_scroll.get_v_scroll_bar().custom_minimum_size.x = 10
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation",8)
	_grid.add_theme_constant_override("v_separation",8)
	# 首尾各留 6px，滚动到底时最后一行不会被滚动条/边框硬切掉半个名字。
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.offset_top = 6
	_grid.offset_bottom = -6
	_scroll.add_child(_grid)
	_empty_label = _label(_frame,"这里还没有物品。",19,MUTED,Rect2(250,325,530,55))
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_empty_label.hide()
	# Right: inspection pedestal, metadata, and actions.
	var detail := Panel.new()
	detail.add_theme_stylebox_override("panel",_style(Color("d3bd93"),Color("a78b54"),8))
	_place(_frame,detail,Rect2(812,114,310,470))
	_make_surface(detail,Rect2(5,5,300,460),true)
	_label(detail,"物品鉴赏",15,Color("59412a"),Rect2(18,14,270,22))
	var ring := InspectArt.new()
	ring.accent = Color("9b753e")
	_place(detail,ring,Rect2(19,40,272,200))
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_art = TextureRect.new()
	_detail_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(detail,_detail_art,Rect2(48,47,214,190))
	_detail_coin_frame.atlas = GACHA_COIN_FRAMES
	_detail_coin_frame.filter_clip = true
	visibility_changed.connect(_update_coin_animation_processing)
	set_process(false)
	_rule(detail,Rect2(18,244,274,1),Color("aa8955"))
	_detail_title = _label(detail,"物品详情",24,Color("493525"),Rect2(18,254,274,62))
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_title.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_detail_meta = _label(detail,"旅途收藏",14,Color("87602d"),Rect2(18,313,274,24))
	_detail_caption = _label(detail,"物品用途",13,Color("785b35"),Rect2(18,343,274,20))
	_detail_text = Book.paragraph("请选择一件物品。",16,Color("4d3b29"))
	_place(detail,_detail_text,Rect2(18,374,274,59))
	_detail_text.clip_text = true
	_action = _button("",_activate,true)
	_place(detail,_action,Rect2(18,433,274,28))
	_secondary_action = _button("",_activate.bind("secondary_action"))
	_place(detail,_secondary_action,Rect2(160,433,132,28))
	# The detail is scrollable when the description is long (readable at every resolution).
	_detail_reader = ScrollContainer.new()
	var reader := _detail_reader
	reader.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	reader.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	reader.get_v_scroll_bar().custom_minimum_size.x = 8
	_place(detail,reader,Rect2(18,365,274,65))
	_detail_text.reparent(reader,false)
	_detail_text.clip_text = false
	_detail_text.custom_minimum_size.x = 254
	_detail_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Footer.
	_rule(_frame,Rect2(38,597,1084,1))
	_label(_frame,"点击查看物品   ·   滚轮翻阅行囊",13,MUTED,Rect2(42,605,560,24))
	_prep = _button("备餐 [R]",on_prep,true)
	_place(_frame,_prep,Rect2(866,603,112,30))
	_station = _button("料理试做",on_station)
	_place(_frame,_station,Rect2(990,603,132,30))

func _fit_frame() -> void:
	if not is_instance_valid(_frame): return
	var factor := clampf(minf((size.x-28)/DESIGN.x,(size.y-28)/DESIGN.y),0.25,1.2)
	_frame.scale = Vector2.ONE*factor
	_frame.position = (size-DESIGN*factor)*0.5

func _place(parent: Control,node: Control,rect: Rect2) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size

func _label(parent: Control,value: String,px: int,color: Color,rect: Rect2) -> Label:
	var label := Book.label(value,px,color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent,label,rect)
	return label

func _rule(parent: Control,rect: Rect2,color := Color("59634c")) -> void:
	var rule := ColorRect.new()
	rule.color = color
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent,rule,rect)

func _make_surface(parent: Control,rect: Rect2,paper: bool) -> void:
	var surface := ColorRect.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent,surface,rect)
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform bool paper = false;
float grain(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
 float n = grain(FRAGCOORD.xy)-0.5;
 float edge = min(min(UV.x,1.0-UV.x),min(UV.y,1.0-UV.y));
 float vignette = smoothstep(0.0,0.18,edge);
 float glow = max(0.0,1.0-length((UV-vec2(0.44,0.25))*vec2(1.2,1.0)));
 vec3 col;
 if(paper){col=mix(vec3(0.72,0.57,0.39),vec3(0.89,0.81,0.64),vignette);col+=n*0.045;}
 else{col=mix(vec3(0.055,0.095,0.081),vec3(0.125,0.180,0.145),glow);col+=n*0.023;}
 COLOR=vec4(col,1.0);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("paper",paper)
	surface.material = mat

func _texture(kind: String) -> Texture2D:
	if _icon_cache.has(kind): return _icon_cache[kind]
	var path := ICON_DIR + kind + ".png"
	var tex: Texture2D
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	elif FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null: tex = ImageTexture.create_from_image(img)
	else:
		# 火山篇的 7 样食材、4 道菜在 assets 里没有图：以前一律退回 ingredient.png，
		# 结果满屏同一个绿方块，玩家分不出哪道是哪道。缺图时按数据画一张。
		tex = _paint_icon(kind)
	_icon_cache[kind] = tex
	return tex


const ICON := 72

func _paint_icon(kind: String) -> Texture2D:
	var ss := 2
	var img := Image.create(ICON * ss, ICON * ss, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if kind == "spring_boots":
		for x in [23.0, 47.0]:
			_round_rect(img, x-8, 14, x+8, 37, 4, Color("49785c"))
			_round_rect(img, x-9, 13, x+9, 20, 3, Color("d5bb83"))
			_round_rect(img, x-9, 30, x+11, 42, 4, Color("7eaa70"))
			for y in [43.0, 47.0, 51.0]:
				_ellipse(img, x, y, 7, 2, Color("cda659"))
			_round_rect(img, x-10, 53, x+11, 58, 2, Color("6d5433"))
	elif kind == "clockwork_deer":
		_ellipse(img, 32, 46, 18, 10, Color("aa7545"))
		_round_rect(img, 42, 29, 52, 48, 4, Color("aa7545"))
		_ellipse(img, 51, 27, 10, 7, Color("caa16d"))
		_circle(img, 55, 26, 1.7, Color("392b24"))
		for x in [22.0, 39.0]:
			_rect(img, x-2, 50, x+2, 62, Color("715139"))
			_rect(img, x-4, 60, x+3, 64, Color("c7a359"))
		_rect(img, 45, 13, 48, 23, Color("c7a359"))
		_rect(img, 52, 10, 55, 21, Color("c7a359"))
		_rect(img, 40, 13, 48, 16, Color("c7a359"))
		_rect(img, 52, 13, 59, 16, Color("c7a359"))
		_round_rect(img, 23, 35, 42, 40, 3, Color("9b3d36"))
	elif FoodData.DISHES.has(kind):
		_paint_dish(img, kind)
	elif FoodData.INGREDIENTS.has(kind):
		_paint_ingredient(img, kind)
	else:
		return load(ICON_DIR + "ingredient.png") as Texture2D
	img.resize(ICON, ICON, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- 绘制基元
func _k(img: Image) -> float:
	return float(img.get_width()) / float(ICON)

func _circle(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	var k := _k(img)
	for y in range(int((cy - r) * k), int((cy + r) * k) + 1):
		for x in range(int((cx - r) * k), int((cx + r) * k) + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var dx := (float(x) + 0.5) / k - cx
			var dy := (float(y) + 0.5) / k - cy
			if dx * dx + dy * dy <= r * r:
				img.set_pixel(x, y, col)

func _ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	var k := _k(img)
	for y in range(int((cy - ry) * k), int((cy + ry) * k) + 1):
		for x in range(int((cx - rx) * k), int((cx + rx) * k) + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var dx := ((float(x) + 0.5) / k - cx) / rx
			var dy := ((float(y) + 0.5) / k - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				img.set_pixel(x, y, col)

func _rect(img: Image, x0: float, y0: float, x1: float, y1: float, col: Color) -> void:
	var k := _k(img)
	for y in range(int(y0 * k), int(y1 * k) + 1):
		for x in range(int(x0 * k), int(x1 * k) + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			img.set_pixel(x, y, col)

func _round_rect(img: Image, x0: float, y0: float, x1: float, y1: float, r: float, col: Color) -> void:
	var k := _k(img)
	for y in range(int(y0 * k), int(y1 * k) + 1):
		for x in range(int(x0 * k), int(x1 * k) + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var px := (float(x) + 0.5) / k
			var py := (float(y) + 0.5) / k
			var cx := clampf(px, x0 + r, x1 - r)
			var cy := clampf(py, y0 + r, y1 - r)
			var dx := px - cx
			var dy := py - cy
			if dx * dx + dy * dy <= r * r:
				img.set_pixel(x, y, col)

func _tri(img: Image, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	var k := _k(img)
	var lo := Vector2(minf(a.x, minf(b.x, c.x)), minf(a.y, minf(b.y, c.y)))
	var hi := Vector2(maxf(a.x, maxf(b.x, c.x)), maxf(a.y, maxf(b.y, c.y)))
	for y in range(int(lo.y * k), int(hi.y * k) + 1):
		for x in range(int(lo.x * k), int(hi.x * k) + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var p := Vector2((float(x) + 0.5) / k, (float(y) + 0.5) / k)
			var d1 := (b - a).cross(p - a)
			var d2 := (c - b).cross(p - b)
			var d3 := (a - c).cross(p - c)
			if (d1 >= 0.0 and d2 >= 0.0 and d3 >= 0.0) or (d1 <= 0.0 and d2 <= 0.0 and d3 <= 0.0):
				img.set_pixel(x, y, col)


# ---------------------------------------------------------------- 食材图
func _paint_ingredient(img: Image, id: String) -> void:
	var base := FoodData.ingredient_color(id)
	if base == Color(1, 1, 1) and not FoodData.INGREDIENTS.has(id):
		base = Color("c9a06a")
	var dark := base.darkened(0.34)
	var light := base.lightened(0.30)
	match id:
		"corn":
			_ellipse(img, 36, 34, 8.5, 19, base)
			for i in 6:
				_ellipse(img, 36 - 4 + (i % 2) * 5.0, 22 + i * 5.2, 2.1, 2.1, light)
			_tri(img, Vector2(28, 30), Vector2(15, 20), Vector2(28, 52), Color("6f9a44"))
			_tri(img, Vector2(44, 30), Vector2(57, 20), Vector2(44, 52), Color("5d8539"))
		"egg":
			_ellipse(img, 36, 37, 15, 19, Color("f6ead2"))
			_ellipse(img, 31, 31, 5.5, 8, Color("ffffff"))
			_ellipse(img, 36, 40, 15.5, 19.5, Color("d9c8a6"))
		"tomato":
			_circle(img, 36, 39, 16, base)
			_circle(img, 30, 33, 4.5, light)
			_rect(img, 34, 20, 38, 26, Color("5d7d3a"))
			_ellipse(img, 36, 24, 10, 3.6, Color("5d7d3a"))
		"potato":
			_ellipse(img, 36, 38, 18, 14.5, base)
			for p in [Vector2(30, 33), Vector2(42, 36), Vector2(34, 44), Vector2(44, 46)]:
				_circle(img, p.x, p.y, 1.8, dark)
		"rice":
			for i in 6:
				_ellipse(img, 26 + (i % 3) * 10.0, 31 + int(i / 3) * 13, 5.4, 3.4, Color("f7f0dd"))
		"cheese":
			_tri(img, Vector2(20, 50), Vector2(52, 50), Vector2(52, 22), base)
			_circle(img, 40, 42, 3.0, dark)
			_circle(img, 46, 36, 2.2, dark)
			_rect(img, 20, 49, 52, 51, dark)
		"sausage":
			_round_rect(img, 16, 30, 56, 46, 7, base)
			_circle(img, 16 + 1, 38, 4.5, base)
			_rect(img, 22, 31, 24, 45, dark)
			_rect(img, 48, 31, 50, 45, dark)
			_rect(img, 30, 32, 40, 34, light)
		"curry":
			_round_rect(img, 24, 18, 48, 54, 4, base)
			_rect(img, 24, 18, 48, 23, light)
			_rect(img, 24, 30, 48, 42, dark)
			_circle(img, 36, 36, 3.2, light)
		"bread":
			_round_rect(img, 18, 30, 54, 50, 9, base)
			_rect(img, 20, 34, 52, 40, light)
			for i in 3:
				_rect(img, 26 + i * 8, 26, 28 + i * 8, 34, dark)
		"berry":
			for p in [Vector2(29, 34), Vector2(43, 34), Vector2(36, 45), Vector2(30, 44), Vector2(42, 45)]:
				_circle(img, p.x, p.y, 6.6, base)
			_circle(img, 30, 30, 2.4, light)
			_ellipse(img, 36, 22, 9, 3.2, Color("5d7d3a"))
		"noodle":
			for i in 4:
				_round_rect(img, 20 + i * 8, 22, 26 + i * 8, 50, 3, base)
			_rect(img, 20, 33, 52, 36, dark)
			_rect(img, 20, 44, 52, 47, dark)
		"mutton":
			_round_rect(img, 18, 26, 54, 50, 12, base)
			_rect(img, 26, 32, 46, 34, light)
			_rect(img, 26, 42, 44, 44, light)
			_circle(img, 46, 28, 5, Color("efe3d2"))
		_:
			_round_rect(img, 20, 22, 52, 52, 9, base)
			_rect(img, 22, 28, 50, 31, light)


# ---------------------------------------------------------------- 料理图
const DISH_SHAPES := {
	"dish_kebab": "skewer", "dish_pizza": "wedge", "dish_corn_tortilla": "flat",
}

func _paint_dish(img: Image, id: String) -> void:
	var dish := FoodData.dish_color(id)
	var shape := String(DISH_SHAPES.get(id, "mound"))
	# 盘子：外圈深、盘沿亮、盘心按菜的底色压暗
	_circle(img, 36, 38, 31, Color("241d19"))
	_circle(img, 36, 38, 29, Color("3c332b"))
	_circle(img, 36, 38, 25, dish.darkened(0.55))
	_circle(img, 36, 38, 23, dish.darkened(0.42))
	match shape:
		"skewer":
			_rect(img, 20, 40, 52, 43, Color("8a6a44"))
			for i in 3:
				_round_rect(img, 24 + i * 9, 28 + i * 4, 34 + i * 9, 40 + i * 4, 3, dish)
				_circle(img, 29 + i * 9, 33 + i * 4, 1.6, dish.lightened(0.35))
		"wedge":
			_tri(img, Vector2(22, 50), Vector2(52, 50), Vector2(37, 22), dish)
			_tri(img, Vector2(22, 50), Vector2(52, 50), Vector2(37, 26), dish.lightened(0.12))
			for p in [Vector2(33, 42), Vector2(42, 44), Vector2(37, 36)]:
				_circle(img, p.x, p.y, 2.2, dish.darkened(0.4))
		"flat":
			_ellipse(img, 36, 38, 21, 14, dish)
			_ellipse(img, 33, 34, 12, 8, dish.lightened(0.16))
			_circle(img, 44, 42, 2.4, dish.darkened(0.35))
		"stack":
			_round_rect(img, 20, 44, 52, 50, 3, dish.darkened(0.28))
			_round_rect(img, 21, 36, 51, 43, 3, dish)
			_round_rect(img, 22, 28, 50, 35, 5, dish.lightened(0.18))
			_rect(img, 23, 42, 49, 44, Color("6f9a44"))
		"bowl":
			_circle(img, 36, 38, 20, dish)
			_circle(img, 36, 38, 12, dish.lightened(0.14))
			for i in 5:
				_circle(img, 28 + i * 4.0, 36 + (i % 2) * 4.0, 1.7, dish.darkened(0.3))
		_:
			_circle(img, 36, 40, 17, dish)
			_circle(img, 31, 34, 7.5, dish.lightened(0.18))
			for p in [Vector2(43, 42), Vector2(37, 47), Vector2(46, 34), Vector2(30, 44), Vector2(40, 36)]:
				_circle(img, p.x, p.y, 1.9, dish.darkened(0.32))


func _image(kind: String) -> TextureRect:
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture = _texture(kind)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art

func _build_tab(parent: Control,index: int) -> void:
	var button := Button.new()
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_place(parent,button,Rect2(8,52+index*70,172,60))
	_tab_buttons.append(button)
	button.pressed.connect(_switch_category.bind(index,true))
	_place(button,_image(TAB_ICONS[index]),Rect2(5,10,42,40))
	var title := _label(button,TITLES[index],17,INK,Rect2(49,7,115,25))
	_tab_titles.append(title)
	_label(button,CAPTIONS[index],11,MUTED,Rect2(50,33,110,19))
	var count := _label(button,"0",14,GOLD,Rect2(136,33,29,20))
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tab_counts.append(count)
	_style_tab(index,false)

func _style_tab(index: int,active: bool) -> void:
	var b := _tab_buttons[index]
	var accent: Color = ACCENTS[index]
	var s := _style(Color("344235") if active else Color("1b2722"),Color(accent,.88 if active else .13),5)
	s.border_width_left = 3 if active else 1
	b.add_theme_stylebox_override("normal",s)
	b.add_theme_stylebox_override("hover",_style(Color("3a4a39"),Color(accent,.75),5))
	b.add_theme_stylebox_override("pressed",_style(Color("43513e"),accent,5))
	b.add_theme_stylebox_override("focus",_style(Color("344235"),accent,5))
	_tab_titles[index].add_theme_color_override("font_color",accent if active else INK)

func update_items(groups: Array,coins: int,can_prep: bool,can_try: bool,_has_quests: bool,focus_category: int = -1) -> void:
	_coins.text = str(coins)
	_prep.visible = can_prep
	_station.visible = can_try
	_groups = []
	_entries.clear()
	var total := 0
	for i in 4:
		var items: Array = groups[i] if i<groups.size() else []
		_groups.append(items)
		total += items.size()
		_tab_counts[i+1].text = str(items.size())
		for entry in items:
			entry["category"] = "远程弹药" if entry.get("role", "") == "ammo" else TITLES[i+1]
			entry["category_index"] = i+1
			_entries[entry.key] = entry
	_tab_counts[0].text = str(total)
	if focus_category >= 0 and focus_category < 4:
		_category = focus_category+1
		_selected = ""
	elif _entries.has("tutorial_soup") and _entries["tutorial_soup"].action.is_valid():
		_category = 3
		_selected = "tutorial_soup"
	elif not _entries.has(_selected):
		_selected = ""
		_category = 0
	_switch_category(_category,false)
	if _selected == "tutorial_soup" and _action.visible and not _action.disabled:
		_action.grab_focus()
	elif focus_category >= 0 and _slots.has(_selected):
		_slots[_selected].grab_focus()

func _switch_category(index: int,reset: bool) -> void:
	_category = index
	if reset: _selected = ""
	for i in _tab_buttons.size(): _style_tab(i,i==index)
	_category_title.text = TITLES[index]
	_category_title.add_theme_color_override("font_color",ACCENTS[index])
	_category_caption.text = CAPTIONS[index]
	var items: Array = []
	if index==0:
		for group in _groups: items.append_array(group)
	else: items = _groups[index-1]
	# 料理页多一行「近身 2 · 远程 2 · 防护 4」：不用点进每一格就知道手上有什么角色。
	if index == 3:
		var role_counts := {}
		for entry in items:
			var role := String((entry as Dictionary).get("role",""))
			if not role.is_empty():
				role_counts[role] = int(role_counts.get(role,0)) + 1
		var parts := PackedStringArray()
		for pair in [["melee","近身"],["ammo","远程"],["guard","防护"],["supply","补给"]]:
			var n := int(role_counts.get(pair[0],0))
			if n > 0: parts.append("%s%d" % [pair[1],n])
		if not parts.is_empty():
			_category_caption.text = "%s · %s" % [CAPTIONS[3]," · ".join(parts)]
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_slots.clear()
	_count_label.text = "%d 种物品" % items.size()
	# 一屏三行；超过就明确写「可下翻」，免得玩家以为格子只有这些。
	if items.size() > COLUMNS * 3:
		_count_label.text = "%d 种 · 滚轮下翻" % items.size()
	_empty_label.visible = items.is_empty()
	# One item in one tile, no stacks of empty slots.
	for entry in items:
		var slot := _item_slot(entry,ACCENTS[int(entry.category_index)])
		_slots[entry.key] = slot
		_grid.add_child(slot)
	if not _slots.has(_selected): _selected = items[0].key if not items.is_empty() else ""
	_scroll.scroll_vertical = 0
	_select(_selected)

func _item_slot(entry: Dictionary,accent: Color) -> Button:
	var slot := Button.new()
	slot.name = entry.key
	slot.custom_minimum_size = SLOT_SIZE
	slot.clip_contents = true
	slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slot.toggle_mode = true
	slot.button_group = _group
	slot.tooltip_text = entry.title
	slot.add_theme_stylebox_override("normal",_style(Color("1d2b26"),Color(accent,.25),7))
	slot.add_theme_stylebox_override("hover",_style(Color("304035"),Color(accent,.86),7))
	var selected := _style(Color("354332"),accent,7)
	selected.set_border_width_all(2)
	slot.add_theme_stylebox_override("pressed",selected)
	slot.add_theme_stylebox_override("hover_pressed",selected)
	slot.add_theme_stylebox_override("focus",_style(Color(0,0,0,0),accent,7))
	slot.pressed.connect(_select.bind(entry.key))
	var art := _image(entry.icon)
	_place(slot,art,Rect2(10,9,105,91))
	var title := _label(slot,entry.get("short_title",entry.title),15,INK,Rect2(4,102,117,21))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size = Vector2(117,21)
	title.set_deferred("size",Vector2(117,21))
	var stripe := ColorRect.new()
	stripe.color = Color(accent,.76)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(slot,stripe,Rect2(6,9,2,20))
	var badge: String = entry.get("badge","")
	if not badge.is_empty():
		var count := Book.label(badge,12,accent.lightened(.20))
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var count_style := _style(Color("101c19"),Color(accent,.25),3)
		count_style.set_content_margin_all(3)
		count.add_theme_stylebox_override("normal",count_style)
		var w := minf(107,count.get_combined_minimum_size().x+4)
		_place(slot,count,Rect2(120-w,5,w,24))
	return slot

func _update_coin_animation_processing() -> void:
	set_process(is_visible_in_tree() and _detail_art.texture == _detail_coin_frame)

func _process(delta: float) -> void:
	_detail_coin_time = fposmod(_detail_coin_time + delta, GACHA_COIN_FRAME_ENDS.back())
	var frame_index := GACHA_COIN_FRAME_ENDS.bsearch(_detail_coin_time, false)
	var frame_origin := Vector2(frame_index % GACHA_COIN_COLUMNS, floori(float(frame_index) / GACHA_COIN_COLUMNS))
	var region := Rect2(frame_origin * GACHA_COIN_FRAME_SIZE, Vector2.ONE * GACHA_COIN_FRAME_SIZE)
	if _detail_coin_frame.region != region:
		_detail_coin_frame.region = region

func _select(key: String) -> void:
	_selected = key
	var entry: Dictionary = _entries.get(key,{})
	if _slots.has(key):
		_slots[key].set_pressed_no_signal(true)
		# 选中项可能在滚动区外（切分类、从任务卡跳进某件物品），顺手把它滚进视野
		_scroll.call_deferred("ensure_control_visible", _slots[key])
	_detail_title.text = entry.get("title","未选择物品")
	_detail_art.texture = _texture(entry.icon) if not entry.is_empty() else null
	if entry.get("icon") == "gacha_coin":
		_detail_coin_time = 0.0
		_detail_coin_frame.region = Rect2(Vector2.ZERO, Vector2.ONE * GACHA_COIN_FRAME_SIZE)
		_detail_art.texture = _detail_coin_frame
	_update_coin_animation_processing()
	_detail_meta.text = "%s   /   %s" % [entry.get("category",""),entry.get("badge","")] if not entry.is_empty() else "旅途收藏"
	_detail_text.text = entry.get("description","在旅途中取得的物品会收纳在行囊中。")
	_action.text = entry.get("action_label","")
	_action.visible = not _action.text.is_empty()
	_action.disabled = not entry.get("action",Callable()).is_valid()
	_secondary_action.text = entry.get("secondary_action_label", "")
	_secondary_action.visible = _action.visible and not _secondary_action.text.is_empty()
	_secondary_action.disabled = not entry.get("secondary_action", Callable()).is_valid()
	_action.size.x = 136.0 if _secondary_action.visible else 274.0
	_detail_reader.size.y = 65.0 if _action.visible else 92.0
	_detail_reader.scroll_vertical = 0
	if is_instance_valid(_detail_tween): _detail_tween.kill()
	_detail_art.modulate.a = 0.55
	_detail_tween = create_tween()
	_detail_tween.tween_property(_detail_art,"modulate:a",1.0,0.16)

func _activate(key := "action") -> void:
	var action: Callable = _entries.get(_selected,{}).get(key,Callable())
	if action.is_valid(): action.call()

func _button(caption: String,callback: Callable,primary := false) -> Button:
	var b := Button.new()
	b.text = caption
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_color_override("font_color",Color("f1dfb7"))
	b.add_theme_stylebox_override("normal",_style(Color("3d533e") if primary else Color("26352c"),Color("aa8e59"),5))
	b.add_theme_stylebox_override("hover",_style(Color("576449"),Color("f3d49a"),5))
	b.add_theme_stylebox_override("pressed",_style(Color("394b3a"),Color("e0bc79"),5))
	b.add_theme_stylebox_override("disabled",_style(Color("222b25"),Color("635c49"),5))
	b.add_theme_stylebox_override("focus",_style(Color("46583e"),Color("e5cd9d"),5))
	b.pressed.connect(callback)
	return b

func _style(bg: Color,border: Color,radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(0)
	return s

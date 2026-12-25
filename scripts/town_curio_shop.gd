extends Node3D
## Snow Night Curio Pawnshop: standalone display and trading counter.
const ART := "res://assets/town_props/curio/"
const Book := preload("res://scripts/book_ui.gd")
const StaffAmmoVisual := preload("res://scripts/staff_ammo_visual.gd")
const SHOP_CALL_PATH := "res://assets/Audio/Voice/Chestnut/shop_call.mp3"
const PRODUCTS := [
	{"id":"spring_boots","name":"弹簧蛙靴","price":25,"desc":"黄铜魔法弹簧。装备后高跳，并可在空中再跳一次。可在小镇与雪原探索。镇门上方有一个旧礼盒。","file":"spring_frog_boots.glb"},
	{"id":"clockwork_deer","name":"焦糖机械鹿","price":60,"desc":"木雕与黄铜结合的圣诞驯鹿。骑乘时可快速穿越雪地；接近山口烤炉时自动收回。摩天轮附近的旧路上有邮差遗落的行李。","file":"caramel_clockwork_deer.glb"},
]
const HEAT_PRODUCT := {"id": FoodData.HEAT_SHOT, "name": "热弹 ×%d" % RunState.HEAT_SHOT_PACK_SIZE, "price": RunState.HEAT_SHOT_PACK_PRICE, "desc": "以前飞行实验用的特殊燃料，能够产生大量蒸汽。可重复购买。"}
var _player: CharacterBody3D
var _prompt: Label3D
var _overlay: CanvasLayer
var _panel: Control
var _balance: Label
var _message: Label
var _rows: Array[Dictionary] = []
var _opened := false
var _old_mouse := Input.MOUSE_MODE_CAPTURED
var _body: StaticBody3D
var _shop_call: AudioStreamPlayer3D
var _call_suppressed := false
const CALL_RADIUS := 13.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_model("snow_night_curio_shop.glb", Vector3.ZERO)
	_model("chestnut_shopkeeper.glb", Vector3(2.1, 0.78, 2.08))
	_setup_shop_call()
	_model("spring_frog_boots.glb", Vector3(4.45, 1.82, 3.12), 0.64)
	_model("caramel_clockwork_deer.glb", Vector3(9.35, 0.76, -1.45), 0.78)
	_display_heat_shots()
	_label("雪夜奇物当铺", Vector3(2.1, 4.42, 4.15), 0.0085)
	_label("弹簧蛙靴 · 25金币", Vector3(4.45, 1.61, 3.79), 0.0038)
	_label("焦糖机械鹿 · 60金币", Vector3(9.35, 0.90, 0.45), 0.0044)
	_prompt = _label("F · 和栗子店主交易", Vector3(2.1, 2.65, 4.25), 0.0067, true)
	_prompt.hide()
	_body = StaticBody3D.new()
	_body.name = "CurioSimpleCollisions"
	add_child(_body)
	_box(Vector3(0, 0.16, 0), Vector3(12.5, 0.32, 8.2))
	_box(Vector3(0, 2.2, -3.6), Vector3(11.6, 3.9, 0.34))
	for x in [-5.75, 5.75]:
		_box(Vector3(x, 2.2, 0), Vector3(0.34, 3.9, 7.1))
	_box(Vector3(-3.75, 2.2, 3.55), Vector3(4.0, 3.9, 0.34))
	_box(Vector3(2.05, 0.95, 3.1), Vector3(6.7, 1.38, 1.03))
	_box(Vector3(2.05, 1.69, 3.1), Vector3(6.92, 0.22, 1.29))
	for j in range(3):
		_box(Vector3(0, 0.12 - j * 0.04, 4.25 + j * 0.57), Vector3(12.5, 0.18, 0.52))
	for x in [-9.35, 9.35]:
		_box(Vector3(x, 0.18, -1.25), Vector3(5.2, 0.36, 4.7))
		_box(Vector3(x, 0.51, -1.45), Vector3(3.5, 0.28, 2.45))
		for dx in [-2.33, 2.33]:
			for dz in [-1.95, 1.95]:
				_box(Vector3(x + dx, 1.7, -1.25 + dz), Vector3(0.29, 2.95, 0.29))
	_light(Vector3(-2, 3.4, 4.3), 0.72, 5.5)
	_light(Vector3(4.8, 3.4, 4.3), 0.68, 5.5)
	_light(Vector3(2.1, 3.2, 1.7), 0.92, 4.5)

func _display_heat_shots() -> void:
	# 展示与法杖装填相同的热弹外观，不生成可拾取的战斗弹药。
	for i in range(5):
		var shot := StaffAmmoVisual.new()
		add_child(shot)
		shot.show_ammo(FoodData.HEAT_SHOT, 0.2)
		shot.position = Vector3(3.05 + float(i % 3) * 0.24, 1.93, 3.04 + floorf(float(i) / 3.0) * 0.24)
		shot.scale = Vector3.ONE * 1.4
	_label("热弹 ×5 · 5金币", Vector3(3.28, 1.61, 3.79), 0.0032)


func _setup_shop_call() -> void:
	var source := load(SHOP_CALL_PATH) as AudioStreamMP3
	if source == null:
		return
	var stream := source.duplicate() as AudioStreamMP3
	stream.loop = true
	_shop_call = AudioStreamPlayer3D.new()
	_shop_call.name = "ChestnutShopCall"
	_shop_call.stream = stream
	_shop_call.position = Vector3(2.1, 2.0, 2.08)
	_shop_call.bus = &"SFX"
	_shop_call.volume_db = 2.0
	_shop_call.unit_size = 12.0
	_shop_call.max_distance = 24.0
	_shop_call.attenuation_filter_db = -4.0
	_shop_call.process_mode = Node.PROCESS_MODE_PAUSABLE
	_shop_call.autoplay = false
	add_child(_shop_call)

func _model(file: String, at: Vector3, factor := 1.0, yaw_degrees := 0.0) -> void:
	var resource := load(ART + file) as PackedScene
	if resource == null:
		push_error("Missing curio asset: " + file)
		return
	var item := resource.instantiate() as Node3D
	item.position = at
	item.rotation_degrees.y = yaw_degrees
	item.scale = Vector3.ONE * factor
	add_child(item)

func _box(at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var node := CollisionShape3D.new()
	node.position = at
	node.shape = shape
	_body.add_child(node)

func _light(at: Vector3, energy: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = Color("ffbf72")
	light.light_energy = energy
	light.omni_range = radius
	light.shadow_enabled = false
	add_child(light)

func _label(value: String, at: Vector3, pixel: float, billboarded := false) -> Label3D:
	var sign := Label3D.new()
	sign.text = value
	sign.position = at
	sign.font_size = 48
	sign.pixel_size = pixel
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC"])
	sign.font = font
	sign.modulate = Color("ffe1a6")
	sign.outline_modulate = Color("38241b")
	sign.outline_size = 5
	sign.visibility_range_end = 40.0
	if billboarded:
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(sign)
	return sign

func _near() -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if _player == null or not _player.is_physics_processing() or _player.health <= 0.0 or _player.has_meta("steam_pan_trial"):
		return false
	var p := to_local(_player.global_position)
	return p.x > -1.5 and p.x < 5.7 and p.z > 3.8 and p.z < 7.0 and absf(p.y) < 1.7

func _process(_dt: float) -> void:
	var near_counter := _near()
	_prompt.visible = not _opened and not get_tree().paused and near_counter
	if not is_instance_valid(_shop_call) or get_tree().paused:
		return
	var nearby := is_instance_valid(_player) and _player.global_position.distance_to(_shop_call.global_position) <= CALL_RADIUS
	if not nearby:
		_call_suppressed = false
		if _shop_call.playing:
			_shop_call.stop()
	elif not _opened and not _call_suppressed and not _shop_call.playing:
		_shop_call.play()

func _input(event: InputEvent) -> void:
	if _opened:
		if event.is_action_pressed("ui_cancel") or (event.is_action_pressed("interact") and not event.is_echo()):
			_close()
			get_viewport().set_input_as_handled()
		return
	if not get_tree().paused and event.is_action_pressed("interact") and not event.is_echo() and _near():
		_open()
		get_viewport().set_input_as_handled()

func _open() -> void:
	if _overlay == null:
		_build_ui()
	_opened = true
	_call_suppressed = true
	if is_instance_valid(_shop_call):
		_shop_call.stop()
	_old_mouse = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_message.text = "栗子：「这是以前飞行实验用的特殊燃料，能够产生大量蒸汽。不过现在用它的人已经不多了。」"
	_refresh()
	_panel.show()

func _close() -> void:
	if not _opened:
		return
	_opened = false
	_panel.hide()
	get_tree().paused = false
	Input.mouse_mode = _old_mouse

func _build_ui() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 76
	add_child(_overlay)
	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(_panel)
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.035, 0.032, 0.83)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 840.0
	card.add_theme_stylebox_override("panel", Book.style(Color("192d29"), Color("c6a269"), 22))
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	var heading := Book.label("雪夜奇物当铺", 34, Book.GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	column.add_child(Book.rule())
	_balance = Book.label("", 20, Book.GOLD)
	column.add_child(_balance)
	for data: Dictionary in PRODUCTS + [HEAT_PRODUCT]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		column.add_child(row)
		var detail := VBoxContainer.new()
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail.custom_minimum_size.x = 490.0
		row.add_child(detail)
		detail.add_child(Book.label(str(data.name), 24))
		detail.add_child(Book.paragraph(str(data.desc), 16))
		var buy := Book.button("")
		buy.custom_minimum_size.x = 130
		buy.pressed.connect(_buy.bind(data))
		row.add_child(buy)
		if data.id == FoodData.HEAT_SHOT:
			var stock := Book.label("", 18, Book.MUTED)
			stock.custom_minimum_size.x = 130
			stock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			stock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(stock)
			_rows.append({"data":data, "buy":buy, "stock":stock})
		else:
			var sell := Book.button("", false)
			sell.custom_minimum_size.x = 130
			sell.pressed.connect(_sell.bind(data))
			row.add_child(sell)
			_rows.append({"data":data, "buy":buy, "sell":sell})
		column.add_child(Book.rule())
	_message = Book.label("", 18)
	column.add_child(_message)
	var controls := Book.label("Tab → 装备 · Z 蛙靴 / X 机械鹿 · Space 跳跃", 17, Book.MUTED)
	column.add_child(controls)
	var close := Book.button("离开当铺", false)
	close.pressed.connect(_close)
	column.add_child(close)
	_panel.hide()

func _refresh() -> void:
	_balance.text = "钱袋 · %d 金币" % RunState.coins
	for row in _rows:
		var data: Dictionary = row.data
		if data.id == FoodData.HEAT_SHOT:
			row.buy.text = "购买 · %d" % int(data.price)
			row.buy.disabled = RunState.coins < int(data.price)
			row.stock.text = "背包 ×%d" % RunState.cooking_inventory.dish_count(FoodData.HEAT_SHOT)
			continue
		var owned: bool = RunState.curio_owned.has(str(data.id))
		var equipped: bool = is_instance_valid(_player) and _player.get("_curio_mode") == str(data.id)
		row.buy.text = ("收回" if equipped else ("穿戴" if data.id == "spring_boots" else "骑乘")) if owned else "购买 · %d" % int(data.price)
		row.buy.disabled = not owned and RunState.coins < int(data.price)
		row.sell.text = "回收 · %d" % int(int(data.price) / 2.0)
		row.sell.disabled = not owned

func _buy(data: Dictionary) -> void:
	if data.id == FoodData.HEAT_SHOT:
		if RunState.has_item("_dounai_cook_pending") or RunState.needs_dounai_town_shuttle():
			_message.text = "先完成豆奶的首次料理，乘她的雪橇来到小镇吧！"
			return
		var first_purchase := RunState.windward_stage == 1
		if RunState.buy_heat_shot_pack():
			_message.text = ("栗子：「旧试飞设备还在迎风试飞高台，去看看吧！」 热弹 +%d" if first_purchase else "热弹 +%d · Tab 打开背包，装填到法杖。") % RunState.HEAT_SHOT_PACK_SIZE
		else:
			_message.text = "金币不足或交易未完成。"
		_refresh()
		return
	if RunState.curio_owned.has(str(data.id)):
		_close()
		if is_instance_valid(_player) and _player.has_method("use_curio"):
			_player.use_curio(str(data.id))
		return
	if RunState.trade_curio(str(data.id), int(data.price), true):
		_message.text = "成交！已放入背包的装备栏，可直接点击%s。" % ("穿戴" if data.id == "spring_boots" else "骑乘")
	else:
		_message.text = "这次没有完成交易。"
	_refresh()

func _sell(data: Dictionary) -> void:
	if RunState.trade_curio(str(data.id), int(data.price), false):
		_message.text = "栗子：「交给我吧，它还能找到下一位主人。」"
	else:
		_message.text = "这次没有完成交易。"
	_refresh()

func _exit_tree() -> void:
	if _opened:
		get_tree().paused = false

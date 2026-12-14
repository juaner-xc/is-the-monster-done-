extends Node3D
## 店铺使用原有圣诞屋的立面，礼物送给地图中实际住户。

const PRICE := 10
const HOUSE := "OpenableHouse_bbea186d"
const RECIPIENT_HOUSE := "OpenableHouse_a01b35b0"
const ART := "res://assets/town_props/leave_light/"
const Book := preload("res://scripts/book_ui.gd")

var _player: CharacterBody3D
var _prompt: Label3D
var _overlay: CanvasLayer
var _panel: Control
var _balance: Label
var _message: Label
var _buy: Button
var _window: StandardMaterial3D
var _gift_window: MeshInstance3D
var _wreath: Node3D
var _parcel: Node3D
var _lantern: Node3D
var _warm_light: OmniLight3D
var _opened := false
var _previous_mouse := Input.MOUSE_MODE_CAPTURED


func setup(town: Node3D) -> void:
	var owner := town.get_node(HOUSE)
	var recipient := town.get_node(RECIPIENT_HOUSE)
	var out: Vector3 = owner.door_outward()
	position = town.to_local(owner.door_position() + out * 3.8 - owner.door_horiz() * 4.5)
	rotation.y = atan2(out.x, out.z) - town.global_rotation.y
	_build_store()
	_build_recipient(recipient)
	_sync_gift()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _model(parent: Node3D, file: String, at: Vector3) -> Node3D:
	var resource := load(ART + file) as PackedScene
	var item := resource.instantiate() as Node3D
	item.position = at
	parent.add_child(item)
	for mesh: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return item


func _label3d(parent: Node3D, value: String, at: Vector3, pixel: float, billboarded := false) -> Label3D:
	var sign := Label3D.new()
	sign.text = value
	sign.position = at
	sign.font_size = 44
	sign.pixel_size = pixel
	sign.font = ThemeDB.fallback_font
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	sign.font = font
	sign.modulate = Color("ffe6b1")
	sign.outline_modulate = Color("301c11")
	sign.outline_size = 6
	sign.visibility_range_end = 28.0
	if billboarded:
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(sign)
	return sign


func _build_store() -> void:
	_model(self, "merchant_stall.glb", Vector3.ZERO)
	_label3d(self, "留灯杂货铺", Vector3(0, 2.90, 0.48), 0.0058)
	_prompt = _label3d(self, "F · 为居民选一份礼物", Vector3(0, 1.65, 0.94), 0.0068, true)
	_prompt.hide()
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.85, 1.1, 1.04)
	collision.shape = shape
	collision.position.y = 0.55
	body.add_child(collision)
	add_child(body)


func _build_recipient(door: Node3D) -> void:
	var decor := Node3D.new()
	decor.name = "LeaveLightGiftDecor"
	door.add_child(decor)
	var center: Vector3 = door.to_local(door.door_position())
	var out: Vector3 = door.global_basis.inverse() * door.door_outward()
	decor.position = center + out * 0.30
	decor.rotation.y = atan2(out.x, out.z)

	# Place the inset glazed window on the actual gingerbread facade.
	var window := MeshInstance3D.new()
	window.name = "WindowOfTeaPot"
	var glass := QuadMesh.new()
	glass.size = Vector2(1.50, 1.12)
	window.mesh = glass
	window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_window = StandardMaterial3D.new()
	_window.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_window.alpha_scissor_threshold = 0.5
	_window.roughness = 0.6
	window.material_override = _window
	_gift_window = window
	window.position = Vector3(4.75, 1.61, 0.07)
	decor.add_child(window)

	_wreath = _model(decor, "door_wreath.glb", Vector3(0, 1.45, 0.10))
	# Attach the wreath to a sliding leaf rather than leave it suspended in an open doorway.
	if door._sliders.size() > 0:
		var leaf: Node3D = door._sliders[0]
		_wreath.position.x = 0.0
		_wreath.reparent(leaf, true)
	_parcel = _model(decor, "gift_parcel.glb", Vector3(-1.70, 0.08, 0.65))
	_lantern = _model(decor, "window_lantern.glb", Vector3(4.75, 0.98, 0.24))
	_warm_light = OmniLight3D.new()
	_warm_light.position = Vector3(4.75, 1.61, 0.65)
	_warm_light.light_color = Color("ffb861")
	_warm_light.light_energy = 0.95
	_warm_light.omni_range = 4.0
	decor.add_child(_warm_light)


func _sync_gift() -> void:
	var delivered := RunState.town_leave_light_gift
	_gift_window.visible = delivered
	_window.albedo_texture = load(ART + "window_square_lit.png") as Texture2D
	_window.emission_enabled = delivered
	_window.emission = Color("ffd19a")
	_window.emission_texture = _window.albedo_texture
	_window.emission_energy_multiplier = 0.7
	_wreath.visible = delivered
	_parcel.visible = delivered
	_lantern.visible = delivered
	_warm_light.visible = delivered


func _near_counter() -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if _player == null or not _player.is_physics_processing() or _player.health <= 0.0:
		return false
	var at := to_local(_player.global_position)
	return absf(at.x) < 2.0 and at.z > 0.62 and at.z < 3.05 and absf(at.y) < 1.5


func _process(_delta: float) -> void:
	if is_instance_valid(_prompt):
		_prompt.visible = not _opened and not get_tree().paused and _near_counter()


func _input(event: InputEvent) -> void:
	if _opened:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
			_close()
			get_viewport().set_input_as_handled()
		return
	if not get_tree().paused and event.is_action_pressed("interact") and not event.is_echo() and _near_counter():
		_open()
		get_viewport().set_input_as_handled()


func _open() -> void:
	if not is_instance_valid(_overlay):
		_build_ui()
	_opened = true
	_previous_mouse = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_ui()
	_panel.show()


func _close() -> void:
	if not _opened:
		return
	_opened = false
	_panel.hide()
	get_tree().paused = false
	Input.mouse_mode = _previous_mouse


func _build_ui() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 76
	add_child(_overlay)
	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(_panel)
	var shade := ColorRect.new()
	shade.color = Color(0.035, 0.025, 0.025, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 480.0
	card.add_theme_stylebox_override("panel", Book.style(Color("192d29"), Color("c6a269"), 30))
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	card.add_child(column)
	var title := Book.label("留灯杂货铺", 34, Book.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(Book.rule())
	_balance = Book.label("", 20)
	column.add_child(_balance)
	var description := Book.paragraph("茶壶今年没有准备圣诞礼物。如果你愿意，店里会替他送去一枚花环和一份礼物。", 21)
	description.custom_minimum_size.x = 392.0
	column.add_child(description)
	_message = Book.paragraph("", 20, Book.GOLD)
	_message.custom_minimum_size.x = 392.0
	column.add_child(_message)
	_buy = Book.button("赠送圣诞礼物 · 10 金币")
	_buy.pressed.connect(_buy_gift)
	column.add_child(_buy)
	var back := Book.button("离开杂货铺", false)
	back.pressed.connect(_close)
	column.add_child(back)
	_panel.hide()


func _refresh_ui() -> void:
	_balance.text = "钱包 · %d 金币" % RunState.coins
	_buy.disabled = RunState.town_leave_light_gift or RunState.coins < PRICE
	if RunState.town_leave_light_gift:
		_message.text = "礼物已经送到。去茶壶和黑麦的家看看吧。"
	elif RunState.coins < PRICE:
		_message.text = "还差 %d 枚金币。" % (PRICE - RunState.coins)
	else:
		_message.text = "礼物会送到镇西侧风车附近的姜饼屋。"


func _buy_gift() -> void:
	if not RunState.buy_town_leave_light_gift():
		_refresh_ui()
		return
	_sync_gift()
	_refresh_ui()
	_message.text = "多谢你。茶壶家的窗已经亮了。"


func _exit_tree() -> void:
	if _opened:
		get_tree().paused = false


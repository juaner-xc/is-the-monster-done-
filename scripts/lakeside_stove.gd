extends Node3D

const StoveSfx := preload("res://scripts/ui_sfx.gd")
const REACH := 2.2
const WOODS_OFFSET := Vector3(-8.0, 0.0, -8.5)

var _game
var _wood: Node3D
var _fire: Node3D
var _prompt: Label3D
var _light: OmniLight3D
var _flicker := 0.0


func setup(game, lake: WaterZone, fish_position: Vector3) -> void:
	_game = game
	var shore_direction := fish_position - lake.center
	shore_direction.y = 0.0
	# Keep the stove on dry land, beyond the fish's interaction range.
	global_position = fish_position + shore_direction.normalized() * 9.9
	global_position.y = 0.0
	var streamer := get_parent().get_node_or_null("TreeStreamer")
	if streamer != null:
		var reserved: Array = streamer.no_spawn_zones
		for point in [global_position, global_position + WOODS_OFFSET]:
			reserved.append(Vector3(point.x, point.z, 3.3))
	_build_stove()
	_wood = Node3D.new()
	_wood.name = "WoodlandFirewood"
	_wood.position = WOODS_OFFSET
	_wood.rotation.y = -0.45
	add_child(_wood)
	_build_logs(_wood, Vector3(0.0, 0.12, 0.0), 1.0)
	_prompt = Label3D.new()
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.font_size = 34
	_prompt.pixel_size = 0.007
	_prompt.outline_size = 7
	_prompt.outline_modulate = Color("261e16")
	_prompt.modulate = Color("ffe5ad")
	_prompt.hide()
	add_child(_prompt)
	_sync_props()


func _process(delta: float) -> void:
	var target := _nearby_target()
	_prompt.visible = target != null
	if target == _wood:
		_prompt.position = WOODS_OFFSET + Vector3.UP * 0.78
		_prompt.text = "F  拾取干柴"
	elif target == self:
		_prompt.position = Vector3.UP * 1.52
		_prompt.text = _stove_prompt()
	if _fire.visible:
		_flicker += delta
		_fire.scale.y = 1.0 + sin(_flicker * 11.0) * 0.08
		_light.light_energy = 1.15 + sin(_flicker * 7.0) * 0.12


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or event.is_echo():
		return
	var target := _nearby_target()
	if target == null:
		return
	get_viewport().set_input_as_handled()
	if target == _wood:
		_pick_up_wood()
		return
	if not RunState.has_item(RunState.LAKESIDE_STOVE_LIT):
		_light_stove()
	elif RunState.magic_recipe_received or RunState.snow_pass_recipe_taught:
		_game.open_recipe_cook(true)
	else:
		_game.hud.show_notice("先到冰堡找豆奶拿到旧食谱，就能回来备餐。")


func _nearby_target() -> Node3D:
	if not _game.can_use_snow_side_activity() or _game.player.has_meta("opening_combat"):
		return null
	var at: Vector3 = _game.player.global_position
	if _wood.visible and at.distance_to(_wood.global_position) <= REACH:
		return _wood
	if at.distance_to(global_position) <= REACH:
		return self
	return null


func _stove_prompt() -> String:
	if RunState.has_item(RunState.LAKESIDE_STOVE_LIT):
		return "湖边旧灶台\nF  制作料理" if RunState.magic_recipe_received or RunState.snow_pass_recipe_taught else "湖边旧灶台\n需要旧食谱"
	if RunState.has_item(RunState.LAKESIDE_FIREWOOD):
		return "湖边旧灶台\nF  放入柴火"
	return "湖边旧灶台\nF  查看 · 需要柴火"


func _pick_up_wood() -> void:
	RunState.give_item(RunState.LAKESIDE_FIREWOOD)
	if RunState.save_progress() != OK:
		RunState.take_item(RunState.LAKESIDE_FIREWOOD)
		_game.hud.show_notice("拾取进度保存失败，按 F 重试。")
		return
	_sync_props()
	StoveSfx.play_pickup(self)
	_game.hud.show_notice("干柴 ×1 · 回旧灶台按 F 放入柴火")


func _light_stove() -> void:
	if not RunState.take_item(RunState.LAKESIDE_FIREWOOD):
		_game.hud.show_notice("往远离湖水的方向走，几棵树旁边有一捆干柴。")
		return
	RunState.give_item(RunState.LAKESIDE_STOVE_LIT)
	if RunState.save_progress() != OK:
		RunState.take_item(RunState.LAKESIDE_STOVE_LIT)
		RunState.give_item(RunState.LAKESIDE_FIREWOOD)
		_game.hud.show_notice("点火进度保存失败，按 F 重试。")
		return
	_sync_props()
	_game.hud.show_notice("旧灶台点着了 · 有食谱时按 F 制作料理")


func _sync_props() -> void:
	var lit := RunState.has_item(RunState.LAKESIDE_STOVE_LIT)
	_fire.visible = lit
	_light.visible = lit
	_wood.visible = not lit and not RunState.has_item(RunState.LAKESIDE_FIREWOOD)


func _build_stove() -> void:
	var iron := Color("33302b")
	var masonry := [Color("626160"), Color("777470"), Color("56595a")]
	_block(self, Vector3(0, 0.09, 0), Vector3(1.55, 0.18, 1.11), masonry[2])
	for row in 3:
		var y := 0.26 + row * 0.17
		for side in [-1, 1]:
			var z := 0.25 if row % 2 == 0 else 0.19
			_block(self, Vector3(side * 0.60, y, z), Vector3(0.30, 0.16, 0.43), masonry[(row + side + 3) % 3])
			_block(self, Vector3(side * 0.60, y, -0.18), Vector3(0.30, 0.16, 0.40), masonry[(row + 1) % 3])
		_block(self, Vector3(0, y, -0.40), Vector3(0.92, 0.16, 0.25), masonry[row])
	_block(self, Vector3(0, 0.72, 0), Vector3(1.52, 0.17, 1.08), iron)
	_block(self, Vector3(0, 0.81, 0.01), Vector3(1.38, 0.035, 0.95), Color("514940"))
	_block(self, Vector3(0, 0.29, 0.08), Vector3(0.78, 0.15, 0.65), Color("352d28"))

	var pot := CylinderMesh.new()
	pot.top_radius = 0.36
	pot.bottom_radius = 0.25
	pot.height = 0.30
	_mesh(self, pot, Vector3(0, 0.97, -0.03), iron)
	var lid := CylinderMesh.new()
	lid.top_radius = 0.24
	lid.bottom_radius = 0.37
	lid.height = 0.055
	_mesh(self, lid, Vector3(0, 1.13, -0.03), Color("514940"))
	_block(self, Vector3(0, 1.19, -0.03), Vector3(0.16, 0.07, 0.09), iron)
	for side in [-1, 1]:
		_block(self, Vector3(side * 0.39, 1.03, -0.03), Vector3(0.18, 0.055, 0.17), iron)
		_block(self, Vector3(side * 0.68, 0.824, -0.19), Vector3(0.13, 0.045, 0.46), Color("ccdce4"))

	var body := StaticBody3D.new()
	body.name = "StoveCollision"
	add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.52, 1.26, 1.10)
	collision.shape = shape
	collision.position.y = 0.63
	body.add_child(collision)

	_fire = Node3D.new()
	_fire.position = Vector3(0, 0.37, 0.21)
	add_child(_fire)
	_build_logs(_fire, Vector3.ZERO, 0.47)
	for index in 3:
		var flame := SphereMesh.new()
		flame.radius = 0.12
		flame.height = 0.23 + (0.10 if index == 1 else 0.0)
		flame.radial_segments = 10
		flame.rings = 5
		var flick := _mesh(_fire, flame, Vector3((index - 1) * 0.15, 0.14, -0.035), Color("ff9b38"))
		var material := flick.material_override as StandardMaterial3D
		material.emission_enabled = true
		material.emission = Color("ff701d")
		flick.rotation.z = (index - 1) * -0.23
		flick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.56, 0.62)
	_light.light_color = Color("ffb36c")
	_light.omni_range = 3.0
	add_child(_light)


func _build_logs(parent: Node3D, base: Vector3, size_factor: float) -> void:
	for index in 3:
		var log_root := Node3D.new()
		log_root.position = base + Vector3((index - 1) * 0.23, 0.11 if index == 1 else 0.0, 0) * size_factor
		log_root.rotation = Vector3(PI * 0.5, (index - 1) * 0.13, 0.0)
		log_root.scale = Vector3.ONE * size_factor
		parent.add_child(log_root)
		var bark := CylinderMesh.new()
		bark.top_radius = 0.098
		bark.bottom_radius = 0.118
		bark.height = 0.69 + 0.05 * index
		bark.radial_segments = 8
		_mesh(log_root, bark, Vector3.ZERO, Color("5e3e2d"))
		for end in [-1, 1]:
			var cut := CylinderMesh.new()
			cut.top_radius = 0.077
			cut.bottom_radius = 0.077
			cut.height = 0.013
			cut.radial_segments = 8
			_mesh(log_root, cut, Vector3(0, end * bark.height * 0.5, 0), Color("c49b6a"))


func _block(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	_mesh(parent, box, at, color)


func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part

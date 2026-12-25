extends TextureRect

const FALLBACK_ICON := preload("res://assets/ui/inventory_icons/ingredient.png")


func show_model(path: String, camera_height := 1.55, yaw := 0.35) -> void:
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = MOUSE_FILTER_IGNORE
	var scene := load(path) as PackedScene if not path.is_empty() else null
	if scene == null:
		texture = FALLBACK_ICON
		return
	_show_preview(scene.instantiate(), camera_height, yaw)


func show_ingredient(id: String, path: String) -> void:
	if not path.is_empty() or not FoodData.volcano_ingredient_ids().has(id):
		show_model(path)
		return
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = MOUSE_FILTER_IGNORE
	var source := CaveIngredient.new()
	source.ingredient_id = id
	source._build_visual()
	_show_preview(source, 1.55, 0.35)


func _show_preview(model: Node, camera_height: float, yaw: float) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(256, 256)
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_2X
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(0, camera_height, 5)
	camera.rotation.x = -atan(camera_height / 5.0)
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("f5f0ff")
	environment.ambient_light_energy = 0.72
	camera.environment = environment
	view.add_child(camera)
	camera.make_current()
	var light := DirectionalLight3D.new()
	light.light_color = Color("fff4dc")
	light.light_energy = 1.1
	light.rotation_degrees = Vector3(-48, -28, 0)
	view.add_child(light)

	var display := Node3D.new()
	view.add_child(display)
	_copy_meshes(model, Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO), display)
	model.free()
	if display.get_child_count() == 0:
		view.queue_free()
		texture = FALLBACK_ICON
		return
	_frame(display, camera)
	texture = view.get_texture()


func _copy_meshes(node: Node, parent_transform: Transform3D, display: Node3D) -> void:
	var pose := parent_transform
	if node is Node3D:
		pose *= node.transform
	if node is MeshInstance3D and node.mesh != null:
		var preview := MeshInstance3D.new()
		preview.mesh = node.mesh
		preview.transform = pose
		preview.material_override = node.material_override
		preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for index in node.mesh.get_surface_count():
			preview.set_surface_override_material(index, node.get_surface_override_material(index))
		display.add_child(preview)
	for child in node.get_children():
		_copy_meshes(child, pose, display)


func _frame(display: Node3D, camera: Camera3D) -> void:
	var view_basis := camera.basis.inverse()
	var bounds := AABB()
	var first := true
	for child in display.get_children():
		var mesh := child as MeshInstance3D
		var projected := Transform3D(view_basis, Vector3.ZERO) * mesh.transform * mesh.get_aabb()
		bounds = projected if first else bounds.merge(projected)
		first = false
	var dimension := maxf(maxf(bounds.size.x, bounds.size.y), 0.001)
	var scale_factor := 1.25 / dimension
	display.scale = Vector3.ONE * scale_factor
	display.position = -(camera.basis * bounds.get_center()) * scale_factor
	camera.size = 1.55

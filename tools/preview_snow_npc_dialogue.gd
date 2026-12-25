extends SceneTree
const SnowPanel = preload("res://scripts/snow_dialogue_panel.gd")
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280, 720)
	var background := TextureRect.new()
	var path := ProjectSettings.globalize_path("res://").path_join("../../design_preview/gacha_at_town_gate.png").simplify_path()
	var shot := Image.load_from_file(path)
	if not shot.is_empty():
		background.texture = ImageTexture.create_from_image(shot)
	root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var panel := SnowPanel.new()
	root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	panel.add_child(column)
	var speaker := Label.new()
	speaker.text = "豆奶"
	SnowPanel.decorate_name(speaker)
	column.add_child(speaker)
	var body := Label.new()
	body.text = "原来如此！我叫豆奶！\n不介意的话，先进来坐坐吧！我有旧运输路线图。"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	SnowPanel.decorate_text(body)
	column.add_child(body)
	var hint := Label.new()
	hint.text = "[ F / Enter ]  继续"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_color_override("font_color", SnowPanel.HINT)
	hint.add_theme_font_size_override("font_size", 15)
	column.add_child(hint)
	panel.size = Vector2(640, 160)
	await process_frame
	await process_frame
	panel.size = Vector2(640, 0)
	await process_frame
	panel.position = Vector2((1280-panel.size.x)*0.5, 720-panel.size.y-24).round()
	await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image()
	result.save_png(ProjectSettings.globalize_path("res://").path_join("../../design_preview/snow_npc_dialogue_dark_restored.png").simplify_path())
	if "--capture-only" in OS.get_cmdline_user_args():
		quit()

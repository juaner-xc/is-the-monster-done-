extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	root.size = Vector2i(1280,720)
	var backdrop := ColorRect.new()
	backdrop.color = Color("78929d")
	root.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var hint = load("res://scripts/milkfish_hint.gd").new()
	layer.add_child(hint)
	hint.show_hint("金币系统已解锁","哦？你找到金币啦！它是这里通用的货币，圣诞小镇的商铺有很多好东西。对了……想知道更多的话，就来湖边找我哦！",1)
	await create_timer(1.6).timeout
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	shot.save_png(ProjectSettings.globalize_path("res://").path_join("../../design_preview/milkfish_reward_ui.png").simplify_path())
	print("MILKFISH_PREVIEW_READY ", shot.get_size())
	quit()



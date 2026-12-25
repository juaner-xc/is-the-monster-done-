extends SceneTree
## 欢迎界面魔法层预览：按时间点抓帧，输出到 tools/welcome_preview/。
const SHOTS := [0.35, 0.55, 0.9, 1.35, 1.8, 2.4, 3.6, 5.0, 5.65, 6.2]
var welcome: CanvasLayer
var index := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tools/welcome_preview"))
	call_deferred("_run")

func _run() -> void:
	welcome = load("res://scripts/magical_welcome.gd").new()
	root.add_child(welcome)
	for t in SHOTS:
		welcome.progress = t
		welcome._update_visuals()
		for i in range(5):
			await process_frame
		var img := root.get_texture().get_image()
		var out := "res://tools/welcome_preview/shot_%02d_T%.2f.png" % [index, t]
		img.save_png(ProjectSettings.globalize_path(out))
		print("WELCOME_PREVIEW saved ", out, " ", img.get_size())
		index += 1
	quit(0)

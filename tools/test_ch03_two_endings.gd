extends SceneTree
## 终宴大厅只有两个结局：
##   opening  接受交易 → 贪婪的奴隶（结局卡「开席」）
##   upright  拒绝交易 → 正直善良（调查与否都并入此结局）
## 旧的 return（糊涂的胜利）/ atonement（赎罪）不再存在，传入时应归一到 upright。

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1

func fresh_hall() -> Node:
	paused = false
	var hall = load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene = hall
	await process_frame
	await process_frame
	hall._finish_cinematic()
	return hall

func drop_hall(hall: Node) -> void:
	paused = false
	hall.queue_free()
	await process_frame
	await process_frame

func run() -> void:
	var rs = root.get_node("RunState")
	var state = root.get_node("Ch02State")
	rs.progress_path = "res://tools/.two_endings_test_%s.cfg" % Time.get_ticks_usec()
	rs.begin_new_adventure("two-endings-test")
	state.flags.clear()

	var hall = await fresh_hall()
	hall._ending("opening")
	var layer = hall.ending_presentation
	check(hall.selected_ending == "opening", "opening accepted as its own ending")
	check(layer.title_text == "开席", "opening title stays 开席")
	check(layer.credits_page.heading == "结局 · 开席", "opening heading")
	check(layer.credits_page.body == "生活供能未能恢复。奶蛙留在终宴，成为新的囚徒。", "opening summary copy")
	check(state.get_flag("journey.ending") == "opening", "opening stored")
	await drop_hall(hall)

	for legacy in ["return", "atonement"]:
		hall = await fresh_hall()
		hall._ending(legacy)
		layer = hall.ending_presentation
		check(hall.selected_ending == "upright", legacy + " folds into upright")
		check(state.get_flag("journey.ending") == "upright", legacy + " stored as upright")
		check(layer.title_text == "正直善良", legacy + " shows upright title")
		check(layer.get("reunion") == null, legacy + " has no epilogue theater")
		check(layer.credits_page != null and layer.credits_page.name == "EndingSummary" and layer.credits_page.heading == "结局 · 正直善良", legacy + " opens upright ending card")
		check(layer.credits_page.body == "奶蛙留下魔力，帮助异界继续生活。末席终于解脱。", legacy + " shows upright summary")
		check(not is_instance_valid(layer.greed_screen), legacy + " has no greed screen")
		await drop_hall(hall)

	hall = await fresh_hall()
	hall._ending("upright")
	layer = hall.ending_presentation
	check(hall.selected_ending == "upright", "upright accepted")
	check(layer.title_text == "正直善良", "upright title")
	check(layer.get("reunion") == null, "upright has no epilogue theater")
	check(layer.credits_page != null and layer.credits_page.name == "EndingSummary" and layer.credits_page.heading == "结局 · 正直善良", "upright opens ending card directly")
	check(layer.credits_page.body == "奶蛙留下魔力，帮助异界继续生活。末席终于解脱。", "upright summary copy")
	check(not is_instance_valid(layer.greed_screen), "upright has no greed screen")
	await drop_hall(hall)

	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(rs.progress_path + suffix):
			DirAccess.remove_absolute(rs.progress_path + suffix)
	print("TWO_ENDINGS failures=", failures)
	quit(failures)

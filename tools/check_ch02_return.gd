extends Node
## 第二章返程线（OldReturnLine）无头自检。
## 运行：Godot --headless --path . res://tools/check_ch02_return.tscn
##
## 覆盖「空车 → 道岔 → 岩壁缝」三段收尾：交互点上线时机、提示文案切换、
## 旗标只写一次、任务卡三段对齐。不验证画面与听感。

const OBJECTIVE := preload("res://scripts/chapter2/ch02_objective.gd")

var scene: Node3D
var line: Node3D
var player: Node
var failures: Array[String] = []
var frames := 0


func _ready() -> void:
	var state := get_node_or_null("/root/Ch02State")
	if state != null:
		state.call("reset")
	var packed: PackedScene = load("res://scenes/chapter2/volcano_cave.tscn")
	if packed == null:
		_fail("洞窟场景加载失败")
		_finish()
		return
	scene = packed.instantiate()
	add_child(scene)


func _process(_delta: float) -> void:
	frames += 1
	if frames < 6:
		return
	set_process(false)
	await _run()
	_finish()


func _run() -> void:
	player = scene.get("player") as Node
	line = scene.find_child("OldReturnLine", true, false) as Node3D
	_check(line != null, "返程线节点已挂进洞窟场景")
	if line == null:
		return

	# 空车的交互点挂在 _cart 底下，道岔挂在 line 底下，用 find_child 一视同仁
	var cart_point := line.find_child("InspectReturnCart", true, false)
	var switch_point := line.find_child("ThrowReturnSwitch", true, false)
	_check(cart_point != null and switch_point != null, "空车与道岔两个交互点都在")
	if cart_point == null or switch_point == null:
		return

	# ---------------------------------------------------------- 停炉之前
	_check(not cart_point.is_in_group("interactable") and not switch_point.is_in_group("interactable"),
		"主炉没停之前返程线不响应")
	Ch02State.set_flag("ch02.boss_down", true)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(cart_point.is_in_group("interactable") and switch_point.is_in_group("interactable"),
		"停炉之后两个交互点上线")

	# ---------------------------------------------------------- 空车
	var page := line.get("_page") as Node
	_check(page != null and page.visible, "没拿残页时车斗里那页是可见的")
	_check(String(cart_point.call("get_prompt")) == "按 [F] 检查返程空车",
		"没拿残页时提示是「检查返程空车」（%s）" % String(cart_point.call("get_prompt")))

	# 还没选「留下/离开」时，检查空车会先去问陶陶，不写旗标
	Ch02State.set_flag("ch02.after_choice", true)
	await get_tree().process_frame
	_check(String(ch02_stage_id()) == "return_cart", "任务卡指向返程空车（%s）" % ch02_stage_id())

	# 道岔不能抢在空车前面
	switch_point.call("interact", player)
	await get_tree().process_frame
	_check(not bool(Ch02State.get_flag("ch02.return_line_verified", false)),
		"没确认空车之前扳不动道岔")
	_check(String(ch02_stage_id()) == "return_cart", "任务卡仍停在返程空车")

	# ---------------------------------------------------------- 检查空车
	cart_point.call("interact", player)
	await get_tree().process_frame
	_check(bool(Ch02State.get_flag("player_has_golden_fragment", false)), "检查空车拿到金边配方")
	_check(bool(Ch02State.get_flag("ch02.got_page", false)), "同时写入 ch02.got_page")
	_check(not page.visible, "拿过之后车斗里那页藏起来")
	_check(String(cart_point.call("get_prompt")) == "按 [F] 查看空车的槽印",
		"提示切换成「查看空车的槽印」（%s）" % String(cart_point.call("get_prompt")))
	_check(String(ch02_stage_id()) == "return_switch", "任务卡转到验证旧线（%s）" % ch02_stage_id())

	var page_before := int(RunState.quest_items.get("ch02_warehouse_gold_page", 0))
	cart_point.call("interact", player)
	await get_tree().process_frame
	var page_after := int(RunState.quest_items.get("ch02_warehouse_gold_page", 0))
	_check(page_after == page_before, "回看空车不会重复发放配方")

	# ---------------------------------------------------------- 道岔
	switch_point.call("interact", player)
	_check(bool(line.get("_moving")), "扳动道岔后进入过轨动画")
	await get_tree().create_timer(3.0).timeout
	_check(bool(Ch02State.get_flag("ch02.return_line_verified", false)), "车轮走完后写入 ch02.return_line_verified")
	_check(bool(line.get("_verified")), "节点自身也记成已验证")
	_check(String(switch_point.call("get_prompt")) == "按 [F] 查看返程道岔",
		"道岔提示改成「查看」（%s）" % String(switch_point.call("get_prompt")))
	_check(String(ch02_stage_id()) == "rift", "任务卡转到岩壁（%s）" % ch02_stage_id())
	_check(String(ch02_stage_title()) == "旧线的尽头",
		"还没查岩壁时卡面是「旧线的尽头」（%s）" % ch02_stage_title())

	# ---------------------------------------------------------- 岩壁缝
	Ch02State.set_flag("ch02.rift_checked", true)
	_check(String(ch02_stage_id()) == "rift" and String(ch02_stage_title()) == "缝里有光",
		"查过裂缝后卡面变成「缝里有光」（%s / %s）" % [ch02_stage_id(), ch02_stage_title()])

	# 二级状态：通过闸门后任务收尾
	Ch02State.set_flag("ch02.rift_crossed", true)
	_check(String(ch02_stage_id()) == "done", "穿过裂缝后任务卡收尾（%s）" % ch02_stage_id())


func ch02_stage_id() -> String:
	var data: Dictionary = OBJECTIVE.stage()
	return String(data.get("id", ""))


func ch02_stage_title() -> String:
	var data: Dictionary = OBJECTIVE.stage()
	return String(data.get("title", ""))


func _check(ok: bool, label: String) -> void:
	if ok:
		print("  [PASS] ", label)
	else:
		failures.append(label)
		print("  [FAIL] ", label)


func _fail(label: String) -> void:
	failures.append(label)
	print("  [FAIL] ", label)


func _finish() -> void:
	var state := get_node_or_null("/root/Ch02State")
	if state != null:
		state.call("reset")
	print("")
	if failures.is_empty():
		print("[check_ch02_return] PASS 全部通过")
		get_tree().quit(0)
	else:
		print("[check_ch02_return] FAIL %d 项：" % failures.size())
		for item in failures:
			print("  - ", item)
		get_tree().quit(1)

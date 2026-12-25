extends Node

var failures := 0
var tracker: Ch02ObjectiveHud

func check_step(expected: String, title: String = "") -> void:
	var current := Ch02Objective.stage()
	tracker.refresh()
	var lines: Array = current.lines
	var valid: bool = current.step == expected and lines.size() <= 1
	if not title.is_empty():
		valid = valid and current.title == title
	if not lines.is_empty():
		valid = valid and tracker._objective.text == lines[0]
	else:
		valid = valid and not tracker.visible
	print("PASS " if valid else "FAIL ", expected, " : ", current.title, " / ", lines)
	if not valid:
		failures += 1

func _ready() -> void:
	Ch02State.reset()
	tracker = Ch02ObjectiveHud.new()
	add_child(tracker)
	check_step("meet", "帮助陶陶恢复运输站")
	Ch02State.set_flag("met_taotao", true)
	check_step("guard")
	Ch02State.set_flag("ch02.line_enemy_0_down", true)
	Ch02Objective.note_kill()
	check_step("valves")
	for i in range(3):
		Ch02Objective.note_valve_closed()
	check_step("enemies")
	for i in range(4):
		Ch02Objective.note_kill()
	check_step("restore")
	Ch02State.set_flag("ch02.area_transport", true)
	check_step("station_cart", "无法返程的列车")
	Ch02State.set_flag("ch02.station_cart_checked", true)
	check_step("kitchen", "传说中的黄金食谱")
	Ch02State.set_flag("ch02.kitchen_record_read", true)
	check_step("tent", "探索失传的料理")
	Ch02State.set_flag("ch02.tent_seen", true)
	check_step("diary")
	Ch02State.set_flag("ch02.diary_read", true)
	check_step("soup_start", "完成魔法汤实验")
	Ch02State.soup_phase = 2
	check_step("soup_valve")
	Ch02State.soup_phase = 3
	check_step("soup_finish")
	Ch02State.set_flag("ch02.soup_done", true)
	check_step("console", "调查金色魔力")
	Ch02State.set_flag("ch02.console", true)
	check_step("boss", "关闭失控的千席宴炉")
	Ch02State.set_flag("ch02.boss_down", true)
	check_step("farewell", "前往终宴之门")
	Ch02State.set_flag("ch02.farewell_done", true)
	check_step("rift_check", "前往终宴之门")
	Ch02State.set_flag("ch02.rift_checked", true)
	check_step("rift", "前往终宴之门")
	Ch02State.set_flag("ch02.rift_crossed", true)
	check_step("done")
	Ch02State.reset()
	print("SEQUENTIAL_OBJECTIVE_FAILURES=", failures)
	get_tree().quit(failures)

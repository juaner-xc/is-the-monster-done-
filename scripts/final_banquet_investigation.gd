extends RefCounted
## The three-stage investigation is shared by both routes through the finale.
const Book = preload("res://scripts/book_ui.gd")
const PHOTO = preload("res://assets/portraits/snow_hall_ancestor_photo.png")
const WARDROBE = preload("res://scripts/hero_wardrobe.gd")

var hall
var stage := 0
var clues: Dictionary = {}
var crate := ""
var seal := ""
var route := 0
var latch := 0
var dial: HSlider
var temperature_bar: ProgressBar
var soak_bar: ProgressBar
var warming := false
var temperature := 20.0
var soak := 0.0
var heat_step := 0
var heat_stage_label: Label
const HEAT_BANDS := [Vector2(35, 45), Vector2(50, 60), Vector2(20, 30)]
const HEAT_STAGES := ["软化封蜡", "显现原稿", "冷却定墨"]
var manuscript_ready := false
var understood_wish := false

func setup(owner) -> void:
	hall = owner

func reset() -> void:
	stage = 0
	clues.clear()
	crate = ""
	seal = ""
	route = 0
	latch = 0
	warming = false
	manuscript_ready = false
	understood_wish = false
	temperature = 20.0
	soak = 0.0
	if is_instance_valid(hall.archive_cart):
		hall.archive_cart.position = hall.points.cart.position

func available_points() -> Array:
	match stage:
		0: return ["records", "pages", "cart"]
		1: return ["rail", "records", "pages"]
		2: return ["truth_lamp", "records", "pages"]
	return []

func guide_id() -> String:
	if stage == 0:
		for id in ["records", "pages", "cart"]:
			if not clues.has(id):
				return id
		return "records"
	return "rail" if stage == 1 else "truth_lamp"

func objective() -> String:
	match stage:
		0: return "第一案 · 被退回的菜\n线索 %d/3 · 对合箱号与印记" % clues.size()
		1: return "第二案 · 那辆没有回来的车\n复原道岔，重走最后一趟返程"
		2: return "第三案 · 未写完的愿望\n修复手稿，辨认末席的执念"
	return "调查完成"

func hint() -> void:
	var clue := ""
	match stage:
		0: clue = "先分别调查底单、印版和旧车。只看箱号不够，底单上的批次和印记必须同时吻合。"
		1: clue = "销毁令已经被撤回；印版上没有划掉的路向才有效。压闸未松的车无法通过道岔。"
		2: clue = "手稿不能直接用明火。照印版背面的三段温度顺序操作；每完成一段再调火力，冷却也很重要。"
	hall.panel_body.text = hall.panel_body.text.split("\n\n提示：")[0] + "\n\n提示：" + clue

func inspect(id: String) -> void:
	if id == "records":
		records()
	elif id == "pages":
		press()
	elif id == "cart":
		cargo()
	elif id == "rail" and stage == 1:
		switchboard()
	elif id == "truth_lamp" and stage == 2:
		if manuscript_ready:
			if understood_wish:
				mechanism_panel()
			else:
				deduction()
		else:
			heat_panel()

func records() -> void:
	clues["records"] = true
	if RunState.collect_gear(WARDROBE.MEDAL): hall.show_notice("获得旧铜勋章")
	hall.new_story.read_freight()
	hall.show_panel("旧货运记录 · W-C073", "冬末第七批。两道交弧。原销毁令已被撤回。\n\n初代亲笔更改了返程路线，试图把末席从销毁名单中带走。返程票仍在，但运输车最终空车返回。\n\n末席并不是被他抛弃的。")
	hall.button("F  合上底单", hall.close_panel, true)

func compact_manuscript() -> void:
	manuscript_ready = true
	hall.new_story.read_manuscript()
	hall.show_panel("初代的手稿", "被丢弃的料理与仍未结束的愿望，在裂隙中聚成了异界。愿望魔法并非用来衡量一道菜，而是为了回应具体的人。\n\n我将这些年积攒的魔力注入无名料理。它回应了我。我叫它末席。\n\n愿你一直温暖，不因任何人的评判而失去存在的意义。等我回来，我们一起完成最后一道料理。")
	hall.button("F  合上手稿", hall.close_panel, true)
	hall.button("看看夹层里的旧纸", compact_menu)

func compact_menu() -> void:
	hall.new_story.menu_found = true
	hall.show_panel("初代留下的上菜单", "致末席：最后一道，等你上桌。\n\n末席，给我留个座吧。")
	hall.button("F  收起上菜单", hall.close_panel, true)


func press() -> void:
	clues["pages"] = true
	hall.show_panel("物证 · 黄金印版",
		"印版的三个铸印：\n圆环＝入库；交弧＝返程；三角＝销毁。\n\n印版下压着一张修补便笺：旧纸修复三段式：软化封蜡 35–45 度；显现原稿 50–60 度；冷却定墨 20–30 度。切忌明火。\n返程票背面刻着食堂照片上的签名。" + page_callback())
	hall.button("压出印样", func():
		var motion: Tween = hall.create_tween()
		motion.tween_property(hall.press_handle, "position:y", 1.07, 0.18)
		motion.tween_property(hall.press_handle, "position:y", 1.24, 0.28)
		hall.close_panel(), true)
	hall._update_status()

## 玩家手里带着第二章拿到的残页时，印版这一眼要认出来——
## 第二章那两张页（返程车底 / 旧退货仓）在第三章此前一次都没被点过名。
func page_callback() -> String:
	var lines := PackedStringArray()
	if Ch02State.has("player_has_golden_fragment"):
		lines.append("印版左下角有一道裂纹。奶蛙把返程车底那页金边配方摊在旁边，缺口对上了。")
	if RunState.has_item("ch02_warehouse_gold_page"):
		lines.append("旧退货仓捡到的那页也在，金边一样，缺角也一样。")
	if lines.is_empty():
		return ""
	return "\n\n" + "\n".join(lines)

func cargo() -> void:
	clues["cart"] = true
	hall.show_panel("物证 · 旧运输车",
		"三张仍扣在车架上的箱牌：\nW-C071 · 冬末第七批 · 圆环\nW-C073 · 冬末第七批 · 交弧\nW-C078 · 冬末第八批 · 交弧\n\n车轮被驻车闸卡住；箱底有一只薄薄的密封手稿匣。")
	hall.button("记入调查手记", hall.close_panel, true)
	hall._update_status()

func verify_panel(feedback := "") -> void:
	if stage != 0 or clues.size() < 3:
		return
	hall.show_panel("复核底单 · 拼合两项物证",
		"选择符合退回底单的箱号，再选印记所代表的原始路向。\n" + feedback)
	var box_row := HBoxContainer.new()
	box_row.add_theme_constant_override("separation", 8)
	hall.actions.add_child(box_row)
	for code: String in ["W-C071", "W-C073", "W-C078"]:
		var choice: Button = hall.button(("◆ " if crate == code else "◇ ") + code, select_crate.bind(code))
		choice.reparent(box_row, false)
		choice.custom_minimum_size = Vector2(0, 46)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var seal_row := HBoxContainer.new()
	seal_row.add_theme_constant_override("separation", 8)
	hall.actions.add_child(seal_row)
	for mark: String in ["入库", "返程", "销毁"]:
		var choice: Button = hall.button(("◆ " if seal == mark else "◇ ") + mark, select_seal.bind(mark))
		choice.reparent(seal_row, false)
		choice.custom_minimum_size = Vector2(0, 46)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hall.button("核验封签", verify, true).disabled = crate.is_empty() or seal.is_empty()
	hall.button("回去查物证", hall.close_panel)

func select_crate(code: String) -> void:
	crate = code
	verify_panel()

func select_seal(mark: String) -> void:
	seal = mark
	verify_panel()

func verify() -> void:
	if stage != 0 or clues.size() < 3:
		return
	if crate != "W-C073":
		verify_panel("箱牌的批次或图案不吻合；重新对照旧车。")
		return
	if seal != "返程":
		verify_panel("箱牌吻合，但印记的用途不符；重新查看印版。")
		return
	stage = 1
	hall._set_phase(hall.Phase.AFTERMATH)
	hall.show_panel("封签吻合 · W-C073",
		"撤销销毁令的签名属于初代。初代并没有同意让末席被彻底销毁。\n旧道岔仍停在原来的错误方向。让那辆车再走一次。")
	hall.button("前往运输道岔", hall.close_panel, true)

func switchboard(feedback := "") -> void:
	var routes := ["销毁支线", "返程支线"]
	var brakes := ["压住驻车闸", "松开驻车闸"]
	hall.show_panel("第二案 · 复原运输道岔",
		"旧轨道示意：卸货台 → 道岔 → 销毁端 / 返程端\n当前：%s · %s\n%s" % [routes[route], brakes[latch], feedback])
	hall.button("拨动道岔 → " + routes[1 - route], toggle_route)
	hall.button("扳动闸柄 → " + brakes[1 - latch], toggle_latch)
	hall.button("发车验证", dispatch, true)
	hall.button("检查其他物证", hall.close_panel)

func toggle_route() -> void:
	route = 1 - route
	hall.rail_pointer.rotation.y = -0.85 if route == 0 else 0.35
	switchboard()

func toggle_latch() -> void:
	latch = 1 - latch
	switchboard()

func dispatch() -> void:
	if stage != 1:
		return
	if latch == 0:
		switchboard("车轮没有转动，驻车闸仍扣在轨上。")
		return
	if route == 0:
		switchboard("销毁支线已经封死，安全挡板截住了试车。可以重新调整。")
		return
	stage = 2
	var motion: Tween = hall.create_tween().set_trans(Tween.TRANS_SINE)
	motion.tween_property(hall.archive_cart, "position", hall.points.rail.position, 1.25)
	motion.tween_property(hall.archive_cart, "position", Vector3(-5.2, 0, -13.0), 1.2)
	hall._set_phase(hall.Phase.AFTERMATH)
	hall.close_panel()

func heat_panel() -> void:
	temperature = 20.0
	soak = 0.0
	heat_step = 0
	warming = true
	hall.show_panel("第三案 · 修复被冻住的手稿",
		"依据便笺依次软化、显影、定墨。每一步都要调火力并让纸温稳定；只看火力刻度是不够的。")
	dial = HSlider.new()
	dial.min_value = 0
	dial.max_value = 100
	dial.step = 1
	dial.value = 20
	dial.custom_minimum_size = Vector2(0, 32)
	hall.actions.add_child(Book.label("灯火强度（拖动调节）", 16, Color("e7c994")))
	hall.actions.add_child(dial)
	heat_stage_label = Book.label("第一步 · 软化封蜡（1/3）", 18, Color("f2cc8e"))
	hall.actions.add_child(heat_stage_label)
	temperature_bar = ProgressBar.new()
	temperature_bar.max_value = 100
	temperature_bar.value = temperature
	temperature_bar.custom_minimum_size.y = 22
	temperature_bar.add_theme_stylebox_override("fill", Book.style(Color("d99b59"), Color("f2cc8e"), 3))
	hall.actions.add_child(Book.label("纸面温度 · 0–100", 16, Color("e7c994")))
	hall.actions.add_child(temperature_bar)
	soak_bar = ProgressBar.new()
	soak_bar.max_value = 1.6
	soak_bar.show_percentage = false
	soak_bar.custom_minimum_size.y = 14
	soak_bar.add_theme_stylebox_override("fill", Book.style(Color("78bbaa"), Color("a9dac0"), 3))
	hall.actions.add_child(Book.label("墨迹稳定度", 16, Color("e7c994")))
	hall.actions.add_child(soak_bar)
	hall.button("退出，重新检查便笺", hall.close_panel)

func tick(delta: float) -> void:
	if not warming or not hall.panel.visible or not is_instance_valid(dial):
		warming = false
		return
	temperature = move_toward(temperature, dial.value, delta * 24.0)
	temperature_bar.value = temperature
	hall.archive_lamp.light_energy = 0.3 + temperature / 60.0
	if temperature > 80:
		warming = false
		hall.show_panel("火候过高", "保护符文自动熄灭保温灯，手稿没有被毁。降低火力后再试。")
		hall.button("重新显影", heat_panel, true)
		hall.button("返回大厅", hall.close_panel)
		return
	var band: Vector2 = HEAT_BANDS[heat_step]
	if temperature >= band.x and temperature <= band.y:
		soak = minf(1.6, soak + delta)
	else:
		soak = maxf(0.0, soak - delta * 2.0)
	soak_bar.value = soak
	if soak >= 1.6:
		heat_step += 1
		soak = 0.0
		soak_bar.value = 0
		if heat_step >= HEAT_BANDS.size():
			warming = false
			manuscript_ready = true
			deduction()
		else:
			heat_stage_label.text = "%s · %d/3" % [HEAT_STAGES[heat_step], heat_step + 1]
			hall.panel_body.text = "上一步符文已经点亮。调整火力，完成下一步；须等纸温稳定。"


func deduction(feedback := "") -> void:
	hall.show_panel("未写完的愿望", """今日又走错了路。

山下的人留我吃饭。他们说天气转凉，不如就在这里住下。

我答应他们，明日再出发。

只是这一趟，实在已经耽搁得太久。

我怕它以为，我不回来了。

初代最后死在火山深处的一处临时营地。他的身旁没有奖章，没有黄金食谱，也没有所谓的伟大魔法。只有一张反复修改过的地图。地图上已经走过的地方，都被他画上了记号。唯独终宴大厅的所在，始终是一片空白。

""" + feedback)
	hall.button("F  继续",func(): conclude(1),true)

func conclude(answer: int) -> void:
	if stage != 2 or not manuscript_ready:
		return
	if answer != 1:
		deduction("这个解释无法同时解释被撤销的销毁令和手稿中的留座约定。再想一想。")
		return
	understood_wish = true
	mechanism_panel()

func mechanism_panel(feedback := "") -> void:
	hall.show_panel("手稿显影 · 未完成的咒式",
		"纸的背面露出咒式：供能印反复描绘，止息印却从未落笔。返程票的终点又停在门外。\n\n既然他的愿望并非追求完美，为什么末席始终无法离开？\n" + feedback)
	hall.button("末席的魔力不足，只能继续吸取能量", choose_mechanism.bind(0))
	hall.button("销毁令仍有效，末席等待裁决", choose_mechanism.bind(1))
	hall.button("没有止息条件的续温咒变成了永远等待的执念", choose_mechanism.bind(2))
	hall.button("重新读正面的愿望", deduction)

func choose_mechanism(answer: int) -> void:
	if stage != 2 or not manuscript_ready or not understood_wish:
		return
	if answer != 2:
		mechanism_panel("再对照签过的返程票与咒式：销毁令已撤回，供能印也仍在运转。")
		return
	stage = 3
	if not Ch02State.has("ch03.magic_proof_reward"):
		Ch02State.set_flag("ch03.magic_proof_reward", true)
		RunState.magic_progress.gain(24)
	hall.proof_matched = true
	hall.points.final_boss.set_meta("title", "带着完整的调查结果去见末席")
	hall._set_phase(hall.Phase.REVEAL)
	hall.close_panel()

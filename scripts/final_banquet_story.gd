extends RefCounted

var hall
var stage := 0
var freight_read := false
var manuscript_read := false
var menu_found := false
var read_seats: Dictionary = {}
var restored_memories: Dictionary = {}
var order: Array[int] = []
var bread_test := 0
var heat_test := 0
var origin_test := 0
var props: Dictionary = {}
var station_orbs: Dictionary = {}
var lab_stone: MeshInstance3D
var lab_hot: MeshInstance3D
var lab_cold: MeshInstance3D
var lab_potato: MeshInstance3D
var rift: MeshInstance3D
var projection: Sprite3D
const MEMORY_SEATS := [2, 4, 9, 13]
const KEY_NOTES := {
	2: "初代为闪了腰的师傅做了芝士面包，吃下后竟能搬起那袋面粉。他第一次发现，具体的愿望能够成为魔法的一部分。",
	4: "姨母想吃软饼，初代喜欢脆饼。魔法无法满足所有人，却可以让两个人各自得到一点。料理不必完美，也能回应愿望。",
	9: "初代循一碗被退回的豆汤找到魔力裂隙。被丢弃的料理和未完成的愿望聚成异界；那里的孩子仍然喜欢这碗豆汤。",
	13: "初代将十四年积攒的魔力汇入无名料理。那团光回应了他，他给它取名末席，并披上外套。料理被判定为异端，封存前他只来得及说：末席，等我回来。"
}
const MEMORY_CHOICES := [
	["替师傅搬动那一袋面粉", "做出成色均匀的面包", "从此搬得动所有重物"],
	["让两个人都吃到同一种口感", "让同一块饼各有脆面与软面", "把整块饼烤到同样酥脆"],
	["为下一场考核练习盛汤", "把裂口的碗送去销毁", "循裂隙送出一碗仍能喝的豆汤"],
	["让这道料理一直温暖，保有自己的价值", "让它通过所有后来的考核", "让它能做出世上最完美的料理"],
]
const MEMORY_ANSWERS := [0, 1, 2, 0]
const ARCHIVES := ["旧时代的用火及厨师资格条例", "初代关于愿望魔法的研究手稿", "王都新增的愿望魔法评判规则", "革命后通过的新公约"]
const OBJECTIVES := ["揭开十四席料理", "历史档案推理", "实验一 · 愿望的作用", "实验二 · 不同的愿望", "实验三 · 永远温热的紫薯", "调查异界起源", "揭开革命历史", "黄金食谱的真相"]

func setup(owner) -> void:
	hall = owner
	for info in [["history", "历史档案室", Vector3(6.8,0,12)], ["laboratory", "魔法实验台", Vector3(6.8,0,2)], ["origin", "魔力观测装置", Vector3(-8.2,0,9)], ["revolution", "魔法投影灯", Vector3(6.8,0,-12)]]:
		hall._add_point(info[0],info[1],info[2])
		build_station(info[0], info[2])
		
func build_station(id: String, pos: Vector3) -> void:
	var root := Node3D.new()
	hall.add_child(root)
	root.position = pos + Vector3(0.9,0,0)
	props[id] = root
	hall.detail_models.station(root,id)
	var lens: MeshInstance3D = hall._round_detail(root,Vector3(0,1.38,0),Vector3(0.37,0.37,0.37),Color("e7b45e"))
	var mat := lens.material_override as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = Color("eeb765")
	mat.emission_energy_multiplier = 0.12
	station_orbs[id] = lens
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0,1.7,0)
	lamp.light_color = Color("ffd28a")
	lamp.light_energy = 0.7
	lamp.omni_range = 3.5
	root.add_child(lamp)
	if id == "laboratory":
		lab_stone = hall._box(root,Vector3(0.32,0.26,0.32),Vector3(-0.55,1.22,-0.16),Color("514c48"))
		lab_hot = hall._round_detail(root,Vector3(-0.52,1.17,0.22),Vector3(0.31,0.24,0.31),Color("a76642"),true)
		lab_cold = hall._round_detail(root,Vector3(0.52,1.17,0.22),Vector3(0.31,0.24,0.31),Color("6f99b5"),true)
		lab_potato = hall._round_detail(root,Vector3(0.49,1.17,-0.22),Vector3(0.26,0.16,0.18),Color("92536b"))
	elif id == "origin":
		rift = hall._round_detail(root,Vector3(0,1.63,0),Vector3(0.05,0.75,0.31),Color("b7e5e2"))
		rift.hide()
		(rift.material_override as StandardMaterial3D).emission_enabled = true
		(rift.material_override as StandardMaterial3D).emission = Color("7bddd2")
		(rift.material_override as StandardMaterial3D).emission_energy_multiplier = 3.0
	elif id == "revolution":
		hall._box(root,Vector3(1.75,1.16,0.07),Vector3(0,2.02,-0.48),Color("b49153"))
		hall._box(root,Vector3(1.61,1.02,0.09),Vector3(0,2.02,-0.43),Color("273747"))
		var label := Label3D.new()
		label.text = "✦"
		label.font_size = 110
		label.position = Vector3(0,2.03,-0.36)
		label.modulate = Color("eac27b")
		root.add_child(label)
		projection=Sprite3D.new()
		projection.texture=load("res://assets/portraits/snow_hall_ancestor_photo.png")
		projection.pixel_size=0.0016
		projection.position=Vector3(0,2.02,-0.34)
		projection.modulate=Color(0.98,0.81,0.5,0.76)
		projection.shaded=false
		projection.hide()
		root.add_child(projection)

func available() -> Array:
	var ids: Array = ["records", "memory_box", "guest_seat"]
	if ready_for_host(): ids.append("final_boss")
	return ids


func guide() -> String:
	for i in MEMORY_SEATS:
		if not read_seats.has(i): return "banquet_plate_%d" % i
	if not freight_read: return "records"
	if not manuscript_read: return "memory_box"
	return "final_boss"


func objective() -> String:
	if ready_for_host(): return "关键线索齐全 · 回去找末席"
	var next_title := ""
	for i in MEMORY_SEATS:
		if not read_seats.has(i):
			next_title = "\n下一道：" + String(hall.COURSES[i][0])
			break
	return "关键料理 %d/4 · 货运底单 %s · 初代手稿 %s" % [key_count(), "✓" if freight_read else "未读", "✓" if manuscript_read else "未读"] + next_title


func read_course(i: int) -> void:
	read_seats[i] = true
	if i in MEMORY_SEATS: restored_memories[i] = true
	if read_seats.size() == 14: AchievementBook.unlock("hall_seats")
	refresh_progress()


func resolved_experiments() -> int:
	# The compact investigation reveals the same three principles without minigames.
	return mini(key_count(), 3)

func key_count() -> int:
	var count := 0
	for i in MEMORY_SEATS:
		if read_seats.has(i): count += 1
	return count

func ready_for_host() -> bool:
	return key_count() == 4 and freight_read and manuscript_read

func refresh_progress() -> void:
	stage = 2 if ready_for_host() else (1 if key_count() == 4 else 0)
	if ready_for_host(): AchievementBook.unlock("hall_history")
	hall._set_phase(hall.Phase.INVESTIGATE)

func read_freight() -> void:
	freight_read = true
	refresh_progress()

func read_manuscript() -> void:
	manuscript_read = true
	refresh_progress()


func inspect(id: String) -> void:
	match id:
		"history": history()
		"laboratory": experiment()
		"origin": origin()
		"revolution": revolution()
		"pages": gold()

func advance() -> void:
	stage += 1
	hall._set_phase(hall.Phase.INVESTIGATE)
	hall.close_panel()

func history(feedback := "") -> void:
	if restored_memories.size() < MEMORY_SEATS.size():
		hall.show_panel("复原料理记忆", "对照王都退货签与初代手记，找出四道料理当时回应的愿望。已复原 %d/4" % restored_memories.size())
		for index in MEMORY_SEATS.size():
			var dish: Array = hall.COURSES[MEMORY_SEATS[index]]
			var mark := "✓  " if restored_memories.has(index) else ""
			hall.button(mark + dish[0], show_memory_puzzle.bind(index, ""))
		hall.button("返回大厅", hall.close_panel)
		return
	var chosen := PackedStringArray()
	for item in order:
		chosen.append(ARCHIVES[item])
	hall.show_panel("被改写的历史", "依次排列四份年代不同的王都档案。\n\n" + " → ".join(chosen) + "\n" + feedback)
	for i in [2,0,3,1]:
		if not order.has(i):
			hall.button(ARCHIVES[i], pick_archive.bind(i))
	if order.size() == 4:
		hall.button("核对历史", verify_history, true)
	hall.button("重新排列", func(): order.clear(); history())
	hall.button("返回大厅",hall.close_panel)

func show_memory_puzzle(index: int, feedback: String) -> void:
	var dish: Array = hall.COURSES[MEMORY_SEATS[index]]
	var notes := "退货签：%s\n\n%s" % [dish[1], dish[4]]
	if restored_memories.has(index):
		notes = "复原记录 · " + MEMORY_CHOICES[index][MEMORY_ANSWERS[index]] + "\n\n" + notes
	hall.show_panel(dish[0], notes + feedback)
	if not restored_memories.has(index):
		for choice in MEMORY_CHOICES[index].size():
			hall.button(MEMORY_CHOICES[index][choice], restore_memory.bind(index, choice))
	hall.button("返回历史档案室", history, true)


func restore_memory(index: int, choice: int) -> void:
	if choice != MEMORY_ANSWERS[index]:
		show_memory_puzzle(index, "\n\n再读一遍手记，看看料理当时帮到了谁。")
		return
	restored_memories[index] = true
	hall._update_status()
	show_memory_puzzle(index, "")


func pick_archive(i: int) -> void:
	order.append(i)
	history()

func verify_history() -> void:
	if order != [0,1,2,3]:
		order.clear()
		history("档案顺序不符，请重新核对十四席。")
		return
	hall.show_panel("被改写的历史", "旧时代的魔法特权 → 初代发现愿望魔法 → 王都新增魔法评判制度 → 初代发现饥饿异界 → 革命与新公约 → 百年后的厨师考核制度\n\n画面中的初代站在榜单前，与游戏开场时的奶蛙几乎一模一样。\n\n初代发现愿望魔法之后，王国很快发现了它的价值。医疗、生产、能源、运输，甚至国家财富，都可以借助愿望魔法得到改善。于是，美食评议会颁布了新的评判规则：魔力容量、愿望实现率、魔法持续时间、料理稳定性、魔法资格。\n\n旧制度以出身评判一个人。新制度逐渐以成绩评判一个人。")
	AchievementBook.unlock("hall_history")
	hall.button("F  继续",advance,true)

func experiment() -> void:
	match stage:
		2:
			hall.show_panel("实验一 · 愿望的作用", ["制作两块相同的面包。","食用第一块面包后，奶蛙无法搬动石块。","食用第二块后，奶蛙获得短暂的力量增益，并能够将石块移至机关上。"][bread_test])
			if bread_test == 0: hall.button("制作并食用普通面包",func(): bread_test=1; experiment(),true)
			elif bread_test == 1: hall.button("制作并食用愿望面包",func(): bread_test=2; experiment(),true)
			else: hall.button("搬动石块，启动机关",lab_move_stone,true)
		3:
			hall.show_panel("实验二 · 无法同时满足所有人","一个魔法装置需要加热，一个需要冷却。\n已启动 %d/2" % heat_test)
			hall.button("提高锅气，同时加热两个装置",func(): hall.panel_body.text = "无法同时启动两个装置。")
			if heat_test == 0: hall.button("制作热料理，启动热装置",mark_hot,true)
			elif heat_test == 1: hall.button("制作冷料理，启动冷装置",mark_cold,true)
			else: hall.button("核验",func(): result("不同的愿望，需要不同的答案。"),true)
		4:
			hall.show_panel("实验三 · 永远温热的紫薯","按照第六席的手稿制作保温料理。")
			hall.button("制作保温紫薯",func():
				ignite(lab_potato,Color("f3a36e"))
				hall.show_panel("实验三 · 永远温热的紫薯","紫薯保持温热。")
				hall.button("关闭火炉",func():
					hall.show_panel("实验记录","第七日。炉火熄灭，料理仍然温热。\n第十五日。未发现魔力自然停止的迹象。\n魔法似乎并不明白，什么时候已经足够。")
					hall.button("F  继续",func(): result("愿望能够持续存在，即使最初许愿的人已经离开。"),true),true),true)
	hall.button("返回大厅",hall.close_panel)

func ignite(mesh: MeshInstance3D, col: Color) -> void:
	var mat := mesh.material_override as StandardMaterial3D
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.2

func lab_move_stone() -> void:
	var tween: Tween = hall.create_tween()
	tween.tween_property(lab_stone, "position", Vector3(0.50,1.22,-0.16),0.6)
	result("料理中的魔力，可以承载具体的愿望。")

func mark_hot() -> void:
	ignite(lab_hot,Color("ffa257"))
	heat_test=1
	experiment()

func mark_cold() -> void:
	ignite(lab_cold,Color("8bdfff"))
	heat_test=2
	experiment()

func origin_insert() -> void:
	origin_test += 1
	if origin_test >= 2:
		ignite(station_orbs["origin"],Color("eed59b"))
	if origin_test == 3:
		rift.show()
		rift.scale = Vector3(0.01,0.01,0.01)
		hall.create_tween().tween_property(rift,"scale",Vector3(0.05,0.75,0.31),0.6)
	origin()

func result(line: String) -> void:
	hall.show_panel("魔法规律", line + "\n\n魔力容量 +1")
	hall.button("F  继续",advance,true)

func origin() -> void:
	hall.show_panel("异界是怎样形成的？",["将普通废弃物放入观测台。","普通废弃物不会产生反应。","具有残余魔力的料理释放微弱的光芒。","魔力逐渐聚合，装置内部出现一道微小的空间裂隙。"][origin_test])
	if origin_test < 3:
		hall.button(["放入普通废弃物","放入具有残余魔力的料理","放入承载未完成愿望的器具"][origin_test],origin_insert,true)
	else:
		hall.button("核对雪原与火山的运输记录", _compare_freight, true)
	hall.button("返回大厅", hall.close_panel)


func _compare_freight() -> void:
	var snow := "雪原货单的第07线被涂去了终点。" if RunState.has_item("snow_transport_manifest") else "卸货台保留了一张雪原货单的副本。第07线的终点被涂去了。"
	var volcano := "奶蛙找出火山仓库里那份退货记录。" if Ch02State.has("ch02.side_warehouse_record") else "运输站的火山转运联仍夹在旧档里。"
	hall.show_panel("废弃物运输站", snow + "\n" + volcano + "\n\n两份记录指向同一条退货运输线。被丢弃的料理与未完成的愿望沿着它聚集，形成了饥饿异界。")
	hall.button("查看初代的手稿",func():
		hall.show_panel("初代的手稿","我本想将这里的一切带回王都，让他们知道，自己丢弃的东西究竟去了哪里。\n\n可我后来想起，他们曾经怎样使用我的魔法。\n\n倘若知道这里有取之不尽的残余魔力，他们还会允许这里的人自由生活吗？\n\n地图不再带回去了。就留在这里吧。")
		hall.button("F  继续",advance,true),true)
	hall.button("返回大厅",hall.close_panel)

func revolution() -> void:
	projection.show()
	ignite(station_orbs["revolution"],Color("ffcc80"))
	hall.show_panel("初代的革命","初代把自己半生积累的魔力注入无名料理。\n\n在餐盘上，魔力开始凝结。它没有形成蛋糕，没有形成面包，也没有形成任何已知的料理。它产生了自己的意识。\n\n他脱下外套，将它披在那团魔力上。\n\n「以后，你就叫末席吧。」\n\n愿你永远温暖，愿你不因任何人的评判而失去存在的意义。\n\n然而，考官将末席判定为异端。封存人员带走了那道尚未完成的料理。\n\n「末席，等我回来。」")
	hall.button("F  继续",func():
		hall.show_panel("革命的爆发","初代走出考场时，有数百名见习厨师正在等待。\n\n他想起母亲，想起那位送菜的女孩，也想起自己第一次被退回的豆汤。\n\n十四年间，他试过证明自己，试过改变一张评语，也试过在现有制度中寻找机会。\n\n这一天，他不再等待榜单。\n\n他将全部魔法研究手稿公开。\n\n越来越多的人要求废除魔法特权、改变既有制度。\n\n最终，旧议会被废除。\n\n王都通过新公约，所有人都获得了学习魔法的权利。\n\n但是，许多年后，新的厨师协会仍然建立起考核与等级制度。\n\n人们不再因为奶蛙的出身剥夺他的学习资格，却仍然因为他不能通过考核而嘲笑他。")
		hall.button("F  继续",advance,true),true)

func gold() -> void:
	var line := "奶蛙把手里那页金边配方压在拓片上。缺口完全吻合。\n\n所有残页，都来自这里。"
	if not Ch02State.has("player_has_golden_fragment"):
		# 旧档 / 调试跳章兜底：人没拿着页，只能现场比对
		line = "通过比对发现，拓片与奶蛙一路收集的食谱残页具有完全相同的缺口。\n\n所有残页，都来自这里。"
	hall.show_panel("黄金食谱的真相", line)
	hall.button("F  继续",func():
		hall._dialogue([
			["末席","终于发现了？"],
			["奶蛙","所以，根本没有完整的黄金食谱。"],
			["末席","配方是真的，力量也是真的。我只是告诉他们，这些东西来自一本能够满足所有愿望的食谱。"],
			["奶蛙","为什么？"],
			["末席","我想看看，人类到底有没有变。"],
			["末席","他当年说，总有一天，人们不会因为一道菜被判失败，就把它丢掉。"],
			["末席","一百年过去了。"],
			["末席","你为什么又为了寻找完美料理，来到这里？"]
		],func():
			hall.boss.reveal_magic_body()
			hall._dialogue([["末席","他改变了你们的世界，却把我留在了这里。"]],hall._offer)),true)

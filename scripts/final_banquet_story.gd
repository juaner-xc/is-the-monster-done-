extends RefCounted

var hall
var stage := 0
var freight_read := false
var manuscript_read := false
var menu_found := false
var read_seats: Dictionary = {}
var restored_memories: Dictionary = {}
var props: Dictionary = {}
var station_orbs: Dictionary = {}
var lab_stone: MeshInstance3D
var lab_hot: MeshInstance3D
var lab_cold: MeshInstance3D
var lab_potato: MeshInstance3D
var rift: MeshInstance3D
var projection: Sprite3D
var lab_step := 0
var lab_start_count := 0
var lab_attempt := false
const MEMORY_SEATS := [0, 2, 9, 13]
const KEY_NOTES := {
	0: "初代第一次考核失败。母亲没有问成绩，只为他盛了半碗豆汤。",
	2: "初代为闪了腰的师傅做了芝士面包，第一次发现具体的愿望能够成为魔法的一部分。",
	9: "初代循被退回的豆汤发现裂隙。被丢弃的料理、器具与未完成的愿望，在彼端拥有了新的生命。",
	13: "初代将十四年积攒的魔力汇入无名料理。那团光回应了他。"
}

func setup(owner) -> void:
	hall = owner
	hall._add_point("laboratory", "魔法实验台", Vector3(6.8,0,2))
	build_station("laboratory", Vector3(6.8,0,2))
	hall._add_point("origin_notes", "初代研究手稿", Vector3(-8.2,0,9))
	hall._add_point("history", "旧档案", Vector3(-8.2,0,9))
	build_station("history", Vector3(-8.2,0,9))

func _origin_root() -> Node3D:
	var root := Node3D.new()
	hall.add_child(root)
	root.position = Vector3(-9.1,0,9)
	return root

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


func next_unread_course() -> int:
	for i in MEMORY_SEATS:
		if not read_seats.has(i): return i
	return -1

func guide() -> String:
	match stage:
		0: return "banquet_plate_%d" % next_unread_course()
		1: return "laboratory"
		2: return "records" if not freight_read else "origin_notes"
		3: return "pages"
	return "core"

func available() -> Array:
	match stage:
		0: return ["banquet_plate_%d" % next_unread_course()] if next_unread_course() >= 0 else []
		1: return ["laboratory"]
		2: return ["records"] if not freight_read else ["origin_notes"]
		3: return ["pages"]
	return []

func objective() -> String:
	match stage:
		0: return "揭开四道关键料理 %d/4 · 第 %d 席" % [read_seats.size(), next_unread_course()+1]
		1:
			return ["阅读紫薯实验手稿", "用锅制作保温紫薯", "放上紫薯，关闭火炉"][lab_step]
		2: return "调查旧运输记录" if not freight_read else "调查初代研究手稿"
		3: return "前往黄金拓印台"
	return "前往主核心"

func read_course(i: int) -> void:
	if stage != 0 or i != next_unread_course(): return
	read_seats[i] = true
	restored_memories[i] = true

func finish_course() -> void:
	hall.close_panel()
	if next_unread_course() < 0:
		AchievementBook.unlock("hall_seats")
		hall.VisualFX.burst(hall, hall.course_settings[13].get_node("MenuTag").global_position + Vector3.UP*0.45, Color("ffe3a0"), 0.85)
		# The final course is the birth of Last Seat. Keep the hall loaded and
		# deliver the original dialogue only after the flashback has finished.
		hall.play_last_seat_birth(func():
			hall._dialogue([
				["初代", "以后，你就叫末席吧。"],
				["初代", "愿你永远温暖。愿你不因任何人的评判而失去存在的意义。"],
				["末席", "这就是我和他的故事。"]
			], func(): stage = 1; hall.close_panel(); hall._set_phase(hall.Phase.INVESTIGATE)))
	else:
		hall._set_phase(hall.Phase.INVESTIGATE)

func key_count() -> int: return read_seats.size()
func resolved_experiments() -> int: return 1 if stage >= 2 else 0
func ready_for_host() -> bool: return stage >= 4
func refresh_progress() -> void: hall._set_phase(hall.Phase.INVESTIGATE)
func read_freight() -> void: freight_read = true
func read_manuscript() -> void: manuscript_read = true

func inspect(id: String) -> void:
	match id:
		"laboratory": experiment()
		"records":
			hall.show_panel("旧运输记录", "废弃的料理、器具和机械由现实运入裂隙。残留的愿望与魔力使它们获得生命。")
			hall.button("F  合上记录", func(): freight_read = true; hall.close_panel(); refresh_progress(), true)
		"origin_notes":
			hall.show_panel("初代的研究手稿", "初代来到异界，帮助居民建立生活。他公开愿望魔法研究，推动王都废除旧魔法特权。")
			hall.button("F  继续", func():
				manuscript_read = true
				hall._dialogue([["奶蛙","原来这里也是一个世界。"],["奶蛙","他不仅改变了王都，也帮助这里的人生活下去。"]], func():
					stage = 3
					AchievementBook.unlock("hall_history")
					hall.close_panel()
					refresh_progress()), true)
		"pages": gold()

func experiment() -> void:
	if lab_step == 0:
		hall.show_panel("紫薯实验手稿", "紫薯与焦糖制成保温料理。关闭炉火后，观察愿望是否仍然生效。")
		hall.button("F  阅读手稿", func(): lab_step = 1; experiment(); hall._update_status(), true)
	elif lab_step == 1:
		hall.show_panel("保温紫薯", "使用平底锅自主料理：翻炒，保持温锅并在熟度进入绿色区间时出锅。实验台提供紫薯与焦糖。")
		hall.button("F  开始烹饪", start_cook, true)
		hall.button("稍后再做", hall.close_panel)
	else:
		hall.show_panel("魔法实验台", "将保温紫薯放上实验台。")
		hall.button("F  放置料理", func():
			var inv = RunState.cooking_inventory
			if inv.dish_count("baked_sweet_potato") < 1:
				lab_step = 1
				experiment()
				return
			inv.dishes["baked_sweet_potato"] = inv.dish_count("baked_sweet_potato") - 1
			inv.changed.emit()
			var mat := lab_potato.material_override as StandardMaterial3D
			mat.emission_enabled = true
			mat.emission = Color("f3a36e")
			mat.emission_energy_multiplier = 2.2
			hall.show_panel("关闭火炉", "火炉仍在运转。")
			hall.button("F  关闭火炉", finish_lab, true), true)

func start_cook() -> void:
	var inv = RunState.cooking_inventory
	for id in ["sweet_potato","caramel"]:
		if not inv.has_ingredient(id): inv.add_ingredient(id)
	lab_start_count = inv.dish_count("baked_sweet_potato")
	hall.close_panel()
	hall.travel_menu.start(["baked_sweet_potato","baked_sweet_potato","sweet_potato","caramel"])
	lab_attempt = hall.player.cooking

func tick() -> void:
	if lab_attempt and not hall.player.cooking:
		lab_attempt = false
		if RunState.cooking_inventory.dish_count("baked_sweet_potato") > lab_start_count:
			lab_step = 2
			hall.show_notice("保温紫薯完成 · 回到实验台")
			hall._update_status()
		else:
			hall.show_notice("实验食材可补充，回实验台重试")

func finish_lab() -> void:
	var lamp: Array = props["laboratory"].find_children("*", "OmniLight3D", true, false)
	for light in lamp: light.light_energy = 0.12
	hall.show_panel("实验记录", "火炉已经关闭，紫薯依然温热，魔力指示灯仍然亮着。\n\n初代手稿：魔法似乎并不明白，什么时候已经足够。")
	hall.button("F  继续", func():
		hall._dialogue([["奶蛙","如果愿望一直无法停止……最后会变成什么？"]], func():
			stage = 2
			hall.close_panel()
			refresh_progress()), true)

func gold() -> void:
	# The press is inside a cramped room. The host speaks from the hall rather
	# than teleporting into the player's interaction/camera volume.
	hall.show_panel("黄金拓印台", "拓片的缺口与黄金残页完全吻合。所有黄金残页都来自这里。\n\n大厅深处传来末席的声音。")
	hall.button("F  继续", func():
		hall._dialogue([
			["奶蛙","所以，这些残页都是从这里流出去的？"],
			["末席","没错。"],
			["奶蛙","那么，完整的黄金食谱真的存在？"],
			["末席","当然。你已经走到了这里，难道还要怀疑吗？"],
			["奶蛙","那最后一页在哪里？"],
			["末席","在我手里。不过，想得到它，你还需要答应我一件事。跟我来吧。"]
		], func():
			stage = 4
			hall.close_panel()
			hall._set_phase(hall.Phase.OFFER), 0, true), true)

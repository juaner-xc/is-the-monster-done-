extends Node
## 第二章进度旗标（autoload：Ch02State）。
##
## 单独一份存档 user://chapter2.cfg，不碰第一章的 adventure.cfg：
## 第一章那套字段是给雪原剧情用的，混在一起以后很难拆。
##
## 这里只记「事实」，不记「善恶」；第三章的白纸反转读事实，不读道德分。
## 键名多数带 ch02. 前缀，但有几条历史遗留是裸名（下表标「裸名」）。
##
## ── 主线 ─────────────────────────────────────────────
##   met_taotao（裸名）· ch02.crash · ch02.area_transport
##   ch02.valves_closed（0-3）· ch02.valve_<n>_closed · ch02.line_kills（0-5）
##   ch02.line_enemy_<n>_down · ch02.wrench_taken · ch02.freight_matched
##   ch02.station_cart_checked · ch02.golden_learned · ch02.farewell_done
##   player_has_transport_record（裸名）· ch02.has_energy · ch02.energy
##   ch02.energy_branch（"stove" 或分流对象 id）· ch02.energy_branch_set
##   ch02.tent_seen · ch02.diary_read · ch02.recipe_found · ch02.soup_done
##   ch02.soup_bowl · ch02.soup_saved · ch02.tent_boots
##   ch02.boss_briefed · ch02.valve_seen · ch02.map_seen · ch02.console
##   ch02.boss_down · ch02.after_choice · ch02.helped_after · ch02.valve_shift
##
## ── 旧退货仓支线 ─────────────────────────────────────
##   ch02.heard_old_return_warehouse · ch02.side_warehouse_gold_page
##   ch02.side_warehouse_record · ch02.side_warehouse_box_number（"W-C073"）
##   ch02.side_warehouse_syrup_supply · ch02.side_warehouse_ingredient_<食材>
##
## ── 返程线（章末出口）────────────────────────────────
##   player_has_golden_fragment（裸名，返程空车底下那页）
##   ch02.got_page · ch02.return_line_verified · ch02.rift_checked · ch02.rift_crossed
##
## ── 零碎与计数 ───────────────────────────────────────
##   ch02.area_kitchen · ch02.bell_used
##   ch02.lunch_taken / lunch_warmed / lunch_delivered
##   ch02.frost_upgrade · ch02.furnace_door_taken / furnace_door_fitted
##   ch02.upgrade · ch02.hidden_lift_butter
##   ch02.ing_* · ch02.seen_* · ch02.heard_*
##   ch02.feat_*（料理见闻四件，见 cooking_feats.gd）
##   has_bell · taotao_valve_solved · volc_workshop_supply_ready（均为裸名）
##
## ── 同住这张存档、但不属于第二章的 ───────────────────
##   ch03.resume_after_battle · ch03.after_battle_unlocked
##   ch03.magic_left_in_core · ch03.magic_proof_reward · journey.ending
##
## 第三章实际会「认」哪些事实：见本文件末尾 REVERSAL_FACTS。
## 新加的事实若希望第三章读到，必须先挂进那张表；否则写了也没人读。

const SAVE_PATH := "user://chapter2.cfg"
const SECTION := "chapter2"

signal flag_changed(key: String, value: Variant)

var flags: Dictionary = {}


func _ready() -> void:
	load_progress()


func get_flag(key: String, fallback: Variant = false) -> Variant:
	return flags.get(key, fallback)


## 「做过没有」。注意旗标不全存 bool：ch02.energy_branch 存分流对象、
## ch02.side_warehouse_box_number 存箱号，直接 bool() 会报错，所以按类型判。
func has(key: String) -> bool:
	var value: Variant = flags.get(key, false)
	match typeof(value):
		TYPE_BOOL:
			return value
		TYPE_INT, TYPE_FLOAT:
			return float(value) != 0.0
		TYPE_STRING, TYPE_STRING_NAME:
			return not String(value).is_empty()
	return value != null


func set_flag(key: String, value: Variant) -> void:
	if flags.get(key) == value:
		return
	flags[key] = value
	save_progress()
	flag_changed.emit(key, value)


func reset() -> void:
	flags.clear()
	save_progress()


func save_progress() -> void:
	if not RunState.PERSIST_PROGRESS:
		return
	var config := ConfigFile.new()
	for key in flags.keys():
		config.set_value(SECTION, String(key), flags[key])
	var error := config.save(SAVE_PATH)
	if error != OK:
		push_warning("Unable to save chapter2 progress: %s" % error_string(error))


func load_progress() -> void:
	if not RunState.PERSIST_PROGRESS:
		return
	flags.clear()
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return
	# 空档（或刚被 reset 清空）时没有这个 section，直接问会打一条红字错误
	if not config.has_section(SECTION):
		return
	for key in config.get_section_keys(SECTION):
		flags[key] = config.get_value(SECTION, key)


## 第三章的「白纸反转」真正读的那几条事实。键 = 旗标，值 = 给人看的名字与读取点。
##
## 只收「第三章会点名」的事实，不做全量快照：全量塞进来只会让这张表再变一次死注释。
## 判定走 has()，所以 ch02.energy_branch 这种存字符串的键也照样算「做过」。
## 改这张表请顺手跑 tools/check_ch02_facts.gd：它会验每个 key 在 scripts/ 里真有写入点。
const REVERSAL_FACTS := {
	"player_has_golden_fragment": {
		"label": "返程空车底下那页金边配方",
		"read": "第三章：investigation.press() / story.gold() / hall 白纸",
	},
	"ch02.side_warehouse_gold_page": {
		"label": "旧退货仓货架上那页残页",
		"read": "第三章：investigation.press()",
	},
	"ch02.side_warehouse_record": {
		"label": "旧仓的退货底单",
		"read": "第三章：story._compare_freight()（既有）",
	},
	"ch02.side_warehouse_box_number": {
		"label": "旧仓抄下的箱号 W-C073",
		"read": "第三章：第一案的正确答案本身（人工比对，不读旗标）",
	},
	"ch02.return_line_verified": {
		"label": "让返程车沿旧线走过一趟",
		"read": "第三章：hall 白纸旁白",
	},
	"ch02.valve_shift": {
		"label": "亲手切了千席宴炉的热",
		"read": "第三章：hall._has_repair_supply()（既有）+ 白纸旁白",
	},
	"ch02.fuel_delivered": {
		"label": "给陶陶接上应急燃料",
		"read": "第三章：hall._has_repair_supply()（既有）+ 白纸旁白",
	},
	"ch02.energy_branch": {
		"label": "唯一一份能源分流给了谁",
		"read": "第三章：hall._has_repair_supply()（既有，机械判定）",
	},
	"ch02.helped_after": {
		"label": "主炉停下后选择留下",
		"read": "第三章：hall 白纸旁白",
	},
}


## 返回「玩家真的做过」的反转事实子集，顺序即 REVERSAL_FACTS 的书写顺序。
func reversal() -> Dictionary:
	var found := {}
	for key in REVERSAL_FACTS:
		if has(key):
			found[key] = REVERSAL_FACTS[key]
	return found

extends Node
## 第二章「反转事实表」自检。
## 运行：Godot --headless --path . res://tools/check_ch02_facts.tscn
##
## 这张表（Ch02State.REVERSAL_FACTS）是第三章白纸反转的入口清单。
## 它最大的风险是再次变成死注释：写了个第三章根本不会读的 key，或者 key 拼错、
## 早就被删了也没人发现。这里做三件事：
##   1. 表结构完整（每条都有 label / read，key 不重复）
##   2. 每个 key 在 scripts/ 下真的出现过，并且在写入点（set_flag）或常量声明旁
##   3. reversal() 只回「值为真」的子集
## 不验证第三章的台词文案——那属于剧情自检。

const SCRIPTS_ROOT := "res://scripts"

var failures: Array[String] = []


func _ready() -> void:
	_check_table_shape()
	_check_keys_exist_in_source()
	_check_reversal_filter()
	_check_story_hooks()
	_finish()


## 第三章那边的对白清单必须落在表内，否则 reversal() 不会回它，台词永远不出现。
## 顺带把 hall / story / investigation 三个脚本编译一遍（hall 会 preload 另两个）。
func _check_story_hooks() -> void:
	var script: Script = load("res://scripts/final_banquet_hall.gd")
	_check(script != null, "第三章大厅脚本能编译（连带 story / investigation）")
	if script == null:
		return
	var constants: Dictionary = script.get_script_constant_map()
	var notes: Array = constants.get("REVERSAL_NOTES", [])
	_check(notes.size() > 0, "hall 的白纸旁白清单不是空的")
	var table: Dictionary = (get_node("/root/Ch02State") as Node).get("REVERSAL_FACTS")
	for entry in notes:
		var entry_key := String((entry as Array)[0])
		_check(table.has(entry_key), "%s 在反转事实表里（表外键念不出来）" % entry_key)


func _check_table_shape() -> void:
	var state := get_node_or_null("/root/Ch02State")
	_check(state != null, "Ch02State 已注册为 autoload")
	if state == null:
		return
	var table: Dictionary = state.get("REVERSAL_FACTS")
	_check(table.size() > 0, "REVERSAL_FACTS 不是空表")
	# D1 定的边界就是 9 条：只收「第三章会点名」的事实，不做全量快照
	_check(table.size() == 9, "表里正好 9 条（当前 %d）" % table.size())
	for key in table:
		var entry: Dictionary = table[key]
		_check(String(key).length() > 0, "有一条 key 是空字符串")
		_check(entry.has("label") and String(entry["label"]).length() > 0, "%s 缺 label" % key)
		_check(entry.has("read") and String(entry["read"]).length() > 0, "%s 缺 read（读取点）" % key)


func _check_keys_exist_in_source() -> void:
	var state := get_node_or_null("/root/Ch02State")
	if state == null:
		return
	var table: Dictionary = state.get("REVERSAL_FACTS")
	var source := _read_all_scripts()
	_check(source.length() > 10000, "读到 scripts/ 源码（%d 字符）" % source.length())
	for key in table:
		var literal := "\"%s\"" % key
		var at := source.find(literal)
		_check(at != -1, "%s 在 scripts/ 里出现过" % key)
		if at == -1:
			continue
		# 只出现在注释 / 文档里不算——必须落在 set_flag 或常量声明所在的那一行附近
		_check(_has_write_site(source, literal), "%s 有真实写入点（set_flag / const）" % key)


func _check_reversal_filter() -> void:
	var state := get_node_or_null("/root/Ch02State")
	if state == null:
		return
	state.call("reset")
	var empty: Dictionary = state.call("reversal")
	_check(empty.is_empty(), "什么都没做时 reversal() 为空")

	var key := "player_has_golden_fragment"
	state.call("set_flag", key, true)
	var one: Dictionary = state.call("reversal")
	_check(one.size() == 1 and one.has(key), "只做过一件事时 reversal() 只回这一条")

	# 字符串值（ch02.energy_branch 存的是分流对象）也要算「做过」
	state.call("set_flag", "ch02.energy_branch", "stove")
	var two: Dictionary = state.call("reversal")
	_check(two.size() == 2 and two.has("ch02.energy_branch"), "字符串型事实也进表")

	# 值为 false 的键不该被当成做过
	state.call("set_flag", "ch02.helped_after", false)
	_check(not bool(state.call("reversal").has("ch02.helped_after")), "显式 false 不进表")

	state.call("reset")


func _has_write_site(source: String, literal: String) -> bool:
	var from := 0
	while true:
		var at := source.find(literal, from)
		if at == -1:
			return false
		var line_begin := source.rfind("\n", at) + 1
		var line_end := source.find("\n", at)
		if line_end == -1:
			line_end = source.length()
		var line := source.substr(line_begin, line_end - line_begin)
		if line.contains("set_flag") or line.contains("const"):
			return true
		from = at + literal.length()
	return false


func _read_all_scripts() -> String:
	var buffer := ""
	for path in _gd_files(SCRIPTS_ROOT):
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		buffer += file.get_as_text()
		file.close()
	return buffer


func _gd_files(dir_path: String) -> PackedStringArray:
	var found := PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var full := dir_path.path_join(name)
		if dir.current_is_dir():
			found.append_array(_gd_files(full))
		elif name.ends_with(".gd"):
			found.append(full)
		name = dir.get_next()
	dir.list_dir_end()
	return found


func _check(ok: bool, label: String) -> void:
	if ok:
		print("  [PASS] ", label)
	else:
		failures.append(label)
		print("  [FAIL] ", label)


func _finish() -> void:
	var state := get_node_or_null("/root/Ch02State")
	if state != null:
		state.call("reset")
	print("")
	if failures.is_empty():
		print("[check_ch02_facts] PASS 全部通过")
		get_tree().quit(0)
	else:
		print("[check_ch02_facts] FAIL %d 项：" % failures.size())
		for item in failures:
			print("  - ", item)
		get_tree().quit(1)

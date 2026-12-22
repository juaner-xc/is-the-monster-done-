extends RefCounted

static func stage(hall) -> Dictionary:
	match hall.phase:
		hall.Phase.ARRIVAL: return _task("arrival", "终宴大厅", "长桌尽头", ["靠近末席，按 F 交谈"])
		hall.Phase.INVESTIGATE:
			return _task("investigate", "十四席的秘密", "长桌与旧货运台", [hall.new_story.objective(), "G · 指引下一个线索"])
		hall.Phase.OFFER: return _task("offer", "未完成的约定", "长桌旁", ["与末席交谈，决定是否接受交易"])
		hall.Phase.SHUTDOWN: return _task("energy", "现实与异界", "主核心", ["按 F 汇聚能源"])
		hall.Phase.DEFENSE: return _task("battle_%d" % hall.pressure_stage, "现实与异界", "末席 · 第 %d 阶段" % (hall.pressure_stage+1), [hall._defense_prompt()])
		hall.Phase.REBUILD: return _task("repair", "恢复供热", "主核心", ["按 F 重新启动主核心"])
		hall.Phase.REVEAL: return _task("reveal", "最后一道料理", "长桌尽头", ["回到末席身边，与他交谈"])
		hall.Phase.COOKING: return _task("cook", "最后一道料理", "前厅西侧 · 后厨灶台", ["按 F 使用灶台，自由选择食材和做法"])
		hall.Phase.FINALE: return _task("serve", "最后一道料理", "长桌尽头", ["带着料理回到末席身边，按 F 端上桌"])
	return {}

static func _task(id: String, title: String, where: String, lines: Array) -> Dictionary:
	return {"id": id, "title": title, "where": where, "lines": lines}

extends RefCounted

static func stage(hall) -> Dictionary:
	match hall.phase:
		hall.Phase.ARRIVAL: return _task("arrival","门的另一边","长桌尽头",["靠近末席，按 F 交谈"])
		hall.Phase.INVESTIGATE:
			var titles := ["十四道料理","不会结束的愿望","被遗弃的世界","黄金食谱的秘密"]
			return _task("investigate_%d" % hall.new_story.stage,titles[mini(hall.new_story.stage,3)],"终宴大厅",[hall.new_story.objective(),"G · 指引"])
		hall.Phase.OFFER: return _task("offer","最后的交易","主核心",["前往主核心，决定是否交易"])
		hall.Phase.SHUTDOWN: return _task("shutdown","最后的交易","主核心",["按 F 关闭生活供能线路"])
		hall.Phase.REBUILD: return _task("repair","抢修主核心","主核心",["按 F 抢修 %d/3 · 剩余 %d 秒" % [hall.repair_steps,ceili(hall.repair_left)]])
		hall.Phase.DEFENSE: return _task("battle_%d" % hall.pressure_stage,["审判","倾覆","百年长夜"][hall.pressure_stage],"末席",[hall._defense_prompt()])
		hall.Phase.AFTERMATH: return _task("evidence_%d" % hall.evidence_step,"那个没有回来的人","W-C073", [["调查销毁令","修复旧运输线路","调节锅气，修复最后手稿"][mini(hall.evidence_step,2)],"G · 指引"])
		hall.Phase.REVEAL: return _task("reveal","那个没有回来的人","长桌尽头",["将最后记录交给末席"])
		hall.Phase.FINALE: return _task("serve","完成终宴","长桌尽头",["在末席身旁坐下，把背包里的东西递给他"])
	return {}

static func _task(id: String,title: String,where: String,lines: Array) -> Dictionary:
	return {"id":id,"title":title,"where":where,"lines":lines}

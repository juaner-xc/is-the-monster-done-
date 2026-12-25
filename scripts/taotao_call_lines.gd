class_name TaoTaoCallLines
extends RefCounted

static func get_lines(id: String, _ending := "") -> Array:
	match id:
		"ch02_call_transport":
			return [{"who":"奶蛙","text":"陶陶，我在找运输站。这里的管道好像出了问题。"},{"who":"陶陶","text":"那些分流阀应该还能操作。先检查蒸汽管道，千万别直接靠近喷汽口。"},{"who":"奶蛙","text":"听得到你说话，看来这东西真能用。"},{"who":"陶陶","text":"嘿嘿，那当然！注意安全。"}]
		"ch02_call_evidence":
			return [{"who":"奶蛙","text":"陶陶，我找到了一些旧记录。这些货物似乎不是普通的食材。"},{"who":"陶陶","text":"以前工坊确实做过一些特殊料理实验，但已经很久没人提起了。"},{"who":"奶蛙","text":"看来这地方还有不少秘密。"},{"who":"陶陶","text":"小心一点。去看看紫帐篷里的研究手稿吧。"}]
	return []

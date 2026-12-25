extends RefCounted

const SECTIONS := ["雪原边境", "火山工坊", "终宴大厅"]
const COLORS := [Color("476777"), Color("9b5539"), Color("70484e")]
const ENTRIES := {
	"snow_penguin_friend": [0, "企鹅的朋友", "收集雪原指定的三份企鹅礼物。", "heart", false],
	"snow_keys": [0, "冰堡的钥匙", "集齐冰堡钥匙，交还给冰堡主人。", "key", false],
	"snow_recipe": [0, "冰堡的旧食谱", "归还冰堡钥匙后，收下冰堡主人赠送的旧食谱。", "recipe", false],
	"snow_lights": [0, "给晚归的人留一盏灯", "找齐灯串，让雪原小镇重新亮灯。", "lamp", false],
	"snow_hearth": [0, "炉芯余温", "取出烤炉残骸中的炉芯，并决定如何使用它。", "ember", false],
	"snow_milkfish": [0, "冰湖来客", "在雪原的湖边遇见幸运奶鱼，收下它的祝福。", "fish", true],
	"volcano_line": [1, "运输线重新运转", "关闭运输区阀门并击退沿线守卫。", "valve", false],
	"volcano_soup": [1, "帐篷里的热汤", "在旧帐篷里煮成一锅汤。", "soup", false],
	"volcano_boss": [1, "千席宴炉熄火", "击败千席宴炉。", "furnace", false],
	"volcano_return": [1, "空车的返程票", "从返程空车取回残页，核验返程线路。", "ticket", false],
	"volcano_record": [1, "无人签收", "在废弃仓库找到被遗忘的退货记录。", "crate", true],
	"hall_seats": [2, "十四席的记忆", "揭开长桌的四道关键料理。", "plate", false],
	"hall_history": [2, "被遗弃的世界", "完成紫薯实验，读懂异界的起源。", "archive", false],
	"hall_defense": [2, "守住最后一炉", "在终宴的主核心守卫战中稳住回流阀。", "shield", false],
	"hall_ending": [2, "手札的最后一页", "见证奶蛙旅程的任意一个结局。", "door", false],
	"hall_wish": [2, "未写完的愿望", "解开初代手稿，查明末席一直等待的原因。", "heart", true],
	"combat_evade": [1, "锅沿擦过火星", "在雪原或火山用翻滚避开一次即将命中的攻击。", "spark", false],
	"cooking_three": [0, "锅里有三种滋味", "通过料理或探索，把三种正式配方记入料理手记。", "pan", false],
}

const VOLCANO_FLAGS := {
	"ch02.area_transport": "volcano_line",
	"ch02.soup_done": "volcano_soup",
	"ch02.boss_down": "volcano_boss",
	"ch02.return_line_verified": "volcano_return",
	"ch02.side_warehouse_record": "volcano_record",
	"ch03.magic_proof_reward": "hall_wish",
}

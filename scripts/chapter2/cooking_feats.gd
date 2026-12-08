class_name CookingFeats
## 料理见闻：几件「第一次」的小记录，标题党一点叫成就也行。
## 只做四件，写在章节旗标里，不另立系统：
##   第一次开锅出菜 / 第一次烧糊 / 第一次在冷灶上备餐 / 十四道火山菜全做齐
## 返回值为空字符串表示「这次没有新东西」，调用方可以放心把它拼进消息里。

const PREFIX := "ch02.feat_"

const FEATS := {
	"first_dish": "第一次开锅，做出一份热食。",
	"burnt_first": "第一次把锅烧糊。糊掉的东西还能救。",
	"cold_cook": "没有火也能备餐，冷灶上省下半格时间。",
	"all_recipes": "火山十二样食材全试遍了，十四道家常菜都记进了手记。",
}

## 顺序即展示顺序
const ORDER := ["first_dish", "cold_cook", "burnt_first", "all_recipes"]


static func note(id: String) -> String:
	## 记下一条，第一次触发时返回它的文案
	if not FEATS.has(id):
		return ""
	var key: String = PREFIX + id
	if Ch02State.has(key):
		return ""
	Ch02State.set_flag(key, true)
	return String(FEATS[id])


static func earned() -> Array[String]:
	var ids: Array[String] = []
	for id in ORDER:
		if Ch02State.has(PREFIX + id):
			ids.append(id)
	return ids


static func text_of(id: String) -> String:
	return String(FEATS.get(id, ""))


## 火山篇十四道全做齐时记一笔；返回新解锁的文案，没有就空串
## 只数「只用本章食材」的配方：第一章那八道旧甜点的料已经不在火山层，
## 把它们算进分母，这条见闻就永远拿不到。
static func check_all() -> String:
	var made := 0
	var total := 0
	for recipe in FoodData.volcano_recipes():
		total += 1
		if RunState.cooking_journal.has(String(recipe.get("id", ""))):
			made += 1
	if total == 0 or made < total:
		return ""
	return note("all_recipes")

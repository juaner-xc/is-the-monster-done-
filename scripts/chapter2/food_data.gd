class_name FoodData
extends RefCounted
## 第二章食材 / 配方 / 料理的纯数据层。
## 只放数据与查询函数，不放任何玩法逻辑；新增食材或配方改这里即可。

const BattleRecipes = preload("res://scripts/recipe_system.gd")
const BURNT := "burnt_scraps"
## 帐篷那锅汤：不在配方表里，是剧情做出来的第一道菜，只发一次
const TENT_SOUP := "dish_tent_soup"
# 食材：shape 用于没有模型时程序化生成外观（bar/block/can/crystals）
const INGREDIENTS := {
	"frost_spore": {"name": "霜晶孢菇", "color": "b7dbfa", "shape": "crystals", "desc": "冰封喷孢蘑菇留下的稀有食材，可与奶油试做奶油菌卫。"},
	"snow_cream": {
		"name": "雪绒奶油",
		"color": "f1e6cf",
		"shape": "can",
		"model": "res://assets/models/cream.glb",
		"desc": "热可可太太的首演谢礼。和冬藏蜜糖一起煮，能做成雪夜蜜乳。",
	},
	"winter_honey": {
		"name": "冬藏蜜糖",
		"color": "d89b43",
		"shape": "crystals",
		"desc": "肉桂卷摊贩的首演谢礼。和雪绒奶油一起煮，能做成雪夜蜜乳。",
	},
	BURNT: {"name": "糊掉的东西", "color": "392d27", "desc": "可以和另一种食材试做黑暗料理。"},
	"chocolate": {
		"name": "巧克力",
		"color": "5a3a22",
		"shape": "bar",
		"model": "",
		"desc": "在洞壁余温里半融的巧克力块。",
	},
	"cream": {
		"name": "奶油",
		"color": "f5dfad",
		"shape": "can",
		"model": "res://assets/models/cream.glb",
		"desc": "从废弃补给箱里翻出的奶油。",
	},
	"butter": {
		"name": "黄油",
		"color": "f2d675",
		"shape": "block",
		"model": "",
		"desc": "一块还没变质的黄油。",
	},
	"sugar": {
		"name": "糖",
		"color": "f2f0ea",
		"shape": "crystals",
		"model": "",
		"desc": "结成小块的糖粒。",
	},
	# ---- 火山篇的 12 样家常食材（与第一章完全不重合）----
	"corn": {"name": "火山玉米", "color": "f0c14b", "shape": "block", "desc": "颗粒饱满，烤过更甜，是火山层的主食之一。"},
	"mutton": {"name": "岩羊肉", "color": "b4564a", "shape": "block", "desc": "带岩草味，耐炖，越煮越软。"},
	"egg": {"name": "岩鸡蛋", "color": "f4e3c1", "shape": "block", "desc": "壳厚，蛋黄大，煎炒都顶饱。"},
	"potato": {"name": "土豆", "color": "c9a06a", "shape": "block", "desc": "耐放，是仓库的底粮。"},
	"tomato": {"name": "番茄", "color": "d0453a", "shape": "block", "desc": "酸甜，能压住羊肉的膻。"},
	"rice": {"name": "大米", "color": "efe6d2", "shape": "crystals", "desc": "宴席的主食，平时舍不得敞开吃。"},
	"cheese": {"name": "奶酪", "color": "f0c865", "shape": "block", "desc": "咸香，能拉丝，放久了也不坏。"},
	"sausage": {"name": "香肠", "color": "a8463c", "shape": "bar", "desc": "烟熏味重，耐运输，切片就能下锅。"},
	"curry": {"name": "咖喱粉", "color": "d99a2b", "shape": "can", "desc": "运输站最早运来的外来货，一罐能用很久。"},
	"bread": {"name": "面包", "color": "d8a45c", "shape": "block", "desc": "陶陶每天烤一炉，外壳硬，掰开还热。"},
	"berry": {"name": "火山莓", "color": "7a3a5c", "shape": "crystals", "desc": "酸，颜色深，抹面包最好。"},
	"noodle": {"name": "面条", "color": "e8d9b0", "shape": "bar", "desc": "陶陶手擀，耐煮，冷热都能做。"},
}

# buff 仅为标记数据，本章不实现任何战斗效果
const BUFF_LABELS := {
	"heal": "回血",
	"speed": "移速",
	"attack": "攻击",
	"defense": "减伤",
}

# 配方：inputs 为两种食材 id（顺序无关）
const RECIPES := [
	{"id": "frost_spore_guard", "inputs": ["frost_spore", "cream"], "dish": "cream_guard", "buff": "defense", "desc": "霜晶孢菇与奶油融成温润的菌香。"},
	{
		"id": "snow_night_honey_milk",
		"inputs": ["snow_cream", "winter_honey"],
		"dish": "dish_snow_night_honey_milk",
		"buff": "heal",
		"desc": "淡金色的蜜糖在温奶油里化开，喝完手也暖了。",
	},
	{
		"id": "lava_pudding",
		"inputs": ["chocolate", "cream"],
		"dish": "dish_lava_pudding",
		"buff": "heal",
		"desc": "巧克力与奶油在岩浆余温里交融，入口温热。",
	},
	{
		"id": "caramel_oil",
		"inputs": ["butter", "sugar"],
		"dish": "dish_caramel_oil",
		"buff": "speed",
		"desc": "糖在黄油里熬成琥珀色，香气很冲。",
	},
	{
		"id": "lava_candy",
		"inputs": ["chocolate", "sugar"],
		"dish": "dish_lava_candy",
		"buff": "attack",
		"desc": "熬过头又迅速冷却的硬糖，咬下去很脆。",
	},
	{
		"id": "smooth_sauce",
		"inputs": ["cream", "butter"],
		"dish": "dish_smooth_sauce",
		"buff": "defense",
		"desc": "奶油与黄油打发成的乳酱，口感柔滑。",
	},
	{
		"id": "cocoa_butter",
		"inputs": ["chocolate", "butter"],
		"dish": "dish_cocoa_butter",
		"buff": "speed",
		"desc": "可可和黄油搅在一起，抹在什么都香。",
	},
	{
		"id": "sweet_cream",
		"inputs": ["cream", "sugar"],
		"dish": "dish_sweet_cream",
		"buff": "heal",
		"desc": "奶油打到发白，糖一撒就化。",
	},
	# ---- 火山篇 14 道家常菜：只用本章 12 样食材，不碰第一章 ----
	{"id": "kebab", "inputs": ["mutton", "curry"], "dish": "dish_kebab", "buff": "attack",
		"desc": "肉串的油脂滴进火里，咖喱粉一发红。"},
	{"id": "curry_rice", "inputs": ["rice", "curry"], "dish": "dish_curry_rice", "buff": "attack",
		"desc": "咖喱汁收得浓稠，舀起来会挂勺。"},
	{"id": "pizza", "inputs": ["bread", "cheese"], "dish": "dish_pizza", "buff": "attack",
		"desc": "奶酪在锅底焦成一片，边缘翘起来。"},
	{"id": "corn_tortilla", "inputs": ["corn", "egg"], "dish": "dish_corn_tortilla", "buff": "attack",
		"desc": "玉米面糊摊成薄饼，边缘起脆。"},
	{"id": "potato_stew", "inputs": ["potato", "mutton"], "dish": "dish_potato_stew", "buff": "defense",
		"desc": "土豆边角炖化，汤汁收浓，是居民冬天的主菜。"},
	{"id": "corn_soup", "inputs": ["corn", "cheese"], "dish": "dish_corn_soup", "buff": "defense",
		"desc": "玉米粒在奶汤里打转，奶酪拉出细丝。"},
	{"id": "burger", "inputs": ["bread", "sausage"], "dish": "dish_burger", "buff": "defense",
		"desc": "面包压出焦痕，香肠油渗进切口，一手拿得走。"},
	{"id": "claypot_rice", "inputs": ["rice", "sausage"], "dish": "dish_claypot_rice", "buff": "defense",
		"desc": "锅底结出锅巴，香肠油渗进米粒。"},
	{"id": "tomato_egg", "inputs": ["tomato", "egg"], "dish": "dish_tomato_egg", "buff": "heal",
		"desc": "番茄出汁，蛋花裹住，红黄分明。"},
	{"id": "egg_fried_rice", "inputs": ["rice", "egg"], "dish": "dish_egg_fried_rice", "buff": "heal",
		"desc": "米粒在锅里跳，蛋液裹成金黄。"},
	{"id": "borscht", "inputs": ["tomato", "sausage"], "dish": "dish_borscht", "buff": "heal",
		"desc": "番茄汤翻滚，香肠片浮上来。"},
	{"id": "jam_bread", "inputs": ["berry", "bread"], "dish": "dish_jam_bread", "buff": "speed",
		"desc": "莓酱抹开，酸香压过油烟。"},
	{"id": "cold_noodle", "inputs": ["noodle", "egg"], "dish": "dish_cold_noodle", "buff": "speed",
		"desc": "面汤清亮，蛋皮切丝码在面上。"},
	{"id": "eight_treasure", "inputs": ["rice", "berry"], "dish": "dish_eight_treasure", "buff": "heal",
		"desc": "米粒染成莓色，果干铺满一面。"},
]

const DISHES := {
	"dish_snow_night_honey_milk": {"name": "雪夜蜜乳", "color": "e9c58b"},
	"dish_lava_pudding": {"name": "熔岩甜羹", "color": "ff9a52"},
	"dish_caramel_oil": {"name": "焦香糖油", "color": "e8b23a"},
	"dish_lava_candy": {"name": "熔岩硬糖", "color": "e05243"},
	"dish_smooth_sauce": {"name": "柔滑乳酱", "color": "f0e2b8"},
	"dish_cocoa_butter": {"name": "熔岩可可抹酱", "color": "8a5a3a"},
	"dish_sweet_cream": {"name": "雪顶奶霜", "color": "fff4de"},
	"dish_tent_soup": {"name": "帐篷那锅汤", "color": "d8a05a"},
	# ---- 火山篇 14 道 ----
	"dish_kebab": {"name": "烤肉串", "color": "c4553a"},
	"dish_curry_rice": {"name": "咖喱饭", "color": "d89434"},
	"dish_pizza": {"name": "披萨", "color": "e8b455"},
	"dish_corn_tortilla": {"name": "玉米饼", "color": "e6c15c"},
	"dish_potato_stew": {"name": "土豆炖肉", "color": "c08a52"},
	"dish_corn_soup": {"name": "玉米浓汤", "color": "f2dfa8"},
	"dish_burger": {"name": "汉堡", "color": "c98a4d"},
	"dish_claypot_rice": {"name": "煲仔饭", "color": "b8823f"},
	"dish_tomato_egg": {"name": "番茄炒蛋", "color": "d9503c"},
	"dish_egg_fried_rice": {"name": "蛋炒饭", "color": "f0cd6a"},
	"dish_borscht": {"name": "罗宋汤", "color": "b83f34"},
	"dish_jam_bread": {"name": "果酱面包", "color": "8a3f58"},
	"dish_cold_noodle": {"name": "冷面", "color": "e3d9b6"},
	"dish_eight_treasure": {"name": "八宝饭", "color": "8c4058"},
}

## 火山篇的 12 样家常食材：与第一章的食材一个都不重合，自检据此守边界
const VOLCANO_INGREDIENTS := ["corn", "mutton", "egg", "potato", "tomato", "rice",
	"cheese", "sausage", "curry", "bread", "berry", "noodle"]


## 战斗 tag：敌人与 Boss 的钩子只查 tag，不再写死菜名（方案 §3.6）。
## 一道菜可以挂多个 tag；以后加新菜只改这张表，敌人脚本一行都不用动。
const TAGS := {
	"dish_lava_candy": ["overload_bonus"],  # 炉子过载时咬得最狠（Boss ×1.5）
	# 咖喱饭接上同一档：熔岩硬糖用第一章食材，实机上已经做不出来了（§9.5），
	# 只留一条拿不到的菜挂着 tag 等于没有。咖喱饭是本篇能真的做出来的那道。
	"dish_curry_rice": ["slow", "overload_bonus"],  # 减速 = 硬直窗口
}


## 这道菜身上挂了哪些 tag
static func tags_of(dish_id: String) -> Array:
	var raw: Variant = TAGS.get(dish_id, [])
	return raw if raw is Array else []


## 这道菜有没有某个 tag
static func has_tag(dish_id: String, tag: String) -> bool:
	var raw: Variant = TAGS.get(dish_id, [])
	if not (raw is Array):
		return false
	for item in raw:
		if String(item) == tag:
			return true
	return false


## 带某个 tag 的所有菜
static func dishes_with_tag(tag: String) -> Array[String]:
	var ids: Array[String] = []
	for key in TAGS.keys():
		if has_tag(String(key), tag):
			ids.append(String(key))
	return ids


## 本章食材 id 列表（自检与 UI 分组用）
static func volcano_ingredient_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in VOLCANO_INGREDIENTS:
		ids.append(String(id))
	return ids


## 这条配方是不是只用本章食材（火山篇 14 道）
## 目标判定、料理见闻都靠它把第一章的旧甜点挡在外面。
static func is_volcano_recipe(recipe: Dictionary) -> bool:
	var inputs: Array = recipe.get("inputs", [])
	if inputs.is_empty():
		return false
	for id in inputs:
		if not VOLCANO_INGREDIENTS.has(String(id)):
			return false
	return true


## 只用本章食材的配方（火山篇 14 道）
static func volcano_recipes() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for entry in RECIPES:
		var recipe: Dictionary = entry
		if is_volcano_recipe(recipe):
			list.append(recipe)
	return list


## 一场能出几份：远程弹药 6 份，近身/防护/补给各 2 份。
## 冰沙弹/爆炒火圈是第一章留下来的老数（6 / 3），火山篇沿用，不在这里改。
##
## 产量只影响「做一次得几份」，不动 DishCombat.SPEC 的 shots——
## shots 是「一次施放发几颗弹」，两者混着调会把 DPS 直接翻倍。
static func batch_yield(dish_id: String) -> int:
	match dish_id:
		"ice_shot": return 6
		"fire_ring": return 3
		"dish_pizza", "dish_corn_tortilla": return 6
	return 2


static func ingredient_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in INGREDIENTS:
		ids.append(String(id))
	for id in BattleRecipes.UPGRADE_DEFS:
		if not ids.has(id):
			ids.append(id)
	return ids


static func ingredient_name(id: String) -> String:
	if not INGREDIENTS.has(id):
		return String(BattleRecipes.UPGRADE_DEFS.get(id, {}).get("name", id))
	var data: Dictionary = INGREDIENTS[id]
	return String(data.get("name", id))


static func ingredient_color(id: String) -> Color:
	var data: Dictionary = INGREDIENTS.get(id, {})
	return Color(String(data.get("color", "ffffff")))


static func ingredient_shape(id: String) -> String:
	var data: Dictionary = INGREDIENTS.get(id, {})
	return String(data.get("shape", "block"))


static func ingredient_model(id: String) -> String:
	var data: Dictionary = INGREDIENTS.get(id, {})
	return String(data.get("model", ""))


static func ingredient_desc(id: String) -> String:
	var data: Dictionary = INGREDIENTS.get(id, {})
	return String(data.get("desc", ""))


static func dish_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in DISHES:
		ids.append(String(id))
	return ids


static func dish_name(id: String) -> String:
	var dark_names := {"dark_dish":"黑盐焦糊锅","spicy":"焦辣爆酱","bitter":"苦甜焦糖块","cold":"冰渣冷羹","crust":"焦皮脆饼"}
	if dark_names.has(id): return dark_names[id]
	if BattleRecipes.RECIPE_NAMES.has(id):
		return BattleRecipes.RECIPE_NAMES[id]
	var data: Dictionary = DISHES.get(id, {})
	return String(data.get("name", id))


static func dish_color(id: String) -> Color:
	var data: Dictionary = DISHES.get(id, {})
	return Color(String(data.get("color", "ffffff")))


static func buff_label(buff: String) -> String:
	return String(BUFF_LABELS.get(buff, buff))


## 按两种食材查找配方（顺序无关）；无匹配返回空字典
static func find_recipe(id_a: String, id_b: String) -> Dictionary:
	for entry in RECIPES:
		var recipe: Dictionary = entry
		var inputs: Array = recipe.get("inputs", [])
		if inputs.size() != 2:
			continue
		var first := String(inputs[0])
		var second := String(inputs[1])
		if (first == id_a and second == id_b) or (first == id_b and second == id_a):
			return recipe
	if id_a == BURNT or id_b == BURNT:
		var other := id_b if id_a == BURNT else id_a
		# 火山段这四样也能救回来：糊掉的东西 + 任意一份料 = 一道黑暗料理，
		# 失败不是纯亏，只是要拿一份好料去赔。
		var dark_map := {
			"black_salt": "dark_dish", "chili": "spicy", "caramel": "bitter",
			"ice": "cold", "flour": "crust",
			"chocolate": "dark_dish", "cream": "cold",
			"butter": "bitter", "sugar": "bitter",
		}
		var dark: String = String(dark_map.get(other, ""))
		return {} if dark.is_empty() else {"id": dark, "dish": dark}
	for id in BattleRecipes.RECIPE_DETAILS:
		var inputs: Array = BattleRecipes.RECIPE_DETAILS[id]["ingredients"]
		if inputs.has(id_a) and inputs.has(id_b):
			return {"id": id, "dish": id}
	return {}


static func recipe_by_id(recipe_id: String) -> Dictionary:
	for entry in RECIPES:
		var recipe: Dictionary = entry
		if String(recipe.get("id", "")) == recipe_id:
			return recipe
	return {}


## 配方对应的 buff 标记（如 heal / speed）
static func recipe_buff(recipe_id: String) -> String:
	return String(recipe_by_id(recipe_id).get("buff", ""))


## 「巧克力 + 奶油」这样的展示文本
static func recipe_formula(recipe: Dictionary) -> String:
	var inputs: Array = recipe.get("inputs", [])
	var names: Array[String] = []
	for id in inputs:
		names.append(ingredient_name(String(id)))
	return " + ".join(names)


## 供 UI 展示的配方一览（含料理名与 buff 标记）
static func recipe_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for entry in RECIPES:
		var recipe: Dictionary = entry
		var dish_id := String(recipe.get("dish", ""))
		entries.append({
			"id": String(recipe.get("id", "")),
			"formula": recipe_formula(recipe),
			"dish": dish_name(dish_id),
			"buff": buff_label(String(recipe.get("buff", ""))),
			"desc": String(recipe.get("desc", "")),
		})
	return entries

extends CanvasLayer

const Backpack = preload("res://scripts/travel_backpack.gd")
const Book = preload("res://scripts/book_ui.gd")
const Recipes = preload("res://scripts/recipe_system.gd")
const PanHeat = preload("res://scripts/pan_heat.gd")
const Syrup = preload("res://scripts/cooking_syrup.gd")
const DishRules = preload("res://scripts/chapter2/dish_combat.gd")
const DishVisual = preload("res://scripts/chapter2/dish_fx.gd")
const DARK := {"black_salt":["dark_dish","黑盐焦糊锅"],"chili":["spicy","焦辣爆酱"],"caramel":["bitter","苦甜焦糖块"],"ice":["cold","冰渣冷羹"],"flour":["crust","焦皮脆饼"]}
const GUIDE_PAGE := "锅气与快捷键"
## 滚轮一次只切一次武器：机械滚轮一格常连发两三个事件，不闩住会直接跳回原武器
const WHEEL_LATCH := 0.25
const GUARDS := ["cream_guard","pastry_shield","baked_sweet_potato","dark_dish",
	"dish_potato_stew","dish_corn_soup","dish_burger","dish_claypot_rice"]
var host
var hero
var page := ""
var shell := ColorRect.new()
var body := VBoxContainer.new()
var scroll := ScrollContainer.new()
var first := ""
var try_note := ""
var job: Array = []
var remaining := 0.0
var full_time := 0.0
var quantity := 0
var chapter := 1
var wheel_latch := 0.0
var paused_before := false
var was_mouse := Input.MOUSE_MODE_CAPTURED
var settings := ConfigFile.new()
var inv := RunState.cooking_inventory
var pot_fx: Node3D
var aim_reticle := Label.new()
var backpack := Backpack.new()
var backdrop := ColorRect.new()
## 常驻在页面底部的退出键：列表再长也不会被挤到看不见的地方
var back_btn: Button
var scroll_hint: Label

const DISH_DESCRIPTIONS := {
	"fire_ring": ["fire_ring", "锅模式下右键释放，对周围敌人造成范围伤害。"],
	"ice_shot": ["ice_shot", "滚轮向上切法杖，按住右键瞄准，左键发射。命中后使敌人减速。"],
	"cream_guard": ["cream_guard", "装备后提高 8 点生命上限，每秒恢复 0.35 点生命。"],
	"pastry_shield": ["pastry_shield", "装备后受到的伤害降低 8%。"],
	"baked_sweet_potato": ["baked_sweet_potato", "装备后提高 10 点生命上限，受到的伤害降低 8%。"],
	"dark_dish": ["dark_dish", "装备后伤害提高 28%，生命上限降低 8 点。"],
	"cold": ["ice_shot", "食用后立刻降低 30 点锅温。洗锅期间无法食用。"],
	"crust": ["pastry_shield", "食用后获得两次防护，最多持续 10 秒。"],
	"spicy": ["fire_ring", "食用后强化接下来三次攻击料理。"],
	"bitter": ["pudding", "4 秒内持续回血，期间移动变慢。"],
	"dish_lava_pudding": ["pudding", "4 秒内持续回血。"],
	"dish_snow_night_honey_milk": ["pudding", "食用后立刻恢复 20% 最大生命。"],
	"dish_caramel_oil": ["sauce", "移动速度提高 15%，持续 10 秒。"],
	"dish_lava_candy": ["candy", "伤害提高 15%，持续 10 秒。"],
	"dish_smooth_sauce": ["sauce", "受到的伤害降低 20%，持续 8 秒。"],
	"dish_cocoa_butter": ["sauce", "移动速度提高 15%，持续 10 秒。"],
	"dish_sweet_cream": ["pudding", "4 秒内持续回血。"],
	"dish_tent_soup": ["pudding", "喝一口就暖起来：8 秒内持续回血。"],
	# ---- 火山篇 14 道 ----
	"dish_kebab": ["stew", "装到锅左键。以自己为圆心 4 米的火圈，命中后还会烧一阵。"],
	"dish_curry_rice": ["stew", "装到锅左键。身前 90° 的扇形，命中会把脚步黏住。"],
	"dish_pizza": ["stew", "装到法杖右键。一次射出三发扇形弹药。"],
	"dish_corn_tortilla": ["stew", "装到法杖右键。一发重弹，能打穿两个目标。"],
	"dish_potato_stew": ["stew", "装进防护位：生命上限 +12，减伤 6%。"],
	"dish_corn_soup": ["soup", "装进防护位：生命上限 +8，每秒回复 0.3。"],
	"dish_burger": ["stew", "装进防护位：生命上限 +10，减伤 8%，移速略慢。"],
	"dish_claypot_rice": ["stew", "装进防护位：生命上限 +12，站定一会儿会自己回血。"],
	"dish_tomato_egg": ["soup", "吃一份：8 秒内回 18% 生命，期间略慢。"],
	"dish_egg_fried_rice": ["stew", "吃一份：立刻回 20%，5 秒内锅升温更快。"],
	"dish_borscht": ["soup", "吃一份：立刻回 22%，10 秒内减伤 8%。"],
	"dish_jam_bread": ["stew", "吃一份：移速 +15%，锅散得更快，持续 8 秒。"],
	"dish_cold_noodle": ["stew", "吃一份：6 秒内锅温升得慢，移速 +10%。"],
	"dish_eight_treasure": ["pudding", "吃一份：回 30%，12 秒内伤害与减伤各 +10%。"],
}

func setup(game, chapter_number := 1) -> void:
	chapter = chapter_number
	host = game
	hero = host.player
	# 战斗模式对所有章节常开：料理 buff / 防护位 / 生命上限 / 减伤都挂在 _tick_kitchen 上，
	# 以前只有非章二才置 true，火山篇的料理效果在实机里等于全废。
	hero.travel_combat = true
	hero.attack_dish_missing.connect(_show_missing_attack_dish)
	# 章二双持后手上那格会自动换菜，必须说出来换成了什么
	if hero.has_signal("dish_auto_equipped"):
		hero.dish_auto_equipped.connect(_show_auto_equip)
	layer = 85
	process_mode = PROCESS_MODE_ALWAYS
	add_child(aim_reticle)
	aim_reticle.text = "+"
	aim_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aim_reticle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aim_reticle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	aim_reticle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aim_reticle.add_theme_font_size_override("font_size", 24)
	aim_reticle.hide()
	add_child(shell)
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shell.color = Color("16201ef5")
	Book.install(shell)
	var center := CenterContainer.new()
	shell.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(scroll)
	scroll.custom_minimum_size = Vector2(640, 470)
	# 列表（14 道火山菜 + 12 样料）一定比这页高，必须能滚；滚动条给到看得见的宽度，
	# 不然玩家不知道下面还有东西，也就找不到底部的按钮。
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	scroll.get_v_scroll_bar().custom_minimum_size.x = 10
	scroll.add_child(body)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	# 页脚固定在屏幕底部居中：滚轮提示 + 返回游戏。
	# 以前「返回游戏」是 body 的最后一个按钮，配方一多就被推到滚动区外面，
	# 玩家滚到底之前根本按不到。
	var foot := VBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 2)
	shell.add_child(foot)
	foot.anchor_left = 0.5
	foot.anchor_right = 0.5
	foot.anchor_top = 1.0
	foot.anchor_bottom = 1.0
	foot.offset_left = -150.0
	foot.offset_right = 150.0
	foot.offset_top = -96.0
	foot.offset_bottom = -20.0
	scroll_hint = Book.label("滚轮 / 上下键 翻看，Tab 关闭", 15, Color("a9a18a"))
	scroll_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_child(scroll_hint)
	back_btn = Book.button("返回游戏", false)
	back_btn.custom_minimum_size = Vector2(300, 46)
	back_btn.add_theme_font_size_override("font_size", 19)
	back_btn.pressed.connect(close)
	foot.add_child(back_btn)
	shell.hide()
	add_child(backdrop)
	backdrop.color = Color("080c0bce")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(backpack)
	backpack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backpack.setup(close, show_page.bind("备餐"), _open_trial, show_page.bind("任务物品"))
	backdrop.hide()
	inv.changed.connect(_on_inventory_changed)
	if chapter != 2:
		settings.load("user://kitchen_settings.cfg")
		apply_settings()

func _process(delta: float) -> void:
	wheel_latch = maxf(0.0, wheel_latch - delta)
	# 章二是双持：右键就是法杖，按住即瞄准，不看 staff_mode（它只决定手上先亮哪件）。
	# 第一/三章仍是「切到法杖才能瞄」，所以保留原判断。
	var aiming := false
	if is_instance_valid(hero):
		aiming = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and (chapter == 2 or bool(hero.staff_mode))
	aim_reticle.visible = is_instance_valid(hero) and aiming and not hero.cooking \
			and page.is_empty() and not get_tree().paused \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func apply_settings() -> void:
	var volume := float(settings.get_value("audio","volume",0.8))
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(0.001,volume)))
	AudioServer.set_bus_mute(0,volume <= 0)
	hero.camera.sensitivity = float(settings.get_value("view","sensitivity",0.0025))

func handle(event: InputEvent) -> bool:
	if chapter == 1 and (host.finished or host.map_open or host.hud.is_upgrade_open() or host.recipe_book.is_open()):
		return false
	if chapter != 1:
		var magic_hud = host.get_node_or_null("MagicJourneyHud")
		if magic_hud != null and magic_hud.is_choice_open():
			return false
	if chapter == 1 and host.recipe_compose_active:
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
		if chapter == 2 and key not in [KEY_TAB, KEY_B, KEY_F1, KEY_1, KEY_2] and not (key == KEY_ESCAPE and not page.is_empty()):
			return false
		# 1 / 2：锅与法杖各两格，手上拿什么就切哪一套
		if chapter == 2 and key in [KEY_1, KEY_2]:
			if page.is_empty() and not get_tree().paused and not hero.movement_locked and not host.riding:
				_switch_slot(0 if key == KEY_1 else 1)
			return true
		if key == KEY_F1:
			if page == GUIDE_PAGE:
				close()
				return true
			if page == "" and not get_tree().paused and not (chapter == 1 and is_instance_valid(host.aftermath_ui) and host.aftermath_ui.is_open()):
				show_page(GUIDE_PAGE)
				return true
			return false
		if event.keycode == KEY_R or event.physical_keycode == KEY_R:
			if page == "备餐":
				close()
				return true
			# 从空状态或任意已开面板都能直接切到备餐（不再要求 page == ""）
			var can_open: bool = not hero.cooking and not hero.has_meta("opening_combat") and (chapter != 2 or not hero.movement_locked)
			can_open = can_open and not (get_tree().paused if page.is_empty() else paused_before)
			if can_open:
				show_page("备餐")
				return true
		if key in [KEY_TAB, KEY_B, KEY_ESCAPE]:
			if not page.is_empty():
				if key == KEY_ESCAPE or (key == KEY_TAB and page == "背包"):
					close()
				elif key == KEY_TAB:
					show_page("背包")
				else:
					show_page("背包", 1)
				return true
			if key == KEY_ESCAPE:
				show_page("设置")
				return true
			var dialogue_bag: bool = chapter == 1 and host.shelter_dialogue_active and key == KEY_TAB
			if get_tree().paused and not dialogue_bag: return false
			if chapter == 1 and host.aftermath_active: return false
			if chapter == 2 and (host.riding or host._entry_handoff_active or hero.movement_locked or hero.health <= 0): return false
			if hero.cooking: return true
			show_page("背包", 1 if key == KEY_B else -1)
			return true
	if page != "":
		return event is InputEventKey and event.pressed and event.keycode not in [KEY_ENTER, KEY_SPACE, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]
	if get_tree().paused or hero.cooking: return false
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if chapter == 2:
			if host.riding or host._entry_handoff_active or hero.movement_locked: return false
			# 双持之后没有「近战/远程」要切，滚轮在章二只吞掉不做事。
			# 第一/三章仍然是滚轮切武器，不动下面那条分支。
			return true
		if wheel_latch > 0.0: return true
		if not hero.has_meta("opening_combat") and (hero.staff_mode or RunState.has_gear("snowleaf") or (chapter == 3 and inv.dish_count("ice_shot") > 0)):
			wheel_latch = WHEEL_LATCH
			hero.staff_mode = event.button_index == MOUSE_BUTTON_WHEEL_UP
		return true
	return false

func show_page(which: String, focus_category: int = -1) -> void:
	if which == "任务物品":
		which = "背包"
		focus_category = 3
	var from_settings := page == "设置"
	if page == "":
		was_mouse = Input.mouse_mode
		paused_before = get_tree().paused
	page = which
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	backdrop.visible = page == "背包"
	shell.visible = not backdrop.visible
	if backdrop.visible:
		_refresh_backpack(focus_category)
		return
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	body.add_child(Book.label(which,32))
	scroll.custom_minimum_size = Vector2(900, 500) if page == GUIDE_PAGE else Vector2(640, 470)
	scroll.set_deferred("scroll_vertical", 0)
	shell.show()
	match page:
		"设置":
			slider("总音量","audio","volume",0,1,0.05,0.8)
			slider("镜头灵敏度","view","sensitivity",0.001,0.006,0.00025,0.0025)
			button("锅气与快捷键",func(): show_page(GUIDE_PAGE))
			button("返回主界面",func(): show_page("结束本场？"))
		"结束本场？":
			line("离开后从已保存的进度继续。" if RunState.PERSIST_PROGRESS else "返回首页？本次进度会在退出游戏时清除。")
			button("确认返回主界面",leave_game)
		GUIDE_PAGE:
			build_guide()
			if from_settings:
				button("返回设置", func(): show_page("设置"))

		"备餐":
			if chapter == 1 and not RunState.magic_recipe_received:
				line("在冰堡取得料理手札后解锁备餐。")
				button("返回游戏",close)
				return
			if chapter == 1 and RunState.chapter_mode and not RunState.snow_route_unlocked:
				line("料理手札 · 魔法水果与冰块可以制成冰沙弹。")
			for data in recipes():
				if data[0] in RunState.cooking_journal:
					var b := button("%s　%s + %s" % [dish_name(data[1]),FoodData.ingredient_name(data[2]),FoodData.ingredient_name(data[3])],start.bind(data))
					b.disabled = not inv.has_ingredient(data[2]) or not inv.has_ingredient(data[3]) or hero.pan_heat.value > PanHeat.OVERHEAT_LIMIT or hero.pan_heat.wash_left > 0.0
			if RunState.cooking_journal.is_empty(): line("先试做一道料理，记录新的配方。")
		"试做":
			if try_note != "":
				body.add_child(Book.label(try_note,19,Color("e8b34b")))
				try_note = ""
			line("选两种食材" if first == "" else "已选　"+FoodData.ingredient_name(first)+"　（再点一个即开始烹饪）")
			for id in inv.ingredient_ids():
				if id != first: button(FoodData.ingredient_name(id),select_ingredient.bind(id))
			if first != "":
				button("重选（清空已选）", func(): first=""; try_note=""; show_page.call_deferred("试做"))
	# 退出键不再挂在 body 末尾（配方一多就滚出屏幕），改由页脚那颗常驻按钮负责。

func _open_trial() -> void:
	if chapter == 1 and not RunState.magic_recipe_received:
		return
	first = ""
	try_note = ""
	show_page("试做")


func _on_inventory_changed() -> void:
	if page == "背包":
		_refresh_backpack.call_deferred()


func _refresh_backpack(focus_category: int = -1) -> void:
	if page != "背包":
		return
	var can_prep: bool = chapter != 2 and not paused_before and not hero.has_meta("opening_combat")
	var can_try: bool = chapter != 2 and not paused_before and (RunState.magic_recipe_received if chapter == 1 else at_station())
	if chapter == 1 and not RunState.magic_recipe_received:
		can_prep = false
	backpack.update_items([_food_entries(), _gear_entries(), _meal_entries(), _quest_entries()], RunState.coins, can_prep,
		can_try, RunState.quest_items.size() > 0, focus_category)


const QUEST_ART := {
	RunState.LIGHTNING_WOOD: ["雷击木","雷击木","雪原的树被落雷劈断后掉下的木枝。焦黑的裂纹间还留着一点蓝光。","fuel"],
	"lucky_scale": ["幸运鳞片","幸运鳞片","幸运女神奶鱼赠送的金色鳞片。下一次成功合成料理时，额外获得一份；失败不会消耗祝福。"],
	"snow_freight_tag": ["第07线旧货签","旧货签","失控搬运机掉落的旧货签，记录第07运输线。可与礼堂收藏的线索比对。"],
	"ice_castle_keys": ["冰堡钥匙","冰堡钥匙","冰堡主人豆奶遗失的钥匙。将它归还给主人。"],
	"snow_old_crate_key": ["旧货箱钥匙","货箱钥匙","从歪倒的路标下找到。可开启雪地运输车旁的锁箱。"],
	"snow_transport_manifest": ["第07线运输货单","运输货单","从冻结补给车的货箱中获得。线路编号为07，目的地被墨迹涂抹。"],
	"snow_transport_record": ["第07线随车运输记录","运输记录","在喷孢蘑菇退去后从货箱底取出，确认山口有一条能继续前进的旧接驳道。"],
	"snow_hall_half_tag": ["半张货签·残留07","半张货签","从雪原礼堂的木制相框下取出。保留残缺的07编号与交弧印记，可用于比对路线图。"],
	"old_transport_map": ["旧运输路线图","路线图","冰堡礼堂收藏的旧运输路线图。按 M 查看雪原和山口路线。"],
	"old_recipe_book": ["旧食谱·旅途料理手札","料理手札","豆奶赠送的旧手札。最初只收录冰沙弹，可在旅途中记录新配方。"],
	"coins": ["豆奶给的零钱","委托零钱","豆奶交托的零钱，用于购买火柴。与普通金币分开记录。"],
	"matches": ["干燥的火柴","火柴","在圣诞小镇买到的干燥火柴，带回冰堡门房给豆奶。"],
	"gacha_coin": ["扭蛋币","扭蛋币","可在圣诞小镇的扭蛋机使用。"],
	"reins": ["驯鹿缰绳","驯鹿缰绳","使用驯鹿相关的出行设施所需道具。"],
	"fuel": ["热气球燃油","燃油","热气球出行所需的燃料。"],
	"ferris_ticket": ["摩天轮门票","摩天轮票","持有后可在雪原摩天轮入口乘坐。"],
	"protective_gear": ["滑雪护具","滑雪护具","用于雪地滑行的防护用品。"],
	"ch02_warehouse_gold_page": ["黄金食谱残页（旧退货仓）","食谱残页","在火山洞窟旧退货仓发现的残页，保留了尚未解明的文字。"],
	"ch02_warehouse_w_c073": ["旧运输记录 W-C073","运输记录","旧退货仓的运输记录，箱号 W-C073，是后续调查的证据。"],
}

func _quest_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var ids := RunState.quest_items.keys()
	ids.sort()
	for raw_id in ids:
		var id := String(raw_id)
		if id.begins_with("_") or id.begins_with("curio_cache_"): continue
		var count := int(RunState.quest_items[id])
		if count <= 0: continue
		var known := QUEST_ART.has(id)
		var data: Array = QUEST_ART.get(id,["旅途纪念物","纪念物","旅途中取得的任务物品，供相关剧情或交互使用。"])
		var entry := _item("quest_" + id,data[0],id if known else "document","×%d" % count,data[2])
		entry.short_title = data[1]
		entries.append(entry)
	return entries


func _food_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var ids := inv.ingredient_ids()
	ids.sort()
	for id in ids:
		var description := FoodData.ingredient_desc(id)
		if description.is_empty():
			var definition: Dictionary = Recipes.UPGRADE_DEFS.get(id, {})
			var pair_uses := PackedStringArray()
			for recipe in recipes():
				if id == recipe[2] or id == recipe[3]:
					var title := dish_name(recipe[1])
					if not pair_uses.has(title):
						pair_uses.append(title)
			description = "可用于制作%s。" % "、".join(pair_uses) if not pair_uses.is_empty() else definition.get("description", "可与其他食材搭配试做。")
		var icon := id if FoodData.INGREDIENTS.has(id) or Recipes.UPGRADE_DEFS.has(id) else "ingredient"
		entries.append(_item("food_" + id, FoodData.ingredient_name(id), icon, "×%d" % inv.ingredient_count(id), description))
	return entries


func _gear_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if hero.hero_motion == null or hero.hero_motion.wardrobe.pan_received:
		entries.append(_item("gear_pan", "平底锅", "pan", "使用中" if not hero.staff_mode else "", "近战武器。左键挥锅，也可用于随身备餐。"))
	if RunState.has_gear("snowleaf"):
		var staff_description := "远程武器。滚轮向上切换，按住右键瞄准。"
		if chapter == 2:
			staff_description = "肯德齐赠送的远程武器。工坊中沿用本章的战斗操作。"
		entries.append(_item("gear_staff", "红果木杖", "staff", "使用中" if hero.staff_mode else "", staff_description))
		entries.append(_item("gear_mantle", "叶子披肩", "mantle", "", "雪叶套装的披肩，拾取后随冒险装穿戴。"))
		entries.append(_item("gear_helmet", "雪叶头盔", "helmet", "", "雪叶套装的头盔，拾取后随冒险装穿戴。"))
	if RunState.has_gear("ember_lantern"):
		entries.append(_item("gear_lantern", "余烬提灯", "lantern", "", "火山工坊获得的随身饰物。"))
	if RunState.has_gear("banquet_medal"):
		entries.append(_item("gear_medal", "终宴徽章", "medal", "", "终宴大厅获得的随身饰物。"))
	return entries


func _meal_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var ids := inv.dish_ids()
	if not hero.pan_dish.is_empty() and not ids.has(hero.pan_dish):
		ids.append(hero.pan_dish)
	for id: String in RunState.guards:
		if not ids.has(id):
			ids.append(id)
	# 按「装哪个槽」排：近身 → 远程 → 防护 → 补给，同档按名字。
	# 火山篇一进来就是 20 多道菜，乱序摆着等于让玩家自己在格子里找。
	var role_rank := {DishRules.MELEE: 0, DishRules.AMMO: 1, DishRules.GUARD: 2, DishRules.SUPPLY: 3}
	ids.sort_custom(func(a: String, b: String) -> bool:
		var ra := int(role_rank.get(DishRules.category(a), 9))
		var rb := int(role_rank.get(DishRules.category(b), 9))
		if ra != rb:
			return ra < rb
		return dish_name(a) < dish_name(b))
	if chapter == 1 and hero.has_meta("opening_combat"):
		var opening = hero.get_meta("opening_combat")
		if opening.stage == opening.ARM_SOUP and inv.dish_count(opening.HOT_SOUP) > 0:
			entries.append(_item("tutorial_soup", "热汤", "soup", "×1", "肯德齐给的热汤。装进锅后出发。", "装进锅", _equip_tutorial_soup.bind(opening)))
		elif opening.stage in [opening.LOADER_ROUTE, opening.LOADER_FIGHT]:
			entries.append(_item("tutorial_soup", "热汤", "soup", "已装锅", "热汤已经装进锅里。"))
		elif opening.stage in [opening.DELIVERY, opening.FIGHT, opening.HAND_OVER]:
			entries.append(_item("tutorial_soup", "给旅人的热汤", "soup", "×1", "带给雪原上的旅人。"))
	for id in ids:
		if id == "snow_tutorial_hot_soup":
			continue
		var data: Array = DISH_DESCRIPTIONS.get(id, ["stew", "收在背包里的料理。"])
		var equipped := id in RunState.guards
		var stock := inv.dish_count(id)
		var badge := "已装备" if equipped else "×%d" % stock
		var description: String = data[1]
		if equipped and stock > 0:
			description += " 背包另有 %d 份。" % stock
		var icon: String = id if id.begins_with("dish_") or id in ["cold","crust","spicy","bitter"] else data[0]
		var entry := _item("meal_" + id, dish_name(id), icon, badge, description)
		var role := DishRules.category(id)
		if not role.is_empty():
			entry["role"] = role
		if chapter == 2 and not DISH_DESCRIPTIONS.has(id):
			entry.description = "在火山工坊的灶上做的。现在吃一份，能顶一阵。"
		if id == Syrup.SYRUP_DISH:
			entry.description = "装到锅上后右键向前泼洒。糖浆会黏住脚步，遇冷会泛起琥珀色的光。"
		elif id in ["fire_ring", "ice_shot"]:
			entry.description = data[1]
		if chapter == 2:
			# 两格各装了什么，背包里要一眼看得出来，否则 1/2 键按下去像在抽卡
			var pan_at: int = int(hero.pan_slots.find(id))
			var ammo_at: int = int(hero.ammo_slots.find(id))
			if pan_at >= 0:
				entry.badge = "锅 %d 号槽 · ×%d" % [pan_at + 1, stock]
			elif ammo_at >= 0:
				entry.badge = "杖 %d 号槽 · ×%d" % [ammo_at + 1, stock]
		elif hero.pan_dish == id:
			entry.badge = "锅右键 · ×%d" % stock
		if not paused_before:
			_set_meal_action(entry, id, equipped)
		entries.append(entry)
	return entries


func _set_meal_action(entry: Dictionary, id: String, equipped: bool) -> void:
	# 能装到锅上的：第一章是糖浆 / 火圈，火山篇再加两道近身料理
	var can_pan: bool = id == Syrup.SYRUP_DISH \
			or (id == "fire_ring" and (chapter == 2 or not hero.pan_dish.is_empty())) \
			or (chapter == 2 and DishRules.is_melee(id))
	if not hero.has_meta("opening_combat") and can_pan:
		var in_pan: bool = chapter == 2 and int(hero.pan_slots.find(id)) >= 0
		entry.action_label = "卸下锅料理" if (in_pan or hero.pan_dish == id) \
				else ("装到锅左键" if chapter == 2 else "装到锅右键")
		entry.action = _select_pan_dish.bind(id)
		if id == Syrup.SYRUP_DISH and chapter != 2 and inv.dish_count(id) > 0:
			entry.secondary_action_label = "食用 · 加速"
			entry.secondary_action = use_food.bind(id)
		return
	if id in GUARDS:
		entry.action_label = "卸下" if equipped else "装备"
		if not equipped and RunState.guards.size() >= 2:
			entry.description += " 两个防护位已满。"
		else:
			entry.action = equip.bind(id)
	elif chapter == 2 and DishRules.is_ammo(id):
		var in_ammo: bool = int(hero.ammo_slots.find(id)) >= 0
		entry.action_label = "卸下法杖弹药" if in_ammo else "装到法杖右键"
		entry.action = _select_ammo_dish.bind(id)
	elif id not in ["fire_ring", "ice_shot"]:
		entry.action_label = "食用"
		if id != "cold" or hero.pan_heat.wash_left <= 0:
			entry.action = use_food.bind(id)


func _select_ammo_dish(id: String) -> void:
	hero.load_ammo_dish(id)
	hero.staff_mode = true
	close()
	if String(hero.ammo_dish).is_empty():
		notice("法杖这一格空着了 · 再点一份装回来")
	else:
		notice("法杖 %d 号槽 · %s" % [int(hero.ammo_slot) + 1, dish_name(id)])


## 1 / 2 切槽：章二固定切锅的两格（法杖那两格交给自动上膛）
func _switch_slot(index: int) -> void:
	var id: String = hero.switch_slot(index)
	var weapon := "锅" if chapter == 2 else ("法杖" if hero.staff_mode else "锅")
	if id.is_empty():
		notice("%s %d 号槽是空的 · Tab 里装一道菜" % [weapon, index + 1])
	else:
		notice("%s %d 号槽 · %s ×%d" % [weapon, index + 1, dish_name(id), inv.dish_count(id)])


## 手上那一格打空、自动换成别的菜时，明确说一句换成了什么
func _show_auto_equip(id: String, staff: bool) -> void:
	if chapter != 2:
		return
	notice("%s自动换成了 %s ×%d" % ["法杖" if staff else "锅",
			dish_name(id), inv.dish_count(id)])


func _select_pan_dish(id: String) -> void:
	var two_slots: bool = chapter == 2 and hero.has_method("load_pan_dish")
	if two_slots:
		hero.load_pan_dish(id)
	else:
		hero.pan_dish = "" if hero.pan_dish == id else id
	hero.staff_mode = false
	close()
	if String(hero.pan_dish).is_empty():
		notice("锅左键 · 空锅只烧机关" if two_slots else "锅右键 · 调味弹")
	elif two_slots:
		notice("锅 %d 号槽 · %s" % [int(hero.pan_slot) + 1, dish_name(String(hero.pan_dish))])
	else:
		notice("锅右键 · " + dish_name(id))


func _item(key: String, title: String, icon: String, badge: String, description: String, action_label := "", action := Callable()) -> Dictionary:
	return {"key": key, "title": title, "icon": icon, "badge": badge, "description": description,
		"action_label": action_label, "action": action}


func _equip_tutorial_soup(opening: Node) -> void:
	if opening.equip_soup():
		close()
		notice("热汤已装进锅")


func build_guide() -> void:
	body.add_child(Book.label("每次操作的火候变化", 23, Book.GOLD))
	line("左键挥锅 +%d　每命中一个敌人再 +%d　单次最多 +%d" % [PanHeat.SWING_HEAT, PanHeat.HEAT_PER_HIT, PanHeat.MAX_SWING_HEAT])
	line("Shift 闪避 −30　成功释放攻击料理通常 −18　受伤 +6")
	body.add_child(Book.rule())

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	body.add_child(columns)

	var stages := VBoxContainer.new()
	stages.custom_minimum_size.x = 460.0
	stages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stages.add_theme_constant_override("separation", 6)
	columns.add_child(stages)
	stages.add_child(Book.label("五档火候", 23, Book.GOLD))
	for row in [
		"冷锅  0–24　挥锅伤害 ×0.6，随身备餐 4 秒",
		"温锅  25–59　挥锅伤害 ×1.0，随身备餐 3 秒",
		"旺火  60–85　挥锅伤害 ×1.25，随身备餐 2 秒。爆炒火圈和冰沙弹每批多做 1 份",
		"过热  86–99　停止自然散热。%.1f 秒内闪避或出餐，降到 85 或以下。期间无法开始随身备餐" % PanHeat.OVERHEAT_SECONDS,
		"糊锅  到 100 或过热倒计时归零。扣 15% 最大生命，火候回到 20。洗锅 4 秒，期间无法攻击和备餐",
	]:
		stages.add_child(Book.paragraph(row, 19, Book.CREAM))

	var controls := VBoxContainer.new()
	controls.custom_minimum_size.x = 340.0
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("separation", 6)
	columns.add_child(controls)
	controls.add_child(Book.label("快捷键", 23, Book.GOLD))
	var shortcuts := [
		"WASD 移动　鼠标转镜头　空格跳跃",
		"F 交互／继续对白　V 挥手",
		"R 备餐　Tab 背包　B 装备",
		"F1 手册　Esc 设置／关闭",
		"H 脱困（回到附近安全位置，不重置进度）",
		"锅　左键挥锅　右键用锅里装的料理（空锅只烧机关）",
		"法杖　按住右键瞄准　左键发射弹药",
		"滚轮上切法杖，下切锅",
		"1 / 2　切换锅、法杖各自的两格料理",
	]
	if chapter == 2:
		shortcuts.append("空槽按 1 / 2 切回来；装菜在 Tab 背包里")
	if chapter == 1:
		shortcuts.append("M 雪原地图　G 雪花指引　J 线索手记")
		shortcuts.append("Enter 乘坐／下摩天轮")
		if hero.has_meta("opening_combat"):
			shortcuts.append("送汤教学　左键翻炒两次，靠近面包时右键泼汤")
	elif chapter == 3:
		shortcuts.append("M 终宴地图")
	for row in shortcuts:
		controls.add_child(Book.paragraph(row, 19, Book.CREAM))


func close() -> void:
	page=""
	shell.hide()
	backdrop.hide()
	get_tree().paused=paused_before
	Input.mouse_mode=was_mouse
	hero.input_latch = true

func line(value: String) -> void:
	body.add_child(Book.label(value,19))

func button(title: String, action: Callable) -> Button:
	var b := Book.button(title,false)
	b.pressed.connect(action)
	body.add_child(b)
	return b

func slider(title: String,group: String,key: String,low: float,high: float,step: float,initial: float) -> void:
	line(title)
	var control := HSlider.new()
	control.min_value=low
	control.max_value=high
	control.step=step
	control.value=settings.get_value(group,key,initial)
	body.add_child(control)
	control.value_changed.connect(func(v): settings.set_value(group,key,v);apply_settings();settings.save("user://kitchen_settings.cfg"))

func recipes() -> Array:
	if chapter == 1 and RunState.chapter_mode and not RunState.snow_route_unlocked:
		var ice_pair: Array = Recipes.RECIPE_DETAILS["ice_shot"].ingredients
		var early := [["ice_shot", "ice_shot", ice_pair[0], ice_pair[1]]]
		if RunState.has_item(Syrup.SNOW_CACHE_FLAG):
			early.append(["caramel_oil", Syrup.SYRUP_DISH, "butter", "sugar"])
		return early
	var result := []
	for id in Recipes.RECIPE_DETAILS:
		var pair: Array = Recipes.RECIPE_DETAILS[id].ingredients
		if pair.size()==2: result.append([id,id,pair[0],pair[1]])
	for data in FoodData.RECIPES: result.append([data.id,data.dish,data.inputs[0],data.inputs[1]])
	for id in DARK: result.append([DARK[id][0],DARK[id][0],FoodData.BURNT,id])
	return result

func dish_name(id: String) -> String:
	for item in DARK.values():
		if item[0]==id: return item[1]
	return FoodData.dish_name(id)

func select_ingredient(id: String) -> void:
	if first=="":
		first=id
		show_page.call_deferred("试做")
		return
	# 开火前先查拦截原因，直接写在试做页里（HUD 提示容易被忽略）
	var blocker := _cook_block_reason()
	if blocker != "":
		try_note = blocker
		show_page.call_deferred("试做")
		return
	for data in recipes():
		if [first,id].has(data[2]) and [first,id].has(data[3]):
			start(data)
			return
	start(["","","%s" % first,id])

func _cook_block_reason() -> String:
	if hero.has_meta("opening_combat"): return "送汤教学还没完成，教学期间无法备餐（先按提示完成教学）"
	if hero.hero_motion != null and not hero.hero_motion.wardrobe.pan_received: return "还没拿到平底锅，无法备餐"
	if not job.is_empty(): return "正在烹饪中，稍等"
	if hero.pan_heat.wash_left > 0.0: return "锅正在洗（%.1f 秒），洗完再试" % hero.pan_heat.wash_left
	if not at_station() and hero.pan_heat.value > PanHeat.OVERHEAT_LIMIT: return "锅过热，先闪避降温再备餐"
	return ""

func start(data: Array) -> void:
	if hero.has_meta("opening_combat"):
		notice("战斗中无法备餐")
		return
	if hero.hero_motion != null and not hero.hero_motion.wardrobe.pan_received:
		notice("先把锅从桌上拿起来")
		return
	if not job.is_empty():
		notice("正在烹饪中")
		return
	if not inv.has_ingredient(data[2]) or not inv.has_ingredient(data[3]):
		notice("食材不足")
		return
	var station := at_station()
	if hero.pan_heat.wash_left > 0.0:
		notice("锅正在洗，稍等")
		return
	if not station and hero.pan_heat.value > PanHeat.OVERHEAT_LIMIT:
		notice("锅过热，先降温或闪避")
		return
	job=data
	full_time=2.0 if station or hero.pan_heat.has_wok_breath() else (4.0 if hero.pan_heat.is_cold() else 3.0)
	remaining=full_time
	quantity=1
	if data[1]=="ice_shot": quantity=6 if station else 3
	if data[1]=="fire_ring": quantity=3 if station else 1
	if not station and hero.pan_heat.has_wok_breath() and data[1] in ["ice_shot","fire_ring"]: quantity+=1
	close()
	hero.staff_mode=false
	hero.cooking=true
	hero.play_hero_action(&"PanSwing")
	pot_fx=Node3D.new()
	hero.add_child(pot_fx)
	pot_fx.position=Vector3(0.48,0.85,-0.48)
	for id in [data[2],data[3]]:
		var bit:=MeshInstance3D.new()
		var sphere:=SphereMesh.new()
		sphere.radius=0.075
		sphere.height=0.12
		bit.mesh=sphere
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color(preload("res://scripts/hud.gd").INGREDIENT_COLORS.get(id,"f2c785"))
		bit.material_override=mat
		pot_fx.add_child(bit)

func _physics_process(delta: float) -> void:
	if job.is_empty() or get_tree().paused: return
	if not hero.cooking or hero.health<=0 or hero.pan_heat.wash_left>0 or Input.get_vector("move_left","move_right","move_forward","move_back") != Vector2.ZERO or Input.is_action_just_pressed("dodge") or Input.is_action_just_pressed("jump"):
		finish()
		return
	remaining-=delta
	var angle: float = (full_time-remaining)*8
	for i in pot_fx.get_child_count():
		var phase := angle+i*PI
		pot_fx.get_child(i).position=Vector3(cos(phase)*0.12,absf(sin(phase))*0.24,sin(phase)*0.1)
	if remaining>0: return
	if inv.take_pair(job[2],job[3]):
		if job[0]=="":
			inv.add_ingredient(FoodData.BURNT)
			notice("糊掉的东西")
		else:
			var lucky := RunState.consume_lucky_cooking_bonus()
			var output := quantity + (1 if lucky else 0)
			inv.add_dish(job[1],output)
			RunState.record_cooked_recipe(job[0])
			notice(("幸运鳞片 · 额外一份！ " if lucky else "") + ("%s ×%d" % [dish_name(job[1]),output]))
		RunState.save_progress()
	finish()

func finish() -> void:
	hero.cooking=false
	job=[]
	if is_instance_valid(pot_fx): pot_fx.queue_free()

func equip(id: String) -> void:
	if id in RunState.guards:
		RunState.guards.erase(id)
		inv.add_dish(id)
	elif RunState.guards.size()<2 and hero.spend_dish(id):
		RunState.guards.append(id)
		# 只有火山篇的防护菜有对应的护环演出；第一章那四道老菜保持原样不演
		if chapter == 2:
			DishVisual.guard_equip(hero, id)
	RunState.save_progress()

func use_food(id: String) -> void:
	if id=="cold" and hero.pan_heat.wash_left>0: return
	if DishRules.is_supply(id) and float(hero.timed.get("supply_locked", 0.0)) > 0.0:
		notice("刚吃太饱了，等一会儿再吃。")
		return
	if not hero.spend_dish(id): return
	if DishRules.is_supply(id):
		DishRules.use_supply(hero, id)
		if chapter == 2:
			DishVisual.supply_use(hero, id)
		RunState.save_progress()
		notice("吃了一份%s。" % FoodData.dish_name(id))
		return
	match id:
		"cold": hero.pan_heat.adjust(-30);hero.timed[id]=3.0
		"crust": hero.crust_hits=2;hero.timed[id]=10.0
		"spicy": hero.spicy_shots=3
		"dish_snow_night_honey_milk": hero.heal(hero.max_health * 0.20)
		"bitter","dish_lava_pudding": hero.timed[id]=4.0
		"dish_tent_soup": hero.timed[id]=8.0
		"dish_smooth_sauce": hero.timed[id]=8.0
		_: hero.timed[id]=10.0
	RunState.save_progress()
	if chapter == 2:
		notice("吃了一份%s。" % FoodData.dish_name(id))

func at_station() -> bool:
	return chapter == 1 and bool(host.shelter_active)

func _show_missing_attack_dish(id: String) -> void:
	match id:
		Syrup.SYRUP_DISH:
			notice("糖浆已用完 · 用黄油和糖补做焦香糖油")
			return
		"syrup_blocked":
			notice("前方被挡住了，换个方向泼糖浆")
			return
		"syrup_overlap":
			notice("这里已有糖浆，换一处落点")
			return
	if chapter == 2:
		match id:
			"ice_shot": notice("冰沙弹用完了 · 回灶上做一份，或换别的远程菜")
			"fire_ring": notice("爆炒火圈用完了 · 回灶上做一份")
			"ammo_empty": notice("法杖上没货了 · 回灶上做，装好的会自动补")
			_: notice("%s 用完了 · 这一下退回挥锅，回灶上补一份" % dish_name(id))
		return
	if id == "ice_shot":
		notice("冰沙弹已用完 · 滚轮向下切锅，或按 Tab 备餐")
	else:
		notice("没有爆炒火圈 · 左键仍可挥锅，按 Tab 可备餐")

func notice(message: String) -> void:
	if chapter == 1: host.hud.show_notice(message)
	elif chapter == 2 and host != null and host.has_method("_notice"): host.call("_notice", message)
	elif host.has_method("show_notice"): host.show_notice(message)
	elif host.has_method("_show_notice"): host._show_notice(message)
	elif host.has_method("_notice"): host._notice(message)

func leave_game() -> void:
	get_tree().paused=false
	if host.has_method("_return_to_title"): host._return_to_title()
	else: get_tree().change_scene_to_file("res://scenes/front_end.tscn")

func _input(event: InputEvent) -> void:
	if not is_instance_valid(hero): return
	if chapter == 3 and page=="" and (host.panel.visible or host.map_open or host.design_view): return
	if chapter == 1 and page=="" and (host.cinematic_entry or host.recipe_arrival_active): return
	if chapter == 1 and page == "" and host.shelter_dialogue_active and not event.is_action_pressed("pause"):
		if not event is InputEventKey or (event.keycode != KEY_TAB and event.physical_keycode != KEY_TAB):
			return
	if handle(event):
		get_viewport().set_input_as_handled()

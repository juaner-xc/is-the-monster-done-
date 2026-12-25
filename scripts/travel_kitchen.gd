extends CanvasLayer

const Session = preload("res://scripts/cooking_session.gd")
const Balance = preload("res://scripts/combat_balance.gd")
const Sfx = preload("res://scripts/ui_sfx.gd")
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
const GUARDS := ["pastry_shield","baked_sweet_potato","dark_dish"]
var host
var hero
var page := ""
var shell := ColorRect.new()
var body := VBoxContainer.new()
var scroll := ScrollContainer.new()
var first := ""
var try_note := ""
var job: Array = []
var has_stirred := false
var cook_progress := 0.0
var stir_lock := 0.0
var toss := 0.0
var toss_direction := 1.0
var prior_staff := false
var second := ""
var steam: GPUParticles3D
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
var settings_corner: Button
var _settings_hero_mode := Node.PROCESS_MODE_INHERIT
var _settings_owns_hero_mode := false

const DISH_DESCRIPTIONS := {
	FoodData.SYRUP_TOOL: ["sauce", "机关用糖浆，不可食用；可在糖浆补给点补充。"],
	FoodData.HOT_SPRING_TEA: ["pudding", "饮用后立刻恢复 15% 最大生命。"],
	FoodData.HOT_SPRING_CREAM: ["pudding", "食用后立刻恢复 28% 最大生命。"],
	"fire_ring": ["fire_ring", "锅模式下右键释放，对周围敌人造成范围伤害。"],
	"ice_shot": ["ice_shot", "先在料理背包装填到法杖，杖头会悬浮一碗冰沙。右键瞄准，左键发射；每发消耗一份，剩余库存自动续装。"],
	FoodData.HEAT_SHOT: ["spicy", "在圣诞小镇雪夜奇物当铺购买。先装备至法杖，右键瞄准积雪、左键发射；命中积雪后飞行锅自动收集蒸汽。与冰沙弹独立。"],
	"pastry_shield": ["pastry_shield", "装备后受到的伤害降低 8%。"],
	"baked_sweet_potato": ["baked_sweet_potato", "装备后提高 10 点生命上限，受到的伤害降低 8%。"],
	"dark_dish": ["dark_dish", "装备后伤害提高 28%，生命上限降低 8 点。"],
	"cold": ["ice_shot", "食用后立刻降低 30 点锅温。洗锅期间无法食用。"],
	"crust": ["pastry_shield", "食用后获得两次防护，最多持续 10 秒。"],
	"spicy": ["fire_ring", "食用后强化接下来三次攻击料理。"],
	"bitter": ["pudding", "4 秒内持续回血，期间移动变慢。"],
	"dish_tent_soup": ["pudding", "喝一口就暖起来：8 秒内持续回血。"],
	# ---- 火山篇 4 道 ----
	"dish_kebab": ["stew", "装到锅左键。以自己为圆心 4 米的火圈（360°），命中后还会烧一阵。"],
	"dish_curry_rice": ["stew", "装到锅左键。瞄准地面显示范围圈，左键释放；范围内的敌人受伤并被黏住脚步。"],
	"dish_pizza": ["stew", "远程散射弹药，不可食用。装填法杖后右键瞄准、左键发射。每次消耗1份，射出3颗金色弹，每颗造成50%远程伤害。"],
	"dish_corn_tortilla": ["stew", "远程穿透弹药，不可食用。装填法杖后右键瞄准、左键发射，每次消耗1份，最多命中3个敌人。"],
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
	# 列表（4 道火山菜 + 7 样料）一定比这页高，必须能滚；滚动条给到看得见的宽度，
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
	settings.load("user://kitchen_settings.cfg")
	apply_settings()
	_build_settings_corner()
	_sync_cooking_meter_unlock()

func _build_settings_corner() -> void:
	settings_corner = Button.new()
	settings_corner.name = "SettingsCorner"
	settings_corner.text = "设置 · Esc"
	settings_corner.tooltip_text = "按住 Alt 释放鼠标，点击设置；也可直接按 Esc"
	settings_corner.focus_mode = Control.FOCUS_NONE
	settings_corner.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	settings_corner.add_theme_font_size_override("font_size", 15)
	settings_corner.add_theme_color_override("font_color", Color("f3e5c6"))
	var gear := Image.new()
	gear.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24"><g fill="none" stroke="#e8d1a0" stroke-width="2" stroke-linecap="round"><circle cx="12" cy="12" r="6"/><circle cx="12" cy="12" r="2.5"/><path d="M12 2v4m0 12v4M2 12h4m12 0h4M5 5l3 3m8 8l3 3M5 19l3-3m8-8l3-3"/></g></svg>')
	settings_corner.icon = ImageTexture.create_from_image(gear)
	for mode in ["normal", "hover", "pressed"]:
		var style := Book.style(Color("1c3039ed") if mode == "normal" else Color("375363"), Color("aac1ca"), 0)
		style.set_corner_radius_all(6)
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.shadow_size = 3
		settings_corner.add_theme_stylebox_override(mode, style)
	add_child(settings_corner)
	settings_corner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	settings_corner.offset_left = -152
	settings_corner.offset_right = -26
	settings_corner.offset_top = 20
	settings_corner.offset_bottom = 58
	settings_corner.pressed.connect(_open_settings_corner)
	var hint := Book.label("Alt 释放鼠标", 12, Color("e0e3db"))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.position = Vector2(-106, 6)
	hint.size = Vector2(102, 26)
	settings_corner.add_child(hint)


func _settings_corner_available() -> bool:
	if not get_tree().get_nodes_in_group("magic_call_gate").is_empty() or not get_tree().get_nodes_in_group("ch02_transition_active").is_empty():
		return false
	if not is_instance_valid(hero) or not is_instance_valid(host) or DeathRespawn.active or hero.health <= 0:
		return false
	if not page.is_empty() or get_tree().paused or hero.cooking:
		return false
	if hero.camera != null and hero.camera.cinematic_locked:
		return false
	if chapter == 1:
		return not host.is_snow_objective_obscured() and not host.map_open and not hero.has_meta("dounai_flight")
	if chapter == 2:
		return not host.riding and not host._entry_handoff_active and not hero.movement_locked and not host._ch02_map_open() and (host.workshop_hub == null or not host.workshop_hub.is_story_ui_open()) and (host.abandoned_warehouse == null or not host.abandoned_warehouse.is_reading())
	return not host.cinematic_active and not host.panel.visible and not host.map_open and not host.design_view and not host.seated


func _open_settings_corner() -> void:
	if _settings_corner_available():
		_settings_hero_mode = hero.process_mode
		_settings_owns_hero_mode = true
		hero.process_mode = Node.PROCESS_MODE_PAUSABLE
		show_page("设置")
		settings_corner.hide()


func _sync_cooking_meter_unlock() -> void:
	if is_instance_valid(hero) and is_instance_valid(hero.get("pan_heat")):
		hero.pan_heat.set_cooking_meter_unlocked(RunState.magic_recipe_received, Session.READY_FROM, Session.READY_TO)


func _process(delta: float) -> void:
	_sync_cooking_meter_unlock()
	if is_instance_valid(settings_corner):
		settings_corner.visible = _settings_corner_available()
		if is_instance_valid(hero) and is_instance_valid(hero.camera):
			hero.camera.set_meta("settings_cursor", settings_corner.visible)
	wheel_latch = maxf(0.0, wheel_latch - delta)
	aim_reticle.visible = is_instance_valid(hero) and hero.staff_mode and not hero.has_meta("steam_pan_trial") \
		and not hero.cooking and page.is_empty() and not get_tree().paused \
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)


func apply_settings() -> void:
	var volume := float(settings.get_value("audio","volume",0.8))
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(0.001,volume)))
	AudioServer.set_bus_mute(0,volume <= 0)
	hero.camera.sensitivity = float(settings.get_value("view","sensitivity",0.0025))
	if chapter == 1 and is_instance_valid(host):
		var weather: Node = host.get_node_or_null("SnowWorld/SnowWeatherController")
		if weather != null and weather.has_method("set_graphics_settings"):
			weather.set_graphics_settings(int(settings.get_value("graphics","quality",1)), bool(settings.get_value("graphics","native_resolution",false)))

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
		if chapter == 2 and key not in [KEY_TAB, KEY_B, KEY_F1, KEY_1, KEY_2, KEY_R] and not (key == KEY_ESCAPE and not page.is_empty()):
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
			if chapter == 1 and page.is_empty() and not get_tree().paused and RunState.has_item("_dounai_cook_pending") and not RunState.has_item("_dounai_first_cooked"):
				var master := host.get_node_or_null("SnowWorld/IceCastleMaster") as Node3D
				if is_instance_valid(master) and master.near_cooking_stove():
					master.prepare_first_cooking()
					host.open_recipe_cook(false, false, true)
					return true
			if page in ["备餐", "试做"]:
				close()
				return true
			# 从空状态或任意已开面板都能直接切到备餐（不再要求 page == ""）
			var can_open: bool = not hero.cooking and not hero.has_meta("opening_combat") and (chapter != 2 or not hero.movement_locked)
			can_open = can_open and not (get_tree().paused if page.is_empty() else paused_before)
			if can_open:
				if page.is_empty() and not _can_start_exploring():
					return false
				first = ""
				second = ""
				if chapter == 1 and not RunState.magic_recipe_received:
					show_page("备餐")
				else:
					show_page("试做")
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
				return false # Esc is reserved for dialogue / closing the current page.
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
			if wheel_latch > 0.0: return true
			wheel_latch = WHEEL_LATCH
			hero.staff_mode = event.button_index == MOUSE_BUTTON_WHEEL_UP
			return true
		if wheel_latch > 0.0: return true
		if not hero.has_meta("opening_combat") and (hero.staff_mode or RunState.has_gear("snowleaf") or (chapter == 3 and hero.staff_ammo_available("ice_shot"))):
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
			if chapter == 1:
				_build_graphics_settings()
			var save_button := button("保存旅程", func(): pass)
			save_button.pressed.connect(func():
				var result := RunState.save_progress()
				save_button.text = "已保存 · 继续旅程" if result == OK else "保存失败 · 点击重试")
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
			button("自主烹饪 · 选择两种食材", _open_trial)
			for data in recipes():
				if data[0] in RunState.cooking_journal or (String(data[0]) in ["kebab", "curry_rice"] and Ch02State.recipe_unlocked(String(data[0]))):
					var b := button("%s　%s + %s" % [dish_name(data[1]),FoodData.ingredient_name(data[2]),FoodData.ingredient_name(data[3])],start.bind(data))
					b.disabled = not inv.has_ingredient(data[2]) or not inv.has_ingredient(data[3]) or hero.pan_heat.value > PanHeat.OVERHEAT_LIMIT or hero.pan_heat.wash_left > 0.0
			if RunState.cooking_journal.is_empty(): line("先试做一道料理，记录新的配方。")
		"试做":
			if try_note != "":
				body.add_child(Book.label(try_note,19,Color("e8b34b")))
				try_note = ""
			button("查看已记录食谱", show_page.bind("备餐"))
			line("锅内食材：%s  +  %s" % [FoodData.ingredient_name(first) if first != "" else "空", FoodData.ingredient_name(second) if second != "" else "空"])
			if first != "" and second != "":
				var row := Session.match_pair(first, second, chapter)
				line("预计：%s" % ("未知配方 · 可能糊锅" if row.is_empty() else dish_name(row[1])+" · "+Session.heat_hint(row[1])))
				button("投入锅中 · 开始翻炒", _start_selected)
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 8)
			grid.add_theme_constant_override("v_separation", 8)
			body.add_child(grid)
			for id in inv.ingredient_ids():
				var selected := id in [first, second]
				var b := Book.button("%s  ×%d %s" % [FoodData.ingredient_name(id),inv.ingredient_count(id),"✓" if selected else ""],false)
				b.custom_minimum_size = Vector2(280, 52)
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var icon_path := "res://assets/ui/inventory_icons/" + id + ".png"
				if ResourceLoader.exists(icon_path):
					b.icon = load(icon_path)
					b.expand_icon = true
				b.pressed.connect(select_ingredient.bind(id))
				grid.add_child(b)
				b.disabled = not selected and second != ""
			if inv.ingredient_ids().is_empty():
				line("还没有食材 · 通过魔力凝材三选一获得。")
			if first != "":
				button("清空食材", func(): first=""; second=""; try_note=""; show_page.call_deferred("试做"))
	# 退出键不再挂在 body 末尾（配方一多就滚出屏幕），改由页脚那颗常驻按钮负责。

func _open_trial() -> void:
	if chapter == 1 and not RunState.magic_recipe_received:
		return
	first = ""
	second = ""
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
	"penguin_keepsake": ["企鹅纪念徽记","企鹅纪念徽记","三份雪原企鹅礼物的纪念。","document"],
	"milkfish_keepsake": ["奶鱼纪念鳞片","奶鱼纪念鳞片","冰湖的幸运女神留下的收藏品。","document"],
	"snow_music_keepsake": ["风雪中的旋律","音乐收藏","圣诞小镇的演奏纪念。","document"],
	RunState.LAKESIDE_FIREWOOD: ["湖边干柴","干柴","从湖西岸旁的小树林拾来的干柴，可以用来点燃湖边的旧灶台。","fuel"],
	RunState.LIGHTNING_WOOD: ["雷击木","雷击木","雪原的树被落雷劈断后掉下的木枝。焦黑的裂纹间还留着一点蓝光。","fuel"],
	"lucky_scale": ["幸运鳞片","幸运鳞片","幸运女神奶鱼赠送的金色鳞片。下一次成功合成料理时，额外获得一份；失败不会消耗祝福。"],
	"snow_freight_tag": ["第07线旧货签","旧货签","失控搬运机掉落的旧货签，记录第07运输线。可与礼堂收藏的线索比对。"],
	"ice_castle_keys": ["冰堡钥匙","冰堡钥匙","从翻倒的运输车旁的车轮底下取出。钥匙柄上刻着一座小城堡。"],
	"snow_old_crate_key": ["旧货箱钥匙","货箱钥匙","从歪倒的路标下找到。可开启雪地运输车旁的锁箱。"],
	"snow_transport_manifest": ["第07线运输货单","运输货单","从冻结补给车的货箱中获得。线路编号为07，目的地被墨迹涂抹。"],
	"snow_transport_record": ["第07线随车运输记录","运输记录","在喷孢蘑菇退去后从货箱底取出，确认山口有一条能继续前进的旧接驳道。"],
	"snow_hall_half_tag": ["半张货签·残留07","半张货签","从雪原礼堂的木制相框下取出。保留残缺的07编号与交弧印记，可用于比对路线图。"],
	"old_transport_map": ["旧运输路线图","路线图","豆奶送的雪原路线图。按 M 查看地标；飞行锅试飞后可前往山口。礼堂原图与货车线索可自由调查。"],
	"old_recipe_book": ["旧食谱·旅途料理手札","料理手札","豆奶赠送的旧手札。最初只收录冰沙弹，可在旅途中记录新配方。"],
	"coins": ["豆奶给的零钱","委托零钱","豆奶交托的零钱，用于购买火柴。与普通金币分开记录。"],
	"matches": ["干燥的火柴","火柴","在圣诞小镇买到的干燥火柴，带回冰堡门房给豆奶。"],
	"gacha_coin": ["扭蛋币","扭蛋币","开场补给箱会送一枚。雪原敌人也会掉落，靠近后按 F 拾取。可在圣诞小镇的扭蛋机使用。"],
	"reins": ["驯鹿缰绳","驯鹿缰绳","旧日旅途留下的纪念物，雪橇乘坐已不再需要缰绳。"],
	"fuel": ["热气球燃油","燃油","热气球出行所需的燃料。"],
	"ferris_ticket": ["摩天轮门票","摩天轮票","持有后可在雪原摩天轮入口乘坐。把耄耋的三只雪球滚桶全打响就能拿到。"],
	"protective_gear": ["滑雪护具","滑雪护具","用于雪地滑行的防护用品。"],
	RunState.FROST_RECIPE_FRAGMENT: ["黄金食谱残页（雪原温泉）","食谱残页",RunState.FROST_RECIPE_INSCRIPTION,"document"],
	"ch02_wc073_manifest": ["W-C073 货单","运输记录","第07线：从人类世界运来的废弃料理设备与淘汰料理助手，送往火山工坊。","document"],
	"ch02_rift_manuscript": ["末席路线图与手稿","旧手稿","路线图的尽头标注着末席。手稿上写着：我怕它以为，我不回来了。","document"],
	"ch02_magic_research": ["魔法研究手稿","料理研究","魔法汤试验记录，金色魔力可连接两个世界。","document"],
	"ch02_warming_lamp": ["保温灯","魔法实验","稳定魔法汤余温的灯。","document"],
	"ch02_golden_recipe_page": ["黄金食谱残页","黄金食谱","后半页指向终宴大厅。","document"],
	"ch02_magic_communicator": ["旧式魔法通讯仪","剧情道具","陶陶第一次分别时送给奶蛙的旧式通讯设备。火山工坊期间按 T 联系陶陶，离开工坊后作为纪念保留。","document"],
	"ch02_repair_lamp": ["检修灯","剧情道具","陶陶交给奶蛙的工坊检修灯，照亮前往终宴大厅的道路。","document"],
	"ch02_taotao_farewell_box": ["陶陶的临别饭盒","临别饭盒","盒盖上写着：奶蛙的。留着，别收。这回不用排队了。","document"],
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
		var icon: String = data[3] if data.size() > 3 else (id if known else "document")
		var entry := _item("quest_" + id,data[0],icon,"×%d" % count,data[2])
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
		var used := int(RunState.cooking_consumed.get(id, 0))
		if used > 0:
			description += "\n本次旅途烹饪消耗：%d 份" % used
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
	if chapter == 1 and hero.has_method("use_curio"):
		for id in ["spring_boots", "clockwork_deer"]:
			if not RunState.curio_owned.has(id):
				continue
			var active: bool = hero.get("_curio_mode") == id
			var boots: bool = id == "spring_boots"
			var title := "弹簧蛙靴" if boots else "焦糖机械鹿"
			var description := "Space 高跳，空中再按一次二段跳。Z 穿戴或收回。" if boots else "WASD 快速骑乘，Space 跳跃。X 骑乘或收回。山口烤炉附近自动收回。"
			var action_label := "收回" if active else ("穿戴蛙靴" if boots else "骑乘机械鹿")
			entries.append(_item("gear_" + id, title, id, "使用中" if active else "已拥有", description, action_label, _use_curio.bind(id) if not paused_before else Callable()))
	return entries


func _use_curio(id: String) -> void:
	close()
	hero.use_curio(id)


func _meal_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var ids := inv.dish_ids()
	# 已装填、已获得过的弹药在零库存时仍可查看或卸下；终宴备用冰弹也可装填。
	if (inv.dishes.has("ice_shot") or hero.staff_ammo == "ice_shot" or hero.staff_ammo_available("ice_shot")) and not ids.has("ice_shot"):
		ids.append("ice_shot")
	if chapter == 1 and (inv.dishes.has(FoodData.HEAT_SHOT) or hero.staff_ammo == FoodData.HEAT_SHOT):
		if not ids.has(FoodData.HEAT_SHOT):
			ids.append(FoodData.HEAT_SHOT)
	if not hero.pan_dish.is_empty() and not ids.has(hero.pan_dish):
		ids.append(hero.pan_dish)
	if chapter != 2 and DishRules.is_ammo(hero.staff_ammo) and not ids.has(hero.staff_ammo):
		ids.append(hero.staff_ammo)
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
		if FoodData.RETIRED_DESSERT_DISHES.has(id) or (id.begins_with("dish_") and FoodData.RETIRED_VOLCANO_RECIPES.has(id.trim_prefix("dish_"))):
			continue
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
			entry.description = "装到锅上后向前泼洒。糖浆遇冰凝固成可踩踏的平台，遇火融化。不可食用。"
		elif id in ["fire_ring", "ice_shot", FoodData.HEAT_SHOT]:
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
		if chapter != 2 and _is_staff_ammo(id) and hero.staff_ammo == id:
			entry.badge = ("已装填 · ×%d" if hero.staff_ammo_available(id) else "法杖空仓 · ×%d") % stock
		if chapter == 3 and id == "ice_shot" and stock == 0 and hero.staff_ammo_available(id):
			entry.badge = "终宴备用" if hero.staff_ammo != id else "已装填 · 备用"
			entry.description += " 终宴机关提供备用冰沙弹。"
		if not paused_before:
			_set_meal_action(entry, id, equipped)
		entries.append(entry)
	return entries


func _is_staff_ammo(id: String) -> bool:
	return DishRules.is_ammo(id) or id == "ice_shot" or (chapter == 1 and id == FoodData.HEAT_SHOT)


func _set_meal_action(entry: Dictionary, id: String, equipped: bool) -> void:
	if chapter != 2 and _is_staff_ammo(id) and not hero.has_meta("opening_combat"):
		if hero.staff_ammo == id:
			entry.action_label = "卸下弹药"
			entry.action = _unload_staff_ammo
			return
		var has_staff: bool = RunState.has_gear("snowleaf") or chapter != 1
		entry.action_label = "装到法杖左键" if DishRules.is_ammo(id) else "装填到法杖"
		if has_staff and hero.staff_ammo_available(id):
			entry.action = _select_staff_ammo.bind(id)
		elif not has_staff:
			entry.description += " 先取得红果木杖。"
		else:
			entry.description += " 弹药不足，无法装填。"
		return
	# 能装到锅上的：第一章是糖浆 / 火圈，火山篇再加两道近身料理
	var can_pan: bool = id == Syrup.SYRUP_DISH \
			or (id == "fire_ring" and (chapter == 2 or not hero.pan_dish.is_empty())) \
			or (chapter == 2 and DishRules.is_melee(id))
	if not hero.has_meta("opening_combat") and can_pan:
		var in_pan: bool = chapter == 2 and int(hero.pan_slots.find(id)) >= 0
		entry.action_label = "卸下锅料理" if (in_pan or hero.pan_dish == id) \
				else "装到锅右键"
		entry.action = _select_pan_dish.bind(id)
		return
	if id in GUARDS:
		entry.action_label = "卸下" if equipped else "装备"
		if not equipped and RunState.guards.size() >= 2:
			entry.description += " 两个防护位已满。"
		else:
			entry.action = equip.bind(id)
	elif chapter == 2 and (DishRules.is_ammo(id) or id == "ice_shot"):
		var in_ammo: bool = int(hero.ammo_slots.find(id)) >= 0
		entry.action_label = "卸下法杖弹药" if in_ammo else "装到法杖左键"
		if in_ammo or hero.staff_ammo_available(id):
			entry.action = _select_ammo_dish.bind(id)
		else:
			entry.description += " 弹药不足，无法装填。"
	elif DishRules.is_ammo(id) or DishRules.is_melee(id):
		entry.action_label = "不可食用"
		if DishRules.is_melee(id) and chapter != 2:
			entry.description += " 此料理的锅技能在火山工坊使用。"
	elif id not in ["fire_ring", "ice_shot", FoodData.HEAT_SHOT]:
		entry.action_label = "食用"
		if id != "cold" or hero.pan_heat.wash_left <= 0:
			entry.action = use_food.bind(id)


func _select_staff_ammo(id: String) -> void:
	if not _is_staff_ammo(id) or not hero.load_staff_ammo(id):
		return
	close()
	notice("已装填法杖 · %s" % dish_name(id))


func _unload_staff_ammo() -> void:
	hero.unload_staff_ammo()
	close()
	notice("已卸下法杖弹药")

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
	var weapon := "法杖" if hero.staff_mode else "锅"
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
		notice("锅右键 · 空锅只烧机关" if two_slots else "锅右键 · 调味弹")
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
		"冷锅  0–24　挥锅伤害 ×%.2f，适合冰沙弹" % PanHeat.COLD_DAMAGE_SCALE,
		"温锅  25–59　挥锅伤害 ×%.2f，适合烤红薯等" % PanHeat.WARM_DAMAGE_SCALE,
		"旺火  60–85　挥锅伤害 ×%.2f，适合爆炒火圈等" % PanHeat.WOK_DAMAGE_SCALE,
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
		"R 自主烹饪　Tab 背包　B 装备",
		"烹饪　左键翻炒，熟度进入绿色区间且火候合适时右键出餐",
		"F1 手册　Esc 设置 / 关闭　Alt 释放鼠标",
		"H 脱困（回到附近安全位置，不重置进度）",
		"锅　左键挥锅　右键放爆炒火圈",
		"法杖　Tab 装填料理　右键瞄准　左键发射",
		"获得法杖后　滚轮上切法杖，下切锅",
		"第二章 1 / 2 切换当前武器的料理槽",
	]
	if chapter == 2:
		shortcuts.append("空槽按 1 / 2 切回来；装菜在 Tab 背包里")
	if chapter == 1:
		shortcuts.append("Tab → 料理　装填冰沙弹／热弹到法杖")
		shortcuts.append("M 雪原地图　G 雪花指引　J 线索手记")
		shortcuts.append("Enter 乘坐／下摩天轮")
		shortcuts.append("Z 弹簧蛙靴 / X 机械鹿（购买后） · Space 跳跃")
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
	if _settings_owns_hero_mode:
		hero.process_mode = _settings_hero_mode
		_settings_owns_hero_mode = false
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


func _build_graphics_settings() -> void:
	line("第一章画质")
	var select := OptionButton.new()
	select.add_item("低 · 流畅优先",0)
	select.add_item("中 · 平衡",1)
	select.add_item("高 · 完整效果",2)
	select.selected = clampi(int(settings.get_value("graphics","quality",1)),0,2)
	body.add_child(select)
	select.item_selected.connect(func(index):
		settings.set_value("graphics","quality",select.get_item_id(index))
		apply_settings()
		settings.save("user://kitchen_settings.cfg"))
	var native := CheckButton.new()
	native.text = "原生 3D 分辨率（关闭降分辨率）"
	native.button_pressed = bool(settings.get_value("graphics","native_resolution",false))
	body.add_child(native)
	native.toggled.connect(func(enabled):
		settings.set_value("graphics","native_resolution",enabled)
		apply_settings()
		settings.save("user://kitchen_settings.cfg"))
	line("F3 查看帧率、绘制调用、帧耗时及远景树木批次。")

func recipes() -> Array:
	return Session.entries(chapter)

func dish_name(id: String) -> String:
	for item in DARK.values():
		if item[0]==id: return item[1]
	return FoodData.dish_name(id)

func _can_start_exploring() -> bool:
	if not is_instance_valid(hero) or hero.health <= 0 or hero.cooking or hero.has_meta("steam_pan_trial") or hero.has_meta("dounai_flight"):
		return false
	if chapter == 1:
		return host.can_use_snow_side_activity() and not hero.in_water and not hero.climbing
	if chapter == 2:
		return not host.riding and not host._entry_handoff_active and not hero.movement_locked and not host._ch02_map_open() and (host.workshop_hub == null or not host.workshop_hub.is_story_ui_open())
	return not host.seated and not host.cinematic_active and not host.map_open

func select_ingredient(id: String) -> void:
	if id == first:
		first = second
		second = ""
	elif id == second:
		second = ""
	elif first == "":
		first = id
	elif second == "":
		second = id
	show_page.call_deferred("试做")

func _start_selected() -> void:
	var blocker := _cook_block_reason()
	if blocker != "":
		try_note = blocker
		show_page.call_deferred("试做")
		return
	var candidate := FoodData.find_recipe(first, second)
	if chapter == 2 and candidate.get("id", "") in ["kebab", "curry_rice"] and not Ch02State.recipe_unlocked(String(candidate.get("id", ""))):
		try_note = "先调查紫帐篷旧木桌上的初代魔法师料理手稿。食材没有消耗。"
		show_page.call_deferred("试做")
		return
	var row := Session.match_pair(first, second, chapter)
	start(row if not row.is_empty() else ["", "", first, second])

func _cook_block_reason() -> String:
	if hero.has_meta("opening_combat"): return "送汤教学还没完成，教学期间无法备餐（先按提示完成教学）"
	if hero.hero_motion != null and not hero.hero_motion.wardrobe.pan_received: return "还没拿到平底锅，无法备餐"
	if not job.is_empty(): return "正在烹饪中，稍等"
	if hero.pan_heat.wash_left > 0.0: return "锅正在洗（%.1f 秒），洗完再试" % hero.pan_heat.wash_left
	if hero.pan_heat.value > PanHeat.OVERHEAT_LIMIT: return "锅过热，先闪避降温再备餐"
	return ""

func start(data: Array) -> void:
	var blocker := _cook_block_reason()
	if blocker != "":
		notice(blocker)
		return
	if not inv.has_ingredient(data[2]) or not inv.has_ingredient(data[3]) or data[2] == data[3]:
		notice("食材不足")
		return
	job = data
	has_stirred = false
	cook_progress = 0.0
	stir_lock = 0.0
	toss = 0.0
	prior_staff = hero.staff_mode
	close()
	hero.staff_mode = false
	hero.cooking = true
	_build_cooking_visuals()
	Sfx.play_pickup(self)
	_show_cooking_status()

func _build_cooking_visuals() -> void:
	var pan: Node3D = hero.hero_motion.wardrobe.pan if hero.hero_motion != null else hero.pan_root
	pot_fx = Node3D.new()
	pan.add_child(pot_fx)
	var rigged: bool = hero.hero_motion != null
	pot_fx.position = Vector3(0.09, 0.025, 0) if rigged else Vector3(0, 0.08, 0)
	var scale_factor := 1.0 if rigged else 3.5
	pot_fx.scale = Vector3.ONE * scale_factor
	for index in 2:
		var id := String(job[index+2])
		var holder := Node3D.new()
		pot_fx.add_child(holder)
		var path: String = IngredientPickup.MODEL_PATHS.get(id, FoodData.ingredient_model(id))
		if not path.is_empty() and ResourceLoader.exists(path):
			var model := (load(path) as PackedScene).instantiate() as Node3D
			holder.add_child(model)
			var bounds := AABB()
			var initial := true
			for mesh in model.find_children("*", "MeshInstance3D", true, false):
				var box: AABB = holder.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
				bounds = box if initial else bounds.merge(box)
				initial = false
			var factor := 0.055 / maxf(0.001, bounds.size[bounds.size.max_axis_index()])
			model.scale *= factor
			model.position -= bounds.get_center() * factor
		else:
			var part := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.04, 0.025, 0.04)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = FoodData.ingredient_color(id)
			part.mesh = mesh
			part.material_override = mat
			holder.add_child(part)
		holder.position = Vector3(-0.04 if index == 0 else 0.04, 0.18, 0)
		var drop := holder.create_tween()
		drop.tween_property(holder, "position:y", 0.014, 0.25)
	steam = GPUParticles3D.new()
	steam.amount = 12
	steam.lifetime = 0.65
	var particle := ParticleProcessMaterial.new()
	particle.direction = Vector3.UP
	particle.spread = 25.0
	particle.initial_velocity_min = 0.08
	particle.initial_velocity_max = 0.20
	particle.gravity = Vector3.ZERO
	steam.process_material = particle
	var puff := SphereMesh.new()
	puff.radius = 0.009
	puff.height = 0.018
	var mist := StandardMaterial3D.new()
	mist.albedo_color = Color(0.85,0.9,1,0.45)
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.material = mist
	steam.draw_pass_1 = puff
	pot_fx.add_child(steam)
	steam.emitting = false

func _show_cooking_status() -> void:
	var dish := String(job[1])
	var heat: float = hero.pan_heat.value
	var ready := Session.ready_to_serve(dish, heat, cook_progress)
	var status := "继续翻炒"
	if heat > PanHeat.OVERHEAT_LIMIT:
		status = "锅已过热"
	elif cook_progress > Session.READY_TO:
		status = "熟度过高 · 已过熟"
	elif dish.is_empty():
		status = "未知配方"
	elif heat < Session.heat_range(dish).x:
		status = "火候偏低 · 翻炒升温"
	elif heat >= Session.heat_range(dish).y:
		status = "火候偏高 · 等待散热"
	elif ready:
		status = "火候正好 · 右键出餐"
	elif has_stirred:
		status = "烹饪中 · 等待绿色区间"
	hero.pan_heat.show_cooking_progress(cook_progress, Session.READY_FROM, Session.READY_TO, status, ready)

func _stir() -> void:
	if stir_lock > 0 or hero.pan_heat.wash_left > 0: return
	stir_lock = Balance.SWING_INTERVAL
	has_stirred = true
	toss = 0.36
	hero._play_pan_swing()
	hero.pan_heat.stir(0)
	cook_progress = Session.advance_progress(String(job[1]), hero.pan_heat.value, cook_progress, 0.0, true)
	_show_cooking_status()

func _serve() -> void:
	if not has_stirred:
		notice("先翻炒食材，再观察熟度条")
		return
	var heat: float = hero.pan_heat.value
	var valid := Session.ready_to_serve(String(job[1]), heat, cook_progress)
	var burnt: bool = job[1] == "" or not valid
	var quality := "火候正好"
	if burnt:
		quality = "未熟 · 试做失败" if cook_progress < Session.READY_FROM else ("过熟 · 试做失败" if cook_progress > Session.READY_TO else "火候不合 · 试做失败")
	var result := Session.settle(job, burnt, quality)
	if result.ok:
		hero.pan_heat.adjust(-Session.SERVE_COST)
		_show_finished_model(String(result.dish))
		Sfx.play_pickup(self)
	notice(result.message)
	finish()

func _show_finished_model(dish: String) -> void:
	var display := Node3D.new()
	hero.add_child(display)
	display.position = Vector3(0, 1.65, 0)
	var plate := MeshInstance3D.new()
	var plate_mesh := CylinderMesh.new()
	plate_mesh.top_radius = 0.2
	plate_mesh.bottom_radius = 0.16
	plate_mesh.height = 0.035
	plate.mesh = plate_mesh
	var ceramic := StandardMaterial3D.new()
	ceramic.albedo_color = Color("f4e5cf")
	plate.material_override = ceramic
	display.add_child(plate)
	var food := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.125
	sphere.height = 0.19
	food.mesh = sphere
	food.position.y = 0.105
	var material := StandardMaterial3D.new()
	var color := FoodData.dish_color(dish)
	if Recipes.RECIPE_DETAILS.has(dish):
		color = Color(Recipes.RECIPE_DETAILS[dish].color)
	if dish == FoodData.BURNT:
		color = Color("392d27")
	material.albedo_color = color
	material.roughness = 0.55
	food.material_override = material
	display.add_child(food)
	if dish == "ice_shot":
		food.hide()
		var slush := preload("res://scripts/staff_ammo_visual.gd").new()
		display.add_child(slush)
		slush.show_ammo("ice_shot", 1.0)
		slush.position = Vector3(0,0.13,0)
		slush.scale = Vector3.ONE * 1.2
	var title := Label3D.new()
	title.text = FoodData.ingredient_name(dish) if dish == FoodData.BURNT else dish_name(dish)
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	title.font_size = 38
	title.pixel_size = 0.006
	title.position.y = 0.35
	display.add_child(title)
	var tween := display.create_tween()
	tween.tween_property(display, "position:y", 2.05, 1.1)
	tween.tween_interval(0.45)
	tween.tween_property(display, "scale", Vector3.ZERO, 0.25)
	tween.tween_callback(display.queue_free)

func _physics_process(delta: float) -> void:
	if job.is_empty(): return
	# Death/respawn ends the session without consuming the reserved ingredients.
	if not is_instance_valid(hero):
		job.clear()
		return
	if not hero.cooking or hero.health <= 0:
		finish()
		return
	# An overlay pauses preparation; movement and dodge must never discard the pot.
	if get_tree().paused:
		return
	if hero.pan_heat.wash_left > 0:
		var result := Session.settle(job, true)
		notice(result.message)
		finish()
		return
	if has_stirred:
		cook_progress = Session.advance_progress(String(job[1]), hero.pan_heat.value, cook_progress, delta)
	stir_lock = maxf(0.0, stir_lock-delta)
	toss = maxf(0.0, toss-delta)
	if is_instance_valid(pot_fx):
		for i in 2:
			var bit := pot_fx.get_child(i) as Node3D
			bit.position.x = (-0.04 if i == 0 else 0.04) + sin(toss * 9) * toss_direction * 0.025
			if has_stirred:
				bit.position.y = 0.014 + sin(toss / 0.36 * PI) * 0.065
			bit.rotation.z = toss * 3.0 * toss_direction
		steam.emitting = hero.pan_heat.value >= PanHeat.COLD_LIMIT
	_show_cooking_status()

func finish() -> void:
	hero.cooking = false
	hero.staff_mode = prior_staff
	hero.input_latch = true
	job = []
	if is_instance_valid(pot_fx): pot_fx.queue_free()
	hero.pan_heat.hide_cooking_progress()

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
	if DishRules.is_ammo(id) or DishRules.is_melee(id):
		notice("战斗料理不可食用，请装备后释放。")
		return
	if id == FoodData.HEAT_SHOT or id == FoodData.SYRUP_TOOL or FoodData.RETIRED_DESSERT_DISHES.has(id): return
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
		FoodData.HOT_SPRING_TEA: hero.heal(hero.max_health * 0.15)
		FoodData.HOT_SPRING_CREAM: hero.heal(hero.max_health * 0.28)
		"bitter": hero.timed[id]=4.0
		"dish_tent_soup": hero.timed[id]=8.0
		_: hero.timed[id]=10.0
	RunState.save_progress()
	if chapter == 2:
		notice("吃了一份%s。" % FoodData.dish_name(id))

func at_station() -> bool:
	return chapter == 1 and bool(host.shelter_active)

func _show_missing_attack_dish(id: String) -> void:
	if DishRules.is_ammo(id):
		notice("%s 已用完 · Tab 打开料理背包换弹药" % dish_name(id))
		return
	match id:
		"staff_unloaded":
			notice("法杖尚未装填 · Tab 打开背包「料理」装填弹药")
			return
		FoodData.HEAT_SHOT:
			notice("热弹已用完 · 前往圣诞小镇雪夜奇物当铺购买")
			return
		"heat_shot_target":
			notice("热弹 · 请按住右键瞄准高台上的雪堆" if RunState.windward_stage == 3 else "热弹 · 请按住右键瞄准积雪")
			return
		Syrup.SYRUP_DISH:
			notice("糖浆已用完 · 返回糖浆补给点补充")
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
	if RunState.save_progress() != OK:
		line("保存失败，请重试后再离开。")
		return
	get_tree().paused=false
	if host.has_method("_return_to_title"): host._return_to_title()
	else: get_tree().change_scene_to_file("res://scenes/front_end.tscn")

func _input(event: InputEvent) -> void:
	if chapter == 1 and is_instance_valid(host.hud) and is_instance_valid(host.hud.snow_exploration) and is_instance_valid(host.hud.snow_exploration.journal):
		return
	if not get_tree().get_nodes_in_group("magic_call_active").is_empty() or not get_tree().get_nodes_in_group("magic_call_gate").is_empty() or not get_tree().get_nodes_in_group("ch02_transition_active").is_empty():
		return
	if not job.is_empty() and is_instance_valid(hero):
		# Leave modal UI input alone while the cooking session is suspended.
		if get_tree().paused or DeathRespawn.active:
			return
		if event is InputEventMouseMotion:
			if absf(event.relative.x) > 1: toss_direction = signf(event.relative.x)
			return
		if event is InputEventMouseButton:
			if event.pressed and hero.cooking and hero.health > 0:
				if event.button_index == MOUSE_BUTTON_LEFT: _stir()
				elif event.button_index == MOUSE_BUTTON_RIGHT: _serve()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_ESCAPE, KEY_R] or event.physical_keycode in [KEY_ESCAPE, KEY_R]:
				finish()
				notice("已取消烹饪 · 食材未消耗")
				get_viewport().set_input_as_handled()
				return
			if event.keycode in [KEY_TAB, KEY_B, KEY_F1, KEY_F2, KEY_F, KEY_1, KEY_2, KEY_M, KEY_J, KEY_ENTER, KEY_V]:
				get_viewport().set_input_as_handled()
				return
	if DeathRespawn.active: return
	if not is_instance_valid(hero): return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and _settings_corner_available() and is_instance_valid(settings_corner) and settings_corner.get_global_rect().has_point(event.position):
		_open_settings_corner()
		get_viewport().set_input_as_handled()
		return
	if chapter == 3 and page=="" and (host.cinematic_active or host.panel.visible or host.map_open or host.design_view): return
	if chapter == 1 and page=="" and (host.cinematic_entry or host.recipe_arrival_active): return
	if chapter == 1 and page == "" and host.shelter_dialogue_active and not event.is_action_pressed("pause"):
		if not event is InputEventKey or (event.keycode != KEY_TAB and event.physical_keycode != KEY_TAB):
			return
	if handle(event):
		get_viewport().set_input_as_handled()


# Only unhandled Esc opens settings. Story/modal input gets the first chance
# to consume this key, and the availability gate handles non-modal cutscenes.
func _unhandled_input(event: InputEvent) -> void:
	if not get_tree().get_nodes_in_group("magic_call_active").is_empty() or not get_tree().get_nodes_in_group("magic_call_gate").is_empty() or not get_tree().get_nodes_in_group("ch02_transition_active").is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE):
		if _settings_corner_available():
			_open_settings_corner()
			get_viewport().set_input_as_handled()

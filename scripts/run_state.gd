extends Node

const SAVE_PATH := "user://adventure_v2.cfg"
const PERSIST_PROGRESS := true
const FROST_RECIPE_FRAGMENT := "golden_recipe_frost_fragment"
const FROST_RECIPE_INSCRIPTION := "黄金从不在火候里。\n当一个人愿意为另一个人留下一份热食时，食谱才会显形。\n——最后一席"
const LAKESIDE_FIREWOOD := "lakeside_firewood"
const LIGHTNING_WOOD := "lightning_wood"
const LAKESIDE_STOVE_LIT := "_lakeside_stove_lit"
const MILKFISH_STOVE_HINT := "_milkfish_stove_hint"
const TOWN_PERFORMANCE_TIP := 100
const TOWN_RHYTHM_TIP := 5
const HEAT_SHOT_PACK_SIZE := 5
const HEAT_SHOT_PACK_PRICE := 5
const CHAPTERS := [
	{"id": "snow", "title": "第一章 · 雪原边境", "status": "available", "scene": "res://scenes/main.tscn", "debug_hint": "战斗 / 烤炉二阶段 / 炉芯剧情"},
	{"id": "second", "title": "第二章 · 火山洞窟", "status": "available", "scene": "res://scenes/chapter2/volcano_cave.tscn", "debug_hint": "工坊剧情 / 战斗 / 三层平台"},
	{"id": "third", "title": "第三章 · 终宴大厅", "status": "available", "scene": "res://scenes/final_banquet_hall.tscn", "debug_hint": "终宴调查 / 三阶段决战 / 双结局"},
]


const ROUTE := [
	[
		{"col": 1, "type": "battle", "parents": []},
		{"col": 3, "type": "battle", "parents": []},
	],
	[
		{"col": 0, "type": "event", "parents": [1]},
		{"col": 2, "type": "battle", "parents": [1, 3]},
		{"col": 4, "type": "rest", "parents": [3]},
	],
	[
		{"col": 1, "type": "battle", "parents": [0, 2]},
		{"col": 3, "type": "elite", "parents": [2, 4]},
	],
	[
		{"col": 0, "type": "treasure", "parents": [1]},
		{"col": 2, "type": "event", "parents": [1, 3]},
		{"col": 4, "type": "battle", "parents": [3]},
	],
	[
		{"col": 1, "type": "elite", "parents": [0, 2]},
		{"col": 3, "type": "rest", "parents": [2, 4]},
	],
	[
		{"col": 2, "type": "battle", "parents": [1, 3]},
	],
	[
		{"col": 2, "type": "boss", "parents": [2]},
	],
]

var current_row := -1
var current_col := -1
var selected_row := -1
var selected_col := -1
var selected_type := "battle"
var completed: Dictionary = {}
var relics: Array[String] = []
var gear: Array[String] = []
var last_message := "翻开第一章，踏入雪原。"
var player_name := ""
var chapter_id := "snow"
var chapter_mode := false
var recipe_arrival_seen := false
var completed_chapters: Array[String] = []
var progress_path := SAVE_PATH
var saved_ch02_flags: Dictionary = {}
var second_checkpoint: Dictionary = {}
var _last_saved_text := ""
var _last_saved_path := ""
var snow_core_found := false
var snow_core_use := ""
var snow_dining_restored := false
var ember_cooking_charges := 0
var snow_tunnel_seen := false
var snow_opening_seen := false
var character_voices_seen: Dictionary = {}
var snowleaf_rack_claimed := false
enum SpringStory { KENDEQI, SPRING, REST, TREE, COMPLETE }
var spring_story_stage: int = SpringStory.KENDEQI
var spring_rest_line := 0
var holiday_coins_claimed := false

func advance_spring_story(next: int) -> bool:
	if next != spring_story_stage + 1 or next > SpringStory.TREE:
		return false
	var before := spring_story_stage
	spring_story_stage = next
	if save_progress() == OK:
		return true
	spring_story_stage = before
	return false

func mark_spring_rest_line(next: int) -> bool:
	if spring_story_stage != SpringStory.REST or next != spring_rest_line + 1 or next > 2:
		return false
	spring_rest_line = next
	if save_progress() == OK:
		return true
	spring_rest_line -= 1
	return false

var snowman_nose_returned := false
var snow_side_rewards: Dictionary = {}
const SNOW_EXPLORATION_IDS := ["cave", "penguins", "milkfish", "music", "spring"]
const SNOW_PENGUIN_IDS := ["penguin_lake", "penguin_grove", "penguin_spring"]
const SNOW_SPRING_HEAL_GOAL := 20.0
## Optional quests are available throughout chapter one, independent of main-story progress.
var snow_exploration_open: bool:
	get: return chapter_mode and chapter_id == "snow"
var snow_exploration_cave_entered := false
var snow_exploration_heart := 0.0
var snow_exploration_tracking := ""

func snow_penguin_count() -> int:
	var count := 0
	for id in SNOW_PENGUIN_IDS:
		if snow_side_rewards.has(id):
			count += 1
	return count

func snow_exploration_done(id: String) -> bool:
	match id:
		"cave": return snow_side_rewards.has("snow_cave_treasure")
		"penguins": return snow_penguin_count() == SNOW_PENGUIN_IDS.size()
		"milkfish": return has_item("_luck_milkfish_met")
		"music": return town_first_performance_done
		"spring": return snow_exploration_heart >= SNOW_SPRING_HEAL_GOAL
	return false

func track_snow_exploration(id: String) -> void:
	if not snow_exploration_open or (id != "" and (id not in SNOW_EXPLORATION_IDS or snow_exploration_done(id))):
		return
	var previous := snow_exploration_tracking
	snow_exploration_tracking = id
	if save_progress() != OK: snow_exploration_tracking = previous

func mark_snow_cave_entered() -> void:
	if snow_exploration_cave_entered: return
	snow_exploration_cave_entered = true
	if save_progress() != OK: snow_exploration_cave_entered = false

func record_snow_spring_heal(gained: float) -> void:
	if gained <= 0.0 or snow_exploration_done("spring"): return
	var previous := snow_exploration_heart
	snow_exploration_heart = minf(SNOW_SPRING_HEAL_GOAL, previous + gained)
	if save_progress() != OK: snow_exploration_heart = previous

# Existing activity flags are authoritative; separate one-time bonus IDs are saved
# alongside the original rewards, including for older saves.
func settle_snow_exploration() -> void:
	if not snow_exploration_open: return
	if snow_exploration_done("penguins"):
		claim_snow_side_reward("explore_penguins", 15, "", 0, "penguin_keepsake")
	if snow_exploration_done("milkfish"):
		claim_snow_side_reward("explore_milkfish", 0, "cream", 1, "milkfish_keepsake")
	if snow_exploration_done("music"):
		claim_snow_side_reward("explore_music", 0, "", 0, "snow_music_keepsake")
	if snow_exploration_done("spring"):
		claim_snow_side_reward("explore_spring", 10)
	if snow_exploration_tracking != "" and snow_exploration_done(snow_exploration_tracking):
		track_snow_exploration("")
var snow_chest_lock_steps: Dictionary = {}
var snow_lost_items: Dictionary = {}
var coins := 0
var curio_owned: Dictionary = {}
# 0: before Dounai, 1: shop, 2: fuel, 3: discovered, 4: first flight complete.
var windward_stage := 0
var town_first_performance_done := false
var town_tips_collected := 0
var town_encore_gifts: Dictionary = {}
var town_leave_light_gift := false

func claim_holiday_coins() -> bool:
	if holiday_coins_claimed or (chapter_mode and spring_story_stage < SpringStory.TREE):
		return false
	var before := spring_story_stage
	holiday_coins_claimed = true
	spring_story_stage = SpringStory.COMPLETE
	if award_coins(100):
		return true
	holiday_coins_claimed = false
	spring_story_stage = before
	return false


func claim_snow_side_reward(id: String, amount: int, ingredient := "", ingredient_amount := 0, collectible := "") -> bool:
	if snow_side_rewards.has(id):
		return false
	snow_side_rewards[id] = true
	if not ingredient.is_empty() and ingredient_amount > 0:
		cooking_inventory.add_ingredient(ingredient, ingredient_amount)
	if not collectible.is_empty(): give_item(collectible)
	if award_coins(amount):
		return true
	if not collectible.is_empty(): take_item(collectible)
	snow_side_rewards.erase(id)
	if not ingredient.is_empty() and ingredient_amount > 0:
		cooking_inventory.take_ingredient(ingredient, ingredient_amount)
	return false


func advance_snow_chest_lock(id: String, step: int) -> bool:
	var previous := int(snow_chest_lock_steps.get(id, 0))
	if step != previous + 1 or snow_side_rewards.has(id):
		return false
	snow_chest_lock_steps[id] = step
	if save_progress() == OK:
		return true
	if previous > 0:
		snow_chest_lock_steps[id] = previous
	else:
		snow_chest_lock_steps.erase(id)
	return false


func find_snow_lost_item(id: String) -> bool:
	if snow_lost_items.has(id) or snow_side_rewards.has(id):
		return false
	snow_lost_items[id] = true
	if save_progress() == OK:
		return true
	snow_lost_items.erase(id)
	return false


func return_snow_lost_items() -> int:
	var carried := snow_lost_items.duplicate()
	if carried.is_empty():
		return 0
	for id in carried:
		snow_side_rewards[id] = true
	snow_lost_items.clear()
	if award_coins(carried.size() * 6):
		return carried.size()
	for id in carried:
		snow_side_rewards.erase(id)
	snow_lost_items = carried
	return 0


func return_snowman_nose() -> bool:
	if not holiday_coins_claimed or snowman_nose_returned:
		return false
	snowman_nose_returned = true
	if save_progress() == OK:
		return true
	snowman_nose_returned = false
	return false


func award_coins(amount: int) -> bool:
	var first := amount > 0 and chapter_id == "snow" and not has_item("_milkfish_first_coin_seen") and not has_item("_milkfish_coin_pending")
	if first:
		give_item("_milkfish_coin_pending", amount)
	var first_purchase := amount < 0 and chapter_id == "snow" and not has_item("_milkfish_shop_seen") and not has_item("_milkfish_shop_pending")
	if first_purchase:
		give_item("_milkfish_shop_pending")
	coins += amount
	if save_progress() == OK:
		return true
	coins -= amount
	if first:
		quest_items.erase("_milkfish_coin_pending")
	if first_purchase:
		quest_items.erase("_milkfish_shop_pending")
	return false


# Consumable trade: do not put ammo in the one-time curio ownership table.
func advance_windward(next: int) -> bool:
	if next != windward_stage + 1 or next > 4:
		return false
	var before := windward_stage
	var owned_before := curio_owned.has("flying_pan")
	var route_before := snow_route_unlocked
	windward_stage = next
	if next == 4:
		curio_owned["flying_pan"] = true
		snow_route_unlocked = true
	if save_progress() == OK:
		return true
	windward_stage = before
	snow_route_unlocked = route_before
	if not owned_before:
		curio_owned.erase("flying_pan")
	return false


func buy_heat_shot_pack() -> bool:
	var price := HEAT_SHOT_PACK_PRICE
	if coins < price:
		return false
	var inv := cooking_inventory
	var id := FoodData.HEAT_SHOT
	var existed := inv.dishes.has(id)
	var previous := inv.dish_count(id)
	var previous_stage := windward_stage
	if windward_stage == 1:
		windward_stage = 2
	coins -= price
	inv.dishes[id] = previous + HEAT_SHOT_PACK_SIZE
	if save_progress() == OK:
		inv.dish_gained.emit(id, inv.dish_count(id))
		inv.changed.emit()
		return true
	coins += price
	windward_stage = previous_stage
	if existed:
		inv.dishes[id] = previous
	else:
		inv.dishes.erase(id)
	progress_changed.emit()
	return false


func trade_curio(id: String, price: int, buying: bool) -> bool:
	if id not in ["spring_boots", "clockwork_deer"] or price <= 0:
		return false
	if buying:
		if curio_owned.has(id) or coins < price:
			return false
		curio_owned[id] = true
		if award_coins(-price):
			return true
		curio_owned.erase(id)
	else:
		if not curio_owned.has(id):
			return false
		curio_owned.erase(id)
		if award_coins(int(price / 2.0)):
			return true
		curio_owned[id] = true
	return false


func buy_town_leave_light_gift() -> bool:
	if town_leave_light_gift or coins < 10:
		return false
	town_leave_light_gift = true
	if award_coins(-10):
		return true
	town_leave_light_gift = false
	return false


func record_town_performance() -> bool:
	if town_first_performance_done:
		return false
	town_first_performance_done = true
	if save_progress() == OK:
		return true
	town_first_performance_done = false
	return false


func record_town_rhythm_bonus() -> bool:
	if not town_first_performance_done or snow_side_rewards.has("piano_rhythm"):
		return false
	snow_side_rewards["piano_rhythm"] = true
	if save_progress() == OK:
		return true
	snow_side_rewards.erase("piano_rhythm")
	return false


func town_tips_remaining() -> int:
	if not town_first_performance_done:
		return 0
	var available := TOWN_PERFORMANCE_TIP
	if snow_side_rewards.has("piano_rhythm"):
		available += TOWN_RHYTHM_TIP
	return available - town_tips_collected


func collect_town_tips(amount: int) -> bool:
	if amount <= 0 or amount > town_tips_remaining():
		return false
	town_tips_collected += amount
	if award_coins(amount):
		return true
	town_tips_collected -= amount
	return false


func claim_town_encore_gift(resident_id: String, ingredient_id: String) -> bool:
	if not town_first_performance_done or town_encore_gifts.has(resident_id):
		return false
	var previous := cooking_inventory.ingredient_count(ingredient_id)
	town_encore_gifts[resident_id] = true
	# Save the gift flag and inventory together before notifying the inventory UI.
	cooking_inventory.ingredients[ingredient_id] = previous + 1
	if save_progress() == OK:
		cooking_inventory.ingredient_gained.emit(ingredient_id, previous + 1)
		cooking_inventory.changed.emit()
		return true
	town_encore_gifts.erase(resident_id)
	if previous == 0:
		cooking_inventory.ingredients.erase(ingredient_id)
	else:
		cooking_inventory.ingredients[ingredient_id] = previous
	return false


## 把火柴带回门房可获得旧食谱。
var magic_recipe_received := false
var snow_portrait_seen := false
var snow_route_unlocked := false
var snow_pass_recipe_taught := false
## 火柴支线：0=未接 1=待买 2=待送回 3=完成 4=暂缓
var match_girl_stage := 0
## 小镇灯串：0=未发现 1=待分流 2=待取灯 3=待挂灯 4=已经亮灯。
var snow_town_lights_stage := 0

func can_receive_evacuees() -> bool:
	return snow_dining_restored

func equip_snow_core(use: String) -> bool:
	if not snow_core_found or not snow_core_use.is_empty() or use not in ["pot", "staff"]:
		return false
	snow_core_use = use
	var flag := "_snow_core_" + use + "_upgrade"
	give_item(flag)
	if save_progress() == OK:
		return true
	take_item(flag)
	snow_core_use = ""
	return false


func snow_core_damage_scale(weapon: String) -> float:
	return 1.2 if has_item("_snow_core_" + weapon + "_upgrade") else 1.0


func resolve_snow_core(use: String) -> bool:
	if not snow_core_found or not snow_core_use.is_empty() or use not in ["hearth", "pot"]:
		return false
	snow_core_use = use
	if use == "hearth":
		snow_dining_restored = true
		if not relics.has("旧取餐铃"):
			relics.append("旧取餐铃")
	else:
		ember_cooking_charges = 1
	save_progress()
	return true


var magic_progress := preload("res://scripts/magic_progress.gd").new()
var cooking_inventory := FoodInventory.new()
var guards: Array = []
var cooking_journal: Array[String] = []
var cooking_consumed: Dictionary = {}

# ---- 冰堡支线：任务道具与状态 ----
var wall_portal_unlocked := false
var quest_items: Dictionary = {}
var ice_castle_keys_returned := false

const GACHA_COIN := "gacha_coin"
const GACHA_COIN_COLLECTED := "_gacha_coin_collected"

func give_gacha_coin() -> void:
	give_item(GACHA_COIN)
	quest_items[GACHA_COIN_COLLECTED] = 1

func give_item(id: String, n := 1) -> void:
	quest_items[id] = quest_items.get(id, 0) + n

# Arrival and the optional shuttle are separate facts. Never send a traveller
# who already reached town back to the ice castle merely for leaving its bounds.
func has_reached_dounai_town() -> bool:
	return has_item("_dounai_shuttle_done") or has_item("_dounai_town_arrived")


func needs_dounai_town_shuttle() -> bool:
	return windward_stage == 1 and has_item("_dounai_town_invited") and not has_reached_dounai_town()


func mark_dounai_town_arrived(by_shuttle := false) -> void:
	var changed := false
	if not has_item("_dounai_town_arrived"):
		give_item("_dounai_town_arrived")
		changed = true
	if by_shuttle and not has_item("_dounai_shuttle_done"):
		give_item("_dounai_shuttle_done")
		changed = true
	if changed:
		save_progress()


func has_item(id: String) -> bool:
	return quest_items.get(id, 0) > 0

func take_item(id: String) -> bool:
	if not has_item(id):
		return false
	quest_items[id] -= 1
	if quest_items[id] <= 0:
		quest_items.erase(id)
	return true

## 数量不足时保留现有道具。
func spend_item(id: String, n: int) -> bool:
	var have: int = quest_items.get(id, 0)
	if n <= 0 or have < n:
		return false
	quest_items[id] = have - n
	if quest_items[id] <= 0:
		quest_items.erase(id)
	return true


func _ready() -> void:
	add_child(cooking_inventory)
	load_progress()
	var autosave := Timer.new()
	autosave.wait_time = 10.0
	autosave.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(autosave)
	autosave.timeout.connect(func():
		if has_profile(): save_progress(false))
	autosave.start()


func claim_lucky_milkfish() -> bool:
	if has_item("_luck_milkfish_met"): return false
	give_item("_luck_milkfish_met")
	give_item("lucky_scale")
	if award_coins(50): return true
	take_item("lucky_scale")
	take_item("_luck_milkfish_met")
	return false

## 一次性祝福只在成功合成、已经扣除食材之后才调用。
func consume_lucky_cooking_bonus() -> bool:
	return take_item("lucky_scale")


func record_cooked_recipe(id: String) -> Error:
	if cooking_journal.has(id):
		return OK
	cooking_journal.append(id)
	var error := save_progress()
	if error != OK:
		cooking_journal.erase(id)
	return error


func begin_new_adventure(name: String) -> void:
	player_name = name.strip_edges().substr(0, 18)
	chapter_id = "snow"
	reset_run()


func has_profile() -> bool:
	return not player_name.is_empty()


func get_chapter(id: String) -> Dictionary:
	for chapter in CHAPTERS:
		if chapter["id"] == id:
			return chapter
	return {}


func rename_player(new_name: String) -> Error:
	var chosen := new_name.strip_edges()
	if chosen.is_empty() or chosen.length() > 18:
		return ERR_INVALID_PARAMETER
	var previous_name := player_name
	player_name = chosen
	var error := save_progress()
	if error != OK:
		player_name = previous_name
	return error


func has_gear(id: String) -> bool:
	if id == "snowleaf" and chapter_mode and chapter_id == "snow" and needs_snowleaf_tutorial():
		return false
	return gear.has(id)


func needs_snowleaf_tutorial() -> bool:
	return not snowleaf_rack_claimed and not (completed_chapters.has("snow") and gear.has("snowleaf"))


func collect_gear(id: String) -> bool:
	if gear.has(id):
		return false
	gear.append(id)
	if save_progress() == OK:
		return true
	gear.erase(id)
	return false


signal progress_changed


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and has_profile():
		save_progress()


func save_progress(notify := true) -> Error:
	if notify: progress_changed.emit()
	if not PERSIST_PROGRESS or not has_profile():
		return OK
	var config := ConfigFile.new()
	config.set_value("snow_story", "core_found", snow_core_found)
	config.set_value("snow_story", "core_use", snow_core_use)
	config.set_value("snow_story", "dining_restored", snow_dining_restored)
	config.set_value("snow_story", "cooking_charges", ember_cooking_charges)
	config.set_value("snow_story", "tunnel_seen", snow_tunnel_seen)
	config.set_value("snow_story", "table_soup_opening_seen", snow_opening_seen)
	config.set_value("hero", "character_voices_seen", character_voices_seen)
	config.set_value("snow_story", "snowleaf_rack_claimed", snowleaf_rack_claimed)
	config.set_value("snow_story", "holiday_coins_claimed", holiday_coins_claimed)
	config.set_value("snow_story", "spring_story_stage", spring_story_stage)
	config.set_value("snow_story", "spring_rest_line", spring_rest_line)
	config.set_value("snow_story", "snowman_nose_returned", snowman_nose_returned)
	config.set_value("snow_story", "side_rewards", snow_side_rewards)
	config.set_value("snow_exploration", "open", snow_exploration_open)
	config.set_value("snow_exploration", "cave_entered", snow_exploration_cave_entered)
	config.set_value("snow_exploration", "spring_heal", snow_exploration_heart)
	config.set_value("snow_exploration", "tracking", snow_exploration_tracking)
	config.set_value("snow_story", "chest_lock_steps", snow_chest_lock_steps)
	config.set_value("snow_story", "lost_items", snow_lost_items)
	config.set_value("hero", "name", player_name)
	config.set_value("hero", "magic_progress", magic_progress.to_data())
	config.set_value("hero", "coins", coins)
	config.set_value("snow_town", "curio_owned", curio_owned)
	config.set_value("snow_story", "windward_stage", windward_stage)
	config.set_value("snow_town", "first_performance_done", town_first_performance_done)
	config.set_value("snow_town", "tips_collected", town_tips_collected)
	config.set_value("snow_town", "encore_gifts", town_encore_gifts)
	config.set_value("snow_town", "leave_light_gift", town_leave_light_gift)
	config.set_value("cooking", "journal", cooking_journal)
	config.set_value("cooking", "consumed", cooking_consumed)
	config.set_value("cooking","ingredients",cooking_inventory.ingredients)
	config.set_value("cooking","dishes",cooking_inventory.dishes)
	config.set_value("cooking","guards",guards)
	config.set_value("cinematics", "recipe_arrival_seen", recipe_arrival_seen)
	config.set_value("snow_story", "magic_recipe_received", magic_recipe_received)
	config.set_value("snow_story", "portrait_seen", snow_portrait_seen)
	config.set_value("snow_story", "route_unlocked", snow_route_unlocked)
	config.set_value("snow_story", "pass_recipe_taught", snow_pass_recipe_taught)
	config.set_value("snow_story", "match_errand_stage", match_girl_stage)
	config.set_value("snow_story", "town_lights_stage", snow_town_lights_stage)
	config.set_value("snow_story", "quest_items", quest_items)
	config.set_value("snow_story", "wall_portal_unlocked", wall_portal_unlocked)
	config.set_value("snow_story", "ice_castle_keys_returned", ice_castle_keys_returned)
	config.set_value("journey", "chapter", chapter_id)
	config.set_value("journey", "completed_chapters", completed_chapters)
	config.set_value("journey", "row", current_row)
	config.set_value("journey", "col", current_col)
	config.set_value("journey", "completed", completed)
	config.set_value("journey", "relics", relics)
	config.set_value("journey", "gear", gear)
	var state := get_node_or_null("/root/Ch02State")
	if state != null:
		saved_ch02_flags = state.flags.duplicate(true)
	config.set_value("chapter2", "flags", saved_ch02_flags)
	config.set_value("journey", "second_checkpoint", second_checkpoint)
	config.set_value("journey", "version", 2)
	var snapshot := config.encode_to_text()
	if snapshot == _last_saved_text and progress_path == _last_saved_path and FileAccess.file_exists(progress_path):
		return OK
	var error := config.save(progress_path + ".tmp")
	if error == OK:
		var target := ProjectSettings.globalize_path(progress_path)
		var previous := ConfigFile.new()
		if previous.load(progress_path) == OK:
			# Keep the previous complete snapshot until the replacement succeeds.
			error = DirAccess.copy_absolute(target, target + ".bak")
		if error == OK:
			error = DirAccess.rename_absolute(target + ".tmp", target)
	if error == OK:
		_last_saved_text = snapshot
		_last_saved_path = progress_path
	if error != OK:
		push_warning("Unable to save adventure: %s" % error_string(error))
	return error


func load_progress() -> void:
	if not PERSIST_PROGRESS:
		return
	var config := ConfigFile.new()
	if config.load(progress_path) != OK and config.load(progress_path + ".bak") != OK:
		return
	var flags: Variant = config.get_value("chapter2", "flags", {})
	saved_ch02_flags = flags if flags is Dictionary else {}
	var cp: Variant = config.get_value("journey", "second_checkpoint", {})
	second_checkpoint = cp if cp is Dictionary else {}
	var saved_voices: Variant = config.get_value("hero", "character_voices_seen", {})
	character_voices_seen = saved_voices if saved_voices is Dictionary else {}
	var magic_data: Variant = config.get_value("hero", "magic_progress", {})
	magic_progress.restore(magic_data if magic_data is Dictionary else {})
	cooking_inventory.ingredients = config.get_value("cooking","ingredients",{})
	cooking_consumed = config.get_value("cooking", "consumed", {})
	cooking_inventory.dishes = config.get_value("cooking","dishes",{})
	guards = config.get_value("cooking","guards",[])
	cooking_journal.clear()
	var saved_journal: Variant = config.get_value("cooking", "journal", [])
	if saved_journal is Array:
		for id in saved_journal:
			if id is String and not cooking_journal.has(id):
				cooking_journal.append(id)
	# Convert old syrup stock into the non-edible puzzle tool; remove retired dessert recipes.
	var old_syrup := cooking_inventory.dish_count("dish_caramel_oil")
	if old_syrup > 0:
		cooking_inventory.add_dish(FoodData.SYRUP_TOOL, old_syrup)
	for id in FoodData.RETIRED_DESSERT_DISHES:
		cooking_inventory.dishes.erase(id)
		guards.erase(id)
	for id in FoodData.RETIRED_DESSERT_RECIPES:
		cooking_journal.erase(id)
	# Retired chapter-two recipes: discard obsolete dishes and equipped slots on load.
	for recipe_id in FoodData.RETIRED_VOLCANO_RECIPES:
		var retired_dish := "dish_" + String(recipe_id)
		cooking_inventory.dishes.erase(retired_dish)
		guards.erase(retired_dish)
		cooking_journal.erase(String(recipe_id))
	snow_core_found = bool(config.get_value("snow_story", "core_found", false))
	snow_core_use = String(config.get_value("snow_story", "core_use", ""))
	snow_dining_restored = bool(config.get_value("snow_story", "dining_restored", false))
	ember_cooking_charges = clampi(int(config.get_value("snow_story", "cooking_charges", 0)), 0, 1)
	snow_tunnel_seen = bool(config.get_value("snow_story", "tunnel_seen", false))
	# Re-enter the revised opening once on saves from before the table and soup sequence.
	snow_opening_seen = bool(config.get_value("snow_story", "table_soup_opening_seen", false))
	snowleaf_rack_claimed = bool(config.get_value("snow_story", "snowleaf_rack_claimed", false))
	holiday_coins_claimed = bool(config.get_value("snow_story", "holiday_coins_claimed", false))
	snowman_nose_returned = bool(config.get_value("snow_story", "snowman_nose_returned", false))
	snow_side_rewards = config.get_value("snow_story", "side_rewards", {})
	var chest_lock_steps: Variant = config.get_value("snow_story", "chest_lock_steps", {})
	snow_chest_lock_steps = chest_lock_steps if chest_lock_steps is Dictionary else {}
	snow_lost_items = config.get_value("snow_story", "lost_items", {})
	coins = maxi(0, int(config.get_value("hero", "coins", 0)))
	var owned_curio: Variant = config.get_value("snow_town", "curio_owned", {})
	curio_owned = owned_curio if owned_curio is Dictionary else {}
	town_first_performance_done = bool(config.get_value("snow_town", "first_performance_done", false))
	town_tips_collected = clampi(int(config.get_value("snow_town", "tips_collected", 0)), 0, TOWN_PERFORMANCE_TIP + TOWN_RHYTHM_TIP)
	var saved_encore_gifts: Variant = config.get_value("snow_town", "encore_gifts", {})
	town_encore_gifts = saved_encore_gifts if saved_encore_gifts is Dictionary else {}
	town_leave_light_gift = bool(config.get_value("snow_town", "leave_light_gift", false))
	magic_recipe_received = bool(config.get_value("snow_story", "magic_recipe_received", false))
	windward_stage = clampi(int(config.get_value("snow_story", "windward_stage", 4 if curio_owned.has("flying_pan") else ((2 if cooking_inventory.dish_count(FoodData.HEAT_SHOT) > 0 else 1) if magic_recipe_received else 0))), 0, 4)
	snow_portrait_seen = bool(config.get_value("snow_story", "portrait_seen", false))
	snow_route_unlocked = bool(config.get_value("snow_story", "route_unlocked", false))
	snow_pass_recipe_taught = bool(config.get_value("snow_story", "pass_recipe_taught", false))
	wall_portal_unlocked = bool(config.get_value("snow_story", "wall_portal_unlocked", false))
	var saved_quest_items: Variant = config.get_value("snow_story", "quest_items", {})
	quest_items = saved_quest_items if saved_quest_items is Dictionary else {}
	# Legacy "open" values are ignored: entering chapter one now opens exploration.
	snow_exploration_cave_entered = bool(config.get_value("snow_exploration", "cave_entered", false))
	snow_exploration_heart = clampf(float(config.get_value("snow_exploration", "spring_heal", 0.0)), 0.0, SNOW_SPRING_HEAL_GOAL)
	snow_exploration_tracking = str(config.get_value("snow_exploration", "tracking", ""))
	if snow_exploration_tracking not in SNOW_EXPLORATION_IDS or snow_exploration_done(snow_exploration_tracking):
		snow_exploration_tracking = ""
	ice_castle_keys_returned = bool(config.get_value("snow_story", "ice_castle_keys_returned", false))
	match_girl_stage = clampi(int(config.get_value("snow_story", "match_errand_stage", 0)), 0, 4)
	snow_town_lights_stage = clampi(int(config.get_value("snow_story", "town_lights_stage", 0)), 0, 4)
	# 旧版火柴流程留下的道具仍可使用。
	if not config.has_section_key("snow_story", "match_errand_stage"):
		# 队友版曾把买火柴、播放短片和领食谱记在同一个字段里。
		var old_stage := int(config.get_value("snow_story", "match_girl_stage", 0))
		if old_stage > 0 or has_item("coins") or has_item("matches"):
			ice_castle_keys_returned = true
			snow_portrait_seen = true
		if old_stage >= 3:
			magic_recipe_received = true
		if magic_recipe_received:
			match_girl_stage = 3
		elif has_item("matches"):
			match_girl_stage = 2
		elif has_item("coins"):
			match_girl_stage = 1
	if magic_recipe_received and windward_stage == 0 and not has_item("_dounai_cook_pending"):
		windward_stage = 2 if cooking_inventory.dish_count(FoodData.HEAT_SHOT) > 0 else 1
	if windward_stage >= 4:
		snow_route_unlocked = true
	if (magic_recipe_received or has_snow_hall_route_clue()) and not has_item("old_transport_map"):
		give_item("old_transport_map")
	# Legacy saves that already passed the gift/hall do not regress.
	var legacy_stage := SpringStory.COMPLETE if holiday_coins_claimed or magic_recipe_received or ice_castle_keys_returned or snow_route_unlocked else SpringStory.KENDEQI
	spring_story_stage = clampi(int(config.get_value("snow_story", "spring_story_stage", legacy_stage)), SpringStory.KENDEQI, SpringStory.COMPLETE)
	if holiday_coins_claimed:
		spring_story_stage = SpringStory.COMPLETE
	spring_rest_line = clampi(int(config.get_value("snow_story", "spring_rest_line", 0)), 0, 2)
	recipe_arrival_seen = bool(config.get_value("cinematics", "recipe_arrival_seen", false))
	player_name = String(config.get_value("hero", "name", "")).strip_edges().substr(0, 18)
	chapter_id = String(config.get_value("journey", "chapter", "snow"))
	if get_chapter(chapter_id).is_empty():
		chapter_id = "snow"
	completed_chapters.clear()
	var saved_chapters = config.get_value("journey", "completed_chapters", [])
	if saved_chapters is Array:
		for item in saved_chapters:
			if not get_chapter(String(item)).is_empty() and not String(item) in completed_chapters:
				completed_chapters.append(String(item))
	current_row = clampi(int(config.get_value("journey", "row", -1)), -1, ROUTE.size() - 1)
	current_col = clampi(int(config.get_value("journey", "col", -1)), -1, 4)
	# Keep a completed legacy route completed after the chapter-menu migration.
	if current_row == ROUTE.size() - 1 and not "snow" in completed_chapters:
		completed_chapters.append("snow")
	var saved_completed = config.get_value("journey", "completed", {})
	completed = saved_completed if saved_completed is Dictionary else {}
	relics.clear()
	var saved_relics = config.get_value("journey", "relics", [])
	if saved_relics is Array:
		for item in saved_relics:
			relics.append(String(item))
	gear.clear()
	var saved_gear = config.get_value("journey", "gear", [])
	if saved_gear is Array:
		for id in saved_gear:
			if id is String and not gear.has(id):
				gear.append(id)
	last_message = "欢迎回来，%s。继续翻开下一页食谱。" % player_name


func reset_run() -> void:
	second_checkpoint.clear()
	saved_ch02_flags.clear()
	var state := get_node_or_null("/root/Ch02State")
	if state != null:
		state.flags.clear()
		state.soup_phase = 0
	character_voices_seen.clear()
	magic_progress.restore({})
	cooking_inventory.clear()
	cooking_consumed.clear()
	guards.clear()
	cooking_journal.clear()
	gear.clear()
	snow_core_found = false
	snow_core_use = ""
	snow_dining_restored = false
	ember_cooking_charges = 0
	snow_tunnel_seen = false
	snow_opening_seen = false
	snowleaf_rack_claimed = false
	holiday_coins_claimed = false
	spring_story_stage = SpringStory.KENDEQI
	spring_rest_line = 0
	snowman_nose_returned = false
	snow_side_rewards.clear()
	snow_exploration_cave_entered = false
	snow_exploration_heart = 0.0
	snow_exploration_tracking = ""
	snow_chest_lock_steps.clear()
	snow_lost_items.clear()
	coins = 0
	curio_owned.clear()
	windward_stage = 0
	town_first_performance_done = false
	town_tips_collected = 0
	town_encore_gifts.clear()
	town_leave_light_gift = false
	magic_recipe_received = false
	snow_portrait_seen = false
	snow_route_unlocked = false
	snow_pass_recipe_taught = false
	match_girl_stage = 0
	snow_town_lights_stage = 0
	quest_items.clear()
	wall_portal_unlocked = false
	ice_castle_keys_returned = false
	recipe_arrival_seen = false
	chapter_mode = false
	completed_chapters.clear()
	current_row = -1
	current_col = -1
	selected_row = -1
	selected_col = -1
	selected_type = "battle"
	completed.clear()
	relics.clear()
	last_message = "新的一次尝试。翻开雪原手记。"
	if save_progress() == OK and has_profile():
		var target := ProjectSettings.globalize_path(progress_path)
		DirAccess.copy_absolute(target, target + ".bak")


func node_key(row: int, col: int) -> String:
	return "%d:%d" % [row, col]


func is_available(row: int, node_data: Dictionary) -> bool:
	if row != current_row + 1:
		return false
	if row == 0:
		return true
	return current_col in node_data.get("parents", [])


func select_node(row: int, node_data: Dictionary) -> void:
	chapter_mode = false
	selected_row = row
	selected_col = int(node_data["col"])
	selected_type = String(node_data["type"])


func select_chapter(id: String) -> bool:
	var chapter := get_chapter(id)
	if chapter.get("status", "") != "available":
		return false
	if not has_profile():
		player_name = "奶蛙"
	chapter_id = id
	chapter_mode = true
	selected_row = -1
	selected_col = -1
	selected_type = "battle"
	return true


func complete_selected() -> void:
	if chapter_mode:
		if not chapter_id in completed_chapters:
			completed_chapters.append(chapter_id)
		last_message = "雪原的火光还在。这一页，记下了你的归来。"
		save_progress()
		return
	if selected_row < 0:
		return
	completed[node_key(selected_row, selected_col)] = true
	current_row = selected_row
	current_col = selected_col
	last_message = "第一张食谱残页归位。雪原的火光还在。" if current_row == ROUTE.size() - 1 else "已通过第 %d 层。" % (current_row + 1)
	save_progress()


func fail_selected() -> void:
	last_message = "远征暂告一段落。准备好后，可以再次踏入雪原。"
	selected_row = -1
	selected_col = -1
	selected_type = "battle"
	save_progress()


func resolve_non_combat() -> String:
	var message := ""
	match selected_type:
		"rest":
			message = "你在篝火旁休整，下一场战斗状态全满。"
		"event":
			message = "你发现了雪原中的神秘脚印，获得一次好运。"
			relics.append("雪原好运")
		"treasure":
			message = "宝箱里装着暖烘烘的护符，已加入收藏。"
			relics.append("暖炉护符")
	complete_selected()
	last_message = message
	save_progress()
	return message

func has_snow_hall_route_clue() -> bool:
	return snow_route_unlocked or has_item("_snow_hall_route_matched")


# Derive capacity from completed events so returning to a chapter cannot award them twice.
func final_banquet_magic(resolved_experiments: int = 0) -> int:
	var snow_wishes := int(ice_castle_keys_returned) + int(match_girl_stage == 3)
	snow_wishes += int(snow_town_lights_stage == 4) + int(town_leave_light_gift)
	snow_wishes += int(snow_core_use == "hearth")
	snow_wishes += int(has_item("_snow_traveler_helped") or snow_opening_seen)
	snow_wishes += int(town_first_performance_done) + int(has_item("_luck_milkfish_met"))

	var workshop_wishes := int(Ch02State.has("ch02.valve_shift"))
	workshop_wishes += int(Ch02State.has("ch02.fuel_delivered"))
	workshop_wishes += int(Ch02State.get_flag("ch02.energy_branch", "") == "stove")
	return snow_wishes + workshop_wishes + clampi(resolved_experiments, 0, 3)

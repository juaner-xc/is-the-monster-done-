extends Node
## 旅行手记 · 料理手册自检：各章节配方全部在册，未解锁的显示为灰色。
## 运行：Godot --headless --path . res://tools/validate_recipe_menu.tscn

func _ready() -> void:
	await get_tree().process_frame
	var front = load("res://scenes/front_end.tscn").instantiate()
	add_child(front)
	await get_tree().process_frame
	var book = front.recipe_book
	var saved_journal: Array = RunState.cooking_journal.duplicate()
	var saved_chapter := RunState.chapter_id
	var saved_flags: Dictionary = Ch02State.flags.duplicate(true)
	RunState.cooking_journal.clear()
	Ch02State.flags.erase("ch02.manuscript_found")
	Ch02State.flags.erase("ch02.recipe_magic_kebab")
	Ch02State.flags.erase("ch02.recipe_magic_curry")
	RunState.chapter_id = "snow"
	book.open_book()
	book._set_mode("recipes")
	assert(book.current_chapter == "snow" and book.visible_ids.size() == 7)
	assert(book.selected_id == "fire_ring")
	for id in book.visible_ids:
		book._select_recipe(id)
		await get_tree().create_timer(0.3).timeout
		assert(book.title_label.text == book.Recipes.book_recipe_name(id))
	# 没解锁的默认灰色
	assert(not book._is_unlocked("fire_ring"))
	assert(book.ingredient_status[0].text == "尚未解锁" and book.ingredient_status[1].text == "尚未解锁")
	assert(book.kind_label.text.begins_with("尚未解锁"))
	# 温泉料理也在雪原章节里，未解锁灰色
	assert(book.visible_ids.has("hot_spring_tea") and book.visible_ids.has("hot_spring_cream"))
	book.close_book()
	assert(not book.is_open())
	# 第二章：4 道灶台料理全部在册，未解锁灰色；试做成功后转正常
	book.open_book()
	book._set_mode("recipes")
	book._select_chapter("second")
	assert(book.visible_ids == ["kebab", "curry_rice", "pizza", "corn_tortilla"])
	assert(book.selected_id == "kebab" and book.title_label.text == book._recipe_name("kebab"))
	assert(book.ingredient_names[0].text == "岩羊肉" and book.ingredient_names[1].text == "咖喱粉")
	assert(book.ingredient_status[0].text == "尚未解锁" and book.ingredient_status[1].text == "尚未解锁")
	assert(book.kind_label.text.begins_with("尚未解锁"))
	# 初代魔法师手稿解锁的失传料理：调查手稿后转正常
	Ch02State.flags["ch02.manuscript_found"] = true
	Ch02State.flags["ch02.recipe_magic_kebab"] = true
	book._refresh()
	assert(book._is_unlocked("kebab") and not book.kind_label.text.begins_with("尚未解锁"))
	assert(book.ingredient_status[0].text == "" and book.ingredient_status[1].text == "")
	Ch02State.flags.erase("ch02.manuscript_found")
	Ch02State.flags.erase("ch02.recipe_magic_kebab")
	book._refresh()
	assert(not book._is_unlocked("kebab") and book.kind_label.text.begins_with("尚未解锁"))
	# 灶台试做记录解锁的料理（披萨）
	book._select_recipe("pizza")
	await get_tree().create_timer(0.3).timeout
	assert(book.title_label.text == book._recipe_name("pizza") and book.kind_label.text.begins_with("尚未解锁"))
	RunState.cooking_journal.append("pizza")
	book._refresh()
	assert(book._is_unlocked("pizza") and not book.kind_label.text.begins_with("尚未解锁"))
	assert(book.ingredient_status[0].text == "" and book.ingredient_status[1].text == "")
	RunState.cooking_journal.erase("pizza")
	book._select_chapter("third")
	assert(book.visible_ids.is_empty() and book.hero.visible == false)
	book._select_chapter("snow")
	assert(book.visible_ids.size() == 7 and book.selected_id == "fire_ring")
	book.close_book()
	# 带战斗配方源：本局已激活过滤只看激活的；已记录仍列出全部
	var recipes = load("res://scripts/recipe_system.gd").new()
	front.add_child(recipes)
	book.open_book(recipes)
	assert(book.visible_ids.size() == 7)
	book._set_filter(true)
	assert(book.visible_ids.is_empty() and book.hero.visible == false)
	book._set_filter(false)
	assert(book.visible_ids.size() == 7)
	book.close_book()
	recipes.add_upgrade("chili")
	recipes.add_upgrade("oil")
	RunState.cooking_journal.append("fire_ring")
	book.open_book(recipes)
	book._set_filter(true)
	assert(book.visible_ids.size() == 1 and book.selected_id == "fire_ring")
	assert(book.ingredient_status[0].text.begins_with("已有"))
	RunState.cooking_journal.erase("fire_ring")
	book.close_book()
	var esc = InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	book._input(esc)
	assert(not book.is_open())
	front.queue_free()
	await get_tree().process_frame
	var game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game._open_recipe_book()
	assert(get_tree().paused and game.recipe_book.is_open())
	game.recipe_book.close_book()
	assert(not get_tree().paused)
	game._set_game_paused(true)
	game._open_recipe_book()
	game.recipe_book.close_book()
	assert(get_tree().paused)
	get_tree().paused = false
	RunState.cooking_journal.assign(saved_journal)
	RunState.chapter_id = saved_chapter
	Ch02State.flags = saved_flags
	print("RECIPE_MENU_TESTS_OK: all chapter recipes listed, locked grayed, spring/volcano dishes, bookmarks, page content, filters, Esc, battle pause and paused-menu restore")
	get_tree().quit(0)

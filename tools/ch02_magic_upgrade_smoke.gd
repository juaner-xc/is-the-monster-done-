extends Node
var failures := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1

func run() -> void:
	Ch02State.reset()
	RunState.magic_progress.restore({"level": 8, "needed": 270, "experience": 0, "pending": 0})
	var cave = load("res://scenes/chapter2/volcano_cave.tscn").instantiate()
	add_child(cave)
	await get_tree().process_frame
	cave.riding = false
	cave._entry_handoff_active = false
	cave.player.movement_locked = false
	for d in get_tree().get_nodes_in_group("ch02_dialogue_layer"):
		if d.is_playing(): d.stop()
	var magic = cave.magic_hud
	check(magic != null and magic.meter.get_parent() == cave.player.status_stack, "第二章魔力条已接入状态栏")
	var all_seen := {}
	var correct := true
	for i in 200:
		var options: Array = magic._recipes.get_upgrade_options(3, magic._extra_options)
		var seen := {}
		var local_count := 0
		for opt in options:
			seen[opt.id] = true
			all_seen[opt.id] = true
			if FoodData.VOLCANO_INGREDIENTS.has(opt.id): local_count += 1
		correct = correct and seen.size() == 3 and local_count >= 1
	check(correct and all_seen.size() == 17, "第二章共17种食材，每轮3种不同食材且至少1种火山食材")
	var first_ok := true
	for i in 30:
		for opt in magic._recipes.get_upgrade_options(3):
			first_ok = first_ok and not FoodData.VOLCANO_INGREDIENTS.has(opt.id)
	check(first_ok, "第一章奖励池仍然是原10种")
	for id in FoodData.VOLCANO_INGREDIENTS:
		var icon = preload("res://scripts/condensation_model_preview.gd").new()
		add_child(icon)
		icon.show_ingredient(id, "")
		check(icon.texture is ViewportTexture, id + " 有地图同款3D预览")
		icon.queue_free()
	for i in 3:
		var enemy := Ch02Enemy.new()
		cave.add_child(enemy)
		enemy.take_damage(9999)
		enemy.take_damage(9999)
		await get_tree().process_frame
	check(RunState.magic_progress.level == 9 and RunState.magic_progress.pending == 1, "继承高等级后击杀3只杂兵仍升级且不能重复刷魔力")
	for i in 8:
		await get_tree().process_frame
	check(magic.is_choice_open() and get_tree().paused, "击杀自动打开三选一且暂停游戏")
	if magic.is_choice_open():
		var ui = magic.chooser.upgrade_overlay
		var selected_index := -1
		for i in ui._choices.size():
			if FoodData.VOLCANO_INGREDIENTS.has(ui._choices[i].id):
				selected_index = i
				break
		if selected_index >= 0:
			var id: String = ui._choices[selected_index].id
			var before := RunState.cooking_inventory.ingredient_count(id)
			ui._buttons[selected_index].pressed.emit()
			await get_tree().create_timer(0.75, true).timeout
			check(RunState.cooking_inventory.ingredient_count(id) == before + 1 and RunState.magic_progress.pending == 0 and not get_tree().paused, "选择火山食材入包、消费升级机会并恢复游戏")
		else:
			check(false, "弹窗没有火山食材")
	get_tree().paused = false
	print("CH02_MAGIC_FAILURES=", failures)
	get_tree().quit(failures)

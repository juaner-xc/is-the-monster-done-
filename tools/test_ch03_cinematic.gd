extends SceneTree
var hall
var count := 0
var failures := 0
func _initialize():
	run.call_deferred()
func check(ok: bool, desc: String):
	count += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",desc)
func press(i := 0):
	var buttons: Array = hall.actions.get_children().filter(func(n): return n is Button)
	if i >= buttons.size():
		check(false,"button missing: "+str(i))
		return
	buttons[i].pressed.emit()
func line(expected: String):
	check(hall.panel_body.text == expected,expected)
	press()
func run():
	hall=load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene=hall
	await process_frame
	await process_frame
	check(hall.cinematic_active,"opening cutscene")
	hall._finish_cinematic()
	check(hall.opening_seen,"opening restores control")
	check(hall.points.final_boss.get_parent() == hall.boss, "host interaction belongs to boss")
	check(hall.points.final_boss.global_position.distance_to(hall.boss.global_position) < 6.0, "marker is beside host")
	hall._process(0.016)
	check(hall.nearest == hall.points.final_boss, "arrival finds host from real player position")
	var direction: Vector3 = hall.player.global_position-hall.boss.global_position
	direction.y = 0.0
	var forward: Vector3 = hall.boss.model.global_basis.z
	forward.y = 0.0
	check(forward.normalized().dot(direction.normalized()) > 0.98, "host faces player")
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F
	event.keycode = KEY_F
	event.pressed = true
	root.push_input(event)
	check(hall.panel.visible, "actual F key opens host dialogue")
	line("来得正好。")
	line("饭还热着。")
	line("抱歉，那是别人的位置。")
	line("你一直在等客人吗？")
	line("嗯。")
	line("已经等了一段时间了。")
	line("肯德齐、陶陶……他们都帮过你吧？")
	line("你认识他们？")
	line("当然。这里的每一缕魔力，最后都会流到我这里。")
	hall._finish_cinematic()
	line("雪原，还有火山工坊……")
	line("是你做的？")
	line("那些东西，本就是你们丢进来的。")
	line("现在，我只是准备还给你们。")
	hall._finish_cinematic()
	line("等这扇门彻底打开，一切都会回到它们原本的地方。")
	line("那些被判定失败的料理，那些无人认领的愿望，还有这百年积累的魔力。")
	line("帮我把剩下的能源引过来。")
	line("这本食谱就是你的。")
	check(hall.actions.get_child_count()==2,"two choices")
	press(1)
	line("如果你把能源都抽走，陶陶他们怎么办？")
	line("你们丢弃他们的时候，可没有问过这个问题。")
	line("我答应过他们，要让工坊重新运转起来。")
	line("你和他……说过一样的话。")
	line("让我看看，你能坚持多久。")
	hall._finish_cinematic()
	check(hall.phase==hall.Phase.DEFENSE and hall.act1!=null,"act one")
	hall._on_boss_hit(300)
	hall._use_defense_valve("anchor_west")
	check(hall.cinematic_active and hall.pressure_stage==1 and is_instance_valid(hall.later_acts),"act two transition")
	hall._process(0.016)
	hall._finish_cinematic()
	line("一百年前，他让所有人都能学习魔法。")
	line("他以为，再也不会有东西因为不合格而被丢弃。")
	line("可它们还是源源不断地来到这里！")
	hall.battle_served=2
	hall._use_defense_valve("anchor_east")
	check(hall.cinematic_active and hall.pressure_stage==2 and is_instance_valid(hall.later_acts),"act three transition")
	hall._process(0.016)
	hall._finish_cinematic()
	line("他把一切都给了你们。")
	line("可你们连他的愿望都没有记住。")
	hall._finish_defense_story()
	check(hall.phase==hall.Phase.AFTERMATH and hall.points.memory_box.visible,"post battle manuscript")
	hall.interact("memory_box")
	for i in 7: press()
	line("他……后来还来找过我？")
	line("这么多年？")
	line("那我现在算什么？")
	line("他已经死了。我要等的人，再也不会来了。")
	check(hall.phase==hall.Phase.COOKING and hall.points.kitchen.visible,"unscored cooking unlocked")
	hall.selected_ingredients.assign(["bread","water"])
	hall._begin_meal("煮")
	check(hall.actions.get_children().filter(func(n): return n is Button).size()==1,"only serve button")
	press()
	check(hall.phase==hall.Phase.FINALE and hall.meal_served,"meal carried")
	hall._sit_down(hall._serve_or_taste)
	line("吃饭吧。")
	line("你不准备给它一个名字吗？")
	line("还没想好。")
	line("我还能等他吗？")
	line("当然可以。")
	line("只是，你不用一直等了。")
	check(hall.final_resolved and hall.cinematic_active,"final coat and meal shot")
	hall.queue_free()
	await process_frame
	hall=load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene=hall
	await process_frame
	await process_frame
	hall._finish_cinematic()
	hall.story_stage=1
	hall._set_phase(hall.Phase.OFFER)
	hall._offer_choices()
	press(0)
	check(hall.phase==hall.Phase.SHUTDOWN and hall.final_from_shutdown,"accepted trade")
	for i in 3: hall._offer_shutdown()
	for i in 5: press()
	hall._finish_cinematic()
	check(hall.phase==hall.Phase.DEFENSE and hall.final_from_shutdown,"accepted trade leads to combat")
	hall._finish_defense_story()
	check(hall.phase==hall.Phase.REBUILD,"accepted trade repair after combat")
	for i in 3: hall._rebuild_core()
	check(hall.phase==hall.Phase.AFTERMATH,"repair reaches manuscript")
	print("TOTAL ",count,"; failed ",failures)
	quit(failures)

extends SceneTree

var failures := 0
var returned := false

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	print("PASS " if value else "FAIL ", message)
	if not value: failures += 1

func press_key(page, code := KEY_SPACE) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.physical_keycode = code
	page._input(event)

func expected_letter() -> String:
	return "致每一位玩家:" + \
		"感谢你愿意走进这个并不完美的小小世界。" + \
		"我们花了很多时间，为它搭建场景、编写故事、设计料理，也曾为一个小小的细节反复修改。" + \
		"或许有些地方还不够好，有些故事也没有讲得那么完整。但我们还是希望，你能在这段旅途中，找到一些值得记住的东西。" + \
		"也许是一场雪，也许是一道料理，也许只是某个不经意的相遇。" + \
		"谢谢你，把时间留给了这个故事。" + \
		"—— Is the Monster Done?" + "制作组"

func run() -> void:
	# Opening ending: the recap is gone and the ending card jumps straight to the greed retry choice.
	var open_layer = load("res://scripts/ch03_ending.gd").new()
	root.add_child(open_layer)
	returned = false
	open_layer.play("opening", func(): returned = true, Callable(), func(): pass)
	await process_frame
	check(open_layer.credits_page != null and open_layer.credits_page.name == "EndingSummary", "opening card shown right away without recap")
	check(open_layer.credits_page.heading == "结局 · 开席", "opening card keeps heading")
	check(open_layer.get("skip") == null and open_layer.get("still") == null, "recap widgets removed")
	check(open_layer.get("reunion") == null, "reunion segment removed")
	check(not is_instance_valid(open_layer.credits_music), "opening path has no credits music")
	open_layer.credits_page.action.pressed.emit()
	await process_frame
	check(is_instance_valid(open_layer.greed_screen), "opening card jumps straight to greed choice")
	check(open_layer.credits_page.name == "EndingSummary", "opening skips farewell letter and credits roll")
	await create_timer(1.8, true).timeout
	check(open_layer.greed_buttons.size() == 2 and not open_layer.greed_buttons[1].disabled, "greed buttons ready after jump")
	check(not returned, "opening waits for a greed choice")
	paused = false
	open_layer.queue_free()
	await process_frame

	for id in ["upright"]:
		var layer = load("res://scripts/ch03_ending.gd").new()
		root.add_child(layer)
		returned = false
		layer.play(id, func(): returned = true, Callable(), Callable())
		# No recap and no epilogue theater: the ending opens straight on the summary card.
		check(layer.get("reunion") == null, id + " has no reunion segment")
		check(layer.credits_page.name == "EndingSummary", id + " original summary")
		layer.credits_page.action.pressed.emit()
		await process_frame

		# --- Final letter (reused dynamic ink effect) ---
		var letter = layer.credits_page
		check(letter.name == "FarewellLetter", id + " farewell letter follows")
		# Credits music (渚) starts with the letter at 1:07 and runs to the track's end.
		check(is_instance_valid(layer.credits_music) and layer.credits_music.playing, id + " credits music starts with letter")
		if is_instance_valid(layer.credits_music):
			var music = layer.credits_music
			check(absf(music.stream.get_length() - 250.0) < 1.2, id + " credits track length " + str(music.stream.get_length()))
			check(not music.stream.loop, id + " credits track does not loop")
			check(layer.CREDITS_MUSIC_START == 67.0, id + " credits music starts at 1:07")
			check(absf(layer.credits_music_remaining - (music.stream.get_length() - 67.0)) < 1.5, id + " remaining playback covers 1:07 to the end")
			check(music.bus == "BGM" or AudioServer.get_bus_index("BGM") < 0, id + " credits music on BGM bus")
		var want := expected_letter()
		var got := ""
		for glyph in letter.glyphs:
			got += glyph.text
			check(letter.FONT.has_char(glyph.text.unicode_at(0)), "font glyph " + glyph.text)
		check(got == want, "letter text complete")
		check(got.contains("致每一位玩家:") and got.contains("谢谢你，把时间留给了这个故事。"), "letter copy")
		check(got.contains("—— Is the Monster Done?制作组"), "signature uses English title then 制作组")
		# bold emphasis lines reuse the same glyph pipeline with an emboldened variation
		var bold_count := 0
		for glyph in letter.glyphs:
			if glyph.get_theme_font("font") is FontVariation:
				bold_count += 1
		check(bold_count == "致每一位玩家:".length() + "谢谢你，把时间留给了这个故事。".length(), "emphasis lines emboldened")
		# every glyph stays inside the 1280x720 stage
		var in_stage := true
		for glyph in letter.glyphs:
			var ox: float = letter.stage_origin.x
			var oy: float = letter.stage_origin.y
			var sw: float = 1280.0 * letter.stage_scale
			var sh: float = 720.0 * letter.stage_scale
			if glyph.position.x < ox - 0.5 or glyph.position.x + glyph.size.x > ox + sw + 0.5:
				in_stage = false
			if glyph.position.y < oy - 0.5 or glyph.position.y + glyph.size.y > oy + sh + 0.5:
				in_stage = false
		check(in_stage, "all glyphs inside stage")
		check(letter.action.disabled and letter.action.modulate.a < 0.01, "continue button hidden during reveal")
		press_key(letter)
		check(not letter.leaving, "early key ignored before reveal completes")
		letter.action.pressed.emit()
		check(not letter.leaving, "button ignored before reveal completes")
		letter.elapsed = letter.reveal_done + 0.01
		letter._process(0.0)
		var all_visible := true
		for glyph in letter.glyphs:
			if glyph.modulate.a < 0.999:
				all_visible = false
		check(all_visible, "all glyphs revealed")
		check(not letter.action.disabled, "continue button enabled after reveal")
		check(letter.action.modulate.a < 0.01, "button waits briefly before fading in")
		check(letter.action.mouse_filter == Control.MOUSE_FILTER_STOP, "button accepts clicks after reveal")
		letter.elapsed = letter.reveal_done + 6.0
		letter._process(0.0)
		check(letter.action.modulate.a > 0.99, "continue button fully shown")
		var bounded := true
		for i in letter.glyphs.size():
			var g = letter.glyphs[i]
			var d: Vector2 = g.position - letter.origins[i]
			if absf(d.x) > 0.5 * letter.motion_scale + 0.001 or absf(d.y) > 1.5 * letter.motion_scale + 0.001 or absf(g.rotation_degrees) > 0.351:
				bounded = false
		check(bounded, "glyph drift stays bounded")
		check(letter.glyphs[0].position != letter.origins[0] or letter.glyphs[5].position != letter.origins[5], "glyphs drift independently")
		if id == "upright":
			press_key(letter, KEY_ESCAPE)
		else:
			press_key(letter, KEY_SPACE)
		check(letter.leaving, "player advances after reveal")
		await create_timer(1.0, true).timeout

		# --- Scrolling credits card ---
		var roll = layer.credits_page
		check(roll.name == "CreditsRoll", id + " credits roll follows")
		if roll.name == "CreditsRoll":
			var texts := []
			for key in ["Title", "Role0", "Name0_0", "Role1", "Name1_0", "Role2", "Name2_0", "Name2_1", "TheEnd"]:
				texts.append(roll.labels[key].text)
			check(texts == ["制作人员名单", "游戏策划", "王椿婷", "视觉设计", "王椿婷 · 陈欣怡 · 练品言", "特别感谢", "奶蛙给予的灵感", "以及所有支持我们的朋友", "THE END"], "credits copy")
			roll.elapsed = 0.0
			roll._process(0.0)
			check(roll._roll_top() >= 720.0, "roll starts below the screen")
			var prev: float = roll._roll_top()
			var rising := true
			for t in [2.0, 4.0, 6.0, 8.0, 10.0, 12.0]:
				roll.elapsed = t
				roll._process(0.0)
				if roll._roll_top() >= prev:
					rising = false
				prev = roll._roll_top()
			check(rising, "roll keeps moving upward")
			var settled: bool = absf(roll._roll_top() - roll.final_top) < 0.01
			check(settled, "roll rests on composed card at " + str(roll.final_top))
			var end_label: Label = roll.labels["TheEnd"]
			check(end_label.position.y + end_label.size.y <= 720.0 * roll.stage_scale + 0.5, "THE END visible inside the screen")
			# first key during the roll only snaps to the final card
			roll.elapsed = 1.0
			roll._process(0.0)
			press_key(roll)
			check(absf(roll.elapsed - roll.SCROLL_TIME) < 0.001 and not roll.leaving, "key during roll snaps to final card")
			# second key leaves via fade and fades the credits music with it
			check(layer.credits_music_remaining > 0.0, id + " music still has time left before skip")
			press_key(roll)
			check(roll.leaving, "settled credits advance on key")
			check(layer.credits_music_remaining <= 0.0, id + " leaving fades the credits music")
			await create_timer(1.0, true).timeout
			if id == "opening":
				check(is_instance_valid(layer.greed_screen), "A keeps greed choice")
			else:
				check(returned and not paused, "B keeps return callback")
		paused = false
		layer.queue_free()
		await process_frame

	# Auto-advance path: resting card holds briefly then fades on its own.
	var layer2 = load("res://scripts/ch03_ending.gd").new()
	root.add_child(layer2)
	returned = false
	layer2.play("upright", func(): returned = true, Callable(), Callable())
	layer2.credits_page.action.pressed.emit()
	await process_frame
	var letter2 = layer2.credits_page
	letter2.elapsed = letter2.reveal_done + 0.01
	letter2._process(0.0)
	letter2.action.pressed.emit()
	await create_timer(1.0, true).timeout
	var roll2 = layer2.credits_page
	check(roll2.name == "CreditsRoll", "auto path reaches credits")
	roll2.elapsed = roll2.SCROLL_TIME + 0.5
	roll2._process(0.0)
	check(not roll2.leaving, "credits hold before fading")
	# The rested card stays until the credits music (from 1:07 to track end) finishes.
	roll2.elapsed = roll2.SCROLL_TIME + roll2.HOLD_TIME + 0.01
	roll2._process(0.0)
	check(layer2.credits_music_remaining > 60.0 and not roll2.leaving, "credits stay on THE END while music plays")
	layer2.credits_music_remaining = 0.0
	roll2._process(0.0)
	check(roll2.leaving, "credits auto-advance once music ends")
	await create_timer(1.0, true).timeout
	check(returned and not paused, "auto path returns to menu")
	paused = false
	layer2.queue_free()
	await process_frame

	print("FAREWELL failures=", failures)
	quit(failures)

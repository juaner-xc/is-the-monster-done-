extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var path := "res://scenes/hero_film.tscn" if "--hero-intro" in OS.get_cmdline_user_args() else "res://scenes/chapter1_film.tscn"
	var film := load(path).instantiate() as Control
	root.add_child(film)
	current_scene = film
	await process_frame
	if "--natural" not in OS.get_cmdline_user_args():
		film._finish()
	var exterior := false
	var bedroom := false
	var frames := 0
	var last_tick := Time.get_ticks_msec()
	var worst_gap := 0
	while frames < 7200:
		await process_frame
		var now := Time.get_ticks_msec()
		var gap := now - last_tick
		if gap > 250:
			print("INTRO_FRAME_GAP ms=", gap, " stage=", root.get_node("CinematicFlow").snow_loading_label.text)
		worst_gap = maxi(worst_gap, gap)
		last_tick = now
		frames += 1
		var game := current_scene
		if game == null or not game.has_method("_finish_cinematic_entry"):
			continue
		var house := game.get_node_or_null("SnowWorld/House")
		if house == null or not house.opening_active():
			continue
		if game.cinematic_entry and not house.get_node("Roof").visible:
			bedroom = true
		elif game.cinematic_entry and house.get_node("Roof").visible:
			exterior = true
		if house.dialogue_open:
			var wake: bool = house.opening.stage == house.opening.WAKE and not game.cinematic_entry
			var veil_clear: bool = not root.get_node("CinematicFlow").snow_veil.visible
			var town_ready: bool = game.snow_town.startup_ready and is_instance_valid(game.snow_town._town.lights_errand)
			var landscape_ready: bool = game.get_node("TreeRingLayout").landscape_ready
			var rendering_restored: bool = not root.disable_3d
			print("INTRO_TEST exterior=", exterior, " bedroom=", bedroom, " wake=", wake, " veil_clear=", veil_clear, " town=", town_ready, " forest=", landscape_ready, " render=", rendering_restored, " max_frame_gap_ms=", worst_gap)
			quit(0 if exterior and bedroom and wake and veil_clear and town_ready and landscape_ready and rendering_restored else 1)
			return
	print("INTRO_TEST timeout")
	quit(1)


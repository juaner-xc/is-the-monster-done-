extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var chapter := load("res://scenes/chapter2/volcano_cave.tscn").instantiate() as Node
	root.add_child(chapter)
	current_scene = chapter
	await create_timer(1.8).timeout
	var music := chapter.get_node_or_null("Chapter2BGM") as AudioStreamPlayer
	var ok := music != null and music.playing and music.stream is AudioStreamMP3
	if ok:
		var stream := music.stream as AudioStreamMP3
		ok = stream.loop and stream.get_length() > 30.0 and absf(music.volume_db + 14.0) < 0.15
		print("CH02_BGM playing=", music.playing, " duration=", stream.get_length(), " loop=", stream.loop, " volume_db=", music.volume_db)
	chapter.queue_free()
	await process_frame
	ok = ok and not is_instance_valid(music)
	print("CH02_BGM_RESULT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)

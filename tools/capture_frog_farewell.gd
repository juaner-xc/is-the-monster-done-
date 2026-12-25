extends SceneTree
## Renders the closing pages to PNG for visual review.
## Usage: Godot.exe --path . --script res://tools/capture_frog_farewell.gd
## Optional env: CAPTURE_W / CAPTURE_H (default 1280x720).
var suffix := ""

func _initialize() -> void:
	run.call_deferred()

func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	print("CAPTURE ", name, " ", img.get_size(), " ", img.save_png("res://stage_work_tmp/%s.png" % name))

func run() -> void:
	# Optional CAPTURE_W / CAPTURE_H env overrides (default 1280x720); files get a size suffix.
	var w := int(OS.get_environment("CAPTURE_W")) if OS.has_environment("CAPTURE_W") else 1280
	var h := int(OS.get_environment("CAPTURE_H")) if OS.has_environment("CAPTURE_H") else 720
	root.size = Vector2i(w, h)
	suffix = "" if Vector2i(w, h) == Vector2i(1280, 720) else "_%dx%d" % [w, h]
	await process_frame
	# letter: mid reveal + settled
	var letter = load("res://scenes/frog_farewell/FarewellLetter.tscn").instantiate()
	root.add_child(letter)
	await process_frame
	letter.elapsed = letter.reveal_done * 0.62
	letter._process(0.0)
	await shot("farewell_letter_mid" + suffix)
	letter.elapsed = letter.reveal_done + 5.0
	letter._process(0.0)
	await shot("farewell_letter_full" + suffix)
	letter.queue_free()
	await process_frame
	# credits: mid scroll + settled card
	var roll = load("res://scenes/frog_farewell/CreditsRoll.tscn").instantiate()
	root.add_child(roll)
	await process_frame
	roll.elapsed = 5.0
	roll._process(0.0)
	await shot("farewell_credits_mid" + suffix)
	roll.elapsed = roll.SCROLL_TIME
	roll._process(0.0)
	await shot("farewell_credits_final" + suffix)
	quit()

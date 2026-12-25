extends "res://scripts/opening_film.gd"
## This scene also serves as a backwards-compatible chapter entrance router.
## Actual playback is embedded in the live workshop after the arrival minecart stops.

signal meeting_finished
var embedded_meeting := false

func _ready() -> void:
	if not embedded_meeting:
		var target := String(CinematicFlow.pending_scene)
		CinematicFlow.pending_scene = ""
		CinematicFlow.from_film = false
		CinematicFlow.clear_hold()
		get_tree().change_scene_to_file.call_deferred(target if not target.is_empty() else "res://scenes/chapter2/volcano_cave.tscn")
		return
	entry_chapter_id = "second"
	movie_path = "res://assets/cinematics/taotao_meeting_new.ogv"
	first_frame_path = "res://assets/cinematics/taotao_meeting_new_first.png"
	last_frame_path = "res://assets/cinematics/taotao_meeting_new_last.png"
	skip_message = "跳过陶陶初遇动画，继续剧情？"
	skip_accept = "继续剧情"
	snow_arrival = false
	seamless_handoff = true
	CinematicFlow.hold_dissolve = 1.05
	super._ready()
	back.text = "继续剧情"


func _request_next() -> void:
	# The destination is already loaded underneath the overlay.
	load_requested = true
	load_error = ""


func _process(delta: float) -> void:
	if embedded_meeting:
		super._process(delta)


func _unhandled_input(event: InputEvent) -> void:
	if embedded_meeting:
		super._unhandled_input(event)


func _finish() -> void:
	if not embedded_meeting or leaving:
		return
	leaving = true
	confirmation.hide()
	pause_button.hide()
	skip_button.hide()
	retry.hide()
	back.hide()
	# Hold the last frame over the SAME loaded level while the player is placed
	# by TaoTao. No scene reload, no second minecart ride.
	CinematicFlow.hold_frame(last_frame_path)
	if is_instance_valid(video):
		video.paused = true
		var tail := create_tween()
		tail.tween_property(video, "volume_db", -55.0, 0.18)
		await tail.finished
		video.stop()
	meeting_finished.emit()


func _retry() -> void:
	if leaving or not embedded_meeting:
		return
	var stream := load(movie_path) as VideoStream
	if stream == null:
		_error("开场影片未能读取。可重试，或继续剧情。")
		return
	load_error = ""
	elapsed = 0.0
	shade.modulate.a = 0.0
	hint.text = ""
	retry.hide()
	back.hide()
	pause_button.show()
	skip_button.show()
	video.stream = stream
	video.paused = false
	video.volume_db = 0.0
	video.show()
	video.play()


func _return_to_chapter() -> void:
	_finish()

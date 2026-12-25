extends CanvasLayer

const Catalog := preload("res://scripts/achievement_catalog.gd")
const Board := preload("res://scripts/achievement_board.gd")
const Recipes := preload("res://scripts/recipe_system.gd")
const Sound := preload("res://assets/Audio/achievements/sfxmint-gem-collect-03.mp3")
const SHORTCUT_SCENES := [
	"res://scenes/front_end.tscn",
	"res://scenes/main.tscn",
	"res://scenes/chapter2/volcano_cave.tscn",
	"res://scenes/final_banquet_hall.tscn",
]
const ENDINGS := ["opening", "return", "long_wait", "feast", "confused", "atonement", "upright", "true_feast"] # Legacy IDs recognize existing achievements only.

# Alternate between two complete snapshots. An interrupted write leaves the other slot usable.
const SAVE_SLOTS := ["user://achievements.cfg", "user://achievements.backup.cfg"]
var _revision := 0
var _unlocked: Dictionary = {}
var _pending: Dictionary = {}
var _notifications: Array[String] = []
var _presenting := false
var _board: Control
var _audio: AudioStreamPlayer
var _retry := Timer.new()
var _mouse_mode := Input.MOUSE_MODE_VISIBLE
var _was_paused := false
var _previous_focus: Control


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_unlocks()
	_board = Board.new()
	add_child(_board)
	_board.close_requested.connect(close)
	_audio = AudioStreamPlayer.new()
	_audio.stream = Sound
	_audio.volume_db = -12.0
	if AudioServer.get_bus_index("SFX") >= 0:
		_audio.bus = &"SFX"
	add_child(_audio)
	_retry.wait_time = 2.0
	_retry.one_shot = true
	_retry.timeout.connect(_flush)
	add_child(_retry)
	RunState.progress_changed.connect(_sync_adventure.bind(true))
	Ch02State.flag_changed.connect(_on_flag_changed)
	# Recognize milestones already present in any adventure state loaded by the game.
	_sync_adventure(false)
	for key in Catalog.VOLCANO_FLAGS:
		if Ch02State.has(key):
			_mark(Catalog.VOLCANO_FLAGS[key], false)
	if Ch02State.get_flag("journey.ending") in ENDINGS:
		_mark("hall_ending", false)
	_flush()


func is_open() -> bool:
	return _board.book_visible()


func is_unlocked(id: String) -> bool:
	return _unlocked.has(id)


func unlock(id: String) -> void:
	if _mark(id, true):
		_flush()


func open() -> void:
	if is_open() or get_tree().current_scene == null or get_tree().paused:
		return
	_was_paused = get_tree().paused
	# Release the menu cursor before saving the underlying mouse mode.
	get_tree().call_group("menu_fireworks_cursor", "set_overlay_blocked", true)
	_mouse_mode = Input.mouse_mode
	_previous_focus = get_viewport().gui_get_focus_owner()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_board.open_book(_unlocked)


func close() -> void:
	if not is_open():
		return
	_board.close_book()
	get_tree().paused = _was_paused
	Input.mouse_mode = _mouse_mode
	get_tree().call_group("menu_fireworks_cursor", "set_overlay_blocked", false)
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null


func _input(event: InputEvent) -> void:
	if DeathRespawn.active: return
	if is_open() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key == KEY_F8:
			get_viewport().set_input_as_handled()
			if is_open():
				close()
			elif get_tree().current_scene != null and get_tree().current_scene.scene_file_path in SHORTCUT_SCENES:
				open()


func _sync_adventure(announce: bool) -> void:
	if RunState.snow_penguin_count() >= 3:
		_mark("snow_penguin_friend", announce)
	if RunState.ice_castle_keys_returned:
		_mark("snow_keys", announce)
	if RunState.magic_recipe_received:
		_mark("snow_recipe", announce)
	if RunState.snow_town_lights_stage >= 4:
		_mark("snow_lights", announce)
	if RunState.snow_core_use in ["hearth", "pot", "staff"]:
		_mark("snow_hearth", announce)
	if RunState.has_item("_luck_milkfish_met"):
		_mark("snow_milkfish", announce)
	if RunState.completed_chapters.has("third"):
		_mark("hall_ending", announce)
	if not is_unlocked("cooking_three") and RunState.cooking_journal.size() >= 3:
		var made := 0
		for id in RunState.cooking_journal:
			if not FoodData.recipe_by_id(id).is_empty() or Recipes.RECIPE_DETAILS.has(id) or Recipes.COOKED_RECIPE_DETAILS.has(id):
				made += 1
		if made >= 3:
			_mark("cooking_three", announce)
	if announce:
		_flush()


func _on_flag_changed(key: String, value: Variant) -> void:
	if key == "journey.ending" and value in ENDINGS:
		unlock("hall_ending")
	elif Catalog.VOLCANO_FLAGS.has(key) and value == true:
		unlock(Catalog.VOLCANO_FLAGS[key])


func _mark(id: String, announce: bool) -> bool:
	if not Catalog.ENTRIES.has(id) or _unlocked.has(id) or _pending.has(id):
		return false
	_pending[id] = announce
	return true


func _flush() -> void:
	if _pending.is_empty():
		return
	var next := _revision + 1
	var config := ConfigFile.new()
	var ids := PackedStringArray(_unlocked.keys())
	ids.append_array(PackedStringArray(_pending.keys()))
	config.set_value("book", "unlocked", ids)
	config.set_value("book", "revision", next)
	var error := config.save(SAVE_SLOTS[next % SAVE_SLOTS.size()])
	if error != OK:
		push_warning("Unable to save achievement book: %s" % error_string(error))
		_retry.start()
		return
	_retry.stop()
	_revision = next
	for id in _pending:
		_unlocked[id] = true
		if _pending[id]:
			_notifications.append(id)
	_pending.clear()
	_board.refresh(_unlocked)
	if not _presenting and not _notifications.is_empty():
		_presenting = true
		_present_queue.call_deferred()


func _load_unlocks() -> void:
	for path in SAVE_SLOTS:
		var config := ConfigFile.new()
		if config.load(path) != OK:
			continue
		var ids: Variant = config.get_value("book", "unlocked", [])
		var revision: Variant = config.get_value("book", "revision", 0)
		if not (ids is PackedStringArray or ids is Array) or not revision is int or revision <= 0:
			continue
		_revision = maxi(_revision, revision)
		for id in ids:
			if id is String and Catalog.ENTRIES.has(id):
				_unlocked[id] = true


func _present_queue() -> void:
	_audio.stop()
	if _notifications.is_empty():
		_presenting = false
		return
	var id := _notifications.pop_front() as String
	var animation: Tween = _board.present(id)
	_audio.play()
	animation.finished.connect(_present_queue, CONNECT_ONE_SHOT)

extends SceneTree
## 章二 BGM 与音频总线自检：配乐真的在放、循环、音量收到位，四条总线都在且都汇到 Master。
## 运行：Godot --headless --path . --script res://tools/check_ch02_bgm.gd

const BUSES := ["BGM", "SFX", "Ambience"]

var failures: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	_check_buses()
	await _check_music()
	if failures.is_empty():
		print("CH02_BGM_RESULT PASS")
		quit(0)
	else:
		print("CH02_BGM_RESULT FAIL %d 项：" % failures.size())
		for failure in failures:
			print("  - ", failure)
		quit(1)


## 总线布局：Master 之外三条，各自汇到 Master。少一条就说明 default_bus_layout.tres 没被加载。
func _check_buses() -> void:
	_check(AudioServer.get_bus_index("Master") == 0, "Master 总线是 0 号")
	for name in BUSES:
		var index := AudioServer.get_bus_index(name)
		_check(index >= 0, "%s 总线存在" % name)
		if index >= 0:
			_check(String(AudioServer.get_bus_send(index)) == "Master", "%s 总线汇到 Master" % name)
	# 第三章按 "Music" 探测自己的配乐总线，这里建过就会连带改它的混音——锁死不许出现
	_check(AudioServer.get_bus_index("Music") < 0, "没有名叫 Music 的总线（不干扰第三章）")


func _check_music() -> void:
	var chapter := load("res://scenes/chapter2/volcano_cave.tscn").instantiate() as Node
	root.add_child(chapter)
	current_scene = chapter
	await create_timer(1.8).timeout
	var music := chapter.get_node_or_null("Chapter2BGM") as AudioStreamPlayer
	_check(music != null, "章二 BGM 播放器已生成")
	if music != null:
		var stream := music.stream as AudioStreamMP3
		_check(music.playing, "BGM 正在播放")
		_check(stream != null, "BGM 是 MP3 流")
		if stream != null:
			_check(stream.loop, "BGM 已开循环")
			_check(stream.get_length() > 30.0, "BGM 时长 > 30 秒（%.1f）" % stream.get_length())
		_check(absf(music.volume_db + 14.0) < 0.15, "BGM 淡入到 -14dB（%.2f）" % music.volume_db)
		_check(String(music.bus) == "BGM", "BGM 播放器挂在 BGM 总线（%s）" % music.bus)
		print("CH02_BGM playing=", music.playing, " bus=", music.bus,
			" volume_db=", music.volume_db)
	# 底噪走 Ambience：只验路由，不验听感（headless 听不到）
	var ambience := chapter.get_node_or_null("Ch02Ambience") as AudioStreamPlayer
	_check(ambience != null, "环境底噪节点存在")
	if ambience != null:
		_check(String(ambience.bus) == "Ambience", "底噪挂在 Ambience 总线（%s）" % ambience.bus)
	chapter.queue_free()
	await process_frame
	_check(music == null or not is_instance_valid(music), "场景释放后 BGM 播放器一起销毁")


func _check(condition: bool, text: String) -> void:
	if condition:
		print("  [PASS] ", text)
	else:
		print("  [FAIL] ", text)
		failures.append(text)

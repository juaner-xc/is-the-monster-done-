extends SceneTree
## 矿车滑出洞口的车轮声自检：滑行期间在响、循环跳过淡出尾巴、跟着车走、到站收声。
## 运行：Godot --headless --path . --script res://tools/check_ch02_ride.gd

var failures: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var chapter := load("res://scenes/chapter2/volcano_cave.tscn").instantiate() as Node
	root.add_child(chapter)
	current_scene = chapter
	await create_timer(1.2).timeout

	var cart = chapter.get("minecart")
	_check(cart != null, "矿车节点存在")
	var roll := chapter.get("_cart_roll") as AudioStreamPlayer3D
	_check(roll != null, "滑行期间有车轮播放器")
	if roll != null:
		_check(roll.playing, "车轮声正在播")
		_check(String(roll.bus) == "SFX", "车轮声挂在 SFX 总线（%s）" % roll.bus)
		var stream := roll.stream as AudioStreamWAV
		_check(stream != null, "车轮声是程序化 WAV")
		if stream != null:
			_check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "车轮声已设成正向循环")
			var frames := stream.data.size() / 2
			_check(stream.loop_end > 0 and stream.loop_end < frames,
				"循环终点跳过了淡出尾巴（loop_end=%d / %d 帧）" % [stream.loop_end, frames])
		# 车在滑，声源必须跟着车；差一帧也算没跟上
		if cart != null:
			var gap: float = roll.global_position.distance_to((cart as Node3D).global_position)
			_check(gap < 0.25, "声源贴着矿车（相距 %.3f 米）" % gap)

	# 滑行 5.4 秒，等到站之后车轮声要收干净，不能留一条永远在响的循环
	await create_timer(5.2).timeout
	_check(chapter.get("_cart_roll") == null, "到站后车轮播放器已交还")
	_check(not is_instance_valid(roll) or not roll.playing or roll.volume_db < -40.0,
		"到站后车轮声已淡出")

	chapter.queue_free()
	await process_frame
	if failures.is_empty():
		print("CH02_RIDE_RESULT PASS")
		quit(0)
	else:
		print("CH02_RIDE_RESULT FAIL %d 项：" % failures.size())
		for failure in failures:
			print("  - ", failure)
		quit(1)


func _check(condition: bool, text: String) -> void:
	if condition:
		print("  [PASS] ", text)
	else:
		print("  [FAIL] ", text)
		failures.append(text)

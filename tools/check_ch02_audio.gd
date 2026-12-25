extends SceneTree
## 第二章音频技术自检：程序化音效的波形 / 电平 / 时长 / 循环、总线路由、播放池与缓存。
## 只验数据，不替人耳做听感判断；听感核对走 output/ch02_audio_preview/index.html。
## 运行：Godot --headless --path . --script res://tools/check_ch02_audio.gd

const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")
const RATE := 22050

## 设计时长（秒）：配方改了就同步改这里，免得「时长偏了」没人发现
const EXPECTED_DUR := {
	"bell": 1.1, "bell_cart": 2.15, "clank": 0.48, "lid_knock": 0.76, "plate_clink": 0.18,
	"pipe_suck": 0.85, "valve_turn": 0.55, "cart_roll": 1.2, "slime_hit": 0.14,
	"slime_die": 0.34, "player_hurt": 0.28, "step": 0.09, "boss_roar": 1.6,
	"amb_lava": 12.0, "pot_bubble": 0.69, "cook_fail": 0.52, "ice_crack": 0.46,
	"lift_motor": 1.12, "paper_take": 0.4, "radio_hum": 2.4, "dish_swing": 0.24,
	"dish_sizzle": 0.62, "dish_thud": 0.42, "dish_shot": 0.13, "dish_sip": 0.43,
}

## 需要循环播放的配方
const LOOPING := ["amb_lava", "radio_hum"]

var failures: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	_check_ids()
	_check_waveforms()
	_check_buses()
	await _check_pool()
	if failures.is_empty():
		print("CH02_AUDIO_RESULT PASS")
		quit(0)
	else:
		print("CH02_AUDIO_RESULT FAIL %d 项：" % failures.size())
		for failure in failures:
			print("  - ", failure)
		quit(1)


func _check_ids() -> void:
	var seen := {}
	for id in AUDIO.IDS:
		if seen.has(id):
			_fail("音效 id 重复：%s" % String(id))
		seen[id] = true
	_check(AUDIO.IDS.size() == 26, "融合后程序化音效配方共 26 条（实际 %d）" % AUDIO.IDS.size())
	_check(seen.has("dock_collapse"), "保留原版坍塌音效")
	for id in EXPECTED_DUR.keys():
		_check(seen.has(id), "设计清单里的 %s 仍在 IDS 中" % String(id))


func _check_waveforms() -> void:
	AUDIO.prewarm()
	var bell_a: AudioStreamWAV = AUDIO.stream_for("bell")
	var bell_b: AudioStreamWAV = AUDIO.stream_for("bell")
	_check(bell_a != null and bell_a == bell_b, "同一配方二次取用返回同一缓存实例")
	var probe := 0
	for id in AUDIO.IDS:
		var key := String(id)
		var stream: AudioStreamWAV = AUDIO.stream_for(key)
		if stream == null:
			_fail("%s 没有生成波形" % key)
			continue
		var frames := stream.data.size() / 2
		var duration := float(frames) / float(stream.mix_rate)
		var peak := 0
		var clipped := 0
		var sum_sq := 0.0
		for i in frames:
			var value := stream.data.decode_s16(i * 2)
			var abs_value := absi(value)
			if abs_value > peak:
				peak = abs_value
			if abs_value >= 32767:
				clipped += 1
			sum_sq += float(value) * float(value)
		var rms := sqrt(sum_sq / float(maxi(frames, 1)))
		var peak_db := linear_to_db(float(peak) / 32767.0)
		var rms_db := linear_to_db(maxf(rms / 32767.0, 0.000001))
		var loop_expected := key in LOOPING
		print("AUDIO_STAT %-13s dur=%.3f peak=%6.1fdB rms=%6.1fdB clip=%d loop=%s"
				% [key, duration, peak_db, rms_db, clipped, str(stream.loop_mode != AudioStreamWAV.LOOP_DISABLED)])
		_check(stream.format == AudioStreamWAV.FORMAT_16_BITS, "%s 是 16 位 PCM" % key)
		_check(stream.mix_rate == RATE, "%s 采样率 %d" % [key, RATE])
		_check(stream.data.size() > 0 and stream.data.size() % 2 == 0, "%s 波形非空且字节对齐" % key)
		_check(peak >= 3000, "%s 不是静音（峰值 %.1fdB）" % [key, peak_db])
		_check(peak < 32767, "%s 没有削顶（峰值 %.1fdB）" % [key, peak_db])
		_check(clipped == 0, "%s 没有满幅采样（%d）" % [key, clipped])
		_check(duration >= 0.05 and duration <= 14.0, "%s 时长在合理范围（%.2fs）" % [key, duration])
		if EXPECTED_DUR.has(key):
			var want := float(EXPECTED_DUR[key])
			_check(absf(duration - want) <= 0.06, "%s 时长 %.2fs ≈ 设计 %.2fs" % [key, duration, want])
		if loop_expected:
			_check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD
					and stream.loop_end > 0 and stream.loop_end <= frames,
					"%s 设了向前循环" % key)
		if key == "amb_lava":
			probe = frames
			_check(frames == RATE * 12, "熔岩底噪正好 12 秒（%d 帧）" % frames)
	_check(probe > 0, "熔岩底噪样本已统计")


func _check_buses() -> void:
	for bus_name in ["BGM", "SFX", "Ambience"]:
		var index := AudioServer.get_bus_index(bus_name)
		_check(index >= 0, "%s 总线存在" % bus_name)
		_check(AUDIO.resolve_bus(bus_name) == StringName(bus_name), "resolve_bus(%s) 命中" % bus_name)
	_check(AUDIO.resolve_bus("NoSuchBus") == &"Master", "未知总线回落到 Master")


func _check_pool() -> void:
	var host := Node.new()
	host.name = "AudioProbeHost"
	root.add_child(host)
	AUDIO.play_3d(host, "bell", Vector3(1.0, 2.0, 3.0), -6.0, 30.0)
	AUDIO.play_2d(host, "clank", -12.0)
	AUDIO.play_step(host, Vector3.ZERO, -16.0)
	var pool3: Array = host.get_meta("__ch02_audio_3d", []) as Array
	var pool2: Array = host.get_meta("__ch02_audio_2d", []) as Array
	_check(pool3.size() >= 1, "3D 播放池已建立（%d）" % pool3.size())
	_check(pool2.size() == 1, "2D 播放池已建立（%d）" % pool2.size())
	if not pool3.is_empty():
		var p3 := pool3[0] as AudioStreamPlayer3D
		_check(p3 != null and p3.stream == AUDIO.stream_for("bell"), "3D 播放器拿到铃的波形")
		if p3 != null:
			_check(String(p3.bus) == "SFX", "3D 播放器走 SFX 总线（%s）" % p3.bus)
	if not pool2.is_empty():
		var p2 := pool2[0] as AudioStreamPlayer
		_check(p2 != null and p2.stream == AUDIO.stream_for("clank"), "2D 播放器拿到闷响波形")
		if p2 != null:
			_check(String(p2.bus) == "SFX", "2D 播放器走 SFX 总线（%s）" % p2.bus)
	var loop_player := AUDIO.play_3d_loop(host, "radio_hum", Vector3.ZERO, -22.0, 8.0, 0.0)
	_check(loop_player != null, "循环播放器已创建")
	if loop_player != null:
		var loop_stream := loop_player.stream as AudioStreamWAV
		_check(loop_stream != null and loop_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,
				"循环副本开了 LOOP_FORWARD")
		_check(String(loop_player.bus) == "SFX", "循环播放器走 SFX 总线")
	var ambience := AUDIO.spawn_ambience(host)
	_check(ambience != null and ambience.name == "Ch02Ambience", "环境底噪节点已生成")
	if ambience != null:
		_check(String(ambience.bus) == "Ambience", "底噪走 Ambience 总线（%s）" % ambience.bus)
		_check(ambience.stream != null and ambience.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,
				"底噪流是循环的")
	host.queue_free()
	await process_frame
	_check(not is_instance_valid(host), "宿主释放后播放器一并销毁")


func _check(condition: bool, text: String) -> void:
	if condition:
		print("  [PASS] ", text)
	else:
		_fail(text)


func _fail(text: String) -> void:
	print("  [FAIL] ", text)
	failures.append(text)

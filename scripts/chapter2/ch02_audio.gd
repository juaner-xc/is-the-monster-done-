class_name Ch02Audio
extends RefCounted
## 第二章音频：全部用 AudioStreamWAV 在运行时合成，不依赖外部素材。
## 首次取某个 id 时算一次波形并存进静态缓存，之后复用；
## 播放器按宿主节点做小池，避免清怪/脚步这类密集事件反复 new + queue_free。
##
## 只负责发声，不读也不写任何剧情旗标。

const RATE := 22050
const POOL_SIZE := 6

## 预热与自检都按这份清单走，新增音效记得同步
const IDS := [
	"bell", "bell_cart", "clank", "lid_knock", "plate_clink",
	"pipe_suck", "valve_turn", "cart_roll", "slime_hit", "slime_die",
	"player_hurt", "step", "boss_roar", "amb_lava", "pot_bubble", "cook_fail",
	"ice_crack", "lift_motor", "paper_take", "radio_hum", "dock_collapse",
	# 战斗料理：挥锅破风、油火滋响、钝击命中、远程发射、吃喝
	"dish_swing", "dish_sizzle", "dish_thud", "dish_shot", "dish_sip",
]

static var _cache: Dictionary = {}


# ---------------------------------------------------------------- 对外接口

static func stream_for(id: String) -> AudioStreamWAV:
	if _cache.has(id):
		return _cache[id] as AudioStreamWAV
	var made := _make(id)
	if made != null:
		_cache[id] = made
	return made


## 进场景时把全部波形先算一遍，避免第一次触发时算 12 秒底噪造成卡顿
static func prewarm() -> void:
	for id in IDS:
		stream_for(String(id))


static func play_3d(host: Node, id: String, at: Vector3, db := -8.0, max_dist := 35.0,
		pitch := 1.0, bus := "SFX") -> void:
	var stream := stream_for(id)
	if stream == null or host == null or not is_instance_valid(host):
		return
	var p := _pooled(host, true) as AudioStreamPlayer3D
	if p == null:
		return
	p.stream = stream
	p.bus = resolve_bus(bus)
	p.volume_db = db
	p.max_distance = max_dist
	p.unit_size = 4.0
	# 同一个波形靠变调区分对象：道岔比喷气阀更闷、更重
	p.pitch_scale = pitch
	p.global_position = at
	p.play()


static func play_2d(host: Node, id: String, db := -12.0, bus := "SFX") -> void:
	var stream := stream_for(id)
	if stream == null or host == null or not is_instance_valid(host):
		return
	var p := _pooled(host, false) as AudioStreamPlayer
	if p == null:
		return
	p.stream = stream
	p.bus = resolve_bus(bus)
	p.volume_db = db
	p.play()


## 持续位移（矿车滑出洞口、传送带）：把波形复制一份改成循环播放。
## skip_tail 跳过结尾那段淡出——不跳的话每次循环都会掉进一次静音，
## 听感变成「走一步停一下」。返回值自己管，停的时候 tween 音量再 queue_free。
static func play_3d_loop(host: Node, id: String, at: Vector3, db := -8.0,
		max_dist := 35.0, skip_tail := 0.32) -> AudioStreamPlayer3D:
	var src := stream_for(id)
	if src == null or host == null or not is_instance_valid(host):
		return null
	var copy := src.duplicate() as AudioStreamWAV
	if copy == null:
		return null
	if copy.data.size() > 0:
		copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
		copy.loop_begin = 0
		copy.loop_end = maxi(1, copy.data.size() / 2 - int(RATE * skip_tail))
	var p := AudioStreamPlayer3D.new()
	p.stream = copy
	p.bus = resolve_bus("SFX")
	p.volume_db = db
	p.max_distance = max_dist
	p.unit_size = 4.0
	host.add_child(p)
	p.global_position = at
	p.play()
	return p


## 脚步：同一份波形靠 pitch 抖动出四个变体，省三份内存
static func play_step(host: Node, at: Vector3, db := -16.0) -> void:
	var stream := stream_for("step")
	if stream == null or host == null or not is_instance_valid(host):
		return
	var p := _pooled(host, true) as AudioStreamPlayer3D
	if p == null:
		return
	p.stream = stream
	p.bus = resolve_bus("SFX")
	p.volume_db = db
	p.max_distance = 18.0
	p.unit_size = 3.0
	p.pitch_scale = randf_range(0.92, 1.09)
	p.global_position = at
	p.play()


## 场景常驻底噪：一个 AudioStreamPlayer 从 -26dB 淡入到 -18dB
static func spawn_ambience(host: Node) -> AudioStreamPlayer:
	if host == null or not is_instance_valid(host):
		return null
	var stream := stream_for("amb_lava")
	if stream == null:
		return null
	var p := AudioStreamPlayer.new()
	p.name = "Ch02Ambience"
	p.stream = stream
	p.bus = resolve_bus("Ambience")
	p.volume_db = -26.0
	host.add_child(p)
	p.play()
	var tween := host.create_tween()
	tween.tween_property(p, "volume_db", -18.0, 3.0)
	return p


# ---------------------------------------------------------------- 总线

## 总线布局在 default_bus_layout.tres 里（Master / BGM / SFX / Ambience）。
## 找不到就回落 Master：布局文件被换掉或热重载时，宁可少一层分档，也不能整段静音。
static func resolve_bus(name: String) -> StringName:
	return StringName(name) if AudioServer.get_bus_index(name) >= 0 else &"Master"


# ---------------------------------------------------------------- 播放池

static func _pooled(host: Node, is_3d: bool) -> Node:
	var key := "__ch02_audio_3d" if is_3d else "__ch02_audio_2d"
	var pool: Array = host.get_meta(key, []) as Array
	for p in pool:
		if is_instance_valid(p) and not bool((p as Node).get("playing")):
			return p
	if pool.size() >= POOL_SIZE:
		# 全在响就抢最早那个：短音重叠到 6 个已经很密，再开新节点不划算
		return pool[0] as Node
	var player: Node = AudioStreamPlayer3D.new() if is_3d else AudioStreamPlayer.new()
	host.add_child(player)
	pool.append(player)
	host.set_meta(key, pool)
	return player


# ---------------------------------------------------------------- 配方

static func _make(id: String) -> AudioStreamWAV:
	match id:
		"bell":
			return tone([[880.0, 1.0], [1317.0, 0.35], [2203.0, 0.15]], 1.1, 5.0, 0.35)
		"bell_cart":
			# 远处滚过来的车先出声，铃在后半段压上来
			return _concat([
				roll(1.15, 0.30),
				tone([[880.0, 1.0], [1317.0, 0.35], [2203.0, 0.15]], 1.0, 6.0, 0.30),
			])
		"dock_collapse":
			return _concat([
				sweep(105.0, 39.0, 0.64, 2.1, 0.95, 0.47, 531),
				noise(0.23, 7.0, 0.90, 532, 0.72),
				sweep(83.0, 31.0, 0.74, 3.6, 0.85, 0.57, 533),
				ratchet(0.85, 0.095, 0.55, 534),
				noise(0.60, 3.8, 0.50, 535, 0.52),
			])
		"clank":
			return sweep(140.0, 55.0, 0.48, 11.0, 0.45, 0.35, 901)
		"lid_knock":
			# 锅盖磕两下：一记 0.26s 的金属碰响 + 0.24s 空档 + 同一记
			var knock := tone([[1210.0, 1.0], [1847.0, 0.42]], 0.26, 25.0, 0.30)
			return _concat([knock, silence(0.24), knock])
		"plate_clink":
			return tone([[1634.0, 1.0], [2494.0, 0.40]], 0.18, 30.0, 0.26)
		"pipe_suck":
			return sweep(420.0, 85.0, 0.85, 3.2, 0.42, 0.55, 311)
		"valve_turn":
			return ratchet(0.55, 0.11, 0.34, 505)
		"cart_roll":
			return roll(1.2, 0.36)
		"slime_hit":
			return noise(0.14, 26.0, 0.34, 71, 0.45)
		"slime_die":
			return sweep(210.0, 60.0, 0.34, 9.0, 0.40, 0.50, 73)
		"player_hurt":
			return sweep(320.0, 140.0, 0.28, 14.0, 0.34, 0.30, 91)
		"step":
			return noise(0.09, 38.0, 0.22, 415, 0.30)
		"boss_roar":
			return sweep(96.0, 38.0, 1.6, 2.4, 0.42, 0.45, 137)
		"amb_lava":
			return loop_ambience(12.0)
		"pot_bubble":
			# 开盖时锅里顶着热气冒的三下泡
			return _concat([
				sweep(190.0, 96.0, 0.16, 10.0, 0.28, 0.30, 613),
				silence(0.09),
				sweep(165.0, 88.0, 0.14, 12.0, 0.24, 0.30, 617),
				silence(0.12),
				sweep(205.0, 104.0, 0.18, 9.0, 0.22, 0.28, 619),
			])
		"cook_fail":
			# 糊锅：一声闷下去的低频 + 底噪
			return sweep(240.0, 70.0, 0.52, 6.0, 0.34, 0.55, 733)
		"ice_crack":
			# 冰靶被冰沙弹命中：玻璃质高频脆响，接一段细碎颗粒尾。
			# 高频泛音比 plate_clink 更高更薄，避免和碗碟听成同一个东西。
			return _concat([
				tone([[2640.0, 1.0], [3960.0, 0.45], [5210.0, 0.18]], 0.20, 22.0, 0.30),
				noise(0.26, 16.0, 0.22, 887, 0.62),
			])
		"lift_motor":
			# 货运升降台的齿链运转：等距颗粒压一层低速电机底噪。
			# period 比 valve_turn 密一倍、gain 更低，听感是「机器在转」而不是「人在扳」。
			return _concat([
				ratchet(0.78, 0.055, 0.24, 929),
				sweep(118.0, 92.0, 0.34, 3.0, 0.20, 0.34, 931),
			])
		"paper_take":
			# 抽起残页/单据：两下干纸声，中间留极短空档，没有金属尾音。
			return _concat([
				noise(0.16, 24.0, 0.20, 977, 0.72),
				silence(0.04),
				noise(0.20, 14.0, 0.16, 983, 0.68),
			])
		"radio_hum":
			# 旧料理机械脚边那台收音机：很轻的电流声，像远处有人说话
			return radio_hum(2.4)
		"dish_swing":
			# 挥锅破风：高频噪声压着一条下滑的正弦，像厚布兜了一下空气。
			# 比 clank 长、比 pipe_suck 干，落在「呼呼」而不是「嗡」上。
			return sweep(900.0, 190.0, 0.24, 9.0, 0.32, 0.62, 1341)
		"dish_sizzle":
			# 油脂入锅：短促的颗粒噪声，smooth 压得很小才有「噼」的碎裂感。
			return _concat([
				noise(0.34, 6.5, 0.30, 1347, 0.16),
				silence(0.02),
				noise(0.26, 9.0, 0.18, 1353, 0.20),
			])
		"dish_thud":
			# 钝击：低频一下子砸下去，尾巴带一点闷响。料理命中点使用。
			return _concat([
				sweep(172.0, 54.0, 0.30, 10.0, 0.42, 0.35, 1349),
				noise(0.12, 22.0, 0.24, 1351, 0.40),
			])
		"dish_shot":
			# 远程发射：往上扬的短音，和第一章冰沙弹的冰裂声区分开
			return sweep(260.0, 720.0, 0.13, 18.0, 0.30, 0.30, 1361)
		"dish_sip":
			# 吃一口：两下咽下去的闷响，中间极短空档
			return _concat([
				sweep(420.0, 220.0, 0.16, 14.0, 0.26, 0.25, 1367),
				silence(0.05),
				sweep(300.0, 180.0, 0.22, 11.0, 0.20, 0.30, 1373),
			])
	return null


# ---------------------------------------------------------------- 基元

## 多泛音 + 指数衰减：铃、锅盖、碗碟都按这套叠
static func tone(freqs: Array, dur: float, decay: float, gain: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var out := PackedByteArray()
	out.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for pair in freqs:
			v += float((pair as Array)[1]) * sin(TAU * float((pair as Array)[0]) * t)
		v *= exp(-t * decay) * gain
		out.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(out)


## 频率下滑 + 噪声底：撞击、倒吸、史莱姆塌陷
static func sweep(f0: float, f1: float, dur: float, decay: float,
		gain: float, noise_mix: float, seed_value: int) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var out := PackedByteArray()
	out.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var phase := 0.0
	var grain := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / dur
		# u² 让下落前慢后快，像气被抽走
		phase += TAU * lerpf(f0, f1, u * u) / RATE
		grain = lerpf(grain, rng.randf_range(-1.0, 1.0), 0.35)
		var v := (sin(phase) * (1.0 - noise_mix) + grain * noise_mix)
		v *= exp(-t * decay) * gain
		out.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(out)


## 低通噪声：脚步、布料、短促摩擦。smooth 越小越闷
static func noise(dur: float, decay: float, gain: float, seed_value: int, smooth: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var out := PackedByteArray()
	out.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var grain := 0.0
	for i in n:
		var t := float(i) / RATE
		grain = lerpf(grain, rng.randf_range(-1.0, 1.0), smooth)
		var v := grain * exp(-t * decay) * gain
		out.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(out)


## 周期性颗粒：阀门一格一格转过去的感觉
static func ratchet(dur: float, period: float, gain: float, seed_value: int) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var out := PackedByteArray()
	out.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var grain := 0.0
	for i in n:
		var t := float(i) / RATE
		var ph := fmod(t, period)
		grain = lerpf(grain, rng.randf_range(-1.0, 1.0), 0.40)
		var v := grain * exp(-ph * 46.0) * gain * minf(1.0, t / 0.03)
		out.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(out)


## 车轮压过碎石：低频颗粒 + 6.5Hz 的路面起伏
static func roll(dur: float, gain: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var out := PackedByteArray()
	out.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 640
	var grain := 0.0
	for i in n:
		var t := float(i) / RATE
		grain = lerpf(grain, rng.randf_range(-1.0, 1.0), 0.10)
		var bump := 0.62 + 0.38 * sin(TAU * 6.5 * t)
		var v := (grain * 0.55 + sin(TAU * 78.0 * t) * 0.22) * bump * gain
		v *= minf(1.0, t / 0.15) * minf(1.0, (dur - t) / 0.30)
		out.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(out)


## 熔岩底噪：47/73Hz 在 12 秒里正好整数个周期，循环接缝听不出来；
## 三处爆裂都放在内部，不贴首尾。
static func loop_ambience(dur: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var out := PackedByteArray()
	out.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var grain := 0.0
	var bursts := [2.0, 5.6, 9.2]
	for i in n:
		var t := float(i) / RATE
		grain = lerpf(grain, rng.randf_range(-1.0, 1.0), 0.06)
		var rumble := sin(TAU * 47.0 * t) * 0.30 + sin(TAU * 73.0 * t) * 0.16
		var v := (rumble + grain * 0.42) * 0.34
		for b in bursts:
			var dt := t - float(b)
			if dt >= 0.0 and dt < 0.45:
				v += sin(TAU * (70.0 - 90.0 * dt) * dt) * exp(-dt * 9.0) * 0.42
		out.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(out, true)


## 收音机电流声：低通噪声底 + 100/150Hz 嗡声 + 很轻的起伏。
## 2.4 秒时长内周期取整数个，循环接缝处不跳周。
static func radio_hum(dur: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var out := PackedByteArray()
	out.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1601
	var grain := 0.0
	for i in n:
		var t := float(i) / RATE
		grain = lerpf(grain, rng.randf_range(-1.0, 1.0), 0.12)
		var hum := sin(TAU * 100.0 * t) * 0.10 + sin(TAU * 150.0 * t) * 0.05
		var breath := 0.6 + 0.4 * sin(TAU * (1.0 / dur) * t)
		var voice := sin(TAU * (4.0 / dur) * t) * 0.04
		var v := (grain * 0.32 + hum + voice) * breath * 0.34
		out.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(out, true)


# ---------------------------------------------------------------- 波形拼装

static func silence(dur: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var out := PackedByteArray()
	out.resize(n * 2)
	return _wav(out)


static func _concat(parts: Array) -> AudioStreamWAV:
	var total := 0
	for part in parts:
		total += ((part as AudioStreamWAV).data.size())
	var out := PackedByteArray()
	out.resize(total)
	var at := 0
	for part in parts:
		var data := (part as AudioStreamWAV).data
		for i in data.size():
			out[at + i] = data[i]
		at += data.size()
	return _wav(out)


static func _wav(samples: PackedByteArray, loop := false) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = samples
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size() / 2
	return stream

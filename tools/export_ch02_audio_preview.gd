extends SceneTree
## 把第二章程序化音效导出成 WAV，并生成一页可直接在浏览器里点着听的试听页。
## 输出在 output/ch02_audio_preview/（output/ 不入库）。
## 运行：Godot --headless --path . --script res://tools/export_ch02_audio_preview.gd

const AUDIO := preload("res://scripts/chapter2/ch02_audio.gd")
const OUT_DIR := "res://output/ch02_audio_preview"
const BGM_PATH := "res://assets/Audio/chapter2_central_square.mp3"

const META := {
	"bell": ["卸货铃 · 远场", "生活区", "初见那声从岩壁高处落下来的铃，3 泛音 + 长尾。"],
	"bell_cart": ["滚车 + 闷铃", "生活区", "车轮先压过来 1.15 秒，铃在后半段接上。"],
	"clank": ["撞车闷响", "生活区", "低频下滑 + 噪声，撞上卸货台那一下。"],
	"lid_knock": ["锅盖磕两下", "生活区", "两记金属碰响，中间 0.24 秒空档。"],
	"plate_clink": ["碗碟轻碰", "生活区", "比锅盖更高更短的一声，暂无触发点。"],
	"radio_hum": ["收音机电流声 · 循环", "生活区", "旧料理机械脚边那台收音机，2.4 秒循环。"],
	"step": ["脚步", "生活区", "落地的短促石面噪声，播放时随机变调。"],
	"player_hurt": ["玩家受伤", "生活区", "两段下滑扫频。"],
	"pipe_suck": ["管道倒吸", "场景机关", "帐篷里再烧半格时管子往回吸的声音。"],
	"valve_turn": ["阀门转动", "场景机关", "一格一格的金属棘轮声。"],
	"cart_roll": ["推车滚轮", "场景机关", "低频颗粒 + 6.5Hz 路面起伏。"],
	"lift_motor": ["升降台齿链", "场景机关", "密颗粒 + 低速电机底噪。"],
	"ice_crack": ["冰靶碎裂", "场景机关", "玻璃质高频脆响 + 细碎尾音。"],
	"paper_take": ["抽起残页", "场景机关", "两下干纸声，无金属尾音。"],
	"cook_fail": ["糊锅", "场景机关", "闷下去的低频 + 底噪。"],
	"pot_bubble": ["锅开冒泡", "场景机关", "三下由高到低的沸腾气泡。"],
	"boss_roar": ["千席宴炉过载", "场景机关", "降八度低扫 + 长衰减。"],
	"amb_lava": ["熔岩底噪 · 12s 循环", "环境", "47/73Hz 整数周期底噪，三处内部爆裂点。"],
	"dish_swing": ["挥锅破风", "战斗料理", "高频噪声压一条下滑正弦。"],
	"dish_sizzle": ["油脂入锅", "战斗料理", "两段颗粒噪声，中间极短空档。"],
	"dish_thud": ["钝击命中", "战斗料理", "低频砸下 + 短噪声尾。"],
	"dish_shot": ["料理远程发射", "战斗料理", "往上扬的短音，与冰沙弹冰裂声区分。"],
	"dish_sip": ["吃一口", "战斗料理", "两下咽下去的闷响。"],
	"slime_hit": ["史莱姆受击", "战斗料理", "短促湿响。"],
	"slime_die": ["史莱姆塌陷", "战斗料理", "下滑扫频的塌陷感。"],
}

const GROUPS := ["生活区", "场景机关", "战斗料理", "环境"]


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var stats := {}
	for id in AUDIO.IDS:
		var key := String(id)
		var stream: AudioStreamWAV = AUDIO.stream_for(key)
		if stream == null:
			continue
		var path := "%s/%s.wav" % [OUT_DIR, key]
		var err := stream.save_to_wav(ProjectSettings.globalize_path(path))
		if err != OK:
			push_warning("导出失败 %s：%s" % [key, error_string(err)])
			continue
		var frames := stream.data.size() / 2
		var peak := 0
		var sum_sq := 0.0
		for i in frames:
			var v := stream.data.decode_s16(i * 2)
			peak = maxi(peak, absi(v))
			sum_sq += float(v) * float(v)
		var rms := sqrt(sum_sq / float(maxi(frames, 1)))
		stats[key] = {
			"dur": float(frames) / float(stream.mix_rate),
			"peak_db": linear_to_db(float(peak) / 32767.0),
			"rms_db": linear_to_db(maxf(rms / 32767.0, 0.000001)),
			"loop": stream.loop_mode != AudioStreamWAV.LOOP_DISABLED,
		}
	var bgm_len := 0.0
	if ResourceLoader.exists(BGM_PATH):
		var bgm := load(BGM_PATH) as AudioStream
		if bgm != null:
			bgm_len = bgm.get_length()
	var html := _build_page(stats, bgm_len)
	var out := FileAccess.open("%s/index.html" % OUT_DIR, FileAccess.WRITE)
	if out == null:
		push_error("无法写入试听页")
		quit(1)
		return
	out.store_string(html)
	out.close()
	print("CH02_AUDIO_PREVIEW %s" % ProjectSettings.globalize_path("%s/index.html" % OUT_DIR))
	quit(0)


func _build_page(stats: Dictionary, bgm_len: float) -> String:
	var cards := ""
	for group in GROUPS:
		var items := ""
		for id in AUDIO.IDS:
			var key := String(id)
			if not META.has(key) or not stats.has(key):
				continue
			var meta: Array = META[key]
			if String(meta[1]) != group:
				continue
			var s: Dictionary = stats[key]
			var badge := "循环" if bool(s["loop"]) else "单次"
			items += """
      <article class="card">
        <div class="head"><h3>%s</h3><span class="id">%s</span><span class="badge">%s</span></div>
        <p>%s</p>
        <div class="stat">%.2fs · 峰值 %.1f dBFS · RMS %.1f dBFS</div>
        <audio controls preload="none" src="./%s.wav"></audio>
      </article>""" % [String(meta[0]), key, badge, String(meta[2]),
				float(s["dur"]), float(s["peak_db"]), float(s["rms_db"]), key]
		if items != "":
			cards += "\n    <section>\n      <h2>%s</h2>\n      <div class=\"grid\">%s\n      </div>\n    </section>" % [group, items]
	var bgm_dur := "%.1f 秒" % bgm_len if bgm_len > 0.0 else "见文件"
	var bgm_card := """
      <article class="card wide">
        <div class="head"><h3>第二章配乐 · 嘈杂的中央广场</h3><span class="id">chapter2_central_square.mp3</span></div>
        <p>循环播放，-14 dB，走 BGM 总线；时长 %s。来源按 ID3 标签识别为《火山的女儿》原声集；用户确认本项目非商用、保留使用，若转商用/公开发行需授权或替换（详见 assets/Audio/CREDITS.md）。</p>
        <audio controls preload="none" src="../../assets/Audio/chapter2_central_square.mp3"></audio>
      </article>""" % bgm_dur
	return """<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>第二章音频试听 · 程序化音效</title>
<style>
  :root { color-scheme: dark; --bg:#171310; --panel:#221b16; --line:#3a2e25; --text:#efe4d2; --muted:#b3a38f; --accent:#e08948; }
  * { box-sizing:border-box; }
  body { margin:0; background:radial-gradient(1200px 600px at 20%% -10%%,#3a2419 0%%,var(--bg) 60%%); color:var(--text); font:15px/1.6 "Microsoft YaHei","PingFang SC",system-ui,sans-serif; }
  main { max-width:1080px; margin:0 auto; padding:36px 22px 64px; }
  h1 { margin:0 0 6px; font-size:26px; letter-spacing:.04em; }
  .lead { color:var(--muted); margin:0 0 22px; max-width:820px; }
  .notice { border:1px solid #6b3a26; background:#2a1a13; border-radius:10px; padding:12px 14px; color:#f3c9a8; margin:0 0 26px; }
  h2 { font-size:17px; margin:30px 0 12px; padding-left:10px; border-left:3px solid var(--accent); }
  .grid { display:grid; grid-template-columns:repeat(auto-fill,minmax(290px,1fr)); gap:12px; }
  .card { background:var(--panel); border:1px solid var(--line); border-radius:12px; padding:14px 15px; }
  .card.wide { max-width:720px; }
  .head { display:flex; flex-wrap:wrap; align-items:baseline; gap:8px; margin-bottom:4px; }
  h3 { margin:0; font-size:15px; }
  .id { color:var(--muted); font:12px/1.4 ui-monospace,Consolas,monospace; }
  .badge { margin-left:auto; font-size:11px; border:1px solid var(--line); border-radius:999px; padding:1px 8px; color:var(--muted); }
  p { margin:4px 0 8px; color:#d8cbb8; font-size:13px; }
  .stat { color:var(--muted); font-size:12px; margin-bottom:8px; }
  audio { width:100%%; height:34px; }
  footer { margin-top:34px; color:var(--muted); font-size:12px; }
  code { background:#2b211a; padding:1px 5px; border-radius:4px; }
</style>
</head>
<body>
<main>
  <h1>第二章音频试听</h1>
  <p class="lead">这里是 <code>scripts/chapter2/ch02_audio.gd</code> 在运行时合成的全部 25 条音效（已导出为 WAV），以及当前实际挂着的第二章配乐。headless 自检只能验波形、电平、路由和循环设置，<strong>响不响、像不像、叠起来乱不乱，还需要人耳过一遍</strong>。</p>
  <div class="notice">本页是内部验收材料。配乐来源与使用说明见 <code>assets/Audio/CREDITS.md</code>；已识别的商业作品原声仅按用户确认的非商用范围使用，转商用或公开发行前须取得授权或替换。</div>
  <section>
    <h2>配乐</h2>
    <div class="grid">%s
    </div>
  </section>%s
  <footer>重新生成：<code>Godot --headless --path . --script res://tools/export_ch02_audio_preview.gd</code> · 技术自检：<code>tools/check_ch02_audio.gd</code></footer>
</main>
</body>
</html>
""" % [bgm_card, cards]

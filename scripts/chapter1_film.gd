extends "res://scripts/opening_film.gd"
## 第一章进入转场：只在章节卡「进入第一章」处挂载。
## 落点沿用该章原本的章节场景（RunState.CHAPTERS 里 snow 的 scene），行为不变。

func _ready() -> void:
	var target := String(CinematicFlow.pending_scene)
	CinematicFlow.pending_scene = ""
	next_scene = target if not target.is_empty() else "res://scenes/main.tscn"
	movie_path = "res://assets/cinematics/202611011304.ogv"
	last_frame_path = "res://assets/cinematics/202611011304_last.png"
	skip_message = "跳过这段影片，直接进入第一章？"
	skip_accept = "进入第一章"
	snow_arrival = true
	seamless_handoff = false
	CinematicFlow.battle_arrival = false
	super._ready()
	CinematicFlow.reveal(0.55)

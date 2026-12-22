extends Node
## Standalone final boss preview; never activated by the normal game.
func _ready() -> void:
	await get_tree().process_frame
	var profile := OS.get_user_data_dir().replace("\\", "/").to_lower()
	if not profile.contains("/final_boss_preview_profile/"):
		push_error("Boss preview requires its isolated save profile. Use Preview_FinalBoss_Acts.cmd.")
		get_tree().quit(2)
		return
	var hall = get_parent()
	var act := 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--act="):
			act=clampi(int(arg.trim_prefix("--act=")),1,3)
	# Demo-only progress and supplies, outside the actual save profile.
	RunState.ice_castle_keys_returned=true
	RunState.match_girl_stage=3
	RunState.snow_town_lights_stage=4
	RunState.town_leave_light_gift=true
	RunState.snow_core_use="hearth"
	RunState.chapter_mode=true
	for id in ["fire_ring","ice_shot","dish_caramel_oil","dish_lava_pudding"]:
		RunState.cooking_inventory.dishes[id]=100
	hall.player.hero_motion.wardrobe.pan_received=true
	hall._start_defense()
	if act>1:
		hall.pressure_stage=act-1
		hall.boss.health=225.0 if act==2 else 100.0
		hall.pressure=10.0
		hall._start_later_act(act-1)
	hall.player.input_latch=false
	hall.player.pan_dish=""
	hall.player.staff_mode=false
	hall.show_notice("试玩模式 · 第%d幕  |  存档隔离" % act)
	print("FINAL_BOSS_PREVIEW_READY act=",act," profile=",OS.get_user_data_dir())

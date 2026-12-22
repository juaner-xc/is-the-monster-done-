from pathlib import Path
import re
h=Path("scripts/final_banquet_hall.gd")
s=h.read_text(encoding="utf-8-sig")
def replace(old,new):
    global s
    assert s.count(old)==1, (old,s.count(old))
    s=s.replace(old,new,1)
def prepend(sig,body):
    replace(sig,sig+"\n"+body)
def func(name,body):
    global s
    pattern=rf"(?m)^func {name}\([^\n]*\)[^\n]*:\n[\s\S]*?(?=^func |\Z)"
    s,n=re.subn(pattern,lambda _: body.rstrip()+"\n\n\n",s)
    assert n==1,name
replace('var boss_challenge := false','const LaterActs = preload("res://scripts/final_banquet_acts23.gd")\nvar later_acts: Node3D\nvar boss_challenge := false')
prepend('func _start_defense() -> void:','\t_stop_later_acts()')
prepend('func _set_phase(next: Phase) -> void:','\tif next != Phase.DEFENSE:\n\t\t_stop_later_acts()')
replace('\t\t\t\tif boss_challenge:\n\t\t\t\t\tavailable = ["challenge_plate"]','\t\t\t\tif boss_challenge and not is_instance_valid(later_acts):\n\t\t\t\t\tavailable = ["challenge_plate"]')
prepend('func _on_boss_hit(amount: float) -> void:','''	if phase == Phase.DEFENSE and pressure_stage >= 1 and is_instance_valid(later_acts):
		if not panel.visible:
			later_acts.on_boss_hit(amount)
		return''')
replace('\t\t\tboss.tick_valve_defense(delta)','\t\t\tboss.tick_valve_defense(delta)\n\t\tif is_instance_valid(later_acts) and pressure_stage >= 1:\n\t\t\tlater_acts.tick(delta)')
prepend('func _tick_defense(delta: float) -> void:','''	if pressure_stage >= 1 and is_instance_valid(later_acts):
		if not later_acts.completed and later_acts.ultimate_time < 0.0:
			pressure = minf(100.0, pressure + delta * (0.32 if pressure_stage == 1 else 0.40))
			if pressure >= 100.0:
				_defense_failed()
				return
		_update_status()
		return''')
prepend('func _defense_prompt() -> String:','\tif is_instance_valid(later_acts) and pressure_stage >= 1:\n\t\treturn later_acts.cue')
prepend('func _request_guide() -> void:','\tif phase == Phase.DEFENSE and is_instance_valid(later_acts) and not later_acts.completed:\n\t\tshow_notice(later_acts.cue)\n\t\treturn')
replace('\telif key == KEY_F and not map_open and not design_view:\n','\telif key == KEY_F and not map_open and not design_view:\n\t\tif phase == Phase.DEFENSE and is_instance_valid(later_acts) and later_acts.try_bridge():\n\t\t\tget_viewport().set_input_as_handled()\n\t\t\treturn\n')
func('_battle_temptation',r'''func _battle_temptation() -> void:
	_stop_later_acts()
	_update_status()
	if pressure_stage == 1:
		show_panel("被遗弃的盛宴", "十四道料理餐盖升起，供热管线正在断裂。是否接受黄金食谱？")
	else:
		show_panel("百年长夜", "末席撕开两个世界之间的裂隙。是否接受黄金食谱？")
	button("去拿食谱", _choose_shutdown)
	button("继续守住主核心", _continue_later_offer, true)


func _continue_later_offer() -> void:
	midfight_refusals += 1
	if pressure_stage == 1:
		_start_later_act(1)
	else:
		show_panel("黄金食谱", "奶蛙翻开食谱。\n\n纸页上什么都没有。\n\n末席：「你还在等那本食谱救你吗？」")
		button("依靠自己积累的魔力", _start_later_act.bind(2), true)


func _start_later_act(stage: int) -> void:
	_stop_later_acts()
	boss_challenge = stage == 1
	boss.set_defense_challenge(boss_challenge)
	if stage == 2:
		_clear_copied_buffs()
	battle_served = 0
	vent_ready = false
	final_gambit = false
	later_acts = LaterActs.new()
	add_child(later_acts)
	later_acts.setup(self, stage)
	_set_phase(Phase.DEFENSE)
	close_panel()


func _stop_later_acts() -> void:
	if is_instance_valid(later_acts):
		later_acts.stop()
		later_acts.queue_free()
		later_acts = null''')
func('_begin_meal','''func _begin_meal(method: String) -> void:
	if selected_ingredients.size() != 2:
		return
	meal_method = method
	meal_heat_bar = null
	stove_glow.light_energy = 0.55
	show_panel("最后一道料理", "奶蛙把两样食材放进锅里，慢慢" + method + "好。")
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "无名"
	name_edit.hide()
	actions.add_child(name_edit)
	button("端上桌", _finish_meal.bind(true, name_edit), true)
	button("重选食材", _show_ingredients)''')
prepend('func _finish_meal(serve: bool, name_edit: LineEdit) -> void:','\tstove_glow.light_energy = 0.13')
a=Path("scripts/final_hall_arena.gd")
arena=a.read_text(encoding="utf-8-sig")
old='\t_collision(shell, Vector3(0, -0.4, CENTER), Vector3(42.8, 0.8, 37.03))'
assert arena.count(old)==1
arena=arena.replace(old,old+'.name = "FinalActFloor"')
p=Path("scripts/final_hall_player.gd")
player=p.read_text(encoding="utf-8-sig")
assert 'func spend_dish(' not in player
player=player.rstrip()+'''

func spend_dish(id: String) -> bool:
	if super.spend_dish(id):
		return true
	if not has_meta("final_acts"):
		return false
	var controller = get_meta("final_acts")
	return is_instance_valid(controller) and controller.allow_reserve(id)


func _try_steam_pan_heat_shot(mounted := false) -> bool:
	if super._try_steam_pan_heat_shot(mounted):
		return true
	if not has_meta("final_acts"):
		return false
	var controller = get_meta("final_acts")
	return is_instance_valid(controller) and controller.try_heat_shot(self, camera)
'''
for path,data in [(h,s),(a,arena),(p,player)]:
    path.write_text(data,encoding="utf-8",newline="\n")
print("Act 2/3 patched successfully")

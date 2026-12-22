extends SceneTree
const Objective = preload("res://scripts/ch03_objective.gd")
var hall
var checks := 0
var fails := 0
func _initialize():
	run.call_deferred()
func check(ok: bool, label: String):
	checks += 1
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ",label)
func task(id: String, needle := ""):
	hall.objective_hud.refresh()
	var data := Objective.stage(hall)
	check(data.get("id","") == id, id)
	check(hall.objective_hud._snapshot == data, id+" card synchronized")
	if not needle.is_empty():
		check(str(data.get("lines",[])).contains(needle), id+" progress "+needle)
func run():
	hall=load("res://scenes/final_banquet_hall.tscn").instantiate()
	root.add_child(hall)
	current_scene=hall
	await process_frame
	await process_frame
	check(not hall.objective_hud.visible,"hidden during intro cinematic")
	hall._finish_cinematic()
	task("arrival")
	check(hall.objective_hud.visible,"visible after cinematic")
	hall._introduction()
	hall.objective_hud.refresh()
	check(not hall.objective_hud.visible,"hidden during dialogue")
	hall.close_panel()
	hall._set_phase(hall.Phase.OFFER)
	task("offer")
	hall._choose_shutdown()
	task("energy","0/3")
	hall._offer_shutdown()
	task("energy","1/3")
	hall._start_defense()
	task("act1")
	hall._on_boss_hit(300)
	task("act1_valve")
	hall._use_defense_valve("anchor_west")
	hall._finish_cinematic()
	hall.close_panel()
	task("act2_bridge")
	hall.later_acts.crossed=true
	task("act2_nodes","0/3")
	hall.later_acts.nodes[0].spent = true
	task("act2_nodes","1/3")
	hall.battle_served=2
	task("act2_valve")
	hall._use_defense_valve("anchor_east")
	hall._finish_cinematic()
	hall.close_panel()
	task("act3_motes","0/5")
	hall.later_acts.charge=3
	task("act3_motes","3/5")
	hall.later_acts.charge=5
	task("act3_duel","5/5")
	hall.boss.health=30.0
	task("act3_ultimate","60–85")
	hall._finish_defense_story()
	task("repair","0/3")
	hall._rebuild_core()
	task("repair","1/3")
	hall._rebuild_core()
	hall._rebuild_core()
	task("manuscript")
	hall._set_phase(hall.Phase.COOKING)
	task("cook")
	hall._set_phase(hall.Phase.FINALE)
	task("serve")
	hall._set_phase(hall.Phase.ENDED)
	check(not hall.objective_hud.visible,"hidden at ending")
	print("TOTAL ",checks,"; failed ",fails)
	quit(fails)

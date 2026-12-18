extends "res://tests/safety_management_tests.gd"
## #447: the Ergonomics tab of Safety management, driven by its visible controls in main.tscn.
const Ergo=preload("res://game/sim/safety_ergonomics.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	L.select_locale("es")
	for line in ["Task demands recorded: score 7 of 12.", "Ola made. Demand score now 7 of 12."]:
		check(L.dynamic(line)!=line,"an action result shows in Spanish: "+line)
	L.select_locale("en")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.model=business()
	game.ghost=game.model.copy_model()
	game.refresh()
	var m=game.model
	open_tab("Ergonomics")
	check(page().contains("SAFETY MANAGEMENT · Ergonomics"),"the tab opens from the desk")
	check(page().contains("Draft, not reviewed by a qualified person"),"unsourced safety content is labelled draft")
	check(page().contains("every result on this tab is a projection"),"the page says its results are projections")
	choose("Reach:","Reach: 75 cm from the body (change)")
	choose("Force:","Force: 25 kg to lift or push (change)")
	choose("Repetition:","Repetition: 60 times an hour (change)")
	choose("Carry:","Carry: 3 m each trip (change)")
	press("Record this task")
	check(page().contains("demand score 6 of 12"),"the recorded demands are scored")
	check(page().contains("Reach: 75 cm from the body · band 3 of 3"),"each demand shows its band")
	check(page().contains("After 20 shifts, as it is:") and page().contains("240.0"),"exposure builds up over twenty shifts at 2 h")

	# A change that misses the problem changes nothing and says what to look at.
	choose("Try:","Try: Move the parts rack beside the machine (change)")
	press("Make this change:")
	check(page().contains("That changed nothing") and page().contains("Reach: 75 cm from the body"),"a change that misses names the worst demand")
	choose("Try:","Try: Vacuum lift assist (change)")
	check(page().contains("with the change:") and page().contains("120.0"),"the trial shows the projected exposure before it is made")
	var cash: int=int(m.s.cash)
	press("Make this change:")
	check(Ergo.task(m,0).changes==["move_rack","lift_assist"] and page().contains("240.0 points before this change, 120.0 after"),"the change is recorded and its projected effect shown")
	check(int(m.s.cash)==cash,"nothing is bought")
	press("Describe this task again")
	check(Ergo.task(m,0).is_empty(),"the task can be described again")

	# Task records name machines by position, so they follow layout changes.
	var task: Dictionary={"reach_cm":75,"force_kg":3,"reps_hour":60,"carry_m":3}
	Ergo.describe(m,1,task)
	var dismantled: String=m.dismantle_station(0)
	check(dismantled.begins_with("Dismantled"),"setup: dismantled: "+dismantled)
	check(not Ergo.task(m,0).is_empty() and Model.valid_systems(m.s),"a kept machine's task follows it when an earlier one is dismantled")
	check(m.undo_layout()=="Layout change undone." and not Ergo.task(m,1).is_empty(),"and after undo")
	check(m.redo_layout()=="Layout change redone." and not Ergo.task(m,0).is_empty(),"and after redo")
	var removed: String=m.dismantle_station(0)
	check(removed.begins_with("Dismantled") and Ergo.task(m,0).is_empty() and Model.valid_systems(m.s),"a dismantled machine takes its task with it: "+removed)
	check(Ergo.KEY in preload("res://game/sim/site_market.gd").FLOOR_KEYS,"each site keeps its own task records")

	game.model=business()
	game.ghost=game.model.copy_model()
	game.refresh()
	L.select_locale("es")
	open_tab(L.t("Ergonomics"))
	check(page().contains("cada resultado de esta pestaña es una proyección"),"the tab is in Spanish")
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: safety management page: ergonomics (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

extends "res://tests/safety_management_tests.gd"
## #450: the Work design tab of Safety management, driven by its visible controls in main.tscn.
const Psy=preload("res://game/sim/safety_psychosocial.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	L.select_locale("es")
	for line in ["Ola is in place."]:
		check(L.dynamic(line)!=line,"an action result shows in Spanish: "+line)
	L.select_locale("en")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var m=business()
	m.s.jobs=[]
	for worker in m.s.workers: worker.wellbeing={"fatigue":0}
	game.model=m
	game.ghost=m.copy_model()
	game.refresh()
	check(Psy.demands(m)==0,"setup: a rested crew with nothing waiting")
	open_tab("Work design")
	check(page().contains("SAFETY MANAGEMENT · Work design"),"the tab opens from the desk")
	check(page().contains("Draft, not reviewed by a qualified person"),"unsourced safety content is labelled draft")
	check(page().contains("This is not a diagnosis and does not rate any person"),"it says it is not a diagnosis")
	check(not m.s.workers.any(func(worker): return page().contains(str(worker.name))),"no person is named")
	check(page().contains("the pressure index is a projection"),"the page says what is projected")
	check(page().contains("factor total 8") and page().contains("Demands: 0 of 4"),"the five factors are shown")
	check(page().contains("After 10 shifts, as it is:  ████████████████████ 100"),"pressure builds over several shifts")

	choose("Try:","Try: Cap the work released to each person (change)")
	press("Put in place:")
	check(Psy.controls(m)==["workload_cap"] and page().contains("That changed nothing") and page().contains("The highest factor is: Lack of control"),"a control for a factor that is not the problem teaches where to look")
	for worker in m.s.workers: worker.wellbeing={"fatigue":700}
	open_tab("Work design")
	check(page().contains("factor total 8"),"with a tired crew the capped demands are still read from the floor")
	choose("Try:","Try: Let the crew set the job sequence (change)")
	check(page().contains("with the control:"),"the trial shows the projection first")
	check(page().contains("one you have not put in place yet: Let the crew set the job sequence"),"the page names the control the second bar belongs to")
	press("Put in place:")
	check("crew_sequence" in Psy.controls(m) and page().contains("Projected pressure after 10 shifts: 100 before this control, 0 after."),"the control is recorded and its projected effect shown")
	check(Model.valid_systems(m.s),"the state the tab made is a valid save")
	check(Psy.KEY in preload("res://game/sim/site_market.gd").FLOOR_KEYS,"each site keeps its own controls")

	L.select_locale("es")
	open_tab(L.t("Work design"))
	check(page().contains("el índice de presión es una proyección"),"the tab is in Spanish")
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: safety management page: work design (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

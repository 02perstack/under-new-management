extends "res://tests/safety_management_tests.gd"
## #449: the Resource recovery tab of Safety management, driven by its visible controls in main.tscn.
const Recovery=preload("res://game/sim/safety_recovery.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	L.select_locale("es")
	for line in ["Recovery strategy chosen: Ola."]:
		check(L.dynamic(line)!=line,"an action result shows in Spanish: "+line)
	L.select_locale("en")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var m=business()
	game.model=m
	game.ghost=m.copy_model()
	game.refresh()
	open_tab("Resource recovery")
	check(page().contains("SAFETY MANAGEMENT · Resource recovery"),"the tab opens from the desk")
	check(page().contains("Draft, not reviewed by a qualified person"),"unsourced safety content is labelled draft")
	check(page().contains("the results are a projection"),"the page says what is projected")
	check(page().contains("NO SCRAP RECORDED YET") and page().contains("example on 100 kg"),"with no scrap the figures are labelled an example")
	press("Choose: ")
	check(Recovery.chosen(m).is_empty() and page().contains("nothing to recover") and page().contains("come back when some material has been scrapped"),"choosing before there is scrap is refused with the reason")

	preload("res://game/sim/environment_rollup.gd").record_scrap(m,300000)
	open_tab("Resource recovery")
	check(page().contains("1000 kg written off as scrap"),"the amount is the recorded scrap")
	for title in ["Send everything to landfill","Mixed recycling collection","Sort at source, then recycle","Reuse offcuts in house, recycle the rest"]:
		check(page().contains(title),"trade-offs include: "+title)
	check(page().contains("labour 600 min · to landfill 0 kg · carbon avoided 1500 kg CO2e"),"cost and environmental results are shown together")
	var cash: int=int(m.s.cash)
	choose("Option:","Option: Send everything to landfill (change)")
	press("Choose: Send everything to landfill")
	check(Recovery.chosen(m)=="landfill" and page().contains("You gave up") and page().contains("1000 kg still goes to landfill"),"a poor choice shows what it gave up")
	choose("Option:","Option: Reuse offcuts in house, recycle the rest (change)")
	press("Choose: Reuse offcuts")
	check(Recovery.chosen(m)=="reuse" and page().contains("It asks for 600 minutes of somebody's time"),"the best-looking choice shows its labour cost")
	check(int(m.s.cash)==cash,"no money moves")
	check(Model.valid_systems(m.s),"the state the tab made is a valid save")

	L.select_locale("es")
	open_tab(L.t("Resource recovery"))
	check(page().contains("los resultados son una proyección"),"the tab is in Spanish")
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: safety management page: resource recovery (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

extends "res://tests/test_case.gd"
## ACC-1974: the plant hazard lesson screen (#497-#504). Reachable from the case files, lists every case in
## Training/plant-hazards, plays a response to its debrief, follow-up and labelled sources, and shows Spanish.
const Ui=preload("res://game/ui/plant_hazard_ui.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const L=preload("res://game/ui/localization.gd")

func link(game, text: String) -> Button:
	for button in game.report_links.get_children():
		if button.text==text: return button
	return null

func run() -> void:
	L.install()
	L.select_locale("en")
	var cases: Array=Ui.cases()
	check(cases.size()>=8,"the screen reads every listed case (%d)" % cases.size())
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	CasesUi.show_list(game)
	var door: Button=link(game,L.t("Plant hazard lessons (draft, not reviewed)"))
	check(door!=null,"the case files link to the hazard lessons")
	if door: door.pressed.emit()
	check(game.report_text.text.contains("draft, not reviewed") and game.report_text.text.contains("not a task procedure"),"the list carries the draft label")
	for entry in cases:
		check(link(game,str(entry.title))!=null,"the list offers "+str(entry.id))
	for entry in cases:
		Ui.show_case(game,str(entry.id))
		check(game.report_text.text.contains(str(entry.evidence_trail[0])) and game.report_text.text.contains("Research-based, not reviewed by a qualified person"),str(entry.id)+" shows its evidence and review status")
		var basis: String=Ui.basis_line(entry)
		check(basis.contains("New South Wales") and basis.contains("federal OSHA") and basis.contains("Research-based, not reviewed by a qualified person") and game.report_text.text.contains(basis),str(entry.id)+" names the jurisdictions it rests on, unreviewed")
		check(entry.responses.all(func(r): return link(game,str(r.label))!=null),str(entry.id)+" offers every response")
		var bad: Dictionary=entry.responses.filter(func(r): return not r.defensible)[0]
		link(game,str(bad.label)).pressed.emit()
		var shown: String=game.report_text.text
		check(shown.contains("Not a defensible response") and shown.contains(str(bad.debrief)) and shown.contains(str(bad.cost)),str(entry.id)+" debriefs the response with its cost")
		check(shown.contains(str(entry.follow_up.principle)) and shown.contains("federal OSHA") and shown.contains("New South Wales") and shown.contains("not legal advice"),str(entry.id)+" shows the follow-up and labelled sources")
		check(entry.sources.all(func(s): return shown.contains(str(s.url)) and shown.contains(str(s.type))),str(entry.id)+" shows each source's link and type")
		check(link(game,L.t("Try another response"))!=null,str(entry.id)+" lets the learner weigh another response")
	L.select_locale("es")
	Ui.show_case(game,str(cases[0].id))
	check(game.report_text.text.contains(str(cases[0].es.situation)) and link(game,str(cases[0].responses[0].es.label))!=null,"the lesson shows Spanish when Spanish is chosen")
	check(game.report_text.text.contains("Se basa en") and game.report_text.text.contains("Basado en investigación, no revisado por una persona cualificada"),"the basis line shows Spanish when Spanish is chosen")
	for entry in cases:
		check(Ui.basis_line(entry).contains("Basado en investigación, no revisado por una persona cualificada"),str(entry.id)+" shows the tier 2 policy label in Spanish")
	L.select_locale("en")
	for entry in cases:
		check(Ui.basis_line(entry).contains("Research-based, not reviewed by a qualified person"),str(entry.id)+" shows the tier 2 policy label in English")
	var Module=load("res://game/sim/method_module.gd")
	var labelled: int=0
	for id in Module.list():
		var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
		if loaded.has("error") or Module.is_reviewed(loaded.module): continue
		labelled+=1
		check(Module.review_label(loaded.module,"en")=="Research-based, not reviewed by a qualified person" and Module.review_label(loaded.module,"es")=="Basado en investigación, no revisado por una persona cualificada",id+" shows the tier 2 policy label in both languages")
	check(labelled>=40,"the label was checked on the shipped modules (%d)" % labelled)
	if failures.is_empty():
		print("PASS: plant hazard lesson %d checks: ACC-1974" % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		print("FAIL: %d plant hazard lesson checks failed." % failures.size())
		quit(1)

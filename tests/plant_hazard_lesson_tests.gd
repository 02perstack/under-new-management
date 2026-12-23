extends "res://tests/test_case.gd"
## ACC-1974, ACC-2601: the plant hazard lesson screen (#497-#504). No lesson is reachable until it records three checked
## university or professional-institute sources (#1224). The screen itself is played with in-memory sourced copies.
const Ui=preload("res://game/ui/plant_hazard_ui.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const L=preload("res://game/ui/localization.gd")
const LegalBasis=preload("res://game/sim/safety_basis.gd")

## Modules with three university or institute sources recorded. Pinned by name, so losing a source shows up here.
const SOURCED=["cm5-service-level","crm1-crew-resource-management","fi4-break-even","fi5-capital-budgeting","hop27-human-performance","hp11-safety-quality-cost-tradeoff","hp12-target-gaming","hp27-problem-analysis","hp27-safety-ii-resilience","hp3-precursor-severity","hp4-critical-control-verification","hp5-demand-driven-buffers","hp8-bad-news-up","hp9-operator-early-fault-finding","le13-takt-line-balancing","le16-oee","le2-eight-wastes","le4-standard-work","lr35-union-organizing-decision","ma1-asset-criticality","ma10-run-to-failure","ma11-reliability-block-diagrams","ma12-mtbf-mttr","ma2-rcm","ma3-fmeca","ma4-risk-based-inspection","ma5-tpm-six-losses","ma6-autonomous-maintenance","ma7-condition-based","ma8-monitoring-technique","ma9-pm-optimisation","qu1-control-charts","qu2-process-capability","qu3-gauge-study","sa1-hierarchy-of-controls","sa2-risk-matrix","sa24-machine-guarding","sa25-electrical-safety","sa26-work-at-height","sa27-confined-space","sa28-lifting-operations","sa3-job-safety-analysis","sa4-human-performance-learning","sa7-energy-isolation","sa8-permit-to-work","su1-reorder-eoq","su2-abc-xyz","su3-demand-forecasting","su4-forecast-accuracy","us10-tariff-cost","us11-workers-comp-two-states","us9-overtime-pay","wa11-mobile-plant-and-people"]

## The hazard cases still short of three such sources, so still hidden: the first eight, now full method modules (#497-#504).
const UNSOURCED_CASES=["machine-guarding", "stored-energy", "electrical-hazard", "mobile-plant-and-people", "work-at-height", "confined-space", "hot-work", "heavy-lift"]

## The draft label a lesson's own sources earn, worked out from the pinned list and not from the code under test.
func label(entry: Dictionary, lang: String="en") -> String:
	if str(entry.id) in UNSOURCED_CASES: return "Draft, not reviewed by a qualified person; sources not yet recorded" if lang=="en" else "Borrador, no revisado por una persona cualificada; fuentes aún sin registrar"
	return "Research-based, not reviewed by a qualified person" if lang=="en" else "Basado en investigación, no revisado por una persona cualificada"

func link(game, text: String) -> Button:
	for button in game.report_links.get_children():
		if button.text==text: return button
	return null

## #439: a lesson's legal basis never changes silently.
func basis_versions(game, cases: Array) -> void:
	for entry in cases:
		check(LegalBasis.unchanged(entry),"%s: its sources changed. Check the lesson still holds, then raise basis.version and set basis.digest to %s" % [entry.id,LegalBasis.digest(entry)])
		check(entry.responses.all(func(r): return r.get("es",{}).has_all(["benefit","cost","label","debrief"])),str(entry.id)+" gives each response in Spanish")
	var entry: Dictionary=cases[0].duplicate(true)
	entry.id="basis-fixture"
	Ui.show_case(game,entry.id,0,[entry])
	check(Ui.answered(game,entry)==1,"answering records the version of the sources")
	Ui.show_case(game,entry.id,-1,[entry])
	check(not game.report_text.text.contains("read it again"),"nothing is said while the sources are the same")
	entry.sources[0].version="2027 edition"
	Ui.show_case(game,entry.id,-1,[entry])
	check(game.report_text.text.contains("This lesson needs a review."),"an edited source asks for a review")
	entry.basis={"version":2,"digest":LegalBasis.digest(entry)}
	Ui.show_case(game,entry.id,-1,[entry])
	check(game.report_text.text.contains("You answered this on version 1 of its sources. They are now version 2, so read it again."),"a player who answered the old version is told")
	check(game.report_text.text.contains("Sources, version 2") and not LegalBasis.unchanged({}),"the lesson names its version, and a lesson without one is never current")

func run() -> void:
	L.install()
	L.select_locale("en")
	var cases: Array=Ui.cases()
	check(cases.size()>=8,"the screen reads every listed case (%d)" % cases.size())
	for entry in cases:
		check(Ui.sourced(entry)==(str(entry.id) not in UNSOURCED_CASES),"%s is %s" % [entry.id,"still short of a source" if str(entry.id) in UNSOURCED_CASES else "sourced"])
		if str(entry.id) in UNSOURCED_CASES: continue
		check(entry.sources.all(func(s): return str(s.url).begins_with("https://") and str(s.checked).length()==10),str(entry.id)+" cites only real, dated links")
		check(["New South Wales","federal OSHA"].all(func(place): return entry.sources.any(func(s): return str(s.jurisdiction).contains(place))),str(entry.id)+" cites New South Wales and federal OSHA")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	CasesUi.show_list(game)
	check((link(game,L.t("Plant hazard lessons (draft, not reviewed)"))!=null)==(not Ui.player_cases().is_empty()),"the case files link to the hazard lessons only when a lesson is sourced")
	for entry in cases:
		Ui.show_list(game)
		check((link(game,str(entry.title))!=null)==Ui.sourced(entry),"a player is offered %s only when it is sourced" % entry.id)
		Ui.show_case(game,str(entry.id))
		check(game.report_text.text.contains(str(entry.evidence_trail[0]))==Ui.sourced(entry),"a player can open %s only when it is sourced" % entry.id)
	var source:=func(n: int, kind: String="university"): return {"jurisdiction":"Test","type":kind,"title":"Fixture","version":"1","url":"https://example.test/%d" % n,"checked":"2026-12-17"}
	var three: Array=[source.call(1),source.call(2,"professional institute"),source.call(3)]
	check(Ui.sourced({"sources":three}),"three checked university or institute sources are enough")
	check(not Ui.sourced({"sources":three.slice(0,2)}),"two sources are not enough")
	check(not Ui.sourced({"sources":[three[0],three[0],three[0]]}),"one source recorded three times is not enough")
	check(not Ui.sourced({"sources":three.slice(0,2)+[source.call(3,"regulator guidance")]}),"regulator guidance does not count towards the three")
	for bad in [["checked",""],["checked","to be confirmed"],["url","to be confirmed"],["jurisdiction","to be confirmed"],["jurisdiction"," To be confirmed"],["jurisdiction",null],["url","https://"],["url","https://example.test/1/"],["url","https://example.test/1#part"]]:
		var broken: Dictionary=source.call(3)
		broken[bad[0]]=bad[1]
		check(not Ui.sourced({"sources":three.slice(0,2)+[broken]}),"a source with %s '%s' does not count" % bad)
	check(not Ui.sourced({}) and not Ui.sourced({"sources":"to be confirmed"}),"missing or malformed sources hide the lesson")
	Ui.show_list(game,cases)
	check(game.report_text.text.contains("draft, not reviewed") and game.report_text.text.contains("not a task procedure"),"the list carries the draft label")
	for entry in cases:
		check(link(game,str(entry.title))!=null,"the list offers "+str(entry.id))
	for entry in cases:
		Ui.show_case(game,str(entry.id),-1,cases)
		check(game.report_text.text.contains(str(entry.evidence_trail[0])) and game.report_text.text.contains(label(entry)),str(entry.id)+" shows its evidence and review status")
		var basis: String=Ui.basis_line(entry)
		check(basis.contains("New South Wales") and basis.contains("federal OSHA") and basis.contains(label(entry)) and game.report_text.text.contains(basis),str(entry.id)+" names the jurisdictions it rests on, unreviewed")
		check(entry.responses.all(func(r): return link(game,str(r.label))!=null),str(entry.id)+" offers every response")
		var bad: Dictionary=entry.responses.filter(func(r): return not r.defensible)[0]
		link(game,str(bad.label)).pressed.emit()
		var shown: String=game.report_text.text
		check(shown.contains("Not a defensible response") and shown.contains(str(bad.debrief)) and shown.contains(str(bad.cost)),str(entry.id)+" debriefs the response with its cost")
		check(shown.contains(str(entry.follow_up.principle)) and shown.contains("federal OSHA") and shown.contains("New South Wales") and shown.contains("not legal advice"),str(entry.id)+" shows the follow-up and labelled sources")
		check(entry.sources.all(func(s): return shown.contains(str(s.url)) and shown.contains(str(s.type))),str(entry.id)+" shows each source's link and type")
		check(link(game,L.t("Try another response"))!=null,str(entry.id)+" lets the learner weigh another response")
	basis_versions(game,cases)
	L.select_locale("es")
	Ui.show_case(game,str(cases[0].id),0,cases)
	check(game.report_text.text.contains(str(cases[0].responses[0].es.benefit)) and game.report_text.text.contains("Nueva Gales del Sur"),"the benefit, cost and places read in Spanish")
	Ui.show_case(game,str(cases[0].id),-1,cases)
	check(game.report_text.text.contains(str(cases[0].es.situation)) and link(game,str(cases[0].responses[0].es.label))!=null,"the lesson shows Spanish when Spanish is chosen")
	check(game.report_text.text.contains("Se basa en") and game.report_text.text.contains(label(cases[0],"es")),"the basis line shows Spanish when Spanish is chosen")
	for entry in cases:
		check(Ui.basis_line(entry).contains(label(entry,"es")),str(entry.id)+" shows its draft label in Spanish")
	L.select_locale("en")
	for entry in cases:
		check(Ui.basis_line(entry).contains(label(entry)),str(entry.id)+" shows its draft label in English")
	var recorded: Dictionary={"sources":[]}
	for n in 3: recorded.sources.append({"type":"university","url":"https://example.edu/%d" % n,"jurisdiction":"England","checked":"2026-12-17"})
	check(Ui.basis_line(recorded).contains("Research-based, not reviewed by a qualified person"),"#1245 ACC-2605 a lesson with three recorded sources shows the tier 2 policy label")
	var Module=load("res://game/sim/method_module.gd")
	var labelled: int=0
	for id in Module.list():
		var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
		if loaded.has("error") or Module.is_reviewed(loaded.module): continue
		labelled+=1
		var sourced: bool=id in SOURCED
		var en: String="Research-based, not reviewed by a qualified person" if sourced else "Draft, not reviewed by a qualified person; sources not yet recorded"
		var es: String="Basado en investigación, no revisado por una persona cualificada" if sourced else "Borrador, no revisado por una persona cualificada; fuentes aún sin registrar"
		check(Module.review_label(loaded.module,"en")==en and Module.review_label(loaded.module,"es")==es,id+" shows the draft label its sources earn, in both languages")
	check(labelled>=40,"the label was checked on the shipped modules (%d)" % labelled)
	if failures.is_empty():
		print("PASS: plant hazard lesson %d checks: ACC-1974" % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		print("FAIL: %d plant hazard lesson checks failed." % failures.size())
		quit(1)

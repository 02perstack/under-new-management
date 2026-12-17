extends "res://tests/test_case.gd"
## #441 Stage 70: each chapter briefing carries its draft bridge line, the finale names the outage it shortened,
## and a delivered chapter whose responsibility was not exercised says so in the debrief without a competence claim.

const Model=preload("res://game/sim/simulation.gd")
const Chapters=preload("res://game/sim/campaign_chapters.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	for sector in Chapters.SECTORS.size():
		var model=Model.new()
		model.start_business(1,1,true)
		model.s.business.sector=sector
		Chapters.open_shift(model,0)
		var kind: String=Chapters.SECTORS[sector]
		check(Chapters.brief(model).bridge==Chapters.BRIDGES[kind],"%s briefing carries its bridge line" % kind)
	var finale=Model.new()
	finale.start_business(1)
	finale.s.business.sector=2
	finale.s.business.product_plan.sector=2
	finale.configure_contract(0)
	Chapters.start(finale,0)
	finale.s.business.chapters.best.industrial=1
	finale.s.business.chapters.best.electrical=2
	finale.s.business.chapters.finale_ready=true
	Chapters.open_shift(finale,0)
	var brief: Dictionary=Chapters.brief(finale)
	check(brief.bridge==Chapters.BRIDGES.finale and brief.description.contains("shortened the scheduled outage from 40 to 30 minutes"),"the finale bridge and factual outage callback: "+brief.description)

	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.model.start_business(1,1,true)
	var shown: Dictionary=Chapters.brief(game.model)
	for order_id in [shown.primary_id,shown.mastery_id]:
		game.model.s.jobs[order_id].status="Delivered"
		game.model.s.jobs[order_id].finished=game.model.s.jobs[order_id].due
	game.model.s.completed=game.model.delivery_target()
	game.model.s.minute=game.model.shift_limit()
	var result: Dictionary=Chapters.result(game.model)
	check(result.complete and not result.responsibility_met,"fixture: delivered without the planning responsibility")
	game.ghost=game.model.copy_model()
	game.show_report()
	check(game.report_text.text.contains(Chapters.UNEVIDENCED) and game.report_text.text.contains("No investment committed"),"the debrief names the unevidenced responsibility: "+game.report_text.text)
	check(not game.report_text.text.to_lower().contains("competent"),"no competence claim")
	check(not Capital.plan_project(game.model,"buy",game.model.s.workers[0].name).has("error"),"commit a plan")
	game.show_report()
	check(not game.report_text.text.contains(Chapters.UNEVIDENCED),"once the plan is evidenced the line goes")

	TranslationServer.set_locale("es")
	for line in Chapters.BRIDGES.values()+[Chapters.UNEVIDENCED]:
		check(L.t(line)!=line,"Spanish for: "+line)
	TranslationServer.set_locale("en")

	if failures.is_empty():
		print("PASS: campaign story bridges, outage callback and honest unevidenced-responsibility debrief (%d checks)." % checks)
	quit(0 if failures.is_empty() else 1)

extends "res://tests/test_case.gd"
## #1582: a trial that was expected to break is judged by its question and its cost, and the same break without a plan by its cause.

const Model=preload("res://game/sim/simulation.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const GhostVariants=preload("res://game/sim/ghost_variants.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const LIMITS={"outage_minutes":120,"supplier_delay":1}
const QUESTION="How long can Assembly stand still before a promise breaks?"

func _initialize() -> void:
	if isolated_profile(self): call_deferred("run")

func told(record: Dictionary) -> String:
	return "\n".join(Experiment.verdict(record,func(sentence,values): return sentence % values,func(word): return word,func(amount): return "$%+d" % amount))

func run() -> void:
	var plan=Model.new()
	plan.start_business(1)
	var ghost=plan.copy_model()
	var before: Dictionary=plan.s.duplicate(true)
	var trial=func(limits: Dictionary, planned: Dictionary) -> Dictionary: return Experiment.run_configured(plan,ghost,"Assembly outage","It will hold.",180,limits,planned)
	var accident: Dictionary=trial.call(LIMITS,{})
	var planned: Dictionary=trial.call(LIMITS,{"teaches":QUESTION})
	check(accident.breaks==planned.breaks and planned.breaks.size()>=1 and planned.breaks[0].stress=={"outage_minutes":120} and planned.breaks[0].fewer>0,"the same trial finds the same limit with and without a plan: %s" % [planned.breaks])
	check(planned.held.any(func(row): return row.stress=={"supplier_delay":1}),"a stress that the plan stood is kept apart")
	check(plan.s==before,"a planned failure leaves the real floor alone")
	check(told(accident).contains("Unplanned break. Cause: Assembly delay 120 min") and not told(accident).contains("Good work"),"without a plan the break is judged by its cause")
	var good: String=told(planned)
	check(good.contains(QUESTION) and good.contains("Good work") and good.contains("Cost of finding out: no order") and good.contains("Ruled out from now on") and not good.contains("Unplanned"),"with a plan it is judged by its question and its cost")
	check(not good.to_lower().contains("late") and not good.to_lower().contains("lost"),"a planned failure is never called late or lost")
	var stood: String=told(trial.call({"supplier_delay":1},{"teaches":QUESTION}))
	check(stood.contains("the question is still open") and not stood.contains("Good work"),"a plan that did not break has not answered the question")

	# A later trial points to an earlier one, and all of it survives export and import.
	var later: Dictionary=trial.call(LIMITS,{"teaches":QUESTION,"builds_on":{"title":planned.title,"start":planned.start}})
	check(told(later).contains("Builds on the trial “Assembly outage” from minute 0"),"a later trial names the one it builds on")
	var saved: Dictionary=GhostVariants.read_comparison(JSON.stringify({"format_version":1,"record_type":"trial","experiment":later,"current":plan.s,"baseline":ghost.s}))
	check(not saved.has("error"),"the export is read again: %s" % saved.get("error",""))
	if not saved.has("error"):
		var again: Dictionary=Experiment.run_cases(saved.plan,saved.baseline,saved.trial.title,saved.trial.hypothesis,int(saved.trial.minutes),saved.cases,saved.trial)
		check(told(again)==told(later) and again.breaks==later.breaks,"a replayed export gives the same verdict")
	var html: String=Report.html(Report.capture(plan,ghost,later))
	check(html.contains("<h2>Planned failure</h2>") and html.contains(QUESTION) and not html.contains("What broke"),"the exported report keeps a planned failure apart")
	check(Report.html(Report.capture(plan,ghost,accident)).contains("<h2>What broke</h2>"),"an unplanned break has its own part of the report")
	var old: Dictionary=accident.duplicate(true)
	for key in ["breaks","held"]: old.erase(key)
	check(told(old).is_empty() and not Report.html(Report.capture(plan,ghost,old)).contains("What broke"),"a record from before this change is still accepted")
	check(Experiment.statement({"teaches":7,"builds_on":{"title":[],"start":"x"}}).is_empty() and Experiment.statement({"builds_on":"trial"}).is_empty(),"damaged fields of a file are dropped")

	# Nobody is put at risk to learn something.
	check(Experiment.planned_refusal(plan,QUESTION).is_empty() and not Experiment.planned_refusal(plan," ").is_empty(),"a planned failure needs its question")
	var tired=plan.copy_model()
	tired.s.workers[0].wellbeing=tired.s.workers[0].get("wellbeing",{}).merged({"fatigue":800},true)
	check(Experiment.planned_refusal(tired,QUESTION).contains("worn out"),"not with a worn-out crew")
	var unsafe=plan.copy_model()
	Safety.report(unsafe,1,0,"Guard fault","Guard loose","concern",false)
	check(Safety.reports(unsafe.s).size()==1 and Experiment.planned_refusal(unsafe,QUESTION).contains("safety report"),"not while a safety report is open")
	await screen()
	if failures.is_empty(): print("PASS: planned failure %d checks: judged by its question and cost, an accident by its cause." % checks)
	else: print("FAIL: %d planned failure checks failed." % failures.size())
	quit(int(not failures.is_empty()))

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

## The form: the question appears only with the tick, a refusal starts nothing, and the next trial can build on this one.
func screen() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	if game.shell.is_open(): game.shell.enter_session()
	game.launch_business(1)
	await settle()
	var ui=game.experiment_ui
	ui.open_experiment()
	check(not ui.teaches.visible and not ui.earlier_pick.visible,"an ordinary trial shows neither the question nor an empty list of earlier trials")
	ui.expect_break.button_pressed=true
	check(ui.teaches.visible,"the tick shows the question")
	game.experiment_name.text="Assembly outage"
	game.experiment_minutes.value=180
	game.experiment_limits.outage_minutes.value=120
	await ui.run_experiment()
	check(game.experiment_result.is_empty(),"without a question the planned failure does not start")
	ui.teaches.text=QUESTION
	await ui.run_experiment()
	check(game.experiment_result.get("teaches","")==QUESTION and game.report_text.text.contains("Good work"),"the report on screen judges the planned failure by its question")
	ui.open_experiment()
	check(ui.earlier_pick.visible and ui.earlier_pick.item_count==2,"the next trial can build on this one")
	ui.earlier_pick.select(1)
	ui.expect_break.button_pressed=false
	await ui.run_experiment()
	check(game.experiment_result.get("builds_on",{}).get("title","")=="Assembly outage" and not game.experiment_result.has("teaches") and game.report_text.text.contains("Unplanned break"),"the later trial points to it and is judged as an accident")
	game.launch_business(1)
	await settle()
	check(ui.earlier.is_empty(),"another game does not offer the trials of this one")
	game.queue_free()
	await settle()

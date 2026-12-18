extends "res://tests/test_case.gd"
## #441 criteria 1-2 (ACC-3057): the programme stages, the recorded evidence of readiness and the next step.
const Model=preload("res://game/sim/simulation.gd")
const L=preload("res://game/ui/localization.gd")
const Chapters=preload("res://game/sim/campaign_chapters.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Capital=preload("res://game/sim/capital_plan.gd")

func close(model, on_time: bool) -> void:
	var brief: Dictionary=Chapters.brief(model)
	var order: Dictionary=model.s.jobs[brief.primary_id]
	order.status="Delivered"
	order.finished=order.due if on_time else order.due+1
	model.s.completed=model.delivery_target()
	model.s.minute=Model.SHIFT_LENGTH
	Chapters.record_close(model)

func stages(model) -> Array:
	return Chapters.programme(model)

func current(model) -> String:
	for row in stages(model):
		if row.current: return row.id
	return ""

func run() -> void:
	var model=Model.new()
	model.start_business(0,1,true)
	check(stages(model).map(func(row): return row.id)==["order","plan","delegate","monitor","approve"],"five stages from one order to running the business")
	check(stages(model).all(func(row): return not row.goal.is_empty() and row.shown==0),"each stage says what shows readiness, none shown yet")
	check(current(model)=="order","a new game starts at the first stage")

	close(model,false)
	check(current(model)=="order","a late order shows nothing")
	close(model,true)
	check(stages(model)[0].shown==1 and current(model)=="plan","an on-time order shows the first stage")

	# The decision without the delivered promise is not readiness, and the row says which half is missing.
	var missed=Model.new()
	missed.start_business(0,1,true)
	check(not Capital.plan_project(missed,"buy",str(missed.s.workers[0].name)).has("error"),"the plan is committed with the real command")
	close(missed,false)
	var row: Dictionary=stages(missed)[1]
	check(row.decided and not row.kept and row.shown==0,"a decision on a shift that missed its promise is not shown")

	var none=Model.new()
	none.start_business(0,1,true)
	close(none,true)
	row=stages(none)[1]
	check(not row.decided and row.kept and row.shown==0 and not row.evidence.is_empty(),"a kept promise without the decision is not shown, and says why")

	missed.s.minute=Model.SHIFT_LENGTH
	close(missed,true)
	check(stages(missed)[1].shown==1,"decision and kept promise together show the stage")

	var copy: Dictionary=JSON.parse_string(JSON.stringify(missed.s))
	check(Chapters.valid_state(copy),"readiness survives a JSON round trip")
	check(Save.check_state(missed.s),"the save validator accepts it")
	for bad in [{"plan":99},{"wizard":1},{"plan":"1"},[]]:
		var damaged: Dictionary=missed.s.duplicate(true)
		damaged.business.chapters.readiness=bad
		check(not Chapters.valid_state(damaged),"rejects readiness %s" % str(bad))
	# A finale closed without a GM decision: the stage is closed, not "not opened yet" with a next step.
	var shut=Model.new()
	shut.start_business(0,1,true)
	shut.s.business.chapters.merge({"finished":true,"finale_ready":true},true)
	row=stages(shut)[4]
	check(row.closed and not row.current and row.evidence.begins_with("The district recovery has closed"),"a finale closed without the decision closes the stage")
	for done in ["order","plan","delegate","monitor"]: shut.s.business.chapters.get_or_add("readiness",{})[done]=1
	check(stages(shut).all(func(step): return not step.current),"a closed stage gets no next step, button or report nag")
	shut.s.business.chapters.readiness.approve=1
	check(not stages(shut)[4].closed,"a stage already shown stays shown")
	for text in [row.evidence,"closed"]: check(L.spanish_entry(text)!="","no Spanish for "+text)

	var sandbox=Model.new()
	sandbox.start_sandbox(0)
	check(stages(sandbox).is_empty(),"free play has no programme gate")

	if failures.is_empty(): print("PASS: programme path %d checks." % checks)
	quit(1 if not failures.is_empty() else 0)

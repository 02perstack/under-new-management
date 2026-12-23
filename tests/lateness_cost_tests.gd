extends "res://tests/test_case.gd"
## ACC-2701 (#1215): the end-of-shift result shows the value of work that missed its promise and compares plans by it.

const Model=preload("res://game/sim/simulation.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.minute=600
	model.s.completed=8
	for job in model.s.jobs:
		job.status="Delivered"
		job.price=100
		job.due=300
		job.finished=200
	var good: Dictionary=Insights.attempt(model)
	assert(good.on_time_value==800,str(good))
	var clean: String=Insights.lateness(model)
	assert(clean.contains("No order missed its promise. $800") and not clean.contains("trust"),clean)
	for index in 6: model.s.jobs[index].finished=400
	model.s.late=6
	# At trust 0 there is no point to lose, and the report does not claim one.
	model.s.business.trust=0
	var floor_text: String=Insights.lateness(model)
	assert(floor_text.contains("already 0/6") and not floor_text.contains("costs one point") and floor_text.contains("6 orders instead of 8"),floor_text)
	model.s.business.trust=2
	var worse: String=Insights.lateness(model,null,good)
	assert(worse.contains("$600 of work missed its promise (orders late: 6). $200"),worse)
	assert(worse.contains("$600 less work to customers on time than your previous attempt"),worse)
	assert(worse.contains("6 orders instead of 8") and worse.contains("one point of customer trust"),worse)
	# Orders delivered in an earlier shift are not counted again.
	model.s.business.shift_start=350
	assert(Insights.lateness(model).contains("$600 of work missed its promise (orders late: 6). $0"),Insights.lateness(model))
	model.s.business.shift_start=0
	# A previous attempt saved before this figure existed is not compared.
	var old: Dictionary=good.duplicate()
	old.erase("on_time_value")
	assert(not Insights.lateness(model,null,old).contains("previous attempt"))
	# Ghost at the same minute stands in when there is no previous attempt.
	var ghost=Model.new()
	ghost.start_business(1)
	ghost.s.minute=600
	assert(Insights.lateness(model,ghost).contains("$200 more work to customers on time than Ghost"),Insights.lateness(model,ghost))
	# Without a business there is no trust or demand to lose, and the report says so instead of inventing a fee.
	# The mode goes with it: a campaign really does pay less for a late order.
	model.s.erase("business")
	model.s.mode="training"
	var plain: String=Insights.lateness(model)
	assert(plain.contains("charges no late fee") and not plain.contains("trust"),plain)
	for text in ["WHAT LATENESS COST","your previous attempt","This exercise charges no late fee, so closing cash does not fall. Judge the plan by the work that arrived on time."]:
		assert(L.spanish_entry(text)!="","no Spanish for: "+text)
	for key in ["No order missed its promise. %s of work reached customers on time.","%s of work missed its promise (orders late: %d). %s of work reached customers on time.","This plan got %s more work to customers on time than %s.","This plan got %s less work to customers on time than %s.","This plan got the same value of work to customers on time as %s.","You needed %d orders on time and kept %d. Customer trust is already 0/6, so it cannot fall further. Next shift customers send %d orders instead of %d, with bid prices %d%% lower.","You needed %d orders on time and kept %d. Closing the shift like this costs one point of customer trust, and next shift customers send %d orders instead of %d, with bid prices %d%% lower."]:
		assert(L.spanish_entry(key)!="","no Spanish for: "+key)
	print("PASS: lateness cost")
	quit()

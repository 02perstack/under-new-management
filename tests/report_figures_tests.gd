extends "res://tests/test_case.gd"
## ACC-2702 (#1221): end-of-shift figures count one shift, say what they count and agree with each other.

const Model=preload("res://game/sim/simulation.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const Summary=preload("res://game/ui/shift_summary.gd")
const Goals=preload("res://game/sim/shift_goals.gd")
const Investigation=preload("res://game/ui/investigation.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.business.shift_start=480
	model.s.minute=900
	for job in model.s.jobs:
		job.status="Waiting"
		job.due=600
		job.finished=-1
	# Delivered in shift 1: not one of this shift's promises.
	model.s.jobs[0].status="Delivered"
	model.s.jobs[0].finished=200
	model.s.jobs[0].name="Old enclosure"
	for index in [1,2]:
		model.s.jobs[index].status="Delivered"
		model.s.jobs[index].finished=550
	model.s.completed=2
	var result: Dictionary=Insights.attempt(model)
	assert(result.on_time==2 and result.kept_count==2 and not "Old enclosure" in result.kept,str(result))
	assert(result.late==5 and Insights.totals(model).overdue==5,str(result))
	assert(Insights.promises(result).contains("and 1 more"),Insights.promises(result))

	# The floor summary counts the same orders as the report headline, and the per-shift rows say so.
	model.s.business.shift=2
	assert(model.shift_ended() and model.s.jobs.size()>7)
	assert(Insights.headline(model).contains("2 of 7 orders on time"),Insights.headline(model))
	assert(Insights.happening(model).text.begins_with("The shift is over. 2 of 7 orders were delivered on time. Look into this late order first: "),Insights.happening(model).text)
	var rows: PackedStringArray=Insights.arithmetic(model,null).split("\n\n")
	for name in ["On time","Customer promise"]:
		var row: String=""
		for entry in rows:
			if entry.begins_with(name+"\n"): row=entry
		assert(row.contains("Period: this shift, minute 480") and not row.contains("whole session"),name+": "+row)

	# Five orders overdue: the no-late goal is not met, however the shift ended.
	var goal: Dictionary=Goals.goals(model).filter(func(entry): return entry.id=="no_late_after_mid")[0]
	assert(goal.state=="missed" and goal.progress==5,str(goal))

	# A Ghost with no machines is no baseline.
	var ghost=Model.new()
	ghost.start_business(0)
	ghost.s.minute=900
	assert(Summary.baseline_kind(model,ghost)=="empty")
	assert(Insights.comparison(model,ghost).contains("has no machines") and not Insights.comparison(model,ghost).contains("0 on time"))
	assert(Insights.trade_off(model,ghost)=="")

	# The trade-off line reads this plan's changes from the same figures as the report: one fewer missed order here is "-1 missed".
	var before: Dictionary=Insights.attempt(model)
	before.on_time=int(before.on_time)-1
	before.late=int(before.late)+2
	before.cash=int(before.cash)-300
	var traded: String=Insights.trade_off(model,null,before)
	assert(traded.contains("Trade-off against your previous attempt: +1 on time, -2 missed, "+L.signed_money(300)+" cash."),traded)
	assert(traded.contains("A plus means this plan has more"),traded)
	assert(not "\n".join(Summary.build(model,ghost)).contains("against Ghost"))

	# The promise pill gives time left or time over, not a bare minute.
	var job: Dictionary=model.s.jobs[3]
	model.s.minute=445
	assert(Investigation.due_text(model,job)=="due in "+L.duration(155),Investigation.due_text(model,job))
	model.s.minute=900
	assert(Investigation.due_text(model,job)=="overdue by "+L.duration(300))
	assert(Investigation.due_text(model,model.s.jobs[1])=="was due at minute 600")
	for key in ["The saved copy (Ghost) has no machines, so it cannot make an order and there is nothing to compare yet.","Baseline: none yet. The saved copy (Ghost) has no machines, so nothing is compared.","%s and %d more","%s · Shift %d\nCustomer promise: %d orders on time this shift · target %d","was due at minute %d","due in %s","overdue by %s","Promise · #%02d %s · %s"]:
		assert(L.spanish_entry(key)!="","no Spanish for: "+key)
	print("PASS: report figures")
	quit()

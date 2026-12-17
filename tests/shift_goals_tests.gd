extends "res://tests/test_case.gd"
## #72: the shift's three timed goals appear at the start, at mid-shift and in the last quarter, are met or
## missed from order finish times alone, skip Casual Factory and Sandbox, and never change the model.

const Model=preload("res://game/sim/simulation.gd")
const ShiftGoals=preload("res://game/sim/shift_goals.gd")

func ids(model) -> Array: return ShiftGoals.goals(model).map(func(goal): return goal.id)
func state(model, id: String) -> String:
	for goal in ShiftGoals.goals(model):
		if goal.id==id: return goal.state
	return ""

func run() -> void:
	# A training shift runs from minute 0 to 220: mid-shift is 110 and the last quarter starts at 165.
	var model=Model.new()
	check(ids(model)==["deliver_by_mid"] and state(model,"deliver_by_mid")=="active","only the first goal shows at the start")
	var first: Dictionary=ShiftGoals.goals(model)[0]
	check(first.target==2 and first.progress==0 and first.args==[2],"the first goal asks for two deliveries")
	model.s.jobs[0].finished=50
	model.s.minute=109
	check(ids(model)==["deliver_by_mid"] and ShiftGoals.goals(model)[0].progress==1,"the second goal waits for mid-shift")
	model.s.minute=110
	model.s.jobs[1].finished=110
	check(state(model,"deliver_by_mid")=="met","a delivery at mid-shift still counts")
	check(ids(model)==["deliver_by_mid","no_late_after_mid"] and state(model,"no_late_after_mid")=="active","the second goal appears at mid-shift")
	check(state(model,"no_late_after_mid")=="active","a late delivery before mid-shift does not miss the second goal")
	model.s.minute=164
	check(ids(model).size()==2,"the third goal waits for the last quarter")
	model.s.minute=165
	check(ids(model)==["deliver_by_mid","no_late_after_mid","ship_in_last_quarter"] and state(model,"ship_in_last_quarter")=="active","the third goal appears in the last quarter")
	model.s.jobs[3].merge({"finished":170,"due":200},true)
	model.s.minute=170
	check(state(model,"ship_in_last_quarter")=="met","a delivery in the last quarter meets the third goal")
	var before: String=JSON.stringify(model.s)
	ShiftGoals.goals(model)
	check(JSON.stringify(model.s)==before,"reading goals leaves the model unchanged")
	model.s.minute=220
	check(state(model,"no_late_after_mid")=="missed","orders still open past due at the close miss the second goal")
	for job in model.s.jobs:
		if int(job.finished)<0: job.due=999
	check(state(model,"no_late_after_mid")=="met","the second goal is met when the shift ends with no late delivery")
	model.s.jobs[2].merge({"finished":200,"due":190},true)
	check(state(model,"no_late_after_mid")=="missed","a late delivery after mid-shift misses the second goal")

	var missed=Model.new()
	missed.s.jobs[0].finished=40
	missed.s.minute=111
	check(state(missed,"deliver_by_mid")=="missed","too few deliveries by mid-shift miss the first goal")
	missed.s.minute=220
	check(state(missed,"ship_in_last_quarter")=="missed","no delivery in the last quarter misses the third goal at the end")

	var single=Model.new()
	single.s.jobs=[single.s.jobs[0],single.s.jobs[1].merged({"component_for":0})]
	check(ShiftGoals.goals(single)[0].target==1,"a shift with one customer order asks for one delivery, not counting components")
	single.s.jobs=[]
	check(ShiftGoals.goals(single).is_empty(),"a shift with no orders shows no goals before mid-shift")

	var friday=Model.new()
	friday.s.friday=true
	friday.s.minute=100
	check(ids(friday).has("no_late_after_mid"),"Friday Rush goals follow its earlier close")

	var later=Model.new()
	later.start_business(1)
	later.s.business.shift_start=440
	later.s.jobs=[{"finished":300,"due":320},{"finished":-1,"due":500},{"finished":-1,"due":520}]
	later.s.minute=440
	check(ShiftGoals.goals(later)[0].progress==0,"deliveries from an earlier shift do not count")
	later.s.jobs[1].finished=460
	later.s.minute=550
	check(ids(later).size()==2 and ShiftGoals.goals(later)[0].progress==1,"goal times follow the shift's own start")

	var sandbox=Model.new()
	sandbox.s.mode="sandbox"
	check(ShiftGoals.goals(sandbox).is_empty(),"Sandbox shows no shift goals")
	var casual=Model.new()
	casual.s.casual_factory=true
	check(ShiftGoals.goals(casual).is_empty(),"Casual Factory shows no shift goals")
	if failures.is_empty():
		print("PASS: shift goals appear at the start, mid-shift and last quarter, meet and miss from order finish times, skip Casual Factory and Sandbox, follow the shift's own start and leave the model unchanged.")
	quit(1 if not failures.is_empty() else 0)

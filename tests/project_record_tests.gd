extends "res://tests/test_case.gd"
## ACC-301 shared improvement-project record and ACC-302 PDCA (#30, #32).
## Fixtures are computed by hand, not by the code under test:
##  baseline 20/200 = 0.10; 3-sigma lower limit for n=200 is 0.1 - 3*sqrt(0.1*0.9/200) = 0.03636.

const Model=preload("res://game/sim/simulation.gd")
const R=preload("res://game/sim/project_record.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

func plan(predicted: float) -> Dictionary:
	return {"change":"Add a fit-check gauge at assembly","base_d":20,"base_n":200,"scope_n":200,"predicted_rate":predicted}

## Runs a whole PDCA project; returns the project after the last step.
func run_pdca(model, predicted: float, d: int, claim: String, decision: String) -> Dictionary:
	var id: int=model.s.get(R.KEY,[]).size()
	check(R.open(model,"pdca","Fit-check gauge trial","Quality lead").is_empty(),"open")
	check(R.step(model,id,"plan",plan(predicted)).is_empty(),"plan")
	model.s.minute+=1
	check(R.step(model,id,"do",{"cost":120}).is_empty(),"do")
	model.s.minute+=30
	check(R.step(model,id,"check",{"d":d,"n":200,"claim":claim}).is_empty(),"check")
	check(R.step(model,id,"act",{"decision":decision}).is_empty(),"act")
	return model.s[R.KEY][id]

func run() -> void:
	var model=Model.new()
	var old_save: String=JSON.stringify(model.s)
	check(not model.s.has(R.KEY) and R.valid_state(model.s),"an old save has no projects section and stays valid")
	check(R.open(model,"kaizen","x","y")!="" and R.open(model,"pdca","","y")!="" and not model.s.has(R.KEY),"unknown method or empty title opens nothing")

	# Sound process, good outcome: prediction 0.03 is below the 0.0364 limit; 2/200 = 0.01 meets it.
	var good: Dictionary=run_pdca(model,0.03,2,"met","adopt")
	check(good.process==[2,2,2,2] and good.outcome==2 and R.passed(good),"sound PDCA passes with outcome 2: "+str(good.process))
	# Lucky or false: prediction 0.05 is inside noise; 8/200 = 0.04 is above 0.0364, so it is NOT a demonstrated gain.
	var lucky: Dictionary=run_pdca(model,0.05,8,"met","adopt")
	check(lucky.process==[1,2,0,0] and lucky.outcome==1 and not R.passed(lucky),"claiming a within-noise gain fails on process although outcome is 1: "+str(lucky.process))
	# Sound process, bad luck: nothing changed (20/200), the learner says so and revises.
	var unlucky: Dictionary=run_pdca(model,0.03,20,"not_met","revise")
	check(unlucky.process==[2,2,2,2] and unlucky.outcome==0 and R.passed(unlucky),"sound process with bad luck still passes: "+str(unlucky.process))

	# The prediction is locked before the change: order is enforced and the plan cannot be rewritten or skipped.
	R.open(model,"pdca","Order test","Lead")
	var id: int=model.s[R.KEY].size()-1
	check(R.step(model,id,"do",{"cost":1}).begins_with("The next step is plan"),"Do cannot come before the plan")
	check(R.step(model,id,"plan",plan(0.1))!="" and R.step(model,id,"plan",plan(0.2))!="","a prediction at or above baseline is refused")
	R.step(model,id,"plan",plan(0.03))
	R.step(model,id,"do",{"cost":1})
	check(R.step(model,id,"plan",plan(0.09))!="","the prediction cannot be rewritten after the change")
	check(R.step(model,id,"check",{"d":1,"n":200,"claim":"met"}).begins_with("Let time pass"),"Check needs time after Do")
	check(R.link(model,id,"ghost","Plan Tight release vs Ghost").is_empty() and R.link(model,id,"rumour","x")!="","evidence links take known kinds")

	# Persistence through the normal save path: JSON round trip, migration and validation.
	var saved: Dictionary=Model.migrate_state(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.check_state(saved) and saved[R.KEY].size()==4 and R.passed(saved[R.KEY][0]) and not R.passed(saved[R.KEY][1]),"projects survive a save and reload")
	check(saved[R.KEY][0].steps[0].data.predicted_rate==0.03 and saved[R.KEY][2].outcome==0,"baseline, prediction and outcome are kept")
	# A save cannot award itself a pass, and bounds hold.
	var forged: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	forged[R.KEY][1].process=[2,2,2,2]
	check(not SaveValidation.check_state(forged),"a forged process score is rejected")
	forged=JSON.parse_string(JSON.stringify(model.s))
	forged[R.KEY][0].steps[0].minute=999999
	check(not SaveValidation.check_state(forged),"a step in the future is rejected")
	while model.s[R.KEY].size()<R.MAX_PROJECTS: R.open(model,"pdca","Filler","Lead")
	check(R.open(model,"pdca","One too many","Lead")!="","the project list is bounded")
	# Old saves are untouched: migrating one adds no projects section and it still validates.
	var old: Dictionary=Model.migrate_state(JSON.parse_string(old_save))
	check(not old.has(R.KEY) and SaveValidation.check_state(old),"migration adds no projects section to an old save")

	if failures.is_empty(): print("PASS: project record and PDCA (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

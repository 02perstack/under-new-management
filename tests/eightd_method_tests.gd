extends "res://tests/test_case.gd"
## ACC-305 8D (#234). Authored case: 12 lots affected. Hand-checked: window 30 tests / 0 fails verifies;
## 30 / 1 fails does not; a 10-test window is too short; a truncated history is never success.

const Model=preload("res://game/sim/simulation.gd")
const R=preload("res://game/sim/project_record.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

func run_8d(model, contained: int, occurrence: String, escape: String, n: int, fails: int, truncated: bool, decision: String) -> Dictionary:
	var id: int=model.s.get(R.KEY,[]).size()
	R.open(model,"8d","Fit-check escapes","Quality lead")
	R.link(model,id,"ncr","NCR 7")
	check(R.step(model,id,"d1_team",{"team":["Quality lead","Assembly lead"],"leader":"Quality lead"}).is_empty(),"d1")
	check(R.step(model,id,"d2_problem",{"ncr":"NCR 7","problem":"Fit-check escapes at 10%","affected":12}).is_empty(),"d2")
	check(R.step(model,id,"d3_containment",{"contained":contained,"hold":"Hold lots 3-14"}).is_empty(),"d3")
	check(R.step(model,id,"d4_cause",{"occurrence":occurrence,"escape":escape}).is_empty(),"d4")
	check(R.step(model,id,"d5_correction",{"action":"Fixture at assembly","command":"install_fixture"}).is_empty(),"d5")
	model.s.minute+=60
	var from: int=model.s.minute
	check(R.step(model,id,"d6_verify",{"review_from":from,"window_start":from,"n":n,"fails":fails,"truncated":truncated}).is_empty(),"d6")
	check(R.step(model,id,"d7_prevent",{"prevent":"Gauge check in standard work","spread":["Packing"]}).is_empty(),"d7")
	check(R.step(model,id,"d8_close",{"decision":decision}).is_empty(),"d8")
	return model.s[R.KEY][id]

func run() -> void:
	var model=Model.new()
	model.s.minute=5
	var good: Dictionary=run_8d(model,12,"Setup drifts","Gauge skipped on rework",30,0,false,"close")
	check(good.process==[2,2,2,2] and good.outcome==2 and R.passed(good),"contained, two causes, clean later window, closed: "+str(good.process))
	var luck: Dictionary=run_8d(model,12,"Setup drifts","Gauge skipped on rework",30,1,false,"keep_open")
	check(luck.process==[2,2,2,2] and luck.outcome==1 and R.passed(luck),"sound process, one failure: stays open, passes with outcome 1")
	var closed_early: Dictionary=run_8d(model,12,"Setup drifts","Gauge skipped on rework",30,1,false,"close")
	check(closed_early.process[3]==1 and closed_early.outcome==1,"closing on a failed window loses the closure point")
	var short: Dictionary=run_8d(model,12,"Setup drifts","Gauge skipped on rework",10,0,false,"close")
	check(short.process[2]==1 and short.process[3]==1,"a short window is weak evidence and cannot support closure")
	var cut: Dictionary=run_8d(model,12,"Setup drifts","Gauge skipped on rework",200,0,true,"close")
	check(cut.process[3]==1,"a truncated history is not verified, so closing it scores 1")
	var partial: Dictionary=run_8d(model,3,"Same","same",30,0,false,"close")
	check(partial.process[0]==1 and partial.process[1]==0 and not R.passed(partial),"3 of 12 contained and one copied cause fails: "+str(partial.process))

	# Containment comes first; the verification window must be later and declared.
	var id: int=model.s[R.KEY].size()
	R.open(model,"8d","Order","Lead")
	R.step(model,id,"d1_team",{"team":["a","b"],"leader":"a"})
	R.step(model,id,"d2_problem",{"ncr":"NCR 8","problem":"p","affected":5})
	check(R.step(model,id,"d4_cause",{"occurrence":"x","escape":"y"}).begins_with("The next step is d3"),"no cause analysis before containment")
	R.step(model,id,"d3_containment",{"contained":5,"hold":"h"})
	R.step(model,id,"d4_cause",{"occurrence":"x","escape":"y"})
	R.step(model,id,"d5_correction",{"action":"a","command":"c"})
	var m: int=model.s.minute
	check(R.step(model,id,"d6_verify",{"review_from":m,"window_start":m,"n":30,"fails":0,"truncated":false})!="","pre-correction measurements are not a later window")
	var saved: Dictionary=Model.migrate_state(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.check_state(saved) and saved[R.KEY][0].evidence[0].ref=="NCR 7","8D projects and NCR links save and reload")
	if failures.is_empty(): print("PASS: 8D (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

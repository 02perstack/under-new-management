extends "res://tests/test_case.gd"
## ACC-304 A3 (#233). Case (authored): late orders 6 of 20 (30%); evidence e1 = the kit for order 4 was short,
## e2 = an unrelated Press outage (distractor). Target 10%. Hand-checked: 4/20 = 20% moves toward but misses
## the target; 2/20 = 10% meets it (<=).

const Model=preload("res://game/sim/simulation.gd")
const R=preload("res://game/sim/project_record.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const EVIDENCE=[["e1","Kit for order 4 short two panels at minute 35"],["e2","Press outage 20 minutes, no order waited on it"]]

func run_a3(model, supports: Array, value: float, decision: String, revised: String) -> Dictionary:
	var id: int=model.s.get(R.KEY,[]).size()
	R.open(model,"a3","Short-kit lateness","Planner",{"distractors":["e2"]})
	check(R.step(model,id,"current",{"metric":"late_percent","value":30,"evidence":EVIDENCE}).is_empty(),"current")
	check(R.step(model,id,"target",{"metric":"late_percent","value":10,"owner":"GM"}).is_empty(),"target")
	check(R.step(model,id,"cause",{"hypothesis":"Kit counted once at order release","supports":supports}).is_empty(),"cause")
	model.s.minute+=2
	check(R.step(model,id,"countermeasure",{"addresses":"h0","action":"Check kit at release","command":"set_release_rule","owner":"Planner","due":model.s.minute+40}).is_empty(),"countermeasure")
	model.s.minute+=45
	var d: Dictionary={"metric":"late_percent","value":value,"decision":decision}
	if not revised.is_empty(): d.revised=revised
	var err: String=R.step(model,id,"followup",d)
	check(err.is_empty(),"followup "+err)
	return model.s[R.KEY][id]

func run() -> void:
	var model=Model.new()
	model.s.minute=10
	var met: Dictionary=run_a3(model,["e1"],10,"standardise","")
	check(met.process==[2,2,2,2] and met.outcome==2 and R.passed(met),"linked A3 that meets target passes: "+str(met.process))
	var wrong: Dictionary=run_a3(model,["e2"],30,"revise","")
	check(wrong.process==[2,0,2,1] and not R.passed(wrong) and wrong.outcome==0,"citing only the distractor outage scores 0 for the cause: "+str(wrong.process))
	var bad_luck: Dictionary=run_a3(model,["e1"],20,"revise","Kit is also short at the supplier receipt")
	check(bad_luck.process==[2,2,2,2] and bad_luck.outcome==1 and R.passed(bad_luck),"a failed trial with an honest revised hypothesis passes with outcome 1: "+str(bad_luck.process))
	check(bad_luck.steps[2].data.hypothesis=="Kit counted once at order release","the original hypothesis is kept beside the revised one")
	var overclaim: Dictionary=run_a3(model,["e1"],20,"standardise","")
	check(overclaim.process[3]==0 and not R.passed(overclaim),"standardising a missed target scores 0 on follow-up")

	# Link integrity is enforced when written.
	var id: int=model.s[R.KEY].size()
	R.open(model,"a3","Links","Planner")
	R.step(model,id,"current",{"metric":"late_percent","value":30,"evidence":EVIDENCE})
	check(R.step(model,id,"target",{"metric":"other","value":10})!="" and R.step(model,id,"target",{"metric":"late_percent","value":30})!="","target must be on the same metric and differ")
	R.step(model,id,"target",{"metric":"late_percent","value":10})
	check(R.step(model,id,"cause",{"hypothesis":"x","supports":["e9"]}).begins_with("Evidence e9"),"a cause citing evidence that is not on the page is refused")
	R.step(model,id,"cause",{"hypothesis":"x","supports":["e1"]})
	check(R.step(model,id,"countermeasure",{"addresses":"h1","action":"a","command":"c","owner":"o","due":model.s.minute+9})!="","a countermeasure must answer the hypothesis")
	check(R.step(model,id,"countermeasure",{"addresses":"h0","action":"a","command":"","owner":"o","due":model.s.minute+9})!="","a countermeasure with no game command is text only and is refused")
	R.step(model,id,"countermeasure",{"addresses":"h0","action":"a","command":"c","owner":"o","due":model.s.minute+9})
	check(R.step(model,id,"followup",{"metric":"late_percent","value":10,"decision":"standardise"}).begins_with("Follow up at or after"),"follow-up before the due minute is refused")
	check(not model.s[R.KEY][id].closed and not R.passed(model.s[R.KEY][id]),"a polished page with no measured follow-up cannot pass")
	var saved: Dictionary=Model.migrate_state(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.check_state(saved) and saved[R.KEY][0].case.distractors==["e2"],"A3 projects and their case save and reload")
	if failures.is_empty(): print("PASS: A3 (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

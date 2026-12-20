extends "res://tests/test_case.gd"
## #1279 (ACC-3540): the control plan per gate changes what is checked, and a light plan costs later.

const Model=preload("res://game/sim/simulation.gd")
const Gates=preload("res://game/sim/quality_gates.gd")
const Plan=preload("res://game/sim/control_plan.gd")
const Save=preload("res://game/sim/save_validation.gd")

func planned(level: String):
	var model=Model.new()
	model.start_business(1)
	model.s.workers[3].role="quality"
	Gates.configure(model,{"gauges":[{"name":"Caliper","interval":100000}],"gates":[{"id":"G1","name":"Assembly gate","stage":1,"every":3,"gauge":"Caliper"}]})
	check(Plan.set_level(model,"G1",level,3).contains("Control plan at G1"),"the level is set: "+level)
	return model

## Runs the floor, checking every order the plan sends to the gate and reworking the ones that fail.
func play(model) -> void:
	for minute in 600:
		for job in model.s.jobs:
			if not job.has("gate_due") or job.has("ncr"): continue
			Gates.record_test(model,int(job.id),3,true,"Bore measured")
			if not job.has("ncr"): continue
			var id: int=int(job.ncr)
			Gates.contain(model,id,"order",3)
			Gates.dispose(model,id,int(job.id),"rework",3,"Reworked to drawing")
		model.tick()

func run() -> void:
	var full=planned("every")
	var light=planned("first")
	var seen: Dictionary=Plan.preview(full,Gates.gate(full,"G1"))
	check(seen.orders>0 and seen.every>seen.sample and seen.sample>seen.first,"the preview prices each level: "+str(seen))
	check(Plan.set_level(full,"G1","first",0).contains("authority"),"an untrained worker cannot change the plan")
	play(full)
	play(light)
	var a: Dictionary=Plan.plan(full,"G1")
	var b: Dictionary=Plan.plan(light,"G1")
	check(int(full.s.quality_gates.inspection.G1.minutes)>int(light.s.quality_gates.inspection.G1.minutes),"checking every order takes more minutes")
	check(int(a.escaped)==0 and int(a.caught)>0,"checking every order lets nothing through: "+str(a))
	check(int(b.escaped)>0,"a first-piece plan lets defects through: "+str(b))
	check(int(b.contained_orders)>0,"an escape is found with its lot already spread: "+str(b))
	check(light.quality_metrics().rework_minutes>0,"escaped defects cost rework on the floor")
	check(Plan.defect_pct(light,"G1")==Plan.DEFECT_PCT,"inspecting never changes how often defects are made")
	light.s.quality_gates.ncrs.append({"gate":"G1","prevention":{}})
	check(Plan.defect_pct(light,"G1")==Plan.PREVENTED_PCT,"recorded prevention does")
	light.s.quality_gates.ncrs.pop_back()
	for model in [full,light]:
		var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
		check(Save.check_state(restored) and Gates.valid_state(restored) and model.validate_state(),"the plan saves and validates")
	full.s.quality_gates.plans.G1.level="some"
	check(not Gates.valid_state(full.s),"a crafted level is refused")
	if failures.is_empty(): print("PASS: control plan %d checks: ACC-3540." % checks)
	quit(1 if not failures.is_empty() else 0)

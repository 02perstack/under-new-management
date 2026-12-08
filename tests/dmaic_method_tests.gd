extends "res://tests/test_case.gd"
## ACC-303 DMAIC (#232). Hand-computed fixture (not taken from the code under test):
##  baseline strata A 0/100 and B 20/100 -> 20/200 = 0.10, limit 0.1-3*sqrt(.1*.9/200) = 0.03636.
##  after: A 0/160, B 8/40 -> 8/200 = 0.04 crude, but at baseline mix 0.5*0 + 0.5*0.20 = 0.10: no improvement.
##  a true gain: A 0/100, B 4/100 -> adjusted 0.02 < 0.03636.  Later window 12/200 = 0.06 misses the 0.05 target.

const Model=preload("res://game/sim/simulation.gd")
const R=preload("res://game/sim/project_record.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const BASE=[["A",0,100],["B",20,100]]
const SHIFTED=[["A",0,160],["B",8,40]]
const TRUE_GAIN=[["A",0,100],["B",4,100]]

func run_dmaic(model, after: Array, claim: String, stratum: String, gauge_ok: bool, control_d: int, decision: String) -> Dictionary:
	var id: int=model.s.get(R.KEY,[]).size()
	R.open(model,"dmaic","Fit-check rework","Process engineer")
	check(R.step(model,id,"define",{"definition":"Assembly unit fails fit check","unit":"units inspected","target_rate":0.05}).is_empty(),"define")
	check(R.step(model,id,"measure",{"gauge_agree":18,"gauge_trials":20,"gauge_ok":gauge_ok,"base":BASE}).is_empty(),"measure")
	check(R.step(model,id,"analyse",{"cause":"Unverified setup at B","stratum":stratum}).is_empty(),"analyse")
	model.s.minute+=10
	check(R.step(model,id,"improve",{"cost":300,"after":after,"claim":claim}).is_empty(),"improve")
	model.s.minute+=60
	check(R.step(model,id,"control",{"d":control_d,"n":200,"owner":"Shift lead","reaction_limit":0.08,"decision":decision}).is_empty(),"control")
	return model.s[R.KEY][id]

func run() -> void:
	var model=Model.new()
	model.s.minute=5
	# The trap: crude 10% -> 4% is a mix shift. Claiming it fails the claim criterion; seeing through it passes.
	var fooled: Dictionary=run_dmaic(model,SHIFTED,"improved","B",true,12,"adopt")
	check(fooled.process==[2,2,0,1] and not R.passed(fooled) and fooled.outcome==0,"false improvement from a mix shift is caught: "+str(fooled.process))
	var careful: Dictionary=run_dmaic(model,SHIFTED,"no_change","B",true,20,"revise")
	check(careful.process==[2,2,2,2] and R.passed(careful) and careful.outcome==0,"sound process with no real gain passes with outcome 0: "+str(careful.process))
	# A real gain that does not hold: 12/200 = 6% against a 5% target is improved but not sustained.
	var real: Dictionary=run_dmaic(model,TRUE_GAIN,"improved","B",true,12,"revise")
	check(real.process==[2,2,2,2] and real.outcome==1,"real gain, later 6% fails the 5% target: "+str(real.process)+" outcome "+str(real.outcome))
	var adopted_early: Dictionary=run_dmaic(model,TRUE_GAIN,"improved","B",true,12,"adopt")
	check(adopted_early.process[3]==1 and adopted_early.outcome==1,"adopting a failed review loses a control point")
	var held: Dictionary=run_dmaic(model,TRUE_GAIN,"improved","B",true,6,"adopt")
	check(held.process==[2,2,2,2] and held.outcome==2,"a sustained gain scores outcome 2")
	# Gauge: 18/20 = 0.90 is acceptable; rejecting it, or naming the wrong stratum, costs measurement points.
	var bad_gauge: Dictionary=run_dmaic(model,SHIFTED,"no_change","A",false,20,"revise")
	check(bad_gauge.process[1]==0,"wrong gauge decision and wrong stratum score 0 for measurement")

	# Negative cases.
	var id: int=model.s[R.KEY].size()
	R.open(model,"dmaic","Negatives","Lead")
	check(R.step(model,id,"improve",{}).begins_with("The next step is define"),"phases go in order")
	R.step(model,id,"define",{"definition":"d","unit":"units","target_rate":0.05})
	check(R.step(model,id,"measure",{"gauge_agree":25,"gauge_trials":20,"gauge_ok":true,"base":BASE})!="","impossible gauge counts are refused")
	R.step(model,id,"measure",{"gauge_agree":18,"gauge_trials":20,"gauge_ok":true,"base":BASE})
	R.step(model,id,"analyse",{"cause":"c","stratum":"B"})
	check(R.step(model,id,"improve",{"cost":1,"after":[["A",0,160],["C",8,40]],"claim":"improved"}).begins_with("Measure the same strata"),"a different denominator definition is refused")
	R.step(model,id,"improve",{"cost":1,"after":TRUE_GAIN,"claim":"improved"})
	check(R.step(model,id,"control",{"d":6,"n":200,"owner":"x","reaction_limit":0.08,"decision":"adopt"}).begins_with("Control is measured after"),"a measurement taken at the improvement minute is not a control window")
	# Save and reload at an intermediate phase, then finish.
	var saved: Dictionary=Model.migrate_state(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.check_state(saved) and not saved[R.KEY][id].closed and saved[R.KEY][id].steps.size()==4,"an intermediate phase saves and reloads")
	if failures.is_empty(): print("PASS: DMAIC (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

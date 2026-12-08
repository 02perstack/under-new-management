extends "res://tests/test_case.gd"
## ACC-299 TPM practice (#239): a seeded Weibull failure hazard keyed by machine and event, a third policy (operator care),
## OEE from simulated minutes, and the failure risk shown before the player commits. Reference numbers come from an independent
## Python computation of the same formulas (see the comments), not from this code.
const Model=preload("res://game/sim/simulation.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const Draws=preload("res://game/sim/draws.gd")
const Save=preload("res://game/sim/save_validation.gd")

func near(a: float, b: float) -> bool:
	return absf(a-b)<1e-12

func maintained(policy: String, run_seed: int=5):
	var model=Model.new()
	model.start_business(1)
	model.s.workers[3].role="maintenance"
	var spec: Dictionary={"restart_checks":["Guards refitted","First piece within tolerance"],"policy":policy,"threshold":100}
	if run_seed>=0: spec.seed=run_seed
	check(Maintenance.configure(model,spec).is_empty(),"maintenance configures")
	return model

func run() -> void:
	# Python: risk(x,g)=1-exp((x/150)^3-((x+g)/150)^3)
	check(near(Maintenance.risk_after(0.0,20.0),0.002367563260925021) and near(Maintenance.risk_after(50.0,20.0),0.06255069061861251),"hazard matches the reference at low wear")
	check(near(Maintenance.risk_after(100.0,20.0),0.19402592636893334) and near(Maintenance.risk_after(120.0,10.0),0.12973974027715618),"hazard matches the reference at high wear")
	check(Maintenance.risk_after(100.0,20.0)>Maintenance.risk_after(50.0,20.0),"the same minutes of work are riskier on a more worn machine")
	check(Maintenance.HAZARD_SHAPE>1.0 and Maintenance.HAZARD_SHAPE<=Maintenance.SHAPE_RANGE[1] and Maintenance.HAZARD_SCALE>=Maintenance.SCALE_RANGE[0] and Maintenance.HAZARD_SCALE<=Maintenance.SCALE_RANGE[1],"shape and scale are inside their stated bounds, with shape above 1 (wear-out)")
	# Python FNV-1a draws for seed 5, purpose machine_failure, entity station_0
	var expected: Array=[0.8894098065793514,0.1689563279505819,0.8651016105432063]
	for event in 3: check(near(Maintenance.failure_draw(5,0,event),expected[event]),"failure draw %d matches the reference" % event)
	# OEE worked examples (Python): A 480 planned, 60 down, 300 run, 30 slow, 27 rework; B 480, 40, 320, 20, 15.
	var a: Dictionary=Maintenance.oee(480,60,300,30,27)
	check(near(a.availability,0.875) and near(a.performance,0.9) and near(a.quality,0.9) and near(a.oee,0.70875),"OEE worked example A")
	var b: Dictionary=Maintenance.oee(480,40,320,20,15)
	check(near(b.availability,0.9166666666666666) and near(b.performance,0.9375) and near(b.quality,0.95) and near(b.oee,0.81640625),"OEE worked example B")
	check(Maintenance.oee(0,0,0,0,0).oee==0.0,"no minutes gives zero OEE, not a division error")
	ghost_luck()
	policies_differ()
	legacy_and_risk()
	if failures.is_empty(): print("PASS: tpm practice %d checks: ACC-299 keyed Weibull failure hazard, operator care policy, OEE worked examples, failure risk shown, identical luck across Ghost branches." % checks)
	quit(1 if not failures.is_empty() else 0)

## Two branches with different policies see the same luck for the same machine and event index.
func ghost_luck() -> void:
	var reactive=maintained("breakdown")
	var care=reactive.copy_model()
	care.s.maintenance.policy="operator_care"
	for station in 3:
		for event in 5:
			var direct: float=Draws.unit(5,"machine_failure","station_%d" % station,event)
			check(Maintenance.failure_draw(5,station,event)==direct and direct==Maintenance.failure_draw(int(care.s.maintenance.hazard.seed),station,event),"station %d event %d has one value in every branch" % [station,event])
	for model in [reactive,care]:
		for station in model.s.stations: station.wear=60
		for minute in 120: model.tick()
	var drawn: Array=[reactive.s.maintenance.hazard.stations,care.s.maintenance.hazard.stations]
	check(drawn[0].any(func(entry): return int(entry[0])>0),"batches finishing consume event indexes")
	check(care.s.maintenance.hazard.care_minutes>0 and reactive.s.maintenance.hazard.care_minutes==0,"only the operator care branch spends care minutes")

func policies_differ() -> void:
	var model=maintained("breakdown")
	model.s.supply.spares=3
	for station in model.s.stations: station.wear=100
	var result: Dictionary=Maintenance.compare_policies(model,Model.SHIFT_LENGTH)
	check(model.s.maintenance.orders.is_empty(),"the comparison leaves the live model alone")
	var seen: Dictionary={}
	for policy in Maintenance.POLICIES:
		seen[str([result[policy].downtime,result[policy].maintenance_cost,result[policy].breakdowns,result[policy].planned,result[policy].care_minutes])]=true
		check(result[policy].oee.oee>=0.0 and result[policy].oee.oee<=1.0,"%s reports OEE between 0 and 1" % policy)
	check(seen.size()==3,"reactive, planned and operator care give three different results: %s" % str(result))
	check(result.planned.planned>=1 and result.operator_care.planned==0 and result.operator_care.care_minutes>0 and result.breakdown.care_minutes==0,"each policy behaves as named: %s" % str(result))
	var other=maintained("breakdown",6)
	for station in other.s.stations: station.wear=100
	other.s.supply.spares=3
	check(Maintenance.compare_policies(other,Model.SHIFT_LENGTH).breakdown!=result.breakdown,"a different run seed gives different luck")
	print("TPM COMPARE ",result)

func legacy_and_risk() -> void:
	var model=maintained("breakdown",-1)
	check(not model.s.maintenance.has("hazard") and Maintenance.valid_state(model.s),"a save without the hazard section is valid")
	check(Maintenance.risk(model,0)==0.0 or Maintenance.risk(model,0)<0.01,"a fresh machine shows almost no risk")
	model.s.stations[0].wear=90
	var shown: float=Maintenance.risk(model,0)
	check(near(shown,Maintenance.risk_after(90.0,20.0)),"the risk shown is the hazard over the next %d minutes" % Maintenance.CHECK_HORIZON)
	model.s.stations[0].wear=Model.FAILURE_WEAR-5
	check(Maintenance.risk(model,0)==1.0,"a machine within the wear ceiling shows certain failure")
	for station in model.s.stations: station.wear=60
	for minute in 80: model.tick()
	check(model.s.maintenance.has("hazard") and int(model.s.maintenance.hazard.seed)==0 and Maintenance.valid_state(model.s),"an old save migrates to seed 0 on its first draw")
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(restored) and Maintenance.valid_state(restored),"the hazard section survives a save and load")
	var bad=maintained("breakdown")
	bad.s.maintenance.hazard.stations[0][2]=-1.0
	check(not Maintenance.valid_state(bad.s),"a crafted negative tracked wear is rejected")

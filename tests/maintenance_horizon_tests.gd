extends "res://tests/test_case.gd"
## ACC-720 maintenance strategy comparison over several shifts (#118): same seed and opening state, wear and spares carried
## across shifts, planned and unplanned downtime counted separately, no live-state mutation, repeatable, honest about early stops.
const Model=preload("res://game/sim/simulation.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")

func worn(run_seed: int=5):
	var model=Model.new()
	model.start_business(1)
	model.s.workers[3].role="maintenance"
	check(Maintenance.configure(model,{"restart_checks":["Guards refitted"],"policy":"breakdown","threshold":100,"seed":run_seed}).is_empty(),"maintenance configures")
	for station in model.s.stations: station.wear=100
	model.s.supply.spares=6
	return model

func run() -> void:
	var model=worn()
	var before: String=JSON.stringify(model.s)
	var result: Dictionary=Maintenance.compare_horizon(model,3)
	check(JSON.stringify(model.s)==before,"the comparison leaves the live model untouched")
	check(not result.has("error") and result.matched,"three shifts of the same opening state: %s" % str(result))
	var seen: Dictionary={}
	for policy in Maintenance.POLICIES:
		var row: Dictionary=result[policy]
		check(row.complete and row.shifts_run==3,"%s ran all three shifts" % policy)
		check(row.minutes>=2*Model.SHIFT_LENGTH,"%s simulated at least two full shifts" % policy)
		check(row.opening==result.breakdown.opening,"%s opens from the same state" % policy)
		seen[str([row.planned_downtime,row.unplanned_downtime,row.maintenance_cost,row.breakdowns,row.restarts])]=true
	check(seen.size()>=2,"the strategies give different multi-shift results: %s" % str(result))
	check(result.planned.planned_downtime>result.breakdown.planned_downtime or result.planned.planned_orders>0,"planned service is counted as planned, not breakdown, downtime")
	check(result.breakdown.planned_orders==0 and result.breakdown.unplanned_downtime>0,"reactive maintenance only suffers unplanned downtime")
	check(JSON.stringify(Maintenance.compare_horizon(worn(),3))==JSON.stringify(result),"the same seed repeats exactly")
	check(Maintenance.compare_horizon(worn(),0).has("error") and Maintenance.compare_horizon(worn(),Maintenance.MAX_HORIZON+1).has("error"),"horizon is bounded")
	var plain=Model.new()
	plain.start_business(1)
	check(Maintenance.compare_horizon(plain,2).has("error"),"it needs maintenance work orders enabled")
	var broke=worn()
	broke.s.cash=-1.0
	broke.s.business.bridge_due=0
	var stopped: Dictionary=Maintenance.compare_horizon(broke,3)
	check(stopped.has("error") or not stopped.matched or stopped.breakdown.complete,"an early stop is never reported as a matched run")
	var leaver=worn()
	preload("res://game/sim/crew_wellbeing.gd").ensure(leaver)
	leaver.s.workers[3].wellbeing.notice={"given_shift":1,"leave_shift":2,"cause":"another job"}
	var left: Dictionary=Maintenance.compare_horizon(leaver,3)
	check(not left.matched and Maintenance.POLICIES.all(func(policy): return left[policy].shifts_run==1 and left[policy].stop_reason==Maintenance.NO_TECHNICIAN),"the comparison stops when the only technician leaves: %s" % str(left))
	leaver.s.workers[3].erase("role")
	check(Maintenance.POLICIES.all(func(policy): return not Maintenance.compare_horizon(leaver,3)[policy].complete),"without a technician no strategy counts as played")
	if failures.is_empty(): print("PASS: maintenance horizon %d checks: ACC-720 multi-shift strategy comparison." % checks)
	quit(1 if not failures.is_empty() else 0)

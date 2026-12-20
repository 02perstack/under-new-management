extends "res://tests/test_case.gd"
## #1294: bounded recovery actions over the cash outlook; wages and safety spending are refused.
const Model=preload("res://game/sim/simulation.gd")
const Plan=preload("res://game/sim/turnaround_plan.gd")
const CashOutlook=preload("res://game/sim/cash_outlook.gd")

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	check(m.schedule_station_service(0,30).contains("planned"),"a service is planned")
	m.s.cash=40
	var before: int=Plan.low_cents(m)
	var rows: Array=Plan.obligations(m)
	check(rows.any(func(r): return r.kind=="payroll" and r.amount<0) and rows.any(func(r): return r.kind=="service" and r.minute==30),"dated payments come from the cash outlook")
	check(before<0 and "defer_service:0" in Plan.actions(m),"the shortfall offers the deferral")
	var wages: float=m.wage_per_minute()
	check(Plan.choose(m,"cut_wages").begins_with("Wages cannot") and Plan.choose(m,"cut_safety").begins_with("Safety") and m.wage_per_minute()==wages and not m.s.has("turnaround"),"wage and safety cuts are refused and change nothing")
	var active: Dictionary=m.active_safety_hold(m.s.stations[0])
	m.s.stations[0].stop_work=true
	if not m.active_safety_hold(m.s.stations[0]).is_empty():
		check(Plan.choose(m,"defer_service:0").begins_with("Safety") and m.s.stations[0].has("planned_service"),"service on a safety hold cannot be deferred")
	m.s.stations[0].erase("stop_work")
	Plan.choose(m,"defer_service:0")
	var after: int=Plan.low_cents(m)
	check(after==before+m.SERVICE_COST*100 and not m.s.stations[0].has("planned_service"),"the low point is recalculated without the service")
	check(m.s.turnaround.before_low==before and m.s.turnaround.planned_low==after and m.s.turnaround.actions==["defer_service:0"],"the plan records both low points")
	check(Plan.choose(m,"defer_service:0")!="" and m.s.turnaround.actions.size()==1,"a closed action is not recorded twice")
	for minute in int(m.s.turnaround.until)-int(m.s.minute): m.tick()
	var review: Dictionary=Plan.review(m)
	check(review.done and review.actual_low<40*100 and review.held==(review.actual_low>=review.planned_low-100),"the period review says whether the low point held")
	check(Plan.valid_state(JSON.parse_string(JSON.stringify(m.s))) and Model.valid_systems(m.s),"the plan survives reload")
	m.s.turnaround.actions=3
	check(not Plan.valid_state(m.s),"a damaged plan is rejected")
	if failures.is_empty(): print("PASS: turnaround plan %d checks" % checks)
	quit(1 if not failures.is_empty() else 0)

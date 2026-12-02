extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const People=preload("res://game/sim/people.gd")

func _initialize() -> void:
	var source=FileAccess.get_file_as_string("res://Training/night-shift-fabrication.json")
	var parsed=Scenario.parse(source)
	assert(parsed.has("model"),str(parsed))
	var model=parsed.model
	assert(model.calendar_snapshot()=={"day":1,"weekday":"Monday","weekend":false,"hour":8,"minute":0})
	var outlook: Dictionary=model.cash_outlook()
	assert(outlook.end==7500 and is_equal_approx(outlook.payroll,(12+200+90)*0.6+100*0.7))
	for minute in range(12): model.tick()
	assert(model.s.stations[0].busy==0 and model.station_activity(0)=="Interrupted")
	var remaining: int=model.s.workers[0].remaining
	assert(remaining>0 and model.wage_per_minute()==0)
	assert(People.qualified_coverage(model,0).gap==12 and People.status(model,model.s.workers[0])=="Off shift")
	assert(model.s.event_history.any(func(event): return event.text=="Mara clocked out."))
	assert(model.handover_incident(0).begins_with("No available"))
	for minute in range(8): model.tick()
	assert(model.s.workers[0].remaining==remaining)
	assert(model.handover_incident(0).begins_with("Owner assigned"))
	assert(model.s.stations[0].busy==1 and model.s.workers[1].remaining==remaining)
	var resumed=Model.new()
	resumed.s=model.s.duplicate(true)
	assert(SaveValidation.check_state(resumed.s) and resumed.validate_state())
	while model.s.minute<960:
		model.tick()
		resumed.tick()
	assert(model.s==resumed.s,"Save/resume preserves state and deterministic outcomes at midnight.")
	assert(model.calendar_snapshot()=={"day":2,"weekday":"Tuesday","weekend":false,"hour":0,"minute":0})
	model.tick()
	var ren: Dictionary=model.s.workers[2]
	assert(model.calendar_break_active(ren) and not model.within_worker_calendar(ren) and model.wage_per_minute()==0.7)
	assert(People.status(model,ren)=="Scheduled paid break")
	while model.s.minute<7200: model.tick()
	assert(model.s.jobs[0].finished>=960 and model.s.jobs[0].finished<=model.s.jobs[0].due)
	assert(model.calendar_snapshot().weekend and model.calendar_snapshot().weekday=="Saturday")
	assert(model.s.minute==7200 and model.validate_state())
	assert(model.s.jobs[1].status=="Scheduled")
	assert(is_equal_approx(model.s.finance.shift.labor, (12+200)*0.6+100*0.7))
	assert(model.schedule_station_service(0,7210).contains("planned"))
	assert(SaveValidation.check_state(model.s))
	while model.s.minute<7206: model.tick()
	assert(model.s.supply.receiving.dock.unloaded_at==7207)
	assert(model.check_in_delivery(0,0).begins_with("Wait"))
	model.tick()
	assert(model.s.supply.receiving.dock.units==2 and model.s.supply.receiving.dock.expected_units==3)
	model.check_in_delivery(0,0)
	assert(model.s.supply.receiving.receipts[0].checked_at==7207 and model.s.supply.stock[0]==2)
	while not model.shift_ended(): model.tick()
	assert(model.s.minute==7500)
	assert(model.s.jobs[1].finished>=7205 and model.s.jobs[1].finished<=model.s.jobs[1].due)
	assert(model.validate_state() and SaveValidation.check_state(model.s))
	assert(model.s.finance.shift.upkeep>=model.SERVICE_COST and not model.s.stations[0].has("planned_service"))
	model.tick()
	assert(model.s.minute==7500,"The configured scenario horizon is terminal.")
	var recurring=Model.new()
	recurring.s.minute=Model.MINUTES_PER_WEEK
	assert(recurring.roster_window_active({"weekly_availability":[[480,481]]}))
	var invalid: Dictionary=JSON.parse_string(source)
	invalid.workers[0].weekly_availability=[[480,500],[490,501]]
	assert(Scenario.parse(JSON.stringify(invalid)).has("error"))
	invalid=JSON.parse_string(source)
	invalid.workers[2].weekly_breaks=[[1520,1540]]
	assert(Scenario.parse(JSON.stringify(invalid)).has("error"))
	invalid=JSON.parse_string(source)
	invalid.run_minutes=960
	assert(Scenario.parse(JSON.stringify(invalid)).has("error"), "Orders must be due within the authored run.")
	verify_campaign_boundary()
	print("PASS: recurring calendar, paid time, coverage and handover, midnight delivery, weekend receiving and deterministic save/resume.")
	quit()

func verify_campaign_boundary() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.cap=1
	model.set_crew_plan([0,-1,-1])
	for minute in range(20):
		model.tick()
		if model.s.workers[0].task=="Processing": break
	var mara: Dictionary=model.s.workers[0]
	assert(mara.task=="Processing")
	var order_id: int=mara.job
	var station_id: int=mara.station
	var remaining: int=mara.remaining
	var roster=model.s.workers.map(func(worker): return {"name":worker.name})
	roster[0].weekly_availability=[[480,480+model.s.minute]]
	roster[1].weekly_availability=[[480+Model.SHIFT_LENGTH+2,800]]
	assert(model.apply_weekly_roster(roster).is_empty())
	var invalid: Array=roster.duplicate(true)
	invalid[1].weekly_breaks=[[0,1]]
	assert(not model.apply_weekly_roster(invalid).is_empty())
	assert(model.s.workers[1].weekly_availability==roster[1].weekly_availability)
	while not model.shift_ended(): model.tick()
	assert(mara.job==order_id and mara.remaining==remaining and model.s.stations[station_id].busy==0)
	assert(model.next_business_shift().begins_with("New shift started"))
	assert(model.s.minute==Model.SHIFT_LENGTH and mara.remaining==remaining and model.s.stations[station_id].busy==0)
	assert(SaveValidation.check_state(model.s) and model.validate_state())
	assert(model.handover_incident(station_id).begins_with("No available"))
	model.tick()
	model.tick()
	assert(model.handover_incident(station_id).begins_with("Owner assigned"))
	assert(model.s.workers[1].remaining==remaining and model.s.workers[1].job==order_id and model.validate_state())

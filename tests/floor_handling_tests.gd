extends "res://tests/test_case.gd"
## ACC-1520 (HC-19, HF-18): the floor dims with the shared clock.
## ACC-1521 (HF-18, HC-19, #28): a configured unattended night crosses midnight with custody, cash and lead budget kept.
## ACC-1522 (HC-13): an unguarded belt beside people ends in a stop that holds the load; a guard prevents it.
## ACC-1523 (HC-16): a batch over the hand-lift limit is slow and tiring without equipment, normal with it.
## ACC-1524 (HF-14): the player sends a vehicle to feed a machine and reads the load's location trail.

const Model=preload("res://game/sim/simulation.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")

func run() -> void:
	await dimming()
	await night()
	belts()
	heavy()
	await feed()
	if failures.is_empty(): print("PASS: floor handling %d checks: ACC-1520 ACC-1521 ACC-1522 ACC-1523 ACC-1524." % checks)
	quit(0 if failures.is_empty() else 1)

func game_scene():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.restart()
	return game

func at_clock(model, hour: int, minute: int=0) -> void:
	model.s.minute=posmod(hour*60+minute-Model.OPENING_CLOCK_MINUTE,Model.MINUTES_PER_DAY)

func dimming() -> void:
	var game=await game_scene()
	for row in [[12,0,"day",0.0],[18,0,"dusk",0.0],[19,0,"dusk",0.13],[20,0,"night",0.26],[0,0,"night",0.26],[5,59,"night",0.26],[6,30,"dawn",0.13],[7,0,"day",0.0]]:
		at_clock(game.model,row[0],row[1])
		var light: Dictionary=game.floor_painter.daylight()
		check(light.phase==row[2] and is_equal_approx(light.alpha,row[3]),"ACC-1520 %02d:%02d is %s %.2f, got %s" % [row[0],row[1],row[2],row[3],light])
	game.queue_free()

func appoint_floor(model) -> int:
	var able: Array=range(model.s.workers.size()).filter(func(i): return Delegation.qualified(model,"floor",i))
	if able.size()<2:
		for i in [0,1]: model.s.workers[i].role="maintenance"
		able=[0,1]
	var error: String=Delegation.appoint(model,"floor",able[0],able[1],500)
	check(Delegation.acting(model,"floor").size()>0,"ACC-1521 lead appointed: "+error)
	return able[0]

func night() -> void:
	var model=Model.new()
	model.start_business(1)
	set_cash(model,60000)
	check(model.start_night()=="Finish the current shift first.","ACC-1521 not mid-shift")
	model.s.minute=model.shift_limit()
	check(model.start_night().begins_with("Appoint a floor lead"),"ACC-1521 needs a lead")
	var lead: int=appoint_floor(model)
	for index in model.s.workers.size(): model.s.workers[index].erase("weekly_availability")
	Wellbeing.ensure(model)
	model.s.workers[lead].wellbeing.fatigue=700
	var shift: int=model.s.business.shift
	var refusal: String=model.start_night()
	check(refusal.is_empty(),"ACC-1521 the night starts: "+refusal)
	if not refusal.is_empty(): return
	check(not model.shift_ended() and model.calendar_snapshot().day==1,"ACC-1521 the same clock runs on")
	var home: int=range(model.s.workers.size()).filter(func(i): return i not in model.s.business.night.crew)[0]
	check(model.s.workers[home].get("night_off",false) and not model.within_worker_calendar(model.s.workers[home]),"ACC-1521 others clock out")
	model.check_every_minute=true
	var resumed=null
	while not model.night_over():
		model.tick()
		if resumed==null and model.s.minute>=900:
			check(model.validate_state(),"ACC-1521 a night save is valid: "+model.state_problem())
			resumed=model.copy_model()
	while not resumed.night_over(): resumed.tick()
	check(resumed.s.cash==model.s.cash and resumed.s.jobs.map(func(job): return job.status)==model.s.jobs.map(func(job): return job.status),"ACC-1521 resumed and uninterrupted nights agree")
	var clock: Dictionary=model.calendar_snapshot()
	check(clock.day==2 and clock.hour==8 and clock.minute==0 and model.shift_ended() and model.s.business.shift==shift,"ACC-1521 ends at 08:00 in the same shift: %s" % clock)
	check(not model.s.workers.any(func(worker): return worker.has("night_off")),"ACC-1521 everyone is back")
	var tired: int=model.s.workers[lead].wellbeing.fatigue
	model.next_business_shift()
	check(model.s.workers[lead].wellbeing.fatigue==tired and not model.s.business.has("night"),"ACC-1521 no free recovery for the night crew")
	var game=await game_scene()
	game.model.start_business(1)
	game.model.s.minute=game.model.shift_limit()
	appoint_floor(game.model)
	game.run_night()
	check(game.running and game.advance_until==game.model.s.business.get("night",{}).get("until",-2),"ACC-1521 the Business button runs the night")
	for frame in 600:
		if not game.running: break
		game._process(0.2)
	check(game.model.night_over() and game.report_text.text.contains("OVERNIGHT HANDOVER"),"ACC-1521 the morning report opens")
	game.queue_free()

func belts() -> void:
	var data=JSON.parse_string(Scenario.template())
	var route: Array=[]
	for x in range(2,9): route.append([x,3])
	data.links=[{"from":[2,3],"to":[8,3],"route":route,"capacity":2,"minutes":60,"buffer":1}]
	var model=Scenario.parse(JSON.stringify(data)).model
	var link: Dictionary=model.s.links[0]
	var job: Dictionary=model.s.jobs[0]
	job.merge({"status":"Automated transfer","transfer_link":0,"transfer_remaining":60,"stage":1,"cell":[2,3]},true)
	model.s.workers[0].cell=[5,2]
	for minute in Model.BELT_NEAR_MISS_MINUTES: model.advance_automated_transfers()
	check(link.has("stop") and model.link_diagnostic(0).begins_with("Stopped"),"ACC-1522 near miss stops the belt")
	var remaining: int=job.transfer_remaining
	model.advance_automated_transfers()
	check(job.status=="Automated transfer" and job.transfer_remaining==remaining,"ACC-1522 the load stays on the stopped belt")
	check(not model.restart_belt(0).is_empty(),"ACC-1522 restart waits for the check")
	model.s.minute+=Model.BELT_CHECK_MINUTES
	check(model.restart_belt(0).is_empty() and not link.has("stop"),"ACC-1522 restart: ")
	var cash: float=model.s.cash
	check(model.fit_belt_guard(0).is_empty() and model.s.cash==cash-Model.BELT_GUARD_COST,"ACC-1522 guard fitted and paid")
	for minute in Model.BELT_NEAR_MISS_MINUTES: model.advance_automated_transfers()
	check(not link.has("stop") and not link.has("exposure"),"ACC-1522 a guarded belt has no near miss")
	check(model.stop_belt(0).is_empty() and model.link_outage_active(link),"ACC-1522 emergency stop")

func heavy() -> void:
	var model=Model.new()
	model.start_business(1)
	var job: Dictionary=model.s.jobs[0]
	var worker: Dictionary=model.s.workers[0]
	var target: Vector2i=model.service_cell(0)
	model.choose_lift(worker,job,target)
	check(not worker.get("heavy",false),"ACC-1523 no workpiece, no change")
	job.workpiece={"kg":80,"cm":60}
	model.choose_lift(worker,job,target)
	check(worker.get("heavy",false),"ACC-1523 80 kg without equipment is heavy")
	worker.merge({"job":0,"station":0,"task":"Carrying","path":[],"cell":[model.receiving_cell().x,model.receiving_cell().y]},true)
	model.s.stations[0].busy=0
	var steps: int=model.path_between(model.receiving_cell(),target).size()
	var minutes: int=0
	while worker.task=="Carrying" and minutes<200:
		model.s.minute+=1
		model.advance_crew()
		minutes+=1
	check(minutes>=2*steps and not worker.has("heavy"),"ACC-1523 half speed: %d minutes for %d steps" % [minutes,steps])
	model.s.fleet={"units":[{"type":"h01","name":"Jack 1","cell":[0,0],"move":-1}]}
	model.choose_lift(worker,job,target)
	check(not worker.get("heavy",false),"ACC-1523 a free pallet jack carries it")
	model.s.erase("fleet")
	model.s.site_items=[{"id":"h07","cell":[0,0],"size":[20,20]}]
	worker.licences=["crane"]
	model.choose_lift(worker,job,target)
	check(not worker.get("heavy",false),"ACC-1523 a crane over both ends carries it")

func feed() -> void:
	var game=await game_scene()
	var model=game.model
	model.start_business(1)
	set_cash(model,60000)
	check(model.feed_machine(0).begins_with("Place a cart"),"ACC-1524 needs a vehicle")
	var placed: String=""
	for y in range(model.site_height()):
		for x in range(model.site_width()):
			if not model.s.has("fleet"): placed=Placement.place(model,"h00",Vector2i(x,y))
	check(model.s.has("fleet"),"ACC-1524 a hand cart is placed: "+placed)
	model.tick()
	var waiting: Array=model.s.jobs.filter(func(job): return job.status in ["Waiting","Assigned"])
	check(not waiting.is_empty(),"ACC-1524 work is on the floor")
	for worker in model.s.workers: worker.incident_absences=[[0,5000]]
	for job in waiting:
		job.status="Waiting"
		job.cell=[model.receiving_cell().x,model.receiving_cell().y]
	for worker in model.s.workers: worker.merge({"job":-1,"station":-1,"task":"Available","path":[]},true)
	for station in model.s.stations: station.busy=-1
	for worker in model.s.workers: worker.erase("incident_absences")
	var index: int=0
	for at in model.s.stations.size():
		if model.s.stations[at].kind==waiting[0].stage: index=at
	var refusal: String=model.feed_machine(index)
	check(refusal.is_empty(),"ACC-1524 request: "+refusal)
	var move: Dictionary=model.s.fleet.moves.back()
	var job: Dictionary=model.s.jobs[move.job]
	check(job.has("vehicle") and model.s.fleet.reserve_endpoints and model.reason(job).begins_with("Waiting for the requested vehicle"),"ACC-1524 batch held and ends reserved")
	for minute in 200:
		if move.status=="Done": break
		model.tick()
	check(move.status=="Done" and not job.has("vehicle"),"ACC-1524 delivered: %s" % move)
	check(move.trail.size()==3 and str(move.trail[1].at).begins_with("on "),"ACC-1524 trail: %s" % [move.get("trail")])
	check(model.validate_state(),"ACC-1524 state valid: "+model.state_problem())
	game.selected_station=index
	game.hud_panels.show_clearance()
	check(game.report_text.text.contains("picked up at receiving"),"ACC-1524 the trail is shown: "+game.report_text.text)
	model.s.stations[index].busy=-1
	for worker in model.s.workers: worker.merge({"job":-1,"station":-1,"task":"Available","path":[]},true)
	var removed: String=model.dismantle_station(index)
	check(not removed.begins_with("Dismantled") or not model.s.fleet.moves.any(func(entry): return entry.to.kind=="station" and int(entry.to.index)>=index),"ACC-1524 removing the machine leaves no load pointing at it: "+removed)
	game.queue_free()

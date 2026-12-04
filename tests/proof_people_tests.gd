extends "res://tests/test_case.gd"
## Build 11B proof (ACC-110): people, handover, roster and scripted-incident behaviour that the acceptance
## text of PX-041, PX-047, AUD-02, MF-027 and the people half of HF-18 / PX-045 describes. Test-only: it
## exercises the shipped models and the real Crew and Shift plan screens and edits no source.

const Model=preload("res://game/sim/simulation.gd")
const FloorPainter=preload("res://game/render/floor_painter.gd")
const PeopleSurface=preload("res://game/ui/people_surface.gd")
const ScenarioIO=preload("res://game/sim/scenario_io.gd")
const ShippingRules=preload("res://game/sim/shipping.gd")
const People=preload("res://game/sim/people.gd")
const Practice=preload("res://game/sim/supervised_practice.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const PlanCompare=preload("res://game/ui/ghost_plan_compare.gd")

func business(rooms: Array=[]) -> Model:
	var model=Model.new()
	model.start_business(1)
	model.s.cap=1
	if not rooms.is_empty():
		model.s.site={"width":Model.W,"height":Model.H,"receiving":[0,5],"rooms":rooms.duplicate(true)}
	return model

func run_until_task(model, worker: int, task: String, limit: int=200) -> bool:
	for i in limit:
		if model.s.workers[worker].task==task and model.s.workers[worker].job>=0: return true
		model.tick()
	return false

func event_texts(model) -> Array:
	return model.s.event_history.map(func(event): return str(event.text))

func has_event(model, text: String) -> bool:
	return event_texts(model).any(func(line): return line.contains(text))

func run() -> void:
	preload("res://game/sim/simulation.gd").check_every_minute=true # HC-43: every simulated minute keeps every state rule
	await roster_board()
	handover_vs_waiting()
	shift_rollover_custody()
	break_room_and_office()
	office_and_packing_on_the_floor()
	training_options_observed()
	scripted_incident_and_ghost()
	if failures.is_empty():
		print("PASS: roster board shows working/available/cover without profiles; handover beats waiting at pickup, processing and shift rollover with stock, work and event trail intact; breaks, office and shift change keep custody; scripted incident replays in Ghost.")
	quit(1 if not failures.is_empty() else 0)

## PX-041: one Crew screen row per worker (status + qualifications) and one Shift plan screen with named
## qualified cover, free workers and available stations for every process. No profile is opened.
func roster_board() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.shell.hide()
	var model=business()
	game.model=model
	game.ghost=model.copy_model()
	check(run_until_task(model,0,"Processing"),"Mara reaches a processing task")
	model.s.workers[1].incident_absences=[[model.s.minute,model.s.minute+60]]
	model.s.workers[2].weekly_availability=[[7195,7200]]  # not on shift now
	People.start_break(model,3)
	model.tick()
	game.open_people()
	var rows: Array[String]=[]
	for index in game.people_roster.item_count: rows.append(game.people_roster.get_item_text(index))
	check(rows.size()==4,"roster lists every crew member in one control")
	check(rows[0].contains("Mara") and rows[0].contains("Processing") and rows[0].contains("Cutting"),"working worker shows status and skills: "+rows[0])
	check(rows[1].contains("Jules") and rows[1].contains("Unavailable"),"absent worker shows unavailable: "+rows[1])
	check(rows[2].contains("Ren") and rows[2].contains("Off shift"),"off-shift worker is distinct: "+rows[2])
	check(rows[3].contains("Sam") and rows[3].contains("Break"),"worker on break is distinct: "+rows[3])
	var distinct: Dictionary={}
	for row in rows: distinct[row.split(" · ")[2]]=true
	check(distinct.size()==4,"four workers show four different statuses at a glance")
	# Make one worker plainly available as well.
	var free_model=business()
	game.model=free_model
	game.ghost=free_model.copy_model()
	game.refresh_people()
	var free_rows: Array[String]=[]
	for index in game.people_roster.item_count: free_rows.append(game.people_roster.get_item_text(index))
	check(free_rows.any(func(row): return row.contains("Available")),"an idle worker reads Available")
	# Station / process cover: names, free counts, stations and gaps on the Shift plan screen.
	game.model=model
	var plan=null
	for child in game.get_children():
		if child.get_script()!=null and str(child.get_script().resource_path).ends_with("shift_plan_ui.gd"): plan=child
	check(plan!=null,"shift plan screen exists")
	if plan!=null:
		plan.open_plan()
		var summary: String=plan.summary.text
		check(summary.contains("Cutting: 2 qualified") and summary.contains("available station"),"plan lists qualified count and stations per process")
		check(summary.contains("coverage gap at"),"plan flags a coverage gap when absences remove cover")
		var cutting: Array[String]=[]
		for index in plan.pickers[0].item_count: cutting.append(plan.pickers[0].get_item_text(index))
		check("Mara" in cutting and "Jules" in cutting and not ("Sam" in cutting),"Cutting cover names exactly the qualified workers")
		var inspection: Array[String]=[]
		for index in plan.pickers[2].item_count: inspection.append(plan.pickers[2].get_item_text(index))
		check("Ren" in inspection and "Sam" in inspection,"Inspection cover names its qualified workers")
		plan.hide()
	game.queue_free()
	await process_frame

## One interruption case: returns what the waiting branch and the handover branch did.
func interrupt_case(task: String, rollover: bool) -> Dictionary:
	var model=business()
	check(run_until_task(model,0,task),"original worker reaches "+task)
	var minute: int=model.s.minute
	var original: Dictionary=model.s.workers[0]
	var station: int=original.station
	if rollover:
		var roster=model.s.workers.map(func(worker): return {"name":worker.name})
		roster[0].weekly_availability=[[480,480+minute+1],[480+minute+60,480+400]]
		roster[1].weekly_availability=[[480+minute+3,480+400]]
		check(model.apply_weekly_roster(roster).is_empty(),"rollover roster applies")
	else:
		original.incident_absences=[[minute+1,minute+61]]
	model.tick()
	check(not model.within_worker_calendar(model.s.workers[0]) and model.station_activity(station)=="Interrupted","original worker is interrupted ("+task+")")
	if rollover:
		check(model.handover_incident(station).begins_with("No available"),"no cover exists before the incoming worker clocks in")
		model.tick()
		model.tick()
	var job_id: int=model.s.workers[0].job
	var snapshot={"stock":model.s.supply.stock.duplicate(true),"lots":model.s.supply.get("lots",[]).duplicate(true),
		"completed":model.s.completed,"job":model.s.jobs[job_id].duplicate(true),"remaining":model.s.workers[0].remaining,
		"station":station,"job_id":job_id,"minute":model.s.minute}
	var waiting=model.copy_model()
	var handed=model.copy_model()
	var message: String=handed.handover_incident(station)
	check(message.begins_with("Owner assigned") and message.contains("Jules") and message.contains("Mara"),"handover names backup and original: "+message)
	return {"waiting":waiting,"handed":handed,"message":message,"before":snapshot}

func handover_vs_waiting():
	for case in [["To pickup",false],["Processing",false],["Processing",true]]:
		var label: String="%s%s" % [case[0]," at shift rollover" if case[1] else " after incident"]
		var result: Dictionary=interrupt_case(case[0],case[1])
		if not result.has("handed"): continue
		var handed=result.handed
		var waiting=result.waiting
		var before: Dictionary=result.before
		var backup: Dictionary=handed.s.workers[1]
		var original: Dictionary=handed.s.workers[0]
		# Assignments, stock and completed work are preserved by the handover itself.
		check(handed.s.stations[before.station].busy==1 and backup.job==before.job_id and backup.station==before.station,"%s: backup owns the same order and machine" % label)
		check(original.job==-1 and original.station==-1 and original.remaining==0,"%s: original releases the assignment" % label)
		check(handed.s.supply.stock==before.stock and handed.s.supply.get("lots",[])==before.lots,"%s: stock unchanged by handover" % label)
		check(handed.s.completed==before.completed and handed.s.jobs[before.job_id].id==before.job.id and handed.s.jobs[before.job_id].stage==before.job.stage,"%s: completed work and order stage unchanged" % label)
		if case[0]=="Processing":
			check(backup.remaining==before.remaining and backup.task=="Resuming","%s: backup resumes the remaining %dm, not a restart" % [label,before.remaining])
		else:
			check(backup.task=="To pickup" and backup.remaining==0,"%s: backup walks to the same pickup" % label)
		check(handed.validate_state() and waiting.validate_state(),"%s: both branches stay valid" % label)
		# Event trail records the choice (actor, covered worker, order) and the reason precedes it.
		var trail: Array=event_texts(handed)
		var reason_at: int=-1
		var choice_at: int=-1
		for index in trail.size():
			if trail[index].contains("unavailable after a scripted incident") or trail[index].contains("clocked out"): reason_at=index
			if trail[index].begins_with("Owner assigned Jules to cover Mara on order 01"): choice_at=index
		check(reason_at>=0 and choice_at>reason_at,"%s: event log shows reason then the owner's handover" % label)
		check(handed.s.jobs[before.job_id].trace.any(func(line): return str(line).contains("Owner assigned Jules")),"%s: order trace records the handover" % label)
		check(not has_event(waiting,"Owner assigned"),"%s: waiting branch has no handover entry" % label)
		# Compare outcomes thirty minutes on: trained cover moves the order forward, waiting does not.
		for tick in 30:
			handed.tick()
			waiting.tick()
		var stage_handed: int=int(handed.s.jobs[before.job_id].stage)
		var stage_waiting: int=int(waiting.s.jobs[before.job_id].stage)
		check(stage_handed>stage_waiting,"%s: handover advanced the order past waiting (stage %d vs %d)" % [label,stage_handed,stage_waiting])
		check(int(handed.s.stations[before.station].worked)>int(waiting.s.stations[before.station].worked),"%s: machine produced more under handover" % label)
		check(handed.validate_state() and waiting.validate_state(),"%s: branches valid after 30 minutes" % label)
	# The waiting worker resumes the same work when they return: nothing was lost.
	var model=business()
	run_until_task(model,0,"Processing")
	var minute: int=model.s.minute
	var remaining: int=model.s.workers[0].remaining
	model.s.workers[0].incident_absences=[[minute+1,minute+11]]
	for tick in 12: model.tick()
	var mara: Dictionary=model.s.workers[0]
	check(mara.job==0 and mara.station==0 and mara.remaining<=remaining,"waiting keeps the original assignment and progress")
	check(has_event(model,"Mara has returned after a scripted incident"),"return is logged")

## HF-18 shift change preserves load, workpiece, machine and recovery owner at carry and processing.
func shift_rollover_custody() -> void:
	for task in ["Carrying","Processing"]:
		var model=business()
		check(run_until_task(model,0,task),"reach "+task)
		var minute: int=model.s.minute
		var roster=model.s.workers.map(func(worker): return {"name":worker.name})
		roster[0].weekly_availability=[[480,480+minute+1]]
		roster[1].weekly_availability=[[480+minute+3,480+400]]
		check(model.apply_weekly_roster(roster).is_empty(),"roster applies")
		var cell: Array=model.s.workers[0].cell.duplicate()
		var job_cell: Array=model.s.jobs[0].cell.duplicate()
		var remaining: int=model.s.workers[0].remaining
		model.tick()
		model.tick()
		var mara: Dictionary=model.s.workers[0]
		check(mara.job==0 and mara.station==0 and mara.task==task and model.s.stations[0].busy==0,"%s: clock-out keeps load, order, machine and owner" % task)
		check(mara.remaining==remaining and mara.cell==cell,"%s: progress and position frozen while off shift" % task)
		check(model.s.jobs[0].cell==job_cell or task=="Carrying","%s: workpiece stays where it was" % task)
		check(model.handover_incident(0).begins_with("No available") or model.s.minute>=minute+3,"%s: no cover before incoming crew" % task)
		model.tick()
		var outcome: String=model.handover_incident(0)
		check(outcome.begins_with("Owner assigned"),"%s: incoming crew can take over: %s" % [task,outcome])
		var backup: Dictionary=model.s.workers[1]
		check(model.s.stations[0].busy==1 and backup.job==0 and model.s.jobs[0].id==0,"%s: recovery owner is the incoming worker" % task)
		if task=="Carrying":
			check(model.s.jobs[0].cell==cell,"carried workpiece is returned to where the original left it")
		check(model.validate_state(),"%s: state valid after takeover" % task)

## HF-18 breaks and office: walk to the break room, rest, return to work; office duty is done in the office.
func break_room_and_office() -> void:
	var rest=[{"name":"Rest area","bounds":[0,0,2,2],"capacity":2,"access":"qualified","purpose":"break"}]
	var model=business(rest)
	model.s.workers[1].incident_absences=[[0,300]]  # Mara is the only cutter and returns to the order.
	check(model.validate_state(),"break room layout is valid")
	var start: Array=model.s.workers[0].cell.duplicate()
	check(People.start_break(model,0).contains("paid break"),"break starts")
	var seen_walk=false
	var reached=false
	var in_room_cell=[]
	for tick in 14:
		model.tick()
		var worker: Dictionary=model.s.workers[0]
		if worker.task=="To break room": seen_walk=true
		if worker.task=="Break room" and not reached:
			reached=true
			in_room_cell=worker.cell.duplicate()
	check(seen_walk and reached,"worker walks to the break room and rests")
	check(in_room_cell!=start and in_room_cell[0]<=1 and in_room_cell[1]<=1,"rest happens inside the break room tiles")
	check(has_event(model,"Mara reached the break room"),"arrival is logged")
	check(not has_event(model,"Mara began a scheduled"),"paid ad-hoc break uses break_until")
	check(model.s.workers[0].task!="Break room" and not People.status(model,model.s.workers[0]).contains("Break"),"break ends and status clears")
	check(model.s.workers[0].job<0 or model.s.workers[0].task!="Break room","worker no longer resting")
	var picked=false
	for tick in 60:
		model.tick()
		if model.s.workers[0].job>=0:
			picked=true
			break
	check(picked,"worker returns from the break room to work")
	# Office: purchasing happens only after the lead has walked to the office tiles.
	var office=[{"name":"Office","bounds":[10,0,2,2],"capacity":2,"access":"qualified","purpose":"office"}]
	var model2=business(office)
	model2.s.business.lead=0
	model2.s.business.purchase_limit=800
	for kind in 3: set_stock(model2,kind,0)
	var walked=false
	var bought_before_arrival=false
	var arrived=false
	for tick in 30:
		model2.tick()
		var lead: Dictionary=model2.s.workers[0]
		if lead.task=="To purchasing office": walked=true
		var decision: String=str(model2.s.business.get("lead_decision",""))
		var in_office: bool=lead.cell[0]>=10 and lead.cell[0]<=11 and lead.cell[1]<=1
		if in_office: arrived=true
		if not decision.is_empty() and not in_office: bought_before_arrival=true
	check(walked and arrived,"lead walks to the office")
	check(not bought_before_arrival and str(model2.s.business.get("lead_decision","")).contains("ordered"),"office purchasing happens in the office, after arrival")
	# Same clock: the HUD clock reads the model clock that drives rosters, payroll and incidents.
	var snapshot: Dictionary=model2.calendar_snapshot()
	check(snapshot.hour==8 and snapshot.minute==30,"calendar snapshot follows the single model clock (30 ticks after 08:00)")

## PX-045 mechanics only: observed impact of paid training vs supervised practice vs deferral.
## Kept as evidence for the follow-up; the pre-choice comparison display is not proven here.
func training_options_observed() -> void:
	var base=business()
	base.s.cap=2
	for tick in 5: base.tick()
	var trained=base.copy_model()
	var practised=base.copy_model()
	var deferred=base.copy_model()
	var cash: float=base.s.cash
	check(trained.train(3).begins_with("Training started") and trained.s.cash==cash-300,"paid course costs $300 up front")
	check(practised.mentor_worker(3).contains("practice") and practised.s.cash==cash,"supervised practice has no course fee")
	for tick in 40:
		trained.tick()
		practised.tick()
		deferred.tick()
	check(0 in trained.s.workers[3].skills,"course qualifies in 30 minutes")
	check(Practice.ready(practised.s.workers[3]) and not (0 in practised.s.workers[3].skills),"practice ends ready for sign-off, not yet qualified")
	check(not (0 in deferred.s.workers[3].skills) and deferred.s.cash>=trained.s.cash,"deferral keeps cash and gains no qualification")

func scripted_incident_and_ghost() -> void:
	var model=business()
	model.s.cap=2
	var zone=[[5,6],[6,6]]
	check(Safety.configure(model,[{"station":0,"minute":10,"hazard":"Spill","control_minutes":8,"zone":zone}]).is_empty(),"incident authored with time, area, controls")
	check(model.validate_state(),"authored state validates")
	var ghost=model.copy_model()
	check(ghost.s.safety_incidents==model.s.safety_incidents,"Ghost starts with the identical incident script")
	var bad=Safety.configure(business(),[{"station":0,"minute":10,"hazard":"Spill","control_minutes":0}])
	check(not bad.is_empty(),"incident without recovery conditions is rejected")
	var absent=model.s.workers
	absent[0].incident_absences=[[9,30]]
	absent[1].incident_absences=[[9,30]]
	ghost.s.workers[0].incident_absences=[[9,30]]
	ghost.s.workers[1].incident_absences=[[9,30]]
	for tick in 9:
		model.tick()
		ghost.tick()
	check(Safety.restricted_tiles(model.s).is_empty(),"area open before the trigger")
	model.tick()
	ghost.tick()
	var restricted: Dictionary=Safety.restricted_tiles(model.s)
	check(restricted.has(Vector2i(5,6)) and restricted.has(Vector2i(6,6)),"area restricted at the trigger minute")
	check(Safety.restricted_tiles(ghost.s)==restricted and model.s.minute==ghost.s.minute,"Ghost replay restricts the same area at the same minute")
	check(model.station_outage_active(model.s.stations[0]),"affected station is held")
	check(model.close_safety_incident(0,"Guard checked").contains("Controls are being checked"),"recovery waits for the control time")
	for tick in 8: model.tick()
	check(model.close_safety_incident(0,"Guard checked").begins_with("A qualified worker"),"recovery needs qualified cover (both cutters absent)")
	for tick in 12: model.tick()
	var closed: String=model.close_safety_incident(0,"Guard checked and area dry")
	check(closed.contains("verified controls") and (closed.contains("Mara") or closed.contains("Jules")),"qualified worker verifies controls: "+closed)
	check(Safety.restricted_tiles(model.s).is_empty() and not model.station_outage_active(model.s.stations[0]),"area and machine recover after verification")
	check(model.s.safety_incidents[0].has("reviewer") and has_event(model,"verified controls"),"reviewer and evidence recorded")
	# Replay through the Ghost plan comparison from the same starting event.
	var start=business()
	start.s.cap=2
	Safety.configure(start,[{"station":0,"minute":10,"hazard":"Near miss","control_minutes":5,"zone":zone}])
	var alt=start.copy_model()
	alt.s.cap=3
	var compared=PlanCompare.compare(start,[{"name":"Keep cap","model":start.copy_model()},{"name":"Cap three","model":alt}],20)
	check(not compared.has("error") and compared.plans.size()==2,"Ghost compares plans through the incident")
	if not compared.has("error"):
		for row in compared.plans: check(row.start_state.safety_incidents==start.s.safety_incidents,"%s starts from the same incident" % row.name)
		check(not compared.plans[0].changes.any(func(line): return str(line).contains("Safety incidents")),"incident script is common, not a difference")
		var replay=PlanCompare.replay(SaveValidation.normalize(JSON.parse_string(JSON.stringify(compared))))
		check(not replay.has("error") and replay.plans[0].metrics==compared.plans[0].metrics,"replay from export reproduces the incident run")

## HC-20: in one run, the lead's walk to the office and the dock handler's packing duty each show their own
## floor marker, and the handover describes each the way the marker shows it.
func office_and_packing_on_the_floor() -> void:
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/two-loads-staffed-loading.json"))
	data.site.rooms=[{"name":"Office","bounds":[10,0,2,2],"capacity":2,"access":"qualified","purpose":"office"}]
	var parsed: Dictionary=ScenarioIO.parse(JSON.stringify(data))
	check(parsed.has("model"),"the staffed-loading site takes an office: "+str(parsed.get("error","")))
	if not parsed.has("model"): return
	var model=parsed.model
	model.s.business.lead=0
	model.s.business.purchase_limit=5000
	model.tick()
	var lead: Dictionary=model.s.workers[0]
	check(lead.task=="To purchasing office" and FloorPainter.status_for(model,lead)=="OFFICE" and PeopleSurface.duty_for(model,lead)=="walking to the office for purchasing","the lead's office walk shows OFFICE on the floor and in the handover")
	# Later in the same run, an order is packed at dispatch as a carrier is due.
	while model.s.minute<35: model.tick()
	var order: Dictionary=model.s.jobs[1]
	var dispatch_point: Vector2i=model.dispatch_cell()
	order.status="Ready to dispatch"
	order.cell=[dispatch_point.x,dispatch_point.y]
	order.packed_at=model.s.minute
	ShippingRules.advance(model)
	check(model.s.shipping.has("dock_handler"),"a packed order calls a dock handler")
	if not model.s.shipping.has("dock_handler"): return
	var handler: Dictionary=model.s.workers[model.s.shipping.dock_handler]
	check(FloorPainter.status_for(model,handler)=="DOCK" and PeopleSurface.duty_for(model,handler)=="packing and loading at the dispatch dock","the dock handler shows DOCK on the floor and packing in the handover")
	check(model.s.shipping.dock_handler!=0 or lead.task!="To purchasing office","office and packing duties are two people at once")

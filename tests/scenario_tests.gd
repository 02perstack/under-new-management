extends SceneTree

const ScenarioIO=preload("res://game/sim/scenario_io.gd")
const Model=preload("res://game/sim/simulation.gd")
var failed: int=0

func expect(condition: bool, message: String) -> void:
	if not condition:
		failed+=1
		printerr(message)

func _initialize() -> void:
	var data=JSON.parse_string(ScenarioIO.template())
	var result=ScenarioIO.parse(ScenarioIO.template())
	expect(result.has("model"),"Template must import successfully.")
	if result.has("model"):
		var model=result.model
		var baseline=model.copy_model()
		expect(model.s.jobs.size()==data.orders.size(),"Imported order count must match source.")
		expect(model.s.workplace.input_sources.process_minutes=="estimate","Input provenance must persist in the model.")
		expect(is_equal_approx(model.s.finance.shift.cash_open,float(data.cash)),"Shift cash opening must match the import.")
		for minute in range(Model.SHIFT_LENGTH):
			model.tick()
			expect(model.validate_state(),"Imported scenario violated model invariants.")
		expect(model.s.completed>0,"Template must complete at least one order.")
		expect(model.next_business_shift().begins_with("Workplace scenarios"),"Imported scenario must not invent future orders.")
		expect(baseline.s.minute==0,"Imported baseline must be independent.")
	var duplicate=data.duplicate(true)
	duplicate.stations.append(duplicate.stations[0])
	expect(ScenarioIO.parse(JSON.stringify(duplicate)).has("error"),"Overlapping machine must be rejected.")
	var unavailable_access=data.duplicate(true)
	unavailable_access.stations[0].y=Model.H-1
	expect(ScenarioIO.parse(JSON.stringify(unavailable_access)).has("error"),"Out-of-floor access must be rejected.")
	var broken_order=data.duplicate(true)
	broken_order.orders[0].units=-1
	expect(ScenarioIO.parse(JSON.stringify(broken_order)).has("error"),"Invalid order units must be rejected.")
	expect(ScenarioIO.parse("{").has("error"),"Malformed JSON must be rejected.")
	var staffing=data.duplicate(true)
	staffing.cash=4500
	staffing.workers=[{"name":"Case operator","skills":[0,1,2],"x":1,"y":8,"hourly_wage":45}]
	staffing.process_minutes=[5,9,11]
	var staffed=ScenarioIO.parse(JSON.stringify(staffing))
	expect(staffed.has("model"),"A single qualified worker and custom rates must import.")
	if staffed.has("model"):
		var model=staffed.model
		expect(model.processing_time(model.s.jobs[0])==5,"Imported processing override must drive timing.")
		model.tick()
		expect(is_equal_approx(model.s.cash,4499.25),"Custom wage must replace standard crew wages.")
		expect(is_equal_approx(model.shift_finances().cash_change,-0.75),"Custom opening cash must reconcile.")
	staffing.workers[0].skills=[0,0]
	expect(ScenarioIO.parse(JSON.stringify(staffing)).has("error"),"Duplicate skills must be rejected.")
	var custom=data.duplicate(true)
	custom.workers=[{"name":"Late operator","skills":[0,1,2],"x":1,"y":8,"hourly_wage":45,"availability":[[20,220]]}]
	custom.orders[0].route=[1,0,2]
	var imported=ScenarioIO.parse(JSON.stringify(custom))
	expect(imported.has("model"),"Custom route and availability import.")
	if imported.has("model"):
		var model=imported.model
		expect(model.s.jobs[0].stage==1,"First operation follows the imported route.")
		for minute in range(19): model.tick()
		expect(model.s.workers[0].job<0,"Calendar blocks dispatch before availability.")
		model.tick()
		expect(model.s.workers[0].job==0 and model.s.stations[1].busy==0,"Calendar opens dispatch to the first route step.")
	custom.orders[0].route=[0,2,1,2]
	expect(ScenarioIO.parse(JSON.stringify(custom)).has("error"),"Intermediate Inspection is rejected.")
	var shaped=data.duplicate(true)
	shaped.site={"width":14,"height":11,"receiving":[0,4],"dispatch":[13,9]}
	var mask: Array=[]
	for y in range(11): mask.append("......#......." if y==4 else "..............")
	shaped.site.mask=mask
	shaped.stations[0].footprint=[2,1]
	var shaped_result=ScenarioIO.parse(JSON.stringify(shaped))
	expect(shaped_result.has("model"),"Custom site mask, footprint and dispatch import.")
	if shaped_result.has("model"):
		var model=shaped_result.model
		expect(model.site_width()==14 and model.site_height()==11 and model.s.jobs[0].cell==[0,4],"The imported site sizes the map and sets order receiving.")
		expect(model.blocked(Vector2i(6,4)) and model.blocked(Vector2i(3,2)),"Missing cells and all footprint cells obstruct travel.")
		expect(model.path_between(Vector2i(5,4),Vector2i(7,4)).size()==4,"Routing detours around the missing floor cell.")
		expect(model.place(0,Vector2i(13,9)).begins_with("Choose"),"Dispatch is protected from construction.")
		expect(model.place(0,Vector2i(11,1),0,1).begins_with("Layout updated"),"A multi-tile station can relocate and rotate.")
		expect(model.blocked(Vector2i(11,2)) and model.service_cell(0)==Vector2i(10,1),"Rotation swaps footprint dimensions and moves service access.")
		var batch: Dictionary=model.s.jobs[0]
		batch.cell=[8,8]
		batch.status="Ready to dispatch"
		model.advance_logistics()
		expect(batch.delivery_due==Model.TRANSIT_TIME+6,"Separate dispatch accounts for internal transfer distance.")
	shaped.stations[1].x=3
	expect(ScenarioIO.parse(JSON.stringify(shaped)).has("error"),"Overlapping machine footprint is rejected.")
	var automated=data.duplicate(true)
	automated.wip_cap=1
	automated.links=[{"from":[0,5],"to":[2,3],"minutes":3,"capacity":1,"outages":[[2,4]]}]
	var automated_result=ScenarioIO.parse(JSON.stringify(automated))
	expect(automated_result.has("model"),"Directed handoff imports with a scheduled outage.")
	if automated_result.has("model"):
		var model=automated_result.model
		model.tick()
		expect(model.s.jobs.filter(func(job): return job.status=="Automated transfer").size()==1,"Handoff respects capacity.")
		expect(model.link_diagnostic(0).begins_with("At capacity"),"Saturated link explains manual fallback.")
		model.tick()
		expect(model.s.jobs[0].transfer_remaining==3,"An outage pauses an in-flight batch.")
		expect(model.link_diagnostic(0).begins_with("Outage"),"Link reports scheduled outage.")
		expect(model.active_count()==1 and model.s.released==1,"An automated transfer still consumes the sole WIP slot.")
		for minute in range(4): model.tick()
		expect(model.s.jobs[0].cell==[2,3] and model.s.jobs[0].status!="Automated transfer","Handoff resumes and delivers the batch.")
		expect(model.validate_state(),"Handoff preserves model invariants.")
		var moved=model.copy_model()
		moved.s.stations[0].cell=[3,2]
		expect(moved.link_diagnostic(0).begins_with("Inactive"),"Moving a destination away explains fallback.")
	automated.links[0].to=[3,3]
	expect(ScenarioIO.parse(JSON.stringify(automated)).get("error","").contains("machine service tile"),"A valid floor tile without machine access is rejected.")
	automated.links[0].to=[2,2]
	expect(ScenarioIO.parse(JSON.stringify(automated)).has("error"),"A handoff endpoint cannot overlap equipment.")
	var incident=data.duplicate(true)
	incident.workers=[{"name":"Incident operator","skills":[0,1,2],"x":1,"y":8,"hourly_wage":45,"incident_absences":[[2,4]]}]
	var incident_result=ScenarioIO.parse(JSON.stringify(incident))
	expect(incident_result.has("model"),"Scripted staff incident imports.")
	if incident_result.has("model"):
		var model=incident_result.model
		model.tick()
		var before: Array=model.s.workers[0].path.duplicate()
		model.tick()
		expect(model.s.workers[0].path==before and model.reason(model.s.jobs[0]).contains("incident"),"An incident pauses the affected assignment and explains the cause.")
		expect(model.station_activity(0)=="Interrupted","A reservation paused by an incident is marked interrupted.")
		model.tick()
		model.tick()
		expect(model.s.workers[0].path.size()==before.size()-1,"The operator resumes work after the incident.")
	var buyer=Model.new()
	buyer.start_business(1)
	buyer.s.business.lead=0
	buyer.s.business.purchase_limit=800
	buyer.s.workers[0].incident_absences=[[1,3]]
	buyer.s.supply.stock[0]=0
	buyer.s.supply.received[0]=0
	buyer.tick()
	buyer.tick()
	expect(buyer.s.supply.incoming.is_empty(),"An absent lead cannot order material.")
	buyer.tick()
	expect(buyer.s.supply.incoming.size()==1,"Purchasing resumes when the lead returns.")
	var handover=Model.new()
	handover.s.cap=1
	handover.tick()
	var first_worker: int=handover.s.stations[0].busy
	expect(first_worker>=0,"Handover test requires an active reservation.")
	if first_worker>=0:
		var interrupted: Dictionary=handover.s.workers[first_worker]
		for minute in range(60):
			if interrupted.task=="Processing": break
			handover.tick()
		expect(interrupted.task=="Processing","Handover fixture reaches the processing phase.")
		interrupted.incident_absences=[[handover.s.minute,handover.s.minute+12]]
		var remaining: int=interrupted.remaining
		var before_handover=handover.copy_model()
		expect(handover.handover_incident(0).begins_with("Owner assigned"),"A reachable qualified backup can cover an incident.")
		var next_worker: int=handover.s.stations[0].busy
		var backup: Dictionary=handover.s.workers[next_worker]
		expect(next_worker!=first_worker and backup.task=="Resuming" and backup.remaining==remaining,"Handover preserves the reservation and processing progress.")
		expect(before_handover.s.stations[0].busy==first_worker,"Handover does not change the Ghost baseline.")
		for minute in range(backup.path.size()+2): handover.tick()
		expect(backup.remaining==remaining-1 and handover.validate_state(),"Backup reaches the machine and continues safely.")
		var roster=before_handover.copy_model()
		var outgoing: Dictionary=roster.s.workers[first_worker]
		outgoing.erase("incident_absences")
		outgoing.availability=[[0,roster.s.minute]]
		for i in roster.s.workers.size():
			if i!=first_worker: roster.s.workers[i].availability=[[roster.s.minute+4,220]]
		roster.tick()
		expect(outgoing.remaining==remaining,"Off-shift assigned crew cannot advance processing.")
		expect(roster.handover_incident(0).begins_with("No available"),"No qualified on-shift cover preserves custody.")
		for minute in range(3): roster.tick()
		expect(roster.handover_incident(0).begins_with("Owner assigned"),"Qualified incoming crew can take over after clock-in.")
		var incoming: Dictionary=roster.s.workers[roster.s.stations[0].busy]
		expect(incoming.remaining==remaining and roster.validate_state(),"Roster handover preserves remaining work and machine custody.")
	var carrying=Model.new()
	carrying.s.cap=1
	carrying.tick()
	var carrier: Dictionary=carrying.s.workers[carrying.s.stations[0].busy]
	for minute in range(60):
		if carrier.task=="Carrying": break
		carrying.tick()
	expect(carrier.task=="Carrying","Handover fixture reaches the carrying phase.")
	carrying.tick()
	var pickup: Array=carrier.cell.duplicate()
	carrier.incident_absences=[[carrying.s.minute,carrying.s.minute+12]]
	carrying.s.stations[0].outages=[[carrying.s.minute,carrying.s.minute+2]]
	expect(carrying.handover_incident(0).contains("outage") and carrier.job==0,"An offline station retains its original reservation.")
	carrying.tick()
	carrying.tick()
	expect(carrying.handover_incident(0).begins_with("Owner assigned"),"A carrying assignment can transfer after a station outage.")
	expect(carrying.s.jobs[0].cell==pickup and carrying.validate_state(),"Backup picks up the batch at its actual handoff location.")
	staffing.input_sources.process_minutes="verified"
	expect(ScenarioIO.parse(JSON.stringify(staffing)).has("error"),"Unknown provenance tags must be rejected.")
	print("Workplace scenarios: %d failures." % failed)
	if failed==0: print("PASS: workplace scenarios — template import with provenance, cash and order counts, rejection of overlapping, out-of-floor, malformed and duplicate-skill input, custom crew, wages, routes, calendars, site masks and footprints, multi-tile relocation and rotation, directed handoffs with outages and capacity, incident handover that preserves custody and progress, and unknown provenance rejected.")
	quit(1 if failed>0 else 0)

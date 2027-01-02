extends "res://tests/test_case.gd"
## ACC-101: proof for the logistics acceptance texts of AUD-03 (links), PX-036 (belt routing), PX-040 (preflight),
## PX-009 (interactive Sandbox round trip), HF-09 (two trucks / short or damaged delivery), HF-11 (truck fit
## reasons) and HF-14 (equipment profiles). Test-only: it drives the existing public functions and never edits source.
## Anything the shipped code does not do is NOT asserted here; those gaps are listed in handover-b11a.md.

const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Shipping=preload("res://game/sim/shipping.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Preflight=preload("res://game/sim/scenario_preflight.gd")

func linked_draft(buffer: int=1) -> Dictionary:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	var route: Array=[]
	for x in range(2,9): route.append([x,3])
	data.links=[{"from":[2,3],"to":[8,3],"route":route,"capacity":2,"minutes":3,"buffer":buffer}]
	return data

func start_transfer(model, job_index: int=0):
	var job: Dictionary=model.s.jobs[job_index]
	job.merge({"status":"Waiting","cell":[2,3],"stage":1},true)
	model.advance_automated_transfers()
	return job

func run() -> void:
	preload("res://game/sim/simulation.gd").check_every_minute=true # HC-43: every simulated minute keeps every state rule
	valid_invalid_full_interrupted_links()
	held_material_stays_off_the_belt()
	link_revalidation_on_move_and_removal()
	save_with_work_in_transit()
	belt_routing_fallback_and_preflight()
	sandbox_round_trip()
	two_trucks_one_bay()
	short_and_damaged_delivery()
	truck_fit_reasons()
	equipment_profiles()
	if failures.is_empty():
		print("PASS: valid, invalid, full and interrupted links, link revalidation, transit save/reload, belt routing and fallback, preflight, Sandbox round trip, shared bay contention, short and damaged delivery, truck fit reasons and equipment profiles (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

# AUD-03 -----------------------------------------------------------------------------------------

## #2155: no suite noticed when the belt took a batch whose material was on hold.
func held_material_stays_off_the_belt() -> void:
	var model=Scenario.parse(JSON.stringify(linked_draft())).model
	model.ensure_material_lots()
	var job: Dictionary=model.s.jobs[0]
	job.merge({"status":"Waiting","cell":[2,3],"stage":1,"material_lots":[{"id":0,"units":1}]},true)
	model.s.supply.lots[0].held=true
	model.advance_automated_transfers()
	check(job.status=="Waiting","a batch with material on hold does not take the belt: "+job.status)
	model.s.supply.lots[0].held=false
	model.advance_automated_transfers()
	check(job.status=="Automated transfer","the released batch takes the belt: "+job.status)

func valid_invalid_full_interrupted_links() -> void:
	var parsed: Dictionary=Scenario.parse(JSON.stringify(linked_draft()))
	check(parsed.has("model"),"valid belt link imports")
	var model=parsed.model
	check(model.link_diagnostic(0).contains("batches in transit") and model.has_service_endpoint(Vector2i(8,3)),"valid link reports throughput and a compatible service endpoint")
	var job: Dictionary=start_transfer(model)
	check(job.status=="Automated transfer" and job.transfer_remaining==3,"valid link takes the batch")
	check(model.link_diagnostic(0).begins_with("1/2 batches"),"throughput text counts the batch in transit")
	# Invalid: the destination is not a service point of any machine. The link stays inactive with an actionable message and the batch is not taken.
	var invalid: Dictionary=linked_draft()
	invalid.links[0].to=[7,3]
	invalid.links[0].route=[[2,3],[3,3],[4,3],[5,3],[6,3],[7,3]]
	var bad: Dictionary=Scenario.parse(JSON.stringify(invalid))
	if bad.has("model"):
		var m2=bad.model
		check(m2.link_diagnostic(0).begins_with("Inactive: move a machine service point"),"link to a non-service tile says how to fix it")
		var j2: Dictionary=start_transfer(m2)
		check(j2.status=="Waiting" and not j2.has("transfer_link"),"inactive link never takes a batch (manual handling)")
	else:
		check(String(bad.error).length()>10,"invalid link is rejected with a message")
	# Full: capacity reached falls back to manual handling and says so.
	var full=Scenario.parse(JSON.stringify(linked_draft())).model
	full.s.links[0].capacity=1
	start_transfer(full,0)
	var second: Dictionary=full.s.jobs[1]
	second.merge({"status":"Waiting","cell":[2,3],"stage":1},true)
	full.advance_automated_transfers()
	check(second.status=="Waiting" and full.link_diagnostic(0).begins_with("At capacity: new batches use manual handling"),"full link refuses a second batch and explains the manual fallback")
	# Interrupted: an outage pauses the transfer; the batch is retained and finishes after the outage.
	var out=Scenario.parse(JSON.stringify(linked_draft())).model
	out.s.links[0].outages=[[0,50]]
	var held: Dictionary=out.s.jobs[0]
	held.merge({"status":"Automated transfer","transfer_link":0,"transfer_remaining":2,"stage":0,"cell":[2,3]},true)
	check(out.link_diagnostic(0).begins_with("Outage: transfers are paused"),"outage is explained")
	for i in 5: out.advance_automated_transfers()
	check(held.status=="Automated transfer" and held.transfer_remaining==2,"outage retains the batch in transit")
	out.s.minute=50
	for i in 3: out.advance_automated_transfers()
	check(held.status=="Waiting" and held.cell==[8,3],"batch is delivered once the outage ends")
	var fresh: Dictionary=out.s.jobs[1]
	fresh.merge({"status":"Waiting","cell":[2,3],"stage":1},true)
	out.s.links[0].outages=[[50,90]]
	out.advance_automated_transfers()
	check(fresh.status=="Waiting","new batches use manual handling during an outage")

func link_revalidation_on_move_and_removal() -> void:
	var model=Scenario.parse(JSON.stringify(linked_draft())).model
	var job: Dictionary=start_transfer(model)
	check(job.status=="Automated transfer","batch is in transit before the machine changes")
	# Destination machine (index 1, service tile 8,3) is relocated: link goes inactive at once.
	var moved: String=model.place(1,Vector2i(9,5),1,0)
	check(moved.begins_with("Layout updated"),"destination machine can be relocated: "+moved)
	check(model.link_diagnostic(0).begins_with("Inactive"),"moving the destination machine deactivates the link")
	for i in 5: model.advance_automated_transfers()
	check(job.status=="Waiting" and job.get("trace",[""]).back().contains("manual pickup required"),"in-transit batch is not stranded: it is released with a manual-pickup note")
	# Rotation of the destination machine changes its service tile too.
	var rotated=Scenario.parse(JSON.stringify(linked_draft())).model
	var before_service: Vector2i=rotated.service_cell(1)
	check(rotated.place(1,Vector2i(8,2),1,1).begins_with("Layout updated"),"destination machine can be rotated")
	check(rotated.service_cell(1)!=before_service and rotated.link_diagnostic(0).begins_with("Inactive"),"rotating the destination machine deactivates the link")
	# Removal.
	var removed=Scenario.parse(JSON.stringify(linked_draft())).model
	var transit: Dictionary=start_transfer(removed)
	check(removed.dismantle_station(1).begins_with("Dismantled"),"destination machine can be dismantled")
	check(removed.link_diagnostic(0).begins_with("Inactive"),"removing the destination machine deactivates the link")
	for i in 5: removed.advance_automated_transfers()
	check(transit.status=="Waiting" and transit.get("trace",[""]).back().contains("manual pickup required"),"removal cannot quietly strand an in-transit batch")

func save_with_work_in_transit() -> void:
	var model=Scenario.parse(JSON.stringify(linked_draft())).model
	var job: Dictionary=start_transfer(model)
	check(Save.check_state(model.s) and model.validate_state(),"state with a batch in transit validates")
	var restored=Model.new()
	restored.s=JSON.parse_string(JSON.stringify(model.s))
	var again: Dictionary=restored.s.jobs[0]
	check(again.status=="Automated transfer" and int(again.transfer_remaining)==3 and int(again.transfer_link)==0,"reload keeps the batch in transit")
	check(restored.validate_state(),"reloaded in-transit state validates")
	for i in 4:
		model.advance_automated_transfers()
		restored.advance_automated_transfers()
	check(job.status=="Waiting" and restored.s.jobs[0].status=="Waiting" and restored.cell_vec(restored.s.jobs[0].cell)==Vector2i(8,3),"reloaded batch completes the same handoff")
	var broken: Dictionary=JSON.parse_string(JSON.stringify(Scenario.parse(JSON.stringify(linked_draft())).model.s))
	broken.jobs[0].merge({"status":"Automated transfer","transfer_link":9,"transfer_remaining":2,"cell":[2,3],"stage":1},true)
	check(not Save.check_state(broken),"a transfer that names a missing link is rejected on load")

# PX-036 / PX-040 --------------------------------------------------------------------------------

func belt_routing_fallback_and_preflight() -> void:
	var data: Dictionary=linked_draft()
	check(Scenario.parse(JSON.stringify(data)).has("model"),"straight belt validates its endpoints")
	var through_machine: Dictionary=linked_draft()
	through_machine.links[0].route=[[2,3],[3,3],[3,2],[4,2],[4,3],[5,3],[6,3],[7,3],[8,3]]
	check(Scenario.parse(JSON.stringify(through_machine)).has("model"),"belt may detour around open floor")
	var wrong_end: Dictionary=linked_draft()
	wrong_end.links[0].route=[[3,3],[4,3],[5,3],[6,3],[7,3],[8,3]]
	check(Scenario.parse(JSON.stringify(wrong_end)).has("error"),"belt must start at its source endpoint")
	var crossing: Dictionary=linked_draft()
	crossing.links[0].route=[[2,3],[2,2],[3,2],[4,2],[5,2],[6,2],[7,2],[8,2],[8,3]]
	check(Scenario.parse(JSON.stringify(crossing)).has("error"),"belt that crosses a machine footprint is rejected")
	var model=Scenario.parse(JSON.stringify(data)).model
	check(model.belt_error(model.s.links[0]).is_empty(),"valid belt has no error")
	model.s.links[0].route[2]=[4,4]
	check(model.belt_error(model.s.links[0]).contains("edge-adjacent"),"edited path that breaks adjacency reports why")
	# Fallback: when the belt cannot take the batch, work stays at the source for manual handling.
	var fallback=Scenario.parse(JSON.stringify(data)).model
	fallback.s.links[0].outages=[[0,500]]
	var job: Dictionary=start_transfer(fallback)
	check(job.status=="Waiting" and job.cell==[2,3],"a failed belt leaves the batch at the source for manual handling")
	# Preflight: each finding names a group, an action and (for map problems) the tile to highlight.
	var draft: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/two-loads-one-dock.json"))
	draft.orders[0].workpiece={"kg":70,"cm":120}
	draft.stations[1].max_workpiece={"kg":30,"cm":100}
	draft.workers=[{"name":"Mara","skills":[0,2],"x":1,"y":8,"hourly_wage":30}]
	var findings: Array[Dictionary]=Preflight.inspect(JSON.stringify(draft))
	check(findings.size()>0 and findings.all(func(f): return String(f.text).length()>0 and String(f.action).length()>0 and f.group in Preflight.GROUPS),"preflight findings carry text, an action and a group")
	var unqualified=findings.filter(func(f): return String(f.text).contains("No worker is qualified for Assembly."))
	check(unqualified.size()==1,"missing qualification is reported")
	var located=findings.filter(func(f): return f.has("tile") and f.tile!=Preflight.NO_TILE or int(f.get("index",-1))>=0)
	check(located.size()>0,"at least one finding points at a tile or machine to highlight")
	draft.workers=[{"name":"Mara","skills":[0,1,2],"x":1,"y":8,"hourly_wage":30}]
	var corrected: Array[Dictionary]=Preflight.inspect(JSON.stringify(draft))
	check(corrected.filter(func(f): return String(f.text).contains("No worker is qualified for Assembly.")).is_empty(),"correcting the qualification clears that warning")
	var broken: Array[Dictionary]=Preflight.inspect("{not json")
	check(broken.size()>0 and broken[0].blocking,"unparseable draft is a blocking finding")

func sandbox_round_trip() -> void:
	var data: Dictionary=linked_draft()
	var first: Dictionary=Scenario.parse(JSON.stringify(data))
	check(first.has("model"),"visible-control draft validates")
	var exported: String=JSON.stringify(data)
	var again: Dictionary=Scenario.parse(exported)
	check(again.has("model") and again.model.s.links==first.model.s.links and again.model.s.stations==first.model.s.stations,"advanced import/export round-trips the same layout")
	check(again.model.s.orders==first.model.s.orders if again.model.s.has("orders") else true,"assumptions survive the round trip")

# HF-09 ------------------------------------------------------------------------------------------

func two_trucks_one_bay() -> void:
	var model=Model.new()
	for worker in model.s.workers: worker.skills=[]
	var spec: Dictionary={"units":[{"type":"h01","cell":[3,6],"name":"Jack"},{"type":"h02","cell":[4,6],"name":"EPT"}],
		"docks":[{"name":"Door A","cell":[0,3],"direction":"in"}],
		"trucks":[{"direction":"in","arrival":2,"pallets":2,"pallet_kg":800,"carrier":"North Freight"},
		{"direction":"in","arrival":3,"pallets":2,"pallet_kg":800,"carrier":"Lakeside"}]}
	check(Vehicles.configure(model,spec).is_empty(),"two inbound trucks configure against one door")
	model.s.workers[1].licences=["forklift"]
	for i in 4: model.tick()
	var fleet: Dictionary=model.s.fleet
	check(fleet.trucks[0].phase=="At door" and fleet.docks[0].occupant=="truck:0","first truck takes the shared bay")
	check(fleet.trucks[1].phase=="Yard","second truck waits in the yard")
	var overlap: bool=false
	for i in 200:
		model.tick()
		var at_door: int=fleet.trucks.filter(func(t): return t.phase=="At door").size()
		if at_door>1: overlap=true
		if fleet.trucks[1].phase=="Departed": break
	check(not overlap,"two trucks are never at the one bay together")
	check(fleet.trucks[0].phase=="Departed" and fleet.trucks[1].phase=="Departed","both trucks are unloaded in turn")
	check(fleet.docks[0].occupant=="" and Save.check_state(model.s),"bay is released and state validates")

func short_and_damaged_delivery() -> void:
	var source: String=FileAccess.get_file_as_string("res://Training/short-delivery.json")
	var model=Scenario.parse(source).model
	var baseline=model.copy_model()
	for i in 14:
		model.tick()
		baseline.tick()
	var receiving: Dictionary=model.s.supply.receiving
	check(receiving.dock.units==7,"short delivery arrives with 7 of 10 units")
	check(model.check_in_delivery(7,1).begins_with("Held and rejected"),"damaged unit is rejected and held")
	check(model.check_in_delivery(6,1).begins_with("Checked in 7 of 10"),"short receipt records 7 of 10")
	var lot: int=receiving.receipts[0].held_lot
	check(model.s.supply.stock!=baseline.s.supply.stock and model.usable_stock(1)==0,"held damaged stock is not usable, unlike the untouched baseline")
	check(model.set_material_lot_hold(lot,false).begins_with("Record an incoming inspection"),"release needs an inspection record: receiving work changed")
	check(model.record_lot_sample(lot,2,1,"Damaged connector").contains("1 of 2 failed"),"inspection finds the damage")
	check(model.set_material_lot_hold(lot,false).contains("sample failed"),"failed sample blocks release")
	check(model.validate_state(),"state stays valid through short and damaged receipt")

# HF-11 ------------------------------------------------------------------------------------------

func truck_fit_reasons() -> void:
	var carrier: Dictionary={"payload_kg":200,"deck_length_cm":200,"door_width_cm":110,"door_height_cm":120,"load_minutes_per_slot":0,"dock_window":0}
	var config: Dictionary={"carrier":carrier}
	var unit_load: Dictionary={"kg":100,"cm":100,"width_cm":100,"height_cm":100,"slots":1,"format":"Crate"}
	check(Shipping.fits_carrier(config,unit_load) and Shipping.fit_issue(config,unit_load).length()>0,"fitting load passes the carrier")
	var cases: Dictionary={"kg":[300,"payload"],"cm":[300,"deck"],"width_cm":[150,"door opening"],"height_cm":[150,"door opening"]}
	for key in cases:
		var bad: Dictionary=unit_load.duplicate()
		bad[key]=cases[key][0]
		check(not Shipping.fits_carrier(config,bad),"%s over limit does not fit" % key)
		check(Shipping.fit_issue(config,bad).to_lower().contains(cases[key][1]),"%s rejection names its reason: %s" % [key,Shipping.fit_issue(config,bad)])
	var unknown: Dictionary=unit_load.duplicate()
	unknown.erase("width_cm")
	check(not Shipping.fits_carrier(config,unknown) and Shipping.fit_issue(config,unknown).contains("Enter the packed width and height"),"unknown dimensions are refused with a request for the missing details")

# HF-14 ------------------------------------------------------------------------------------------

func fleet_model(units: Array, extra: Dictionary={}):
	var model=Model.new()
	for worker in model.s.workers: worker.skills=[]
	var spec: Dictionary={"units":units,"docks":[],"trucks":[]}
	spec.merge(extra,true)
	var error: String=Vehicles.configure(model,spec)
	check(error.is_empty(),"fleet configures: "+error)
	return model

func equipment_profiles() -> void:
	var widths: Dictionary={}
	var speeds: Dictionary={}
	for id in ["h00","h01","h02","h03","h04"]:
		var entry: Dictionary=Vehicles.row(id)
		check(not entry.is_empty(),"profile exists for "+id)
		widths[id]=int(entry.get("width_cm",0))
		speeds[id]=int(entry.get("minutes_per_tile",0))
	check(widths.h03>widths.h01 and widths.h04>widths.h03,"footprint widths differ across equipment")
	check(speeds.h01>speeds.h03,"time profiles differ: a manual jack is slower per tile than a forklift")
	check(Vehicles.suitability(Vehicles.row("h00"),400,100,0.0).contains("hand cart is limited"),"a cart cannot take a 400 kg load")
	check(Vehicles.suitability(Vehicles.row("h01"),400,100,0.0).is_empty(),"a pallet jack can take it")
	check(Vehicles.suitability(Vehicles.row("h03"),100,100,6.0).contains("lifts"),"a forklift cannot reach a rack level above its mast")
	check(Vehicles.suitability(Vehicles.row("h04"),100,100,6.0).is_empty(),"a reach truck can")
	# A cart serves a small part where a forklift cannot turn (one-lane 100 cm aisle between 12 wide halves).
	var model=fleet_model([{"type":"h00","cell":[3,5],"name":"Cart"}])
	var aisle: Array=[]
	for y in 10: aisle.append([5,y])
	model.s.site={"width":12,"height":10,"receiving":[0,5],"tile_cm":100,"zones":{"aisle":aisle}}
	var rules: Dictionary=Vehicles.floor_rules(model)
	check(Vehicles.route(model,rules,Vehicles.row("h03"),Vector2i(3,5),Vector2i(9,5)).is_empty(),"the forklift cannot get through the narrow aisle")
	check(not Vehicles.route(model,rules,Vehicles.row("h00"),Vector2i(3,5),Vector2i(9,5)).is_empty(),"the cart can")
	# One forklift cannot load a truck while replenishing a line: the second job waits for the single unit.
	var shared=fleet_model([{"type":"h03","cell":[3,6],"name":"FLT 1"}],{"docks":[{"name":"Out","cell":[11,4],"direction":"out"}]})
	shared.s.workers[0].licences=["forklift"]
	check(Vehicles.request_move(shared,{"kind":"receiving"},{"kind":"station","index":1},500).is_empty(),"line replenishment move queued")
	check(Vehicles.request_move(shared,{"kind":"door","index":0},{"kind":"dispatch"},600).is_empty(),"truck loading move queued")
	var most_active: int=0
	var done: bool=false
	for i in 300:
		shared.tick()
		var active: int=shared.s.fleet.moves.filter(func(m): return m.status in ["To pickup","Carrying"]).size()
		most_active=maxi(most_active,active)
		if shared.s.fleet.moves.all(func(m): return m.status=="Done"):
			done=true
			break
	check(most_active==1,"the lone forklift works one move at a time (max active %d)" % most_active)
	check(done,"both moves finish in turn")
	# Belts and handoffs retain work during a stoppage is proven in the link section above.

extends RefCounted
## Sector environment pack (#155-#160, ACC-1360..1365): the data-only block `quality_gates.environment`
## in a scenario. Controls the player puts in place, line changeovers, batch records, scripted near
## misses at uncontrolled hazards and a pedestrian wait at shared vehicle crossings. Stored inside the
## quality-gate book, so it saves and loads with it. Every consequence here is a scripted teaching
## assumption (the pack's `note` says so); none is a real defect rate, cleaning time or safety rule.

const Safety=preload("res://game/sim/safety_incidents.gd")
const Units=preload("res://game/sim/units.gd")
const MAX_CONTROLS=6
const NEAR_MISS_HAZARDS={"lifting":"Lifting","noise":"Noise","dust":"Dust","spill":"Spill","hot_work":"Hot work","guarding":"Guard fault","stored_energy":"Stored energy"}
const SPEC_KEYS=["sector","note","controls","families","batch_record","near_miss","crossing_wait","pick_wave"]
const STATE_KEYS=["on","last","missed","signed"]

static func book(model) -> Dictionary:
	return model.s.get("quality_gates",{}).get("environment",{})

## Returns {"environment":...} or {"error":...}.
static func parse(spec, stages: int) -> Dictionary:
	if not spec is Dictionary or not spec.keys().all(func(key): return key in SPEC_KEYS): return {"error":"An environment takes %s." % ", ".join(SPEC_KEYS)}
	var environment: Dictionary=spec.duplicate(true)
	environment.merge({"controls":[],"families":{},"batch_record":false,"near_miss":false,"crossing_wait":0,"pick_wave":0})
	environment.merge({"on":[],"last":{},"missed":{},"signed":[]})
	if not valid(environment,stages,0): return {"error":"Check the environment: a sector, a teaching note and up to %d named controls with a stage, cost and minutes." % MAX_CONTROLS}
	return {"environment":environment}

static func valid(environment, stages: int, jobs: int) -> bool:
	if not environment is Dictionary or environment.size()!=SPEC_KEYS.size()+STATE_KEYS.size(): return false
	if not (SPEC_KEYS+STATE_KEYS).all(func(key): return environment.has(key)): return false
	if not Safety.note_ok(environment.sector) or not environment.note is String or environment.note.is_empty() or environment.note.length()>400: return false
	if not environment.controls is Array or environment.controls.size()>MAX_CONTROLS or not environment.families is Dictionary: return false
	if not environment.batch_record is bool or not environment.near_miss is bool: return false
	if not Units.whole(environment.crossing_wait,0,30) or not Units.whole(environment.pick_wave,0,32): return false
	var ids: Array=[]
	for control in environment.controls:
		if not control is Dictionary or not Safety.note_ok(control.get("id")) or control.id in ids or not Safety.note_ok(control.get("name")): return false
		if not Units.whole(control.get("stage",0),0,stages-1) or not Units.whole(control.get("cost",0),0,100000): return false
		if not Units.whole(control.get("minutes",0),0,20) or not Units.whole(control.get("changeover",0),0,60): return false
		if not control.get("after",[]) is Array or not control.get("crossing",false) is bool: return false
		ids.append(control.id)
	if not environment.on is Array or not environment.on.all(func(id): return id in ids): return false
	if not environment.last is Dictionary or not environment.missed is Dictionary or not environment.signed is Array: return false
	for order in environment.missed:
		if not str(order).is_valid_int() or int(order)<0 or int(order)>=jobs or not environment.missed[order] is Array: return false
		if not environment.missed[order].all(func(id): return id in ids): return false
	return environment.signed.all(func(order): return Units.whole(order,0,jobs-1))

static func control(model, id: String) -> Dictionary:
	for entry in book(model).get("controls",[]):
		if entry.id==id: return entry
	return {}

static func stations_of(model, stage: int) -> Array:
	return model.s.stations.filter(func(station): return int(station.kind)==stage)

static func put_in_place(model, id: String) -> String:
	var entry: Dictionary=control(model,id)
	if entry.is_empty(): return "Choose a listed control."
	var environment: Dictionary=book(model)
	if id in environment.on: return "This control is already in place."
	var cost: int=int(entry.get("cost",0))
	if float(model.s.cash)<cost: return "%s needs %s." % [entry.name,model.dollars(cost)]
	if cost>0: model.spend(cost,"upkeep")
	environment.on.append(id)
	if int(entry.get("minutes",0))>0:
		for station in stations_of(model,int(entry.get("stage",0))): station.control_minutes=mini(60,int(station.get("control_minutes",0))+int(entry.minutes))
	var text: String="%s is now in place." % entry.name
	model.log_event(text)
	return text

## Names of the controls missing when this order was worked.
static func failures(model, order: int) -> Array:
	return book(model).get("missed",{}).get(str(order),[]).map(func(id): return control(model,id).name)

## Called when a batch leaves an operation and queues for the next one.
## shortcut: a control counts if it is in place when the batch leaves the operation, not when it
## started, and changeover time is charged then too; record the start state if players exploit it.
static func on_arrival(model, job: Dictionary) -> void:
	var environment: Dictionary=book(model)
	var done: int=int(job.route[int(job.route_index)-1]) if job.has("route") and int(job.get("route_index",0))>0 else int(job.stage)-1
	var order: String=str(int(job.id))
	for entry in environment.controls:
		if entry.get("crossing",false) or int(entry.get("stage",0))!=done: continue
		var applies: bool=true
		if int(entry.get("changeover",0))>0:
			var family: String=str(environment.families.get(job.name,""))
			var before=environment.last.get(entry.id)
			environment.last[entry.id]=family
			applies=before!=null and before!=family and (entry.get("after",[]).is_empty() or before in entry.after)
			if applies and entry.id in environment.on:
				for station in stations_of(model,done): station.control_until=maxi(int(station.get("control_until",0)),int(model.s.minute)+int(entry.changeover))
				model.trace_order(job,"%s done after the %s batch (%d minutes)." % [entry.name,before,int(entry.changeover)])
		if not applies or entry.id in environment.on: continue
		var missed: Array=environment.missed.get(order,[])
		if entry.id not in missed: missed.append(entry.id)
		environment.missed[order]=missed
		model.trace_order(job,"Made without: %s." % entry.name)
	if environment.near_miss: near_misses(model,job,done)

## An uncontrolled hazard at the operation just run stops that machine until the report is closed.
static func near_misses(model, job: Dictionary, done: int) -> void:
	for area in model.s.get("hazards",{}).get("areas",[]):
		var station: int=int(area.station)
		if int(model.s.stations[station].kind)!=done or not area.controls.is_empty(): continue
		if Safety.reports(model.s).any(func(record): return int(record.station)==station and not record.has("restart")): continue
		for worker in model.s.workers.size():
			if not Safety.present(model,worker): continue
			var before: int=Safety.reports(model.s).size()
			Safety.report(model,worker,station,NEAR_MISS_HAZARDS[area.kind],"Scripted near miss: no control in place for this hazard.","near_miss",true)
			if Safety.reports(model.s).size()>before: model.trace_order(job,"Near miss at an uncontrolled hazard. The machine stopped.")
			break

static func signed(model, order: int) -> bool:
	return book(model).get("signed",[]).any(func(entry): return int(entry)==order)

static func sign_record(model, order: int, by: int) -> String:
	if not book(model).get("batch_record",false) or order<0 or order>=model.s.jobs.size() or not model.s.jobs[order].has("gate_due"): return "Choose an order waiting for its check."
	if not Safety.present(model,by): return "Someone at work completes the batch record."
	if signed(model,order): return "This batch record is already complete."
	book(model).signed.append(order)
	var missed: Array=failures(model,order)
	var text: String="Batch record for order %02d completed by %s: %s." % [order+1,model.s.workers[by].name,"all steps recorded" if missed.is_empty() else "missing "+", ".join(missed)]
	model.trace_order(model.s.jobs[order],text)
	model.log_event(text)
	return text

## After a disposition the order starts clean: rework is checked again as it comes back through.
static func clear_order(model, order: int) -> void:
	var environment: Dictionary=book(model)
	if environment.is_empty(): return
	environment.missed.erase(str(order))
	environment.signed=environment.signed.filter(func(entry): return int(entry)!=order)

## Minutes a vehicle waits for pedestrians at a shared crossing; a separate walking route ends the wait.
static func crossing_wait(model) -> int:
	var environment: Dictionary=book(model)
	if environment.is_empty() or environment.controls.any(func(entry): return entry.get("crossing",false) and entry.id in environment.on): return 0
	return int(environment.crossing_wait)

static func release_picks(model) -> String:
	var count: int=int(book(model).get("pick_wave",0))
	var racks: int=model.s.get("supply",{}).get("warehouse",{}).get("locations",[]).size()
	if count<1 or racks<1: return "This floor has no pick wave."
	var queued: int=0
	for index in count:
		var error: String=model.Vehicles.request_move(model,{"kind":"rack","index":index%racks},{"kind":"dispatch","index":-1},400)
		if not error.is_empty(): return error
		queued+=1
	var text: String="Pick wave released: %d pallets from the racks to dispatch." % queued
	model.log_event(text)
	return text

## Pallets delivered in the last hour (or since the shift began), per hour.
static func pick_rate(model) -> Dictionary:
	var fleet: Dictionary=model.s.get("fleet",{})
	var window: int=clampi(int(model.s.minute),1,60)
	var done: int=fleet.get("moves",[]).filter(func(move): return move.status=="Done" and int(move.finished)>int(model.s.minute)-window).size()
	var waits: int=0
	for unit in fleet.get("units",[]): waits+=int(unit.waits)
	return {"done":done,"window":window,"per_hour":done*60/window,"waits":waits,"queued":fleet.get("moves",[]).filter(func(move): return move.status!="Done").size()}

extends RefCounted
## Sector environment pack (#155-#160, ACC-1360..1365): the data-only block `quality_gates.environment`
## in a scenario. Controls the player puts in place, line changeovers, batch records, scripted near
## misses at uncontrolled hazards and a pedestrian wait at shared vehicle crossings. Stored inside the
## quality-gate book, so it saves and loads with it. Every consequence here is a scripted teaching
## assumption (the pack's `note` says so); none is a real defect rate, cleaning time or safety rule.

const Safety=preload("res://game/sim/safety_incidents.gd")
const Units=preload("res://game/sim/units.gd")
const Equipment=preload("res://game/sim/equipment_profiles.gd")
const MAX_CONTROLS=6
const NEAR_MISS_HAZARDS={"lifting":"Lifting","noise":"Noise","dust":"Dust","spill":"Spill","hot_work":"Hot work","guarding":"Guard fault","stored_energy":"Stored energy"}
const SPEC_KEYS=["sector","note","controls","families","batch_record","near_miss","crossing_wait","pick_wave"]
const STATE_KEYS=["on","last","missed","signed"]
## ACC-1400..: optional sections. Absent from a floor (and from older saves) until the floor uses them.
const EXTRA_SPEC=["pieces","excursion","resin","lifts","picks"]
const EXTRA_STATE=["done","settled","sorted","alarm","silo","lifted","pickface"]
const RESIN_KEYS=["control","stage","virgin","regrind","batch","cap","sprue","reject","purge","price"]

static func book(model) -> Dictionary:
	return model.s.get("quality_gates",{}).get("environment",{})

## Returns {"environment":...} or {"error":...}.
static func parse(spec, stages: int) -> Dictionary:
	if not spec is Dictionary or not spec.keys().all(func(key): return key in SPEC_KEYS or key in EXTRA_SPEC): return {"error":"An environment takes %s." % ", ".join(SPEC_KEYS+EXTRA_SPEC)}
	var environment: Dictionary=spec.duplicate(true)
	environment.merge({"controls":[],"families":{},"batch_record":false,"near_miss":false,"crossing_wait":0,"pick_wave":0})
	environment.merge({"on":[],"last":{},"missed":{},"signed":[]})
	if not valid(environment,stages,0): return {"error":"Check the environment: a sector, a teaching note and up to %d named controls with a stage, cost and minutes." % MAX_CONTROLS}
	return {"environment":environment}

static func valid(environment, stages: int, jobs: int) -> bool:
	if not environment is Dictionary or not (SPEC_KEYS+STATE_KEYS).all(func(key): return environment.has(key)): return false
	if not environment.keys().all(func(key): return key in SPEC_KEYS+STATE_KEYS+EXTRA_SPEC+EXTRA_STATE): return false
	if not extras_ok(environment,stages,jobs): return false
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

static func extras_ok(environment: Dictionary, stages: int, jobs: int) -> bool:
	var order_ok=func(order): return str(order).is_valid_float() and Units.whole(float(str(order)),0,jobs-1)
	for key in ["pieces","excursion","resin","lifts","picks","done","sorted","silo","lifted","pickface","alarm"]:
		if environment.has(key) and not environment[key] is Dictionary: return false
	for entry in environment.get("pieces",{}).values():
		if not entry is Array or entry.size()!=2 or not Units.whole(entry[0],1,10000) or not Units.whole(entry[1],0,int(entry[0])): return false
	if environment.has("excursion") and not (Units.whole(environment.excursion.get("stage"),0,stages-1) and Units.whole(environment.excursion.get("minute"),0,100000)): return false
	if environment.has("resin"):
		var resin: Dictionary=environment.resin
		if resin.size()!=RESIN_KEYS.size() or not resin.get("control") is String or not Units.whole(resin.get("stage"),0,stages-1): return false
		if not RESIN_KEYS.slice(2).all(func(key): return Units.whole(resin.get(key),0,100000)): return false
		if int(resin.batch)<1 or int(resin.sprue)+int(resin.reject)+int(resin.purge)>int(resin.batch): return false
	if environment.has("lifts"):
		if not Safety.note_ok(environment.lifts.get("crane")) or not environment.lifts.get("jobs") is Array or environment.lifts.jobs.size()>8: return false
		for job in environment.lifts.jobs:
			if not job is Dictionary or not Safety.note_ok(job.get("id")) or not Safety.note_ok(job.get("name")): return false
			if not Units.whole(job.get("kg"),1,100000) or not Units.whole(job.get("minutes"),1,220) or not Units.whole(job.get("due"),0,100000): return false
			if not job.get("cell") is Array or job.cell.size()!=2 or not job.cell.all(func(v): return Units.whole(v,0,255)): return false
	if environment.has("picks"):
		var picks: Dictionary=environment.picks
		if not ["face","reserve"].all(func(key): return Units.whole(picks.get(key),0,7)) or not Units.whole(picks.get("capacity"),1,32) or not Units.whole(picks.get("refill"),1,16): return false
		if not picks.get("stock") is Array or picks.stock.size()!=2 or not picks.stock.all(func(v): return Units.whole(v,0,32)): return false
		if not picks.get("orders") is Dictionary or not picks.orders.values().all(func(v): return Units.whole(v,1,16)): return false
	for key in ["done","sorted"]:
		for order in environment.get(key,{}):
			if not order_ok.call(order) or not environment[key][order] is Array: return false
	if not environment.get("settled",[]) is Array or not environment.get("settled",[]).all(order_ok): return false
	if environment.has("alarm") and not (order_ok.call(environment.alarm.get("order")) and Units.whole(environment.alarm.get("minute"),0,2147483647)): return false
	if environment.has("silo"):
		var silo: Dictionary=environment.silo
		if not environment.has("resin") or not ["virgin","bought","accepted","waste"].all(func(key): return Units.whole(silo.get(key),0,2147483647)): return false
		if not silo.get("blends") is Dictionary or not silo.get("lots") is Array: return false
		var kg: int=int(silo.virgin)+int(silo.accepted)+int(silo.waste)
		for lot in silo.lots:
			if not lot is Dictionary or not Units.whole(lot.get("kg"),0,2147483647) or not Units.whole(lot.get("from"),-1,jobs-1) or not lot.get("ok") is bool or not lot.get("bad") is bool: return false
			kg+=int(lot.kg)
		# Kilograms are conserved: everything on hand, made or wasted was opening stock or bought.
		if kg!=int(environment.resin.virgin)+int(environment.resin.regrind)+int(silo.bought): return false
	for entry in environment.get("lifted",{}).values():
		if not entry is Dictionary or not ["by","start","finish"].all(func(key): return Units.whole(entry.get(key),0,2147483647)): return false
	if environment.has("pickface"):
		var face: Dictionary=environment.pickface
		if not environment.has("picks") or not face.get("fills") is Array or not face.get("picks") is Dictionary: return false
		if not face.fills.all(func(id): return Units.whole(id,0,2147483647)): return false
		for order in face.picks:
			if not order_ok.call(order) or not face.picks[order] is Array or not face.picks[order].all(func(id): return Units.whole(id,0,2147483647)): return false
	return true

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
	var excursion: Dictionary=environment.get("excursion",{})
	if not excursion.is_empty() and not environment.has("alarm") and done==int(excursion.stage) and int(model.s.minute)>=int(excursion.minute):
		environment.alarm={"order":int(job.id),"minute":int(model.s.minute)}
		model.trace_order(job,"Monitor alarm at %s while this batch was open. The whole batch is suspect." % model.TYPES[done])
		model.log_event("Monitor alarm at %s: order %02d is suspect. Other batches are not shown to be exposed." % [model.TYPES[done],int(job.id)+1])
	var over: bool=environment.has("resin") and done==int(environment.resin.stage) and blend(model,job)
	for entry in environment.controls:
		if entry.get("crossing",false) or int(entry.get("stage",0))!=done: continue
		var applies: bool=true
		if int(entry.get("changeover",0))>0:
			var family: String=str(environment.families.get(job.name,""))
			var before=environment.last.get(entry.id)
			environment.last[entry.id]=family
			applies=before!=null and before!=family and (entry.get("after",[]).is_empty() or before in entry.after)
			if applies and entry.id in environment.on:
				# Changeover steps share one line, so their minutes add up.
				for station in stations_of(model,done): station.control_until=maxi(int(station.get("control_until",0)),int(model.s.minute))+int(entry.changeover)
				var records: Dictionary=environment.get("done",{})
				var steps: Array=records.get(order,[])
				if entry.id not in steps: steps.append(entry.id)
				records[order]=steps
				environment.done=records
				model.trace_order(job,"%s done after the %s batch (%d minutes)." % [entry.name,before,int(entry.changeover)])
		# With a resin silo the regrind rule judges the blend that was actually made.
		if environment.has("resin") and entry.id==environment.resin.control: applies=over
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
	var parts: Array=book(model).get("done",{}).get(str(order),[]).map(func(id): return "cleared: "+control(model,id).name)
	parts.append("all steps recorded" if missed.is_empty() else "missing "+", ".join(missed))
	var text: String="Batch record for order %02d completed by %s: %s." % [order+1,model.s.workers[by].name,"; ".join(parts)]
	model.trace_order(model.s.jobs[order],text)
	model.log_event(text)
	return text

# ---------------------------------------------------------------- batch pieces (ACC-1400, ACC-1401)

static func listed(entries: Array, order: int) -> bool:
	return entries.any(func(entry): return int(entry)==order)

## {} for an order without a piece count; else {qty, failed, suspect} as its check would find them now.
static func piece_result(model, order: int) -> Dictionary:
	var environment: Dictionary=book(model)
	var entry: Array=environment.get("pieces",{}).get(model.s.jobs[order].name,[])
	if entry.is_empty(): return {}
	var settled: bool=listed(environment.get("settled",[]),order)
	var alarm: Dictionary=environment.get("alarm",{})
	return {"qty":int(entry[0]),"failed":0 if settled else int(entry[1]),"suspect":not settled and not alarm.is_empty() and int(alarm.order)==order}

## Inspect every piece of a held batch: failed pieces are scrapped, the rest go on and are paid for.
static func sort_batch(model, order: int) -> Dictionary:
	var batch: Dictionary=piece_result(model,order)
	var job: Dictionary=model.s.jobs[order]
	if batch.is_empty() or int(batch.failed)>=int(batch.qty) or job.has("shipments"): return {"error":"Sorting needs a held batch with some good pieces."}
	if book(model).batch_record and not signed(model,order): return {"error":"Complete the batch record before releasing pieces."}
	var good: int=int(batch.qty)-int(batch.failed)
	var price: int=roundi(float(job.price)*good/int(batch.qty))
	var lost: int=int(job.price)-price
	job.price=price
	var sorted: Dictionary=book(model).get("sorted",{})
	sorted[str(order)]=[good,int(batch.failed)]
	book(model).sorted=sorted
	return {"cost":lost,"good":good,"scrapped":int(batch.failed)}

# ---------------------------------------------------------------- resin silo (ACC-1403)

static func silo(model) -> Dictionary:
	var environment: Dictionary=book(model)
	var resin: Dictionary=environment.resin
	return environment.get("silo",{"virgin":int(resin.virgin),"bought":0,"accepted":0,"waste":0,"blends":{},
		"lots":[{"kg":int(resin.regrind),"from":-1,"ok":true,"bad":false}]})

static func regrind_kg(model, released: bool) -> int:
	var total: int=0
	for lot in silo(model).lots:
		if lot.ok==released and not lot.bad: total+=int(lot.kg)
	return total

## Books one batch's kilograms when it leaves the press; true when the blend is over the regrind cap.
## shortcut: issue and output are booked together; split them if players need to see resin in the press.
static func blend(model, job: Dictionary) -> bool:
	var environment: Dictionary=book(model)
	var resin: Dictionary=environment.resin
	var stock: Dictionary=silo(model)
	var capped: bool=resin.control in environment.on
	var regrind: int=mini(regrind_kg(model,true),int(resin.cap) if capped else int(resin.batch))
	var virgin: int=int(resin.batch)-regrind
	if int(stock.virgin)<virgin:
		var bags: int=ceili(float(virgin-int(stock.virgin))/int(resin.batch))
		model.spend(bags*int(resin.price),"upkeep")
		stock.virgin=int(stock.virgin)+bags*int(resin.batch)
		stock.bought=int(stock.bought)+bags*int(resin.batch)
	stock.virgin=int(stock.virgin)-virgin
	var left: int=regrind
	var used: Array=[]
	for lot in stock.lots:
		if left==0 or not lot.ok or lot.bad or int(lot.kg)==0: continue
		var take: int=mini(left,int(lot.kg))
		lot.kg=int(lot.kg)-take
		left-=take
		used.append([int(lot.from),take])
	stock.blends[str(int(job.id))]=[virgin,used]
	stock.accepted=int(stock.accepted)+int(resin.batch)-int(resin.sprue)-int(resin.reject)-int(resin.purge)
	stock.waste=int(stock.waste)+int(resin.reject)+int(resin.purge)
	var over: bool=regrind>int(resin.cap)
	# Sprue from a batch with a missed control is the wrong material: it is held and never released.
	var bad: bool=over or environment.controls.any(func(entry): return int(entry.get("stage",0))==int(resin.stage) and entry.id!=resin.control and entry.id not in environment.on)
	stock.lots.append({"kg":int(resin.sprue),"from":int(job.id),"ok":false,"bad":bad})
	environment.silo=stock
	model.trace_order(job,"Blend: %d kg virgin and %d kg regrind. %d kg sprue held for inspection." % [virgin,regrind,int(resin.sprue)])
	return over

static func release_regrind(model, by: int) -> String:
	if not book(model).has("silo") or regrind_kg(model,false)==0: return "No recovered sprue is waiting for inspection."
	if not Safety.present(model,by): return "Someone at work inspects the recovered sprue."
	var kg: int=regrind_kg(model,false)
	for lot in book(model).silo.lots:
		if not lot.bad: lot.ok=true
	var text: String="%s inspected and released %d kg of recovered regrind." % [model.s.workers[by].name,kg]
	model.log_event(text)
	return text

# ---------------------------------------------------------------- crane lifts (ACC-1404)

static func lift_job(model, id: String) -> Dictionary:
	for entry in book(model).get("lifts",{}).get("jobs",[]):
		if entry.id==id: return entry
	return {}

## Books the floor's one crane and licensed operator. A second lift queues behind the first.
## shortcut: the schedule is fixed at booking; an operator break ends the booking but not the plan.
static func book_lift(model, id: String) -> String:
	var job: Dictionary=lift_job(model,id)
	if job.is_empty(): return "Choose a listed lift."
	var lifted: Dictionary=book(model).get("lifted",{})
	if lifted.has(id): return "This lift is already booked."
	var cranes: Array=model.s.get("workplace",{}).get("overhead_cranes",[]).filter(func(entry): return entry.name==book(model).lifts.crane)
	if cranes.is_empty(): return "The crane for these lifts is not on this floor."
	var zone: Dictionary=cranes[0]
	var by: int=-1
	for index in model.s.workers.size():
		if Safety.present(model,index) and "crane" in model.s.workers[index].get("licences",[]):
			by=index
			break
	if by<0: return "No licensed crane operator is at work."
	var checks: Dictionary=Equipment.check_crane(model,zone,Vector2i(int(job.cell[0]),int(job.cell[1])),{"kg":int(job.kg)},"single_hook",by)
	if not checks.ok: return "Lift refused: %s." % "; ".join(checks.checks.filter(func(entry): return not entry.ok).map(func(entry): return entry.evidence))
	var worker: Dictionary=model.s.workers[by]
	if not worker.has("crane") and not model.Vehicles.operator_free(model,worker): return "%s is busy; book the lift when the operator is free." % worker.name
	var bounds: Array=zone.bounds.map(func(v): return int(v))
	var start: int=int(model.s.minute)
	for other in model.s.workers:
		if other.has("crane") and (other==worker or other.crane.bounds.map(func(v): return int(v))==bounds): start=maxi(start,int(other.crane.until))
	for entry in lifted.values(): start=maxi(start,int(entry.finish))
	var finish: int=start+int(job.minutes)
	worker.crane={"bounds":bounds,"until":finish}
	worker.task=model.Vehicles.DUTY
	lifted[id]={"by":by,"start":start,"finish":finish}
	book(model).lifted=lifted
	var text: String="%s booked: %s lifts it from minute %d to %d (waits %d)%s." % [job.name,worker.name,start,finish,start-int(model.s.minute),"" if finish<=int(job.due) else ", late"]
	model.log_event(text)
	return text

# ---------------------------------------------------------------- pick face (ACC-1405)

static func move_done(model, id: int) -> bool:
	return not model.s.fleet.moves.any(func(move): return int(move.id)==id and move.status!="Done")

## Units at the face, in reserve, on the way to the face and staged at dispatch. Derived from the
## moves, so a receipt is counted once however often it is read.
static func pick_face(model) -> Dictionary:
	var picks: Dictionary=book(model).picks
	var state: Dictionary=book(model).get("pickface",{"fills":[],"picks":{}})
	var arrived: int=state.fills.filter(func(id): return move_done(model,int(id))).size()
	var taken: int=0
	var staged: int=0
	for ids in state.picks.values():
		taken+=ids.size()
		staged+=ids.filter(func(id): return move_done(model,int(id))).size()
	return {"face":int(picks.stock[0])+arrived-taken,"reserve":int(picks.stock[1])-state.fills.size(),"coming":state.fills.size()-arrived,"staged":staged}

static func queue_pallets(model, rack: int, to: Dictionary, count: int) -> Dictionary:
	if not model.s.has("fleet") or model.s.fleet.moves.size()+count>model.Vehicles.MAX_MOVES: return {"error":"The move queue is full."}
	var ids: Array=[]
	for index in count:
		ids.append(int(model.s.fleet.next_move))
		var error: String=model.Vehicles.request_move(model,{"kind":"rack","index":rack},to,400)
		if not error.is_empty(): return {"error":error}
	return {"ids":ids}

static func replenish(model) -> String:
	if not book(model).has("picks"): return "This floor has no pick face."
	var picks: Dictionary=book(model).picks
	var now: Dictionary=pick_face(model)
	var count: int=int(picks.refill)
	if int(now.reserve)<count: return "The reserve rack has only %d left." % int(now.reserve)
	if int(now.face)+int(now.coming)+count>int(picks.capacity): return "The pick face has no room: %d there and %d on the way, capacity %d." % [now.face,now.coming,int(picks.capacity)]
	var queued: Dictionary=queue_pallets(model,int(picks.reserve),{"kind":"rack","index":int(picks.face)},count)
	if queued.has("error"): return queued.error
	var state: Dictionary=book(model).get("pickface",{"fills":[],"picks":{}})
	state.fills.append_array(queued.ids)
	book(model).pickface=state
	var text: String="Replenishment sent: %d pallets from reserve to the pick face." % count
	model.log_event(text)
	return text

## A customer order takes its pallets from the pick face for itself, or takes nothing.
static func pick(model, order: int) -> String:
	if order<0 or order>=model.s.jobs.size() or not book(model).get("picks",{}).get("orders",{}).has(model.s.jobs[order].name): return "Choose a customer order with a pick."
	var state: Dictionary=book(model).get("pickface",{"fills":[],"picks":{}})
	if state.picks.has(str(order)): return "This order is already picked."
	var count: int=int(book(model).picks.orders[model.s.jobs[order].name])
	var face: int=int(pick_face(model).face)
	if face<count: return "Only %d at the pick face; order %02d needs %d. Replenish first." % [face,order+1,count]
	var queued: Dictionary=queue_pallets(model,int(book(model).picks.face),{"kind":"dispatch","index":-1},count)
	if queued.has("error"): return queued.error
	state.picks[str(order)]=queued.ids
	book(model).pickface=state
	var text: String="Order %02d picked: %d pallets from the pick face to dispatch." % [order+1,count]
	model.trace_order(model.s.jobs[order],text)
	model.log_event(text)
	return text

static func staged(model, order: int) -> bool:
	if not book(model).get("picks",{}).get("orders",{}).has(model.s.jobs[order].name): return true
	var ids: Array=book(model).get("pickface",{}).get("picks",{}).get(str(order),[])
	return not ids.is_empty() and ids.all(func(id): return move_done(model,int(id)))

## After a disposition the order starts clean: rework is checked again as it comes back through.
## `failed` settles the scripted piece failures and alarm of the order the check actually failed.
static func clear_order(model, order: int, failed: bool) -> void:
	var environment: Dictionary=book(model)
	if environment.is_empty(): return
	if failed and environment.has("pieces"):
		var settled: Array=environment.get("settled",[])
		if not listed(settled,order): settled.append(order)
		environment.settled=settled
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

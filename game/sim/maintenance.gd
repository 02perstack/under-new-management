extends RefCounted
## Build 17A: maintenance work orders (MF-016, ACC-277) and business continuity (MF-040, ACC-278).
## Model only, in the optional state.maintenance and state.continuity sections; absent means no tick
## cost and the older service/repair buttons behave as before.
##
## Maintenance: a breakdown or a planned service becomes a work order. The machine is held
## (station.holds.maintenance) while the order waits for a technician (a worker with the maintenance
## role) and, for a breakdown, a spare; repair or service then takes its time. A repaired machine stays
## unavailable until every restart check named by the scenario is recorded and a qualified person
## restarts it. Policy "planned" opens a service order when wear reaches the threshold; policy
## "breakdown" waits for the failure. compare_policies runs both on the same orders.
##
## Continuity: a systems outage stops order release, a utilities loss stops the named machines, a
## transport disruption stops dispatch and a supplier loss holds that supplier's deliveries. The
## response is manual fallback (work continues at half pace at a cost per minute), shifting work (the
## affected function stops, the rest carries on) or controlled shutdown (release and every machine stop
## for the duration). Recovery compares a snapshot taken at the start: material and order quantities,
## authorisations (roles, leads, stop-work and licences) and customer commitments must be intact.

const Receipt=preload("res://game/sim/receiving.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Rooms=preload("res://game/sim/room_abilities.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="maintenance"
const CONTINUITY="continuity"
const POLICIES=["breakdown","planned"]
const KINDS=["breakdown","planned"]
const STATES=["planned","waiting","repair","restart","closed"]
const MAX_ORDERS=64
const MAX_CHECKS=4
const DISRUPTIONS=["systems","utilities","transport","supplier"]
const RESPONSES=["manual_fallback","shift_work","controlled_shutdown"]
const FALLBACK_COST=6
const MAX_EVENTS=8

static func configure(model, spec) -> String:
	if not spec is Dictionary: return "Maintenance needs restart checks and a policy."
	var checks=spec.get("restart_checks",["Guards refitted","First piece within tolerance"])
	if not checks is Array or checks.is_empty() or checks.size()>MAX_CHECKS: return "Name 1 to %d restart checks." % MAX_CHECKS
	var names: Array=[]
	for check in checks:
		if not Safety.note_ok(check) or check.length()>60 or check in names: return "Restart checks need distinct names of 1–60 characters."
		names.append(check.strip_edges())
	var policy=spec.get("policy","breakdown")
	if policy not in POLICIES: return "Maintenance policy is breakdown or planned."
	var threshold=spec.get("threshold",model.SERVICE_INTERVAL)
	if not Units.whole(threshold,1,model.FAILURE_WEAR-1): return "Planned service threshold runs from 1 to %d wear minutes." % (model.FAILURE_WEAR-1)
	model.s[KEY]={"orders":[],"next":1,"checks":names,"policy":policy,"threshold":int(threshold),"spent":0}
	return ""

static func open_order(model, station: int, kind: String, due: int=-1) -> Dictionary:
	for order in model.s[KEY].orders:
		if int(order.station)==station and order.state!="closed": return {}
	var book: Dictionary=model.s[KEY]
	if book.orders.size()>=MAX_ORDERS:
		var index: int=book.orders.find(book.orders.filter(func(order): return order.state=="closed").front() if book.orders.any(func(order): return order.state=="closed") else {})
		if index<0: return {}
		book.orders.remove_at(index)
	var order_entry: Dictionary={"id":int(book.next),"station":station,"kind":kind,"opened":int(model.s.minute),"due":maxi(due,int(model.s.minute)),
		"state":"planned" if kind=="planned" else "waiting","technician":-1,"until":-1,"spare":false,"checks":{},"downtime":0,"waiting_for":""}
	book.next=int(book.next)+1
	book.orders.append(order_entry)
	var machine: Dictionary=model.s.stations[station]
	if order_entry.state=="waiting": Safety.hold(machine,"maintenance",int(order_entry.id))
	model.log_event("Work order %d: %s %s at %s." % [order_entry.id,kind,"service planned from %dm" % order_entry.due if kind=="planned" else "repair needed",model.station_name(machine)])
	return order_entry

## Planned service request (also what the Service button does when work orders are enabled).
static func plan(model, station: int, minute: int) -> String:
	if not model.s.has(KEY): return "Enable maintenance work orders first."
	if station<0 or station>=model.s.stations.size(): return "Select a station first."
	if minute<int(model.s.minute): return "Plan service from the current minute onward."
	var order: Dictionary=open_order(model,station,"planned",minute)
	if order.is_empty(): return "This machine already has an open work order."
	return "Work order %d planned for %s from minute %d." % [order.id,model.station_name(model.s.stations[station]),minute]

static func find(model, id: int) -> Dictionary:
	for order in model.s.get(KEY,{}).get("orders",[]):
		if int(order.id)==id: return order
	return {}

static func technician_free(model, index: int) -> bool:
	var worker: Dictionary=model.s.workers[index]
	if worker.get("role","")!="maintenance" or not model.within_worker_calendar(worker) or worker.job>=0: return false
	return not model.s[KEY].orders.any(func(order): return order.state=="repair" and int(order.technician)==index)

static func note_wait(model, order: Dictionary, reason: String) -> void:
	if order.waiting_for==reason: return
	order.waiting_for=reason
	if not reason.is_empty(): model.log_event("Work order %d waits for %s." % [order.id,reason])

## Tick: breakdowns become orders, planned orders start, repairs finish, held machines accrue downtime.
static func advance(model) -> void:
	var book: Dictionary=model.s[KEY]
	var minute: int=int(model.s.minute)
	for index in model.s.stations.size():
		var machine: Dictionary=model.s.stations[index]
		if machine.get("broken",false) and not machine.get("holds",{}).has("maintenance"):
			var existing: Array=book.orders.filter(func(order): return int(order.station)==index and order.state!="closed")
			if existing.is_empty(): open_order(model,index,"breakdown")
			else:
				existing[0].kind="breakdown"
				existing[0].state="waiting"
				Safety.hold(machine,"maintenance",int(existing[0].id))
		elif book.policy=="planned" and int(machine.get("wear",0))>=int(book.threshold) and not machine.get("broken",false):
			if not book.orders.any(func(order): return int(order.station)==index and order.state!="closed"): open_order(model,index,"planned",minute)
	for order in book.orders:
		var machine: Dictionary=model.s.stations[int(order.station)]
		match order.state:
			"planned":
				if minute>=int(order.due) and machine.busy<0 and not machine.has("blocked_job"):
					order.state="waiting"
					Safety.hold(machine,"maintenance",int(order.id))
			"waiting":
				var technician: int=-1
				for worker in model.s.workers.size():
					if technician_free(model,worker):
						technician=worker
						break
				if technician<0:
					note_wait(model,order,"a maintenance technician")
				elif order.kind=="breakdown" and int(model.s.supply.get("spares",0))<=0:
					note_wait(model,order,"a spare part")
				else:
					note_wait(model,order,"")
					var minutes: int=model.SERVICE_TIME
					var cost: int=model.SERVICE_COST
					if order.kind=="breakdown":
						model.s.supply.spares=int(model.s.supply.spares)-1
						order.spare=true
						minutes=Rooms.repair_minutes(model,model.REPAIR_TIME,model.TYPES[int(machine.kind)])
						cost=model.SPARE_COST
					if order.kind=="breakdown":
						if model.s.has("finance") and model.s.finance.has("shift"): model.s.finance.shift.upkeep+=cost
					else: model.spend(cost,"upkeep")
					book.spent=int(book.spent)+cost
					order.technician=technician
					order.until=minute+minutes
					order.state="repair"
					model.log_event("Work order %d: %s started %s at %s, %dm." % [order.id,model.s.workers[technician].name,"repair" if order.kind=="breakdown" else "service",model.station_name(machine),minutes])
			"repair":
				if minute>=int(order.until):
					machine.wear=0
					machine.broken=false
					order.state="restart"
					model.log_event("Work order %d: work finished at %s. Restart checks: %s." % [order.id,model.station_name(machine),", ".join(book.checks)])
		if order.state in ["waiting","repair","restart"]: order.downtime=int(order.downtime)+1

static func qualified(model, worker: int, station: int) -> bool:
	if not Safety.present(model,worker): return false
	var person: Dictionary=model.s.workers[worker]
	return person.get("role","")=="maintenance" or int(model.s.stations[station].kind) in person.skills

static func record_check(model, id: int, check: String, by: int) -> String:
	var order: Dictionary=find(model,id)
	if order.is_empty() or order.state!="restart": return "Finish the work before restart checks."
	if check not in model.s[KEY].checks: return "Restart checks are: %s." % ", ".join(model.s[KEY].checks)
	if order.checks.has(check): return "%s is already recorded." % check
	if not qualified(model,by,int(order.station)): return "A technician or qualified operator records restart checks."
	order.checks[check]=by
	model.log_event("Work order %d: %s confirmed by %s." % [order.id,check,model.s.workers[by].name])
	return "%s recorded." % check

static func restart(model, id: int, by: int) -> String:
	var order: Dictionary=find(model,id)
	if order.is_empty() or order.state!="restart": return "This machine is not waiting for restart."
	var missing: Array=model.s[KEY].checks.filter(func(check): return not order.checks.has(check))
	if not missing.is_empty(): return "The machine stays stopped until these checks pass: %s." % ", ".join(missing)
	if not qualified(model,by,int(order.station)): return "A technician or qualified operator restarts the machine."
	var machine: Dictionary=model.s.stations[int(order.station)]
	order.state="closed"
	order.restarted={"by":by,"minute":int(model.s.minute)}
	Safety.release(machine,"maintenance")
	var text: String="%s restarted %s after work order %d (%dm down)." % [model.s.workers[by].name,model.station_name(machine),order.id,int(order.downtime)]
	model.log_event(text)
	return text

static func order_lines(model) -> Array:
	return model.s.get(KEY,{}).get("orders",[]).map(func(order): return "WO %d · %s · %s · %s · %dm down%s" % [order.id,order.kind,
		model.station_name(model.s.stations[int(order.station)]),order.state,int(order.downtime),(" · waits for "+order.waiting_for) if not order.waiting_for.is_empty() else ""])

## In a comparison run the technician who did the work records each restart check and restarts.
static func crew_restart(model) -> void:
	for order in model.s[KEY].orders:
		if order.state!="restart": continue
		for check in model.s[KEY].checks:
			if not order.checks.has(check): record_check(model,int(order.id),check,int(order.technician))
		restart(model,int(order.id),int(order.technician))

## Planned service against waiting for the breakdown, on the same orders and starting state; the
## technician records the restart checks as soon as the work is done.
static func compare_policies(model, minutes: int) -> Dictionary:
	var result: Dictionary={}
	for policy in POLICIES:
		var sample=model.copy_model()
		sample.s[KEY].policy=policy
		var cash: float=float(sample.s.cash)
		var completed: int=int(sample.s.completed)
		var on_time: int=sample.on_time()
		var spent: int=int(sample.s[KEY].spent)
		var before: Dictionary={}
		for order in sample.s[KEY].orders: before[int(order.id)]=int(order.downtime)
		for minute in minutes:
			if sample.shift_ended(): break
			sample.tick()
			crew_restart(sample)
		var downtime: int=0
		var breakdowns: int=0
		var planned: int=0
		for order in sample.s[KEY].orders:
			downtime+=int(order.downtime)-int(before.get(int(order.id),0))
			if before.has(int(order.id)): continue
			if order.kind=="breakdown": breakdowns+=1
			else: planned+=1
		result[policy]={"downtime":downtime,"breakdowns":breakdowns,"planned":planned,"completed":int(sample.s.completed)-completed,
			"on_time":sample.on_time()-on_time,"maintenance_cost":int(sample.s[KEY].spent)-spent,"cash":float(sample.s.cash)-cash}
	result.same_orders=true
	return result

# --- Continuity (MF-040) -------------------------------------------------------------------------

static func disrupt(model, kind: String, start: int, duration: int, response: String, stations: Array=[], supplier: String="") -> String:
	if kind not in DISRUPTIONS: return "Disruptions are %s." % ", ".join(DISRUPTIONS)
	if response not in RESPONSES: return "Respond with manual fallback, shifting work or a controlled shutdown."
	if start<int(model.s.minute) or duration<1 or duration>model.MINUTES_PER_DAY: return "Start now or later and last 1 to 1,440 minutes."
	if kind=="utilities" and (stations.is_empty() or not stations.all(func(index): return index is int and index>=0 and index<model.s.stations.size())): return "Name the machines that lose power."
	if kind=="supplier" and not model.SUPPLIERS.any(func(terms): return terms.name==supplier): return "Name the supplier that is lost."
	if not model.s.has(CONTINUITY): model.s[CONTINUITY]={"events":[],"next":1}
	var book: Dictionary=model.s[CONTINUITY]
	if book.events.size()>=MAX_EVENTS:
		var recovered: int=book.events.find_custom(func(entry): return entry.state=="recovered")
		if recovered<0: return "Use at most %d open disruptions; recover one first." % MAX_EVENTS
		book.events.remove_at(recovered)
	var event: Dictionary={"id":int(book.next),"kind":kind,"start":start,"end":start+duration,"response":response,"stations":stations.duplicate(),
		"supplier":supplier,"state":"scheduled","cost":0}
	book.next=int(book.next)+1
	book.events.append(event)
	return "%s disruption %d scheduled from %dm to %dm · response %s." % [kind.capitalize(),event.id,start,event.end,response.replace("_"," ")]

static func active(state: Dictionary, kind: String) -> Dictionary:
	for event in state.get(CONTINUITY,{}).get("events",[]):
		if event.state=="active" and event.kind==kind: return event
	return {}

## A controlled shutdown owns every machine's utility hold while it runs.
static func shutdown_active(state: Dictionary) -> bool:
	return state.get(CONTINUITY,{}).get("events",[]).any(func(event): return event.state=="active" and event.response=="controlled_shutdown")

## Hook from release_paused(): order release under a disruption.
static func release_blocked(model) -> bool:
	if shutdown_active(model.s): return true
	for event in model.s[CONTINUITY].events:
		if event.state!="active": continue
		if event.kind=="systems": return event.response!="manual_fallback" or int(model.s.minute)%2==1
	return false

## Hook from advance_logistics(): dispatch under a transport disruption.
static func dispatch_blocked(model) -> bool:
	if not model.s.has(CONTINUITY): return false
	var event: Dictionary=active(model.s,"transport")
	if event.is_empty(): return false
	return event.response!="manual_fallback" or int(model.s.minute)%2==1

static func snapshot(model) -> Dictionary:
	var supply: Dictionary=model.s.get("supply",{})
	var roles: Dictionary={}
	for role in model.s.get("delegation",{}).get("roles",{}):
		var entry: Dictionary=model.s.delegation.roles[role]
		roles[role]=[int(entry.holder),int(entry.backup),int(entry.limit)]
	return {"orders":model.s.jobs.map(func(job): return [int(job.id),int(job.get("units",1)),str(job.get("bom",[])),int(job.due),int(job.price),str(job.get("customer",job.name))]),
		"received":supply.get("received",[]).duplicate(),"stock":supply.get("stock",[]).duplicate(),"used":supply.get("used",[]).duplicate(),
		"incoming":supply.get("incoming",[]).map(func(delivery): return [str(delivery.supplier),int(delivery.kind),int(delivery.units)]),
		"roles":roles,"lead":[int(model.s.get("business",{}).get("lead",-1)),bool(model.s.get("business",{}).get("lead_authority",false))],
		"stop_work":model.s.stations.map(func(station): return bool(station.get("stop_work",false))),
		"licences":model.s.workers.map(func(worker): return worker.get("licences",[]).duplicate()),
		"quality_hold":bool(model.s.get("quality_hold",false))}

static func start_event(model, event: Dictionary) -> void:
	event.state="active"
	event.snapshot=snapshot(model)
	var held: Array=[]
	if event.response=="controlled_shutdown": held=range(model.s.stations.size())
	elif event.kind=="utilities" and event.response=="shift_work" and not shutdown_active(model.s): held=event.stations
	for index in held: Safety.hold(model.s.stations[int(index)],"utility",int(event.id))
	if event.kind=="supplier" and event.response!="manual_fallback":
		for delivery in model.s.get("supply",{}).get("incoming",[]):
			if delivery.supplier==event.supplier: delivery.arrival=maxi(int(delivery.arrival),int(event.end))
		model.s.supply.incoming.sort_custom(func(a,b): return a.arrival<b.arrival)
	model.log_event("%s disruption %d began · %s." % [event.kind.capitalize(),event.id,event.response.replace("_"," ")])

static func end_event(model, event: Dictionary) -> void:
	event.state="ended"
	for station in model.s.stations:
		if int(station.get("holds",{}).get("utility",-1))==int(event.id): Safety.release(station,"utility")
	model.log_event("%s disruption %d ended. Record the recovery check." % [event.kind.capitalize(),event.id])

## Tick: start and end disruptions; manual fallback costs every minute it runs. Utilities under
## manual fallback keep the named machines on alternate minutes (temporary supply).
static func advance_continuity(model) -> void:
	var minute: int=int(model.s.minute)
	for event in model.s[CONTINUITY].events:
		if event.state=="scheduled" and minute>=int(event.start): start_event(model,event)
		if event.state!="active": continue
		if minute>=int(event.end):
			end_event(model,event)
			continue
		if event.response=="manual_fallback":
			model.spend(FALLBACK_COST,"upkeep")
			event.cost=int(event.cost)+FALLBACK_COST
			if event.kind=="utilities" and not shutdown_active(model.s):
				for index in event.stations:
					if minute%2==1: Safety.hold(model.s.stations[int(index)],"utility",int(event.id))
					else: Safety.release(model.s.stations[int(index)],"utility")
		elif event.kind=="utilities" and event.response!="controlled_shutdown" and not shutdown_active(model.s):
			for index in event.stations: Safety.hold(model.s.stations[int(index)],"utility",int(event.id))

## Recovery check against the snapshot taken when the disruption began.
static func integrity(model, event: Dictionary) -> Dictionary:
	var before: Dictionary=event.snapshot
	var now: Dictionary=snapshot(model)
	var quantities: bool=before.orders.size()==now.orders.size()
	for index in before.orders.size():
		if quantities and (before.orders[index][0]!=now.orders[index][0] or before.orders[index][1]!=now.orders[index][1] or before.orders[index][2]!=now.orders[index][2]): quantities=false
	var received: Array=[]
	for kind in now.received.size():
		received.append(int(now.received[kind])-int(before.received[kind]))
	var waiting: Array=now.incoming.duplicate()
	var arrived: Array=[0,0,0]
	for delivery in before.incoming:
		var found: int=waiting.find(delivery)
		if found>=0: waiting.remove_at(found)
		else: arrived[int(delivery[1])]+=int(delivery[2])
	for kind in arrived.size():
		if kind<received.size() and arrived[kind]>received[kind]: quantities=false
	var commitments: bool=quantities and before.orders.size()==now.orders.size()
	if commitments:
		for index in before.orders.size():
			if before.orders[index].slice(3)!=now.orders[index].slice(3): commitments=false
	var authorisations: bool=before.roles==now.roles and before.lead==now.lead and before.stop_work==now.stop_work and before.licences==now.licences and before.quality_hold==now.quality_hold
	return {"quantities":quantities,"authorisations":authorisations,"commitments":commitments}

static func recover(model, id: int, by: int) -> String:
	var book: Dictionary=model.s.get(CONTINUITY,{})
	var event: Dictionary={}
	for entry in book.get("events",[]):
		if int(entry.id)==id: event=entry
	if event.is_empty() or event.state!="ended": return "Recover after the disruption has ended."
	if not Safety.has_authority(model,by): return "Recovery needs the acting floor lead, general manager or business lead."
	var check: Dictionary=integrity(model,event)
	event.state="recovered"
	event.recovered={"by":by,"minute":int(model.s.minute),"quantities":check.quantities,"authorisations":check.authorisations,"commitments":check.commitments}
	var text: String="Disruption %d recovered by %s · quantities %s · authorisations %s · customer commitments %s." % [id,model.s.workers[by].name,
		"intact" if check.quantities else "CHANGED","intact" if check.authorisations else "CHANGED","intact" if check.commitments else "CHANGED"]
	model.log_event(text)
	return text

## Each response run against the same state, orders and disruption.
static func compare_responses(model, kind: String, start: int, duration: int, minutes: int, stations: Array=[], supplier: String="") -> Dictionary:
	var result: Dictionary={}
	for response in RESPONSES:
		var sample=model.copy_model()
		var error: String=disrupt(sample,kind,start,duration,response,stations,supplier)
		if not error.contains("scheduled"): return {"error":error}
		var event: Dictionary=sample.s[CONTINUITY].events.back()
		var completed: int=int(sample.s.completed)
		var released: int=int(sample.s.released)
		var cash: float=float(sample.s.cash)
		var on_time: int=sample.on_time()
		for minute in minutes:
			if sample.shift_ended(): break
			sample.tick()
		var check: Dictionary=integrity(sample,event) if event.has("snapshot") else {}
		result[response]={"completed":int(sample.s.completed)-completed,"released":int(sample.s.released)-released,
			"on_time":sample.on_time()-on_time,"cost":int(event.cost),"cash":float(sample.s.cash)-cash,"integrity":check}
	return result

# --- Validation ----------------------------------------------------------------------------------

static func valid_state(state: Dictionary) -> bool:
	return valid_maintenance(state) and valid_continuity(state)

static func valid_maintenance(state: Dictionary) -> bool:
	if not state.has(KEY): return state.stations.all(func(station): return not station.get("holds",{}).has("maintenance"))
	var book=state[KEY]
	if not book is Dictionary or book.size()!=6 or not book.get("orders") is Array or book.orders.size()>MAX_ORDERS: return false
	if not Units.whole(book.get("next"),1,1000000) or book.get("policy") not in POLICIES or not Units.whole(book.get("threshold"),1,1000) or not Units.whole(book.get("spent"),0,2147483647): return false
	var checks=book.get("checks")
	if not checks is Array or checks.is_empty() or checks.size()>MAX_CHECKS or not checks.all(func(check): return Safety.note_ok(check)): return false
	var minute: int=int(state.minute)
	var workers: int=state.workers.size()
	var open: Dictionary={}
	var ids: Dictionary={}
	for order in book.orders:
		if not order is Dictionary or not Units.whole(order.get("id"),1,int(book.next)-1) or ids.has(order.id): return false
		ids[order.id]=true
		if not Units.whole(order.get("station"),0,state.stations.size()-1) or order.get("kind") not in KINDS or order.get("state") not in STATES: return false
		if not Units.whole(order.get("opened"),0,minute) or not Units.whole(order.get("due"),int(order.opened),2147483647) or not Units.whole(order.get("downtime"),0,2147483647): return false
		if not Units.whole(order.get("technician"),-1,workers-1) or not Units.whole(order.get("until"),-1,2147483647) or not order.get("spare") is bool: return false
		if not order.get("checks") is Dictionary or not order.get("waiting_for") is String or order.waiting_for.length()>60: return false
		for check in order.checks:
			if check not in checks or not Units.whole(order.checks[check],0,workers-1): return false
		if order.state=="repair" and (int(order.technician)<0 or int(order.until)<0): return false
		if order.state!="restart" and order.state!="closed" and not order.checks.is_empty(): return false
		if order.has("restarted") != (order.state=="closed"): return false
		if order.size()!=(13 if order.has("restarted") else 12): return false
		if order.has("restarted") and (not order.restarted is Dictionary or order.restarted.size()!=2 or not Units.whole(order.restarted.get("by"),0,workers-1) or not Units.whole(order.restarted.get("minute"),0,minute)): return false
		if order.state!="closed":
			if open.has(int(order.station)): return false
			open[int(order.station)]=int(order.id)
	for index in state.stations.size():
		var holds=state.stations[index].get("holds",{})
		if holds.has("maintenance"):
			if int(open.get(index,-1))!=int(holds.maintenance): return false
			if find_state(book,int(holds.maintenance))=="planned": return false
		elif open.has(index) and find_state(book,int(open[index])) in ["waiting","repair","restart"]: return false
	return true

static func find_state(book: Dictionary, id: int) -> String:
	for order in book.orders:
		if int(order.id)==id: return order.state
	return ""

static func valid_continuity(state: Dictionary) -> bool:
	if not state.has(CONTINUITY): return state.stations.all(func(station): return not station.get("holds",{}).has("utility"))
	var book=state[CONTINUITY]
	if not book is Dictionary or book.size()!=2 or not book.get("events") is Array or book.events.size()>MAX_EVENTS or not Units.whole(book.get("next"),1,100000): return false
	var ids: Dictionary={}
	for event in book.events:
		if not event is Dictionary or not Units.whole(event.get("id"),1,int(book.next)-1) or ids.has(event.id): return false
		ids[event.id]=true
		if event.get("kind") not in DISRUPTIONS or event.get("response") not in RESPONSES or event.get("state") not in ["scheduled","active","ended","recovered"]: return false
		if not Units.whole(event.get("start"),0,2147483647) or not Units.whole(event.get("end"),int(event.start)+1,2147483647) or not Units.whole(event.get("cost"),0,2147483647): return false
		if not event.get("stations") is Array or not event.stations.all(func(index): return Units.whole(index,0,state.stations.size()-1)) or not event.get("supplier") is String: return false
		var size: int=9+int(event.has("snapshot"))+int(event.has("recovered"))
		if event.size()!=size or event.has("snapshot")!=(event.state!="scheduled") or event.has("recovered")!=(event.state=="recovered"): return false
		if event.has("snapshot") and (not event.snapshot is Dictionary or event.snapshot.size()!=10): return false
		if event.has("recovered"):
			var r=event.recovered
			if not r is Dictionary or r.size()!=5 or not Units.whole(r.get("by"),0,state.workers.size()-1) or not Units.whole(r.get("minute"),0,int(state.minute)): return false
			for key in ["quantities","authorisations","commitments"]:
				if not r.get(key) is bool: return false
	for station in state.stations:
		var holds=station.get("holds",{})
		if holds.has("utility") and not book.events.any(func(event): return int(event.id)==int(holds.utility) and event.state=="active"): return false
	return true

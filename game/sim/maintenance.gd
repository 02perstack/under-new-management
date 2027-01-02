extends RefCounted
## Maintenance work orders (MF-016, ACC-277) and business continuity (MF-040, ACC-278).
## Model only, in the optional state.maintenance and state.continuity sections; absent means no tick
## cost and the older service/repair buttons behave as before.
##
## Maintenance: a breakdown or a planned service becomes a work order. The machine is held
## (station.holds.maintenance) while the order waits for a technician (a worker with the maintenance
## role) and, for a breakdown, a spare; repair or service then takes its time. A repaired machine stays
## unavailable until every restart check named by the scenario is recorded and a qualified person
## restarts it. Policy "planned" opens a service order when wear reaches the threshold; policy
## "breakdown" waits for the failure. compare_policies runs both on the same orders.
## The manager may mark a machine (station.criticality) and put one work order first (order.priority).
##
## Continuity: a systems outage stops order release, a utilities loss stops the named machines, a
## transport disruption stops dispatch and a supplier loss holds that supplier's deliveries. The
## response is manual fallback (work continues at half pace at a cost per minute), shifting work (the
## affected function stops, the rest carries on) or controlled shutdown (release and every machine stop
## for the duration). Recovery compares a snapshot taken at the start: material and order quantities,
## authorisations (roles, leads, stop-work and licences) and customer commitments must be intact.

const Receipt=preload("res://game/sim/receiving.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const SafetyAuthority=preload("res://game/sim/safety_authority.gd")
const Rooms=preload("res://game/sim/room_abilities.gd")
const Units=preload("res://game/sim/units.gd")
const Draws=preload("res://game/sim/draws.gd")
const Parts=preload("res://game/sim/production_parts.gd")
const PublicCrisis=preload("res://game/sim/public_crisis.gd")
const Outage=preload("res://game/sim/utility_interruption.gd")
const Quote=preload("res://game/sim/quote_model.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const KEY="maintenance"
const CONTINUITY="continuity"
const POLICIES=["breakdown","planned","operator_care"]
## Failure hazard (TPM, #239): cumulative hazard H(x)=(x/SCALE)^SHAPE over effective wear minutes x, so a batch finishing
## between wear x0 and x1 fails with probability 1-exp(H(x0)-H(x1)). A Weibull with SHAPE>1 is the textbook wear-out form
## (NIST/SEMATECH e-Handbook of Statistical Methods, "Weibull distribution"). Both numbers are adjustable teaching values
## inside the stated bounds, not measured facts about any real machine. FAILURE_WEAR stays a hard ceiling.
const HAZARD_SHAPE=3.0
const HAZARD_SCALE=150.0
const SHAPE_RANGE=[1.0,5.0]
const SCALE_RANGE=[50.0,400.0]
## Operator care (autonomous maintenance): every CARE_EVERY minutes a free qualified operator spends CARE_MINUTES on a
## machine; for CARE_EVERY minutes after that, wear adds only CARE_GROWTH of its usual hazard. Wear itself is never reset.
const CARE_EVERY=60
const CARE_MINUTES=5
const CARE_COST=5
const CARE_GROWTH=0.5
const CARE_GROWTH_RANGE=[0.2,1.0]
const CHECK_HORIZON=20
const KINDS=["breakdown","planned","overhaul"]
## A scheduled overhaul (#1286) strips the machine down: longer and dearer than a service, needs spares, and puts
## right every underlying cause of recurring failure. Adjustable teaching values.
const OVERHAUL_TIME=90
const OVERHAUL_COST=400
const OVERHAUL_SPARES=2
const STATES=["planned","waiting","repair","restart","closed"]
const MAX_ORDERS=64
const MAX_HORIZON=8
const MAX_CHECKS=4
const DISRUPTIONS=["systems","utilities","transport","supplier"]
const RESPONSES=["manual_fallback","shift_work","controlled_shutdown"]
const FALLBACK_COST=6
const CRITICALITY=["critical","standard","run_to_failure"]
const CRITICAL_THRESHOLD_PERCENT=75   ## a critical machine is serviced earlier; an adjustable teaching value
const MAX_EVENTS=8
## Recurring failure (#1285): each machine has one underlying cause, keyed to the run seed. Correcting that cause makes
## later wear count for less; any other fix costs money and changes nothing. Adjustable teaching values.
const CAUSES={
	"lubrication":{"label":"starved lubrication","evidence":"The bearing is blued and the grease line is dry.","fix":"Reroute and meter the grease line"},
	"alignment":{"label":"drive misalignment","evidence":"The coupling is worn on one side only.","fix":"Align the drive and shim the mount"},
	"contamination":{"label":"swarf contamination","evidence":"Fine swarf is packed behind a torn seal.","fix":"Replace the seal and fit a chip guard"},
}
const CAUSE_COST=150
const FIXED_GROWTH=0.5
const REPEAT_FAILURES=2

static func configure(model, spec) -> String:
	if not spec is Dictionary: return "Maintenance needs restart checks and a policy."
	var checks=spec.get("restart_checks",["Guards refitted","First piece within tolerance"])
	if not checks is Array or checks.is_empty() or checks.size()>MAX_CHECKS: return "Name 1 to %d restart checks." % MAX_CHECKS
	var names: Array=[]
	for check in checks:
		if not Safety.note_ok(check) or check.length()>60 or check in names: return "Restart checks need distinct names of 1–60 characters."
		names.append(check.strip_edges())
	var policy=spec.get("policy","breakdown")
	if policy not in POLICIES: return "Maintenance policy is breakdown, planned or operator care."
	var threshold=spec.get("threshold",model.SERVICE_INTERVAL)
	if not Units.whole(threshold,1,model.FAILURE_WEAR-1): return "Planned service threshold runs from 1 to %d wear minutes." % (model.FAILURE_WEAR-1)
	model.s[KEY]={"orders":[],"next":1,"checks":names,"policy":policy,"threshold":int(threshold),"spent":0}
	if spec.has("seed"):
		if not Units.whole(spec.seed,0,2147483647): return "The run seed is a whole number from 0."
		model.s[KEY].hazard=fresh_hazard(model,int(spec.seed))
	return ""

# --- Criticality and backlog priority ------------------------------------------------------------

static func criticality(station: Dictionary) -> String:
	return station.get("criticality","standard")

static func set_criticality(model, station: int, mark: String) -> String:
	if station<0 or station>=model.s.stations.size(): return "Select a station first."
	if mark not in CRITICALITY: return "A machine is critical, standard or run to failure."
	var machine: Dictionary=model.s.stations[station]
	if criticality(machine)==mark: return "The machine already has that criticality."
	if mark=="standard": machine.erase("criticality")
	else: machine.criticality=mark
	var text: String="%s is marked %s." % [model.station_name(machine),mark.replace("_"," ")]
	model.log_event(text)
	return text

## Wear minutes at which the planned policy opens a service order; -1 means run to failure.
static func service_threshold(model, station: int) -> int:
	var threshold: int=int(model.s[KEY].threshold)
	match criticality(model.s.stations[station]):
		"critical": return maxi(1,threshold*CRITICAL_THRESHOLD_PERCENT/100)
		"run_to_failure": return -1
	return threshold

## What stops if this machine does: open orders that still need it, and those no other machine can take now.
static func consequence(model, station: int) -> Dictionary:
	var kind: int=int(model.s.stations[station].kind)
	var result: Dictionary={"orders":0,"stopped":0,"due":-1}
	for job in model.s.jobs:
		if kind not in model.remaining_operations(job): continue
		result.orders+=1
		if covered(model,station,job): continue
		result.stopped+=1
		if result.due<0 or int(job.due)<result.due: result.due=int(job.due)
	return result

## Whether another available machine of the same process can take the job.
static func covered(model, station: int, job: Dictionary) -> bool:
	var kind: int=int(model.s.stations[station].kind)
	return range(model.s.stations.size()).any(func(other): return other!=station and int(model.s.stations[other].kind)==kind \
		and Parts.compatible(model.s.stations[other],job) and model.station_available(model.s.stations[other]))

## Open work orders, the manager's first choice on top, then oldest first.
static func backlog(model) -> Array:
	var open: Array=model.s.get(KEY,{}).get("orders",[]).filter(func(order): return order.state!="closed")
	open.sort_custom(ahead)
	return open

static func ahead(a: Dictionary, b: Dictionary) -> bool:
	var first: int=int(a.get("priority",0))
	var second: int=int(b.get("priority",0))
	return first>second if first!=second else int(a.id)<int(b.id)

static func prioritise(model, id: int) -> String:
	var order: Dictionary=find(model,id)
	if order.is_empty() or order.state not in ["planned","waiting"]: return "Only a work order that has not started can be put first."
	var queued: Array=backlog(model).filter(func(entry): return entry.state in ["planned","waiting"])
	if int(queued[0].id)==id: return "That work order is already first."
	order.priority=int(queued[0].get("priority",0))+1
	var text: String="Work order %d is now first in the backlog." % id
	model.log_event(text)
	return text

# --- Keep or replace (#1284) -----------------------------------------------------------------------

## Expected breakdowns and planned services over `minutes` of processing: a machine renewed every `cycle` wear minutes
## or when it fails (renewal-reward, age replacement). Without planned service the cycle ends only in failure.
## shortcut: operator care's slower wear is left out; add it when a comparison must price care.
static func expected_cycles(minutes: int, cycle: int, planned: bool, factor: float=1.0) -> Dictionary:
	var mean: float=0.0
	for wear in cycle: mean+=exp(-cumulative(wear*factor))
	var failing: float=1.0-exp(-cumulative(cycle*factor)) if planned else 1.0
	return {"breakdowns":minutes/mean*failing,"services":minutes/mean*(1.0-failing)}

## Another repair cycle against a new machine over CapitalPlan.HORIZON shifts, each bringing the work now booked
## for this process. A work order restores zero wear, so the two differ in cash, downtime and carrying only.
static func keep_or_replace(model, station: int) -> Dictionary:
	if not model.s.has(KEY) or station<0 or station>=model.s.stations.size(): return {"error":"Enable maintenance work orders and select a machine."}
	var machine: Dictionary=model.s.stations[station]
	var kind: int=int(machine.kind)
	var twins: int=model.s.stations.filter(func(other): return int(other.kind)==kind).size()
	var work: int=mini(model.SHIFT_LENGTH,ceili(float(Quote.committed_load(model).get(kind,0))/twins))
	var threshold: int=service_threshold(model,station)
	var planned: bool=model.s[KEY].policy=="planned" and threshold>=0
	var cycle: int=threshold if planned else model.FAILURE_WEAR
	var repair_time: int=Rooms.repair_minutes(model,model.REPAIR_TIME,model.TYPES[kind])
	var broken: bool=machine.get("broken",false)
	var swap: Dictionary=Capital.option(Capital.options(model,kind,station),"replace")
	var result: Dictionary={"shifts":Capital.HORIZON,"work_per_shift":work,"risk_now":risk(model,station),
		"keep":{"cash_now":model.SPARE_COST if broken else model.SERVICE_COST,"downtime_now":repair_time if broken else model.SERVICE_TIME,"carry":0},
		"replace":{"cash_now":int(swap.cash_now),"downtime_now":int(swap.downtime),"carry":int(swap.per_shift)}}
	for key in ["keep","replace"]:
		var row: Dictionary=result[key]
		var factor: float=cause_factor(model,station) if key=="keep" else 1.0
		var expected: Dictionary=expected_cycles(work*Capital.HORIZON,cycle,planned,factor)
		row.breakdowns=expected.breakdowns
		row.service_cost=roundi(expected.services*model.SERVICE_COST+expected.breakdowns*model.SPARE_COST)
		row.downtime=int(row.downtime_now)+roundi(expected.services*model.SERVICE_TIME+expected.breakdowns*repair_time)
		row.total=int(row.cash_now)+int(row.carry)*Capital.HORIZON+int(row.service_cost)
		row.risk_after=risk_after(0.0,CHECK_HORIZON*factor)
	return result

static func choose_replace(model, station: int, owner: String) -> String:
	if station<0 or station>=model.s.stations.size(): return "Select a station first."
	var kind: int=int(model.s.stations[station].kind)
	if model.s.get(Capital.KEY,{}).get("projects",[]).any(func(project): return project.option=="replace" and int(project.kind)==kind and project.state in ["planned","proving"]):
		return "A replacement project for this process is already open."
	var project: Dictionary=Capital.plan_project(model,"replace",owner,station)
	return project.error if project.has("error") else "%s planned on the capital plan." % project.id

# --- Scheduled overhaul (#1286) --------------------------------------------------------------------

## This shift (from now) and, in a business campaign, the next: booked orders the machine would hold while out, who
## could do the work, and the spares. Read only; orders not yet booked are not counted.
static func overhaul_preview(model, station: int) -> Array:
	if not model.s.has(KEY) or station<0 or station>=model.s.stations.size(): return []
	var kind: int=int(model.s.stations[station].kind)
	var starts: Array=[int(model.s.minute)]
	if model.s.has("business") and not model.is_workplace(): starts.append(maxi(int(model.s.minute),model.shift_limit()))
	var rows: Array=[]
	for index in starts.size():
		var start: int=starts[index]
		var later: bool=index==1
		var held: Array=model.s.jobs.filter(func(job): return kind in model.remaining_operations(job) and not covered(model,station,job) and (not later or int(job.due)>=start))
		rows.append({"next":later,"start":start,"fits":later or start+OVERHAUL_TIME<=model.shift_limit(),
			"held":held.size(),"due_inside":held.filter(func(job): return int(job.due)<=start+OVERHAUL_TIME).size(),
			"technicians":range(model.s.workers.size()).filter(func(worker): return model.s.workers[worker].get("role","")=="maintenance" and model.within_worker_calendar(model.s.workers[worker],start)),
			"spares":int(model.s.get("supply",{}).get("spares",0))})
	return rows

# --- Recurring failure (#1285) ---------------------------------------------------------------------

## Breakdown work orders retained for one machine, oldest first.
static func failures(model, station: int) -> Array:
	return model.s.get(KEY,{}).get("orders",[]).filter(func(order): return int(order.station)==station and order.kind=="breakdown")

static func recurring(model, station: int) -> bool:
	return failures(model,station).size()>=REPEAT_FAILURES

static func true_cause(model, station: int) -> String:
	var run_seed: int=int(model.s.get(KEY,{}).get("hazard",{}).get("seed",0))
	return CAUSES.keys()[int(Draws.unit(run_seed,"failure_cause","station_%d" % station,0)*CAUSES.size())]

static func cause_factor(model, station: int) -> float:
	return FIXED_GROWTH if true_cause(model,station) in model.s.stations[station].get("cause_fixes",[]) else 1.0

static func fix_cause(model, station: int, cause: String) -> String:
	if not model.s.has(KEY) or station<0 or station>=model.s.stations.size(): return "Select a station first."
	if not CAUSES.has(cause): return "Choose one of the suspected causes."
	if not recurring(model,station): return "Investigate after the machine has failed more than once."
	var machine: Dictionary=model.s.stations[station]
	if cause in machine.get("cause_fixes",[]): return "That fix is already in place."
	machine.cause_fixes=machine.get("cause_fixes",[])+[cause]
	model.spend(CAUSE_COST,"upkeep")
	model.s[KEY].spent=int(model.s[KEY].spent)+CAUSE_COST
	var text: String="%s: fix for %s fitted. Later failures will show whether it was the cause." % [model.station_name(machine),CAUSES[cause].label]
	model.log_event(text)
	return text

# --- Failure hazard and operator care --------------------------------------------------------------

## Per station: [events drawn, wear last counted, effective wear, care active until minute].
static func fresh_hazard(model, run_seed: int) -> Dictionary:
	return {"seed":run_seed,"care_minutes":0,"slow":0,"stations":model.s.stations.map(func(_machine): return [0,0,0.0,0])}

## Old saves have no hazard section: read it as seed 0 with every machine at zero events and zero tracked wear.
static func hazard(model) -> Dictionary:
	var book: Dictionary=model.s[KEY]
	if not book.has("hazard"): book.hazard=fresh_hazard(model,0)
	while book.hazard.stations.size()<model.s.stations.size(): book.hazard.stations.append([0,0,0.0,0])
	return book.hazard

static func cumulative(effective_wear: float) -> float:
	return pow(maxf(effective_wear,0.0)/HAZARD_SCALE,HAZARD_SHAPE)

## Chance of failing while effective wear grows by `growth` from x.
static func risk_after(effective_wear: float, growth: float) -> float:
	return 1.0-exp(cumulative(effective_wear)-cumulative(effective_wear+growth))

static func failure_draw(run_seed: int, station: int, event: int) -> float:
	return Draws.unit(run_seed,"machine_failure","station_%d" % station,event)

static func growth_factor(book: Dictionary, entry: Array, minute: int) -> float:
	return CARE_GROWTH if book.policy=="operator_care" and int(entry[3])>minute else 1.0

## Chance of failing in the next `minutes` of processing (read only; nothing is drawn).
static func risk(model, station: int, minutes: int=CHECK_HORIZON) -> float:
	var book: Dictionary=model.s.get(KEY,{})
	var machine: Dictionary=model.s.stations[station]
	if machine.get("broken",false): return 1.0
	if book.is_empty(): return 0.0
	var wear: int=int(machine.get("wear",0))
	var entries: Array=book.get("hazard",{}).get("stations",[])
	var entry: Array=entries[station] if station<entries.size() else [0,0,0.0,0]
	var effective: float=float(entry[2])+wear-int(entry[1]) if wear>=int(entry[1]) else float(wear)
	if wear+minutes>=model.FAILURE_WEAR: return 1.0
	return risk_after(effective,minutes*growth_factor(book,entry,int(model.s.minute))*cause_factor(model,station))

## Called when a batch finishes on a station of a maintained floor: draws this machine's next event.
static func fails(model, station: int) -> bool:
	var book: Dictionary=model.s[KEY]
	var state: Dictionary=hazard(model)
	var entry: Array=state.stations[station]
	var wear: int=int(model.s.stations[station].get("wear",0))
	if wear<int(entry[1]):
		entry[1]=0
		entry[2]=0.0
	var before: float=float(entry[2])
	var after: float=before+float(wear-int(entry[1]))*growth_factor(book,entry,int(model.s.minute))*cause_factor(model,station)
	var draw: float=failure_draw(int(state.seed),station,int(entry[0]))
	entry[0]=int(entry[0])+1
	entry[1]=wear
	entry[2]=after
	if wear>=model.SERVICE_INTERVAL: state.slow=int(state.slow)+8
	return wear>=model.FAILURE_WEAR or draw<risk_after(before,after-before)

## Tick: under operator care a free qualified operator checks each idle machine once per CARE_EVERY minutes.
static func operator_care(model) -> void:
	var book: Dictionary=model.s[KEY]
	var minute: int=int(model.s.minute)
	if book.policy!="operator_care" or minute%CARE_EVERY!=0: return
	var state: Dictionary=hazard(model)
	for index in model.s.stations.size():
		var machine: Dictionary=model.s.stations[index]
		if machine.get("broken",false) or machine.get("holds",{}).has("maintenance") or machine.busy>=0: continue
		for worker in model.s.workers.size():
			if model.s.workers[worker].job>=0 or not qualified(model,worker,index): continue
			state.stations[index][3]=minute+CARE_EVERY
			state.care_minutes=int(state.care_minutes)+CARE_MINUTES
			model.spend(CARE_COST,"upkeep")
			book.spent=int(book.spent)+CARE_COST
			break

## OEE = availability x performance x quality from simulated machine minutes (Lean Enterprise Institute definition:
## https://www.lean.org/lexicon-terms/overall-equipment-effectiveness/; vendor pages such as Vorne's are secondary).
## planned: scheduled machine minutes; downtime: minutes held for maintenance; run: processing minutes; slow: extra minutes
## worn equipment added to processing; rework: processing minutes repeated. Idle time with no work is not a performance loss.
static func oee(planned: int, downtime: int, run: int, slow: int, rework: int) -> Dictionary:
	var availability: float=float(planned-downtime)/float(planned) if planned>0 else 0.0
	var performance: float=float(run-slow)/float(run) if run>0 else 0.0
	var quality: float=float(run-slow-rework)/float(run-slow) if run>slow else 0.0
	return {"availability":availability,"performance":performance,"quality":quality,"oee":availability*performance*quality}

static func open_order(model, station: int, kind: String, due: int=-1) -> Dictionary:
	for order in model.s[KEY].orders:
		if int(order.station)==station and order.state!="closed": return {}
	var book: Dictionary=model.s[KEY]
	if book.orders.size()>=MAX_ORDERS:
		var index: int=book.orders.find(book.orders.filter(func(order): return order.state=="closed").front() if book.orders.any(func(order): return order.state=="closed") else {})
		if index<0: return {}
		book.orders.remove_at(index)
	var order_entry: Dictionary={"id":int(book.next),"station":station,"kind":kind,"opened":int(model.s.minute),"due":maxi(due,int(model.s.minute)),
		"state":"waiting" if kind=="breakdown" else "planned","technician":-1,"until":-1,"spare":false,"checks":{},"downtime":0,"waiting_for":""}
	if kind=="overhaul": order_entry.estimate=OVERHAUL_TIME
	book.next=int(book.next)+1
	book.orders.append(order_entry)
	var machine: Dictionary=model.s.stations[station]
	if order_entry.state=="waiting": Safety.hold(machine,"maintenance",int(order_entry.id))
	model.log_event("Work order %d: %s %s at %s." % [order_entry.id,kind,"repair needed" if kind=="breakdown" else "%s %dm" % ["planned from" if kind=="overhaul" else "service from",order_entry.due],model.station_name(machine)])
	return order_entry

## Planned service request (also what the Service button does when work orders are enabled).
static func plan(model, station: int, minute: int, kind: String="planned") -> String:
	if not model.s.has(KEY): return "Enable maintenance work orders first."
	if not has_technician(model): return "Nobody here has the maintenance role, so this machine would stop and wait. Nothing was planned."
	if station<0 or station>=model.s.stations.size(): return "Select a station first."
	if minute<int(model.s.minute): return "Plan service from the current minute onward."
	var order: Dictionary=open_order(model,station,kind,minute)
	if order.is_empty(): return "This machine already has an open work order."
	return "Work order %d planned for %s from minute %d." % [order.id,model.station_name(model.s.stations[station]),minute]

static func find(model, id: int) -> Dictionary:
	for order in model.s.get(KEY,{}).get("orders",[]):
		if int(order.id)==id: return order
	return {}

## Downtime and breakdowns are counted from work orders, and without a technician none is opened.
const NO_TECHNICIAN="Without a maintenance technician breakdowns are not recorded, so the policies cannot be compared."

## Work orders are done only by a maintenance technician: without one on the crew a held machine never restarts.
static func has_technician(model) -> bool:
	return model.s.workers.any(func(worker): return worker.get("role","")=="maintenance" and not worker.has("departed"))

## With no technician, orders nobody can start are closed and the machine goes back to ordinary floor repair.
static func hand_back(model) -> void:
	for order in model.s[KEY].orders:
		if order.state not in ["planned","waiting"]: continue
		order.state="closed"
		order.waiting_for=""
		Safety.release(model.s.stations[int(order.station)],"maintenance")
		model.log_event("Work order %d closed: nobody here can do it. Service the machine from the floor." % order.id)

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
	operator_care(model)
	var staffed: bool=has_technician(model)
	if not staffed: hand_back(model)
	for index in (model.s.stations.size() if staffed else 0):
		var machine: Dictionary=model.s.stations[index]
		if machine.get("broken",false) and not machine.get("holds",{}).has("maintenance"):
			var existing: Array=book.orders.filter(func(order): return int(order.station)==index and order.state!="closed")
			if existing.is_empty(): open_order(model,index,"breakdown")
			else:
				existing[0].kind="breakdown"
				existing[0].erase("estimate")
				existing[0].state="waiting"
				Safety.hold(machine,"maintenance",int(existing[0].id))
		elif book.policy=="planned" and service_threshold(model,index)>=0 and int(machine.get("wear",0))>=service_threshold(model,index) and not machine.get("broken",false):
			if not book.orders.any(func(order): return int(order.station)==index and order.state!="closed"): open_order(model,index,"planned",minute)
	# Finishing repairs go first so the freed technician goes to the top of the backlog, not the oldest order.
	var queue: Array=book.orders.duplicate()
	queue.sort_custom(func(a,b): return a.state=="repair" if (a.state=="repair")!=(b.state=="repair") else ahead(a,b))
	for order in queue:
		var machine: Dictionary=model.s.stations[int(order.station)]
		match order.state:
			"planned":
				if minute<int(order.due): continue
				# #445: a working machine is not taken off the line for a service that nobody may start.
				if not SafetyAuthority.service_block(model,int(order.station)).is_empty(): note_wait(model,order,"an authorised person")
				elif machine.busy<0 and not machine.has("blocked_job"):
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
				elif not SafetyAuthority.service_block(model,int(order.station)).is_empty():
					note_wait(model,order,"an authorised person")
				elif int(model.s.get("supply",{}).get("spares",0))<spares_needed(order.kind):
					note_wait(model,order,"a spare part")
				else:
					note_wait(model,order,"")
					var minutes: int=model.SERVICE_TIME
					var cost: int=model.SERVICE_COST
					if spares_needed(order.kind)>0:
						model.s.supply.spares=int(model.s.supply.spares)-spares_needed(order.kind)
						order.spare=true
					if order.kind=="overhaul":
						minutes=OVERHAUL_TIME
						cost=OVERHAUL_COST
					if order.kind=="breakdown":
						minutes=Rooms.repair_minutes(model,model.REPAIR_TIME,model.TYPES[int(machine.kind)])
						cost=model.SPARE_COST
					if order.kind=="breakdown":
						if model.s.has("finance") and model.s.finance.has("shift"): model.s.finance.shift.upkeep+=cost
					else: model.spend(cost,"upkeep")
					book.spent=int(book.spent)+cost
					order.technician=technician
					order.until=minute+minutes
					order.state="repair"
					model.log_event("Work order %d: %s started %s at %s, %dm." % [order.id,model.s.workers[technician].name,{"breakdown":"repair","planned":"service","overhaul":"overhaul"}[order.kind],model.station_name(machine),minutes])
			"repair":
				if minute>=int(order.until):
					machine.wear=0
					machine.broken=false
					order.state="restart"
					if order.kind=="overhaul": machine.cause_fixes=CAUSES.keys()
					model.log_event("Work order %d: work finished at %s. Restart checks: %s." % [order.id,model.station_name(machine),", ".join(book.checks)])
		if order.state in ["waiting","repair","restart"]: order.downtime=int(order.downtime)+1

static func spares_needed(kind: String) -> int:
	return {"breakdown":1,"planned":0,"overhaul":OVERHAUL_SPARES}[kind]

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
	if order.has("estimate"): text+=" Planned %dm down, actual %dm." % [int(order.estimate),int(order.downtime)]
	model.log_event(text)
	return text

static func order_lines(model) -> Array:
	var closed: Array=model.s.get(KEY,{}).get("orders",[]).filter(func(order): return order.state=="closed")
	return (backlog(model)+closed).map(func(order): return "WO %d · %s · %s · %s · %dm down%s%s" % [order.id,order.kind,
		model.station_name(model.s.stations[int(order.station)]),order.state,int(order.downtime),(" · planned %dm down" % int(order.estimate)) if order.has("estimate") else "",(" · waits for "+order.waiting_for) if not order.waiting_for.is_empty() else ""])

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
		var worked: int=sample.s.stations.reduce(func(sum, machine): return sum+int(machine.worked),0)
		var slow: int=int(hazard(sample).slow)
		var care: int=int(hazard(sample).care_minutes)
		var rework: int=int(sample.s.get("quality",{}).get("rework_minutes",0))
		var ran: int=0
		for minute in minutes:
			if sample.shift_ended(): break
			sample.tick()
			ran+=1
			crew_restart(sample)
		if not has_technician(sample): return {"error":NO_TECHNICIAN}
		var downtime: int=0
		var breakdowns: int=0
		var planned: int=0
		for order in sample.s[KEY].orders:
			downtime+=int(order.downtime)-int(before.get(int(order.id),0))
			if before.has(int(order.id)): continue
			if order.kind=="breakdown": breakdowns+=1
			else: planned+=1
		worked=sample.s.stations.reduce(func(sum, machine): return sum+int(machine.worked),0)-worked
		rework=int(sample.s.get("quality",{}).get("rework_minutes",0))-rework
		result[policy]={"downtime":downtime,"breakdowns":breakdowns,"planned":planned,"completed":int(sample.s.completed)-completed,
			"on_time":sample.on_time()-on_time,"maintenance_cost":int(sample.s[KEY].spent)-spent,"cash":float(sample.s.cash)-cash,
			"care_minutes":int(hazard(sample).care_minutes)-care,
			"oee":oee(ran*sample.s.stations.size(),downtime,worked,int(hazard(sample).slow)-slow,rework)}
	result.same_orders=true
	return result

## Multi-shift strategy comparison (#118): each policy runs on its own clone for `shifts` business shifts, wear, spares, technician
## time and open orders carrying over. Downtime is accumulated tick by tick (not from retained orders), so log recycling cannot undercount.
## A horizon that stops early reports completed=false with the reason; it is never passed off as a matched multi-shift run.
static func compare_horizon(model, shifts: int) -> Dictionary:
	var result: Dictionary={"requested_shifts":shifts,"matched":true}
	if not model.s.has(KEY) or not model.s.has("business") or shifts<1 or shifts>MAX_HORIZON: return {"error":"Compare 1 to %d shifts in a campaign with maintenance work orders." % MAX_HORIZON}
	var opening: String=""
	for policy in POLICIES:
		var sample=model.copy_model()
		sample.s[KEY].policy=policy
		var state: String=str([sample.s.stations.map(func(machine): return int(machine.get("wear",0))),sample.s[KEY].orders.size(),int(sample.s.supply.get("spares",0)),int(sample.s.minute)])
		if opening.is_empty(): opening=state
		elif opening!=state: result.matched=false
		var row: Dictionary={"shifts_run":0,"minutes":0,"planned_downtime":0,"unplanned_downtime":0,"breakdowns":0,"planned_orders":0,"restarts":0,"completed":0,"on_time":0,
			"maintenance_cost":0,"cash":0.0,"complete":true,"stop_reason":"","opening":state}
		var cash: float=float(sample.s.cash)
		var spent: int=int(sample.s[KEY].spent)
		var seen: Dictionary={}
		var closed: Dictionary={}
		for order in sample.s[KEY].orders:
			seen[int(order.id)]=order.kind
			if order.state=="closed": closed[int(order.id)]=true
		for shift in shifts:
			var guard: int=0
			while has_technician(sample) and not sample.shift_ended() and guard<2*model.SHIFT_LENGTH:
				sample.tick()
				guard+=1
				crew_restart(sample)
				row.minutes+=1
				for order in sample.s[KEY].orders:
					var id: int=int(order.id)
					if not seen.has(id):
						seen[id]=order.kind
						if order.kind=="breakdown": row.breakdowns+=1
						else: row.planned_orders+=1
					elif seen[id]=="planned" and order.kind=="breakdown":
						seen[id]="breakdown"
						row.breakdowns+=1
					if order.state=="closed" and not closed.has(id):
						closed[id]=true
						row.restarts+=1
					if order.state in ["waiting","repair","restart"]:
						if order.kind=="breakdown": row.unplanned_downtime+=1
						else: row.planned_downtime+=1
			if not sample.shift_ended() or not has_technician(sample):
				row.complete=false
				row.stop_reason="shift did not end" if has_technician(sample) else NO_TECHNICIAN
				break
			row.shifts_run+=1
			row.completed+=int(sample.s.completed)
			row.on_time+=sample.on_time()
			if shift<shifts-1:
				var message: String=sample.next_business_shift()
				if not message.begins_with("New shift"):
					row.complete=false
					row.stop_reason=message
					break
		row.maintenance_cost=int(sample.s[KEY].spent)-spent
		row.cash=float(sample.s.cash)-cash
		if not row.complete: result.matched=false
		result[policy]=row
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
		if event.kind=="systems": return event.response!="manual_fallback" or (int(model.s.minute)%2==1 and PublicCrisis.Manual.sure(model).is_empty())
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
	if not PublicCrisis.caught_up(model.s,event): return "Enter the paper slips before recording the recovery."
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
			PublicCrisis.catch_up(sample)
		var check: Dictionary=integrity(sample,event) if event.has("snapshot") else {}
		result[response]={"completed":int(sample.s.completed)-completed,"released":int(sample.s.released)-released,
			"on_time":sample.on_time()-on_time,"cost":int(event.cost),"cash":float(sample.s.cash)-cash,"integrity":check}
	return result

# --- Validation ----------------------------------------------------------------------------------

static func valid_state(state: Dictionary) -> bool:
	return valid_maintenance(state) and valid_continuity(state)

static func valid_maintenance(state: Dictionary) -> bool:
	if not state.stations.all(func(station): return not station.has("criticality") or station.criticality in CRITICALITY): return false
	if not state.stations.all(func(station): return not station.has("cause_fixes") or valid_fixes(station.cause_fixes)): return false
	if not state.has(KEY): return state.stations.all(func(station): return not station.get("holds",{}).has("maintenance"))
	var book=state[KEY]
	if not book is Dictionary or book.size()!=6+int(book.has("hazard")) or not book.get("orders") is Array or book.orders.size()>MAX_ORDERS: return false
	if not Units.whole(book.get("next"),1,1000000) or book.get("policy") not in POLICIES or not Units.whole(book.get("threshold"),1,1000) or not Units.whole(book.get("spent"),0,2147483647): return false
	if book.has("hazard") and not valid_hazard(book.hazard,state.stations.size()): return false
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
			if check not in checks or not Units.whole(order.checks[check],-1,workers-1): return false
		if order.state=="repair" and (int(order.technician)<0 or int(order.until)<0): return false
		if order.state!="restart" and order.state!="closed" and not order.checks.is_empty(): return false
		# An order closed because nobody could start it (hand_back) has no technician and no restart.
		if order.has("restarted") and order.state!="closed" or not order.has("restarted") and order.state=="closed" and int(order.technician)>=0: return false
		if order.has("priority") and not Units.whole(order.priority,1,1000000): return false
		if order.has("estimate") and not Units.whole(order.estimate,1,1440): return false
		if order.size()!=12+int(order.has("restarted"))+int(order.has("priority"))+int(order.has("estimate")): return false
		if order.has("restarted") and (not order.restarted is Dictionary or order.restarted.size()!=2 or not Units.whole(order.restarted.get("by"),-1,workers-1) or not Units.whole(order.restarted.get("minute"),0,minute)): return false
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

static func valid_fixes(fixes) -> bool:
	if not fixes is Array or fixes.is_empty(): return false
	var seen: Dictionary={}
	for cause in fixes:
		if not cause is String or not CAUSES.has(cause) or seen.has(cause): return false
		seen[cause]=true
	return true

static func valid_hazard(state, stations: int) -> bool:
	if not state is Dictionary or state.size()!=4 or not Units.whole(state.get("seed"),0,2147483647) or not Units.whole(state.get("care_minutes"),0,2147483647) or not Units.whole(state.get("slow"),0,2147483647): return false
	var entries=state.get("stations")
	if not entries is Array or entries.size()>stations: return false
	return entries.all(func(entry): return entry is Array and entry.size()==4 and Units.whole(entry[0],0,2147483647) and Units.whole(entry[1],0,2147483647) and (entry[2] is float or entry[2] is int) and entry[2]>=0 and entry[2]<=100000 and Units.whole(entry[3],0,2147483647))

static func find_state(book: Dictionary, id: int) -> String:
	for order in book.orders:
		if int(order.id)==id: return order.state
	return ""

static func valid_continuity(state: Dictionary) -> bool:
	if not state.has(CONTINUITY): return state.stations.all(func(station): return not station.get("holds",{}).has("utility") or Outage.owns(state,station.holds.utility))
	var book=state[CONTINUITY]
	if not book is Dictionary or book.size()!=2 or not book.get("events") is Array or book.events.size()>MAX_EVENTS or not Units.whole(book.get("next"),1,100000): return false
	var ids: Dictionary={}
	for event in book.events:
		if not event is Dictionary or not Units.whole(event.get("id"),1,int(book.next)-1) or ids.has(event.id): return false
		ids[event.id]=true
		if event.get("kind") not in DISRUPTIONS or event.get("response") not in RESPONSES or event.get("state") not in ["scheduled","active","ended","recovered"]: return false
		if not Units.whole(event.get("start"),0,2147483647) or not Units.whole(event.get("end"),int(event.start)+1,2147483647) or not Units.whole(event.get("cost"),0,2147483647): return false
		if not event.get("stations") is Array or not event.stations.all(func(index): return Units.whole(index,0,state.stations.size()-1)) or not event.get("supplier") is String: return false
		var size: int=9+int(event.has("snapshot"))+int(event.has("recovered"))+int(event.has("slips"))+int(event.has("entry"))
		if event.size()!=size or event.has("snapshot")!=(event.state!="scheduled") or event.has("recovered")!=(event.state=="recovered"): return false
		if not PublicCrisis.valid_slips(state,event): return false
		if event.has("snapshot") and (not event.snapshot is Dictionary or event.snapshot.size()!=10): return false
		if event.has("recovered"):
			var r=event.recovered
			if not r is Dictionary or r.size()!=5 or not Units.whole(r.get("by"),-1,state.workers.size()-1) or not Units.whole(r.get("minute"),0,int(state.minute)): return false
			for key in ["quantities","authorisations","commitments"]:
				if not r.get(key) is bool: return false
	for station in state.stations:
		var holds=station.get("holds",{})
		if holds.has("utility") and not Outage.owns(state,holds.utility) and not book.events.any(func(event): return int(event.id)==int(holds.utility) and event.state=="active"): return false
	return true

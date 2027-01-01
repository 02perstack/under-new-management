extends RefCounted
## Integrated plan, daily management meeting and balanced review.
## ACC-224 (MF-030), ACC-225 (MF-031), ACC-226 (MF-033).
##
## plan() puts demand (open orders by due date), promises, production capacity per stage and the
## staffing present (qualified, absent) on one forward estimate: each order's finish is the latest
## of its stages' cumulative work divided by that stage's working machines. For the first order
## that misses its promise it compares overtime, outsourcing, moving other work to the next shift
## and renegotiating the date: cost, qualified coverage, whether the order is then on time and the
## other orders each response helps or makes late.
##
## meeting() lists the exceptions on the floor (orders at risk, broken or worn machines, material
## waits, quality and safety holds, a cash shortage), each with an owner, a due minute, the
## response and its cost; routine responses inside the delegation limit go to the owner, the rest
## are the GM's decisions. hold_meeting() records the actions in state.business.daily_actions and
## review_actions() (next shift) closes each one whose job or floor condition has cleared.
##
## scorecard() balances safety, quality, delivery, cost and people with throughput, queue time,
## first-pass yield, schedule attainment, utilisation, WIP and losses by reason; compare() warns
## when utilisation improves while WIP grows or promises are missed.

const Quote=preload("res://game/sim/quote_model.gd")
const CashOutlook=preload("res://game/sim/cash_outlook.gd")
const Units=preload("res://game/sim/units.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const DEFAULT_LIMIT=500
const OVERTIME_PERCENT=150
const OUTSOURCE_PERCENT=35
const RENEGOTIATE_PERCENT=8
const ACTION_STATES=["open","closed","carried"]
const KINDS=["late_risk","breakdown","service_due","material","quality_hold","safety","cash"]

static func present(model, kind: int) -> Dictionary:
	var names: Array=[]
	var absent: Array=[]
	for worker in model.s.workers:
		if kind not in worker.skills: continue
		if model.within_worker_calendar(worker): names.append(str(worker.name))
		else: absent.append(str(worker.name))
	return {"present":names,"absent":absent}

## Forward estimate: orders in due order, each stage's work queued behind the earlier orders.
static func estimate(model, skip: Array=[], relieve: Dictionary={}) -> Array:
	var orders: Array=model.s.jobs.filter(func(job): return not OrderStatus.is_finished(job) and int(job.id) not in skip)
	orders.sort_custom(func(a,b): return int(a.due)<int(b.due) or (int(a.due)==int(b.due) and int(a.id)<int(b.id)))
	var queued: Dictionary={}
	var rows: Array=[]
	for job in orders:
		var finish: int=int(model.s.minute)
		var stages: Array=[]
		for row in Quote.operation_minutes(model,job):
			var minutes: int=0 if relieve.has(int(job.id)) else int(row.minutes)
			queued[row.kind]=int(queued.get(row.kind,0))+minutes
			var machines: int=maxi(1,int(row.machines))
			finish=maxi(finish,int(model.s.minute)+ceili(float(queued[row.kind])/machines))
			stages.append(int(row.kind))
		finish+=model.CraneBay.lift_minutes(model.s,job)+model.TRANSIT_TIME
		rows.append({"id":int(job.id),"name":job.name,"due":int(job.due),"finish":finish,"late":finish>int(job.due),"price":int(job.price),"stages":stages,
			"customer":str(job.get("customer",""))})
	return rows

static func late_ids(rows: Array) -> Array:
	return rows.filter(func(row): return row.late).map(func(row): return row.id)

static func plan(model) -> Dictionary:
	var rows: Array=estimate(model)
	var capacity: Array=[]
	for kind in model.workplace_stages():
		var working: int=model.s.stations.filter(func(station): return int(station.kind)==int(kind) and not station.get("broken",false)).size()
		var staff: Dictionary=present(model,int(kind))
		capacity.append({"kind":int(kind),"stage":model.TYPES[kind],"machines":working,"minutes":working*maxi(0,model.shift_limit()-int(model.s.minute)),
			"qualified":staff.present,"absent":staff.absent})
	var result: Dictionary={"minute":int(model.s.minute),"demand":rows,"capacity":capacity,"late":late_ids(rows),"at_risk":{},"options":[]}
	var target: Dictionary={}
	for row in rows:
		if row.late:
			target=row
			break
	if target.is_empty(): return result
	result.at_risk=target
	var baseline_late: Array=late_ids(rows)
	var wage: float=Quote.average_wage(model)
	var shortfall: int=int(target.finish)-int(target.due)
	# Overtime: the qualified people at the order's busiest stage stay on for the shortfall.
	var busiest: int=int(target.stages[0]) if not target.stages.is_empty() else 0
	var on_shift: Dictionary=present(model,busiest)
	var overtime: Dictionary={"kind":"overtime","cost":roundi(shortfall*wage*OVERTIME_PERCENT/100.0*maxi(1,on_shift.present.size())),
		"coverage":on_shift.present.duplicate(),"target_on_time":not on_shift.present.is_empty(),"made_late":[],"helped":[],
		"note":"%d minutes of overtime at %s for %s" % [shortfall,model.TYPES[busiest],", ".join(on_shift.present) if not on_shift.present.is_empty() else "nobody qualified"]}
	if not on_shift.present.is_empty(): overtime.helped=[target.id]
	var outsourced: Array=estimate(model,[],{int(target.id):true})
	var outsource: Dictionary={"kind":"outsource","cost":roundi(int(target.price)*OUTSOURCE_PERCENT/100.0),"coverage":["subcontractor"],"target_on_time":true,
		"made_late":late_ids(outsourced).filter(func(id): return id not in baseline_late),
		"helped":baseline_late.filter(func(id): return id not in late_ids(outsourced)),"note":"Subcontract the remaining operations; the floor capacity goes to later orders"}
	# Move the order with the most slack that sits ahead of the target to the next shift.
	var mover: Dictionary={}
	for row in rows:
		if row.id==target.id: break
		if mover.is_empty() or int(row.due)-int(row.finish)>int(mover.due)-int(mover.finish): mover=row
	var move: Dictionary={"kind":"move_shift","cost":0,"coverage":on_shift.present.duplicate(),"target_on_time":false,"made_late":[],"helped":[],"note":"No earlier order can move"}
	if not mover.is_empty():
		var moved: Array=estimate(model,[mover.id])
		var still_late: Array=late_ids(moved)
		move.target_on_time=target.id not in still_late
		move.made_late=[mover.id] if int(mover.due)<=model.shift_limit() else []
		move.helped=baseline_late.filter(func(id): return id not in still_late and id!=mover.id)
		move.note="Move order %02d to the next shift" % (int(mover.id)+1)
	var renegotiate: Dictionary={"kind":"renegotiate","cost":roundi(int(target.price)*RENEGOTIATE_PERCENT/100.0),"coverage":on_shift.present.duplicate(),"target_on_time":true,
		"made_late":[],"helped":[target.id],"new_due":int(target.finish),"note":"Ask %s for minute %d at %d%% off" % [target.customer if not target.customer.is_empty() else "the customer",int(target.finish),RENEGOTIATE_PERCENT]}
	result.options=[overtime,outsource,move,renegotiate]
	return result

# ---------------------------------------------------------------- daily management meeting (MF-031)

static func owner_for(model, role: String, kind: int=-1) -> String:
	for worker in Quote.crew(model):
		if str(worker.get("role",""))==role: return str(worker.name)
	if kind>=0:
		for worker in Quote.crew(model):
			if kind in worker.skills: return str(worker.name)
	var lead: int=int(model.s.get("business",{}).get("lead",-1))
	if lead>=0 and lead<model.s.workers.size(): return str(model.s.workers[lead].name)
	return "GM"

static func limit(model) -> int:
	return int(model.s.get("business",{}).get("delegation_limit",DEFAULT_LIMIT))

static func set_limit(model, amount: int) -> String:
	if not model.s.has("business") or amount<0 or amount>100000: return "Delegation limits are set for a business, $0 to $100,000."
	model.s.business.delegation_limit=amount
	return "Routine responses up to $%d are delegated." % amount

## An unreleased (Backlog) order is held by a shortage as much as a Waiting one: without stock it never starts.
const BLOCKABLE=["Backlog","Waiting"]

static func meeting(model) -> Dictionary:
	var items: Array=[]
	var cap: int=limit(model)
	var add=func(kind: String, ref: String, condition: String, owner: String, due: int, action: String, cost: int, routine: bool):
		var delegated: bool=routine and cost<=cap and owner!="GM"
		items.append({"id":"EX-%02d" % (items.size()+1),"kind":kind,"ref":ref,"condition":condition,"owner":owner if delegated or owner=="GM" else "GM",
			"assignee":owner,"due":due,"action":action,"cost":cost,"delegated":delegated,"requires_gm":not delegated})
	var schedule: Dictionary=plan(model)
	if not schedule.at_risk.is_empty():
		var best: Dictionary={}
		for option in schedule.options:
			if option.target_on_time and option.made_late.is_empty() and (best.is_empty() or int(option.cost)<int(best.cost)): best=option
		var target: Dictionary=schedule.at_risk
		add.call("late_risk","job:%d" % target.id,"Order %02d %s projected at minute %d, due minute %d" % [target.id+1,target.name,target.finish,target.due],
			owner_for(model,"office"),int(target.due),best.get("note","Choose a recovery option"),int(best.get("cost",0)),not best.is_empty())
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		var name: String=model.station_name(station)
		if not model.active_safety_hold(station).is_empty():
			add.call("safety","station:%d" % index,"%s has an open safety incident" % name,"GM",int(model.s.minute),"Verify controls and close the incident",0,false)
		elif station.get("holds",{}).has("report"):
			add.call("safety","station:%d" % index,"%s is stopped for a raised safety concern" % name,"GM",int(model.s.minute),"Investigate, correct and authorise restart; paying never restarts it",0,false)
		elif station.get("broken",false) and int(station.get("service_left",0))==0:
			add.call("breakdown","station:%d" % index,"%s is broken" % name,owner_for(model,"maintenance",int(station.kind)),int(model.s.minute)+model.REPAIR_TIME,"Repair with a spare",model.SPARE_COST,true)
		elif int(station.get("wear",0))>=model.SERVICE_INTERVAL and not station.has("planned_service") and int(station.get("service_left",0))==0:
			add.call("service_due","station:%d" % index,"%s wear %d is above the service interval" % [name,int(station.wear)],owner_for(model,"maintenance",int(station.kind)),
				model.service_deadline(),"Plan preventive service in an idle window",model.SERVICE_COST,true)
	for job in model.s.jobs:
		if job.status not in BLOCKABLE or not model.s.has("supply") or model.ClaimWalk.hides(model,job): continue
		var shortage: String=model.material_shortage(job)
		if shortage.is_empty(): continue
		var kind: int=model.material_kind(job)
		add.call("material","job:%d" % int(job.id),"Order %02d waits: %s" % [int(job.id)+1,shortage],owner_for(model,"logistics"),int(job.due),
			"Buy one lot of %s" % model.MATERIALS[kind],model.material_quote(kind,model.supplier_for(kind)),true)
		break
	if model.s.get("quality_hold",false):
		add.call("quality_hold","floor:quality","Assembly is held for quality containment","GM",int(model.s.minute),"Review the hold evidence and lift or keep it",0,false)
	var cash: Dictionary=CashOutlook.forecast(model)
	if not cash.is_empty() and not cash.shortage.is_empty():
		add.call("cash","floor:cash",cash.shortage.text,"GM",int(cash.shortage.minute),cash.shortage.actions[0].text if not cash.shortage.actions.is_empty() else "Review cash",0,false)
	return {"minute":int(model.s.minute),"limit":cap,"items":items,"gm_decisions":items.filter(func(item): return item.requires_gm),
		"delegated":items.filter(func(item): return item.delegated)}

static func hold_meeting(model) -> Dictionary:
	var held: Dictionary=meeting(model)
	if not model.s.has("business"): return held
	var actions: Array=model.s.business.get("daily_actions",[])
	var shift: int=int(model.s.business.get("shift",1))
	for item in held.items:
		var record: Dictionary=item.duplicate(true)
		record.id="DA-%03d" % (actions.size()+1)
		record.shift=shift
		record.minute=int(model.s.minute)
		record.state="open"
		if item.delegated and item.kind in CARRIES: record.auto=true
		actions.append(record)
	model.s.business.daily_actions=actions
	hand_over(model)
	return held

const RETRY_MINUTES=5

## G-084: what the meeting delegated is done by its owner, without the player pressing each one. Work that cannot start yet
## (the machine is running, the part is on its way) is tried again while the shift runs.
static func hand_over(model, kinds: Array=CARRIES) -> void:
	if model.shift_ended(): return
	var actions: Array=model.s.business.get("daily_actions",[])
	for action in actions:
		if action.kind not in kinds or not action.get("auto",false) or action.has("done_at") or action.state=="closed" or not condition_holds(model,action): continue
		# A second meeting may list the same trouble again before the first answer has worked.
		if actions.any(func(other): return other.has("done_at") and other.state!="closed" and other.kind==action.kind and other.ref==action.ref and int(other.shift)==int(action.shift)): continue
		if action.kind=="material":
			var kind: int=model.material_kind(model.s.jobs[str(action.ref).get_slice(":",1).to_int()])
			if model.s.supply.incoming.any(func(delivery): return int(delivery.kind)==kind): continue
			if model.ShiftIntent.asks(model,"buy"): # #1589
				model.ShiftIntent.ask(model,kind)
				continue
		elif model.ShiftIntent.asks(model,model.ShiftIntent.line_for(action.kind)): continue # the page tells the learner itself, and no spare is bought
		if action.kind=="breakdown" and int(model.s.supply.get("spares",0))==0 and int(model.s.supply.get("spare_due",0))==0: model.buy_spare()
		carry_out(model,action.id)

static func advance(model) -> void:
	if not model.s.get("business",{}).has("daily_actions"): return
	if int(model.s.minute)%RETRY_MINUTES==0: hand_over(model)
	elif model.ShiftIntent.asks(model,"buy"): hand_over(model,["material"]) # a request stands under Alerts at every minute

## What the owners did this shift, for the evening report.
static func done_this_shift(model) -> Array:
	return model.s.get("business",{}).get("daily_actions",[]).filter(func(action): return action.get("auto",false) and int(action.get("done_at",-1))>=model.shift_start())

static func condition_holds(model, action: Dictionary) -> bool:
	var ref: String=action.ref
	var target: int=ref.get_slice(":",1).to_int()
	match action.kind:
		"late_risk":
			if target<0 or target>=model.s.jobs.size(): return false
			var job: Dictionary=model.s.jobs[target]
			if job.status=="Delivered": return false
			for row in estimate(model):
				if row.id==target: return row.late
			return false
		"material":
			if target<0 or target>=model.s.jobs.size(): return false
			return model.s.jobs[target].status in BLOCKABLE and not model.material_shortage(model.s.jobs[target]).is_empty()
		"breakdown": return target<model.s.stations.size() and model.s.stations[target].get("broken",false)
		"service_due": return target<model.s.stations.size() and int(model.s.stations[target].get("wear",0))>=model.SERVICE_INTERVAL
		"safety": return target<model.s.stations.size() and (not model.active_safety_hold(model.s.stations[target]).is_empty() or model.s.stations[target].get("holds",{}).has("report"))
		"quality_hold": return model.s.get("quality_hold",false)
		"cash":
			var cash: Dictionary=CashOutlook.forecast(model)
			return not cash.is_empty() and not cash.shortage.is_empty()
	return false

## Actions the game can carry out with one real command. Safety, quality, cash and late orders need a judgement on their own pages.
const CARRIES=["material","breakdown","service_due"]

## The owner does the work: the same command the player could run, so the shift changes only if it succeeds.
static func carry_out(model, id: String) -> String:
	for action in model.s.get("business",{}).get("daily_actions",[]):
		if action.id!=id: continue
		if action.state=="closed" or action.has("done_at") or action.kind not in CARRIES or not condition_holds(model,action): break
		var target: int=str(action.ref).get_slice(":",1).to_int()
		var before: int=model.s.hash()
		var result: String=model.buy_material(model.material_kind(model.s.jobs[target])) if action.kind=="material" else model.service_station(target)
		if model.s.hash()!=before:
			action.done_at=int(model.s.minute)
			model.log_event("%s carried out %s." % [action.owner,id])
		return result
	return "There is nothing left to carry out for %s." % id

## Review the open actions: cleared conditions close; still-open ones from an earlier shift carry.
static func review_actions(model) -> Array:
	var rows: Array=[]
	var shift: int=int(model.s.get("business",{}).get("shift",1))
	for action in model.s.get("business",{}).get("daily_actions",[]):
		if action.state=="closed": continue
		var holds: bool=condition_holds(model,action)
		if not holds:
			action.state="closed"
			action.closed_at=int(model.s.minute)
		elif shift>int(action.shift): action.state="carried"
		var trace: String=action.ref
		var target: int=action.ref.get_slice(":",1).to_int()
		if action.ref.begins_with("job:") and target<model.s.jobs.size(): trace="Order %02d %s (%s)" % [target+1,model.s.jobs[target].name,model.s.jobs[target].status]
		elif action.ref.begins_with("station:") and target<model.s.stations.size(): trace=model.station_name(model.s.stations[target])
		rows.append({"id":action.id,"owner":action.owner,"assignee":action.assignee,"action":action.action,"state":action.state,"trace":trace,"due":action.due,
			"can_carry":action.state!="closed" and action.kind in CARRIES and not action.has("done_at")})
	return rows

static func valid_actions(state: Dictionary) -> bool:
	var business=state.get("business",{})
	if not business is Dictionary: return false
	if business.has("delegation_limit") and not Units.whole(business.delegation_limit,0,100000): return false
	if not business.has("daily_actions"): return true
	if not business.daily_actions is Array: return false
	for action in business.daily_actions:
		if not action is Dictionary or action.get("kind") not in KINDS or action.get("state") not in ACTION_STATES: return false
		if not action.get("ref") is String or not action.get("owner") is String or not action.get("action") is String: return false
		if not Units.whole(action.get("due"),0,2147483647) or not Units.whole(action.get("shift"),1,1000000) or not action.get("delegated") is bool: return false
		if action.state=="closed" and not Units.whole(action.get("closed_at"),0,2147483647): return false
	return true

# ---------------------------------------------------------------- balanced review (MF-033)

static func scorecard(model) -> Dictionary:
	var state: Dictionary=model.s
	var start: int=model.shift_start()
	var worked: int=0
	var broken: int=0
	var servicing: int=0
	var idle_starved: int=0
	for station in state.stations:
		worked+=int(station.worked)
		if station.get("broken",false): broken+=1
		if int(station.get("service_left",0))>0: servicing+=1
		if int(station.busy)<0 and not station.get("broken",false): idle_starved+=1
	var stations: int=maxi(1,state.stations.size())
	var due_so_far: int=0
	var missed: int=0
	var queue: int=0
	var wip: int=model.FlowMetrics.floor_counts(model).wip
	for job in state.jobs:
		if int(job.due)<=int(state.minute) and int(job.due)>start:
			due_so_far+=1
			if job.status!="Delivered" or int(job.finished)>int(job.due): missed+=1
		queue+=int(job.get("wait",0))
	var quality: Dictionary=model.quality_metrics()
	var checks: int=int(quality.get("first_checks",0))
	var finance: Dictionary=model.shift_finances() if state.has("finance") else {}
	var incidents: int=0
	for station in state.stations:
		if not model.active_safety_hold(station).is_empty(): incidents+=1
	return {"minute":int(state.minute),
		"safety":{"open_incidents":incidents,"stop_work":state.stations.filter(func(station): return station.get("stop_work",false)).size()},
		"quality":{"first_pass_yield":float(quality.get("first_passes",0))/checks if checks>0 else 1.0,"rework_minutes":int(quality.get("rework_minutes",0))},
		"delivery":{"due":due_so_far,"missed":missed,"schedule_attainment":float(due_so_far-missed)/due_so_far if due_so_far>0 else 1.0,"throughput":int(state.completed)},
		"cost":{"spending":float(finance.get("spending",0.0)),"per_delivery":float(finance.get("spending",0.0))/maxi(1,int(state.completed)),
			"operating_result":float(finance.get("operating_result",0.0))},
		"people":{"crew":Quote.crew(model).size(),"training":int(state.get("training",0))},
		"utilisation":float(worked)/(stations*float(maxi(1,int(state.minute)))),
		"wip":wip,"queue_minutes":queue,
		"losses":{"breakdown":broken,"service":servicing,"idle":idle_starved}}

static func compare(before: Dictionary, after: Dictionary) -> Array:
	var warnings: Array=[]
	if float(after.utilisation)>float(before.utilisation):
		var rise: String="Utilisation rose from %d%% to %d%%" % [roundi(100*float(before.utilisation)),roundi(100*float(after.utilisation))]
		if int(after.wip)>int(before.wip): warnings.append("%s while work in progress grew from %d to %d batches." % [rise,int(before.wip),int(after.wip)])
		if int(after.delivery.missed)>int(before.delivery.missed): warnings.append("%s while missed promises grew from %d to %d." % [rise,int(before.delivery.missed),int(after.delivery.missed)])
		if int(after.queue_minutes)>int(before.queue_minutes): warnings.append("%s while queue time grew from %dm to %dm." % [rise,int(before.queue_minutes),int(after.queue_minutes)])
	return warnings

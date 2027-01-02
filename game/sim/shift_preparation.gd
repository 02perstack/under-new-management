extends RefCounted
## Epic #1516: what a manager can do before the work of a shift starts. Stored in the optional state.preparation:
##   failures (#1717): the crew supposes that the shift has failed and names the reasons; the manager takes one precaution
##   signals  (#1720): the number or event that ends the plan, who holds it, and whether the manager then stopped
##   repeats  (#1723): two people say the plan back, and one point is corrected
##   spare    (#1726): a second way for the weakest point, paid for every shift whether it is needed or not
## Talks take people off the floor for real minutes; every precaution and every spare plan is an existing command of the
## game. Nothing here predicts: a reason is judged by what the orders, machines and people did. Fictional balance numbers.

const Units=preload("res://game/sim/units.gd")
const Draws=preload("res://game/sim/draws.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Huddle=preload("res://game/sim/huddle.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const People=preload("res://game/sim/people.gd")
const Rules=preload("res://game/sim/operating_rules.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const KEY="preparation"
const MAX_RECORDS=30
## Preparation belongs before the work; the first minutes are still allowed for a floor that runs on by itself.
const OPENING_MINUTES=5

static func read(model) -> Dictionary: return model.s.get(KEY,{})

static func shift(model) -> int: return int(model.s.get("business",{}).get("shift",1))

## "" while the shift is opening, else the reason why it is too late or too early to prepare.
static func opening_refusal(model) -> String:
	if not model.s.has("business"): return "Preparation belongs to a running business."
	if model.shift_ended(): return "Open the next shift first. Then prepare before the work starts."
	if int(model.s.minute)-model.shift_start()>OPENING_MINUTES: return "The work has started. Prepare again when the next shift opens."
	return ""

## People who are at work today, also while they still change into their work clothes.
static func crew(model) -> Array:
	return range(model.s.workers.size()).filter(func(at):
		var worker: Dictionary=model.s.workers[at]
		return not worker.has("departed") and not worker.has("temporary") and not absent_now(model,worker) and not model.gone_home(worker))

## A longer absence, not a talk: a huddle or a preparation lasts 30 minutes at the most.
static func absent_now(model, worker: Dictionary) -> bool:
	return worker.has("departed") or model.window_active(worker.get("personal_leave",[])) \
		or model.window_active(worker.get("incident_absences",[]).filter(func(window): return int(window[1])-int(window[0])>Huddle.MAX_MINUTES))

static func can_run(model, step: int) -> Array:
	return crew(model).filter(func(at): return step in model.s.workers[at].skills)

## Takes people off the floor, one talk after the other.
static func leave_floor(model, people: Array, minutes: int) -> void:
	for at in people:
		var windows: Array=model.s.workers[at].get_or_add("incident_absences",[])
		var start: int=int(model.s.minute)
		for window in windows:
			if int(window[0])<=start and int(window[1])>start: start=int(window[1])
		windows.append([start,start+minutes])
		windows.sort_custom(func(a,b): return a[0]<b[0])

static func add(model, list: String, record: Dictionary) -> void:
	var rows: Array=model.s.get_or_add(KEY,{}).get_or_add(list,[])
	rows.append(record)
	if rows.size()>MAX_RECORDS: rows.pop_front()

## This shift's record of a list, or {}.
static func today(model, list: String) -> Dictionary:
	var rows: Array=read(model).get(list,[])
	return rows.back() if not rows.is_empty() and int(rows.back().shift)==shift(model) else {}

static func open_jobs(model) -> Array:
	return model.s.jobs.filter(func(job): return not job.has("component_for") and not OrderStatus.is_finished(job) and job.status!="Scheduled")

# ---------------------------------------------------------------- the failure imagined first (#1717)

const ASK_MINUTES=4
const ELSEWHERE=-3 ## the plan named somebody who works at another site now; -1 is nobody
const REASONS=["machine","away","material","late","rework"]
## Known: it is so already. Guessed: a number points to it. Hoped: nothing points to it, and nothing stands against it.
const SURE=["known","guessed","hoped"]
const TIGHT_MINUTES=30
const SHORT_MINUTES=10
const ACTIONS=["service","repair","spare","train","buy","policy","cap","later","coach"]

## What could make this shift fail, read from the floor itself: one reason of each kind that applies, each told by the
## person who is nearest to it. `ref` is a machine, person, material or order; `a` and `b` are the numbers behind it.
static func reasons(model) -> Array:
	var found: Array=[]
	var here: Array=crew(model)
	var told: Array=[]
	var tell=func(kind: String, sure: String, ref: int, step: int, a: int, b: int, near: Array):
		var free: Array=(near+here).filter(func(at): return at not in told)
		if free.is_empty(): return
		told.append(free[0])
		found.append({"kind":kind,"sure":sure,"who":free[0],"ref":ref,"step":step,"a":a,"b":b,"base":held(model,kind,step)})
	var jobs: Array=open_jobs(model)
	var steps: Array=model.workplace_stages()
	var machine: int=-1
	for at in model.s.stations.size():
		var station: Dictionary=model.s.stations[at]
		if machine<0 or worn(station)>worn(model.s.stations[machine]): machine=at
	if machine>=0 and model.s.has("supply"):
		var station: Dictionary=model.s.stations[machine]
		tell.call("machine","known" if station.get("broken",false) else ("guessed" if int(station.get("wear",0))>=model.SERVICE_INTERVAL/2 else "hoped"),
			machine,int(station.kind),int(station.get("wear",0)),model.FAILURE_WEAR,can_run(model,int(station.kind)))
	var thin: int=-1
	for step in steps:
		if can_run(model,step).is_empty() or not jobs.any(func(job): return step in model.remaining_operations(job)): continue
		if thin<0 or can_run(model,step).size()<can_run(model,thin).size(): thin=step
	if thin>=0:
		var able: Array=can_run(model,thin)
		tell.call("away","guessed" if able.size()==1 else "hoped",able[0],thin,able.size()-1,0,able)
	if model.s.has("supply"):
		var row: Dictionary=scarcest(model)
		if not row.is_empty(): tell.call("material","known" if row.have<row.need else ("guessed" if row.have-row.need<model.SUPPLY_LOT else "hoped"),row.kind,-1,row.need,row.have,[])
	var first: Dictionary={}
	for row in Daily.estimate(model):
		if first.is_empty() or int(row.due)-int(row.finish)<int(first.due)-int(first.finish): first=row
	if not first.is_empty():
		var spare: int=int(first.due)-int(first.finish)
		tell.call("late","known" if spare<0 else ("guessed" if spare<TIGHT_MINUTES else "hoped"),int(first.id),-1,spare,int(first.due),[])
	var custom: Array=jobs.filter(func(job): return int(job.get("spec",0))==2)
	if not custom.is_empty(): tell.call("rework","guessed",int(custom[0].id),-1,custom.size(),0,can_run(model,model.ASSEMBLY))
	return found

static func worn(station: Dictionary) -> int:
	return 100000 if station.get("broken",false) else int(station.get("wear",0))

## The material with the least to spare for the orders not started yet: {kind, need, have}; {} when none is needed.
static func scarcest(model) -> Dictionary:
	var need: Array=[0,0,0]
	for job in open_jobs(model):
		if not OrderStatus.is_unreleased(job): continue
		var bill: Array=model.order_bill(job)
		for kind in need.size(): need[kind]+=int(bill[kind])
	var worst: Dictionary={}
	for kind in need.size():
		if need[kind]==0: continue
		var have: int=model.usable_stock(kind)
		for delivery in model.s.supply.incoming: if int(delivery.kind)==kind: have+=int(delivery.units)
		if worst.is_empty() or have-need[kind]<worst.have-worst.need: worst={"kind":kind,"need":need[kind],"have":have}
	return worst

## Minutes that orders have waited for this kind of trouble so far, from the orders' own record (wait_causes.gd).
static func held(model, kind: String, step: int) -> int:
	var word: String={"machine":"broken","material":"material"}.get(kind,"")
	if word.is_empty(): return 0
	var total: int=0
	for job in model.s.jobs:
		for key in job.get("held",{}):
			if key.get_slice(":",1)==word and (step<0 or int(key.get_slice(":",0))==step): total+=int(job.held[key])
	return total

static func ask(model) -> String:
	var no: String=opening_refusal(model)
	if not no.is_empty(): return no
	if not today(model,"failures").is_empty(): return "The crew has named its reasons for this shift."
	var found: Array=reasons(model)
	if found.is_empty(): return "Nobody is here who could name a reason."
	var people: Array=found.map(func(reason): return reason.who)
	leave_floor(model,people,ASK_MINUTES)
	add(model,"failures",{"shift":shift(model),"minute":int(model.s.minute),"minutes":ASK_MINUTES*people.size(),"reasons":found,"choice":-1,"action":"","cost":0,"judged":false})
	model.log_event("The crew named %d reasons why this shift could fail: %d person-minutes." % [found.size(),ASK_MINUTES*people.size()])
	return "The crew has named its reasons. Choose the most likely one."

## The cheapest thing in the game that works against this reason: {action, cost, value}; {} when there is none.
static func precaution(model, reason: Dictionary) -> Dictionary:
	var ref: int=int(reason.ref)
	match reason.kind:
		"machine":
			if ref>=model.s.stations.size(): return {}
			var station: Dictionary=model.s.stations[ref]
			if int(station.get("service_left",0))>0 or station.has("planned_service"): return {}
			var part: bool=int(model.s.supply.get("spares",0))>0
			if station.get("broken",false) and part: return {"action":"repair","cost":0,"value":model.REPAIR_TIME}
			if int(station.get("wear",0))>=model.SERVICE_INTERVAL/2 and not station.get("broken",false): return {"action":"service","cost":model.SERVICE_COST,"value":model.SERVICE_TIME}
			if not part and int(model.s.supply.get("spare_due",0))==0: return {"action":"spare","cost":model.SPARE_COST,"value":0}
		"away":
			var pupil: int=pupil_for(model,int(reason.step))
			if int(reason.a)==0 and pupil>=0: return {"action":"train","cost":300,"value":pupil}
		"material": return {"action":"buy","cost":model.material_quote(ref,model.supplier_for(ref)),"value":ref}
		"late":
			if model.s.policy!=model.POLICIES[0]: return {"action":"policy","cost":0,"value":0}
			var later: Dictionary=model.later_date(ref)
			if not later.has("error"): return {"action":"later","cost":int(later.discount),"value":int(later.due)}
			if int(model.s.cap)>model.MIN_WIP_CAP: return {"action":"cap","cost":0,"value":int(model.s.cap)-1}
		"rework":
			if model.s.has("business") and int(model.s.business.get("coach_until",0))==0 and not can_run(model,model.ASSEMBLY).is_empty(): return {"action":"coach","cost":0,"value":18}
	return {}

## Somebody whose next course is this step, the least busy one first; -1 with nobody.
static func pupil_for(model, step: int) -> int:
	var best: int=-1
	for at in crew(model):
		var worker: Dictionary=model.s.workers[at]
		var gaps: Array=model.training_gaps(worker)
		if worker.job!=-1 or worker.training>0 or gaps.is_empty() or int(gaps[0])!=step: continue
		if best<0 or int(worker.worked)<int(model.s.workers[best].worked): best=at
	return best

## The manager calls one reason the most likely and takes its precaution. One a shift: the others stay as they are.
static func choose(model, at: int) -> String:
	var no: String=opening_refusal(model)
	if not no.is_empty(): return no
	var record: Dictionary=today(model,"failures")
	if record.is_empty() or at<0 or at>=record.reasons.size(): return "Ask the crew for reasons first."
	if int(record.choice)>=0: return "You have taken your one precaution for this shift."
	var reason: Dictionary=record.reasons[at]
	var plan: Dictionary=precaution(model,reason)
	if plan.is_empty(): return "There is nothing cheap to do against this reason now."
	var before: int=model.s.hash()
	var result: String=""
	match plan.action:
		"service":
			result=model.service_station(int(reason.ref))
			if model.s.hash()==before: result=model.schedule_station_service(int(reason.ref),int(model.s.minute)+1) # the machine still has yesterday's batch
		"repair": result=model.service_station(int(reason.ref))
		"spare": result=model.buy_spare()
		"train": result=model.train(int(plan.value))
		"buy": result=model.buy_material(int(reason.ref))
		"policy": result=model.set_dispatch_policy(model.POLICIES[0])
		"cap": result=model.set_wip_cap(int(plan.value))
		"later": result=model.ask_later_date(int(reason.ref))
		"coach": result=model.coach_setup()
	if model.s.hash()==before: return result
	record.choice=at
	record.action=plan.action
	record.cost=int(plan.cost)
	model.log_event("One precaution is taken. %s watches this reason today." % model.s.workers[int(reason.who)].name)
	return "Precaution taken. The other reasons stay open, and the evening shows which one came true."

## Did it happen, and did it hurt? Read from the orders, the machines and the people, never drawn.
static func came_true(model, record: Dictionary, reason: Dictionary) -> bool:
	match reason.kind:
		"machine":
			var ref: int=int(reason.ref)
			return held(model,"machine",int(reason.step))>int(reason.base) or (ref<model.s.stations.size() and int(model.s.stations[ref].kind)==int(reason.step) and model.s.stations[ref].get("broken",false))
		"away": return int(reason.ref)<0 or absent_minutes(model,int(reason.ref),int(record.minute))>=SHORT_MINUTES
		"material": return held(model,"material",-1)-int(reason.base)>=SHORT_MINUTES
		"late": return overdue(model,model.s.jobs[int(reason.ref)])
		"rework": return int(model.s.get("business",{}).get("defects",0))>0
	return false

static func overdue(model, job: Dictionary) -> bool:
	return int(job.finished)>int(job.due) if job.status=="Delivered" else int(model.s.minute)>int(job.due)

static func absent_minutes(model, index: int, from: int) -> int:
	var worker: Dictionary=model.s.workers[index]
	var now: int=int(model.s.minute)
	if worker.has("departed"): return maxi(0,now-maxi(from,int(worker.departed.get("minute",from))))
	var total: int=0
	for window in worker.get("personal_leave",[])+worker.get("incident_absences",[]).filter(func(each): return int(each[1])-int(each[0])>Huddle.MAX_MINUTES):
		total+=maxi(0,mini(now,int(window[1]))-maxi(from,int(window[0])))
	return total

static func judge(model, record: Dictionary) -> void:
	for reason in record.reasons: reason.happened=came_true(model,record,reason)
	record.judged=true
	var count: int=record.reasons.filter(func(reason): return reason.happened).size()
	model.log_event("%d of the %d reasons the crew named came true." % [count,record.reasons.size()])

# ---------------------------------------------------------------- the signal to stop (#1720)

## Each signal and the numbers it can have; an event has none.
const SIGNALS={"late":[1,2,3,4],"cash":[0,1000,2000,5000],"behind":[1,2,3,4,5,6],"rework":[1,2,3],"broken":[0],"safety":[0]}
## The turning point: after half of the shift there is no time left for another plan.
const TURNING_POINT=110
## How long after the signal a stop still counts as keeping the word.
const GRACE_MINUTES=15
const KEPT_TRUST=3
const BROKEN_TRUST=-6
const VERDICTS=["open","unused","short","kept","late","broken"]

## The plans a signal can end: how the floor is run now, and every operating rule that is on.
static func plans(model) -> Array:
	var found: Array=[] if model.s.get("release_paused",false) else ["floor"]
	if model.s.has("supply"):
		for kind in model.MATERIALS.size(): if Rules.rule(model,kind).get("on",false): found.append("rule:%d" % kind)
	return found

static func set_signal(model, plan: String, kind: String, value: int, holder: int, everybody: bool) -> String:
	if not model.s.has("business") or model.shift_ended(): return "Agree a stop signal in an open shift."
	if not today(model,"signals").is_empty(): return "The signal for this shift is agreed. It cannot be moved now: that is what it is for."
	if plan not in plans(model): return "Choose a plan that is running."
	if not SIGNALS.has(kind) or value not in SIGNALS[kind]: return "Choose one of the signals."
	if holder not in crew(model): return "Choose a colleague who is here to hold the signal."
	var record: Dictionary={"shift":shift(model),"minute":int(model.s.minute),"plan":plan,"kind":kind,"value":value,"holder":holder,
		"told":crew(model) if everybody else [holder],"mark":settings(model),"reached":-1,"stopped":-1,"state":"open"}
	if signal_reached(model,record): return "This has happened already. Choose a signal that still lies ahead."
	add(model,"signals",record)
	model.log_event("A stop signal is agreed. %s holds it." % model.s.workers[holder].name)
	return "The stop signal is agreed. You will be reminded when it comes."

## The choices that make up the way the floor is run. As text, so that a saved game compares equal.
static func settings(model) -> String:
	return "%d|%s|%s|%s" % [int(model.s.cap),model.s.policy,",".join(model.s.get("crew_plan",model.empty_crew_plan()).map(func(at): return str(int(at)))),model.s.get("release_rule","Standard")]

static func signal_reached(model, record: Dictionary) -> bool:
	var value: int=int(record.value)
	match record.kind:
		"late": return late_orders(model)>=value
		"cash": return float(model.s.cash)<value
		"behind": return int(model.s.minute)-model.shift_start()>=TURNING_POINT and int(model.s.completed)<value
		"rework": return int(model.s.business.get("defects",0))>=value
		"broken": return model.s.stations.any(func(station): return station.get("broken",false))
		"safety": return model.s.stations.any(func(station): return station.get("holds",{}).has("report") or station.get("stop_work",false) or not model.active_safety_hold(station).is_empty())
	return false

## Orders promised for this shift that are late.
static func late_orders(model) -> int:
	return model.s.jobs.filter(func(job): return not job.has("component_for") and job.status!="Scheduled" and int(job.due)>=model.shift_start() and int(job.due)<=int(model.s.minute) and overdue(model,job)).size()

static func plan_stopped(model, record: Dictionary) -> bool:
	if record.plan=="floor": return model.s.get("release_paused",false) or settings(model)!=record.mark
	return not Rules.rule(model,int(record.plan.get_slice(":",1))).get("on",false)

## The stop itself: no new order goes to the floor, or the rule is switched off.
static func stop_plan(model) -> String:
	var record: Dictionary=today(model,"signals")
	if record.is_empty() or model.shift_ended() or plan_stopped(model,record): return "There is no plan left to stop."
	var result: String=model.toggle_release_pause() if record.plan=="floor" else Rules.switch_off(model,int(record.plan.get_slice(":",1)))
	watch_signal(model,record)
	return result if not result.is_empty() else "The rule is switched off."

## True in the minute in which the signal comes, for the reminder.
static func signal_now(model) -> bool: return comes_now(model,today(model,"signals"))

## The name of the site out of view whose signal comes in this minute, or "".
static func signal_elsewhere(model) -> String:
	var parked: Dictionary=model.SiteMarket.data(model.s).get("parked",{})
	for id in parked:
		for record in parked[id].floor.get(KEY,{}).get("signals",[]).slice(-1):
			if int(record.shift)==shift(model) and comes_now(model,record): return str(model.SiteMarket.record(model.s,id).name)
	return ""

static func comes_now(model, record: Dictionary) -> bool:
	return not record.is_empty() and int(record.reached)==int(model.s.minute) and int(record.stopped)<0

static func watch_signal(model, record: Dictionary) -> void:
	if record.state!="open": return
	var now: int=int(model.s.minute)
	if int(record.reached)<0 and int(record.shift)==shift(model) and signal_reached(model,record):
		record.reached=now
		model.log_event("%s says that the stop signal is here." % model.s.workers[int(record.holder)].name)
	if int(record.reached)>=0 and int(record.stopped)<0 and int(record.shift)==shift(model) and plan_stopped(model,record): record.stopped=now
	var over: bool=model.shift_ended() or int(record.shift)<shift(model)
	if int(record.stopped)>=0: settle_signal(model,record,"kept" if int(record.stopped)-int(record.reached)<=GRACE_MINUTES else "late")
	elif over and int(record.reached)<0: record.state="unused"
	elif over: settle_signal(model,record,"broken" if now-int(record.reached)>GRACE_MINUTES else "short")

## Whoever heard the promise remembers how it ended.
static func settle_signal(model, record: Dictionary, state: String) -> void:
	record.state=state
	var change: int={"kept":KEPT_TRUST,"broken":BROKEN_TRUST}.get(state,0)
	var gains: Dictionary={} # points: people
	if change!=0:
		for at in record.told:
			var worth: int=Talk.gain(model,int(at),change)
			gains[worth]=int(gains.get(worth,0))+1
			var trust: Dictionary=Talk.state_for(model,int(at))
			trust.trust=clampi(int(trust.trust)+worth,0,100)
			Talk.trust_map(model)[str(int(at))]=trust
	if state=="kept":
		for worth in gains: model.log_event("The plan was stopped at the agreed signal. Trust rises by %d for %d people." % [worth,gains[worth]])
	elif state=="broken": model.log_event("The plan ran on after the agreed signal. Trust falls by %d for %d people." % [-change,record.told.size()])

# ---------------------------------------------------------------- the plan said back (#1723)

const REPEAT_MINUTES=3
const POINTS=["first","limit","who","after","stop"]
const HEARD=["right","wrong","open","mended"]

## The people with the least clarity and time here speak first, so that nobody repeats what a senior has said.
static func speakers(model) -> Array:
	var rows: Array=crew(model).filter(func(at): return own_step(model,at)>=0)
	rows.sort_custom(func(a,b): return [standing(model,a),a]<[standing(model,b),b])
	return rows

## Read without Talk.state_for, which writes an empty record: looking at the page must change nothing.
static func clarity(model, at: int) -> int:
	return int(model.s.get(Talk.KEY,{}).get("trust",{}).get(str(at),{}).get("clarity",0))

static func standing(model, at: int) -> int:
	return clarity(model,at)+(0 if model.s.workers[at].has("onboarding") else 20)+mini(60,int(model.s.workers[at].worked)/20)

static func own_step(model, at: int) -> int:
	for step in model.workplace_stages(): if step in model.s.workers[at].skills: return step
	return -1

## What the plan says about each point: {key, open, value, other}. `open` marks a point that the plan does not settle;
## `value` is what the floor will really do and `other` what somebody who misheard it says instead. -1 is nobody or none.
static func plan_points(model, at: int) -> Array:
	var points: Array=[]
	var by_due: Array=open_jobs(model)
	by_due.sort_custom(func(a,b): return a.due<b.due if a.due!=b.due else a.id<b.id)
	var by_price: Array=by_due.duplicate()
	by_price.sort_custom(func(a,b): return a.price>b.price if a.price!=b.price else a.id<b.id)
	if by_due.size()>1:
		var due_first: bool=model.s.policy==model.POLICIES[0]
		var truth: int=int((by_due if due_first else by_price)[0].id)
		var other: int=int((by_price if due_first else by_due)[0].id)
		points.append({"key":"first","open":false,"value":truth,"other":other if other!=truth else int(by_due[1].id)})
	points.append({"key":"limit","open":false,"value":int(model.s.cap),"other":int(model.s.cap)+2})
	var step: int=own_step(model,at)
	var chosen: int=model.preferred_worker(step)
	points.append({"key":"who","open":chosen<0,"value":chosen,"other":at if chosen!=at else -1})
	var steps: Array=model.workplace_stages()
	var next: int=steps[steps.find(step)+1] if steps.find(step)<steps.size()-1 else -1
	points.append({"key":"after","open":false,"value":next,"other":-2})
	var signal_record: Dictionary=today(model,"signals")
	points.append({"key":"stop","open":signal_record.is_empty() or at not in signal_record.told.map(func(each): return int(each)),"value":0,"other":0})
	return points

## Percent chance that a settled point was heard differently: less for somebody with a clear task, more for a new colleague.
static func mishears(model, at: int) -> int:
	return clampi(60-clarity(model,at),10,60)+(20 if model.s.workers[at].has("onboarding") else 0)

static func repeat_plan(model, people: Array) -> String:
	var no: String=opening_refusal(model)
	if not no.is_empty(): return no
	if not today(model,"repeats").is_empty(): return "Two people have said the plan back for this shift."
	if people.size()!=2 or people[0]==people[1] or not people.all(func(at): return at in speakers(model)): return "Choose two different people who are here."
	var said: Array=[]
	var run_seed: int=int(model.ShiftProblems.record(model).get("seed",0))
	for at in people:
		for point in plan_points(model,at):
			var wrong: bool=not point.open and Draws.chance(mishears(model,at)/100.0,run_seed,"plan_repeat","%s:%s" % [model.s.workers[at].name,point.key],shift(model))
			# "Nobody" is no hearsay to correct, and the stop signal is told or not told.
			said.append({"who":at,"key":point.key,"heard":"open" if point.open else ("wrong" if wrong and point.key!="stop" else "right"),"step":own_step(model,at),"value":int(point.value),"other":int(point.other)})
	leave_floor(model,people,REPEAT_MINUTES)
	add(model,"repeats",{"shift":shift(model),"minute":int(model.s.minute),"minutes":REPEAT_MINUTES*people.size(),"people":people.duplicate(),"said":said,"corrected":""})
	var gaps: int=said.filter(func(row): return row.heard!="right").size()
	model.log_event("Two people said the plan back: %d gap(s) found." % gaps)
	return "Two people have said the plan back. Correct one point." if gaps>0 else "Two people have said the plan back without a gap."

## The points somebody did not say back as planned, in the order of the plan.
static func gaps(record: Dictionary) -> Array:
	return POINTS.filter(func(key): return record.get("said",[]).any(func(row): return row.key==key and row.heard in ["wrong","open"]))

## One point is told again to those who missed it. A point the plan left open is settled by that: the people named run
## their step, and they hear the stop signal. What people have said back stays with them longer (huddle.gd).
static func correct(model, key: String) -> String:
	var no: String=opening_refusal(model)
	if not no.is_empty(): return no
	var record: Dictionary=today(model,"repeats")
	if record.is_empty(): return "Let two people say the plan back first."
	if record.corrected!="": return "You have corrected your one point for this shift."
	if key not in gaps(record): return "Nobody missed this point."
	var missed: Array=record.said.filter(func(row): return row.key==key and row.heard!="right")
	if key=="stop":
		var agreed: Dictionary=today(model,"signals")
		if agreed.is_empty(): return "The plan has no stop signal yet. Agree one first, then tell them."
		for row in missed: if int(row.who) not in agreed.told: agreed.told.append(int(row.who))
	elif key=="who" and missed.any(func(row): return row.heard=="open"):
		var wanted: Array=model.s.get("crew_plan",model.empty_crew_plan()).duplicate()
		for row in missed: if int(wanted[int(row.step)])<0: wanted[int(row.step)]=int(row.who)
		model.set_crew_plan(wanted.map(func(at): return int(at)))
	for row in missed:
		row.heard="mended"
		var talk: Dictionary=Talk.state_for(model,int(row.who))
		talk.clarity=clampi(int(talk.clarity)+Huddle.CLARITY_PER_ITEM,0,100)
		talk.effect=Huddle.EFFECT_PERCENT
		talk.batches=Huddle.SAID_BACK_BATCHES
		Talk.trust_map(model)[str(int(row.who))]=talk
	leave_floor(model,missed.map(func(row): return int(row.who)),1)
	record.minutes=int(record.minutes)+missed.size()
	record.corrected=key
	model.log_event("One point of the plan was corrected for %d people." % missed.size())
	return "Corrected. The other gaps stay as they are."

# ---------------------------------------------------------------- a second plan for the weakest point (#1726)

const SPARES=["machine","person","material"]
## What keeping the second way ready costs a shift, used or not: the repair kit, the agency's standby, the second supplier.
const FEES={"machine":30,"person":60,"material":40}
const MAX_DAYS=60
## A stand-in who would arrive in the last minutes of the shift is not called.
const STAND_IN_MINUTES=20

## Everything that could stop the work, the weakest first: how many other ways there are, and how many open orders need it.
static func weak_points(model) -> Array:
	var rows: Array=[]
	var jobs: Array=open_jobs(model)
	for step in model.workplace_stages():
		var stops: int=jobs.filter(func(job): return step in model.remaining_operations(job)).size()
		if stops==0: continue
		var machines: Array=range(model.s.stations.size()).filter(func(at): return int(model.s.stations[at].kind)==step and not model.s.stations[at].get("broken",false))
		machines.sort_custom(func(a,b): return worn(model.s.stations[a])>worn(model.s.stations[b]))
		if not machines.is_empty() and model.s.has("supply"): rows.append({"kind":"machine","ref":machines[0],"step":step,"others":machines.size()-1,"stops":stops})
		var able: Array=can_run(model,step)
		if not able.is_empty(): rows.append({"kind":"person","ref":able[0],"step":step,"others":able.size()-1,"stops":stops})
	if model.s.has("supply"):
		var row: Dictionary=scarcest(model)
		if not row.is_empty(): rows.append({"kind":"material","ref":row.kind,"step":-1,"others":maxi(0,(row.have-row.need)/model.SUPPLY_LOT),"stops":jobs.filter(func(job): return OrderStatus.is_unreleased(job) and int(model.order_bill(job)[row.kind])>0).size()})
	rows.sort_custom(func(a,b): return [a.others,-a.stops,SPARES.find(a.kind)]<[b.others,-b.stops,SPARES.find(b.kind)])
	return rows

## What preparing it costs now: the first shift's fee, and the part when none is on the shelf or on its way.
static func spare_price(model, kind: String) -> int:
	return int(FEES[kind])+(model.SPARE_COST if kind=="machine" and needs_part(model) else 0)

static func needs_part(model) -> bool:
	return int(model.s.supply.get("spares",0))==0 and int(model.s.supply.get("spare_due",0))==0

static func spare(model) -> Dictionary: return read(model).get("spare",{})

static func prepare_spare(model, kind: String, ref: int, step: int) -> String:
	var no: String=opening_refusal(model)
	if not no.is_empty(): return no
	if spare(model).get("on",false): return "One second plan at a time. End the present one first."
	if not weak_points(model).any(func(row): return row.kind==kind and row.ref==ref and row.step==step): return "Choose one of the points on the list."
	if float(model.s.cash)<spare_price(model,kind): return "You do not have the cash for this."
	if kind=="machine" and needs_part(model): model.buy_spare()
	var kept: Dictionary=model.s.get_or_add(KEY,{})
	kept.spare={"kind":kind,"ref":ref,"step":step,"on":true,"days":kept.get("spare",{}).get("days",[])}
	open_day(model,kept.spare)
	model.log_event("A second plan is ready. It costs %s a shift, needed or not." % model.dollars(int(FEES[kind])))
	return "The second plan is ready."

static func open_day(model, plan: Dictionary) -> void:
	model.spend(int(FEES[plan.kind]),"upkeep")
	plan.days.append({"shift":shift(model),"kind":plan.kind,"cost":int(FEES[plan.kind]),"used":-1})
	if plan.days.size()>MAX_DAYS: plan.days.pop_front()

static func end_spare(model) -> String:
	if not spare(model).get("on",false): return "No second plan is ready."
	spare(model).on=false
	model.log_event("The second plan has ended. Its weak point has no other way again.")
	return "The second plan has ended. Today's price stays paid."

static func watch_spare(model, plan: Dictionary) -> void:
	if not plan.get("on",false) or model.shift_ended(): return
	if int(plan.days.back().shift)!=shift(model):
		if float(model.s.cash)<int(FEES[plan.kind]):
			plan.on=false
			model.log_event("There was no cash left to keep the second plan ready.")
			return
		open_day(model,plan)
	var day: Dictionary=plan.days.back()
	if not use_spare(model,plan,day) or int(day.used)>=0: return
	day.used=int(model.s.minute)
	model.log_event("The second plan is in use from minute %d." % int(day.used))

## Uses the second way when the first one is gone; true when it has just started.
static func use_spare(model, plan: Dictionary, day: Dictionary) -> bool:
	match plan.kind:
		"machine":
			var at: int=int(plan.ref)
			if at>=model.s.stations.size() or int(model.s.stations[at].kind)!=int(plan.step): at=model.s.stations.find_custom(func(station): return int(station.kind)==int(plan.step))
			if at<0 or not model.s.stations[at].get("broken",false) or int(model.s.stations[at].get("service_left",0))>0: return false
			if needs_part(model): model.buy_spare()
			model.service_station(at)
			return int(model.s.stations[at].get("service_left",0))>0
		"person":
			if int(day.used)>=0 or not absent_now(model,model.s.workers[int(plan.ref)]) or model.shift_limit()-int(model.s.minute)<STAND_IN_MINUTES: return false
			return People.hire_temporary(model,"operators",int(plan.step)).contains(" joined ")
		"material":
			var kind: int=int(plan.ref)
			if int(day.used)>=0 or model.s.supply.incoming.any(func(delivery): return int(delivery.kind)==kind): return false
			if not open_jobs(model).any(func(job): return OrderStatus.is_unreleased(job) and model.material_shortage(job)==model.MATERIALS[kind]): return false
			var before: int=model.s.supply.incoming.size()
			model.buy_material(kind,quickest(model))
			return model.s.supply.incoming.size()>before
	return false

static func quickest(model) -> int:
	return range(model.SUPPLIERS.size()).reduce(func(best,at): return at if model.supplier_lead(at)<model.supplier_lead(best) else best,0)

# ---------------------------------------------------------------- every minute, and the save

static func advance(model) -> void:
	var kept: Dictionary=read(model)
	for record in kept.get("failures",[]).slice(-1):
		if not record.judged and (model.shift_ended() or int(record.shift)<shift(model)): judge(model,record)
	for record in kept.get("signals",[]).slice(-1): watch_signal(model,record)
	if kept.has("spare"): watch_spare(model,kept.spare)

## Somebody who goes to another site: what the crew said stays, without their place in the crew. An open stop signal goes
## to a colleague who heard it, and a stand-in kept ready for them is sent home.
static func drop_worker(state: Dictionary, index: int) -> void:
	var kept: Dictionary=state.get(KEY,{})
	for record in kept.get("failures",[]):
		for reason in record.reasons:
			if int(reason.who)==index: reason.who=-1
			if reason.kind=="away" and int(reason.ref)==index: reason.ref=-1
	for record in kept.get("signals",[]):
		record.told=record.told.filter(func(at): return int(at)!=index)
		if int(record.holder)==index: record.holder=int(record.told[0]) if record.state=="open" and not record.told.is_empty() else -1
		var parts: PackedStringArray=record.mark.split("|") # settings(): the plan is the same without them
		if parts.size()==4: parts[2]=",".join(Array(parts[2].split(",")).map(func(at): return "-1" if at==str(index) else at))
		record.mark="|".join(parts)
	if kept.has("signals"): kept.signals=kept.signals.filter(func(record): return record.state!="open" or int(record.holder)>=0)
	for record in kept.get("repeats",[]):
		record.people=record.people.filter(func(at): return int(at)!=index)
		record.said=record.said.filter(func(row): return int(row.who)!=index)
		for row in record.said: if row.key=="who" and int(row.value)==index: row.value=ELSEWHERE
	if kept.has("repeats"): kept.repeats=kept.repeats.filter(func(record): return not record.people.is_empty())
	if kept.get("spare",{}).get("kind","")=="person" and int(kept.spare.ref)==index: kept.spare.merge({"ref":-1,"on":false},true)

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var kept=state[KEY]
	if not kept is Dictionary or not state.has("business") or not kept.keys().all(func(key): return key in ["failures","signals","repeats","spare"]): return false
	var crew_size: int=state.workers.size()
	for list in ["failures","signals","repeats"]:
		if not kept.get(list,[]) is Array or kept.get(list,[]).size()>MAX_RECORDS: return false
		for record in kept.get(list,[]):
			if not record is Dictionary or not Units.whole(record.get("shift"),1,int(state.business.shift)) or not Units.whole(record.get("minute"),0,int(state.minute)): return false
	return kept.get("failures",[]).all(func(record): return valid_failure(record,state,crew_size)) and kept.get("signals",[]).all(func(record): return valid_signal(record,crew_size)) \
		and kept.get("repeats",[]).all(func(record): return valid_repeat(record,state,crew_size)) and valid_spare(kept.get("spare",{}),state,crew_size)

static func valid_failure(record: Dictionary, state: Dictionary, crew_size: int) -> bool:
	if not record.get("reasons") is Array or record.reasons.is_empty() or record.reasons.size()>REASONS.size() or not record.get("judged") is bool: return false
	if not Units.whole(record.get("choice"),-1,record.reasons.size()-1) or not Units.whole(record.get("minutes"),0,1000) or not Units.whole(record.get("cost"),0,1000000): return false
	if not record.get("action") is String or (record.action!="" and record.action not in ACTIONS): return false
	return record.reasons.all(func(reason): return reason is Dictionary and reason.get("kind") in REASONS and reason.get("sure") in SURE and Units.whole(reason.get("who"),-1,crew_size-1) \
		and Units.whole(reason.get("ref"),-1 if reason.kind=="away" else 0,{"away":crew_size-1,"material":2,"late":state.jobs.size()-1,"rework":state.jobs.size()-1}.get(reason.kind,100000)) and Units.whole(reason.get("step"),-1,100) \
		and Units.whole(reason.get("a"),-1000000,1000000) and Units.whole(reason.get("b"),0,1000000000) and Units.whole(reason.get("base"),0,1000000000) and (not record.judged or reason.get("happened") is bool))

static func valid_signal(record: Dictionary, crew_size: int) -> bool:
	if not SIGNALS.has(record.get("kind")) or not Units.whole(record.get("value"),0,1000000) or not record.get("plan") is String or record.plan not in ["floor","rule:0","rule:1","rule:2"]: return false
	if not Units.whole(record.get("holder"),0 if record.get("state")=="open" else -1,crew_size-1) or not record.get("told") is Array or record.told.size()>crew_size or not record.told.all(func(at): return Units.whole(at,0,crew_size-1)): return false
	return record.get("mark") is String and record.mark.length()<200 and Units.whole(record.get("reached"),-1,1000000000) and Units.whole(record.get("stopped"),-1,1000000000) and record.get("state") in VERDICTS

static func valid_repeat(record: Dictionary, state: Dictionary, crew_size: int) -> bool:
	if not record.get("people") is Array or record.people.size() not in [1,2] or not record.people.all(func(at): return Units.whole(at,0,crew_size-1)) or not Units.whole(record.get("minutes"),0,100): return false
	if not record.get("corrected") is String or (record.corrected!="" and record.corrected not in POINTS) or not record.get("said") is Array or record.said.size()>2*POINTS.size(): return false
	return record.said.all(func(row): return row is Dictionary and Units.whole(row.get("who"),0,crew_size-1) and row.get("key") in POINTS and row.get("heard") in HEARD and Units.whole(row.get("step"),0,100) \
		and Units.whole(row.get("value"),ELSEWHERE if row.key=="who" else -1,state.jobs.size()-1 if row.key=="first" else 100) and Units.whole(row.get("other"),-2,maxi(state.jobs.size(),100)))

static func valid_spare(plan, state: Dictionary, crew_size: int) -> bool:
	if not plan is Dictionary: return false
	if plan.is_empty(): return true
	if plan.get("kind") not in SPARES or not plan.get("on") is bool or not Units.whole(plan.get("ref"),-1 if plan.kind=="person" and not plan.on else 0,{"person":crew_size-1,"material":2}.get(plan.kind,100000)) or not Units.whole(plan.get("step"),-1,100): return false
	if plan.kind!="person" and not state.has("supply") or not plan.get("days") is Array or plan.days.is_empty() or plan.days.size()>MAX_DAYS: return false
	return plan.days.all(func(day): return day is Dictionary and day.get("kind") in SPARES and Units.whole(day.get("shift"),1,int(state.business.shift)) and Units.whole(day.get("cost"),0,1000) and Units.whole(day.get("used"),-1,int(state.minute)))

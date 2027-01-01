extends RefCounted
## Design review 2026-12 no. 10, approved by the owner on 2026-12-22: from the fourth campaign shift on, each shift
## brings one problem that was announced the evening before. State, in business.shift_problem:
## seed: the run seed. next: announced when a shift closes, for the shift after it. now: the problem of the open shift.
## The kind, machine and minute are fixed when announced, so nothing the player does in the evening can reroll them.
const Draws=preload("res://game/sim/draws.gd")
const Units=preload("res://game/sim/units.gd")
const WorkplaceCatalogue=preload("res://game/sim/workplace_catalogue.gd")
const KEY="shift_problem"
const FIRST_SHIFT=4
const KINDS=["stop","away","late","rush"]
## What the player can choose in the evening, with its price in dollars. Paid when the shift opens, so a choice is free to change.
const ANSWERS={"stop":{"later":60,"tonight":360},"away":{"early":90,"teach":360},"late":{"fetch":0,"other":0},"rush":{"first":0,"refuse":0}}
## Minutes the planned stop takes, by difficulty.
const STOP_MINUTES=[45,60,75]
## Minutes from the opening until the person who is away is back, by difficulty; with "early" they are back after a third of it.
const AWAY_MINUTES=[75,90,120]
## Minutes every delivery of the late supplier comes later that shift, by difficulty.
const LATE_MINUTES=[45,60,75]
## Material a shift of regular orders uses; with this much in stock, a late lorry is no problem.
const SHIFT_UNITS=16
## Minutes the person who collects the material is away from the floor.
const FETCH_MINUTES=60
## The rush order: due this many minutes into the shift by difficulty, its price as a share of a regular order's, and
## what the customer gets back when it is late.
const RUSH_DUE=[120,105,90]
const RUSH_PERCENT=160
const RUSH_CREDIT=650
## A regular order that is late by no more than this may have waited for the rush order.
const RUSH_MINUTES=45
## The whole numbers each kind keeps beside from and minutes.
const FIELDS={"stop":["station","step"],"away":["worker","step","pupil"],"late":["supplier","material","lots","worker"],"rush":["due","price","credit"]}
## A step counts as busy enough to hurt when each of its machines runs at least this share of the busiest step's minutes.
const BUSY_PERCENT=60

static func record(model) -> Dictionary: return model.s.get("business",{}).get(KEY,{})

static func difficulty(model) -> int: return int(model.s.business.get("difficulty",1))

## The problem of the coming shift, drawn from the run seed and the shift number; {} when nothing would hit this shop.
static func forecast(model) -> Dictionary:
	var shift: int=int(model.s.get("business",{}).get("shift",0))+1
	# Supported forgives a costly start; in bot runs even milder or rarer problems broke that promise (shift-problems-playtest.md).
	if not model.Chapters.enabled(model) or shift<FIRST_SHIFT or difficulty(model)==0: return {}
	var kept: Dictionary=record(model)
	var run_seed: int=int(kept.get("seed",0))
	var now: Dictionary=kept.get("now",{})
	var last: String=str(now.get("kind","")) if int(now.get("shift",0))==shift-1 else ""
	var found: Array=[]
	for kind in KINDS:
		if kind==last: continue
		var problem: Dictionary=draw(model,kind,func(purpose: String,size: int): return int(Draws.unit(run_seed,"shift_problem_"+purpose,kind,shift)*size))
		if not problem.is_empty(): found.append(problem)
	if found.is_empty(): return {}
	return found[int(Draws.unit(run_seed,"shift_problem","kind",shift)*found.size())].merged({"shift":shift,"answer":""})

## One problem of this kind for this shop, or {} when it would not hurt or could not be answered. `pick` gives a number below its size.
static func draw(model, kind: String, pick: Callable) -> Dictionary:
	match kind:
		"stop":
			# The most used machine of a busy step: with spare machines beside it, a stop would be no problem.
			var busiest: Dictionary={}
			var worked: Dictionary={}
			var count: Dictionary={}
			for index in model.s.stations.size():
				var station: Dictionary=model.s.stations[index]
				var step: int=int(station.kind)
				if station.get("broken",false): continue
				worked[step]=int(worked.get(step,0))+int(station.worked)
				count[step]=int(count.get(step,0))+1
				if not busiest.has(step) or int(station.worked)>int(model.s.stations[busiest[step]].worked): busiest[step]=index
			var most: int=0
			for step in worked: most=maxi(most,worked[step]/count[step])
			for step in worked:
				if most==0 or worked[step]*100<most*BUSY_PERCENT*count[step]: busiest.erase(step)
			if busiest.is_empty(): return {}
			var at: int=busiest.values()[pick.call("machine",busiest.size())]
			var station: Dictionary=model.s.stations[at]
			return {"kind":kind,"station":at,"step":int(station.kind),"name":model.station_name(station),"from":20+5*pick.call("minute",5),"minutes":STOP_MINUTES[difficulty(model)]}
		"away":
			# A busy person whose step at most one other person can run, while somebody could still learn it.
			var crew: Array=range(model.s.workers.size()).filter(func(index): return not model.s.workers[index].has("departed") and not model.s.workers[index].has("temporary"))
			var most: int=crew.reduce(func(high,index): return maxi(high,int(model.s.workers[index].worked)),0)
			var people: Array=[]
			for index in crew:
				var worker: Dictionary=model.s.workers[index]
				if most==0 or int(worker.worked)*100<most*BUSY_PERCENT: continue
				var step: int=-1
				var cover: int=2
				for skill in worker.skills:
					var others: int=crew.filter(func(other): return other!=index and skill in model.s.workers[other].skills).size()
					if others<cover:
						cover=others
						step=int(skill)
				if step<0: continue
				var pupil: int=-1
				for other in crew:
					if step not in model.s.workers[other].skills and (pupil<0 or int(model.s.workers[other].worked)<int(model.s.workers[pupil].worked)): pupil=other
				if pupil>=0: people.append({"kind":kind,"worker":index,"step":step,"pupil":pupil,"name":worker.name,"from":0,"minutes":AWAY_MINUTES[difficulty(model)]})
			if not people.is_empty(): return people[pick.call("person",people.size())]
		"late":
			# The supplier the player buys this shop's material from, on an evening when the stock does not cover a shift.
			if not model.s.has("supply"): return {}
			var material: int=int(model.s.business.sector)
			var short: int=SHIFT_UNITS-model.usable_stock(material)
			var crew: Array=range(model.s.workers.size()).filter(func(index): return not model.s.workers[index].has("departed"))
			if short<=0 or crew.is_empty(): return {}
			var supplier: int=model.supplier_for(material)
			var driver: int=crew.reduce(func(least,index): return index if int(model.s.workers[index].worked)<int(model.s.workers[least].worked) else least,crew[0])
			return {"kind":kind,"supplier":supplier,"material":material,"lots":ceili(float(short)/model.SUPPLY_LOT),"worker":driver,"name":model.SUPPLIERS[supplier].name,"from":model.SUPPLY_LEAD+2,"minutes":LATE_MINUTES[difficulty(model)]}
		"rush":
			if not model.s.has("finance") or model.s.business.has("booked_bid"): return {}
			var customer: Dictionary=model.BID_CUSTOMERS[pick.call("customer",model.BID_CUSTOMERS.size())]
			return {"kind":kind,"name":customer.name,"due":RUSH_DUE[difficulty(model)],"price":model.Catalog.unit_price(model.s,int(model.s.business.sector))*RUSH_PERCENT/100,"credit":RUSH_CREDIT,"from":0,"minutes":RUSH_MINUTES}
	return {}

## The problem announced for the coming shift; {} while a shift runs, and for a finale or a replayed chapter, which have their own.
static func tomorrow(model) -> Dictionary:
	if not model.Chapters.enabled(model) or not model.shift_ended(): return {}
	var progress: Dictionary=model.s.business.chapters
	if (progress.finale_ready and not progress.finished) or progress.has("replay_next"): return {}
	return record(model).get("next",{})

## The supplier who is not late.
static func other_supplier(problem: Dictionary) -> int: return 0 if int(problem.supplier)==1 else 1

## What this answer costs. Bought material is priced by the supplier; the rest has a fixed price.
static func price(model, problem: Dictionary, answer: String) -> int:
	if answer=="other": return int(problem.lots)*model.material_quote(int(problem.material),other_supplier(problem))
	return int(ANSWERS[problem.kind].get(answer,0))

## The player's evening choice; "" leaves the problem as it is.
static func choose(model, answer: String) -> String:
	var problem: Dictionary=tomorrow(model)
	if problem.is_empty(): return "No problem is announced for the next shift."
	if answer!="" and not ANSWERS[problem.kind].has(answer): return "Choose one of the answers on the card."
	var cost: int=price(model,problem,answer)
	if cost>0 and model.s.cash<cost: return "You do not have the cash for this."
	problem.answer=answer
	return "You leave the next shift's problem as it is." if answer=="" else "Prepared. You pay when the next shift starts."

## Runs once a minute: announces the next problem as the shift closes, and writes down who waits because of today's.
static func advance(model) -> void:
	if not model.Chapters.enabled(model): return
	var now: Dictionary=record(model).get("now",{})
	if not now.is_empty(): watch(model,now)
	if now.get("kind","")=="stop": watch_machine(model,now)
	if not model.shift_ended() or int(record(model).get("next",{}).get("shift",0))>int(model.s.business.shift): return
	var problem: Dictionary=forecast(model)
	if not problem.is_empty(): model.s.business.get_or_add(KEY,{}).next=problem

## The announced stop is maintenance, so the machine leaves it serviced (G-094). A breakdown later in the shift is written
## down, because the report may not say that a service kept the machine running when it did not (T-002).
static func watch_machine(model, now: Dictionary) -> void:
	var at: int=int(now.station)
	if at>=model.s.stations.size() or int(model.s.stations[at].kind)!=int(now.step): return
	var station: Dictionary=model.s.stations[at]
	var into: int=int(model.s.minute)-model.shift_start()
	if station.get("broken",false):
		if not now.has("broke"): now.broke=into
	elif int(now.minutes)>0 and into==int(now.from)+int(now.minutes): station.wear=0

## The orders today's problem can hold up: those that still need the step when it begins.
static func watch(model, now: Dictionary) -> void:
	if int(now.minutes)==0 or int(model.s.minute)-model.shift_start()!=int(now.from): return
	if now.kind=="stop": model.log_f("The announced service of %s has begun. The machine is back at %s.",[now.name,model.clock_at(int(model.s.minute)+int(now.minutes))])
	for job in model.s.jobs:
		if job.status in ["Delivered","Consumed","In transit"]: continue
		var needs: bool=int(now.step) in model.remaining_operations(job) if now.has("step") else (now.kind=="rush" or job.status=="Backlog" and not model.material_shortage(job).is_empty())
		if needs and int(job.id)!=int(now.get("order",-1)): now.hit.append(int(job.id))

## Minutes a purchase from this supplier takes longer today.
static func extra_lead(model, supplier: int) -> int:
	var now: Dictionary=record(model).get("now",{})
	return int(now.minutes) if now.get("kind","")=="late" and int(now.supplier)==supplier else 0

## Called as a shift opens, after its orders are on the book.
static func open_shift(model) -> void:
	if not model.Chapters.enabled(model): return
	var kept: Dictionary=record(model)
	kept.erase("now")
	if not kept.has("next"): return
	var problem: Dictionary=kept.next
	kept.erase("next")
	var current: Dictionary=model.s.business.chapters.current
	if int(problem.shift)!=int(model.s.business.shift) or current.kind==model.Chapters.FINALE or current.has("replay"): return
	var cost: int=price(model,problem,problem.answer)
	if cost>0 and model.s.cash<cost:
		problem.answer=""
		cost=0
		model.log_event("There was no cash left for what you prepared. Today's problem stands as announced.")
	if cost>0 and problem.answer!="other": model.spend(cost,"upkeep") # bought material pays for itself in buy_material
	for key in ["worker","pupil"]: if problem.has(key): problem[key+"_name"]=str(model.s.workers[int(problem[key])].name) # the crew list may change before the evening
	problem.paid=cost
	problem.hit=[]
	kept.now=problem
	apply(model,problem)
	watch(model,problem) # one that begins with the shift; the others wait for their minute
	if int(problem.minutes)>0: match problem.kind:
		"stop": model.log_f("Today's known problem: %s stops from minute %d to minute %d.",[problem.name,problem.from,int(problem.from)+int(problem.minutes)])
		"away": model.log_f("Today's known problem: %s is away until minute %d.",[problem.name,problem.minutes])
		"late": model.log_f("Today's known problem: deliveries from %s come %d minutes late.",[problem.name,problem.minutes])
		"rush": model.log_f("Today's known problem: a rush order for %s is due at minute %d.",[problem.name,problem.due])

static func apply(model, problem: Dictionary) -> void:
	match problem.kind:
		"stop":
			if problem.answer=="later": problem.from=model.SHIFT_LENGTH-int(problem.minutes)
			# After an unattended night the machine may stand elsewhere in the list, or be gone.
			var at: int=int(problem.station)
			if at>=model.s.stations.size() or int(model.s.stations[at].kind)!=int(problem.step): at=model.s.stations.find_custom(func(st): return int(st.kind)==int(problem.step))
			if at<0 or problem.answer=="tonight": problem.minutes=0
			if at<0: return
			problem.station=at
			var station: Dictionary=model.s.stations[at]
			if problem.answer=="tonight":
				if not station.get("broken",false): station.wear=0
			else:
				var start: int=model.shift_start()+int(problem.from)
				var windows: Array=station.get("outages",[])
				windows.append([start,start+int(problem.minutes)])
				windows.sort_custom(func(a,b): return a[0]<b[0])
				station.outages=windows
		"away":
			var worker: Dictionary=model.s.workers[int(problem.worker)]
			if worker.has("departed"):
				problem.minutes=0
				return
			if problem.answer=="early": problem.minutes=int(problem.minutes)/3
			if problem.answer=="teach":
				var pupil: Dictionary=model.s.workers[int(problem.pupil)]
				if int(problem.step) not in pupil.skills: pupil.skills.append(int(problem.step))
				model.Wellbeing.remember(model,pupil,"qualified",int(problem.step))
			var leave: Array=worker.get_or_add("personal_leave",[])
			leave.append([model.shift_start(),model.shift_start()+int(problem.minutes)])
		"late":
			if problem.answer=="fetch":
				problem.minutes=0
				model.s.workers[int(problem.worker)].get_or_add("personal_leave",[]).append([model.shift_start(),model.shift_start()+FETCH_MINUTES])
				return
			for delivery in model.s.supply.incoming:
				if delivery.get("supplier","")==problem.name: delivery.arrival+=int(problem.minutes)
			if problem.answer=="other":
				for lot in int(problem.lots): model.buy_material(int(problem.material),other_supplier(problem))
			model.s.supply.incoming.sort_custom(func(a,b): return a.arrival<b.arrival)
		"rush":
			if problem.answer=="refuse":
				problem.minutes=0
				return
			var job: Dictionary=model.new_order(model.s.jobs.size(),0)
			job.merge({"name":"Rush batch","customer":problem.name,"sector":int(model.s.business.sector),"units":2,"due":model.shift_start()+int(problem.due),"price":problem.price,"payment_term":model.PAYMENT_TERM,"breach_credit":int(problem.credit)},true)
			model.s.jobs.append(job)
			problem.order=int(job.id)

## The name of the person today's problem is about; an older save has only their place in the crew.
static func person(model, problem: Dictionary, key: String) -> String:
	var at: int=int(problem.get(key,-1))
	return str(problem.get(key+"_name",model.s.workers[at].name if at>=0 and at<model.s.workers.size() else ""))

## What today's problem did, read from the orders themselves: how many still needed the step when it began, how many of
## those are late by no more than the problem lasted, and the money those lost. {} when the shift has no problem.
static func result(model) -> Dictionary:
	var now: Dictionary=record(model).get("now",{})
	if now.is_empty(): return {}
	var late: int=0
	var lost: int=0
	for id in now.hit:
		var job: Dictionary=model.s.jobs[int(id)]
		if job.status=="Backlog" and not model.material_shortage(job).is_empty(): continue # it lacks material, whatever else happened
		var over: int=(int(job.finished) if job.status=="Delivered" else int(model.s.minute))-int(job.due)
		if over<=0 or over>int(now.minutes): continue
		late+=1
		lost+=roundi(job.price*(100-model.MARKET_LATE_PERCENT)/(float(model.MARKET_LATE_PERCENT) if job.status=="Delivered" else 100.0))
	return {"problem":now,"hit":now.hit.size(),"late":late,"lost":lost,"paid":int(now.paid)}

## The rush order that goes to the floor before all others, or -1.
static func first_order(model) -> int:
	var now: Dictionary=record(model).get("now",{})
	return int(now.order) if now.get("answer","")=="first" and now.has("order") else -1

## Tomorrow's shift with this answer, opened on a copy that gets the material its orders need and is then left alone.
static func rehearse(model, answer: String):
	var copy=model.copy_model()
	copy.s.business[KEY].next.answer=answer
	copy.next_business_shift()
	var need: Array=[0,0,0]
	for job in copy.s.jobs:
		if not copy.OrderStatus.is_unreleased(job): continue
		var bill: Array=copy.order_bill(job)
		for kind in need.size(): need[kind]+=int(bill[kind])
	for kind in need.size():
		var short: int=need[kind]-copy.usable_stock(kind)
		for delivery in copy.s.supply.incoming: if int(delivery.kind)==kind: short-=int(delivery.units)
		for lot in ceili(short/float(copy.SUPPLY_LOT)): copy.buy_material(kind)
	# The player buys this in the evening, before the night.
	copy.travel_overnight()
	copy.receive_overnight()
	return copy

## What the shop holds in money: cash, unpaid invoices and stock at cost, less the bridge funding it owes.
static func worth(model) -> int:
	var stock: int=["raw_inventory","wip","finished_goods"].reduce(func(sum,account): return sum+model.Ledger.balance(model,account),0)/100
	return int(model.s.cash)+int(model.s.get("finance",{}).get("receivables",0))+stock-int(model.s.business.get("bridge_due",0))

## Every answer to tomorrow's problem tried on a copy, cut into simulated minutes, so a page can play them between frames.
## `kept` fills with answer -> [orders on time, money the shift made].
static func trials(model) -> Dictionary:
	return {"from":model.copy_model(),"left":[""]+ANSWERS[tomorrow(model).kind].keys(),"copy":null,"kept":{}}

## Plays on for about this many microseconds; true once every answer is tried.
static func work(job: Dictionary, budget: int) -> bool:
	var until: int=Time.get_ticks_usec()+budget
	while not job.left.is_empty():
		if job.copy==null: job.copy=rehearse(job.from,job.left[0])
		elif not job.copy.shift_ended(): job.copy.tick()
		else:
			job.kept[job.left.pop_front()]=[job.copy.on_time(),worth(job.copy)-worth(job.from)]
			job.copy=null
		if Time.get_ticks_usec()>=until: break
	if job.left.is_empty(): job.from=null # only the counts are needed now
	return job.left.is_empty()

static func valid_state(state: Dictionary) -> bool:
	var business=state.get("business",{})
	if not business is Dictionary or not business.has(KEY): return true
	var kept=business[KEY]
	if not kept is Dictionary or not kept.keys().all(func(key): return key in ["seed","next","now"]) or not Units.whole(kept.get("seed",0),0,4294967295): return false
	for name in ["next","now"]:
		if not kept.has(name): continue
		var shift: int=int(business.shift)+int(name=="next")
		if not business.has("chapters") or not valid_problem(state,kept[name],shift,name=="now"): return false
	return true

static func valid_problem(state: Dictionary, problem, shift: int, open: bool) -> bool:
	if not problem is Dictionary or problem.get("kind") not in KINDS or not Units.whole(problem.get("shift"),shift,shift) or shift<FIRST_SHIFT: return false
	if problem.get("answer")!="" and not (problem.get("answer") is String and ANSWERS[problem.kind].has(problem.answer)): return false
	if not problem.get("name") is String or problem.name.length()>80: return false
	if not Units.whole(problem.get("from"),0,220) or not Units.whole(problem.get("minutes"),0,220): return false
	if not FIELDS[problem.kind].all(func(field): return Units.whole(problem.get(field),0,100000)): return false
	if int(problem.get("step",0))>=WorkplaceCatalogue.STAGE_NAMES.size() or (not open and maxi(int(problem.get("worker",0)),int(problem.get("pupil",0)))>=state.workers.size()): return false
	if problem.kind=="late" and (int(problem.supplier)>2 or int(problem.material)>2 or int(problem.lots)>2 or not state.has("supply")): return false
	if not ["worker_name","pupil_name"].all(func(key): return problem.get(key,"") is String and problem.get(key,"").length()<=100): return false
	if not Units.whole(problem.get("order",0),0,state.jobs.size()-1) or not Units.whole(problem.get("broke",0),0,100000): return false
	if open and not Units.whole(problem.get("paid"),0,1000000): return false
	return not open or (problem.get("hit") is Array and problem.hit.all(func(id): return Units.whole(id,0,state.jobs.size()-1)))

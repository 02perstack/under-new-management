extends RefCounted
## Design review 2026-12 no. 10, approved by the owner on 2026-12-22: from the fourth campaign shift on, each shift
## brings one problem that was announced the evening before. State, in business.shift_problem:
## seed: the run seed. next: announced when a shift closes, for the shift after it. now: the problem of the open shift.
## The kind, machine and minute are fixed when announced, so nothing the player does in the evening can reroll them.
const Draws=preload("res://game/sim/draws.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="shift_problem"
const FIRST_SHIFT=4
const KINDS=["stop"]
## What the player can choose in the evening, with its price in dollars. Paid when the shift opens, so a choice is free to change.
const ANSWERS={"stop":{"later":60,"tonight":360}}
## Minutes the planned stop takes, by difficulty.
const STOP_MINUTES=[45,60,75]
## A step counts as busy enough to hurt when each of its machines runs at least this share of the busiest step's minutes.
const BUSY_PERCENT=60

static func record(model) -> Dictionary: return model.s.get("business",{}).get(KEY,{})

static func difficulty(model) -> int: return int(model.s.business.get("difficulty",1))

## The problem of the coming shift, drawn from the run seed and the shift number; {} when nothing would hit this shop.
static func forecast(model) -> Dictionary:
	var shift: int=int(model.s.get("business",{}).get("shift",0))+1
	if not model.Chapters.enabled(model) or shift<FIRST_SHIFT: return {}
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
	return {}

## The problem announced for the coming shift; {} while a shift runs, and for a finale or a replayed chapter, which have their own.
static func tomorrow(model) -> Dictionary:
	if not model.Chapters.enabled(model) or not model.shift_ended(): return {}
	var progress: Dictionary=model.s.business.chapters
	if (progress.finale_ready and not progress.finished) or progress.has("replay_next"): return {}
	return record(model).get("next",{})

static func price(problem: Dictionary) -> int: return int(ANSWERS[problem.kind].get(problem.answer,0))

## The player's evening choice; "" leaves the problem as it is.
static func choose(model, answer: String) -> String:
	var problem: Dictionary=tomorrow(model)
	if problem.is_empty(): return "No problem is announced for the next shift."
	if answer!="" and not ANSWERS[problem.kind].has(answer): return "Choose one of the answers on the card."
	if answer!="" and model.s.cash<int(ANSWERS[problem.kind][answer]): return "You do not have the cash for this."
	problem.answer=answer
	return "You leave tomorrow's problem as it is." if answer=="" else "Prepared for tomorrow. You pay when the next shift starts."

## Runs once a minute: announces the next problem as the shift closes, and writes down who waits because of today's.
static func advance(model) -> void:
	if not model.Chapters.enabled(model): return
	var now: Dictionary=record(model).get("now",{})
	if not now.is_empty(): watch(model,now)
	if not model.shift_ended() or int(record(model).get("next",{}).get("shift",0))>int(model.s.business.shift): return
	var problem: Dictionary=forecast(model)
	if not problem.is_empty(): model.s.business.get_or_add(KEY,{}).next=problem

## The orders today's problem can hold up: those that still need the step when it begins.
static func watch(model, now: Dictionary) -> void:
	if int(now.minutes)==0 or int(model.s.minute)-model.shift_start()!=int(now.from): return
	for job in model.s.jobs:
		if job.status not in ["Delivered","Consumed","In transit"] and int(now.step) in model.remaining_operations(job): now.hit.append(int(job.id))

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
	if problem.answer!="" and model.s.cash<price(problem):
		problem.answer=""
		model.log_event("There was no cash left for what you prepared. Today's problem stands as announced.")
	if price(problem)>0: model.spend(price(problem),"upkeep")
	problem.hit=[]
	kept.now=problem
	apply(model,problem)
	if int(problem.minutes)>0: model.log_f("Today's known problem: %s stops from minute %d to minute %d.",[problem.name,problem.from,int(problem.from)+int(problem.minutes)])

static func apply(model, problem: Dictionary) -> void:
	match problem.kind:
		"stop":
			if problem.answer=="later": problem.from=model.SHIFT_LENGTH-int(problem.minutes)
			if problem.answer=="tonight": problem.minutes=0
			else:
				# After an unattended night the machine may stand elsewhere in the list, or be gone.
				var at: int=int(problem.station)
				if at>=model.s.stations.size() or int(model.s.stations[at].kind)!=int(problem.step): at=model.s.stations.find_custom(func(st): return int(st.kind)==int(problem.step))
				if at<0:
					problem.minutes=0
					return
				var station: Dictionary=model.s.stations[at]
				var start: int=model.shift_start()+int(problem.from)
				var windows: Array=station.get("outages",[])
				windows.append([start,start+int(problem.minutes)])
				windows.sort_custom(func(a,b): return a[0]<b[0])
				station.outages=windows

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
	return {"problem":now,"hit":now.hit.size(),"late":late,"lost":lost,"paid":price(now)}

## The coming shift run on a copy with nobody touching it. The real shop does not change.
static func trial(model) -> Dictionary:
	var copy=model.copy_model()
	copy.next_business_shift()
	while not copy.shift_ended(): copy.tick()
	return {"on_time":copy.on_time(),"cash":int(copy.s.cash)}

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
	if not Units.whole(problem.get("from"),0,220) or not Units.whole(problem.get("minutes"),0,220) or not Units.whole(problem.get("station",0),0,100000): return false
	if open and not (problem.get("hit") is Array and problem.hit.all(func(id): return Units.whole(id,0,state.jobs.size()-1))): return false
	return Units.whole(problem.get("step"),0,32)

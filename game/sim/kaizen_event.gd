extends RefCounted
## Kaizen event (#235, ACC-600): a compressed, time-boxed team improvement on the 5S bench. NOT a literal five-day
## workshop. The team is chosen from workers who are not on a production task and must leave someone on the floor;
## the budget is people x box_minutes of crew time, charged through the real 5S actions (five_s.gd spend). The learner
## observes actual waste, plans a small experiment with an expected gain, trials it (measured search minutes before and
## after, from the same mechanism that charges every task), standardises with a sustain owner, reports out and, a shift
## later, follows up: did the gain hold? Buying equipment alone changes none of this. Optional state s.kaizen_event.
## Minutes, box length and the labour value shown are GAME/AUTHORED assumptions, not measured plant data.
const Units=preload("res://game/sim/units.gd")
const FiveS=preload("res://game/sim/five_s.gd")
const KEY="kaizen_event"
const MIN_TEAM=2
const MAX_TEAM=3
const MAX_TRIALS=8
const ACTIONS=["sort","set"]
const AREA="bench"

static func configure(model, spec) -> String:
	if not spec is Dictionary: return "The Kaizen event block is an object."
	var box=spec.get("box_minutes",20)
	if not Units.whole(box,5,60): return "box_minutes runs from 5 to 60."
	if not model.s.has(FiveS.KEY):
		var five_error: String=FiveS.configure(model,{})
		if not five_error.is_empty(): return five_error
	model.s[KEY]={"box":int(box),"team":[],"observed":[],"plans":[],"trials":[],"opened":-1,"crew0":0,"standard":{},"closed":-1,"close_search":0,"follow":{}}
	return ""

static func book(model) -> Dictionary:
	return model.s.get(KEY,{})

static func budget(b: Dictionary) -> int:
	return b.team.size()*int(b.box)

static func spent(model) -> int:
	var b: Dictionary=book(model)
	return int(model.s[FiveS.KEY].crew_minutes)-int(b.crew0) if int(b.opened)>=0 else 0

static func remaining(model) -> int:
	return budget(book(model))-spent(model)

static func running(model) -> bool:
	var b: Dictionary=book(model)
	return not b.is_empty() and int(b.opened)>=0 and int(b.closed)<0

static func area(model) -> Dictionary:
	for a in model.s[FiveS.KEY].areas:
		if a.id==AREA: return a
	return {}

static func search(model) -> int:
	return FiveS.search_minutes(model.s,int(model.s.minute))

static func guard(model) -> String:
	if book(model).is_empty(): return "This floor has no Kaizen event."
	return ""

## Affected operators and the supervisor join; nobody doing exclusive production can attend, and one person must stay on the floor.
static func join(model, worker: int) -> String:
	var bad: String=guard(model)
	if not bad.is_empty(): return bad
	var b: Dictionary=book(model)
	if int(b.opened)>=0: return "The event has started: the team is fixed."
	if worker<0 or worker>=model.s.workers.size(): return "Choose a person."
	if worker in b.team: return "%s is already on the team." % model.s.workers[worker].name
	var w: Dictionary=model.s.workers[worker]
	if int(w.job)>=0: return "%s is on a production task and cannot attend while doing it. Wait until the task ends." % w.name
	if model.worker_incident_active(w): return "%s is unavailable." % w.name
	if b.team.size()>=MAX_TEAM: return "A team above %d takes too much of the floor." % MAX_TEAM
	if b.team.size()+1>=model.s.workers.size(): return "Someone must stay on the floor to cover production."
	b.team.append(worker)
	return ""

static func open(model) -> String:
	var bad: String=guard(model)
	if not bad.is_empty(): return bad
	var b: Dictionary=book(model)
	if int(b.opened)>=0: return "The event is already open."
	if b.team.size()<MIN_TEAM: return "Choose at least %d people: the operators affected and the supervisor." % MIN_TEAM
	b.opened=int(model.s.minute)
	b.crew0=int(model.s.get(FiveS.KEY).crew_minutes)
	model.log_event("Kaizen event opened: %d people, %d person-minutes in the time-box." % [b.team.size(),budget(b)])
	return ""

static func charge(model, minutes: int) -> String:
	if remaining(model)<minutes: return "The time-box has %d person-minutes left; this needs %d. Standardise and report out." % [maxi(0,remaining(model)),minutes]
	return ""

## Go and see: record what is actually wasteful about one item (1 person-minute).
static func observe(model, item_id: String) -> String:
	if not running(model): return "Open the event first."
	var b: Dictionary=book(model)
	if item_id in b.observed: return "Already observed."
	var found: Dictionary=FiveS.find_item(model,AREA,item_id)
	if found.has("error"): return found.error
	var stop: String=charge(model,1)
	if not stop.is_empty(): return stop
	b.observed.append(item_id)
	return FiveS.spend(model,1,"Observed %s at the bench: %s" % [found.item.name,"used %d times" % int(found.item.uses) if FiveS.needed(found.item) else "never used"])

## A specific small experiment with the expected gain stated before the trial.
static func plan(model, item_id: String, action: String, expected: int) -> String:
	if not running(model): return "Open the event first."
	var b: Dictionary=book(model)
	if item_id not in b.observed: return "Observe it at the bench before planning a change."
	if action not in ACTIONS: return "Choose sort or set in order."
	if not Units.whole(expected,1,60): return "State the expected search minutes saved per task (1 to 60)."
	if b.plans.size()>=MAX_TRIALS: return "Enough experiments for one event."
	if not b.plans.filter(func(p): return not p.has("done")).is_empty(): return "Trial the planned experiment first."
	b.plans.append({"item":item_id,"action":action,"expected":int(expected)})
	return ""

## Trial the open plan and measure search minutes before and after. A change that made things worse is reverted and kept as a result.
static func trial(model) -> String:
	if not running(model): return "Open the event first."
	var b: Dictionary=book(model)
	var open_plans: Array=b.plans.filter(func(p): return not p.has("done"))
	if open_plans.is_empty(): return "Plan an experiment first."
	var p: Dictionary=open_plans[0]
	var stop: String=charge(model,3)
	if not stop.is_empty(): return stop
	var before: int=search(model)
	var message: String
	if p.action=="sort":
		message=FiveS.sort(model,AREA,p.item)
		FiveS.dispose(model,AREA,p.item)
	else: message=FiveS.set_in_order(model,AREA,p.item)
	var after: int=search(model)
	var reverted: bool=false
	if after>before and FiveS.find_item(model,AREA,p.item).item.state=="tagged":
		FiveS.restore(model,AREA,p.item)
		reverted=true
	p.done=true
	b.trials.append({"item":p.item,"action":p.action,"expected":p.expected,"before":before,"after":after,"minute":int(model.s.minute),"reverted":reverted})
	return "Trial: search %d to %d min per task (expected to save %d)%s." % [before,after,p.expected," - made it worse, reverted and kept as a result" if reverted else ""]

## Update the standard with a sustain owner and audit condition (the 5S audit).
static func standardise(model, owner: String) -> String:
	if not running(model): return "Open the event first."
	var b: Dictionary=book(model)
	if b.trials.is_empty(): return "Nothing has been tried yet: there is nothing to standardise."
	if not b.standard.is_empty(): return "The standard is already updated."
	if model.s.workers.filter(func(w): return w.name==owner).is_empty(): return "Name a sustain owner from the crew."
	var stop: String=charge(model,FiveS.AUDIT_MIN)
	if not stop.is_empty(): return stop
	FiveS.audit(model,AREA)
	b.standard={"owner":owner,"minute":int(model.s.minute),"audit_every":int(model.s[FiveS.KEY].decay_minutes)}
	return ""

static func report_out(model) -> String:
	if not running(model): return "Open the event first."
	var b: Dictionary=book(model)
	if b.standard.is_empty(): return "Update the standard and name the sustain owner before reporting out."
	b.closed=int(model.s.minute)
	b.close_search=search(model)
	model.log_event("Kaizen report-out: search %d min per task, sustain owner %s, audit every %d min." % [b.close_search,b.standard.owner,b.standard.audit_every])
	return ""

## One shift after the event: did the gain hold? It holds only if the bench was audited again.
static func follow_up(model) -> String:
	var b: Dictionary=book(model)
	if int(b.closed)<0: return "Report out before following up."
	if not b.follow.is_empty(): return "Already followed up."
	if int(model.s.minute)<int(b.closed)+int(b.standard.audit_every): return "Come back after %d minutes: the follow-up is a later shift." % (int(b.closed)+int(b.standard.audit_every)-int(model.s.minute))
	var now: int=search(model)
	b.follow={"minute":int(model.s.minute),"search":now,"held":now<=int(b.close_search)}
	return ""

## Plan / Evidence / Trade-off / Follow-up, each 0-2, from the record only (not from a lucky outcome).
static func assessment(model) -> Dictionary:
	var b: Dictionary=book(model)
	if b.is_empty(): return {}
	var better: int=b.trials.filter(func(t): return int(t.after)<int(t.before)).size()
	var net: int=int(FiveS.assessment(model.s).net)
	var p: int=(1 if int(b.opened)>=0 and b.team.size()>=MIN_TEAM else 0)+(1 if b.observed.size()>=2 and not b.trials.is_empty() else 0)
	var e: int=mini(2,better)
	var t: int=2 if net>0 and better>0 else (1 if better>0 else 0)
	var f: int=(1 if not b.standard.is_empty() and int(b.closed)>=0 else 0)+(1 if not b.follow.is_empty() and b.follow.held else 0)
	var scores: Array=[p,e,t,f]
	return {"scores":scores,"total":p+e+t+f,"passed":not scores.has(0) and p+e+t+f>=6 and not b.follow.is_empty(),"net":net,"spent":spent(model),"budget":budget(b),"trials":b.trials.size(),"better":better}

static func lines(model) -> Array[String]:
	var out: Array[String]=[]
	var b: Dictionary=book(model)
	if b.is_empty(): return out
	var names: Array=b.team.map(func(i): return str(model.s.workers[i].name))
	out.append("KAIZEN EVENT · a compressed, time-boxed team improvement, not a literal five-day workshop")
	out.append("Team: %s · time-box %d person-minutes (%d people x %d) · used %d · bench search now %d min per task." % [", ".join(names) if not names.is_empty() else "not chosen",budget(b),b.team.size(),int(b.box),spent(model),search(model)])
	out.append("Authored arithmetic (not a model result): at an illustrative $30/hour, %d person-minutes is $%d of labour value - not necessarily extra cash or lost throughput." % [spent(model),spent(model)/2])
	for t in b.trials: out.append("Trial %s %s: search %d to %d min per task, expected to save %d%s." % [t.action,t.item,t.before,t.after,t.expected," (reverted)" if t.reverted else ""])
	if not b.standard.is_empty(): out.append("Standard updated · sustain owner %s · audit every %d min." % [b.standard.owner,b.standard.audit_every])
	if not b.follow.is_empty(): out.append("Follow-up at minute %d: %d min per task - the gain %s." % [b.follow.minute,b.follow.search,"held" if b.follow.held else "slipped"])
	return out

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var b=state[KEY]
	if not b is Dictionary or b.size()!=11 or not state.has(FiveS.KEY): return false
	if not Units.whole(b.get("box"),5,60) or not Units.whole(b.get("opened"),-1,10000000) or not Units.whole(b.get("closed"),-1,10000000): return false
	if not Units.whole(b.get("crew0"),0,2147483647) or not Units.whole(b.get("close_search"),0,100000): return false
	if not b.get("team") is Array or b.team.size()>MAX_TEAM or not b.get("observed") is Array or b.observed.size()>40: return false
	for i in b.team:
		if not Units.whole(i,0,state.workers.size()-1): return false
	if not b.get("plans") is Array or not b.get("trials") is Array or b.plans.size()>MAX_TRIALS or b.trials.size()>b.plans.size(): return false
	for t in b.trials:
		if not t is Dictionary or t.size()!=7 or not Units.whole(t.get("before"),0,100000) or not Units.whole(t.get("after"),0,100000) or not t.get("reverted") is bool: return false
	return b.get("standard") is Dictionary and b.get("follow") is Dictionary

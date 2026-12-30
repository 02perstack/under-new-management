extends RefCounted
## #1597 (ACC-6112): what only a visit shows. The manager walks to a place, the clock runs meanwhile, and on arrival the visit
## notes what can be seen there in that minute. Each fact is read from the hidden part of the model, never invented: a lapse from a
## standard, a machine that is run past its instruction, a person who has stopped speaking up, and trouble of the next shift.
## An announced visit finds the place tidied and the people prepared; an unannounced one costs a little trust. The handover can
## only be seen while it happens. The minutes are game assumptions. State: floor_visits {shift, visits, now?}.
const Units=preload("res://game/sim/units.gd")
const Standards=preload("res://game/sim/standards_drift.gd")
const Problems=preload("res://game/sim/shift_problems.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const KEY="floor_visits"
const WALK={"machines":8,"store":10,"dock":12,"handover":10,"crew":6}
const CHANGE=30 # the handover is there to see in the first and the last half hour of a shift
const QUIET=40 # below this somebody keeps things to themselves
const TRUST=2
const MAX_VISITS=30
const PLACE_OF={"stop":"machines","away":"crew","late":"dock","rush":"dock"}
## What a visitor sees, by kind; %s is the machine, the person or the supplier.
const SEEN={
	"drift":"At %s a step of the instruction is left out. Nobody hides it, and nobody has written it down.",
	"quiet":"%s starts a sentence and stops when you look up.",
	"stop":"The person at %s listens to the machine for a while: \"It will not run through tomorrow.\"",
	"away":"%s has something to tell you about tomorrow, and has not dared to ask.",
	"late":"The driver of the supplier %s says that tomorrow's load has not been packed yet.",
	"rush":"A driver of %s asks what your fastest delivery would be. They will need something soon.",
}

static func book(model) -> Dictionary: return model.s.get(KEY,{})
static func into(model, minute: int) -> int: return minute-int(model.shift_start())
static func can_visit(model) -> bool: return model.is_campaign() and not model.s.stations.is_empty()

## Everything that no page of the desk shows now: [{id, place, kind, who}]. A fact that people can hide is marked `shy`.
static func facts(model) -> Array:
	var found: Array=Standards.open_lapses(model).map(func(lapse): return {"id":"lapse:%d" % int(lapse.kind),"place":Standards.LAPSES[int(lapse.kind)][0],"kind":"lapse","who":"","shy":true})
	for at in model.s.stations.size():
		if model.s.stations[at].get("instruction",{}).get("drift",false): found.append({"id":"drift:%d" % at,"place":"machines","kind":"drift","who":model.station_name(model.s.stations[at]),"shy":true})
	for at in model.s.workers.size():
		if not model.s.workers[at].has("departed") and int(Talk.state_for(model,at).voice)<QUIET: found.append({"id":"quiet:%d" % at,"place":"crew","kind":"quiet","who":str(model.s.workers[at].name),"shy":true})
	var trouble: Dictionary={} if model.shift_ended() else Problems.forecast(model)
	if not trouble.is_empty(): found.append({"id":"tomorrow","place":PLACE_OF[trouble.kind],"kind":trouble.kind,"who":str(trouble.name),"shy":false})
	return found

## "" when the manager has set off, else why not.
static func start(model, place: String, announced: bool) -> String:
	if not WALK.has(place) or not can_visit(model): return "Choose a place on your floor."
	if book(model).has("now"): return "You are already on your way."
	var arrive: int=int(model.s.minute)+WALK[place]
	if model.shift_ended() or into(model,arrive)>=model.SHIFT_LENGTH: return "The shift ends before you get there."
	var held: Dictionary=today(model)
	held.now={"place":place,"announced":announced,"arrive":arrive}
	return ""

## The visits of this shift; yesterday's are forgotten with yesterday's facts.
static func today(model) -> Dictionary:
	var held: Dictionary=model.s.get_or_add(KEY,{"shift":Standards.shift(model),"visits":[]})
	if int(held.shift)!=Standards.shift(model): held.merge({"shift":Standards.shift(model),"visits":[]},true)
	return held

## Once a minute: on arrival, what can be seen there and then is written down.
static func advance(model) -> void:
	if not book(model).has("now") or int(model.s.minute)<int(model.s[KEY].now.arrive): return
	var held: Dictionary=today(model)
	var visit: Dictionary=held.now
	held.erase("now")
	var minute: int=int(model.s.minute)
	var there: bool=visit.place!="handover" or into(model,minute)<=CHANGE or into(model,minute)>=model.SHIFT_LENGTH-CHANGE
	var seen: Array=facts(model).filter(func(fact): return there and fact.place==visit.place and not (visit.announced and fact.shy))
	if not visit.announced and there:
		for at in model.s.workers.size():
			if model.s.workers[at].has("departed"): continue
			var rec: Dictionary=Talk.state_for(model,at)
			rec.trust=clampi(int(rec.trust)-TRUST,0,100)
			Talk.trust_map(model)[str(at)]=rec
	held.visits.append({"place":visit.place,"announced":visit.announced,"minute":minute,"there":there,"seen":seen.map(func(fact): return {"id":fact.id,"kind":fact.kind,"who":fact.who})})
	if held.visits.size()>MAX_VISITS: held.visits.pop_front()

static func seen_ids(model) -> Array:
	var ids: Array=[]
	if int(book(model).get("shift",0))==Standards.shift(model): for visit in book(model).get("visits",[]): for fact in visit.seen: if fact.id not in ids: ids.append(fact.id)
	return ids

## For the evening: what was there all the same and no page and no visit showed.
static func missed(model) -> Array:
	var ids: Array=seen_ids(model)
	return facts(model).filter(func(fact): return fact.id not in ids)

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var held=state[KEY]
	if not held is Dictionary or held.size()!=2+int(held.has("now")) or not Units.whole(held.get("shift"),1,1000000) or not held.get("visits") is Array or held.visits.size()>MAX_VISITS: return false
	if held.has("now"):
		var now=held.now
		if not now is Dictionary or now.size()!=3 or not WALK.has(now.get("place")) or not now.get("announced") is bool or not Units.whole(now.get("arrive"),0,2147483647): return false
	for visit in held.visits:
		if not visit is Dictionary or visit.size()!=5 or not WALK.has(visit.get("place")) or not visit.get("announced") is bool or not visit.get("there") is bool or not Units.whole(visit.get("minute"),0,int(state.minute)) or not visit.get("seen") is Array: return false
		for fact in visit.seen:
			if not fact is Dictionary or fact.size()!=3 or not fact.get("id") is String or not fact.get("who") is String or not (fact.get("kind")=="lapse" or SEEN.has(fact.get("kind"))): return false
			if fact.kind=="lapse" and not Units.whole(fact.id.get_slice(":",1).to_int(),0,Standards.LAPSES.size()-1): return false
	return true

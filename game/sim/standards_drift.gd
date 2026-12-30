extends RefCounted
## #1611 (ACC-6116): small lapses from the crew's own standards. A campaign shift may open with one more; none does any harm by
## itself, and no figure shows them. Once BREAKS_AT are open together a machine fails, about thirty shifts after the first began.
## A routine check takes one person ten minutes and puts the oldest lapse right. No lapse is about safety: danger is never hidden
## for the sake of a lesson. The rate and the minutes are game assumptions. State: standards {lapses, checks, failures}.
const Draws=preload("res://game/sim/draws.gd")
const Units=preload("res://game/sim/units.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const KEY="standards"
const LAPSE_PERCENT=25
const BREAKS_AT=7
const CHECK_MINUTES=10
const VOICE=4 # what the person who finds one gains in openness: they were thanked, not blamed
const MAX_ROWS=60
## Where a visitor can see each lapse (floor_visits.gd), and what it looks like.
const LAPSES=[
	["store","The stock card is filled in at the end of the day, from memory."],
	["machines","The first piece of a batch is no longer measured."],
	["machines","The daily cleaning of the machines is left out when there is a lot to do."],
	["dock","Deliveries are counted from the note, not from the pallet."],
	["handover","The handover is one sentence at the door."],
	["store","Tools go back to the nearest bench, not to their place."],
	["machines","The check list is ticked on Monday for the whole week."],
	["dock","Returned material stands beside good material again."],
]

static func book(model) -> Dictionary: return model.s.get(KEY,{})
static func shift(model) -> int: return int(model.s.get("business",{}).get("shift",1))

## Not in a role day, which was measured without it, nor on a floor where the player is spared: Supported and casual games.
static func applies(model) -> bool:
	return model.is_campaign() and not model.s.business.has("authored_day") and int(model.s.business.get("difficulty",1))>0 and not model.s.get("casual_factory",false)

static func open_lapses(model) -> Array: return book(model).get("lapses",[]).filter(func(lapse): return not lapse.has("closed"))

## Runs as a shift opens.
static func open_shift(model) -> void:
	if not applies(model): return
	var now: int=shift(model)
	var run_seed: int=int(model.s.business.get("shift_problem",{}).get("seed",0))
	var left: Array=range(LAPSES.size()).filter(func(kind): return open_lapses(model).all(func(lapse): return int(lapse.kind)!=kind))
	if not left.is_empty() and Draws.chance(LAPSE_PERCENT/100.0,run_seed,"standard_lapse","shift",now):
		var held: Dictionary=model.s.get_or_add(KEY,{"lapses":[],"checks":[],"failures":[]})
		held.lapses.append({"kind":left[int(Draws.unit(run_seed,"standard_lapse_kind","shift",now)*left.size())],"shift":now})
		if held.lapses.size()>MAX_ROWS: held.lapses.pop_front()
	var lapses: Array=open_lapses(model)
	if lapses.size()<BREAKS_AT: return
	# The most worn machine that stands idle; a batch in hand is never spoiled.
	var worst: int=-1
	for at in model.s.stations.size():
		var station: Dictionary=model.s.stations[at]
		if int(station.busy)<0 and not station.get("broken",false) and (worst<0 or int(station.get("wear",0))>int(model.s.stations[worst].get("wear",0))): worst=at
	if worst<0: return # every machine is busy: the next shift opens with the same seven
	model.s.stations[worst].broken=true
	var began: int=int(lapses[0].shift)
	var failures: Array=book(model).failures
	failures.append({"shift":now,"began":began,"count":lapses.size(),"station":model.station_name(model.s.stations[worst])})
	if failures.size()>MAX_ROWS: failures.pop_front()
	for lapse in lapses: lapse.closed=now # after the failure everybody goes through every standard
	model.log_f("%s failed as the shift opened. No single cause: %d small lapses had added up since shift %d.",[model.station_name(model.s.stations[worst]),lapses.size(),began])

static func checked(model) -> bool: return book(model).get("checks",[]).any(func(entry): return int(entry.shift)==shift(model))

## One person walks through the standards for ten minutes, once a shift. The oldest lapse is found first and put right at once.
static func check(model, worker: int) -> String:
	if worker<0 or worker>=model.s.workers.size() or not model.within_worker_calendar(model.s.workers[worker]) or int(model.s.workers[worker].job)>=0: return "Choose somebody who is free."
	if model.shift_ended(): return "Check the standards during an open shift."
	if checked(model): return "The standards were checked this shift."
	var who: Dictionary=model.s.workers[worker]
	var held: Dictionary=model.s.get_or_add(KEY,{"lapses":[],"checks":[],"failures":[]})
	who.get_or_add("incident_absences",[]).append([int(model.s.minute),int(model.s.minute)+CHECK_MINUTES])
	var lapses: Array=open_lapses(model)
	held.checks.append({"shift":shift(model),"who":str(who.name),"found":-1 if lapses.is_empty() else int(lapses[0].kind)})
	if held.checks.size()>MAX_ROWS: held.checks.pop_front()
	if lapses.is_empty():
		model.log_f("%s checked the standards: everything is done as agreed.",[who.name])
		return "%s checked the standards: everything is done as agreed." % who.name
	var began: int=int(lapses[0].shift)
	put_right(model,int(lapses[0].kind))
	var rec: Dictionary=Talk.state_for(model,worker)
	rec.voice=clampi(int(rec.voice)+VOICE,0,100)
	Talk.trust_map(model)[str(worker)]=rec
	model.log_f("%s checked the standards and found a small lapse from shift %d. It is put right, before it cost anything.",[who.name,began])
	return "%s checked the standards and found a small lapse from shift %d. It is put right, before it cost anything." % [who.name,began]

static func put_right(model, kind: int) -> bool:
	for lapse in open_lapses(model): if int(lapse.kind)==kind:
		lapse.closed=shift(model)
		return true
	return false

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var held=state[KEY]
	if not held is Dictionary or held.size()!=3 or not state.has("business"): return false
	for key in ["lapses","checks","failures"]: if not held.get(key) is Array or held[key].size()>MAX_ROWS: return false
	var now: int=int(state.business.get("shift",1))
	for lapse in held.lapses:
		if not lapse is Dictionary or lapse.size()!=2+int(lapse.has("closed")) or not Units.whole(lapse.get("kind"),0,LAPSES.size()-1) or not Units.whole(lapse.get("shift"),1,now): return false
		if lapse.has("closed") and not Units.whole(lapse.closed,int(lapse.shift),now): return false
	for entry in held.checks:
		if not entry is Dictionary or entry.size()!=3 or not entry.get("who") is String or not Units.whole(entry.get("shift"),1,now) or not Units.whole(entry.get("found"),-1,LAPSES.size()-1): return false
	for failure in held.failures:
		if not failure is Dictionary or failure.size()!=4 or not failure.get("station") is String or not Units.whole(failure.get("shift"),1,now) or not Units.whole(failure.get("began"),1,int(failure.shift)) or not Units.whole(failure.get("count"),BREAKS_AT,LAPSES.size()): return false
	return true

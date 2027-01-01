extends RefCounted
## #1633: a day is no win when somebody was hurt, worked beside an open danger or was worn out to get there. Every floor keeps note of it
## minute by minute, so that the result can name the person and the cause before any figure. It changes nothing in the shop, and the goals
## that were met stay met. Exposure is counted in minutes and foretells no injury; tiredness is the game's own number, not a measure of health.
## Optional state.harm: [{"shift", "who", "kind", "minutes", "station", "hazard", "order"}], the newest last.
const Units=preload("res://game/sim/units.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const KEY="harm"
const KINDS=["hurt","exposed","worn"] # in the order in which the result names them
const WON="goal_met_at" ## Casual Factory goes on after its goal: the minute it was first met. What happens later takes no win back.
const ROWS=60
const AT_WORK=["To pickup","Carrying","Processing","Resuming"]

static func shift_of(state: Dictionary) -> int: return int(state.get("business",{}).get("shift",1))

## One more minute of the same harm to the same person is one row that grows.
static func note(model, who: int, kind: String, station: int=-1, hazard: String="", order: int=-1) -> void:
	if model.s.has(WON): return
	var held: Array=model.s.get_or_add(KEY,[])
	var fresh: Dictionary={"shift":shift_of(model.s),"who":str(model.s.workers[who].name),"kind":kind,"minutes":1,
		"station":model.station_name(model.s.stations[station]) if station>=0 else "","hazard":hazard,"order":order}
	for row in held:
		if row.shift==fresh.shift and row.who==fresh.who and row.kind==kind and row.station==fresh.station and row.hazard==hazard:
			row.minutes+=1
			return
	held.append(fresh)
	if held.size()>ROWS: held.pop_front()

## Somebody who went home, is ill, on leave or on a break keeps the task that waits for them, and so does somebody whose machine is stopped.
static func works(model, worker: Dictionary) -> bool:
	return model.within_worker_calendar(worker) and (int(worker.job)<0 or int(worker.station)<0 or not model.station_outage_active(model.s.stations[int(worker.station)]))

## Every minute, after the crew has worked.
static func advance(model) -> void:
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if int(worker.get("wellbeing",{}).get("fatigue",0))<Wellbeing.EXHAUSTED or not works(model,worker): continue
		if worker.task in AT_WORK or worker.task==Wellbeing.VEHICLE_DUTY or worker.task in Wellbeing.HANDLING_DUTIES:
			note(model,index,"worn",-1,"",int(worker.job))
	for case in model.s.get("delegation",{}).get("cases",[]):
		if case.kind=="injury" and int(case.get("fired_at",-1))==int(model.s.minute): note(model,int(case.worker),"hurt",int(case.station))
	for incident in model.s.get("safety_incidents",[]):
		if incident.has("absent") and int(incident.minute)==int(model.s.minute): note(model,int(incident.absent),"hurt",int(incident.station),str(incident.hazard))
	if model.s.get("casual_factory",false) and not model.s.has(WON) and load("res://game/sim/scenario_stars.gd").goal_met(model): model.s[WON]=int(model.s.minute)

## Who paid, the worst first: one row for each person, kind and cause. `shift` 0 means every shift there was.
static func found(model, shift: int=0) -> Array:
	var rows: Array=[]
	for kind in KINDS:
		for row in model.s.get(KEY,[]):
			if row.kind!=kind or (shift>0 and int(row.shift)!=shift): continue
			var same: Array=rows.filter(func(other): return other.kind==kind and other.who==row.who and other.station==row.station and other.hazard==row.hazard)
			if same.is_empty(): rows.append(row.duplicate())
			else: same[0].minutes+=int(row.minutes)
	return rows

## Who paid for the result in hand: this shift, or the whole run where the shifts of a shop never end.
static func paid(model) -> Array: return found(model,0 if model.s.get("casual_factory",false) else shift_of(model.s))

## Who paid on the day that kept the last contract; that day may lie some shifts back.
static func paid_at_the_end(model) -> Array:
	var record: Dictionary=model.s.get("business",{}).get("chapters",{}).get("finale_record",{})
	var rows: Array=found(model,int(record.shift)) if record.has("shift") else []
	return rows if not rows.is_empty() or not model.business_goal_met() else paid(model)

static func valid_state(state: Dictionary) -> bool:
	if state.has(WON) and not Units.whole(state[WON],0,int(state.minute)): return false
	if not state.has(KEY): return true
	if not state[KEY] is Array or state[KEY].size()>ROWS: return false
	return state[KEY].all(func(row): return row is Dictionary and row.size()==7 and Units.whole(row.get("shift"),1,shift_of(state)) and row.get("kind") is String and row.kind in KINDS \
		and ["who","station","hazard"].all(func(key): return row.get(key) is String and row[key].length()<=160) \
		and Units.whole(row.get("minutes"),1,int(state.minute)) and Units.whole(row.get("order"),-1,2147483647))

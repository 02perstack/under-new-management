extends RefCounted
## #544: what the people next door have noticed in the last five days, read from the records, and two things the player can
## do about it: warn them before a loud night, or open the doors for an afternoon. Their opinion changes what a new hire
## costs, because the next candidate asks around. Fictional balance. Draft: nobody who does this work has reviewed it.
const Crisis=preload("res://game/sim/public_crisis.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="neighbours"
const WINDOW=5*1440
const VISIT_COST=150
const VISIT_MINUTES=45
const HIRE_SHARE=120 # what a good or bad name takes off or adds to the cost of a hire
const FRIENDLY=2
const UPSET=-2
const MAX_ENTRIES=64
const LISTS=["warned","visits"]

static func recent(model, list: String) -> Array:
	return model.s.get(KEY,{}).get(list,[]).filter(func(minute): return int(minute)>int(model.s.minute)-WINDOW)

## Loads that left in a night nobody next door was warned about.
static func surprise_loads(model) -> int:
	var warned: Array=model.s.get(KEY,{}).get("warned",[])
	return model.s.jobs.filter(func(job):
		if not job.has("dispatched_at") or not Crisis.quiet(int(job.dispatched_at)) or int(job.dispatched_at)<=int(model.s.minute)-WINDOW: return false
		return not warned.any(func(minute): return int(job.dispatched_at)>=int(minute) and int(job.dispatched_at)<Crisis.next_morning(int(minute)))).size()

## What they have noticed: {text, values, points}. Every row is a fact in the save.
static func noticed(model) -> Array:
	var rows: Array=[]
	var add=func(text: String, values: Array, points: int): rows.append({"text":text,"values":values,"points":points})
	var loads: int=surprise_loads(model)
	if loads>0: add.call("Loads left at night without a warning: %d",[loads],-mini(loads,2))
	if not recent(model,"warned").is_empty(): add.call("You warned them before a loud night.",[],0)
	var said: Array=Crisis.statements(model.s).filter(func(entry): return entry.kind in ["night","incident"])
	if said.any(func(entry): return entry.state=="contradicted"): add.call("Something you said in public was not true, and you have not corrected it.",[],-2)
	if said.any(func(entry): return entry.answer=="facts" and int(entry.minute)>int(model.s.minute)-WINDOW): add.call("When they asked, you told them what the records show.",[],1)
	if model.s.get("safety_incidents",[]).any(func(incident): return int(incident.minute)<=int(model.s.minute) and not incident.has("controlled_at")): add.call("A safety incident is still open.",[],-1)
	if Crisis.quiet_hours(model.s): add.call("Loads stay in from 22:00 to 06:00.",[],1)
	if not recent(model,"visits").is_empty(): add.call("They have seen the workshop at an open afternoon.",[],2)
	return rows

static func points(model) -> int:
	return noticed(model).reduce(func(sum, row): return sum+int(row.points),0)

static func opinion(model) -> String:
	var sum: int=points(model)
	return "friendly" if sum>=FRIENDLY else ("upset" if sum<=UPSET else "watchful")

static func hire_change(model) -> int:
	return {"friendly":-HIRE_SHARE,"watchful":0,"upset":HIRE_SHARE}[opinion(model)]

static func warn_issue(model) -> String:
	if not model.is_business() or model.s.has("shipping"): return "No loads leave from here at night."
	if Crisis.quiet_hours(model.s): return "Loads already stay in at night."
	if not recent(model,"warned").is_empty(): return "They have put up with one loud night. Another warning works %d days after the last." % (WINDOW/1440)
	return ""

## One announced night in WINDOW: it covers every load until six in the morning after now.
static func warn(model) -> String:
	var issue: String=warn_issue(model)
	if not issue.is_empty(): return issue
	note(model,"warned")
	var text: String="The neighbours know that loads may leave tonight."
	model.log_event(text)
	return text

static func visit_issue(model, by: int) -> String:
	if not model.is_business() or model.shift_ended(): return "Open the doors during a business shift."
	if not recent(model,"visits").is_empty(): return "They were here not long ago. Another afternoon helps %d days after the last." % (WINDOW/1440)
	if model.s.cash<VISIT_COST: return "An open afternoon costs $%d." % VISIT_COST
	return "" if Safety.present(model,by) else "Choose someone who is on the floor."

## Somebody shows the neighbours round and is away from the work for VISIT_MINUTES.
static func visit(model, by: int) -> String:
	var issue: String=visit_issue(model,by)
	if not issue.is_empty(): return issue
	model.spend(VISIT_COST)
	note(model,"visits")
	var worker: Dictionary=model.s.workers[by]
	worker.get_or_add("incident_absences",[]).append([int(model.s.minute),int(model.s.minute)+VISIT_MINUTES])
	var text: String="%s shows the neighbours round for %d minutes." % [worker.name,VISIT_MINUTES]
	model.log_event(text)
	return text

static func note(model, list: String) -> void:
	var kept: Array=model.s.get_or_add(KEY,{"warned":[],"visits":[]})[list]
	kept.append(int(model.s.minute))
	if kept.size()>MAX_ENTRIES: kept.pop_front()

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var record=state[KEY]
	if not record is Dictionary or record.size()!=LISTS.size(): return false
	for list in LISTS:
		if not record.get(list) is Array or record[list].size()>MAX_ENTRIES: return false
		var previous: int=0
		for minute in record[list]:
			if not Units.whole(minute,previous,int(state.minute)): return false
			previous=int(minute)
	return true

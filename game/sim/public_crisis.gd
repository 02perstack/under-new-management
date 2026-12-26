extends RefCounted
## #544: a serious event in public. Draft: nobody who does this work has reviewed it.
##
## Records system outage: the "systems" disruption of maintenance.gd, with the paper work it leaves behind. Stopping starts
## and ships no order. On paper one order at a time is released, on the fallback's half pace and cost, and finished orders
## ship. Each of both leaves a slip (event.slips), and an order started on a slip does not ship until, after the outage,
## somebody leaves the floor to enter the slips (event.entry).
##
## Statements: what was said outside about an event the save holds. The answer is the facts, what is not known with a
## promised update, a claim that goes further than the records, or nothing. A claim is compared with the records at
## check_at; a wrong claim or a missed update comes back as an alert until it is followed up. No score and no draw. Two wrong
## claims reach people who saw it: neighbours who were promised quiet nights get the gate shut at night until they hear the facts,
## and the crew speak up less after a machine was called safe that nobody had checked.
##
## Neighbours: a load that leaves at night without notice is a night nobody told them about (nights, each named by the minute it
## ends). A word to them clears those; after SILENT_NIGHTS without one they go to the landlord, who shuts the gate as well. Notice
## given in the day covers the coming night (notice), at most NOTICES_A_WEEK, because every night is no exception.

const Recall=preload("res://game/sim/recall_notice.gd")
const Inventory=preload("res://game/sim/inventory_policy.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Units=preload("res://game/sim/units.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const KEY="public_crisis"
const SLIP_MINUTES=4
const CHECK_MINUTES=30
const UPDATE_MINUTES=60
const LATE_NEWS=30
const MAX_STATEMENTS=64
const QUIET_FROM=22*60
const QUIET_UNTIL=6*60
const GATE_SHUT=-1 # the gate is shut at night until the neighbours have heard the facts
const UNTRUE_VOICE=10 # fictional balance: readiness to speak up that a false word about safety costs each of the crew
const SILENT_NIGHTS=3 # fictional balance
const NOTICES_A_WEEK=2 # fictional balance
const NEIGHBOURS=MAX_STATEMENTS # the alert index of the neighbours, which no statement can have
const ANSWERS=["facts","unknown","claim","decline"]
const STATES={"facts":["said"],"decline":["said"],"unknown":["open","due","closed"],"claim":["open","held","contradicted","closed"]}
const FACTS={"lot":["held","checked","failures","shipped","out"],"recall":["held","checked","failures","shipped","out"],
	"incident":["controlled"],"late":["delivered","late"],"night":["loads"]}

# ---------------------------------------------------------------- records system outage

static func events(state: Dictionary) -> Array:
	return state.get("continuity",{}).get("events",[])

static func outages(state: Dictionary) -> Array:
	return events(state).filter(func(event): return event.kind=="systems")

static func paper_event(state: Dictionary) -> Dictionary:
	if events(state).any(func(event): return event.state=="active" and event.response=="controlled_shutdown"): return {}
	for event in outages(state):
		if event.state=="active" and event.response=="manual_fallback": return event
	return {}

## shortcut: an order for the outbound desk gets no slip, because that desk ships it by its own rules; add one when the desk can hold an order.
static func write_slip(model, job: Dictionary) -> void:
	var event: Dictionary=paper_event(model.s)
	if event.is_empty() or job.has("outbound_order") or int(job.id) in event.get("slips",[]): return
	event.get_or_add("slips",[]).append(int(job.id))
	model.trace_order(job,"Shipped on a paper slip." if job.status=="In transit" else "Released on a paper slip. It ships once the slip is in the records.")

static func caught_up(state: Dictionary, event: Dictionary) -> bool:
	return event.get("slips",[]).is_empty() or (event.has("entry") and int(state.minute)>=int(event.entry.until))

## True while a paper slip of the order, or of a part in it, is not in the records.
static func on_slip(state: Dictionary, job: Dictionary) -> bool:
	for event in events(state):
		if event.has("slips") and int(job.id) in event.slips and not caught_up(state,event): return true
	return job.get("components",[]).any(func(child): return on_slip(state,state.jobs[int(child)]))

static func find_event(state: Dictionary, id: int) -> Dictionary:
	for event in outages(state):
		if int(event.id)==id: return event
	return {}

## Changes how the shop works while the records system is down: "manual_fallback" (paper) or "shift_work" (no new orders).
static func respond(model, id: int, response: String) -> String:
	var event: Dictionary=find_event(model.s,id)
	if event.is_empty() or event.state not in ["scheduled","active"] or event.response=="controlled_shutdown" or response not in ["manual_fallback","shift_work"] or response==event.response: return "That change is not open now."
	event.response=response
	var text: String="Records system down: orders are released on paper slips." if response=="manual_fallback" else "Records system down: no order starts or ships."
	model.log_event(text)
	return text

## The catch-up: one person leaves the floor for SLIP_MINUTES a slip.
static func enter_slips(model, id: int, by: int) -> String:
	var event: Dictionary=find_event(model.s,id)
	if event.is_empty() or event.state!="ended" or event.has("entry") or event.get("slips",[]).is_empty(): return "There are no paper slips to enter now."
	if model.shift_ended(): return "Enter the slips during an open shift."
	if not Safety.present(model,by): return "Choose someone who is on the floor."
	var worker: Dictionary=model.s.workers[by]
	var until: int=int(model.s.minute)+SLIP_MINUTES*event.slips.size()
	event.entry={"by":by,"from":int(model.s.minute),"until":until}
	worker.get_or_add("incident_absences",[]).append([int(model.s.minute),until])
	var text: String="%s leaves the floor to enter %d paper slips. Those orders can ship from minute %d." % [worker.name,event.slips.size(),until]
	model.log_event(text)
	return text

## For a comparison run: the first person free, else anyone present, does the catch-up as soon as it can start.
static func catch_up(model) -> void:
	for event in outages(model.s):
		if event.state=="ended" and not event.has("entry") and event.has("slips"): enter_slips(model,int(event.id),clerk(model))

static func clerk(model) -> int:
	var here: Array=range(model.s.workers.size()).filter(func(i): return Safety.present(model,i) and not model.s.workers[i].has("departed"))
	var free: Array=here.filter(func(i): return int(model.s.workers[i].job)<0 and int(model.s.workers[i].training)==0)
	return free[0] if not free.is_empty() else (here[0] if not here.is_empty() else -1)

## A person who goes to another site leaves their entries and recovery checks behind without a name.
static func drop_worker(state: Dictionary, index: int) -> void:
	for event in events(state):
		for step in ["entry","recovered"]:
			if event.has(step) and int(event[step].by)==index: event[step].by=-1

static func valid_slips(state: Dictionary, event: Dictionary) -> bool:
	if not event.has("slips"): return not event.has("entry")
	if event.kind!="systems" or event.state=="scheduled" or not event.slips is Array or event.slips.is_empty(): return false
	for i in event.slips.size():
		if not Units.whole(event.slips[i],0,state.jobs.size()-1) or event.slips.find(event.slips[i])!=i: return false
	if not event.has("entry"): return event.state!="recovered"
	var entry=event.entry
	return entry is Dictionary and entry.size()==3 and event.state in ["ended","recovered"] and Units.whole(entry.get("by"),-1,state.workers.size()-1) \
		and Units.whole(entry.get("from"),int(event.end),int(state.minute)) and Units.whole(entry.get("until"),0,2147483647) \
		and int(entry.until)==int(entry.from)+SLIP_MINUTES*event.slips.size()

# ---------------------------------------------------------------- night loads and the quiet-hours rule

static func quiet(minute: int) -> bool:
	var clock: int=(minute+8*60)%1440 # minute 0 is 08:00
	return clock>=QUIET_FROM or clock<QUIET_UNTIL

static func night_loads(state: Dictionary, after: int=-1) -> int:
	return state.jobs.filter(func(job): return job.has("dispatched_at") and int(job.dispatched_at)>after and quiet(int(job.dispatched_at)) and not told(state,next_morning(int(job.dispatched_at)))).size()

## Whether the neighbours had notice of the night that ends at this minute.
static func told(state: Dictionary, morning: int) -> bool:
	return state.get(KEY,{}).get("notice",[]).any(func(night): return int(night)==morning)

static func silent_nights(state: Dictionary) -> int:
	return state.get(KEY,{}).get("nights",[]).size()

static func promised_quiet(state: Dictionary) -> bool:
	return statements(state).any(func(entry): return entry.kind=="night" and entry.answer=="claim" and entry.state=="open")

## The minute at which the next night that has not begun ends.
static func coming_night(minute: int) -> int:
	var wait: int=posmod(QUIET_FROM-minute-8*60,1440)
	return next_morning(minute+(wait if wait>0 else 1440))

## Why the neighbours cannot be given notice of the coming night; "" when they can.
static func notice_issue(state: Dictionary) -> String:
	var night: int=coming_night(int(state.minute))
	if state.has("shipping"): return "Booked carriers come at their own times."
	if gate_shut(state) and (int(state[KEY].gate)==GATE_SHUT): return "The gate is shut at night. Tell the neighbours the facts first."
	if quiet_hours(state): return "Your own rule keeps loads in at night."
	if promised_quiet(state): return "You promised quiet nights. Tell the neighbours the facts before you ask for an exception."
	if told(state,night): return "The neighbours already know about the coming night."
	if state.get(KEY,{}).get("notice",[]).filter(func(told_night): return int(told_night)>night-7*1440).size()>=NOTICES_A_WEEK: return "The neighbours have had two such nights in a week. One more would be no exception."
	return ""

static func give_notice(model) -> String:
	var issue: String=notice_issue(model.s)
	if not issue.is_empty(): return issue
	section(model).get_or_add("notice",[]).append(coming_night(int(model.s.minute)))
	model.log_event("The neighbours know that loads may leave in the coming night.")
	return ""

## A load of the floor's own dispatch has just left.
static func load_left(model) -> void:
	var minute: int=int(model.s.minute)
	if not quiet(minute) or told(model.s,next_morning(minute)) or promised_quiet(model.s): return
	var nights: Array=section(model).get_or_add("nights",[])
	if not nights.is_empty() and int(nights.back())==next_morning(minute): return
	nights.append(next_morning(minute))
	if nights.size()<SILENT_NIGHTS:
		if nights.size()==SILENT_NIGHTS-1: model.log_event("Loads left on two nights and nobody told the neighbours. After a third night they go to the landlord.")
		return
	section(model).erase("nights")
	section(model).gate=GATE_SHUT
	model.log_event("The neighbours went to the landlord, because nobody told them about the loads at night. The gate is shut from 22:00 to 06:00.")

static func quiet_hours(state: Dictionary) -> bool:
	return state.get(KEY,{}).get("quiet_hours",false)

## The landlord keeps the gate shut at night after a broken promise of quiet: until the facts are told, and that night after them.
static func gate_shut(state: Dictionary) -> bool:
	if not state.get(KEY,{}).has("gate"): return false
	return int(state[KEY].gate)==GATE_SHUT or int(state.minute)<int(state[KEY].gate)

static func next_morning(minute: int) -> int:
	return minute+1440-posmod(minute+8*60-QUIET_UNTIL,1440)

## The owner's rule for the floor's own dispatch. shortcut: booked carriers keep their pickup times; hold them too when a night run can have them.
static func set_quiet_hours(model, on: bool) -> String:
	if quiet_hours(model.s)==on: return "That rule is already set."
	section(model).quiet_hours=on
	var text: String="Loads now wait from 22:00 to 06:00." if on else "Loads may now leave at any hour."
	model.log_event(text)
	return text

## Why a finished order may not leave now; "" when it may. shortcut: stopping does not hold a booked carrier; add it when shipping.gd can unload one.
static func dispatch_issue(state: Dictionary, job: Dictionary) -> String:
	if on_slip(state,job): return "Passed inspection. It ships once its paper slip is in the records."
	if state.has("shipping"): return ""
	if outages(state).any(func(event): return event.state=="active" and event.response!="manual_fallback"): return "Passed inspection. It ships when the records system is back."
	return "Passed inspection. Loads wait until 06:00." if (quiet_hours(state) or gate_shut(state)) and quiet(int(state.minute)) else ""

static func dispatch_waits(state: Dictionary, job: Dictionary) -> bool:
	return not dispatch_issue(state,job).is_empty()

# ---------------------------------------------------------------- questions and statements

static func section(model) -> Dictionary:
	return model.s.get_or_add(KEY,{"statements":[],"quiet_hours":false})

static func statements(state: Dictionary) -> Array:
	return state.get(KEY,{}).get("statements",[])

## The customer order furthest past its promise, delivered or not, once it is LATE_NEWS late.
static func late_order(model) -> int:
	var worst: int=-1
	var most: int=LATE_NEWS-1
	for job in model.s.jobs:
		if job.has("component_for") or job.status in ["Scheduled","Consumed"]: continue
		var late: int=lateness(model,job)
		if late>most:
			most=late
			worst=int(job.id)
	return worst

static func lateness(model, job: Dictionary) -> int:
	return maxi(0,int(job.finished if job.status=="Delivered" else model.s.minute)-int(job.due))

## The events people outside can ask about now: goods recalled after shipping, a safety incident, the latest order and loads that left at night.
static func topics(model) -> Array:
	var found: Array=[]
	var lots: Array=model.s.get("supply",{}).get("lots",[])
	for id in lots.size():
		if lots[id].get("held",false) and not Recall.rows(model,"lot",id).is_empty(): found.append({"kind":"lot","ref":id})
	var recalls: Array=model.s.get(Inventory.KEY,{}).get("recalls",[])
	for id in recalls.size():
		if recalls[id].get("trigger","")!="drill" and not Recall.rows(model,"recall",id).is_empty(): found.append({"kind":"recall","ref":id})
	var incidents: Array=model.s.get("safety_incidents",[])
	for id in incidents.size():
		if int(incidents[id].minute)<=int(model.s.minute): found.append({"kind":"incident","ref":id})
	var late: int=late_order(model)
	if late>=0: found.append({"kind":"late","ref":late})
	if not model.s.has("shipping") and night_loads(model.s)>0: found.append({"kind":"night","ref":0})
	for entry in statements(model.s):
		var topic: Dictionary={"kind":entry.kind,"ref":int(entry.ref)}
		if entry.state in ["open","contradicted","due"] and topic not in found: found.append(topic)
	return found

## English name of a topic, for the event log and alerts; the page translates it.
static func subject(model, kind: String, ref: int) -> String:
	match kind:
		"lot","recall": return "recalled lot %s" % Recall.label(model,kind,ref)
		"incident":
			var incident: Dictionary=model.s.safety_incidents[ref]
			return "safety incident: %s at %s" % [incident.hazard,model.station_name(model.s.stations[int(incident.station)])]
		"late": return "late order %02d" % (ref+1)
	return "loads leaving at night"

## What the records hold about a topic now. Only this may be stated as fact.
static func facts(model, kind: String, ref: int) -> Dictionary:
	match kind:
		"lot","recall":
			var sum: Dictionary=Recall.totals(Recall.rows(model,kind,ref))
			return Recall.facts(model,kind,ref).merged({"shipped":int(sum.units),"out":int(sum.out)})
		"incident": return {"controlled":model.s.safety_incidents[ref].has("controlled_at")}
		"late": return {"delivered":model.s.jobs[ref].status=="Delivered","late":lateness(model,model.s.jobs[ref])}
	return {"loads":night_loads(model.s)}

## The minutes late grow by themselves, so they are not news.
static func same_facts(before: Dictionary, now: Dictionary) -> bool:
	return now.keys().all(func(key): return key=="late" or before[key]==now[key])

static func last_said(state: Dictionary, kind: String, ref: int) -> Dictionary:
	var said: Array=statements(state).filter(func(entry): return entry.kind==kind and int(entry.ref)==ref)
	return {} if said.is_empty() else said.back()

## Why this answer cannot be given now; "" when it can.
static func answer_issue(model, kind: String, ref: int, answer: String) -> String:
	if answer not in ANSWERS or {"kind":kind,"ref":ref} not in topics(model): return "Nobody is asking about that."
	if statements(model.s).size()>=MAX_STATEMENTS: return "The record of statements is full."
	var known: Dictionary=facts(model,kind,ref)
	if answer=="claim" and known.get("delivered",false): return "The order has already arrived."
	var last: Dictionary=last_said(model.s,kind,ref)
	if last.is_empty(): return ""
	if last.state=="contradicted": return "" if answer=="facts" else "Correct your last statement with the facts first."
	if last.state=="due": return "" if answer in ["facts","unknown"] else "Give the update you promised first."
	if not same_facts(last.facts,known): return ""
	if last.answer=="decline" and answer!="decline": return ""
	if last.answer in ["unknown","claim"] and last.state=="open" and answer=="facts": return ""
	return "Nothing has changed since your last answer."

static func has_question(model, topic: Dictionary) -> bool:
	var last: Dictionary=last_said(model.s,topic.kind,topic.ref)
	return last.is_empty() or last.state in ["contradicted","due"] or not same_facts(last.facts,facts(model,topic.kind,topic.ref))

## Records what was said. Facts close whatever was still open on the topic; an update closes a promised one.
static func speak(model, kind: String, ref: int, answer: String) -> String:
	var issue: String=answer_issue(model,kind,ref,answer)
	if not issue.is_empty(): return issue
	if answer!="decline":
		for entry in statements(model.s):
			if entry.kind==kind and int(entry.ref)==ref and (entry.state in ["contradicted","due"] or entry.state=="open" and (answer=="facts" or entry.answer=="unknown")): entry.state="closed"
	var minute: int=int(model.s.minute)
	section(model).statements.append({"kind":kind,"ref":ref,"answer":answer,"minute":minute,"check_at":check_minute(kind,answer,minute),
		"state":STATES[answer][0],"facts":facts(model,kind,ref)})
	var name: String=subject(model,kind,ref)
	if kind=="night" and answer!="decline": model.s[KEY].erase("nights")
	if kind=="night" and answer=="facts" and gate_shut(model.s) and int(model.s[KEY].gate)==GATE_SHUT: model.s[KEY].gate=next_morning(minute)
	match answer:
		"facts": model.log_event("Asked in public about %s: said what the records show." % name)
		"unknown": model.log_event("Asked in public about %s: said what is not known and promised an update by minute %d." % [name,minute+UPDATE_MINUTES])
		"claim": model.log_event("Asked in public about %s: gave a firm assurance." % name)
		_: model.log_event("Asked in public about %s: declined to answer." % name)
	return ""

static func check_minute(kind: String, answer: String, minute: int) -> int:
	if answer=="unknown": return minute+UPDATE_MINUTES
	if answer=="claim": return minute if kind=="night" else minute+CHECK_MINUTES
	return -1

static func claim_true(model, entry: Dictionary) -> bool:
	var ref: int=int(entry.ref)
	match str(entry.kind):
		"lot","recall": return facts(model,entry.kind,ref).out==0
		"incident": return facts(model,"incident",ref).controlled
		"late": return facts(model,"late",ref).delivered
	return night_loads(model.s,int(entry.minute))==0

## Each minute: a claim or a promised update whose minute has come is compared with the records. The night claim is about
## every later night, so it stays open while it is true. Statements on a site that is not in view wait until it is.
static func advance(model) -> void:
	for entry in statements(model.s):
		if entry.state!="open" or int(model.s.minute)<int(entry.check_at): continue
		if entry.answer=="unknown":
			entry.state="due"
			model.log_event("The public update promised about %s is due." % subject(model,entry.kind,int(entry.ref)))
		elif not claim_true(model,entry):
			entry.state="contradicted"
			model.log_event("The records contradict what was said in public about %s." % subject(model,entry.kind,int(entry.ref)))
			if entry.kind=="night":
				section(model).gate=GATE_SHUT
				model.log_event("The neighbours were promised quiet nights. The landlord now shuts the gate from 22:00 to 06:00.")
			elif entry.kind=="incident":
				for index in model.s.workers.size():
					if model.s.workers[index].has("departed"): continue
					var trust: Dictionary=Talk.state_for(model,index)
					trust.voice=maxi(0,int(trust.voice)-UNTRUE_VOICE)
					Talk.trust_map(model)[str(index)]=trust
				model.log_event("The crew know that nobody had checked the machine. They will speak up less readily.")
		elif entry.kind!="night": entry.state="held"

# ---------------------------------------------------------------- alerts and recovery

## Rows for the alert inbox (investigation.gd). index = a statement, or minus the number of an outage.
static func alerts(model) -> Array[Dictionary]:
	var found: Array[Dictionary]=[]
	for event in outages(model.s):
		var issue: String="Records system down" if event.state=="active" else ("Paper slips to enter" if event.state=="ended" and event.has("slips") and not event.has("entry") else "")
		if not issue.is_empty(): found.append({"category":"Equipment","entity":"crisis","index":-int(event.id),"issue":issue,"name":"Records system"})
	if silent_nights(model.s)==SILENT_NIGHTS-1: found.append({"category":"Delivery","entity":"crisis","index":NEIGHBOURS,"issue":"Neighbours not told","name":subject(model,"night",0)})
	var said: Array=statements(model.s)
	for index in said.size():
		if said[index].state not in ["contradicted","due"]: continue
		var category: String={"lot":"Quality","recall":"Quality","incident":"Safety"}.get(said[index].kind,"Delivery")
		found.append({"category":category,"entity":"crisis","index":index,"issue":"Public statement is wrong" if said[index].state=="contradicted" else "Public update due",
			"name":subject(model,said[index].kind,int(said[index].ref))})
	return found

## What is left before the business is back to normal after its serious events: {text, values, done}. Read from the records, so
## neither time nor money ticks a step off.
static func recovery(model) -> Array:
	var steps: Array=[]
	var add=func(text: String, values: Array, done: bool): steps.append({"text":text,"values":values,"done":done})
	for event in outages(model.s):
		if event.state=="scheduled": continue
		add.call("Records outage %d: the system is back",[int(event.id)],event.state!="active")
		if event.has("slips"): add.call("Records outage %d: %d paper slips are in the records",[int(event.id),event.slips.size()],event.state!="active" and caught_up(model.s,event))
		add.call("Records outage %d: the recovery check is recorded",[int(event.id)],event.state=="recovered")
	for topic in topics(model):
		var known: Dictionary=facts(model,topic.kind,topic.ref)
		match topic.kind:
			"lot","recall":
				var name: String=Recall.label(model,topic.kind,topic.ref)
				add.call("Lot %s: every affected customer knows",[name],Recall.rows(model,topic.kind,topic.ref).all(func(row): return not Recall.last_told(model,topic.kind,topic.ref,row.ref).is_empty()))
				add.call("Lot %s: every shipped unit is back or replaced (%d still out)",[name,known.out],known.out==0)
			"incident":
				var incident: Dictionary=model.s.safety_incidents[topic.ref]
				add.call("Incident at minute %d: the controls are checked",[int(incident.minute)],known.controlled)
				add.call("Incident at minute %d: the machine is working again",[int(incident.minute)],incident.has("recovered_at"))
			"late": add.call("Order %02d: the customer has the goods",[topic.ref+1],known.delivered)
	if model.s.get(KEY,{}).has("gate"): add.call("The gate is open at night again",[],not gate_shut(model.s))
	var open: int=statements(model.s).filter(func(entry): return entry.state in ["contradicted","due"]).size()
	if not statements(model.s).is_empty(): add.call("Public statements to correct or update: %d",[open],open==0)
	return steps

# ---------------------------------------------------------------- saves

## Nights are named by the minute they end, 06:00, and stand in order.
static func valid_nights(record: Dictionary, minute: int) -> bool:
	for row in [["nights",next_morning(minute)],["notice",coming_night(minute)]]:
		if not record.has(row[0]): continue
		var nights=record[row[0]]
		if not nights is Array or nights.is_empty() or (row[0]=="nights" and nights.size()>=SILENT_NIGHTS): return false
		var previous: int=0
		for night in nights:
			if not Units.whole(night,previous+1,row[1]) or posmod(int(night)+8*60-QUIET_UNTIL,1440)!=0: return false
			previous=int(night)
	return true

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var record=state[KEY]
	if not record is Dictionary or record.size()!=2+["gate","nights","notice"].filter(func(key): return record.has(key)).size() or not valid_nights(record,int(state.minute)) or (record.has("gate") and not Units.whole(record.gate,GATE_SHUT,2147483647)) or not record.get("quiet_hours") is bool or not record.get("statements") is Array or record.statements.size()>MAX_STATEMENTS: return false
	var previous: int=0
	for entry in record.statements:
		if not entry is Dictionary or entry.size()!=7 or not entry.get("kind") is String or not FACTS.has(entry.kind) or entry.get("answer") not in ANSWERS or entry.get("state") not in STATES[entry.answer]: return false
		if not Units.whole(entry.get("minute"),previous,int(state.minute)): return false
		previous=int(entry.minute)
		var minutes=entry.get("check_at")
		if not Units.whole(minutes,-1,2147483647) or int(minutes)!=check_minute(entry.kind,entry.answer,previous): return false
		var last: int={"lot":state.get("supply",{}).get("lots",[]).size(),"recall":state.get(Inventory.KEY,{}).get("recalls",[]).size(),
			"incident":state.get("safety_incidents",[]).size(),"late":state.jobs.size(),"night":1}[entry.kind]-1
		if not Units.whole(entry.get("ref"),0,last): return false
		if entry.kind=="incident" and int(state.safety_incidents[int(entry.ref)].minute)>previous: return false
		var known=entry.get("facts")
		if not known is Dictionary or known.size()!=FACTS[entry.kind].size(): return false
		for key in FACTS[entry.kind]:
			if key in ["held","controlled","delivered"]:
				if not known.get(key) is bool: return false
			elif not Units.whole(known.get(key),0,2147483647): return false
		if known.has("out") and (int(known.out)>int(known.shipped) or int(known.failures)>int(known.checked)): return false
	return true

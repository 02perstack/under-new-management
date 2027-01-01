extends RefCounted
## #108: the start-of-shift huddle. The board is today's real exceptions (the daily-action board's
## meeting()) plus absences, as a pure read: opening it changes nothing. Committing a huddle (a) takes the
## participants off the floor for its minutes (an incident-absence window, still paid, so the lost
## production is whatever the simulator then loses, never a granted number), (b) raises each participant's
## task clarity only for accurate board items the supervisor chose to share, and their willingness to raise
## problems only if the supervisor left time to listen, and (c) records the actions on the existing daily
## board without duplicating an open one. Running long adds only person-minutes. Fictional balance numbers.

const Daily=preload("res://game/sim/daily_management.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="huddle"
const MAX_RECORDS=64
const MAX_MINUTES=30
const MINUTES_PER_ITEM=1
const LISTEN_MINUTES=2
const CLARITY_PER_ITEM=8
const CLARITY_ITEMS=4        # the fifth item and later are noise: nothing more sticks
const VOICE_LISTENED=10
const VOICE_TALKED_AT=-3
const EFFECT_PERCENT=-4      # percent batch time, only for a participant who took in two or more items
const EFFECT_BATCHES=3
const SAID_BACK_BATCHES=6     # what a person said back in their own way stays with them longer, even one item

static func section(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]={"records":[],"next":1}
	return model.s[KEY]

static func absent_names(model) -> Array:
	return model.s.workers.filter(func(w): return not w.has("departed") and not model.within_worker_calendar(w)).map(func(w): return str(w.name))

## Today's board: actionable exceptions and information items, each with a stable id (kind|ref).
static func board(model) -> Dictionary:
	var items: Array=[]
	for item in Daily.meeting(model).items:
		var row: Dictionary=item.duplicate(true)
		row.key="%s|%s" % [item.kind,item.ref]
		items.append(row)
	var info: Array=[]
	var absent: Array=absent_names(model)
	if not absent.is_empty(): info.append({"key":"info|absent","condition":"Absent now: %s" % ", ".join(absent)})
	var open_stops: int=model.s.stations.filter(func(s): return s.get("holds",{}).has("report")).size()
	if open_stops>0: info.append({"key":"info|stops","condition":"%d machine(s) stopped for a safety concern" % open_stops})
	return {"minute":int(model.s.minute),"items":items,"info":info}

static func keys(b: Dictionary) -> Array:
	return b.items.map(func(i): return i.key)+b.info.map(func(i): return i.key)

static func needed_minutes(count: int, listen: bool) -> int:
	return count*MINUTES_PER_ITEM+(LISTEN_MINUTES if listen else 0)

static func open_action(model, kind: String, ref: String) -> Dictionary:
	for action in model.s.get("business",{}).get("daily_actions",[]):
		if action.state!="closed" and action.kind==kind and action.ref==ref: return action
	return {}

## Put one board item on the daily-action board. An open action for the same problem is updated, never repeated.
static func commit_action(model, item: Dictionary, huddle: int, owner: String) -> String:
	if not model.s.has("business"): return ""
	var existing: Dictionary=open_action(model,item.kind,item.ref)
	if not existing.is_empty():
		existing.get_or_add("huddles",[]).append(huddle)
		return str(existing.id)
	var actions: Array=model.s.business.get("daily_actions",[])
	var record: Dictionary=item.duplicate(true)
	record.erase("key")
	if owner!="":
		record.owner=owner
		record.assignee=owner
		record.delegated=owner!="GM" and bool(record.delegated)
	record.id="DA-%03d" % (actions.size()+1)
	record.shift=int(model.s.business.get("shift",1))
	record.minute=int(model.s.minute)
	record.state="open"
	record.huddles=[huddle]
	actions.append(record)
	model.s.business.daily_actions=actions
	return str(record.id)

## Run a huddle now. `shared` are board keys told to everyone; `listen` leaves time to hear their problems;
## `owners` maps a board key to a worker index. Refused with no change when anything is invalid or stale.
static func hold(model, participants: Array, shared: Array, minutes: int, listen: bool, owners: Dictionary={}) -> Dictionary:
	var fail=func(text: String): return {"ok":false,"text":text}
	if model.shift_ended(): return fail.call("Hold the huddle during an open shift.")
	var people: Array=[]
	for p in participants:
		if not p is int or p<0 or p>=model.s.workers.size() or p in people: return fail.call("Choose crew members, each once.")
		people.append(p)
	if people.is_empty(): return fail.call("A huddle needs at least one participant.")
	people.sort()
	if minutes<1 or minutes>MAX_MINUTES: return fail.call("A huddle lasts 1 to %d minutes." % MAX_MINUTES)
	var records: Array=model.s.get(KEY,{}).get("records",[])
	var minute: int=int(model.s.minute)
	var asked: Array=shared.duplicate()
	asked.sort()
	for rec in records:   # the same command twice (double click, reload) is one huddle, however many keys repeat
		if int(rec.minute)==minute and rec.participants==people and rec.shared==asked and int(rec.minutes)==minutes: return {"ok":true,"text":"This huddle is already recorded.","record":rec,"repeat":true}
	for p in people:
		if not model.within_worker_calendar(model.s.workers[p]): return fail.call("%s is not on the floor now." % model.s.workers[p].name)
	var today: Dictionary=board(model)
	var valid: Array=keys(today)
	var chosen: Array=[]
	for key in shared:
		if key not in valid: return fail.call("%s is not on today's board (the board changed, so reopen it)." % key)
		if key not in chosen: chosen.append(key)
	chosen.sort()
	var need: int=needed_minutes(chosen.size(),listen)
	if minutes<need: return fail.call("%d item(s)%s need at least %d minutes." % [chosen.size()," and listening" if listen else "",need])
	if records.size()>=MAX_RECORDS: return fail.call("The huddle record is full.")
	var id: int=int(section(model).next)
	section(model).next=id+1
	records=section(model).records
	var counted: int=mini(chosen.size(),CLARITY_ITEMS)
	var clarity: int=counted*CLARITY_PER_ITEM
	var voice: int=VOICE_LISTENED if listen else (VOICE_TALKED_AT if not chosen.is_empty() else 0)
	var actions: Array=[]
	for item in today.items:
		if item.key not in chosen: continue
		var owner: String=model.s.workers[int(owners[item.key])].name if owners.has(item.key) and int(owners[item.key])>=0 and int(owners[item.key])<model.s.workers.size() else ""
		var action: String=commit_action(model,item,id,owner)
		if action!="": actions.append(action)
	for p in people:
		var worker: Dictionary=model.s.workers[p]
		var windows: Array=worker.get("incident_absences",[])
		windows.append([minute,minute+minutes])
		worker.incident_absences=windows
		var rec: Dictionary=Talk.state_for(model,p)
		rec.clarity=clampi(int(rec.clarity)+clarity,0,100)
		rec.voice=clampi(int(rec.voice)+voice,0,100)
		if chosen.size()>=2:
			rec.effect=EFFECT_PERCENT
			rec.batches=EFFECT_BATCHES
		Talk.trust_map(model)[str(p)]=rec
		if listen: Talk.Chances.mark(model,worker,"hearing")
	var record: Dictionary={"id":id,"minute":minute,"minutes":minutes,"participants":people,"shared":chosen,"listened":listen,"actions":actions,
		"person_minutes":minutes*people.size(),"needed":need}
	records.append(record)
	var text: String="Huddle %d at minute %d: %d item(s) shared with %d people%s, %d min = %d person-minutes off the floor (%d minutes would have covered it)." % [
		id,minute,chosen.size(),people.size()," and time to listen" if listen else "",minutes,record.person_minutes,need]
	model.log_event(text)
	return {"ok":true,"text":text,"record":record}

## #543: a briefing for a team whose first languages differ. Supports are chosen by the
## participants, never inferred from names. The exercise supplies teach-back responses;
## matching the board action is evidence of this exercise only, not safety qualification.
const ACCESS_METHODS=["interpreter","demonstration","translated_materials"]

static func accessible_hold(model, participants: Array, shared: Array, minutes: int, responses: Array) -> Dictionary:
	var fail=func(reason: String): return {"ok":false,"reason":reason}
	if participants.is_empty() or shared.is_empty() or responses.size()!=participants.size(): return fail.call("all_participants_need_responses")
	var current: Dictionary={}
	for item in board(model).items: current[item.key]=item.action
	var distinct: Array=[]
	for key in shared:
		if key not in current or key in distinct: return fail.call("choose_current_action_items")
		distinct.append(key)
	var seen: Array=[]
	var evidence: Array=[]
	for response in responses:
		if not response is Dictionary or not Units.whole(response.get("worker"),0,model.s.workers.size()-1): return fail.call("invalid_response")
		var worker: int=int(response.worker)
		if worker not in participants or worker in seen or response.get("method") not in ACCESS_METHODS: return fail.call("individual_support_required")
		if not response.get("answers") is Dictionary or response.answers.size()!=distinct.size(): return fail.call("teach_back_incomplete")
		for key in distinct:
			if response.answers.get(key)!=current[key]: return fail.call("clarify_before_proceeding")
		seen.append(worker)
		evidence.append({"worker":worker,"method":response.method,"checked":distinct.duplicate()})
	var required: int=needed_minutes(distinct.size(),true)+participants.size()*distinct.size()
	if minutes<required: return fail.call("allow_time_for_teach_back")
	var result: Dictionary=hold(model,participants,distinct,minutes,true)
	if not result.ok: return result
	if result.get("repeat",false): return fail.call("briefing_already_recorded")
	result.record["access"]=evidence
	for p in participants: Talk.trust_map(model)[str(p)].merge({"effect":EFFECT_PERCENT,"batches":SAID_BACK_BATCHES},true)
	result.record.needed=required
	return result

## Visible opportunity cost: the person-minutes spent beyond what the agenda needed.
static func wasted_person_minutes(record: Dictionary) -> int:
	return (int(record.minutes)-int(record.needed))*record.participants.size()

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var data=state[KEY]
	if not data is Dictionary or data.size()!=2 or not data.get("records") is Array or data.records.size()>MAX_RECORDS or not Units.whole(data.get("next"),1,1000000): return false
	var workers: int=state.get("workers",[]).size()
	for rec in data.records:
		if not rec is Dictionary or not Units.whole(rec.get("id"),1,int(data.next)-1) or not Units.whole(rec.get("minute"),0,int(state.minute)): return false
		if not Units.whole(rec.get("minutes"),1,MAX_MINUTES) or not rec.get("participants") is Array or rec.participants.is_empty() or not rec.get("shared") is Array or not rec.get("actions") is Array: return false
		if not rec.participants.all(func(p): return Units.whole(p,0,workers-1)) or not rec.shared.all(func(k): return k is String and k.length()<80): return false
		if not rec.get("listened") is bool or int(rec.get("person_minutes",-1))!=int(rec.minutes)*rec.participants.size() or not Units.whole(rec.get("needed"),0,MAX_MINUTES+LISTEN_MINUTES): return false
		if int(rec.needed)>int(rec.minutes) or not rec.actions.all(func(a): return a is String and a.length()<20): return false
		if rec.has("access"):
			if not rec.access is Array or rec.access.size()!=rec.participants.size() or not rec.listened or rec.shared.is_empty(): return false
			var seen: Array=[]
			for response in rec.access:
				if not response is Dictionary or not Units.whole(response.get("worker"),0,workers-1): return false
				if int(response.worker) not in rec.participants or int(response.worker) in seen or response.get("method") not in ACCESS_METHODS: return false
				if not response.get("checked") is Array or response.checked.size()!=rec.shared.size() or not rec.shared.all(func(key): return key in response.checked): return false
				seen.append(int(response.worker))
			if int(rec.needed)!=needed_minutes(rec.shared.size(),true)+rec.participants.size()*rec.shared.size(): return false
	return true

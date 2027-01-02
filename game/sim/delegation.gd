extends RefCounted
## Delegated site roles (PX-043), an audit trail for every delegated action (PX-044) and
## scripted site interruptions with ownership, timed response, resume conditions and verification
## (HF-29). ACC-250 (PX-043, PX-044), ACC-251 (HF-29). Kept in the optional state.delegation section.
##
## A role has a holder, a named backup and a spending limit per shift. When the holder is absent the
## backup acts with exactly the same scope, limit and running spend. Every attempt, done or refused,
## is audited with who acted, when, the authority used and what order, budget or decision changed.
##
## A scripted case (absence, injury, breakdown, supplier delay, quality hold) fires at its minute and
## is owned by a role. The acting person for that role responds in the tick if the role has recovery
## authority for the case; a role without that authority, or no response inside respond_within
## minutes, escalates the case to the general manager. A responded case resumes when its condition
## holds and is closed only when someone with recovery authority records the verification.

const Receipt=preload("res://game/sim/receiving.gd")
const ShiftEvents=preload("res://game/sim/shift_events.gd")
const People=preload("res://game/sim/people.gd")
const Units=preload("res://game/sim/units.gd")
const Organisation=preload("res://game/sim/organisation.gd")
const Practice=preload("res://game/sim/supervised_practice.gd")
const KEY="delegation"
const MAX_AUDIT=200
const MAX_CASES=32
const MAX_LIMIT=100000
const MAX_TEXT=160
const ROLES={
	"dock":{"title":"Dock lead","scope":["purchase"],"recovery":["supplier_delay"]},
	"floor":{"title":"Floor lead","scope":["stop_work","service","spare_part","overtime"],"recovery":["absence","injury","breakdown"]},
	"quality":{"title":"Quality lead","scope":["quality_hold"],"recovery":["quality_hold"]},
	"gm":{"title":"General manager","scope":["purchase","stop_work","service","spare_part","overtime","quality_hold"],
		"recovery":["absence","injury","breakdown","supplier_delay","quality_hold"]},
}
const ROLE_ORDER=["dock","floor","quality","gm"]
const ACTIONS=["purchase","stop_work","service","overtime","quality_hold"]
const CASE_KINDS=["absence","injury","breakdown","supplier_delay","quality_hold"]
const CASE_STATES=["scheduled","active","responded","resumed","verified"]
const STEPS=["fired","escalated","responded","resumed","verified"]
const RESPONSE_MINUTES=10
const SAFE_MINUTES=5
const OVERTIME_PERCENT=150
## Assumption: handing a duty over takes this many working minutes of both people.
const HANDOVER_MINUTES=20
const HANDOVER_STATES={"due":"needs handover","running":"in handover","done":"ready"}
const PREVENTION={
	"absence":"Cross-train a second person for each process the absent person covers.",
	"injury":"Review the handling method and guarding at the station before the next shift.",
	"breakdown":"Keep a spare part and service the machine before its wear limit.",
	"supplier_delay":"Hold safety stock or a second supplier for the delayed material.",
	"quality_hold":"Confirm the setup standard at the first-off check.",
}

## #1299: a responsibility is a way of looking at the desk, kept in state.responsibility. It reorders what the desk shows and names a
## horizon; `act`, `qualified` and every role limit never read it, so switching grants nothing and refuses nothing.
## desk: the order of the desk's three exception groups; role: the delegation role whose authority the view is measured against.
const RESPONSIBILITIES={
	"supervisor":{"title":"Supervisor","role":"floor","desk":["safety","maintenance","quality"],"horizon":"This shift"},
	"maintenance":{"title":"Maintenance","role":"floor","desk":["maintenance","safety","quality"],"horizon":"The next three shifts"},
	"gm":{"title":"General manager","role":"gm","desk":["quality","safety","maintenance"],"horizon":"This month"},
}

static func responsibility(model) -> String:
	return str(model.s.get("responsibility",""))

static func choose_responsibility(model, id: String) -> String:
	if not RESPONSIBILITIES.has(id): return "Choose supervisor, maintenance or general manager."
	model.s.responsibility=id
	return "Viewing as %s. This changes what the desk shows, not what anyone may do." % RESPONSIBILITIES[id].title

## Who to escalate an action to when the viewed responsibility may not take it: the lowest role whose scope has it, and who is acting there.
## "" when the viewed responsibility may take it or nobody in the company's roles can.
static func escalation(model, action: String) -> String:
	var id: String=responsibility(model)
	if id=="" or action in ROLES[RESPONSIBILITIES[id].role].scope: return ""
	for role in ROLE_ORDER:
		if action not in ROLES[role].scope: continue
		var cover: Dictionary=acting(model,role)
		return "%s %s" % [ROLES[role].title,worker_name(model,int(cover.index))] if not cover.is_empty() else "%s (nobody acting)" % ROLES[role].title
	return ""

static func empty() -> Dictionary:
	return {"roles":{},"audit":[],"cases":[],"next_audit":1,"next_case":1}

static func ensure(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]=empty()
	return model.s[KEY]

static func shift(model) -> int:
	return int(model.s.get("business",{}).get("shift",1))

static func worker_name(model, index: int) -> String:
	return str(model.s.workers[index].name) if index>=0 and index<model.s.workers.size() else "nobody"

## Who may hold a role: quality needs Inspection or the quality role; the floor needs two processes
## or the maintenance role; dock and general manager can be anyone still with the company.
static func qualified(model, role: String, index: int) -> bool:
	if not ROLES.has(role) or index<0 or index>=model.s.workers.size(): return false
	var worker: Dictionary=model.s.workers[index]
	if worker.has("departed"): return false
	match role:
		"quality": return 2 in worker.skills or worker.get("role","")=="quality"
		"floor": return worker.skills.size()>=2 or worker.get("role","")=="maintenance"
	return true

static func present(model, index: int) -> bool:
	return index>=0 and index<model.s.workers.size() and not model.s.workers[index].has("departed") and model.delegation_available(model.s.workers[index])

static func appoint(model, role: String, holder: int, backup: int, limit: int) -> String:
	if not ROLES.has(role): return "Choose a dock, floor, quality or general manager role."
	var title: String=ROLES[role].title
	if not qualified(model,role,holder): return "Choose a qualified holder for %s." % title
	if backup==holder or not qualified(model,role,backup): return "Name a different qualified backup for %s." % title
	if limit<0 or limit>MAX_LIMIT: return "Spending limits run from $0 to $100,000 per shift."
	var state: Dictionary=ensure(model)
	var before: Dictionary=state.roles.get(role,{})
	var spent: int=int(before.get("spent",0)) if int(before.get("spent_shift",0))==shift(model) else 0
	state.roles[role]={"holder":holder,"backup":backup,"limit":limit,"spent":spent,"spent_shift":shift(model)}
	var successor: Dictionary=before.get("successor",{})
	if not successor.is_empty() and int(successor.worker)!=holder: # A new holder has handed nothing over yet.
		state.roles[role].successor={"worker":int(successor.worker),"handover":successor.handover if int(before.holder)==holder else "due"}
	var text: String="%s: %s, backup %s, limit %s per shift." % [title,worker_name(model,holder),worker_name(model,backup),model.dollars(limit)]
	audit(model,{"role":role,"actor":"Owner","actor_index":-1,"authority":"owner","action":"appoint","target":title,
		"before":role_text(model,before),"after":role_text(model,state.roles[role]),"amount":0,"result":"done","reason":""})
	model.log_event(text)
	return text

static func role_text(model, entry: Dictionary) -> String:
	if entry.is_empty(): return "unassigned"
	return "%s / backup %s / %s" % [worker_name(model,int(entry.holder)),worker_name(model,int(entry.backup)),model.dollars(int(entry.limit))]

## The person acting for a role now: the holder, else the backup, each only while present.
static func acting(model, role: String) -> Dictionary:
	var entry: Dictionary=model.s.get(KEY,{}).get("roles",{}).get(role,{})
	if entry.is_empty(): return {}
	if present(model,int(entry.holder)) and qualified(model,role,int(entry.holder)): return {"index":int(entry.holder),"authority":"holder"}
	if present(model,int(entry.backup)) and qualified(model,role,int(entry.backup)):
		return {"index":int(entry.backup),"authority":"backup for %s" % worker_name(model,int(entry.holder))}
	if successor_state(model,role)=="ready" and present(model,int(entry.successor.worker)):
		return {"index":int(entry.successor.worker),"authority":"successor to %s" % worker_name(model,int(entry.holder))}
	return {}

# ---------------------------------------------------------------- succession (#1288)

## How ready a role's named successor is: "" when none is named. The skill comes only from recorded practice and
## sign-off, and "ready" also needs the holder's handover.
static func successor_state(model, role: String) -> String:
	var entry: Dictionary=model.s.get(KEY,{}).get("roles",{}).get(role,{})
	if not entry.has("successor"): return ""
	var worker: Dictionary=model.s.workers[int(entry.successor.worker)]
	if worker.has("departed"): return "left the company"
	if qualified(model,role,int(entry.successor.worker)): return HANDOVER_STATES[entry.successor.handover]
	if worker.has("practice") and (role!="quality" or int(worker.practice.kind)==2):
		return "awaiting sign-off" if Practice.ready(worker) else "in practice"
	return "untrained"

static func name_successor(model, role: String, index: int) -> String:
	var entry: Dictionary=model.s.get(KEY,{}).get("roles",{}).get(role,{})
	if entry.is_empty(): return "Appoint someone to this role first."
	if index<0 or index>=model.s.workers.size() or index==int(entry.holder) or model.s.workers[index].has("departed"): return "Choose someone else who still works here."
	if successor_state(model,role)=="in handover": return "Let the handover finish first."
	entry.successor={"worker":index,"handover":"due"}
	var text: String="%s is named successor to %s." % [worker_name(model,index),worker_name(model,int(entry.holder))]
	model.log_event(text)
	return text

## Takes both people off production for HANDOVER_MINUTES, on the clock training already uses.
static func start_handover(model, role: String) -> String:
	if successor_state(model,role)!="needs handover": return "Name a successor who has the skill first."
	if model.shift_ended(): return "Start an active shift first."
	var entry: Dictionary=model.s[KEY].roles[role]
	var pair: Array=[int(entry.holder),int(entry.successor.worker)]
	if not pair.all(func(index): return present(model,index) and Practice.available(model,model.s.workers[index]) and not Practice.is_active(model.s.workers[index])):
		return "Both people must be here and free to start the handover."
	for index in pair:
		model.s.workers[index].training=HANDOVER_MINUTES
		model.s.workers[index].train_kind=-2
		model.s.workers[index].task="Mentoring"
	entry.successor.handover="running"
	var text: String="%s is handing over to %s for %d minutes." % [worker_name(model,pair[0]),worker_name(model,pair[1]),HANDOVER_MINUTES]
	model.log_event(text)
	return text

static func advance_handovers(model) -> void:
	for entry in model.s[KEY].roles.values():
		if entry.get("successor",{}).get("handover","")!="running": continue
		var pair: Array=[model.s.workers[int(entry.holder)],model.s.workers[int(entry.successor.worker)]]
		if pair.any(func(worker): return worker.has("departed")): entry.successor.handover="due"
		elif pair.all(func(worker): return int(worker.training)==0):
			entry.successor.handover="done"
			model.log_event("%s can now stand in for %s." % [pair[1].name,pair[0].name])

## Minute by minute through the next shift: how long each held duty is covered if the people in `absent` are away.
## Holders cover their own duties. Anyone else stands in for one duty at a time, so one backup named for two
## duties at once counts for one of them.
static func duty_cover(model, absent: Array=[]) -> Array:
	var roles: Dictionary=model.s.get(KEY,{}).get("roles",{})
	var rows: Dictionary={}
	var stand_ins: Dictionary={}
	for role in ROLE_ORDER:
		if not roles.has(role): continue
		rows[role]={"role":role,"covered":0,"uncovered":0,"by":{}}
		stand_ins[role]=[int(roles[role].backup)] if qualified(model,role,int(roles[role].backup)) else []
		if successor_state(model,role)=="ready" and int(roles[role].successor.worker) not in stand_ins[role]: stand_ins[role].append(int(roles[role].successor.worker))
	var window: Array=People.next_shift_window(model)
	for minute in range(int(window[0]),int(window[1])):
		var here: Array=range(model.s.workers.size()).filter(func(index): return index not in absent and People.absence_reason(model,model.s.workers[index],minute).is_empty())
		var cover: Dictionary={}
		var waiting: Array=[]
		for role in rows:
			var holder: int=int(roles[role].holder)
			if holder in here and qualified(model,role,holder): cover[role]=holder
			else: waiting.append({"role":role,"people":stand_ins[role].filter(func(index): return index in here)})
		cover.merge(assign_stand_ins(waiting))
		for role in rows:
			if not cover.has(role):
				rows[role].uncovered+=1
				continue
			rows[role].covered+=1
			rows[role].by[cover[role]]=int(rows[role].by.get(cover[role],0))+1
	return rows.values()

## The most waiting duties that can be covered at once with each person used once: {role: worker index}.
static func assign_stand_ins(waiting: Array, taken: Array=[]) -> Dictionary:
	if waiting.is_empty(): return {}
	var best: Dictionary={}
	for index in waiting[0].people:
		if index in taken: continue
		var found: Dictionary=assign_stand_ins(waiting.slice(1),taken+[index])
		found[waiting[0].role]=index
		if found.size()>best.size(): best=found
	var skipped: Dictionary=assign_stand_ins(waiting.slice(1),taken)
	return skipped if skipped.size()>best.size() else best

static func reset_spend(model, entry: Dictionary) -> void:
	if int(entry.get("spent_shift",0))!=shift(model):
		entry.spent=0
		entry.spent_shift=shift(model)

static func remaining(model, role: String) -> int:
	var entry: Dictionary=model.s.get(KEY,{}).get("roles",{}).get(role,{})
	if entry.is_empty(): return 0
	reset_spend(model,entry)
	return maxi(0,int(entry.limit)-int(entry.spent))

## What an action commits from the role's budget, or -1 for an invalid target.
static func action_cost(model, action: String, target: int, minutes: int) -> int:
	match action:
		"purchase":
			return model.material_quote(target,model.supplier_for(target)) if model.s.has("supply") and target>=0 and target<model.MATERIALS.size() else -1
		"service":
			if target<0 or target>=model.s.stations.size(): return -1
			return 0 if model.s.stations[target].get("broken",false) else model.SERVICE_COST
		"spare_part":
			return model.SPARE_COST
		"stop_work":
			return 0 if target>=0 and target<model.s.stations.size() else -1
		"overtime":
			if target<0 or target>=model.s.workers.size() or minutes<1 or minutes>model.SHIFT_LENGTH: return -1
			var wage: float=float(model.s.workers[target].get("wage",0.5))
			return ceili(wage*minutes*OVERTIME_PERCENT/100.0)
		"quality_hold":
			return 0
	return -1

## #1301: who owns the next step at a stopped machine and the one delegated action they may take. Read-only; {} when the stop is not a floor matter.
## {role, title, who, authority, action, allowed, cost, left}. `who` is "" when nobody holds the role now; then the stop goes to the owner.
static func next_step(model, index: int, issue: String) -> Dictionary:
	var actions: Dictionary={"Repair needed":"service","Stopped by lead":"stop_work","Output blocked":"","Assignment interrupted":""}
	if not actions.has(issue) or index<0 or index>=model.s.stations.size(): return {}
	var action: String=actions[issue]
	var cover: Dictionary=acting(model,"floor")
	var result: Dictionary={"role":"floor","title":ROLES.floor.title,"who":worker_name(model,int(cover.index)) if not cover.is_empty() else "","authority":str(cover.get("authority","")),"action":action,"allowed":false,"cost":0,"left":0}
	if cover.is_empty() or action.is_empty() or action not in ROLES.floor.scope: return result
	result.cost=action_cost(model,action,index,0)
	result.left=remaining(model,"floor")
	result.allowed=int(result.cost)>=0 and int(result.cost)<=int(result.left)
	return result

## One delegated action. Returns {ok, text, record}; the record is in the audit trail either way.
## `beyond` (#1591) is the reason for going past the spending limit when waiting would do harm. The act is done, and its record keeps the
## amount over the limit and the reason until `tell` adds who heard of it and when. Without a reason the limit holds.
static func act(model, role: String, action: String, target: int=-1, minutes: int=0, beyond: String="") -> Dictionary:
	var entry: Dictionary=model.s.get(KEY,{}).get("roles",{}).get(role,{})
	var record: Dictionary={"role":role,"actor":"nobody","actor_index":-1,"authority":"none","action":action,"target":target_text(model,action,target),
		"before":"","after":"","amount":0,"result":"refused","reason":""}
	if entry.is_empty() or not ROLES.has(role):
		record.reason="No one holds this role."
		return finish(model,record)
	reset_spend(model,entry)
	var who: Dictionary=acting(model,role)
	if who.is_empty():
		record.reason="Neither %s nor the backup %s is available." % [worker_name(model,int(entry.holder)),worker_name(model,int(entry.backup))]
		return finish(model,record)
	record.actor=worker_name(model,int(who.index))
	record.actor_index=int(who.index)
	record.authority=who.authority
	if action not in ROLES[role].scope:
		record.reason="%s is outside the %s's authority." % [action.replace("_"," ").capitalize(),ROLES[role].title.to_lower()]
		return finish(model,record)
	var cost: int=action_cost(model,action,target,minutes)
	if cost<0:
		record.reason="Choose a valid target."
		return finish(model,record)
	var over: int=int(entry.spent)+cost-int(entry.limit)
	if over>0 and beyond.strip_edges().is_empty():
		record.reason="%s would exceed the %s limit: %s spent of %s." % [model.dollars(cost),ROLES[role].title.to_lower(),model.dollars(int(entry.spent)),model.dollars(int(entry.limit))]
		return finish(model,record)
	var outcome: Dictionary=perform(model,action,target,minutes,record.actor)
	record.before=outcome.before
	record.after=outcome.after
	if not outcome.ok:
		record.reason=outcome.text
		return finish(model,record)
	record.amount=cost
	record.result="done"
	if over>0: record.merge({"beyond":over,"why":beyond.left(MAX_TEXT)})
	entry.spent=int(entry.spent)+cost
	record.before+=" · budget %s left" % model.dollars(maxi(0,int(entry.limit)-int(entry.spent)+cost))
	record.after+=" · budget %s left" % model.dollars(maxi(0,int(entry.limit)-int(entry.spent)))
	return finish(model,record,outcome.text)

## Everything done past a limit that nobody above has heard of yet (#1591).
static func untold(model) -> Array:
	return model.s.get(KEY,{}).get("audit",[]).filter(func(entry): return entry.has("beyond") and not entry.has("told"))

## Puts on the record who was told of it, and when. False when there was nothing left to tell.
static func tell(model, who: String) -> bool:
	var open: Array=untold(model)
	for entry in open: entry.told={"who":who.left(MAX_TEXT),"minute":int(model.s.minute)}
	return not open.is_empty()

static func finish(model, record: Dictionary, text: String="") -> Dictionary:
	audit(model,record)
	var message: String=text if record.result=="done" else "%s refused: %s" % [record.actor if record.actor!="nobody" else ROLES.get(record.role,{"title":"Role"}).title,record.reason]
	model.log_event(message)
	return {"ok":record.result=="done","text":message,"record":model.s[KEY].audit.back()}

static func target_text(model, action: String, target: int) -> String:
	match action:
		"purchase": return model.MATERIALS[target] if target>=0 and target<model.MATERIALS.size() else "no material"
		"service","stop_work": return model.station_name(model.s.stations[target]) if target>=0 and target<model.s.stations.size() else "no station"
		"overtime": return worker_name(model,target)
		"quality_hold": return "Assembly release"
		"spare_part": return "Spare part"
	return ""

static func perform(model, action: String, target: int, minutes: int, actor: String) -> Dictionary:
	match action:
		"purchase":
			var before: String="%s cash, %d %s incoming" % [model.dollars(int(model.s.cash)),incoming(model,target),model.MATERIALS[target]]
			var text: String=model.buy_material(target)
			var ok: bool=text.contains("Arrival")
			return {"ok":ok,"text":"%s ordered for the dock: %s" % [actor,text] if ok else text,"before":before,
				"after":"%s cash, %d %s incoming" % [model.dollars(int(model.s.cash)),incoming(model,target),model.MATERIALS[target]]}
		"service":
			var station: Dictionary=model.s.stations[target]
			var before: String="%s %s" % [model.station_name(station),"broken" if station.get("broken",false) else "wear %d" % int(station.get("wear",0))]
			var text: String=model.service_station(target)
			var ok: bool=int(station.get("service_left",0))>0
			return {"ok":ok,"text":"%s: %s" % [actor,text] if ok else text,"before":before,"after":"%s offline %dm" % [model.station_name(station),int(station.get("service_left",0))]}
		"spare_part":
			var before: String="Cash: %s" % model.dollars(int(model.s.cash))
			var text: String=model.buy_spare()
			var ok: bool=text.begins_with("Spare part ordered.")
			return {"ok":ok,"text":"%s: %s" % [actor,text] if ok else text,"before":before,"after":"Cash: %s" % model.dollars(int(model.s.cash))}
		"stop_work":
			var station: Dictionary=model.s.stations[target]
			if model.shift_ended(): return {"ok":false,"text":"Start an active shift first.","before":"","after":""}
			var held: bool=not station.get("stop_work",false)
			var before: String="stop-work %s" % ("on" if not held else "off")
			station.stop_work=held
			var text: String="%s %s %s." % [actor,"stopped work at" if held else "cleared stop-work at",model.station_name(station)]
			if station.busy>=0 and model.s.workers[station.busy].job>=0: model.trace_order(model.s.jobs[model.s.workers[station.busy].job],text)
			return {"ok":true,"text":text,"before":before,"after":"stop-work %s" % ("on" if held else "off")}
		"overtime":
			var worker: Dictionary=model.s.workers[target]
			var before: int=int(People.overtime_minutes(worker,shift(model)))
			var text: String=People.approve_overtime(model,target,minutes)
			var after: int=int(People.overtime_minutes(worker,shift(model)))
			return {"ok":after>before,"text":"%s approved: %s" % [actor,text] if after>before else text,"before":"%s overtime %dm" % [worker.name,before],"after":"%s overtime %dm" % [worker.name,after]}
		"quality_hold":
			var before: String="Assembly hold %s" % ("on" if model.s.get("quality_hold",false) else "off")
			var text: String=model.toggle_quality_hold()
			var after: String="Assembly hold %s" % ("on" if model.s.get("quality_hold",false) else "off")
			return {"ok":before!=after,"text":"%s: %s" % [actor,text] if before!=after else text,"before":before,"after":after}
	return {"ok":false,"text":"Unknown action.","before":"","after":""}

static func incoming(model, kind: int) -> int:
	var units: int=0
	for delivery in model.s.supply.incoming:
		if int(delivery.kind)==kind: units+=int(delivery.units)
	return units

static func audit(model, record: Dictionary) -> void:
	var state: Dictionary=ensure(model)
	var entry: Dictionary=record.duplicate()
	entry.id=int(state.next_audit)
	entry.minute=int(model.s.minute)
	entry.shift=shift(model)
	state.next_audit=int(state.next_audit)+1
	state.audit.append(entry)
	if state.audit.size()>MAX_AUDIT: state.audit.pop_front()

static func audit_lines(model, filter_role: String="") -> Array:
	var lines: Array=[]
	for entry in model.s.get(KEY,{}).get("audit",[]):
		if not filter_role.is_empty() and entry.role!=filter_role: continue
		lines.append("#%d · minute %d · %s (%s) · %s: %s%s%s" % [int(entry.id),int(entry.minute),entry.actor,entry.authority,str(entry.action).replace("_"," "),entry.target,
			"" if str(entry.before+entry.after).is_empty() else " · %s → %s" % [entry.before,entry.after]," · refused: "+entry.reason if entry.result=="refused" else ""])
	return lines

# ---------------------------------------------------------------- scripted cases (HF-29)

## spec: {kind, minute, owner, worker?, station?, duration?, respond_within?}
static func script_case(model, spec) -> String:
	if not spec is Dictionary or spec.get("kind") not in CASE_KINDS: return "Cases are absence, injury, breakdown, supplier delay or quality hold."
	if not ROLES.has(spec.get("owner")): return "A case needs an owning role: dock, floor, quality or general manager."
	if not Units.whole(spec.get("minute"),int(model.s.minute)+1,2147483647): return "Cases start after minute %d." % int(model.s.minute)
	if not Units.whole(spec.get("duration",30),1,model.MINUTES_PER_DAY) or not Units.whole(spec.get("respond_within",RESPONSE_MINUTES),1,model.SHIFT_LENGTH):
		return "Case durations run from 1 to 1,440 minutes and responses from 1 to 220."
	var kind: String=spec.kind
	var worker: int=int(spec.get("worker",-1)) if Units.whole(spec.get("worker",-1),-1,model.s.workers.size()-1) else -2
	var station: int=int(spec.get("station",-1)) if Units.whole(spec.get("station",-1),-1,model.s.stations.size()-1) else -2
	if kind in ["absence","injury"] and worker<0: return "Choose the person affected."
	if kind in ["injury","breakdown"] and station<0: return "Choose the machine affected."
	if worker==-2 or station==-2: return "Choose a person and machine on this site."
	var state: Dictionary=ensure(model)
	if state.cases.size()>=MAX_CASES: return "This site already has %d scripted cases." % MAX_CASES
	var record: Dictionary={"id":"SC-%03d" % int(state.next_case),"kind":kind,"owner":spec.owner,"original_owner":spec.owner,
		"minute":int(spec.minute),"duration":int(spec.get("duration",30)),"respond_within":int(spec.get("respond_within",RESPONSE_MINUTES)),
		"worker":worker,"station":station,"state":"scheduled","sequence":[]}
	state.next_case=int(state.next_case)+1
	state.cases.append(record)
	return "%s scheduled: %s at minute %d, owned by the %s." % [record.id,kind.replace("_"," "),record.minute,ROLES[spec.owner].title.to_lower()]

static func find_case(model, id: String) -> Dictionary:
	for record in model.s.get(KEY,{}).get("cases",[]):
		if record.id==id: return record
	return {}

static func step(model, record: Dictionary, name: String, by: String) -> void:
	record.sequence.append({"minute":int(model.s.minute),"step":name,"by":by})

## Live tick: fire due cases, respond or escalate, and resume when the condition holds.
static func advance(model) -> void:
	if not model.s.has(KEY): return
	advance_handovers(model)
	for record in model.s[KEY].cases:
		if record.state=="scheduled" and int(model.s.minute)>=int(record.minute): fire(model,record)
		if record.state=="active": respond_or_escalate(model,record)
		if record.state=="responded" and resume_ready(model,record): resume(model,record)

static func fire(model, record: Dictionary):
	var minute: int=int(model.s.minute)
	match record.kind:
		"absence","injury":
			var worker: Dictionary=model.s.workers[int(record.worker)]
			var windows: Array=worker.get("incident_absences",[])
			windows.append([minute,minute+int(record.duration)])
			worker.incident_absences=windows
			if record.kind=="injury": model.s.stations[int(record.station)].stop_work=true
		"breakdown":
			var station: Dictionary=model.s.stations[int(record.station)]
			if station.busy>=0: return   # the breakdown shows when the running batch ends
			station.broken=true
		"supplier_delay":
			var latest: int=minute
			for delivery in model.s.get("supply",{}).get("incoming",[]):
				delivery.arrival=int(delivery.arrival)+int(record.duration)
				latest=maxi(latest,int(delivery.arrival))
			record.delayed_until=latest
		"quality_hold":
			model.s.quality_hold=true
	record.state="active"
	record.fired_at=minute
	step(model,record,"fired","site")
	var text: String="%s: %s%s. Owner: %s." % [record.id,record.kind.replace("_"," ").capitalize(),case_subject(model,record),ROLES[record.owner].title.to_lower()]
	model.log_event(text)
	ShiftEvents.append(model.s,text)

static func case_subject(model, record: Dictionary) -> String:
	var parts: Array=[]
	if int(record.worker)>=0: parts.append(worker_name(model,int(record.worker)))
	if int(record.station)>=0: parts.append(model.station_name(model.s.stations[int(record.station)]))
	return " · "+", ".join(parts) if not parts.is_empty() else ""

static func respond_or_escalate(model, record: Dictionary) -> void:
	var authorised: bool=record.kind in ROLES[record.owner].recovery
	var who: Dictionary=acting(model,record.owner) if authorised else {}
	if not who.is_empty() and not Organisation.blocked(model,record.owner):
		if Organisation.ready(model,record): respond(model,record,who) # the reporting line takes time (#124)
		return
	if record.owner=="gm": return
	if not authorised or int(model.s.minute)>=int(record.fired_at)+int(record.respond_within):
		var from: String=record.owner
		record.owner="gm"
		record.escalated_at=int(model.s.minute)
		step(model,record,"escalated",ROLES[from].title)
		var text: String="%s escalated to the general manager: %s." % [record.id,"outside the %s's recovery authority" % ROLES[from].title.to_lower() if not authorised else "no response in %dm" % int(record.respond_within)]
		audit(model,{"role":from,"actor":ROLES[from].title,"actor_index":-1,"authority":"escalation","action":"escalate","target":record.id,
			"before":"owner %s" % from,"after":"owner gm","amount":0,"result":"done","reason":""})
		model.log_event(text)
		ShiftEvents.append(model.s,text)
		var gm: Dictionary=acting(model,"gm")
		if not gm.is_empty() and Organisation.ready(model,record): respond(model,record,gm)

static func respond(model, record: Dictionary, who: Dictionary) -> void:
	var actor: String=worker_name(model,int(who.index))
	var detail: String=""
	match record.kind:
		"absence": detail="asked for qualified cover for %s's work" % worker_name(model,int(record.worker))
		"injury": detail="gave first aid and made %s safe" % model.station_name(model.s.stations[int(record.station)])
		"breakdown":
			var text: String=model.service_station(int(record.station))
			detail="started the repair" if text.begins_with("Repair started") else "called for repair: "+text.trim_suffix(".")
		"supplier_delay": detail="re-sequenced work around the delayed delivery"
		"quality_hold":
			var text: String=model.review_quality_hold()
			detail="started the setup review" if text.begins_with("Review started") else "contained Assembly: "+text.trim_suffix(".")
	record.state="responded"
	record.responded_at=int(model.s.minute)
	record.responder=actor
	record.authority=who.authority
	step(model,record,"responded",actor)
	audit(model,{"role":record.owner,"actor":actor,"actor_index":int(who.index),"authority":who.authority,"action":"respond","target":record.id,
		"before":"active","after":detail,"amount":0,"result":"done","reason":""})
	var message: String="%s: %s %s at minute %d." % [record.id,actor,detail,int(model.s.minute)]
	model.log_event(message)
	ShiftEvents.append(model.s,message)

static func resume_ready(model, record: Dictionary) -> bool:
	var minute: int=int(model.s.minute)
	match record.kind:
		"absence":
			var absent: Dictionary=model.s.workers[int(record.worker)]
			if model.within_worker_calendar(absent): return true
			# Cover means someone free to take the work now, not merely qualified and on the premises.
			return absent.skills.all(func(kind): return model.s.workers.any(func(other):
				return not is_same(other,absent) and kind in other.skills and int(other.job)<0 and other.task!="Vehicle duty" and model.delegation_available(other)))
		"injury": return minute>=int(record.responded_at)+SAFE_MINUTES
		"breakdown": return not model.s.stations[int(record.station)].get("broken",false)
		"supplier_delay": return minute>=int(record.get("delayed_until",minute))
		"quality_hold":
			return not model.s.get("quality_hold",false) or (int(model.s.get("quality_review_due",0))>0 and int(model.s.quality_review_due)<=minute)
	return false

static func resume(model, record: Dictionary) -> void:
	var condition: String=""
	match record.kind:
		"absence": condition="their processes are covered" if not model.within_worker_calendar(model.s.workers[int(record.worker)]) else "%s is back" % worker_name(model,int(record.worker))
		"injury":
			model.s.stations[int(record.station)].stop_work=false
			condition="the area is safe after %dm" % SAFE_MINUTES
		"breakdown": condition="the machine is repaired"
		"supplier_delay": condition="the delayed delivery is due"
		"quality_hold":
			model.s.quality_hold=false
			condition="the setup review is complete"
	record.state="resumed"
	record.resumed_at=int(model.s.minute)
	record.resume_condition=condition
	step(model,record,"resumed",str(record.responder))
	var text: String="%s resumed at minute %d: %s. Verification needed." % [record.id,int(model.s.minute),condition]
	model.log_event(text)
	ShiftEvents.append(model.s,text)

static func verify(model, id: String, role: String, note: String) -> String:
	var record: Dictionary=find_case(model,id)
	if record.is_empty() or record.state!="resumed": return "Verify a case after work has resumed."
	if not ROLES.has(role) or record.kind not in ROLES[role].recovery: return "Only a role with recovery authority for this case can verify it."
	var who: Dictionary=acting(model,role)
	if who.is_empty(): return "No one is available to verify for this role."
	var text: String=note.strip_edges()
	if text.is_empty() or text.length()>MAX_TEXT: return "Record a verification from 1 to 160 characters."
	record.state="verified"
	record.verified_at=int(model.s.minute)
	record.verified_by=worker_name(model,int(who.index))
	record.note=text
	step(model,record,"verified",record.verified_by)
	audit(model,{"role":role,"actor":record.verified_by,"actor_index":int(who.index),"authority":who.authority,"action":"verify","target":record.id,
		"before":"resumed","after":"verified: "+text,"amount":0,"result":"done","reason":""})
	var message: String="%s verified by %s: %s" % [record.id,record.verified_by,text]
	model.log_event(message)
	ShiftEvents.append(model.s,message)
	return message

## Two cases side by side: response time, escalation, sequence and prevention.
static func compare(first: Dictionary, second: Dictionary) -> Dictionary:
	var rows: Array=[]
	for record in [first,second]:
		var fired: int=int(record.get("fired_at",-1))
		rows.append({"id":record.id,"kind":record.kind,"owner":record.original_owner,"final_owner":record.owner,
			"escalated":record.has("escalated_at"),
			"response_minutes":int(record.responded_at)-fired if record.has("responded_at") and fired>=0 else -1,
			"resume_minutes":int(record.resumed_at)-fired if record.has("resumed_at") and fired>=0 else -1,
			"sequence":record.sequence.map(func(entry): return entry.step),
			"prevention":PREVENTION[record.kind]})
	var lines: Array=rows.map(func(row): return "%s (%s, %s): %s · response %s · resumed %s" % [row.id,row.kind.replace("_"," "),row.owner,
		" → ".join(row.sequence),"%dm" % row.response_minutes if row.response_minutes>=0 else "none","%dm" % row.resume_minutes if row.resume_minutes>=0 else "not yet"])
	return {"rows":rows,"lines":lines}

# ---------------------------------------------------------------- save validation

static func valid_state(state) -> bool:
	if state is Dictionary and state.has("responsibility") and state.responsibility not in RESPONSIBILITIES: return false
	if not state is Dictionary or not state.has(KEY): return true
	var data=state[KEY]
	if not data is Dictionary or not data.get("roles") is Dictionary or not data.get("audit") is Array or not data.get("cases") is Array: return false
	if not Units.whole(data.get("next_audit"),1,2147483647) or not Units.whole(data.get("next_case"),1,100000): return false
	var workers: int=state.get("workers",[]).size()
	var stations: int=state.get("stations",[]).size()
	for role in data.roles:
		var entry=data.roles[role]
		if not ROLES.has(role) or not entry is Dictionary: return false
		if not Units.whole(entry.get("holder"),0,workers-1) or not Units.whole(entry.get("backup"),0,workers-1) or int(entry.holder)==int(entry.backup): return false
		if not Units.whole(entry.get("limit"),0,MAX_LIMIT) or not Units.whole(entry.get("spent"),0,MAX_LIMIT) or not Units.whole(entry.get("spent_shift"),1,2147483647): return false
		if entry.has("successor"):
			var successor=entry.successor
			if not successor is Dictionary or not Units.whole(successor.get("worker"),0,workers-1) or int(successor.worker)==int(entry.holder) or not HANDOVER_STATES.has(successor.get("handover")): return false
	if data.audit.size()>MAX_AUDIT: return false
	var previous: int=0
	for entry in data.audit:
		if not entry is Dictionary or not Units.whole(entry.get("id"),previous+1,int(data.next_audit)-1) or not Units.whole(entry.get("minute"),0,int(state.minute)): return false
		previous=int(entry.id)
		if not Units.whole(entry.get("shift"),1,2147483647) or not Units.whole(entry.get("actor_index"),-1,workers-1) or not Units.whole(entry.get("amount"),0,MAX_LIMIT): return false
		if not ROLES.has(entry.get("role")) or entry.get("result") not in ["done","refused"]: return false
		for field in ["actor","authority","action","target","before","after","reason"]:
			if not entry.get(field) is String or entry[field].length()>400: return false
		if entry.has("beyond") and (not Units.whole(entry.beyond,1,MAX_LIMIT) or not entry.get("why") is String or entry.why.is_empty() or entry.why.length()>MAX_TEXT): return false
		if entry.has("told") and (not entry.has("beyond") or not entry.told is Dictionary or not entry.told.get("who") is String or not Units.whole(entry.told.get("minute"),int(entry.minute),int(state.minute))): return false
	if data.cases.size()>MAX_CASES: return false
	var ids: Array=[]
	for record in data.cases:
		if not record is Dictionary or not record.get("id") is String or record.id in ids: return false
		ids.append(record.id)
		if record.get("kind") not in CASE_KINDS or record.get("state") not in CASE_STATES: return false
		if not ROLES.has(record.get("owner")) or not ROLES.has(record.get("original_owner")): return false
		if not Units.whole(record.get("minute"),0,2147483647) or not Units.whole(record.get("duration"),1,1440) or not Units.whole(record.get("respond_within"),1,220): return false
		if not Units.whole(record.get("worker"),-1,workers-1) or not Units.whole(record.get("station"),-1,stations-1): return false
		if record.kind in ["absence","injury"] and int(record.worker)<0 and record.state!="verified": return false
		if record.kind in ["injury","breakdown"] and int(record.station)<0: return false
		if not record.get("sequence") is Array or record.sequence.size()>STEPS.size(): return false
		for entry in record.sequence:
			if not entry is Dictionary or entry.get("step") not in STEPS or not Units.whole(entry.get("minute"),0,int(state.minute)) or not entry.get("by") is String: return false
		var rank: int=CASE_STATES.find(record.state)
		for pair in [["fired_at",1],["responded_at",2],["resumed_at",3],["verified_at",4]]:
			if (rank>=pair[1])!=record.has(pair[0]): return false
			if record.has(pair[0]) and not Units.whole(record[pair[0]],0,int(state.minute)): return false
		if rank>=2 and (not record.get("responder") is String or not record.get("authority") is String): return false
		if rank>=4 and (not record.get("verified_by") is String or not record.get("note") is String or record.note.strip_edges().is_empty() or record.note.length()>MAX_TEXT): return false
		if record.has("escalated_at") and (not Units.whole(record.escalated_at,0,int(state.minute)) or record.owner!="gm"): return false
		if record.has("delayed_until") and not Units.whole(record.delayed_until,0,2147483647): return false
	return true

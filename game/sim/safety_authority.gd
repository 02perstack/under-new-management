extends RefCounted
## #445: authorised work. Attendance, competence and authorisation are three separate answers for every
## person, employees and contractors alike. Competence reuses the delivered process skills (a worker's
## `skills`, the same record Model.qualified_for reads); a contractor brings the process skills their
## company vouches for. Authorisation is a separate signed record per person and machine for the
## high-risk work kinds the hazard model already names. Work that lacks any of the three is refused with
## the missing answer as the reason. Draft, not reviewed: a game model of a permit system, not a legal one.

const Hazards=preload("res://game/sim/hazards.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Units=preload("res://game/sim/units.gd")

const KEY="safety_authority"
const WORK_KINDS=["guarding","stored_energy","hot_work"]
## Repairing or servicing a machine means working on its stored energy, so that is the authorisation it needs.
const SERVICE_KIND="stored_energy"
const MAX_CONTRACTORS=16
const MAX_PERMITS=64

static func data(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]={"contractors":[],"permits":[]}
	return model.s[KEY]

static func name_ok(text) -> bool:
	return text is String and not text.strip_edges().is_empty() and text.length()<=40

## A contractor joins the list with the process skills their company vouches for. They start signed out.
static func add_contractor(model, name: String, company: String, skills: Array) -> String:
	if not name_ok(name) or not name_ok(company): return "Give the contractor's name and company in 1–40 characters."
	var list: Array=data(model).contractors
	if list.size()>=MAX_CONTRACTORS: return "The contractor list is full."
	if skills.size()>8 or skills.any(func(k): return not Units.whole(k,0,99)): return "List up to 8 process skills."
	list.append({"name":name.strip_edges(),"company":company.strip_edges(),"skills":skills.map(func(k): return int(k)),"on_site":false})
	return "%s from %s added. Not on site until signed in." % [name.strip_edges(),company.strip_edges()]

static func sign(model, contractor: int, on_site: bool) -> String:
	var list: Array=data(model).contractors
	if contractor<0 or contractor>=list.size(): return "Choose a contractor on the list."
	list[contractor].on_site=on_site
	return ("%s signed in." if on_site else "%s signed out.") % list[contractor].name

## person is {"type":"worker"|"contractor","index":n}.
static func person_ok(model, person: Dictionary) -> bool:
	var index: int=int(person.get("index",-1))
	match str(person.get("type","")):
		"worker": return index>=0 and index<model.s.workers.size() and not model.s.workers[index].has("departed")
		"contractor": return index>=0 and index<data(model).contractors.size()
	return false

static func person_name(model, person: Dictionary) -> String:
	return str(model.s.workers[int(person.index)].name) if person.type=="worker" else str(data(model).contractors[int(person.index)].name)

static func attending(model, person: Dictionary) -> bool:
	if person.type=="worker": return Safety.present(model,int(person.index))
	return bool(data(model).contractors[int(person.index)].on_site)

static func competent(model, person: Dictionary, station: int) -> bool:
	var kind: int=int(model.s.stations[station].kind)
	var skills: Array=model.s.workers[int(person.index)].get("skills",[]) if person.type=="worker" else data(model).contractors[int(person.index)].skills
	return skills.any(func(skill): return int(skill)==kind)

static func permit_index(model, person: Dictionary, station: int, kind: String) -> int:
	var list: Array=data(model).permits
	for index in list.size():
		var p: Dictionary=list[index]
		if p.type==person.type and int(p.index)==int(person.index) and int(p.station)==station and p.kind==kind: return index
	return -1

## A present employee who is not the person signs the authorisation; competence comes first.
static func authorise(model, person: Dictionary, station: int, kind: String, by: int) -> String:
	if not person_ok(model,person): return "Choose a person on the crew or contractor list."
	if station<0 or station>=model.s.stations.size() or kind not in WORK_KINDS: return "Choose a machine and a high-risk work kind."
	if not competent(model,person,station): return "%s has no recorded competence for this machine. Authorise only competent people." % person_name(model,person)
	if not Safety.present(model,by) or (person.type=="worker" and int(person.index)==by): return "Another employee at work must sign the authorisation."
	if permit_index(model,person,station,kind)>=0: return "Already authorised."
	if data(model).permits.size()>=MAX_PERMITS: return "The authorisation record is full."
	data(model).permits.append({"type":person.type,"index":int(person.index),"station":station,"kind":kind,"by":by,"minute":int(model.s.minute)})
	if kind==SERVICE_KIND: model.s.stations[station].authorised_service=true
	return "%s is authorised for %s at %s." % [person_name(model,person),Hazards.KINDS[kind].title,model.station_name(model.s.stations[station])]

## `by` is the employee named as withdrawing it; -1 withdraws without a name.
static func revoke(model, person: Dictionary, station: int, kind: String, by: int=-1) -> String:
	var index: int=permit_index(model,person,station,kind)
	if index<0: return "No authorisation to withdraw."
	if by>=0 and not Safety.present(model,by): return "An employee at work must sign the withdrawal."
	data(model).permits.remove_at(index)
	if by<0: return "Authorisation withdrawn."
	var message: String="Authorisation withdrawn by %s." % str(model.s.workers[by].name)
	model.log_event(message)
	return message

## A worker who leaves this floor's list takes their authorisations, and the ones they signed, with them.
static func drop_worker(state: Dictionary, index: int) -> void:
	if not state.has(KEY): return
	state[KEY].permits=state[KEY].permits.filter(func(p): return int(p.by)!=index and not (p.type=="worker" and int(p.index)==index))

## Permits name machines by position: a removed machine takes its permits with it and later ones move down.
static func drop_station(state: Dictionary, index: int) -> void:
	if not state.has(KEY): return
	state[KEY].permits=state[KEY].permits.filter(func(p): return int(p.station)!=index)
	for p in state[KEY].permits:
		if int(p.station)>index: p.station=int(p.station)-1

## A machine put back at `index` moves it and the later ones up.
static func insert_station(state: Dictionary, index: int) -> void:
	if not state.has(KEY): return
	for p in state[KEY].permits:
		if int(p.station)>=index: p.station=int(p.station)+1

## The three answers kept apart, plus the first thing in the way as the reason (`why` is its template, for translation).
static func check(model, person: Dictionary, station: int, kind: String) -> Dictionary:
	if not person_ok(model,person) or station<0 or station>=model.s.stations.size() or kind not in WORK_KINDS:
		return {"attending":false,"competent":false,"authorised":false,"allowed":false,"reason":"Choose a person, a machine and a high-risk work kind."}
	var row: Dictionary={"attending":attending(model,person),"competent":competent(model,person,station),"authorised":permit_index(model,person,station,kind)>=0}
	var holds: Dictionary=model.s.stations[station].get("holds",{})
	row.stopped=holds.has("report") or holds.has("obstruction")
	var why: String=""
	var subject: String=person_name(model,person)
	if row.stopped:
		why="%s is stopped for a danger. No work may start on it until the stop is cleared."
		subject=model.station_name(model.s.stations[station])
	elif not row.attending: why="%s is not signed in or not on shift."
	elif not row.competent: why="%s has no recorded competence for this machine."
	elif not row.authorised: why="%s is competent but not authorised for this work."
	row.allowed=why.is_empty()
	row.why=why
	row.subject=subject
	row.reason="" if row.allowed else why % subject
	return row

## Start high-risk work: refused, with the reason, unless all three answers are yes. Changes nothing either way.
static func start_work(model, person: Dictionary, station: int, kind: String) -> String:
	var row: Dictionary=check(model,person,station,kind)
	return ("Work may start: %s is present, competent and authorised." % person_name(model,person)) if row.allowed else ("Work blocked. " + row.reason)

## Why a repair or service may not start on this machine ("" when it may). It needs one person who is here, competent
## and authorised, but only on a machine someone was once signed for: signing it starts the rule there, and withdrawing
## the signature does not end it. Older saves carry no such mark and work as before. Changes nothing.
static func service_block(model, station: int) -> String:
	if not model.s.stations[station].get("authorised_service",false): return ""
	var reason: String=""
	for p in model.s.get(KEY,{}).get("permits",[]):
		if int(p.station)!=station or p.kind!=SERVICE_KIND or not person_ok(model,p): continue
		var row: Dictionary=check(model,p,station,SERVICE_KIND)
		if row.allowed: return ""
		reason=row.reason
	var machine: String=model.station_name(model.s.stations[station])
	if reason.is_empty(): return "No repair or service may start on %s: nobody is authorised for it. Have someone signed for stored energy under Safety management, Authorised work." % machine
	return "No repair or service may start on %s yet. %s" % [machine,reason]

## One row per person (employees, then contractors) for one machine and work kind.
static func board(model, station: int, kind: String) -> Array:
	var rows: Array=[]
	for index in model.s.workers.size():
		if model.s.workers[index].has("departed"): continue
		var person: Dictionary={"type":"worker","index":index}
		rows.append(check(model,person,station,kind).merged({"name":person_name(model,person),"type":"worker"}))
	for index in data(model).contractors.size():
		var person: Dictionary={"type":"contractor","index":index}
		rows.append(check(model,person,station,kind).merged({"name":person_name(model,person),"type":"contractor"}))
	return rows

static func valid_state(state: Dictionary) -> bool:
	if state.stations.any(func(machine): return not machine.get("authorised_service",false) is bool): return false
	if not state.has(KEY): return true
	var d=state[KEY]
	if not d is Dictionary or not d.get("contractors") is Array or not d.get("permits") is Array: return false
	if d.contractors.size()>MAX_CONTRACTORS or d.permits.size()>MAX_PERMITS: return false
	for c in d.contractors:
		if not c is Dictionary or not name_ok(c.get("name")) or not name_ok(c.get("company")) or not c.get("on_site") is bool: return false
		if not c.get("skills") is Array or c.skills.size()>8 or c.skills.any(func(k): return not Units.whole(k,0,99)): return false
	for p in d.permits:
		if not p is Dictionary or p.get("type") not in ["worker","contractor"] or p.get("kind") not in WORK_KINDS: return false
		var limit: int=state.workers.size() if p.type=="worker" else d.contractors.size()
		if not Units.whole(p.get("index"),0,limit-1) or not Units.whole(p.get("station"),0,state.stations.size()-1): return false
		if not Units.whole(p.get("by"),0,state.workers.size()-1) or not Units.whole(p.get("minute"),0,int(state.minute)): return false
	return true

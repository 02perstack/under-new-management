extends RefCounted
## #110: a shift handover with a checklist. The record keeps three things apart: (a) the business facts as
## they were at handover (machine faults, open safety stops, material still to arrive, open daily actions),
## which are read from the live model and are never changed or hidden by what the checklist says; (b) what
## the outgoing lead wrote down; (c) the incoming lead's acknowledgement and follow-up. Nothing is lost
## silently: every fact is either written or recorded as omitted, with its original due minute.
##
## An omitted fact is not unknowable: the incoming lead can walk the floor and inspect it, or finds it after
## DISCOVERY_MINUTES on the first routine walk-round (an authored learner behaviour, per the issue, not a
## hidden penalty). A written fact is known at takeover. A known machine fault is answered through the
## existing floor-lead service action, so the cost of an omission is the repair starting later and the
## production the machine loses meanwhile. Material custody and safety facts are carried and traced; their
## omission only delays awareness (safety holds and stock stay exactly as they are).

const Daily=preload("res://game/sim/daily_management.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="handover"
const MAX_RECORDS=32
const DISCOVERY_MINUTES=10
const MAX_TRIES=60
const KINDS=["fault","safety","custody","action"]

static func section(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]={"records":[],"next":1}
	return model.s[KEY]

static func records(model) -> Array:
	return model.s.get(KEY,{}).get("records",[])

static func find(model, id: int) -> Dictionary:
	for rec in records(model):
		if int(rec.id)==id: return rec
	return {}

## The facts a handover can carry, read from the live model. Key = kind|reference, stable across reads.
static func facts(model) -> Array:
	var rows: Array=[]
	var minute: int=int(model.s.minute)
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		var name: String=model.station_name(station)
		if station.get("broken",false) and int(station.get("service_left",0))==0:
			rows.append({"key":"fault|station:%d" % index,"kind":"fault","text":"%s is broken and unrepaired" % name,"due":minute})
		if station.get("holds",{}).has("report") or not model.active_safety_hold(station).is_empty():
			rows.append({"key":"safety|station:%d" % index,"kind":"safety","text":"%s is stopped for a safety concern; only the named restart conditions clear it" % name,"due":minute})
	var coming: Dictionary={} # two deliveries of one material in the same minute are one fact
	for delivery in model.s.get("supply",{}).get("incoming",[]):
		var load: Array=[int(delivery.kind),int(delivery.arrival)]
		coming[load]=int(coming.get(load,0))+int(delivery.units)
	for load in coming:
		rows.append({"key":"custody|%d|%d" % load,"kind":"custody",
			"text":"%d %s arrive at minute %d" % [coming[load],model.MATERIALS[load[0]],load[1]],"due":load[1]})
	for action in model.s.get("business",{}).get("daily_actions",[]):
		if action.state!="closed":
			rows.append({"key":"action|%s" % action.id,"kind":"action","text":"Open action %s: %s (owner %s)" % [action.id,action.action,action.owner],"due":int(action.due),"action":str(action.id)})
	rows.sort_custom(func(a,b): return a.key<b.key)
	return rows

## Write the handover. `written` are fact keys; `notes` optional extra text per written key.
static func create(model, author: int, written: Array, notes: Dictionary={}) -> Dictionary:
	if not model.s.has("business"): return {"ok":false,"text":"Handover belongs to a running business."}
	if author<0 or author>=model.s.workers.size() or model.s.workers[author].has("departed"): return {"ok":false,"text":"Choose the outgoing lead from the crew."}
	var shift: int=int(model.s.business.get("shift",1))
	for rec in records(model):
		if int(rec.shift)==shift and not rec.has("ack"): return {"ok":false,"text":"This shift's handover is already written; amend it instead."}
	if records(model).size()>=MAX_RECORDS: return {"ok":false,"text":"The handover record is full."}
	var rows: Array=facts(model)
	var keys: Array=rows.map(func(r): return r.key)
	for key in written:
		if key not in keys: return {"ok":false,"text":"%s is not a current fact; reopen the checklist." % key}
	var data: Dictionary=section(model)
	var rec: Dictionary={"id":int(data.next),"shift":shift,"minute":int(model.s.minute),"author":author,"facts":rows,
		"written":written.filter(func(k): return k in keys),"notes":{},"amendments":[],"aware":{},"responses":{}}
	rec.written.sort()
	for key in notes:
		if key in rec.written: rec.notes[key]=str(notes[key]).left(120)
	data.next=int(data.next)+1
	data.records.append(rec)
	var text: String="Handover %d by %s at minute %d: %d of %d facts written, omitted: %s." % [rec.id,model.s.workers[author].name,rec.minute,rec.written.size(),rows.size(),", ".join(omitted(rec)) if not omitted(rec).is_empty() else "none"]
	model.log_event(text)
	return {"ok":true,"text":text,"record":rec}

static func omitted(rec: Dictionary) -> Array:
	return rec.facts.map(func(f): return f.key).filter(func(k): return k not in rec.written)

## The outgoing lead adds a forgotten fact. After takeover it is known from this minute.
static func amend(model, id: int, key: String, note: String="") -> Dictionary:
	var rec: Dictionary=find(model,id)
	if rec.is_empty() or key not in omitted(rec): return {"ok":false,"text":"That fact is already written or not on this handover."}
	rec.written.append(key)
	rec.written.sort()
	if note!="": rec.notes[key]=note.left(120)
	rec.amendments.append({"key":key,"minute":int(model.s.minute)})
	if rec.has("ack"): rec.aware[key]=mini(int(rec.aware.get(key,int(model.s.minute))),int(model.s.minute))
	model.log_event("Handover %d amended at minute %d: %s." % [id,int(model.s.minute),key])
	return {"ok":true,"text":"Amended."}

## The incoming lead takes the shift. Written facts are known now; omitted ones after the discovery walk.
static func take_over(model, id: int, by: int) -> Dictionary:
	var rec: Dictionary=find(model,id)
	if rec.is_empty() or rec.has("ack"): return {"ok":false,"text":"No open handover with that number."}
	if by<0 or by>=model.s.workers.size() or by==int(rec.author) or not model.within_worker_calendar(model.s.workers[by]): return {"ok":false,"text":"A different lead who is on the floor takes over."}
	var minute: int=int(model.s.minute)
	rec.ack={"by":by,"minute":minute}
	for fact in rec.facts:
		rec.aware[fact.key]=minute if fact.key in rec.written else minute+DISCOVERY_MINUTES
	var text: String="%s took over handover %d at minute %d; unwritten facts are found by minute %d unless inspected." % [model.s.workers[by].name,id,minute,minute+DISCOVERY_MINUTES]
	model.log_event(text)
	advance(model)   # a fault written on the handover is answered at takeover, not a tick later
	return {"ok":true,"text":text}

## Walking the floor finds an omitted fact now: the floor is always inspectable.
static func inspect(model, id: int, key: String) -> Dictionary:
	var rec: Dictionary=find(model,id)
	if rec.is_empty() or not rec.has("ack") or not rec.aware.has(key): return {"ok":false,"text":"Take over the handover first and name one of its facts."}
	rec.aware[key]=mini(int(rec.aware[key]),int(model.s.minute))
	return {"ok":true,"text":"Inspected: %s." % key}

static func known(rec: Dictionary, key: String, minute: int) -> bool:
	return rec.aware.has(key) and int(rec.aware[key])<=minute

## Tick: a known machine fault is answered by the floor lead's service action, retried until it is accepted.
static func advance(model) -> void:
	var minute: int=int(model.s.minute)
	for rec in records(model):
		if not rec.has("ack"): continue
		for fact in rec.facts:
			var key: String=fact.key
			if fact.kind!="fault" or rec.responses.has(key) or not known(rec,key,minute): continue
			var index: int=str(key).get_slice(":",1).to_int()
			var station: Dictionary=model.s.stations[index]
			if not station.get("broken",false) or int(station.get("service_left",0))>0:
				rec.responses[key]={"minute":minute,"text":"already being handled","tries":0}
				continue
			var result: Dictionary=Delegation.act(model,"floor","service",index)
			var tries: int=int(rec.get("tries",{}).get(key,0))+1
			rec.get_or_add("tries",{})[key]=tries
			if result.ok or tries>=MAX_TRIES: rec.responses[key]={"minute":minute,"text":str(result.text).left(120),"tries":tries}

## The next shift's traceable problems: each fact, whether it was written, when it was known and answered.
static func problems(model, id: int) -> Array:
	var rec: Dictionary=find(model,id)
	var rows: Array=[]
	if rec.is_empty() or not rec.has("ack"): return rows
	for fact in rec.facts:
		var key: String=fact.key
		var written: bool=key in rec.written
		var late: int=int(rec.aware[key])-int(rec.ack.minute)
		rows.append({"key":key,"text":fact.text,"written":written,"known_at":int(rec.aware[key]),"late_by":late,"response":rec.responses.get(key,{}),
			"line":"%s - %s; known at minute %d%s" % [fact.text,"written" if written else "NOT written",int(rec.aware[key]),(", %d minutes after takeover" % late) if late>0 else ""]})
	return rows

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var data=state[KEY]
	if not data is Dictionary or data.size()!=2 or not data.get("records") is Array or data.records.size()>MAX_RECORDS or not Units.whole(data.get("next"),1,1000000): return false
	var workers: int=state.get("workers",[]).size()
	var minute: int=int(state.minute)
	var ids: Dictionary={}
	for rec in data.records:
		if not rec is Dictionary or not Units.whole(rec.get("id"),1,int(data.next)-1) or ids.has(rec.id): return false
		ids[rec.id]=true
		if not Units.whole(rec.get("shift"),1,1000000) or not Units.whole(rec.get("minute"),0,minute) or not Units.whole(rec.get("author"),0,workers-1): return false
		if not rec.get("facts") is Array or rec.facts.size()>200 or not rec.get("written") is Array or not rec.get("notes") is Dictionary or not rec.get("amendments") is Array: return false
		var keys: Array=[]
		for fact in rec.facts:
			if not fact is Dictionary or fact.get("kind") not in KINDS or not fact.get("key") is String or not fact.get("text") is String or fact.text.length()>300 or fact.key in keys: return false
			if not Units.whole(fact.get("due"),0,2147483647) or not fact.key.begins_with(fact.kind+"|"): return false
			keys.append(fact.key)
		if not rec.written.all(func(k): return k in keys) or not rec.notes.keys().all(func(k): return k in rec.written and rec.notes[k] is String): return false
		if not rec.amendments.all(func(a): return a is Dictionary and a.get("key") in keys and Units.whole(a.get("minute"),0,minute)): return false
		if not rec.get("aware") is Dictionary or not rec.get("responses") is Dictionary: return false
		if rec.has("ack"):
			var ack=rec.ack
			if not ack is Dictionary or not Units.whole(ack.get("by"),0,workers-1) or not Units.whole(ack.get("minute"),int(rec.minute),minute): return false
			if rec.aware.size()!=keys.size() or not rec.aware.keys().all(func(k): return k in keys and Units.whole(rec.aware[k],0,2147483647)): return false
			if not rec.responses.keys().all(func(k): return k in keys and rec.responses[k] is Dictionary and Units.whole(rec.responses[k].get("minute"),0,minute)): return false
		elif not rec.aware.is_empty() or not rec.responses.is_empty(): return false
	return true

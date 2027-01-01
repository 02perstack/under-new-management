extends RefCounted
## #1578: what the player decided in this shift, each with what the floor showed at that moment. A decision is a line that the shift log
## got, or a changed queue rule or work limit, while the clock did not tick. `seen` was read before the decision, so neither the decision
## nor anything later is in it. Decisions of one minute are one stop. The stops are kept beside the save, not in the simulation state.
## A stop: {"nr"?: its place in the shift, "more"?: how many log lines had no room, "minute", "at": day and time of the computer, "did": [log line, or ["policy", name], or ["cap", number]], "seen": {"cash", "open", "active", "cap", "due": {"id",
## "name", "due"} or {}, "more"?: how many open alerts had no room, "alerts": [{"category", "entity", "index", "issue", "name"}]}}.
const Units=preload("res://game/sim/units.gd")
const MOST=60 # of one shift; the oldest go first
const ALERTS=12
const LINES=400 # of one stop
const LINE=1000 # characters
const NAME=200
const MOST_MINUTES=10000000

var stops: Array=[]
var loaded: Array=[] # the stops of a save that is being opened
var run: Array=[]
var last_event: int=0
var rules: Array=[]
var seen: Dictionary={}
var ticked: bool=false

## Before the page is drawn and before the clock moves: what changed without a tick was decided by the player.
func note(model, opening: Dictionary) -> void:
	var now: Array=[model.get_instance_id(),int(model.s.get("business",{}).get("shift",0)),opening.is_empty()]
	var history: Array=model.s.get("event_history",[])
	var newest: int=int(history.back().get("id",0)) if not history.is_empty() else 0
	var ruled: Array=[model.s.policy,int(model.s.cap)]
	if now!=run:
		run=now
		stops=loaded
		loaded=[]
		seen={}
	elif not ticked and not seen.is_empty() and not model.shift_ended():
		var did: Array=[]
		for event in history: if int(event.get("id",0))>last_event: did.append(str(event.text))
		if ruled[0]!=rules[0]: did.append(["policy",ruled[0]])
		if ruled[1]!=rules[1]: did.append(["cap",ruled[1]])
		if not did.is_empty(): keep(int(model.s.minute),did)
	last_event=newest
	rules=ruled
	ticked=false

func keep(minute: int, did: Array) -> void:
	if not stops.is_empty() and int(stops[-1].minute)==minute:
		for one in did: # a limit that is changed twice in one minute was decided once
			if one is Array: stops[-1].did=stops[-1].did.filter(func(old): return not old is Array or old[0]!=one[0])
			stops[-1].did.append(one)
	else: stops.append({"nr":gone(stops)+stops.size()+1,"minute":minute,"at":Time.get_datetime_string_from_system(),"did":did,"seen":seen})
	if stops.size()>MOST: stops.pop_front()
	var stop: Dictionary=stops[-1]
	var kept: Array=fit(stop.did)
	if kept.size()<stop.did.size(): stop.more=int(stop.get("more",0))+stop.did.size()-kept.size()
	stop.did=kept

## What a save and the journal take of the lines of one stop: the first ones, and always the queue rule and the limit.
static func fit(did: Array) -> Array:
	var lines: Array=did.filter(func(one): return one is String).map(func(line): return line.left(LINE))
	var rules_set: Array=did.filter(func(one): return not one is String)
	return lines.slice(0,LINES-rules_set.size())+rules_set if did.size()>LINES else did.map(func(one): return one.left(LINE) if one is String else one)

## How many stops of this shift went because there were more than MOST.
static func gone(list: Array) -> int:
	return 0 if list.is_empty() else int(list[0].get("nr",1))-1

## At most ALERTS of them, orders at risk first. When some are cut, the kinds take turns, so that none vanishes.
static func most_urgent(alerts: Array) -> Array:
	var queues: Dictionary={"Delivery":[]}
	for alert in alerts: queues.get_or_add(alert.category,[]).append(alert)
	var room: Dictionary={}
	for turn in ALERTS: for kind in queues: if turn<queues[kind].size() and room.values().reduce(func(sum,n): return sum+n,0)<ALERTS: room[kind]=turn+1
	var out: Array=[]
	for kind in queues: out.append_array(queues[kind].slice(0,room.get(kind,0)))
	return out

## What the player can see now. `alerts` are the open ones of the alert inbox, the most urgent kinds first.
func look(model, alerts: Array) -> void:
	var due: Dictionary={}
	for job in model.live_jobs():
		if job.has("component_for") or job.status in ["Delivered","Scheduled"]: continue
		if due.is_empty() or int(job.due)<int(due.due): due={"id":int(job.id),"name":str(job.name).left(NAME),"due":int(job.due)}
	seen={"cash":int(model.s.cash),"open":model.open_orders(),"active":model.active_count(),"cap":int(model.s.cap),"due":due,
		"alerts":most_urgent(alerts).map(func(alert): return {"category":alert.category,"entity":alert.entity,"index":int(alert.index),"issue":alert.issue.left(NAME),"name":alert.name.left(NAME)})}
	if alerts.size()>ALERTS: seen.more=alerts.size()-ALERTS

## Everything that could be seen at a stop, as clues in one form: {"category", "entity", "index", "issue", "name"}.
static func clues(stop: Dictionary) -> Array:
	var then: Dictionary=stop.seen
	var out: Array=then.alerts.duplicate()
	if not then.due.is_empty(): out.append({"category":"Delivery","entity":"promise","index":int(then.due.id),"issue":str(int(then.due.due)),"name":then.due.name})
	out.append({"category":"Flow","entity":"load","index":int(then.active),"issue":str(int(then.cap)),"name":str(int(then.open))})
	out.append({"category":"Cash","entity":"cash","index":int(then.cash),"issue":"","name":""})
	return out

static func valid_clue(clue) -> bool:
	return clue is Dictionary and ["category","entity","issue","name"].all(func(key): return clue.get(key) is String and clue[key].length()<=NAME) and Units.whole(clue.get("index"),-1000000000,1000000000)

static func valid_did(did) -> bool:
	return did is Array and did.size()<=LINES and did.all(func(one): return one is String and one.length()<=LINE or one is Array and one.size()==2 and (one[0]=="policy" and one[1] is String or one[0]=="cap" and Units.whole(one[1],0,1000)))

static func valid(rows) -> bool:
	return rows is Array and rows.size()<=MOST and rows.all(func(stop):
		if not stop is Dictionary or not Units.whole(stop.get("minute"),0,MOST_MINUTES) or not stop.get("at") is String or not Units.whole(stop.get("nr",1),1,MOST_MINUTES) or not Units.whole(stop.get("more",0),0,MOST_MINUTES) or not valid_did(stop.get("did")) or not stop.get("seen") is Dictionary: return false
		var then: Dictionary=stop.seen
		if not Units.whole(then.get("cash"),-1000000000,1000000000) or not ["open","active","cap","more"].all(func(key): return Units.whole(then.get(key,0 if key=="more" else null),0,1000000)): return false
		if not then.get("due") is Dictionary or not then.due.is_empty() and not (Units.whole(then.due.get("id"),0,1000000) and then.due.get("name") is String and Units.whole(then.due.get("due"),-MOST_MINUTES,MOST_MINUTES)): return false
		return then.get("alerts") is Array and then.alerts.size()<=ALERTS and then.alerts.all(valid_clue))

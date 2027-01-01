extends RefCounted
## #434: three connected practice shifts. A scenario in Training/shifts/ carries a "shift" block naming its place in
## the sequence, its on-time target and what it asks of the learner. History rides into the next shift as
## "shift_history". This only describes and records: the floor, the actions and the outcome are the ordinary ones.

const Units=preload("res://game/sim/units.gd")

const KEY="shift_track"
const FILES=["shift-1-busy-machine","shift-2-same-late-orders","shift-3-everyone-qualified"]
const TEXTS=["capability","decision","evidence"]
const DID=["Bought a machine","Upgraded a machine","Hired someone","Trained someone","Bought material","Changed nothing"]

static func from_case(authored) -> Dictionary:
	if not authored is Dictionary or not authored.get("shift") is Dictionary: return {}
	var record: Dictionary=authored.shift.duplicate(true)
	record.history=authored.get("shift_history",[])
	return record if valid_record(record) else {}

static func valid_record(r) -> bool:
	if not r is Dictionary or not Units.whole(r.get("index"),1,FILES.size()) or not Units.whole(r.get("target"),1,64): return false
	if not TEXTS.all(func(k): return r.get(k) is String and r[k].length()<=240): return false
	var history=r.get("history")
	return history is Array and history.size()<FILES.size() and history.all(valid_entry)

static func valid_entry(e) -> bool:
	if not e is Dictionary or not Units.whole(e.get("index"),1,FILES.size()) or not e.get("skipped") is bool: return false
	if not ["on_time","orders","target","hints"].all(func(k): return Units.whole(e.get(k),0,64)): return false
	return e.get("did") is Array and e.did.all(func(d): return d in DID)

static func valid_state(state: Dictionary) -> bool:
	return not state.has(KEY) or valid_record(state[KEY])

## What the learner changed, read from the difference between the opening and the current floor.
static func did(opening: Dictionary, state: Dictionary) -> Array:
	var out: Array=[]
	if state.stations.size()>opening.stations.size(): out.append(DID[0])
	if not upgraded(opening,state).is_empty(): out.append(DID[1])
	if state.workers.size()>opening.workers.size(): out.append(DID[2])
	if not trained(opening,state).is_empty(): out.append(DID[3])
	if int(state.supply.get("spend",0))>int(opening.supply.get("spend",0)): out.append(DID[4])
	return out if not out.is_empty() else [DID[5]]

## The places in the crew of the people who began to learn since the opening. A course that was running then belongs to whoever began it (#1575).
static func trained(opening: Dictionary, state: Dictionary) -> Array:
	return range(opening.workers.size()).filter(func(index):
		var old: Dictionary=opening.workers[index]
		var now: Dictionary=state.workers[index]
		var on_course: bool=int(old.get("training",0))>0
		var same: bool=on_course and int(now.get("train_kind",-1))==int(old.get("train_kind",-1))
		return int(now.get("training",0))>(int(old.training) if same else 0) or now.skills.any(func(skill): return skill not in old.skills and not (on_course and int(skill)==int(old.get("train_kind",-1)))))

## The machines that were upgraded since the opening. A machine has no number of its own: one that stayed is known by its place, one that
## was moved by its kind.
static func upgraded(opening: Dictionary, state: Dictionary) -> Array:
	var before: Array=opening.stations.filter(func(st): return int(st.get("equipment_level",1))>1)
	var now: Array=state.stations.filter(func(st): return int(st.get("equipment_level",1))>1)
	for same in [["kind","equipment_level","cell"],["kind","equipment_level"]]:
		for station in now.duplicate():
			var at: int=before.find_custom(func(old): return same.all(func(part): return old[part]==station[part]))
			if at<0: continue
			before.remove_at(at)
			now.erase(station)
	return now

## The next shift's scenario text, with this shift added to the history.
static func next_source(model, opening: Dictionary, hints: int, skipped: bool) -> String:
	var record: Dictionary=model.s[KEY]
	var index: int=int(record.index)
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path(index+1)))
	var history: Array=record.history.duplicate(true)
	history.append({"index":index,"on_time":model.on_time(),"orders":model.s.jobs.size(),"target":int(record.target),
		"hints":hints,"skipped":skipped,"did":[] if skipped else did(opening,model.s)})
	data.shift_history=history
	return JSON.stringify(data)

static func path(index: int) -> String:
	return "res://Training/shifts/%s.json" % FILES[index-1]

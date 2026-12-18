extends RefCounted
## #447: ergonomic conditions. A machine's task is described by four demands (reach, force, repetition and
## carry distance from the layout); each falls in a band, and the bands add to a demand score. Design
## changes alter one demand each; exposure is demand score times the minutes spent at the task, added
## up shift by shift so the player sees it build. The vacuum lift assist and job rotation are the hazard
## model's own lifting controls (same title and cost, checked by the test); the other two changes are teaching values.
## Draft, not reviewed: a comparison aid in this game, not an ergonomic assessment method.

const Units=preload("res://game/sim/units.gd")

const KEY="safety_ergonomics"
const DEMANDS=["reach_cm","force_kg","reps_hour","carry_m"]
## Band edges: a value above the first edge is band 1, above the second band 2, above the third band 3.
const EDGES={"reach_cm":[30,45,60],"force_kg":[5,10,20],"reps_hour":[120,300,600],"carry_m":[5,10,20]}
const LIMITS={"reach_cm":120,"force_kg":60,"reps_hour":2000,"carry_m":100}
const CHANGES={
	"raise_bench":{"title":"Raise and tilt the bench","sets":"reach_cm","to":30,"cost":400},
	"lift_assist":{"title":"Vacuum lift assist","sets":"force_kg","to":4,"cost":1800},
	"move_rack":{"title":"Move the parts rack beside the machine","sets":"carry_m","to":3,"cost":250},
	"rotation":{"title":"Job rotation and team lifts","share":50,"cost":0},
}

static func band(demand: String, value: int) -> int:
	var level: int=0
	for edge in EDGES[demand]:
		if value>edge: level+=1
	return level

static func task_ok(task) -> bool:
	if not task is Dictionary: return false
	for demand in DEMANDS:
		if not Units.whole(task.get(demand),0,LIMITS[demand]): return false
	return true

## Record what the task at a machine asks of the person doing it.
static func describe(model, station: int, task: Dictionary) -> String:
	if station<0 or station>=model.s.stations.size(): return "Choose a machine."
	if not task_ok(task): return "Give reach, force, repetition and carry as whole numbers in range."
	if not model.s.has(KEY): model.s[KEY]={"tasks":{}}
	var row: Dictionary={"changes":[]}
	for demand in DEMANDS: row[demand]=int(task[demand])
	model.s[KEY].tasks[str(station)]=row
	return "Task demands recorded: score %d of 12." % score(row)

static func task(model, station: int) -> Dictionary:
	return model.s.get(KEY,{}).get("tasks",{}).get(str(station),{})

## The demands after the given changes.
static func with_changes(row: Dictionary, changes: Array) -> Dictionary:
	var out: Dictionary=row.duplicate()
	for change in changes:
		var spec: Dictionary=CHANGES[change]
		if spec.has("sets"): out[spec.sets]=mini(int(out[spec.sets]),int(spec.to))
	return out

static func score(row: Dictionary) -> int:
	return DEMANDS.reduce(func(sum, demand): return sum+band(demand,int(row[demand])),0)

static func share(changes: Array) -> int:
	return int(CHANGES.rotation.share) if "rotation" in changes else 100

## Demand points per shift: score times hours at the task, in tenths so whole numbers add up exactly.
static func per_shift(row: Dictionary, changes: Array, minutes: int) -> int:
	return score(with_changes(row,changes))*minutes*share(changes)/100*10/60

## Cumulative exposure over the shifts for the fitted design and, if given, a proposed set of changes.
static func exposure_series(model, station: int, shifts: int, minutes: int, proposed: Array=[]) -> Array:
	var row: Dictionary=task(model,station)
	if row.is_empty() or not Units.whole(shifts,1,60) or not Units.whole(minutes,0,model.SHIFT_LENGTH): return []
	var now: int=0
	var next: int=0
	var series: Array=[]
	for shift in shifts:
		now+=per_shift(row,row.changes,minutes)
		next+=per_shift(row,row.changes+proposed.filter(func(c): return c not in row.changes),minutes)
		series.append({"shift":shift+1,"current":now,"proposed":next})
	return series

## Each change not yet made: which demand it touches, the score after it, the cost, and the points it saves per shift.
static func options(model, station: int, minutes: int) -> Array:
	var row: Dictionary=task(model,station)
	if row.is_empty(): return []
	var base: int=per_shift(row,row.changes,minutes)
	var rows: Array=[]
	for change in CHANGES:
		if change in row.changes: continue
		var after: Array=row.changes+[change]
		rows.append({"change":change,"title":CHANGES[change].title,"demand":CHANGES[change].get("sets","minutes"),"score":score(with_changes(row,after)),
			"cost":int(CHANGES[change].cost),"saved":base-per_shift(row,after,minutes)})
	rows.sort_custom(func(a,b): return a.saved>b.saved or (a.saved==b.saved and a.change<b.change))
	return rows

static func apply(model, station: int, change: String) -> String:
	var row: Dictionary=task(model,station)
	if row.is_empty(): return "Record the task demands first."
	if change not in CHANGES: return "Choose a design change."
	if change in row.changes: return "That change is already made."
	row.changes.append(change)
	return "%s made. Demand score now %d of 12." % [CHANGES[change].title,score(with_changes(row,row.changes))]

## Tasks are keyed by machine position: a removed machine takes its task with it and later ones move down.
static func drop_station(state: Dictionary, index: int) -> void:
	shift_tasks(state,index,-1)

## A machine put back at `index` moves it and the later ones up.
static func insert_station(state: Dictionary, index: int) -> void:
	shift_tasks(state,index,1)

static func shift_tasks(state: Dictionary, index: int, by: int) -> void:
	if not state.has(KEY): return
	var moved: Dictionary={}
	for key in state[KEY].tasks:
		var at: int=int(key)
		if by<0 and at==index: continue
		moved[str(at+by if at>=index else at)]=state[KEY].tasks[key]
	state[KEY].tasks=moved

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var d=state[KEY]
	if not d is Dictionary or not d.get("tasks") is Dictionary or d.tasks.size()>state.stations.size(): return false
	for key in d.tasks:
		if not str(key).is_valid_int() or not Units.whole(int(key),0,state.stations.size()-1): return false
		var row=d.tasks[key]
		if not task_ok(row) or not row.get("changes") is Array or row.changes.size()>CHANGES.size(): return false
		for change in row.changes:
			if change not in CHANGES or row.changes.count(change)!=1: return false
	return true

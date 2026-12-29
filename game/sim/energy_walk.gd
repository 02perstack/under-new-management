extends RefCounted
## #1755: a walk for energy that nobody needs. The records count a machine only while it works, so what it draws at rest,
## air that leaks and heat that goes out of the gate are in no report. Starting a walk freezes what the floor holds now.
## Motors and leaks are heard on a quiet floor only; beside running machines the walk finds the open gate and nothing else.
## A leak comes with wear, so a service ends it. A motor that was found on is switched off from then on. No money moves.
## Every rate below is an example value for teaching, not a measurement and not a tariff. Draft, not reviewed.

const Rollup=preload("res://game/sim/environment_rollup.gd")
const Draws=preload("res://game/sim/draws.gd")
const Units=preload("res://game/sim/units.gd")

const KEY="energy_walk"
const CENTS_PER_KWH=15
## What each place draws, and for how many hours a year. The gate counts in the cold months only, whatever one evening shows.
const KINDS={
	"running":{"watts":900,"hours":5000,"why":"Look at machines without work: a motor that hums or a lamp that is on."},
	"leak":{"watts":600,"hours":8760,"why":"Listen where nothing moves: air hisses out of a worn hose, day and night."},
	"heat":{"watts":5000,"hours":1500,"why":"Feel for cold air beside the gate: what the heater makes goes outside."},
}
const LEFT_ON=0.6 # share of the machines with work behind them that nobody switched off
const LEAK_WEAR=40 # minutes of work since the last service
const SPARE_NOTES=2
const MAX_ROWS=200

## Nothing is being made, so a hum or a hiss can be heard. After the shift a batch may wait in a machine, but the crew has gone.
static func quiet(model) -> bool:
	return not range(model.s.stations.size()).any(func(index): return working(model,index))

static func working(model, station: int) -> bool:
	return not model.shift_ended() and model.s.workers.any(func(worker): return worker.task=="Processing" and int(worker.station)==station)

## The machine nearest to the gate where goods leave.
static func gate(model) -> int:
	var nearest: int=-1
	var least: int=1000000
	for index in model.s.stations.size():
		var apart: Vector2i=(model.cell_vec(model.s.stations[index].cell)-model.dispatch_cell()).abs()
		if apart.x+apart.y<least:
			nearest=index
			least=apart.x+apart.y
	return nearest

## Every place that wastes energy on this floor now, heard or not.
static func survey(model) -> Array:
	var found: Array=[]
	var off: Array=switched_off(model).map(func(row): return int(row.station))
	var shift: int=int(model.s.get("business",{}).get("shift",0))
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		if int(station.worked)>0 and not station.get("broken",false) and not working(model,index) and not index in off \
			and Draws.chance(LEFT_ON,shift,"energy walk",str(index),0): found.append({"station":index,"kind":"running"})
		if int(station.get("wear",0))>=LEAK_WEAR: found.append({"station":index,"kind":"leak"})
	if gate(model)>=0: found.append({"station":gate(model),"kind":"heat"})
	return found

## Machines whose motor an earlier walk found on.
static func switched_off(model) -> Array:
	var walk: Dictionary=model.s.get(KEY,{})
	if walk.is_empty(): return []
	return walk.off+(walk.key.filter(func(row): return row.kind=="running" and noted(walk,row)) if walk.closed else [])

static func noted(walk: Dictionary, row: Dictionary) -> bool:
	return walk.notes.any(func(note): return int(note.station)==int(row.station) and note.kind==row.kind)

static func active(model) -> bool:
	return model.s.has(KEY) and not model.s[KEY].closed

static func start(model) -> String:
	if active(model): return "A walk is already under way."
	if model.s.stations.is_empty(): return "There is no machine on this floor."
	var off: Array=[]
	for row in switched_off(model): if not off.any(func(kept): return int(kept.station)==int(row.station)): off.append({"station":int(row.station)})
	var still: bool=quiet(model)
	var key: Array=survey(model).filter(func(row): return still or row.kind=="heat")
	model.s[KEY]={"minute":int(model.s.minute),"quiet":still,"key":key.slice(0,MAX_ROWS),"notes":[],"off":off,"closed":false}
	return ""

## One press notes a kind of waste at a machine, and the next takes it back.
static func note(model, station: int, kind: String) -> String:
	if not active(model): return "Start an energy walk first."
	if station<0 or station>=model.s.stations.size() or not KINDS.has(kind): return "Choose a machine and what is wasted there."
	var walk: Dictionary=model.s[KEY]
	for row in walk.notes:
		if int(row.station)==station and row.kind==kind:
			walk.notes.erase(row)
			return ""
	if walk.notes.size()>=walk.key.size()+SPARE_NOTES: return "Notes are full for this walk. Finish the walk to see the debrief."
	walk.notes.append({"station":station,"kind":kind})
	return ""

static func finish(model) -> void:
	if active(model): model.s[KEY].closed=true

## {found, missed, unproven, found_cents, cents}: rows of the last walk, and what they cost in a year.
static func debrief(model) -> Dictionary:
	var walk: Dictionary=model.s.get(KEY,{})
	if walk.is_empty() or not walk.closed: return {}
	var found: Array=walk.key.filter(func(row): return noted(walk,row))
	return {"found":found,"missed":walk.key.filter(func(row): return not noted(walk,row)),
		"unproven":walk.notes.filter(func(row): return not walk.key.any(func(k): return int(k.station)==int(row.station) and k.kind==row.kind)),
		"found_cents":found.reduce(func(sum,row): return sum+year_cents(row.kind),0),"cents":walk.key.reduce(func(sum,row): return sum+year_cents(row.kind),0)}

static func year_kwh(kind: String) -> int:
	return int(KINDS[kind].watts)*int(KINDS[kind].hours)/1000

static func year_cents(kind: String) -> int:
	return year_kwh(kind)*CENTS_PER_KWH

## The electricity one machine used while it worked, by the rate of environment_rollup.gd.
static func machine_kwh(station: Dictionary) -> float:
	return int(station.worked)*Rollup.MACHINE_KW/60.0

## What a person sees, hears and feels beside a machine during the walk: [message, values].
static func noticed(model, station: int) -> Array:
	var walk: Dictionary=model.s[KEY]
	var here: Array=walk.key.filter(func(row): return int(row.station)==station).map(func(row): return row.kind)
	var rows: Array=[]
	if not walk.quiet:
		rows.append(["It is working. Its meter reads %.1f kW.",[Rollup.MACHINE_KW]] if working(model,station) else ["It has no work now. The machines around you are too loud to hear a motor or a leak.",[]])
	else:
		rows.append(["The motor hums and nobody is here. Its meter reads %.1f kW.",[KINDS.running.watts/1000.0]] if "running" in here else ["Nothing moves. Its meter reads 0.0 kW.",[]])
		rows.append(["Air hisses at the hose. No meter shows it.",[]] if "leak" in here else ["You hear no air.",[]])
	rows.append(["The gate beside it does not close. The heater above blows warm air at it.",[]] if "heat" in here else ["The air stands still here.",[]])
	return rows

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var walk=state[KEY]
	if not walk is Dictionary or walk.size()!=6 or not walk.get("closed") is bool or not walk.get("quiet") is bool or not Units.whole(walk.get("minute"),0,int(state.minute)): return false
	for part in ["key","notes","off"]:
		if not walk.get(part) is Array or walk[part].size()>MAX_ROWS+SPARE_NOTES: return false
		for row in walk[part]:
			if not row is Dictionary or not Units.whole(row.get("station"),0,state.stations.size()-1) or (part!="off" and not KINDS.has(row.get("kind"))): return false
	return true

extends RefCounted
## #23 (power only, #5): a power circuit feeds named machines. An outage holds exactly those
## machines through their own hold key (station.holds.utility, value HOLD_BASE+outage id so it can never
## collide with a Maintenance continuity event id); every other hold (report, obstruction, maintenance) is
## a different key and is never read, written or cleared here. Power returning does NOT restart anything:
## a safe restart is three ordered steps (verify supply, inspect machines, energise) and energising brings
## the machines back one at a time, RESTART_GAP minutes apart. In-process work is only frozen (the existing
## "Interrupted" state), so jobs, material and custody are exactly as they were; cost and delay are whatever
## the lost machine-minutes and the late restart then cost the shift. Outage timing may be seeded only through
## Draws.unit. Compressed air, water and waste routes are out of scope (V1).

const Draws=preload("res://game/sim/draws.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="utility_interruption"
const HOLD_BASE=1000
const MAX_OUTAGES=16
const MAX_CIRCUITS=8
const RESTART_GAP=2
const STEPS=["verify_supply","inspect_machines","energise"]
const STATES=["scheduled","out","restart","restored"]

static func section(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]={"circuits":{},"outages":[],"next":1}
	return model.s[KEY]

static func hold_value(id: int) -> int:
	return HOLD_BASE+id

static func find(model, id: int) -> Dictionary:
	for outage in model.s.get(KEY,{}).get("outages",[]):
		if int(outage.id)==id: return outage
	return {}

## True when a station's utility hold belongs to one of these outages (used by Maintenance's save rules).
static func owns(state: Dictionary, value) -> bool:
	if not Units.whole(value,HOLD_BASE+1,100000): return false
	for outage in state.get(KEY,{}).get("outages",[]):
		if outage.get("state") in ["out","restart"] and hold_value(int(outage.id))==int(value): return true
	return false

static func define_circuit(model, name: String, stations: Array) -> String:
	if name.is_empty() or name.length()>24 or stations.is_empty(): return "Name the circuit and the machines it feeds."
	if not stations.all(func(i): return i is int and i>=0 and i<model.s.stations.size()) or stations.size()!=stations.duplicate().filter(func(i): return stations.count(i)==1).size():
		return "A circuit feeds existing machines, each once."
	var data: Dictionary=section(model)
	if data.circuits.has(name) or data.circuits.size()>=MAX_CIRCUITS: return "That circuit exists, or there are already %d circuits." % MAX_CIRCUITS
	for other in data.circuits:
		if data.circuits[other].any(func(i): return i in stations): return "A machine is fed from one circuit only (see %s)." % other
	data.circuits[name]=stations.duplicate()
	return "Circuit %s feeds %s." % [name,", ".join(stations.map(func(i): return model.station_name(model.s.stations[i])))]

static func open_outage(state: Dictionary) -> bool:
	return state.get(KEY,{}).get("outages",[]).any(func(outage): return outage.state!="restored")

## A dismantled machine leaves its circuit and the later machines move down one (only called with every outage restored).
static func drop_station(state: Dictionary, index: int) -> void:
	if not state.has(KEY): return
	var data: Dictionary=state[KEY]
	for name in data.circuits.keys():
		data.circuits[name]=data.circuits[name].filter(func(i): return int(i)!=index).map(func(i): return int(i)-1 if int(i)>index else int(i))
		if data.circuits[name].is_empty(): data.circuits.erase(name)
	data.outages=data.outages.filter(func(outage): return data.circuits.has(outage.circuit))
	for outage in data.outages: outage.stations=data.circuits[outage.circuit].duplicate()

## Schedule a power loss on a circuit from `start` (inclusive) for `duration` minutes. Refused with no change on any overlap.
## `announced`: whether the log says that it was scheduled.
static func schedule(model, circuit: String, start: int, duration: int, announced: bool=true) -> Dictionary:
	var data: Dictionary=section(model)
	if not data.circuits.has(circuit): return {"ok":false,"text":"Define the circuit first."}
	if start<int(model.s.minute) or duration<1 or duration>model.MINUTES_PER_DAY: return {"ok":false,"text":"Start now or later and last 1 to 1,440 minutes."}
	if data.outages.size()>=MAX_OUTAGES: return {"ok":false,"text":"Use at most %d outages." % MAX_OUTAGES}
	for outage in data.outages:
		if outage.circuit==circuit and outage.state!="restored": return {"ok":false,"text":"Restore the previous outage on %s first." % circuit}
	var stations: Array=data.circuits[circuit]
	var end: int=start+duration
	for event in model.s.get("continuity",{}).get("events",[]):
		if event.state=="recovered" or event.state=="ended" or int(event.start)>=end or int(event.end)<=start: continue
		if event.response=="controlled_shutdown" or (event.kind=="utilities" and event.stations.any(func(i): return i in stations)):
			return {"ok":false,"text":"Utility disruption %d already covers these machines then; overlapping power events are not supported." % int(event.id)}
	var outage: Dictionary={"id":int(data.next),"circuit":circuit,"stations":stations.duplicate(),"start":start,"end":end,"state":"scheduled","lost":0,"steps":{},"energise_from":-1}
	data.next=int(data.next)+1
	data.outages.append(outage)
	var text: String="Power loss %d on %s scheduled from minute %d to %d." % [outage.id,circuit,start,end]
	if announced: model.log_event(text)
	return {"ok":true,"text":text,"id":outage.id}

## Optional seeded timing: the start is a keyed draw, so any branch with the same seed sees the same outage.
static func schedule_seeded(model, run_seed: int, circuit: String, earliest: int, latest: int, duration: int) -> Dictionary:
	if latest<earliest: return {"ok":false,"text":"The window is empty."}
	var index: int=section(model).outages.size()
	var start: int=earliest+int(Draws.unit(run_seed,"utility_outage",circuit,index)*(latest-earliest+1))
	return schedule(model,circuit,start,duration)

static func stations_of(model, outage: Dictionary) -> Array:
	return outage.stations.map(func(i): return model.s.stations[int(i)])

## Tick (after Maintenance continuity): start, count lost minutes, and bring machines back in order once energising has begun.
static func advance(model) -> void:
	var minute: int=int(model.s.minute)
	for outage in model.s[KEY].outages:
		var value: int=hold_value(int(outage.id))
		if outage.state=="scheduled" and minute>=int(outage.start):
			outage.state="out"
			model.log_event("Power loss %d: %s lost power." % [outage.id,outage.circuit])
		if outage.state=="out":
			for station in stations_of(model,outage): Safety.hold(station,"utility",value)
			if minute>=int(outage.end):
				outage.state="restart"
				model.log_event("Power is back on %s. Machines stay stopped until the safe restart is done." % outage.circuit)
		if outage.state in ["out","restart"]:
			var held: int=release_due(model,outage)
			outage.lost=int(outage.lost)+held
			if held==0 and outage.state=="restart" and int(outage.energise_from)>=0: finish(model,outage)

## Energising brings machines back in circuit order, RESTART_GAP apart. Releases only the utility key; returns how many still wait.
static func release_due(model, outage: Dictionary) -> int:
	var value: int=hold_value(int(outage.id))
	var held: int=0
	for k in outage.stations.size():
		var station: Dictionary=model.s.stations[int(outage.stations[k])]
		if int(station.get("holds",{}).get("utility",-1))!=value: continue
		if outage.state=="restart" and int(outage.energise_from)>=0 and int(model.s.minute)>=int(outage.energise_from)+RESTART_GAP*k:
			Safety.release(station,"utility")
			continue
		held+=1
	return held

static func finish(model, outage: Dictionary) -> void:
	outage.state="restored"
	outage.restored=int(model.s.minute)
	model.log_event("Power loss %d: %s restored at minute %d (%d machine-minutes lost)." % [outage.id,outage.circuit,outage.restored,outage.lost])

## One step of the safe restart, in order. Supply and energising need the floor lead, general manager or business lead.
static func restart_step(model, id: int, step: String, by: int) -> Dictionary:
	var outage: Dictionary=find(model,id)
	if outage.is_empty() or outage.state!="restart": return {"ok":false,"text":"Restart steps begin once power is back."}
	if step not in STEPS: return {"ok":false,"text":"Restart steps are: %s." % ", ".join(STEPS)}
	var index: int=STEPS.find(step)
	if outage.steps.has(step) or (index>0 and not outage.steps.has(STEPS[index-1])): return {"ok":false,"text":"Do the restart steps in order, once each (next: %s)." % [STEPS[outage.steps.size()] if outage.steps.size()<STEPS.size() else "none"]}
	var allowed: bool=Safety.present(model,by) if step=="inspect_machines" else Safety.has_authority(model,by)
	if not allowed: return {"ok":false,"text":"%s needs someone on the floor with authority." % step.replace("_"," ")}
	outage.steps[step]=int(model.s.minute)
	var text: String="%s: %s done for %s." % [model.s.workers[by].name,step.replace("_"," "),outage.circuit]
	if step=="inspect_machines":
		var kept: Array=[]
		for station in stations_of(model,outage):
			var others: Array=station.get("holds",{}).keys().filter(func(k): return k!="utility")
			if not others.is_empty(): kept.append("%s keeps its %s hold" % [model.station_name(station),"/".join(others)])
		if not kept.is_empty(): text+=" Not restartable by this sequence: %s." % "; ".join(kept)
	if step=="energise":
		outage.energise_from=int(model.s.minute)
		if release_due(model,outage)==0: finish(model,outage)
	model.log_event(text)
	return {"ok":true,"text":text}

static func lines(model) -> Array:
	var rows: Array=[]
	for outage in model.s.get(KEY,{}).get("outages",[]):
		rows.append("Power loss %d · %s · %s · minutes %d-%d · %d machine-minutes lost · restart %s" % [outage.id,outage.circuit,outage.state,outage.start,outage.end,outage.lost,", ".join(outage.steps.keys()) if not outage.steps.is_empty() else "not started"])
	return rows

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var data=state[KEY]
	if not data is Dictionary or data.size()!=3 or not data.get("circuits") is Dictionary or not data.get("outages") is Array or data.outages.size()>MAX_OUTAGES or data.circuits.size()>MAX_CIRCUITS: return false
	if not Units.whole(data.get("next"),1,100000): return false
	var stations: int=state.stations.size()
	var fed: Array=[]
	for name in data.circuits:
		var members=data.circuits[name]
		if not name is String or name.is_empty() or name.length()>24 or not members is Array or members.is_empty(): return false
		for i in members:
			if not Units.whole(i,0,stations-1) or int(i) in fed: return false
			fed.append(int(i))
	var minute: int=int(state.minute)
	var ids: Dictionary={}
	for outage in data.outages:
		if not outage is Dictionary or not Units.whole(outage.get("id"),1,int(data.next)-1) or ids.has(outage.id) or outage.get("state") not in STATES: return false
		ids[outage.id]=true
		if not data.circuits.has(outage.get("circuit")) or not outage.get("stations") is Array or outage.stations.size()!=data.circuits[outage.circuit].size(): return false
		if not outage.stations.all(func(i): return Units.whole(i,0,stations-1)) or str(outage.stations)!=str(data.circuits[outage.circuit]): return false
		if not Units.whole(outage.get("start"),0,2147483647) or not Units.whole(outage.get("end"),int(outage.start)+1,2147483647): return false
		if not Units.whole(outage.get("lost"),0,2147483647) or not outage.get("steps") is Dictionary or not Units.whole(outage.get("energise_from"),-1,minute): return false
		if not outage.steps.keys().all(func(k): return k in STEPS and Units.whole(outage.steps[k],0,minute)) or outage.has("restored")!=(outage.state=="restored"): return false
		if outage.has("restored") and not Units.whole(outage.restored,0,minute): return false
		var value: int=hold_value(int(outage.id))
		var holding: Array=outage.stations.filter(func(i): return int(state.stations[int(i)].get("holds",{}).get("utility",-1))==value)
		var must_hold: bool=outage.state=="out" or (outage.state=="restart" and int(outage.energise_from)<0)
		if must_hold and holding.size()!=outage.stations.size(): return false
		if outage.state in ["scheduled","restored"] and not holding.is_empty(): return false
		for i in stations: # no machine outside the circuit may carry this outage's hold
			if int(state.stations[i].get("holds",{}).get("utility",-1))==value and not i in outage.stations.map(func(j): return int(j)): return false
	return true

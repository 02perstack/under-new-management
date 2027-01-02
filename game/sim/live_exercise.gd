extends RefCounted
## #1569 and #1584: what an instructor does to a running exercise, kept with the shift so that a saved game and the Ghost meet the same.
## faults: planned by the instructor, one of FAULTS each. A fault uses a disruption the simulation already has and its ordinary words,
## so the team meets it as bad luck until `shown` (the review). One that cannot happen yet, such as a late delivery while nothing is on
## the road, waits until it can.
## orders: the standing instructions of INSTRUCTIONS that the team gave. hands_off: the times without controls. `given` is what the crew
## had been told when it began and what came of it; `seen` is the trouble of that time, by the exceptions of the daily meeting.

const Units=preload("res://game/sim/units.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Outage=preload("res://game/sim/utility_interruption.gd")
const KEY="live_exercise"
## What a fault is aimed at, its usual size and what the size counts.
const FAULTS={
	"machine":{"target":"step","size":0,"of":""},
	"power":{"target":"","size":15,"of":"minutes"},
	"count":{"target":"material","size":3,"of":"units"},
	"late":{"target":"","size":45,"of":"minutes"},
	"away":{"target":"person","size":60,"of":"minutes"},
}
const MAX_FAULTS=8
const MAX_SIZE=240
const MAX_WINDOWS=8
## What a team can tell its crew to do alone: the trouble it answers and the delegated action, which keeps its lead, limit and audit.
const INSTRUCTIONS={
	"repair":{"answers":"breakdown","role":"floor","action":"service"},
	"service":{"answers":"service_due","role":"floor","action":"service"},
	"buy":{"answers":"material","role":"dock","action":"purchase"},
}
const LOOK=5
const RETRY=15 ## minutes before a refused instruction is tried again
const MOST_SEEN=400 ## kinds of trouble that one window writes down
const MISSED_AFTER=10 ## minutes trouble may last before an instruction counts as missing

static func data(state: Dictionary) -> Dictionary:
	return state.get(KEY,{})

static func ensure(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]={"faults":[],"shown":false,"orders":[],"hands_off":[]}
	return model.s[KEY]

# ---------------------------------------------------------------- faults (#1569)

## The things a fault of this kind can be aimed at on this floor: [[number, name]].
static func targets(model, fault: String) -> Array:
	match FAULTS[fault].target:
		"step":
			var kinds: Dictionary={}
			for station in model.s.stations: kinds[int(station.kind)]=true
			return kinds.keys().map(func(kind): return [kind,model.TYPES[kind]])
		"material": return range(model.MATERIALS.size()).map(func(kind): return [kind,model.MATERIALS[kind]])
		"person": return range(model.s.workers.size()).filter(func(index): return not model.s.workers[index].has("departed")).map(func(index): return [index,str(model.s.workers[index].name)])
	return []

## The faults this floor can have.
static func possible(model) -> Array:
	return FAULTS.keys().filter(func(fault): return (fault=="away" or model.s.has("supply") and (fault!="power" or not model.s.stations.is_empty())) and (FAULTS[fault].target.is_empty() or not targets(model,fault).is_empty()))

## Plans one fault for this many minutes from now. "" when it is planned, else why not.
static func plan(model, fault: String, target: int, after: int, size: int) -> String:
	if fault not in possible(model): return "This floor cannot have that fault."
	if not FAULTS[fault].target.is_empty() and not targets(model,fault).any(func(row): return row[0]==target): return "Choose what the fault hits."
	if after<1 or after>model.MINUTES_PER_DAY: return "A fault arrives 1 to 1,440 minutes from now."
	if not FAULTS[fault].of.is_empty() and (size<1 or size>MAX_SIZE): return "Choose a size from 1 to 240."
	var live: Dictionary=ensure(model)
	if live.faults.size()>=MAX_FAULTS: return "An exercise has at most 8 planned faults."
	live.faults.append({"fault":fault,"target":target if not FAULTS[fault].target.is_empty() else -1,"at":int(model.s.minute)+after,"size":size if not FAULTS[fault].of.is_empty() else 0,"fired":-1,"text":""})
	live.faults.sort_custom(func(a,b): return int(a.at)<int(b.at))
	return ""

## Takes back a fault that has not arrived yet.
static func withdraw(model, index: int) -> void:
	var faults: Array=data(model.s).get("faults",[])
	if index>=0 and index<faults.size() and int(faults[index].fired)<0: faults.remove_at(index)

## The place of the same fault in another run of this shift, or -1: the Ghost cannot get one that hits a person the team hired.
static func twin(state: Dictionary, row: Dictionary) -> int:
	return data(state).get("faults",[]).find_custom(func(other): return ["fault","target","at","size"].all(func(part): return other[part]==row[part]))

## The machine of this step that has worked most and still runs, or -1: a fault should be felt.
static func victim(model, kind: int) -> int:
	var found: int=-1
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		if int(station.kind)!=kind or station.get("broken",false) or int(station.get("service_left",0))>0: continue
		if found<0 or int(station.worked)>int(model.s.stations[found].worked): found=index
	return found

## A planned breakdown that this machine should show as its batch ends, as a worn-out machine does; {} without one.
static func breakdown(model, index: int) -> Dictionary:
	for row in data(model.s).get("faults",[]):
		if row.fault=="machine" and int(row.fired)<0 and int(row.at)<=int(model.s.minute) and victim(model,int(row.target))==index: return row
	return {}

static func mark(model, row: Dictionary, station: int=-1) -> void:
	row.fired=int(model.s.minute)
	var last: Dictionary=model.s.event_history.back()
	row.text=str(last.text)
	row.event=int(last.id)
	if station>=0: row.cell=model.s.stations[station].cell.duplicate()

static func fire(model, row: Dictionary) -> void:
	match row.fault:
		"machine":
			var index: int=victim(model,int(row.target))
			if index<0 or int(model.s.stations[index].busy)>=0: return # it breaks as this batch ends
			model.fail_station(index)
			mark(model,row,index)
		"power":
			var power: Dictionary=Outage.section(model)
			if power.circuits.is_empty(): Outage.define_circuit(model,"Main supply",range(model.s.stations.size()))
			for circuit in power.circuits:
				var cut: Dictionary=Outage.schedule(model,circuit,int(model.s.minute),int(row.size),false)
				if not cut.ok: continue
				row.outage=int(cut.id)
				Outage.advance(model)
				mark(model,row)
				return
		"count": count_short(model,row)
		"late":
			if model.s.supply.incoming.is_empty(): return
			for delivery in model.s.supply.incoming: delivery.arrival=int(delivery.arrival)+int(row.size)
			model.log_event("The supplier calls: what is on the road comes %d minutes later." % int(row.size))
			mark(model,row)
		"away":
			var worker: Dictionary=model.s.workers[int(row.target)]
			if not model.within_worker_calendar(worker): return
			var windows: Array=worker.get_or_add("incident_absences",[])
			windows.append([int(model.s.minute),int(model.s.minute)+int(row.size)])
			windows.sort_custom(func(a,b): return a[0]<b[0])
			model.log_event("%s feels ill and leaves the floor for %d minutes." % [worker.name,int(row.size)])
			mark(model,row)

## The shelf holds less than the record says. The missing units are written off as scrap, so every stock rule still adds up.
static func count_short(model, row: Dictionary) -> void:
	var kind: int=int(row.target)
	var moving: int=int(model.s.supply.get("warehouse",{}).get("move",{}).get("lot",-1))
	var before: int=int(model.s.supply.stock[kind])
	var left: int=int(row.size)
	for lot in model.s.supply.get("lots",[]):
		if left==0: break
		if int(lot.kind)!=kind or lot.get("held",false) or int(lot.id)==moving or int(lot.remaining)==0: continue
		var gone: int=mini(left,int(lot.remaining))
		model.write_off_lot_value(lot,int(lot.get("value_cents",0))*gone/int(lot.remaining))
		lot.remaining=int(lot.remaining)-gone
		lot.scrapped=int(lot.get("scrapped",0))+gone
		model.s.supply.stock[kind]=int(model.s.supply.stock[kind])-gone
		left-=gone
	if int(model.s.supply.stock[kind])==before: return # nothing on the shelf to be wrong about
	model.log_event("Count of %s: %d on the shelf, the record said %d." % [model.MATERIALS[kind],int(model.s.supply.stock[kind]),before])
	mark(model,row)

## Whether the machine runs again, or the power is back.
static func recovered(model, row: Dictionary) -> bool:
	if row.fault=="power": return Outage.find(model,int(row.outage)).get("state","restored")=="restored"
	return not model.s.stations.any(func(station): return station.cell==row.cell and station.get("broken",false))

static func show_team(state: Dictionary) -> void:
	if state.has(KEY): state[KEY].shown=true

## The faults for the review; none before the instructor shows them.
static func revealed(state: Dictionary) -> Array:
	return data(state).get("faults",[]) if data(state).get("shown",false) else []

# ---------------------------------------------------------------- without controls (#1584)

static func locked(state: Dictionary) -> bool:
	var windows: Array=data(state).get("hands_off",[])
	return not windows.is_empty() and int(state.minute)<int(windows[-1].until)

## Gives or takes back one standing instruction of INSTRUCTIONS, before the controls go.
static func instruct(model, id: String, on: bool) -> void:
	var live: Dictionary=ensure(model)
	live.orders.erase(id)
	if on and INSTRUCTIONS.has(id): live.orders.append(id)

## What the crew has been told at this moment: the standing instructions, and the materials that a stock rule buys.
static func instructions(model) -> Array:
	var rows: Array=data(model.s).get("orders",[]).map(func(id): return {"kind":"order","id":id,"times":0,"note":""})
	var rules: Dictionary=model.s.get(Delegation.KEY,{}).get("rules",{})
	for kind in rules:
		if rules[kind].on: rows.append({"kind":"rule","id":str(kind),"times":0,"note":""})
	return rows

## Takes the controls away for this many minutes of the shift.
static func lock(model, minutes: int) -> String:
	if model.shift_ended(): return "Start a shift first."
	if minutes<LOOK or minutes>MAX_SIZE: return "The controls can be locked for 5 to 240 minutes of the shift."
	if locked(model.s): return "The controls are locked already."
	var windows: Array=ensure(model).hands_off
	if windows.size()>=MAX_WINDOWS: return "The controls were locked eight times in this game already."
	windows.append({"from":int(model.s.minute),"until":int(model.s.minute)+minutes,"given":instructions(model),"seen":{}})
	return ""

static func unlock(model) -> void:
	if locked(model.s): model.s[KEY].hands_off[-1].until=int(model.s.minute)

## Every LOOK minutes the crew does what it was told, in the name of the lead who may, and trouble that is there is written down.
static func look(model, window: Dictionary) -> void:
	var dark: Array=model.s.get(Outage.KEY,{}).get("outages",[]).filter(func(outage): return outage.state in ["out","restart"]).map(func(outage): return {"kind":"power","ref":"outage:%d" % int(outage.id),"condition":"Power loss %d: %s lost power." % [int(outage.id),outage.circuit]})
	for item in Daily.meeting(model).items+dark: # the daily meeting does not list a power failure
		var target: int=str(item.ref).get_slice(":",1).to_int()
		if item.kind=="material":
			target=model.material_kind(model.s.jobs[target])
			if Delegation.incoming(model,target)>0: continue # it is on its way
		var key: String="%s|%s" % [item.kind,item.ref]
		if not window.seen.has(key) and window.seen.size()>=MOST_SEEN: continue
		if not window.seen.has(key): window.seen[key]={"kind":item.kind,"text":str(item.condition).left(300),"first":int(model.s.minute),"last":0}
		var seen: Dictionary=window.seen[key]
		seen.last=int(model.s.minute)
		for row in window.given:
			if row.kind=="order" and INSTRUCTIONS[row.id].answers==item.kind and int(model.s.minute)>=int(seen.get("again",0)): carry_out(model,row,seen,target)

static func carry_out(model, row: Dictionary, seen: Dictionary, target: int) -> void:
	if row.id=="service" and not model.station_available(model.s.stations[target]):
		row.note="Wait until the station is idle." # asked again at the next look
		seen.wait=row.note
		return
	var part: bool=row.id=="repair" and int(model.s.supply.get("spares",0))==0
	if part and int(model.s.supply.get("spare_due",0))>0:
		row.note="A spare part is already on order." # repaired once it is here
		seen.wait=row.note
		return
	var done: Dictionary=Delegation.act(model,INSTRUCTIONS[row.id].role,"spare_part" if part else INSTRUCTIONS[row.id].action,target)
	if done.ok and part: row.note="A spare part is already on order."
	elif done.ok: row.times=int(row.times)+1
	else:
		row.note=str(done.record.reason)
		seen.again=int(model.s.minute)+RETRY
	if done.ok and not part: seen.erase("wait")
	else: seen.wait=row.note

## What came of the instructions in this window. {"rows": what was told, with "result" worked | refused | unused, "missing": trouble that
## lasted and that nobody had been told to answer}.
static func review(model, window: Dictionary) -> Dictionary:
	var told: Array=window.given.map(func(row): return INSTRUCTIONS[row.id].answers if row.kind=="order" else "")
	var rows: Array=[]
	var end: int=mini(int(window.until),int(model.s.minute))
	var last_look: int=end-(end-int(window.from))%LOOK
	for given in window.given:
		var row: Dictionary=given.duplicate()
		if row.kind=="rule":
			for firing in model.s.get(Delegation.KEY,{}).get("rules",{}).get(row.id,{}).get("firings",[]):
				if int(firing.minute)<int(window.from) or int(firing.minute)>int(window.until): continue
				if firing.result=="ordered": row.times+=1
				else: row.note=str(firing.note)
		else: # one machine repaired does not answer for another that still waits (#1584)
			for seen in window.seen.values(): if seen.kind==INSTRUCTIONS[row.id].answers and seen.has("wait") and int(seen.last)>=last_look: row.waiting=seen.wait
		if row.has("waiting"): row.note=row.waiting
		row.result="refused" if row.has("waiting") else "worked" if int(row.times)>0 else "refused" if not str(row.note).is_empty() else "unused"
		rows.append(row)
	var missing: Array=window.seen.values().filter(func(seen): return int(seen.last)-int(seen.first)>=MISSED_AFTER and not seen.kind in told)
	missing.sort_custom(func(a,b): return int(a.first)<int(b.first))
	return {"rows":rows,"missing":missing}

# ---------------------------------------------------------------- every minute, and saves

static func advance(model) -> void:
	var live: Dictionary=model.s[KEY]
	for row in live.faults:
		if int(row.fired)<0 and int(row.at)<=int(model.s.minute): fire(model,row)
		if int(row.fired)>=0 and row.fault in ["machine","power"] and not row.has("over") and recovered(model,row): row.over=int(model.s.minute)
	if not live.hands_off.is_empty():
		var window: Dictionary=live.hands_off[-1]
		if int(model.s.minute)<=int(window.until) and (int(model.s.minute)-int(window.from))%LOOK==0: look(model,window)

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var live=state[KEY]
	if not live is Dictionary or not live.get("faults") is Array or not live.get("hands_off") is Array or not live.get("shown") is bool or live.size()!=4: return false
	if not live.get("orders") is Array or live.orders.size()>INSTRUCTIONS.size() or not live.orders.all(func(id): return id is String and INSTRUCTIONS.has(id)): return false
	return live.faults.size()<=MAX_FAULTS and live.faults.all(func(row): return valid_fault(row,int(state.minute)) and on_floor(state,row)) and live.hands_off.size()<=MAX_WINDOWS and live.hands_off.all(func(row): return valid_window(row,state))

static func valid_fault(row, minute: int) -> bool:
	if not row is Dictionary or not FAULTS.has(row.get("fault")) or not Units.whole(row.get("at"),0,2147483647) or not Units.whole(row.get("target"),-1,1000) or not Units.whole(row.get("size"),0,MAX_SIZE): return false
	if not Units.whole(row.get("fired"),-1,minute) or not row.get("text") is String or row.text.length()>1000 or (row.has("over") and not Units.whole(row.over,int(row.fired),minute)): return false
	if int(row.fired)<0: return true
	if row.fault=="machine": return row.get("cell") is Array and row.cell.size()==2 and row.cell.all(func(part): return Units.whole(part,0,1000))
	return row.fault!="power" or Units.whole(row.get("outage"),1,100000)

## Whether the person or the material that a fault is aimed at exists in this save. Once it has arrived it keeps only its text.
static func on_floor(state: Dictionary, row: Dictionary) -> bool:
	match FAULTS[row.fault].target:
		"person": return int(row.fired)>=0 or int(row.target)>=0 and int(row.target)<state.workers.size()
		"material": return int(row.target)>=0 and int(row.target)<state.get("supply",{}).get("stock",[]).size()
	return state.has("supply")

static func valid_window(row, state: Dictionary) -> bool:
	if not row is Dictionary or not Units.whole(row.get("from"),0,int(state.minute)) or not Units.whole(row.get("until"),int(row.from),2147483647) or not row.get("given") is Array or not row.get("seen") is Dictionary: return false
	if row.given.size()>40 or not row.given.all(func(given): return given is Dictionary and given.get("id") is String and (given.get("kind")=="rule" or (given.get("kind")=="order" and INSTRUCTIONS.has(given.id))) \
		and Units.whole(given.get("times"),0,1000) and given.get("note") is String and given.note.length()<=400): return false
	return row.seen.size()<=MOST_SEEN and row.seen.values().all(func(seen): return seen is Dictionary and seen.get("kind") in Daily.KINDS+["power"] and seen.get("text") is String and Units.whole(seen.get("first"),0,int(state.minute)) and Units.whole(seen.get("last"),0,int(state.minute)) and Units.whole(seen.get("again",0),0,2147483647) and seen.get("wait","") is String and str(seen.get("wait","")).length()<=400)

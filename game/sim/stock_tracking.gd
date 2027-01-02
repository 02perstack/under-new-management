extends RefCounted
## #1295 (ACC-3580): scanning against paper counts, one zone at a time. It only times and misreads counts;
## stock stays in the inventory ledger's lots. ledger.tracking = {zone: {scanning, total, counts [{minute, method, minutes, difference}]}}.
## A count by scanner needs a trained person on site, so an untrained shift counts on paper.

const Ledger=preload("res://game/sim/inventory_policy.gd")
const Draws=preload("res://game/sim/draws.gd")
const Units=preload("res://game/sim/units.gd")
const Chances=preload("res://game/sim/chances.gd")
const Practice=preload("res://game/sim/supervised_practice.gd")
const COST=240
const TRAIN_MINUTES=30
const TRAIN_KIND=-3
const PAPER_ERROR=0.35
const SCAN_ERROR=0.02
const MAX_COUNTS=24

static func record(model, zone_id: String) -> Dictionary:
	return model.s.get(Ledger.KEY,{}).get("tracking",{}).get(zone_id,{})

## Starts timing paper counts in one zone, the "before" of the comparison.
static func compare(model, zone_id: String) -> String:
	var ledger: Dictionary=model.s.get(Ledger.KEY,{})
	if Ledger.zone(ledger,zone_id).is_empty(): return "Choose a zone on this site."
	if record(model,zone_id).is_empty():
		if not ledger.has("tracking"): ledger.tracking={}
		ledger.tracking[zone_id]={"scanning":false,"total":0,"counts":[]}
	return ""

static func adopt(model, zone_id: String) -> String:
	var entry: Dictionary=record(model,zone_id)
	if entry.is_empty(): return "Time the paper counts in this zone first."
	if entry.scanning: return "This zone already scans."
	if model.s.cash<COST: return "Not enough cash for a scanner."
	model.spend(COST,"site_items")
	entry.scanning=true
	return ""

static func train(model, index: int) -> String:
	if index<0 or index>=model.s.workers.size() or model.s.workers[index].has("departed"): return "Choose a person on this site."
	var worker: Dictionary=model.s.workers[index]
	if worker.get("scan_trained",false): return "This person can already scan."
	if model.shift_ended() or Practice.is_active(worker) or not Practice.available(model,worker): return "Choose an available person during an open shift."
	worker.training=TRAIN_MINUTES
	worker.train_kind=TRAIN_KIND
	worker.task="Training"
	Chances.mark(model,worker,"training")
	return ""

## The trained person on site who would do a scan count now, or -1.
static func scanner(model) -> int:
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if worker.get("scan_trained",false) and not worker.has("departed") and model.delegation_available(worker): return index
	return -1

## One count through the zone's method. `counted` is what is on the shelf; the method may record it wrongly.
static func count(model, zone_id: String, key: String, counted: int) -> Dictionary:
	var ledger: Dictionary=model.s.get(Ledger.KEY,{})
	var entry: Dictionary=record(model,zone_id)
	if entry.is_empty(): return Ledger.cycle_count(ledger,zone_id,key,counted,int(model.s.minute))
	var method: String="scan" if entry.scanning and scanner(model)>=0 else "paper"
	var seed_value: int=int(model.s.get("class_seed",1))
	var draw_key: String=zone_id+"/"+key
	var index: int=int(entry.total)
	var recorded: int=counted
	if Draws.chance(SCAN_ERROR if method=="scan" else PAPER_ERROR,seed_value,"stock count error",draw_key,index):
		var size: int=1+int(Draws.unit(seed_value,"stock count size",draw_key,index)*maxi(1,counted/20))
		recorded=maxi(0,counted+(size if Draws.chance(0.5,seed_value,"stock count sign",draw_key,index) else -size))
	var result: Dictionary=Ledger.cycle_count(ledger,zone_id,key,recorded,int(model.s.minute))
	if result.has("error"): return result
	var minutes: int=2+ceili(counted/20.0) if method=="scan" else 4+ceili(counted/5.0)
	entry.total=index+1
	entry.counts.append({"minute":int(model.s.minute),"method":method,"minutes":minutes,"difference":absi(int(result.discrepancy))})
	if entry.counts.size()>MAX_COUNTS: entry.counts.pop_front()
	result.method=method
	result.minutes=minutes
	return result

## {paper: {counts, minutes (average), difference (units)}, scan: {...}} for the kept counts in one zone.
static func summary(model, zone_id: String) -> Dictionary:
	var rows: Dictionary={"paper":{"counts":0,"minutes":0.0,"difference":0},"scan":{"counts":0,"minutes":0.0,"difference":0}}
	for entry in record(model,zone_id).get("counts",[]):
		var row: Dictionary=rows[entry.method]
		row.counts+=1
		row.minutes+=float(entry.minutes)
		row.difference+=int(entry.difference)
	for row in rows.values():
		if row.counts>0: row.minutes/=row.counts
	return rows

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.get(Ledger.KEY) is Dictionary or not state[Ledger.KEY].has("tracking"): return true
	var tracking=state[Ledger.KEY].tracking
	if not tracking is Dictionary: return false
	for zone_id in tracking:
		var entry=tracking[zone_id]
		if Ledger.zone(state[Ledger.KEY],str(zone_id)).is_empty() or not entry is Dictionary or not entry.get("scanning") is bool \
			or not Units.whole(entry.get("total"),0,2147483647) or not entry.get("counts") is Array or entry.counts.size()>MAX_COUNTS: return false
		for row in entry.counts:
			if not row is Dictionary or row.get("method") not in ["paper","scan"] or not Units.whole(row.get("minute"),0,int(state.minute)) \
				or not Units.whole(row.get("minutes"),0,100000) or not Units.whole(row.get("difference"),0,Ledger.MAX_COUNT): return false
	return true

extends RefCounted
## #1280 (ACC-3541): cost of quality as prevention, appraisal, internal and external failure. Nothing here posts
## money: every row reads one existing record, and each record feeds one row only, so nothing is counted twice.
## Inspection and rework rows price minutes already paid as wages. A period runs until the manager closes it.

const Ledger=preload("res://game/sim/ledger.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="quality_costs"
const CLASSES=["prevention","appraisal","internal","external"]
const NAMES={"prevention":"Prevention","appraisal":"Appraisal","internal":"Internal failure","external":"External failure"}
const MAX_PERIODS=100
# shortcut: the audit log drops its oldest closed audit past 100, taking its minutes with it, as with NCRs below.

## Every costed record since the start: {class, bar, text, values, cents}. `bar` is the kind of record, short enough to stand under a bar.
static func rows(model) -> Array:
	var found: Array=[]
	var add: Callable=func(kind: String, bar: String, text: String, values: Array, cents: int):
		if cents!=0: found.append({"class":kind,"bar":bar,"text":text,"values":values,"cents":cents})
	var s: Dictionary=model.s
	add.call("prevention","Devices","Mistake-proofing devices",[],int(s.get("poka_yoke",{}).get("ledger",{}).get("device_cost",0))*100)
	var gates: Dictionary=s.get("quality_gates",{})
	for gate_id in gates.get("inspection",{}):
		var row: Dictionary=gates.inspection[gate_id]
		add.call("appraisal","Inspection","Inspection at gate %s: %d check(s), %d min",[gate_id,int(row.checks),int(row.minutes)],int(row.cents))
	for record in s.get("process_audit",{}).get("audits",[]):
		add.call("appraisal","Audits","Process audit %d at minute %d",[int(record.id),int(record.minute)],int(record.cents))
	for entry in s.get(Ledger.KEY,{}).get("entries",[]):
		var cents: int=int(entry.lines[0].debit_cents)
		if entry.kind=="buy" and str(entry.ref).begins_with("calibration:"):
			add.call("appraisal","Calibration","Gauge calibration at minute %d",[int(entry.minute)],cents)
		elif entry.kind=="scrap":
			add.call("internal","Scrap","Order %02d batch written off at minute %d",[int(str(entry.ref).get_slice(":",1))+1,int(entry.minute)],cents)
	add.call("internal","Rework","Rework labour on the floor: %d min",[int(model.quality_metrics().rework_minutes)],int(s.get("quality",{}).get("rework_cents",0)))
	# shortcut: the NCR log drops its oldest closed record past 32, taking its sorting loss with it; keep a counter if a run gets there.
	for ncr in gates.get("ncrs",[]):
		for entry in ncr.dispositions:
			if entry.kind=="sort": add.call("internal","Sorting","Order %02d sorted: price given up on scrapped pieces",[int(entry.order)+1],int(entry.cost)*100)
	for job in s.jobs:
		if job.has("returned_at"): add.call("external","Returns","Order %02d returned by the customer",[int(job.id)+1],int(job.price)*100)
		if job.has("replaces"): add.call("external","Replacements","Order %02d replaced at no charge",[int(job.replaces)+1],int(job.get("cost_cents",0)))
	for case in s.get("outbound",{}).get("returns",[]):
		if case.resolution.get("kind","")=="credit": add.call("external","Customer credits","Return %s credited",[case.id],int(case.resolution.amount)*100)
	return found

static func totals(model) -> Dictionary:
	var result: Dictionary={}
	for kind in CLASSES: result[kind]=0
	for row in rows(model): result[row.class]+=int(row.cents)
	return result

## Lesson DA1 on the player's own records: one bar for each kind of record, dearest first, with the running share in per cent.
static func pareto(model) -> Array:
	var bars: Dictionary={}
	var total: int=0
	for row in rows(model):
		if not bars.has(row.bar): bars[row.bar]={"name":row.bar,"class":row.class,"cents":0}
		bars[row.bar].cents+=int(row.cents)
		total+=int(row.cents)
	var found: Array=bars.values()
	found.sort_custom(func(a,b): return a.cents>b.cents or (a.cents==b.cents and a.name<b.name))
	var running: int=0
	for bar in found:
		running+=int(bar.cents)
		bar.share=100.0*running/total
	return found

static func closed(model) -> Array:
	return model.s.get(KEY,{}).get("closed",[])

## Cents per class between two closes; `back` 0 is the open period, 1 the last closed one.
static func period(model, back: int=0) -> Dictionary:
	var marks: Array=closed(model)
	var end: Dictionary=totals(model) if back==0 else marks[-back].totals
	var start: Dictionary=marks[-back-1].totals if marks.size()>back else {}
	var result: Dictionary={}
	for kind in CLASSES: result[kind]=int(end[kind])-int(start.get(kind,0))
	return result

static func close_period(model) -> String:
	var marks: Array=model.s.get(KEY,{}).get("closed",[])
	if marks.size()>=MAX_PERIODS: return "The cost period log is full."
	if not marks.is_empty() and int(marks[-1].minute)==int(model.s.minute): return "This period has only just started."
	marks.append({"minute":int(model.s.minute),"totals":totals(model)})
	model.s[KEY]={"closed":marks}
	return "Quality cost period %d closed." % marks.size()

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or book.size()!=1 or not book.get("closed") is Array or book.closed.size()>MAX_PERIODS: return false
	for mark in book.closed:
		if not mark is Dictionary or mark.size()!=2 or not Units.whole(mark.get("minute"),0,int(state.minute)) or not mark.get("totals") is Dictionary or mark.totals.size()!=CLASSES.size(): return false
		for kind in CLASSES:
			if not Units.whole(mark.totals.get(kind),-Ledger.MAX_CENTS,Ledger.MAX_CENTS): return false
	return true

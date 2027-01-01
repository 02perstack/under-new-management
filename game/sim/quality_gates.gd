extends RefCounted
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
## In-process and final inspection gates (MF-015, HF-27; ACC-275, ACC-276). Model only, in
## the optional state.quality_gates section; absent means no cost and old saves behave as before.
##
## A gate sits in front of a stage. Every `every`-th order to reach that stage is sampled and waits
## (job.gate_due) until a qualified tester records a result with a gauge in calibration. A failed test
## opens a nonconformance (NCR) that follows the order's material genealogy to every order and every
## unissued unit made from the same lots. Containment either keeps only the failed order or holds the
## linked lots (stock and orders stop together through the existing lot hold). Each affected order gets
## an authorised disposition (rework, scrap or use as is) that records cost and capacity and keeps the
## lot allocations. The NCR also records the correction and a prevention step that is verified on a
## later shift against the tests at that gate since the change.

const Receipt=preload("res://game/sim/receiving.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Units=preload("res://game/sim/units.gd")
const Draws=preload("res://game/sim/draws.gd")
const SectorFloor=preload("res://game/sim/environment_pack.gd")
const ControlPlan=preload("res://game/sim/control_plan.gd")
const ProcessAudit=preload("res://game/sim/process_audit.gd")
const KEY="quality_gates"
const MAX_GATES=6
const MAX_GAUGES=6
const MAX_TESTS=200
const MAX_NCRS=32
const CALIBRATION_COST=80
const DISPOSITIONS=["rework","scrap","use_as_is","sort"]
const SCOPES=["order","lots"]
## #1297 (ACC-3582): an automatic check on a gate. It needs its own calibration and sometimes holds a good batch.
const AUTO_COST=600
const AUTO_INTERVAL=480
const AUTO_MINUTES=1
const AUTO_FALSE_REJECT=0.08
const AUTO_GAUGE="Automatic check"

static func configure(model, spec) -> String:
	if not spec is Dictionary: return "Quality gates need gates and gauges."
	var gauges=spec.get("gauges",[])
	var gates=spec.get("gates",[])
	if not gauges is Array or gauges.is_empty() or gauges.size()>MAX_GAUGES: return "Give 1 to %d gauges." % MAX_GAUGES
	if not gates is Array or gates.is_empty() or gates.size()>MAX_GATES: return "Give 1 to %d gates." % MAX_GATES
	var book: Dictionary={"gates":[],"gauges":[],"counts":{},"tests":[],"ncrs":[],"next_test":1,"next_ncr":1}
	var names: Array=[]
	for gauge_row in gauges:
		if not gauge_row is Dictionary or not Safety.note_ok(gauge_row.get("name")) or gauge_row.name.length()>40 or gauge_row.name in names: return "Each gauge needs a distinct name."
		if not Units.whole(gauge_row.get("interval"),1,100000) or not Units.whole(gauge_row.get("calibrated_at",0),0,int(model.s.minute)): return "Each gauge needs a calibration interval in minutes."
		names.append(gauge_row.name)
		book.gauges.append({"name":gauge_row.name.strip_edges(),"interval":int(gauge_row.interval),"calibrated_at":int(gauge_row.get("calibrated_at",0))})
	var ids: Array=[]
	for gate_row in gates:
		if not gate_row is Dictionary or not Safety.note_ok(gate_row.get("id")) or gate_row.id.length()>12 or gate_row.id in ids: return "Each gate needs a short distinct id."
		if not Safety.note_ok(gate_row.get("name")) or gate_row.name.length()>60: return "Each gate needs a name."
		if not Units.whole(gate_row.get("stage"),1,model.TYPES.size()-1): return "A gate sits before a stage from 1 to %d." % (model.TYPES.size()-1)
		if not Units.whole(gate_row.get("every"),1,50) or gate_row.get("gauge") not in names: return "Each gate samples every 1 to 50 orders with a named gauge."
		ids.append(gate_row.id)
		book.gates.append({"id":gate_row.id,"name":gate_row.name.strip_edges(),"stage":int(gate_row.stage),"every":int(gate_row.every),"gauge":gate_row.gauge})
		book.counts[gate_row.id]=0
	if spec.has("environment"):
		var parsed: Dictionary=SectorFloor.parse(spec.environment,model.TYPES.size())
		if parsed.has("error"): return parsed.error
		book.environment=parsed.environment
	model.s[KEY]=book
	return ""

static func gate(model, id: String) -> Dictionary:
	for entry in model.s.get(KEY,{}).get("gates",[]):
		if entry.id==id: return entry
	return {}

static func gauge(model, name: String) -> Dictionary:
	for entry in model.s.get(KEY,{}).get("gauges",[]):
		if entry.name==name: return entry
	return {}

static func in_calibration(model, entry: Dictionary) -> bool:
	return int(model.s.minute)<=int(entry.calibrated_at)+int(entry.interval)

static func calibration_lines(model) -> Array:
	return model.s.get(KEY,{}).get("gauges",[]).map(func(entry): return "%s · %s · due at %dm" % [entry.name,
		"in calibration" if in_calibration(model,entry) else "OUT OF CALIBRATION",int(entry.calibrated_at)+int(entry.interval)])

## Hook from finish_station_batch: an order arriving in front of a gated stage may be sampled.
static func on_arrival(model, job: Dictionary) -> void:
	if job.status!="Waiting" or job.has("gate_due"): return
	var book: Dictionary=model.s[KEY]
	if book.has("environment"): SectorFloor.on_arrival(model,job)
	for entry in book.gates:
		if int(entry.stage)!=int(job.stage): continue
		var count: int=int(book.counts[entry.id])
		book.counts[entry.id]=count+1
		var due: bool=ControlPlan.arrival(model,job,entry,count) if book.get("plans",{}).has(entry.id) else count%int(entry.every)==0
		if not due and not book.get("spc",{}).has(entry.id): continue
		job.gate_due=entry.id
		job.gate_at=int(model.s.minute)
		job.erase("auto_checked")
		model.trace_order(job,"Sampled at %s. Waits for a test before %s." % [entry.name,model.TYPES[int(entry.stage)]])
		return

static func can_test(model, worker: int) -> bool:
	if not Safety.present(model,worker): return false
	var person: Dictionary=model.s.workers[worker]
	return person.get("role","")=="quality" or Catalogue.INSPECTION in person.skills

static func has_authority(model, worker: int, concession: bool=false) -> bool:
	if not Safety.present(model,worker): return false
	for role in (["gm"] if concession else ["quality","gm"]):
		var who: Dictionary=Delegation.acting(model,role)
		if not who.is_empty() and int(who.index)==worker: return true
	if int(model.s.get("business",{}).get("lead",-1))==worker: return true
	return not concession and model.s.workers[worker].get("role","")=="quality"

static func calibrate(model, name: String, by: int) -> String:
	var entry: Dictionary=gauge(model,name)
	if entry.is_empty(): return "Choose a listed gauge."
	if not can_test(model,by): return "A present quality or inspection worker calibrates gauges."
	if float(model.s.cash)<CALIBRATION_COST: return "Calibration needs %s." % model.dollars(CALIBRATION_COST)
	model.spend_to(CALIBRATION_COST,"upkeep","calibration:") # its own posting, so cost of quality can trace it
	if model.s.has("finance") and model.s.finance.has("shift"): model.s.finance.shift.upkeep+=CALIBRATION_COST
	entry.calibrated_at=int(model.s.minute)
	var text: String="%s calibrated by %s. Next due at %dm." % [name,model.s.workers[by].name,int(entry.calibrated_at)+int(entry.interval)]
	model.log_event(text)
	return text

## The manager buys the automatic method for one gate; it starts calibrated.
static func install_auto(model, gate_id: String, by: int) -> String:
	var entry: Dictionary=gate(model,gate_id)
	if entry.is_empty(): return "Choose a listed gate."
	if entry.has("auto"): return "This gate already has an automatic check."
	if not has_authority(model,by): return "Installing an automatic check needs quality authority."
	if float(model.s.cash)<AUTO_COST: return "The automatic check costs %s." % model.dollars(AUTO_COST)
	model.spend(AUTO_COST,"site_items")
	entry.auto={"calibrated_at":int(model.s.minute),"interval":AUTO_INTERVAL}
	var text: String="Automatic check installed at %s." % entry.name
	model.log_event(text)
	return text

static func calibrate_auto(model, gate_id: String, by: int) -> String:
	var entry: Dictionary=gate(model,gate_id)
	if not entry.has("auto"): return "This gate has no automatic check."
	if not can_test(model,by): return "A present quality or inspection worker calibrates gauges."
	if float(model.s.cash)<CALIBRATION_COST: return "Calibration needs %s." % model.dollars(CALIBRATION_COST)
	model.spend(CALIBRATION_COST,"upkeep")
	entry.auto.calibrated_at=int(model.s.minute)
	var text: String="Automatic check at %s calibrated by %s. Next due at %dm." % [entry.name,model.s.workers[by].name,int(model.s.minute)+int(entry.auto.interval)]
	model.log_event(text)
	return text

## Live tick: a calibrated automatic check measures each batch waiting at its gate once. An overdue one leaves it waiting.
static func advance(model) -> void:
	for job in model.s.jobs:
		if not job.has("gate_due") or job.has("ncr") or job.get("auto_checked",false): continue
		var entry: Dictionary=gate(model,job.gate_due)
		if not entry.has("auto") or not in_calibration(model,entry.auto) or int(model.s.minute)<int(job.get("gate_at",0))+AUTO_MINUTES: continue
		var order: int=int(job.id)
		var earlier: int=model.s[KEY].tests.filter(func(test): return int(test.order)==order and test.gate==entry.id).size()
		var held: bool=Draws.chance(AUTO_FALSE_REJECT,int(model.s.get("class_seed",1)),"false reject",entry.id,order*100+earlier)
		var next_test: int=int(model.s[KEY].next_test)
		record_test(model,order,-1,not held,"Automatic measurement: %s." % ("outside limits" if held else "within limits"),true)
		if int(model.s[KEY].next_test)!=next_test: job.auto_checked=true

## HF-27: a setup approval is its own record: who approved the gate's setup, against which calibrated
## gauge, when and on what evidence. A gate can be approved again after a new setup.
static func approve_setup(model, gate_id: String, by: int, evidence: String) -> String:
	var entry: Dictionary=gate(model,gate_id)
	if entry.is_empty(): return "Choose a listed gate."
	if not has_authority(model,by): return "The quality lead or business lead approves a setup."
	var used: Dictionary=gauge(model,entry.gauge)
	if not in_calibration(model,used): return "Calibrate %s before approving the setup." % entry.gauge
	if not Safety.note_ok(evidence): return "Describe the setup evidence."
	var book: Dictionary=model.s[KEY]
	var approvals: Array=book.get("approvals",[])
	if approvals.size()>=MAX_TESTS: return "The approval log is full."
	approvals.append({"gate":gate_id,"by":by,"minute":int(model.s.minute),"gauge":entry.gauge,"evidence":evidence.strip_edges()})
	book.approvals=approvals
	var text: String="Setup at %s approved by %s against %s." % [entry.name,model.s.workers[by].name,entry.gauge]
	model.log_event(text)
	return text

## The latest setup approval of a gate, or {} when its setup has not been approved.
static func setup_approval(model, gate_id: String) -> Dictionary:
	for index in range(model.s.get(KEY,{}).get("approvals",[]).size()-1,-1,-1):
		var record: Dictionary=model.s[KEY].approvals[index]
		if record.gate==gate_id: return record
	return {}

## Orders that share any lot (or a lot split from it) with the failed order.
static func genealogy(model, job: Dictionary) -> Dictionary:
	var lots: Array=[]
	for allocation in job.get("material_lots",[]):
		var lot: Dictionary=model.s.supply.lots[int(allocation.id)]
		var root: int=int(lot.id)
		while model.s.supply.lots[root].has("split_from"): root=int(model.s.supply.lots[root].split_from)
		if root not in lots: lots.append(root)
	var orders: Array=[int(job.id)]
	var stock: int=0
	for lot_id in lots:
		for order in model.orders_for_material_lot(lot_id):
			if order not in orders: orders.append(order)
		for lot in model.s.supply.lots:
			if model.lot_descends_from(int(lot.id),lot_id): stock+=int(lot.remaining)
	orders.sort()
	return {"lots":lots,"orders":orders,"stock_units":stock}

static func record_test(model, order: int, by: int, passed: bool, evidence: String, automatic: bool=false) -> String:
	if order<0 or order>=model.s.jobs.size() or not model.s.jobs[order].has("gate_due"): return "Choose an order waiting at a gate."
	var job: Dictionary=model.s.jobs[order]
	var book: Dictionary=model.s[KEY]
	if job.has("ncr"): return "This order already has an open nonconformance."
	var entry: Dictionary=gate(model,job.gate_due)
	var meter: Dictionary=entry.get("auto",{}).merged({"name":AUTO_GAUGE}) if automatic else gauge(model,entry.gauge)
	if not meter.has("calibrated_at") or not in_calibration(model,meter): return "%s is out of calibration. Calibrate it before testing; results from it are not valid." % meter.name
	if not automatic and not can_test(model,by): return "A present quality or inspection worker records gate tests."
	if not automatic and ProcessAudit.busy(model,by): return "That auditor is still on the last audit."
	if not Safety.note_ok(evidence): return "Record what was measured in 1–160 characters."
	if book.has("environment"):
		if book.environment.batch_record and not SectorFloor.signed(model,order): return "Complete the batch record before the check."
		if not SectorFloor.staged(model,order): return "Pick this order to dispatch before its check."
		var missed: Array=SectorFloor.failures(model,order)
		if not missed.is_empty():
			passed=false
			evidence=("Scripted failure. Made without: "+", ".join(missed)).left(160)
		var batch: Dictionary=SectorFloor.piece_result(model,order)
		if not batch.is_empty():
			# A suspect batch stays held even for the pieces that pass.
			passed=missed.is_empty() and int(batch.failed)==0 and not batch.suspect
			var counts: String="%d of %d pieces passed." % [int(batch.qty)-int(batch.failed),int(batch.qty)]
			if batch.suspect: counts+=" Monitor alarm during this batch: all held."
			evidence=(counts if missed.is_empty() else evidence+". "+counts).left(160)
	if book.get("plans",{}).has(entry.id):
		# A planned gate measures what was made; the button pressed cannot change the part.
		passed=job.get("gate_defect","")!=entry.id
		if not passed: evidence="Measured outside tolerance at the gate."
	var row: Dictionary=book.get_or_add("inspection",{}).get_or_add(entry.id,{"checks":0,"minutes":0,"cents":0})
	row.checks=int(row.checks)+1
	row.minutes=int(row.minutes)+(AUTO_MINUTES if automatic else ControlPlan.CHECK_MINUTES)
	# An automatic check has no tester (by is -1), so no wage is charged for it.
	if not automatic: row.cents=int(row.cents)+roundi(model.worker_wage(model.s.workers[by])*100.0*ControlPlan.CHECK_MINUTES)
	if book.tests.size()>=MAX_TESTS: book.tests.pop_front()
	var test: Dictionary={"id":int(book.next_test),"order":order,"gate":entry.id,"gauge":meter.name,"minute":int(model.s.minute),"by":by,"passed":passed,"evidence":evidence.strip_edges()}
	book.next_test=int(book.next_test)+1
	book.tests.append(test)
	if job.has("gate_at"):
		var method: String="auto" if automatic else "manual"
		var stat: Dictionary=entry.get_or_add("stats",{}).get_or_add(method,{"batches":0,"minutes":0,"holds":0})
		stat.batches=int(stat.batches)+1
		stat.minutes=int(stat.minutes)+maxi(0,int(model.s.minute)-int(job.gate_at))
		stat.holds=int(stat.holds)+int(not passed)
	var text: String="%s %s at %s with %s: %s" % [AUTO_GAUGE if automatic else model.s.workers[by].name,"passed" if passed else "FAILED",entry.name,meter.name,test.evidence]
	model.trace_order(job,text)
	model.log_event("Order %02d %s" % [order+1,text])
	if passed:
		job.erase("gate_due")
		return text
	if not job.has("material_lots") or job.material_lots.is_empty(): return text+" No material genealogy is recorded; hold the order and investigate."
	var closed: int=book.ncrs.find_custom(func(entry): return entry.has("released") and entry.get("verification",{}).get("held",false))
	if book.ncrs.size()>=MAX_NCRS and closed<0: return text+" The nonconformance log is full."
	var trace: Dictionary=genealogy(model,job)
	if trace.orders.size()>64 or trace.lots.size()>64: return text+" The failed lots reach more than 64 orders or lots; too wide for one nonconformance. Hold the order and investigate."
	var ncr: Dictionary={"id":int(book.next_ncr),"test":int(test.id),"order":order,"gate":entry.id,"opened":int(model.s.minute),
		"lots":trace.lots,"orders":trace.orders,"stock_units":trace.stock_units,"dispositions":[]}
	book.next_ncr=int(book.next_ncr)+1
	if book.ncrs.size()>=MAX_NCRS: book.ncrs.remove_at(closed)
	book.ncrs.append(ncr)
	job.ncr=int(ncr.id)
	if book.get("plans",{}).has(entry.id):
		book.plans[entry.id].caught=int(book.plans[entry.id].caught)+1
		book.plans[entry.id].contained_orders=int(book.plans[entry.id].contained_orders)+trace.orders.size()
	var linked: String="NCR %d: lots %s reach %d orders and %d unissued units." % [ncr.id,", ".join(trace.lots.map(func(lot): return str(int(lot)+1))),trace.orders.size(),trace.stock_units]
	model.trace_order(job,linked)
	model.log_event(linked)
	return text+" "+linked

static func find_ncr(model, id: int) -> Dictionary:
	for ncr in model.s.get(KEY,{}).get("ncrs",[]):
		if int(ncr.id)==id: return ncr
	return {}

## Containment choice: keep only the failed order, or hold the linked lots (stock and orders).
static func contain(model, id: int, scope: String, by: int) -> String:
	var ncr: Dictionary=find_ncr(model,id)
	if ncr.is_empty(): return "Choose a recorded nonconformance."
	if ncr.has("containment"): return "Containment is already recorded."
	if scope not in SCOPES: return "Contain the order only or the linked lots."
	if not has_authority(model,by): return "Containment needs the quality lead, general manager, business lead or a quality worker."
	var held: Array=[]
	if scope=="lots":
		for lot in ncr.lots:
			if not model.s.supply.lots[int(lot)].get("held",false):
				model.set_material_lot_hold(int(lot),true)
				held.append(int(lot))
	ncr.containment={"scope":scope,"by":by,"minute":int(model.s.minute),"held":held}
	var text: String="NCR %d contained by %s: %s." % [id,model.s.workers[by].name,
		"the failed order only" if scope=="order" else "%d lots held across %d orders and %d unissued units" % [ncr.lots.size(),ncr.orders.size(),ncr.stock_units]]
	model.log_event(text)
	return text

static func completed_minutes(model, job: Dictionary) -> int:
	var total: int=0
	if job.has("route"):
		for step in range(mini(int(job.get("route_index",0)),job.route.size())): total+=model.DURATIONS[int(job.route[step])]
	else:
		for kind in range(mini(int(job.stage),model.TYPES.size())): total+=model.DURATIONS[kind]
	return total

## An authorised disposition for one affected order. Genealogy is kept on the NCR record.
static func dispose(model, id: int, order: int, kind: String, by: int, note: String) -> String:
	var ncr: Dictionary=find_ncr(model,id)
	if ncr.is_empty() or not ncr.has("containment"): return "Record containment before a disposition."
	if order not in ncr.orders: return "Choose an order linked to this nonconformance."
	if ncr.dispositions.any(func(entry): return int(entry.order)==order): return "This order already has a disposition."
	if kind not in DISPOSITIONS: return "Choose rework, scrap, use as is or sort."
	if not has_authority(model,by,kind=="use_as_is"): return "Use as is needs the general manager or business lead." if kind=="use_as_is" else "Dispositions need quality authority."
	if not Safety.note_ok(note): return "Record the reason in 1–160 characters."
	var job: Dictionary=model.s.jobs[order]
	var allocations: Array=job.get("material_lots",[]).duplicate(true)
	var cost: int=0
	var capacity: int=0
	match kind:
		"rework":
			if job.status not in ["Waiting","Ready to dispatch","Blocked output"] or job.stage<=Catalogue.ASSEMBLY and not job.has("gate_due"): return "Rework an order at a production stopping point."
			capacity=model.DURATIONS[Catalogue.ASSEMBLY]
			cost=roundi(capacity*model.wage_per_minute())
			job.erase("gate_due")
			model.start_rework(job)
			job.reworked=true
		"scrap":
			if ncr.containment.scope!="lots": return "Hold the linked lots before scrapping a batch."
			capacity=completed_minutes(model,job)
			for allocation in allocations: cost+=int(allocation.units)*model.MATERIAL_PRICES[int(model.s.supply.lots[int(allocation.id)].kind)]
			var due=job.get("gate_due")
			job.erase("gate_due")
			var result: String=model.remake_held_batch(order)
			if not result.begins_with("Held batch scrapped"):
				if due!=null: job.gate_due=due
				return result
		"use_as_is":
			job.erase("gate_due")
		"sort":
			if not ncr.has("correction"): return "Record the correction before sorting the batch."
			if int(ncr.order)!=order or not job.has("gate_due"): return "Sort the batch that failed its check."
			var sorted: Dictionary=SectorFloor.sort_batch(model,order)
			if sorted.has("error"): return sorted.error
			cost=int(sorted.cost)
			note="%d released, %d scrapped. %s" % [sorted.good,sorted.scrapped,note.strip_edges()]
			note=note.left(160)
			job.erase("gate_due")
	job.erase("ncr")
	if int(ncr.order)==order or kind=="scrap": job.erase("gate_defect")
	SectorFloor.clear_order(model,order,int(ncr.order)==order)
	ncr.dispositions.append({"order":order,"kind":kind,"by":by,"minute":int(model.s.minute),"cost":cost,"capacity_minutes":capacity,
		"note":note.strip_edges(),"allocations":allocations})
	var text: String="NCR %d: order %02d %s by %s · cost %s · %dm capacity · %s" % [id,order+1,kind.replace("_"," "),model.s.workers[by].name,model.dollars(cost),capacity,note.strip_edges()]
	model.trace_order(job,text)
	model.log_event(text)
	return text

## Lift the lot hold once every linked order has a disposition and the correction is recorded.
static func release_lots(model, id: int, by: int) -> String:
	var ncr: Dictionary=find_ncr(model,id)
	if ncr.is_empty() or not ncr.has("correction"): return "Record the correction before releasing the lots."
	if not ncr.orders.all(func(order): return ncr.dispositions.any(func(entry): return int(entry.order)==int(order))): return "Every linked order needs a disposition first."
	if not has_authority(model,by): return "Releasing lots needs quality authority."
	var released: Array=[]
	for lot in ncr.containment.get("held",[]):
		if model.s.supply.lots[int(lot)].get("held",false) and model.set_material_lot_hold(int(lot),false).contains("released"): released.append(int(lot))
	ncr.released={"by":by,"minute":int(model.s.minute),"lots":released}
	model.log_event("NCR %d: %d lots released by %s." % [id,released.size(),model.s.workers[by].name])
	return "Released %d lots." % released.size()

static func correct(model, id: int, text: String) -> String:
	var ncr: Dictionary=find_ncr(model,id)
	if ncr.is_empty() or not ncr.has("containment"): return "Record containment before the correction."
	return record_correction(model,ncr,"NCR %d" % id,text)

## The corrective-action steps, shared by nonconformances and audit findings (#1281).
static func record_correction(model, record: Dictionary, label: String, text: String) -> String:
	if record.has("correction"): return "The correction is already recorded."
	if not Safety.note_ok(text): return "Describe the correction in 1–160 characters."
	record.correction={"text":text.strip_edges(),"minute":int(model.s.minute)}
	model.log_event("%s correction: %s" % [label,record.correction.text])
	return "Correction recorded."

static func prevent(model, id: int, text: String) -> String:
	var ncr: Dictionary=find_ncr(model,id)
	if ncr.is_empty(): return "Record the correction before prevention."
	return record_prevention(model,ncr,"NCR %d" % id,text)

static func record_prevention(model, record: Dictionary, label: String, text: String) -> String:
	if not record.has("correction"): return "Record the correction before prevention."
	if record.has("prevention"): return "Prevention is already recorded."
	if not Safety.note_ok(text): return "Describe the prevention in 1–160 characters."
	var next_shift: int=maxi(int(model.s.minute)+1,model.shift_start()+model.SHIFT_LENGTH)
	record.prevention={"text":text.strip_edges(),"minute":int(model.s.minute),"review_from":next_shift}
	model.log_event("%s prevention: %s. Check from %dm that it holds." % [label,record.prevention.text,next_shift])
	return "Prevention recorded. Verify it from minute %d." % next_shift

## HF-27: on a later shift, the gate's own tests since the change decide whether prevention held.
static func verify_prevention(model, id: int, by: int) -> String:
	var ncr: Dictionary=find_ncr(model,id)
	if ncr.is_empty() or not ncr.has("prevention"): return "Record prevention before verifying it."
	if ncr.has("verification") and ncr.verification.held: return "Prevention is already verified."
	if int(model.s.minute)<int(ncr.prevention.review_from): return "Verify on a later shift, from minute %d." % int(ncr.prevention.review_from)
	if not has_authority(model,by): return "Verification needs quality authority."
	var since: Array=model.s[KEY].tests.filter(func(test): return test.gate==ncr.gate and int(test.minute)>=int(ncr.prevention.minute) and int(test.id)!=int(ncr.test))
	if since.is_empty(): return "No tests at this gate since the change. Run more orders through the gate first."
	var failed: int=since.filter(func(test): return not test.passed).size()
	ncr.verification={"by":by,"minute":int(model.s.minute),"tests":since.size(),"failures":failed,"held":failed==0}
	var text: String="NCR %d prevention %s: %d tests at the gate since the change, %d failed." % [id,"held" if failed==0 else "did not hold",since.size(),failed]
	model.log_event(text)
	return text

## Effect of a stopped output on promises: each linked order, its due time and whether it is at risk.
static func promise_effect(model, id: int) -> Array:
	var ncr: Dictionary=find_ncr(model,id)
	var rows: Array=[]
	for order in ncr.get("orders",[]):
		var job: Dictionary=model.s.jobs[int(order)]
		var remaining: int=0
		for kind in range(int(job.stage),mini(model.CORE_STAGES,model.TYPES.size())): remaining+=model.DURATIONS[kind]
		var stopped: bool=job.has("gate_due") or not model.held_material_lots(job).is_empty()
		rows.append({"order":int(order),"due":int(job.due),"status":job.status,"stopped":stopped,
			"late":job.status!="Delivered" and int(model.s.minute)+remaining>int(job.due),
			"text":"Order %02d · due %dm · %s%s" % [int(order)+1,int(job.due),"STOPPED" if stopped else job.status,
				" · at risk of missing its promise" if job.status!="Delivered" and int(model.s.minute)+remaining>int(job.due) else ""]})
	return rows

## Statistical process control: a p-chart of the gate's failed fraction. Limits are baseline ± 3 sigma
## for the subgroup size, lower clipped at 0. A count that is not a whole number within n is refused.
static func p_chart(n, defects, baseline: float) -> Dictionary:
	if not Units.whole(n,1,1000000) or not Units.whole(defects,0,int(n)) or baseline<0.0 or baseline>1.0: return {"valid":false}
	var sigma: float=sqrt(baseline*(1.0-baseline)/float(n))
	var p: float=float(defects)/float(n)
	var lower: float=maxf(0.0,baseline-3.0*sigma)
	var upper: float=minf(1.0,baseline+3.0*sigma)
	return {"valid":true,"proportion":p,"lower":lower,"upper":upper,"signal":"above" if p>upper else ("below" if p<lower else "none")}

## SPC practice (#244). References opened: NIST/SEMATECH e-Handbook of Statistical Methods 6.3.2 "What are
## Variables Control Charts?" (itl.nist.gov/div898/handbook/pmc/section3/pmc32.htm): the 3-sigma limit and its
## ~1-in-371 false-alarm rate, and the WECO rules "Any Point Above +3 Sigma" and "8 Consecutive Points on This
## Side of Control Line", which this file implements. The WECO 2-of-3, 4-of-5 and trend rules are not implemented.
## UNVERIFIED: NIST p-chart page (6.3.3.x) was not opened; p-chart limits rest on the independently recomputed fixtures.
const MIN_BASELINE=20 ## tests; fewer give a p-bar too noisy to set limits (ours, not from NIST)
const DEFAULT_SUBGROUP=10 ## tests per subgroup; bounded below by MIN_SUBGROUP and above by MAX_SUBGROUP
const MIN_SUBGROUP=5
const MAX_SUBGROUP=100
const RUN_LENGTH=8 ## WECO: eight consecutive points on one side of the centre line
const MAX_ADJUSTMENTS=50
const RULES=["beyond_3_sigma","run_of_8"]
const BASES=["in_control","signal","uncharted"]

## Subgroup time series: the first `baseline` tests set p-bar; every later full block of `size` consecutive
## tests is one subgroup with its own limits. A partial block waits (pending). A baseline with no failures
## (or all failures) is refused: sigma would be 0 and any later failure would signal, so there is no chart yet.
static func series(tests: Array, baseline: int, size: int) -> Dictionary:
	if baseline<MIN_BASELINE: return {"valid":false,"why":"the baseline needs at least %d measured tests" % MIN_BASELINE}
	if size<MIN_SUBGROUP or size>MAX_SUBGROUP: return {"valid":false,"why":"a subgroup is %d to %d tests" % [MIN_SUBGROUP,MAX_SUBGROUP]}
	if tests.size()<baseline+size: return {"valid":false,"why":"it needs %d measured tests (baseline plus one subgroup); %d so far" % [baseline+size,tests.size()]}
	var base_defects: int=tests.slice(0,baseline).filter(func(test): return not test.passed).size()
	if base_defects==0 or base_defects==baseline: return {"valid":false,"why":"the baseline has %d/%d failures, so there is no spread to set limits from; keep measuring" % [base_defects,baseline]}
	var center: float=float(base_defects)/float(baseline)
	var rest: Array=tests.slice(baseline)
	var points: Array=[]
	var run: int=0
	var side: int=0
	for k in rest.size()/size:
		var d: int=rest.slice(k*size,(k+1)*size).filter(func(test): return not test.passed).size()
		var c: Dictionary=p_chart(size,d,center)
		var now: int=int(signf(c.proportion-center))
		run=(run+1 if now==side else 1) if now!=0 else 0
		side=now
		var rules: Array=[]
		if c.signal!="none": rules.append("beyond_3_sigma")
		if run>=RUN_LENGTH: rules.append("run_of_8")
		points.append({"n":size,"defects":d,"p":c.proportion,"lower":c.lower,"upper":c.upper,"side":now,"rules":rules})
	return {"valid":true,"center":center,"baseline_defects":base_defects,"size":size,"points":points,"pending":rest.size()%size}

static func gate_tests(model, gate_id: String) -> Array:
	return model.s.get(KEY,{}).get("tests",[]).filter(func(test): return test.gate==gate_id)

## #1278: the chart a gate is judged against; the default until someone with authority chooses another.
static func chart_settings(model, gate_id: String) -> Dictionary:
	var kept: Dictionary=model.s.get(KEY,{}).get("charts",{}).get(gate_id,{})
	return {"baseline":int(kept.get("baseline",MIN_BASELINE)),"size":int(kept.get("size",DEFAULT_SUBGROUP))}

static func set_chart(model, gate_id: String, baseline: int, size: int, by: int) -> String:
	if gate(model,gate_id).is_empty(): return "Choose a quality gate."
	if not has_authority(model,by): return "A chart change needs quality authority."
	if baseline<MIN_BASELINE or baseline>MAX_TESTS or size<MIN_SUBGROUP or size>MAX_SUBGROUP: return "Choose a baseline and subgroup size the chart allows."
	model.s[KEY].get_or_add("charts",{})[gate_id]={"baseline":baseline,"size":size}
	var text: String="Chart for %s set: baseline %d, subgroups of %d." % [gate_id,baseline,size]
	model.log_event(text)
	return text

## Chart a gate from recorded tests only (a test exists only when a calibrated gauge measured it; untested
## orders are unavailable, never counted as passes). An above-centre signal (point above the limit, or a run of
## eight above the centre line) opens an alarm that samples every order at the gate.
static func review_chart(model, gate_id: String, baseline: int, by: int, size: int=DEFAULT_SUBGROUP) -> String:
	var book: Dictionary=model.s.get(KEY,{})
	if gate(model,gate_id).is_empty(): return "Choose a quality gate."
	var chart: Dictionary=series(gate_tests(model,gate_id),baseline,size)
	if not chart.valid: return "%s has no chart yet: %s." % [gate_id,chart.why]
	if not has_authority(model,by): return "A chart review needs quality authority."
	book.get_or_add("charts",{})[gate_id]={"baseline":baseline,"size":size}
	var last: Dictionary={}
	for point in chart.points:
		if point.side>0 and not point.rules.is_empty() and (point.rules.has("run_of_8") or point.p>point.upper): last=point
	# One line per sentence, so each translates on its own.
	var said: Array=["%s p-chart: %d subgroups of %d, centre %s (baseline %d/%d)." % [gate_id,chart.points.size(),size,"%.3f" % chart.center,chart.baseline_defects,baseline]]
	if not last.is_empty() and not book.get("spc",{}).has(gate_id):
		if not book.has("spc"): book.spc={}
		var rule: String="beyond_3_sigma" if last.p>last.upper else "run_of_8"
		book.spc[gate_id]={"minute":int(model.s.minute),"by":by,"n":last.n,"defects":last.defects,"lower":last.lower,"upper":last.upper,"rule":rule}
		said.append("Out of control (%s): every order is sampled at this gate until a corrective adjustment is made and the alarm is cleared." % rule)
	elif last.is_empty(): said.append("In control.")
	said.append(tampering_text(model,gate_id))
	for line in said: model.log_event(line)
	return "\n".join(said)

## Basis for an adjustment: an open alarm, or a signal on the newest subgroup of the gate's chart, justifies it.
static func process_state(model, gate_id: String) -> String:
	if model.s.get(KEY,{}).get("spc",{}).has(gate_id): return "signal"
	var chosen: Dictionary=chart_settings(model,gate_id)
	var chart: Dictionary=series(gate_tests(model,gate_id),chosen.baseline,chosen.size)
	if not chart.valid: return "uncharted"
	return "signal" if not chart.points[-1].rules.is_empty() else "in_control"

## A physical change to the process at a gate. Making one while the chart is in control is tampering (Deming's
## funnel): it adds variation. The basis is recorded, never blocked, so the learner meets the consequence.
static func adjust_process(model, gate_id: String, by: int, evidence: String) -> String:
	var book: Dictionary=model.s.get(KEY,{})
	if gate(model,gate_id).is_empty(): return "Choose a quality gate."
	if not has_authority(model,by): return "Adjusting a gated process needs quality authority."
	if not Safety.note_ok(evidence): return "Record what was changed in 1–160 characters."
	if not book.has("adjustments"): book.adjustments=[]
	if book.adjustments.size()>=MAX_ADJUSTMENTS: book.adjustments.pop_front()
	var basis: String=process_state(model,gate_id)
	var chosen: Dictionary=chart_settings(model,gate_id)
	book.adjustments.append({"gate":gate_id,"minute":int(model.s.minute),"by":by,"evidence":evidence.strip_edges(),"basis":basis,"baseline":chosen.baseline,"size":chosen.size})
	var said: Array=["%s process adjusted by %s (%s): %s" % [gate_id,model.s.workers[by].name,basis.replace("_"," "),evidence.strip_edges()],
		"Judged %s on the chart with baseline %d, subgroups of %d." % [basis.replace("_"," "),chosen.baseline,chosen.size]]
	for line in said: model.log_event(line)
	return "\n".join(said)

static func adjustments_for(model, gate_id: String) -> Array:
	return model.s.get(KEY,{}).get("adjustments",[]).filter(func(entry): return entry.gate==gate_id)

static func tampering_text(model, gate_id: String) -> String:
	var all: Array=adjustments_for(model,gate_id)
	var tampered: int=all.filter(func(entry): return entry.basis=="in_control").size()
	return "Adjustments: %d, of which %d made while the chart was in control (tampering)." % [all.size(),tampered]

## Decision process and outcome are scored apart. decision_pass looks only at what the learner did: no adjustment
## while in control, and no alarm left without a corrective adjustment. outcome only reports how the latest
## subgroup compares with the baseline; it never adds to the pass, so a lucky run cannot buy one.
static func assess(model, gate_id: String) -> Dictionary:
	var chosen: Dictionary=chart_settings(model,gate_id)
	var chart: Dictionary=series(gate_tests(model,gate_id),chosen.baseline,chosen.size)
	if not chart.valid: return {"assessable":false,"why":chart.why}
	var tampering: int=adjustments_for(model,gate_id).filter(func(entry): return entry.basis=="in_control").size()
	var alarm: Dictionary=model.s.get(KEY,{}).get("spc",{}).get(gate_id,{})
	var last: Dictionary=chart.points[-1]
	var since: int=int(alarm.get("minute",0))
	var ignored: bool=(not alarm.is_empty() or not last.rules.is_empty()) and not adjustments_for(model,gate_id).any(func(entry): return int(entry.minute)>=since and entry.basis=="signal")
	var reasons: Array=[]
	if tampering>0: reasons.append("%d adjustment(s) made while the chart was in control" % tampering)
	if ignored: reasons.append("an out-of-control signal has no corrective adjustment")
	var outcome: String="better" if last.p<chart.center else ("worse" if last.p>chart.center else "same")
	return {"assessable":true,"decision_pass":reasons.is_empty(),"tampering":tampering,"ignored_signal":ignored,"reasons":reasons,"outcome":outcome}

## Learner-visible chart lines for the quality desk.
static func chart_lines(model, gate_id: String) -> Array:
	var chosen: Dictionary=chart_settings(model,gate_id)
	var chart: Dictionary=series(gate_tests(model,gate_id),chosen.baseline,chosen.size)
	if not chart.valid: return ["No p-chart yet: %s." % chart.why]
	var lines: Array=["p-chart · centre %s from the first %d tests · subgroups of %d" % ["%.3f" % chart.center,chosen.baseline,chart.size],
		"Set the baseline from a period you judge stable, before judging a change."]
	var top: float=0.0
	for point in chart.points: top=maxf(top,maxf(point.p,point.upper))
	for i in chart.points.size():
		var point: Dictionary=chart.points[i]
		var bar: String="#".repeat(int(round(point.p/top*24.0)))
		lines.append("  %2d  %2d/%d  p=%.3f  limits %.3f–%.3f  %s%s" % [i+1,point.defects,point.n,point.p,point.lower,point.upper,bar," ← "+", ".join(point.rules) if not point.rules.is_empty() else ""])
	if chart.pending>0: lines.append("  %d more test(s) until the next subgroup" % chart.pending)
	lines.append(tampering_text(model,gate_id))
	var made: Array=adjustments_for(model,gate_id)
	if not made.is_empty() and made[-1].has("baseline"):
		lines.append("Last adjustment: %s on baseline %d, subgroups of %d." % [str(made[-1].basis).replace("_"," "),int(made[-1].baseline),int(made[-1].size)])
	var result: Dictionary=assess(model,gate_id)
	lines.append("Decisions: %s · latest outcome %s than baseline (scored separately; luck earns no pass)" % ["PASS" if result.decision_pass else "NOT YET — "+"; ".join(result.reasons),result.outcome])
	return lines

## Clears only this gate's SPC alarm; lot holds, NCR containment and the Assembly hold are separate. A text note
## alone is not enough: a corrective adjustment must have been recorded at this gate since the alarm opened.
static func clear_alarm(model, gate_id: String, by: int, evidence: String) -> String:
	var alarms: Dictionary=model.s.get(KEY,{}).get("spc",{})
	if not alarms.has(gate_id): return "This gate has no open SPC alarm."
	if not has_authority(model,by): return "Clearing an SPC alarm needs quality authority."
	if not Safety.note_ok(evidence): return "Record the cause evidence in 1–160 characters."
	if not adjustments_for(model,gate_id).any(func(entry): return int(entry.minute)>=int(alarms[gate_id].minute)): return "Make a corrective adjustment at this gate before clearing the alarm."
	alarms.erase(gate_id)
	var text: String="%s SPC alarm cleared by %s: %s" % [gate_id,model.s.workers[by].name,evidence.strip_edges()]
	model.log_event(text)
	return text

static func valid_state(state: Dictionary) -> bool:
	# An order waits at a gate of the site that makes it, which may not be the site in view.
	var sites=load("res://game/sim/site_market.gd")
	for job in state.jobs:
		if not job is Dictionary: return false
		var book=sites.floor_of(state,job).get(KEY,null)
		if job.has("gate_defect") and (book==null or not book.get("plans",{}).has(job.gate_defect)): return false
		if job.has("gate_due") and (book==null or not job.gate_due is String or not book.gates.any(func(entry): return entry.id==job.gate_due)): return false
		if job.has("ncr") and (book==null or not Units.whole(job.ncr,1,100000) or not job.has("gate_due")): return false
	var book=state.get(KEY,null)
	if book==null: return true
	if not book is Dictionary or book.size()!=7+int(book.has("approvals"))+int(book.has("spc"))+int(book.has("adjustments"))+int(book.has("environment"))+int(book.has("charts"))+int(book.has("plans"))+int(book.has("inspection")): return false
	if book.has("environment") and not SectorFloor.valid(book.environment,Catalogue.STAGES.size(),state.jobs.size()): return false
	for key in ["gates","gauges","tests","ncrs"]:
		if not book.get(key) is Array: return false
	if not book.get("counts") is Dictionary or not Units.whole(book.get("next_test"),1,1000000) or not Units.whole(book.get("next_ncr"),1,100000): return false
	if book.gates.is_empty() or book.gates.size()>MAX_GATES or book.gauges.is_empty() or book.gauges.size()>MAX_GAUGES: return false
	if book.tests.size()>MAX_TESTS or book.ncrs.size()>MAX_NCRS: return false
	var minute: int=int(state.minute)
	var workers: int=state.workers.size()
	var gauges: Array=[]
	for entry in book.gauges:
		if not entry is Dictionary or entry.size()!=3 or not Safety.note_ok(entry.get("name")) or entry.name in gauges: return false
		if not Units.whole(entry.get("interval"),1,100000) or not Units.whole(entry.get("calibrated_at"),0,minute): return false
		gauges.append(entry.name)
	var gates: Array=[]
	for entry in book.gates:
		if not entry is Dictionary or entry.size()!=5+int(entry.has("auto"))+int(entry.has("stats")) or not Safety.note_ok(entry.get("id")) or entry.id in gates or not Safety.note_ok(entry.get("name")): return false
		if entry.has("auto") and (not entry.auto is Dictionary or entry.auto.size()!=2 or not Units.whole(entry.auto.get("calibrated_at"),0,minute) or not Units.whole(entry.auto.get("interval"),1,100000)): return false
		if entry.has("stats"):
			if not entry.stats is Dictionary: return false
			for method in entry.stats:
				var row=entry.stats[method]
				if method not in ["manual","auto"] or not row is Dictionary or row.size()!=3 or not ["batches","minutes","holds"].all(func(field): return Units.whole(row.get(field),0,2147483647)): return false
		if not Units.whole(entry.get("stage"),1,Catalogue.STAGES.size()-1) or not Units.whole(entry.get("every"),1,50) or entry.get("gauge") not in gauges: return false
		if not Units.whole(book.counts.get(entry.id),0,2147483647): return false
		gates.append(entry.id)
	if book.counts.size()!=gates.size(): return false
	if not ControlPlan.valid(book,gates): return false
	var approvals=book.get("approvals",[])
	if not approvals is Array or approvals.size()>MAX_TESTS: return false
	for record in approvals:
		if not record is Dictionary or record.size()!=5 or record.get("gate") not in gates or record.get("gauge") not in gauges: return false
		if not Units.whole(record.get("minute"),0,minute) or not Units.whole(record.get("by"),-1,workers-1) or not Safety.note_ok(record.get("evidence")): return false
	var charts=book.get("charts",{})
	if not charts is Dictionary: return false
	for id in charts:
		var c=charts[id]
		if id not in gates or not c is Dictionary or c.size()!=2 or not Units.whole(c.get("baseline"),MIN_BASELINE,MAX_TESTS) or not Units.whole(c.get("size"),MIN_SUBGROUP,MAX_SUBGROUP): return false
	var alarms=book.get("spc",{})
	if not alarms is Dictionary: return false
	for id in alarms:
		var a=alarms[id]
		if id not in gates or not a is Dictionary or a.size()<6 or a.size()>7 or not Units.whole(a.get("minute"),0,minute) or not Units.whole(a.get("by"),-1,workers-1): return false
		if not Units.whole(a.get("n"),1,MAX_TESTS) or not Units.whole(a.get("defects"),0,int(a.n)): return false
		if not (a.get("lower") is float or a.get("lower") is int) or not (a.get("upper") is float or a.get("upper") is int) or not (0<=a.lower and a.lower<=a.upper and a.upper<=1): return false
		var rule=a.get("rule","beyond_3_sigma")
		if (a.size()==7)!=a.has("rule") or rule not in RULES or (rule=="beyond_3_sigma" and float(a.defects)/float(a.n)<=float(a.upper)): return false
	var adjustments=book.get("adjustments",[])
	if not adjustments is Array or adjustments.size()>MAX_ADJUSTMENTS: return false
	for entry in adjustments:
		# Adjustments saved before #1278 carry no chart.
		if not entry is Dictionary or entry.size() not in [5,7] or entry.get("gate") not in gates or entry.get("basis") not in BASES or not Safety.note_ok(entry.get("evidence")): return false
		if entry.size()==7 and (not Units.whole(entry.get("baseline"),MIN_BASELINE,MAX_TESTS) or not Units.whole(entry.get("size"),MIN_SUBGROUP,MAX_SUBGROUP)): return false
		if not Units.whole(entry.get("minute"),0,minute) or not Units.whole(entry.get("by"),-1,workers-1): return false
	var tests: Dictionary={}
	for test in book.tests:
		if not test is Dictionary or test.size()!=8 or not Units.whole(test.get("id"),1,int(book.next_test)-1) or tests.has(test.id): return false
		var automatic: bool=test.get("gauge")==AUTO_GAUGE
		if not Units.whole(test.get("order"),0,state.jobs.size()-1) or test.get("gate") not in gates or (not automatic and test.get("gauge") not in gauges): return false
		if not Units.whole(test.get("minute"),0,minute) or not Units.whole(test.get("by"),-1,-1 if automatic else workers-1) or not test.get("passed") is bool or not Safety.note_ok(test.get("evidence")): return false
		tests[test.id]=test
	var ids: Dictionary={}
	for ncr in book.ncrs:
		if not ncr is Dictionary or not Units.whole(ncr.get("id"),1,int(book.next_ncr)-1) or ids.has(ncr.id): return false
		ids[ncr.id]=true
		if not Units.whole(ncr.get("test"),1,int(book.next_test)-1) or not Units.whole(ncr.get("order"),0,state.jobs.size()-1) or ncr.get("gate") not in gates: return false
		if not Units.whole(ncr.get("opened"),0,minute) or not Units.whole(ncr.get("stock_units"),0,2147483647): return false
		var lots=ncr.get("lots")
		var orders=ncr.get("orders")
		var lot_count: int=state.get("supply",{}).get("lots",[]).size()
		if not lots is Array or lots.is_empty() or lots.size()>64 or not lots.all(func(lot): return Units.whole(lot,0,lot_count-1)): return false
		if not orders is Array or orders.is_empty() or orders.size()>64 or not orders.all(func(order): return Units.whole(order,0,state.jobs.size()-1)) or int(ncr.order) not in orders: return false
		if ncr.has("containment"):
			var c=ncr.containment
			if not c is Dictionary or c.size()!=4 or c.get("scope") not in SCOPES or not Units.whole(c.get("by"),-1,workers-1) or not Units.whole(c.get("minute"),int(ncr.opened),minute): return false
			if not c.get("held") is Array or not c.held.all(func(lot): return lot in lots): return false
		var dispositions=ncr.get("dispositions")
		if not dispositions is Array or dispositions.size()>orders.size() or (not dispositions.is_empty() and not ncr.has("containment")): return false
		var disposed: Array=[]
		for entry in dispositions:
			if not entry is Dictionary or entry.size()!=8 or entry.get("kind") not in DISPOSITIONS or not Units.whole(entry.get("order"),0,state.jobs.size()-1): return false
			if int(entry.order) not in orders or int(entry.order) in disposed or not Units.whole(entry.get("by"),-1,workers-1) or not Units.whole(entry.get("minute"),0,minute): return false
			if not Units.whole(entry.get("cost"),0,10000000) or not Units.whole(entry.get("capacity_minutes"),0,100000) or not Safety.note_ok(entry.get("note")) or not entry.get("allocations") is Array: return false
			disposed.append(int(entry.order))
		for pair in [["correction","containment"],["prevention","correction"],["verification","prevention"],["released","correction"]]:
			if ncr.has(pair[0]) and not ncr.has(pair[1]): return false
		var size: int=9+int(ncr.has("containment"))+int(ncr.has("correction"))+int(ncr.has("prevention"))+int(ncr.has("verification"))+int(ncr.has("released"))
		if ncr.size()!=size: return false
		if ncr.has("correction") and (not ncr.correction is Dictionary or ncr.correction.size()!=2 or not Safety.note_ok(ncr.correction.get("text")) or not Units.whole(ncr.correction.get("minute"),0,minute)): return false
		if ncr.has("prevention"):
			var p=ncr.prevention
			if not p is Dictionary or p.size()!=3 or not Safety.note_ok(p.get("text")) or not Units.whole(p.get("minute"),0,minute) or not Units.whole(p.get("review_from"),int(p.minute)+1,2147483647): return false
		if ncr.has("verification"):
			var v=ncr.verification
			if not v is Dictionary or v.size()!=5 or not Units.whole(v.get("by"),-1,workers-1) or not Units.whole(v.get("minute"),int(ncr.prevention.review_from),minute): return false
			if not Units.whole(v.get("tests"),1,MAX_TESTS) or not Units.whole(v.get("failures"),0,int(v.tests)) or v.get("held")!=(int(v.failures)==0): return false
		if ncr.has("released"):
			var r=ncr.released
			if not r is Dictionary or r.size()!=3 or not Units.whole(r.get("by"),-1,workers-1) or not Units.whole(r.get("minute"),0,minute) or not r.get("lots") is Array: return false
	for job in state.jobs:
		if job.has("ncr") and is_same(sites.floor_of(state,job),state) and not ids.has(job.ncr): return false
	return true

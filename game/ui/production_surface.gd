extends RefCounted
## The production definition (item_master.gd, route_model.gd) in the game.
## Reads state.production_definition (authored by a scenario's "production" block) against the live
## floor: an authored machine whose name matches a placed machine takes that machine's live
## availability, and placed machines without a record appear as derived capability records.
##
## Player surface (PRODUCTION ROUTING clipboard and the machine inspector):
##   HF-01 MF-009  item revisions side by side, the default for future orders, released orders that
##                 keep their frozen revision; release and change-default actions.
##   HF-02 MF-010  each route lists only its own operations; checks name their rework operation and a
##                 failed check reopens it.
##   HF-03 MF-012  why each machine can or cannot run the next operation; an approved alternate with
##                 its changed time, cost and ETA (also while the preferred machine is in maintenance).
##   HF-04         the time profile (machine, group or route default) and source the scheduler used.
##   HF-05 MF-013  batch plans per machine: release order, grouped by family, due dates protected and
##                 a split long batch, with machine, labour and elapsed minutes apart; outside work
##                 send/return status and lead time.
##   HF-06         reserved-task timeline per work order: waiting for material, operator, machine,
##                 fixture or a full downstream buffer versus working, stepped one entry at a time.
##   HF-07         packed size against a carton, a long skid and a van's interior and doorway.
##   MF-011 PX-066 staged component quantities and the merge-blocked reason naming the missing
##                 component and its next operation.

const PageChart=preload("res://game/ui/page_chart.gd")
const Model=preload("res://game/sim/simulation.gd")
const Inventory=preload("res://game/sim/inventory_policy.gd")
const Routes=preload("res://game/sim/route_model.gd")
const Items=preload("res://game/sim/item_master.gd")
const L=preload("res://game/ui/localization.gd")
const KEY="production_definition"
## Reference containers and a delivery van for HF-07 packed-load checks.
const CONTAINERS=[{"name":"Carton","inner_cm":[50,40,30]},{"name":"Long skid","inner_cm":[350,70,50]}]
const VAN={"name":"Delivery van","interior_cm":[180,200,400],"door_cm":[120,150]}
const PLANS=["Release order","Group by family","Protect due dates","Split longest batch"]
const DEFAULT_LEAD=120
const Ledger=preload("res://game/sim/ledger.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const Diagram=preload("res://game/sim/diagram.gd")
const Resources=preload("res://game/sim/route_resources.gd")

var main
## Waits seen when a reservation was refused, per work order id: {minute, op, kind, reason}.
var waits: Dictionary={}
## Timeline step shown per work order id.
var steps: Dictionary={}
## Batch plan chosen per machine id (also written to an authored machine record as batch_plan).
var plan_choice: Dictionary={}

func _init(host) -> void:
	main=host

func definition() -> Dictionary:
	var found=main.model.s.get(KEY,{})
	return found if found is Dictionary else {}

func has_definition() -> bool:
	return not definition().is_empty()

func minute() -> int:
	return int(main.model.s.minute)

# ---------------------------------------------------------------- machines against the live floor

func station_capability(kind: int) -> String:
	return Model.TYPES[kind].to_lower()

func station_for(record: Dictionary) -> int:
	for index in main.model.s.stations.size():
		if main.model.station_name(main.model.s.stations[index])==str(record.get("name","")): return index
	return -1

## Live reason a placed machine cannot take work now, in lower case, or "".
func live_unavailable(index: int) -> String:
	var station: Dictionary=main.model.s.stations[index]
	if not main.model.active_safety_hold(station).is_empty(): return "safety stop"
	if int(station.get("service_left",0))>0: return "maintenance" if not station.get("broken",false) else "repair"
	if station.get("broken",false): return "repair needed"
	if station.get("stop_work",false): return "stopped by lead"
	if main.model.station_outage_active(station): return "planned outage"
	if int(station.get("trial_outage_until",0))>minute(): return "trial outage"
	if int(station.get("fixture_ready",0))>minute(): return "commissioning"
	return ""

func overlay(record: Dictionary, index: int) -> Dictionary:
	var machine_entry: Dictionary=record.duplicate(true)
	machine_entry.station=index
	if index<0:
		machine_entry.busy=record.get("busy",false) or active_tasks().any(func(entry): return entry.machine==machine_entry.id)
		return machine_entry
	var reason: String=live_unavailable(index)
	if not reason.is_empty():
		machine_entry.available=false
		machine_entry.unavailable_reason=reason
	var station: Dictionary=main.model.s.stations[index]
	machine_entry.busy=main.model.routed_station_reserved(station) or not main.model.station_open_for_work(station,true) or not main.model.shared_tool_available(station)
	return machine_entry

## A placed machine with no authored record: its stage capability and its workpiece limits.
func derived_machine(index: int) -> Dictionary:
	var station: Dictionary=main.model.s.stations[index]
	var limit: Dictionary=station.get("max_workpiece",{"kg":Items.MAX_KG,"cm":Items.MAX_CM})
	var cm: int=clampi(int(limit.cm),1,Items.MAX_CM)
	return {"id":"station-%d" % (index+1),"name":main.model.station_name(station),"capabilities":[station_capability(int(station.kind))],
		"envelope_cm":[cm,cm,cm],"max_kg":clampi(int(limit.kg),1,Items.MAX_KG),"tolerance_class":3,"available":true,"hourly_cost":0,"derived":true}

## Authored machines with live availability, then placed machines that have no record.
## production_surface.gd:machines
func machines() -> Array:
	var found: Array=[]
	var linked: Dictionary={}
	for record in definition().get("machines",[]):
		var index: int=station_for(record)
		if index>=0: linked[index]=true
		found.append(overlay(record,index))
	for index in main.model.s.stations.size():
		if not linked.has(index): found.append(overlay(derived_machine(index),index))
	return found

func machine(id: String) -> Dictionary:
	for record in machines():
		if record.id==id: return record
	return {}

func station_machine(index: int) -> Dictionary:
	for record in machines():
		if int(record.get("station",-1))==index: return record
	return {}

## Qualification ids of everyone on the roster: their stage skills plus authored qualifications.
func operators() -> Array:
	var found: Array=[]
	for worker in main.model.s.workers:
		if worker.has("departed"): continue
		found.append(qualifications(worker))
	return found

func qualifications(worker: Dictionary) -> Array:
	var found: Array=[]
	for skill in worker.get("skills",[]):
		if int(skill)<Model.TYPES.size(): found.append(station_capability(int(skill)))
	for extra in worker.get("qualifications",[]): found.append(str(extra))
	return found

# ---------------------------------------------------------------- items, revisions and routes

func item_name(id: String) -> String:
	return str(Items.find(definition().get("items",[]),id).get("name",id))

func dims(value: Array) -> String:
	return "×".join(value.map(func(v): return str(int(v))))

func bill_text(record: Dictionary) -> String:
	if record.get("bom",[]).is_empty(): return L.t("no bill of materials")
	var ops: Dictionary=Routes.op_index(Routes.find_route(definition(),str(record.get("route",""))))
	return ", ".join(record.bom.map(func(line): return L.f("%s ×%d at %s",[item_name(line.item),int(line.qty),L.t(str(ops.get(line.get("issue_op","start"),{}).get("name",line.get("issue_op","start"))))])))

## Operations in route order with parallel predecessors, checks and rework, optional work,
## outside processing and merges. A route lists only the operations its part needs (HF-02).
## production_surface.gd:route_text
func route_text(route: Dictionary) -> String:
	if route.get("ops",[]).is_empty(): return L.t("No internal operations")
	var index: Dictionary=Routes.op_index(route)
	var parts: Array=[]
	for id in Routes.order(route):
		var op: Dictionary=index[id]
		var notes: Array=[]
		if op.get("predecessors",[]).size()>1: notes.append(L.f("after %s"," + ".join(op.predecessors.map(func(p): return L.t(index[p].name)))))
		if op.get("check",false): notes.append(L.f("check; failure returns to %s",L.t(index[op.get("rework_to",id)].name)))
		if op.get("optional",false): notes.append(L.t("optional"))
		if int(op.get("repeat",1))>1: notes.append(L.f("%d passes",int(op.repeat)))
		if op.has("outside"): notes.append(L.f("outside at %s, %dm lead",[op.outside.supplier,int(op.outside.lead_minutes)]))
		if not op.get("consumes",[]).is_empty(): notes.append(L.f("merges %s",", ".join(op.consumes.map(func(c): return "%s ×%d" % [item_name(c.item),int(c.qty)]))))
		parts.append(L.t(op.name)+(" (%s)" % "; ".join(notes) if not notes.is_empty() else ""))
	return " → ".join(parts)

func cycle_of(route: Dictionary, op_id: String) -> int:
	var op: Dictionary=Routes.op_index(route).get(op_id,{})
	return int(op.get("time",{}).get("cycle",-1))

## What a newer revision changes against the one before it: bill quantities and cycle times (HF-01).
## production_surface.gd:revision_difference
func revision_difference(item: Dictionary, newer: Dictionary, older: Dictionary) -> String:
	var changes: Array=[]
	var before: Dictionary={}
	for line in older.get("bom",[]): before[line.item]=int(line.qty)
	for line in newer.get("bom",[]):
		if int(before.get(line.item,0))!=int(line.qty): changes.append(L.f("%s ×%d (was ×%d)",[item_name(line.item),int(line.qty),int(before.get(line.item,0))]))
		before.erase(line.item)
	for removed in before: changes.append(L.f("%s removed",item_name(removed)))
	var new_route: Dictionary=Routes.find_route(definition(),str(newer.get("route","")))
	var old_route: Dictionary=Routes.find_route(definition(),str(older.get("route","")))
	for op in new_route.get("ops",[]):
		var was: int=cycle_of(old_route,op.id)
		var now: int=int(op.get("time",{}).get("cycle",-1))
		if was<0 and not old_route.is_empty(): changes.append(L.f("adds %s",L.t(op.name)))
		elif was!=now and now>=0: changes.append(L.f("%s cycle %dm (was %dm)",[L.t(op.name),now,was]))
	for op in old_route.get("ops",[]):
		if not new_route.is_empty() and not Routes.op_index(new_route).has(op.id): changes.append(L.f("takes out %s",L.t(op.name)))
	if not old_route.is_empty() and Routes.op_index(new_route).keys()==Routes.op_index(old_route).keys() and Diagram.meaning_of(route_task(new_route),Routes.links(new_route))!=Diagram.meaning_of(route_task(old_route),Routes.links(old_route)): changes.append(L.t("operations run in a new order"))
	if changes.is_empty(): return ""
	return L.f("Rev %d vs rev %d: %s",[int(newer.revision),int(older.revision),"; ".join(changes)])

## HF-07: the part against a carton and a long skid, and the packed load against a van's interior and doorway.
## production_surface.gd:packing_text
func packing_text(record: Dictionary) -> String:
	var parts: Array=[]
	for container in CONTAINERS:
		parts.append(L.f("%s %s cm: %s",[L.t(container.name),dims(container.inner_cm),L.t("fits") if Items.fits(record.dims_cm,container.inner_cm) else L.t("does not fit")]))
	var outer: Array=record.dims_cm
	if record.has("packaging"):
		outer=record.packaging.outer_cm
		parts.append(L.f("Packed in %s %s cm · tare %d kg · gross %d kg",[record.packaging.container,dims(outer),int(record.packaging.tare_kg),int(record.packaging.gross_kg)]))
	var inside: bool=Items.fits(outer,VAN.interior_cm)
	var door: bool=Items.passes_opening(outer,VAN.door_cm)
	var van: String=L.t("fits inside and through the doorway") if inside and door else (L.f("fits inside but not through the %s cm doorway",dims(VAN.door_cm)) if inside else L.t("does not fit inside"))
	parts.append(L.f("%s: %s",[L.t(VAN.name),van]))
	return " · ".join(parts)

## production_surface.gd:item_lines
func item_lines(item: Dictionary) -> Array[String]:
	var lines: Array[String]=[]
	var kind: String=str(item.kind)
	if kind!="manufactured":
		lines.append(L.f("%s · %s · received, no internal operations",[item.name,L.t(kind)]))
		return lines
	lines.append(L.f("%s · default for future orders: rev %d",[item.name,int(item.default_revision)]))
	var previous: Dictionary={}
	for record in item.revisions:
		var route: Dictionary=Routes.find_route(definition(),str(record.route))
		var marker: String=L.t(" (default)") if int(record.revision)==int(item.default_revision) else ""
		lines.append(L.f("  Rev %d%s · %s · %d%% yield · %s cm, %d kg",[int(record.revision),marker,bill_text(record),int(record.yield_percent),dims(record.dims_cm),int(record.mass_kg)]))
		lines.append(L.f("    Route %s: %s",[str(record.route),route_text(route)]))
		if not previous.is_empty():
			var change: String=revision_difference(item,record,previous)
			if not change.is_empty(): lines.append("    "+change)
		lines.append("    "+packing_text(record))
		previous=record
	return lines

# ---------------------------------------------------------------- work orders and capability

func orders() -> Array:
	return definition().get("work_orders",[])

func order_route(order: Dictionary) -> Dictionary:
	return order.definition.route

func completed_ops(order: Dictionary) -> Array:
	return order.done.keys().filter(func(key): return int(order.done[key])>0 and key not in order.get("skipped",[]))

func geometry(order: Dictionary) -> Dictionary:
	return Items.geometry_after(order.definition.item,completed_ops(order))

func op_record(order: Dictionary, op_id: String) -> Dictionary:
	return Routes.op_index(order_route(order)).get(op_id,{})

## Routes.eligible over the live machines and roster for an operation of a work order.
## production_surface.gd:choice
func choice(order: Dictionary, op_id: String) -> Dictionary:
	var op: Dictionary=op_record(order,op_id)
	if op.has("outside"): return {"machine":"","outside":true,"options":[],"rejected":{}}
	return Routes.eligible(machines(),op,geometry(order),int(order.quantity),operators())

## Preferred machine's minutes and cost if it could run the operation (for the changed-cost line).
func preferred_baseline(order: Dictionary, op: Dictionary) -> Dictionary:
	if not op.has("machine"): return {}
	var record: Dictionary=machine(op.machine)
	if record.is_empty(): return {}
	var timing: Dictionary=Routes.occupancy(op,record,int(order.quantity))
	if timing.has("error"): return {}
	return {"minutes":int(timing.machine_minutes),"cost":roundi(timing.machine_minutes*float(record.get("hourly_cost",0))/60.0)}

## One line for the scheduled machine: who runs it, why an alternate, the time profile used (HF-04),
## machine/labour/elapsed minutes, cost and ETA, and every rejected machine with its reason (HF-03, MF-012).
## production_surface.gd:choice_lines
func choice_lines(order: Dictionary, op_id: String) -> Array[String]:
	var lines: Array[String]=[]
	var op: Dictionary=op_record(order,op_id)
	if op.has("outside"):
		lines.append(L.f("  %s · outside process at %s · %dm lead",[L.t(op.name),op.outside.supplier,int(op.outside.lead_minutes)]))
		return lines
	var picked: Dictionary=choice(order,op_id)
	if picked.machine.is_empty():
		lines.append(L.f("  %s · no machine can run it now",L.t(op.name)))
	else:
		var record: Dictionary=machine(picked.machine)
		var timing: Dictionary=Routes.occupancy(op,record,int(order.quantity),"",queue_minutes(picked.machine))
		var cost: int=int(picked.options[0].cost)
		var head: String=L.f("  %s → %s",[L.t(op.name),L.t(record.name)])
		if picked.alternate: head+=" · "+L.t("approved alternate")
		lines.append(head)
		lines.append(L.f("    Time profile used: %s (%s) · machine %dm · labour %dm · elapsed %dm · %s · ETA %dm",
			[L.t(str(timing.profile)),L.t(str(timing.source)),int(timing.machine_minutes),int(timing.labour_minutes),int(timing.elapsed_minutes),L.money(cost),minute()+int(timing.elapsed_minutes)]))
		var baseline: Dictionary=preferred_baseline(order,op)
		if picked.alternate and not baseline.is_empty():
			lines.append(L.f("    Change against %s: %+dm · %s",[L.t(machine(op.machine).name),int(timing.machine_minutes)-int(baseline.minutes),L.signed_money(cost-int(baseline.cost))]))
	for id in picked.rejected:
		var who: String=L.t(str(machine(id).get("name",id)))
		lines.append(L.f("    %s cannot run it: %s",[who,L.dynamic(str(picked.rejected[id]))]))
	return lines

## Minutes of queued work already reserved on a machine (its elapsed-time queue).
func queue_minutes(machine_id: String) -> int:
	var total: int=0
	for task_entry in active_tasks():
		if task_entry.machine!=machine_id or task_entry.status=="running": continue
		var order: Dictionary=orders()[int(task_entry.work_order)] if int(task_entry.work_order)>=0 else {}
		if order.is_empty(): continue
		var timing: Dictionary=Routes.occupancy(op_record(order,task_entry.op),machine(machine_id),int(order.quantity))
		if not timing.has("error"): total+=int(timing.machine_minutes)
	return total

## Merge readiness (MF-011, PX-066): staged against needed, or the shortage naming the component and
## its next operation.
## production_surface.gd:merge_text
func merge_text(order: Dictionary, op_id: String) -> String:
	var op: Dictionary=op_record(order,op_id)
	if op.get("consumes",[]).is_empty(): return ""
	var short: Array=Routes.shortages(definition(),op,int(order.quantity))
	if short.is_empty():
		return L.f("Merge ready: %s",", ".join(op.consumes.map(func(c): return L.f("%s %d staged",[item_name(c.item),int(definition().staging.get(c.item,0))]))))
	return L.f("Merge blocked · waiting for components: %s",["; ".join(short.map(func(s): return shortage_text(s)))])

func shortage_text(short: Dictionary) -> String:
	var text: String=L.f("%s %d of %d staged",[item_name(short.item),int(short.staged),int(short.needed)])
	if not str(short.next_op).is_empty(): text+=L.f(", next %s",short.next_op)
	return text

## production_surface.gd:order_lines
func order_lines(order: Dictionary) -> Array[String]:
	var lines: Array[String]=[]
	var item: Dictionary=Items.find(definition().items,order.item)
	var default_rev: int=int(item.get("default_revision",order.revision))
	var frozen: String=L.f("approved rev %d",int(order.revision))
	if default_rev!=int(order.revision): frozen+=L.f("; future orders use rev %d",default_rev)
	var status: String=L.t("complete") if order.status=="complete" else L.t("released")
	lines.append(L.f("WO %d · %s · %d pcs · %s · %s",[int(order.id)+1,item_name(order.item),int(order.quantity),frozen,status]))
	var skipped: Array=order.get("skipped",[]).filter(func(id): return int(order.done.get(id,0))>0)
	if not skipped.is_empty(): lines.append(L.f("  Skipped: %s",", ".join(skipped.map(func(id): return L.t(op_record(order,id).name)))))
	if order.status=="complete":
		lines.append(L.f("  %d good staged",int(order.get("good",0))))
		return lines
	var done: Array=completed_ops(order)
	if not done.is_empty(): lines.append(L.f("  Done: %s",", ".join(done.map(func(id): return L.t(op_record(order,id).name)))))
	for op_id in Routes.ready_ops(order_route(order),order.done):
		var merge: String=merge_text(order,op_id)
		if not merge.is_empty(): lines.append("  "+merge)
		lines.append_array(choice_lines(order,op_id))
	return lines

# ---------------------------------------------------------------- machine inspector (HF-03)

## Every operation the machine could be asked for: released orders' ready operations that name it,
## list it as an alternate or need one of its capabilities, each with "can run" or the first reason.
## production_surface.gd:station_rows
func station_rows(index: int) -> Array[Dictionary]:
	var rows: Array[Dictionary]=[]
	var record: Dictionary=station_machine(index)
	if record.is_empty(): return rows
	for order in orders():
		if order.status!="released": continue
		for op_id in Routes.ready_ops(order_route(order),order.done):
			var op: Dictionary=op_record(order,op_id)
			if op.has("outside"): continue
			var named: bool=str(op.get("machine",""))==record.id or record.id in op.get("alternates",[])
			if not named and op.capability not in record.capabilities: continue
			var issue: String=Routes.fit_issue(record,op,geometry(order),int(order.quantity),operators())
			var row: Dictionary={"order":int(order.id),"op":op_id,"issue":issue}
			if issue.is_empty():
				var timing: Dictionary=Routes.occupancy(op,record,int(order.quantity))
				if timing.has("error"): row.issue=timing.error
				else: row.timing=timing
			row.text=L.f("WO %d %s · %s",[int(order.id)+1,L.t(op.name),L.f("can run · %s profile (%s) · %dm",[L.t(str(row.timing.profile)),L.t(str(row.timing.source)),int(row.timing.machine_minutes)]) if row.has("timing") else L.f("cannot run: %s",L.dynamic(row.issue))])
			rows.append(row)
	return rows

## Short inspector lines for the selected machine.
## production_surface.gd:inspector_lines
func inspector_lines(index: int) -> Array[String]:
	var lines: Array[String]=[]
	if not has_definition(): return lines
	var record: Dictionary=station_machine(index)
	if record.is_empty(): return lines
	var rows: Array[Dictionary]=station_rows(index)
	var able: int=rows.filter(func(row): return row.issue.is_empty()).size()
	lines.append(L.f("Routing · %d can run · %d cannot",[able,rows.size()-able]))
	for row in rows.slice(0,2): lines.append(row.text)
	return lines

# ---------------------------------------------------------------- batch plans (HF-05, MF-013)

func plan_batches(machine_id: String) -> Array:
	var record: Dictionary=machine(machine_id)
	var batches: Array=[]
	if record.is_empty(): return batches
	for order in orders():
		if order.status!="released": continue
		for op_id in Routes.ready_ops(order_route(order),order.done):
			var op: Dictionary=op_record(order,op_id)
			if op.has("outside") or op.capability not in record.capabilities: continue
			if not Routes.fit_issue(record,op,geometry(order),int(order.quantity),operators()).is_empty(): continue
			batches.append({"name":L.f("WO %d %s",[int(order.id)+1,L.t(op.name)]),"op":op,"quantity":int(order.quantity),"due":int(order.get("due",minute()+DEFAULT_LEAD)),"order":int(order.id)})
	return batches

## The same queued batches sequenced four ways on one machine. Each plan reports per-batch finish,
## lateness and machine/labour/elapsed minutes, plus the machine's setup and occupied totals.
## production_surface.gd:batch_plans
func batch_plans(machine_id: String, preparer: bool=false) -> Array[Dictionary]:
	var record: Dictionary=machine(machine_id)
	var base: Array=plan_batches(machine_id)
	var plans: Array[Dictionary]=[]
	if base.size()<2: return plans
	for name in PLANS:
		var batches: Array=base.duplicate()
		match name:
			"Group by family":
				var families: Array=[]
				for batch in base:
					if str(batch.op.get("family","")) not in families: families.append(str(batch.op.get("family","")))
				batches.sort_custom(func(a,b): return families.find(str(a.op.get("family","")))<families.find(str(b.op.get("family",""))) if a.op.get("family","")!=b.op.get("family","") else a.order<b.order)
			"Protect due dates":
				batches.sort_custom(func(a,b): return a.due<b.due if a.due!=b.due else a.order<b.order)
			"Split longest batch":
				var longest: int=0
				for index in base.size():
					if int(base[index].quantity)>int(base[longest].quantity): longest=index
				var big: Dictionary=base[longest]
				if int(big.quantity)<2: continue
				var first: Dictionary=big.duplicate()
				var second: Dictionary=big.duplicate()
				first.quantity=int(big.quantity)/2
				second.quantity=int(big.quantity)-int(first.quantity)
				first.name=L.f("%s (first half)",big.name)
				second.name=L.f("%s (second half)",big.name)
				var rest: Array=base.filter(func(batch): return batch!=big)
				rest.sort_custom(func(a,b): return a.due<b.due)
				batches=[first]+rest+[second]
		var result: Dictionary=Routes.sequence(record,batches,minute(),"",preparer)
		if result.has("error"): continue
		var rows: Array=[]
		var family: String=""
		var start: int=minute()
		for index in batches.size():
			var batch: Dictionary=batches[index]
			var timing: Dictionary=Routes.occupancy(batch.op,record,int(batch.quantity),family,start-minute())
			family=str(batch.op.get("family",""))
			start=int(result.rows[index].finish)
			var outside: int=int(result.rows[index].external_setup) # done while the batch before it runs
			rows.append({"name":batch.name,"finish":int(result.rows[index].finish),"late":result.rows[index].late,"due":int(batch.due),
				"machine":int(timing.machine_minutes)-outside,"labour":int(timing.labour_minutes),"elapsed":int(timing.elapsed_minutes)-outside,"setup":int(result.rows[index].internal_setup),"profile":str(timing.profile)})
		plans.append({"name":name,"rows":rows,"setup":int(result.setup_minutes),"occupied":int(result.occupied_minutes),"late":rows.filter(func(row): return row.late).size()})
	return plans

func plan_lines(machine_id: String, plan: Dictionary) -> Array[String]:
	var lines: Array[String]=[]
	var chosen: bool=plan_choice.get(machine_id,"")==plan.name
	lines.append(L.f("%s%s · %d late · setup %dm · machine occupied %dm",[L.t(plan.name),L.t(" (chosen)") if chosen else "",int(plan.late),int(plan.setup),int(plan.occupied)]))
	for row in plan.rows:
		lines.append(L.f("  %s · finishes %dm (due %dm%s) · machine %dm · labour %dm · elapsed %dm · %s",
			[row.name,int(row.finish),int(row.due),L.t(", late") if row.late else "",int(row.machine),int(row.labour),int(row.elapsed),L.t(row.profile)]))
	return lines

## production_surface.gd:choose_plan
func choose_plan(machine_id: String, plan: String) -> String:
	if plan not in PLANS: return L.t("Unknown batch plan.")
	plan_choice[machine_id]=plan
	for record in definition().get("machines",[]):
		if record.id==machine_id: record.batch_plan=plan
	return L.f("%s will run batches by: %s.",[L.t(str(machine(machine_id).get("name",machine_id))),L.t(plan)])

# ---------------------------------------------------------------- tasks and the order timeline (HF-06)

func active_tasks() -> Array:
	return definition().get("tasks",[]).filter(func(task_entry): return task_entry.status!="finished")

func destination_for(machine_id: String) -> String:
	return "%s out" % machine_id

## Live resource pool for Routes.reserve_task: people from the roster, machines from the floor,
## staged material, fixtures held by active tasks and each machine's output space.
## production_surface.gd:resource_pool
func resource_pool() -> Dictionary:
	var held: Array=active_tasks()
	var people: Array=[]
	for worker in main.model.s.workers:
		if worker.has("departed"): continue
		people.append({"id":str(worker.name),"qualifications":qualifications(worker),"busy":not main.model.routed_worker_free(worker) or main.model.routed_worker_reserved(worker)})
	var fixtures: Dictionary={}
	var destinations: Dictionary={}
	var pool_machines: Array=machines()
	for record in pool_machines:
		for fixture in record.get("fixtures",[]): fixtures[fixture]=int(fixtures.get(fixture,0))+1
		var capacity: int=2
		var used: int=0
		var index: int=int(record.get("station",-1))
		if index>=0:
			var station: Dictionary=main.model.s.stations[index]
			if int(station.get("output_buffer",0))>0: capacity=int(station.output_buffer)
			if station.has("blocked_job"): used+=1
		used+=held.filter(func(task_entry): return task_entry.destination==destination_for(record.id)).size()
		var output_blocked: bool=index>=0 and main.model.s.stations[index].has("blocked_job")
		destinations[destination_for(record.id)]={"capacity":capacity,"used":used,"blocked":output_blocked}
	for task_entry in held:
		if not str(task_entry.fixture).is_empty(): fixtures[task_entry.fixture]=int(fixtures.get(task_entry.fixture,0))-1
	return {"people":people,"machines":pool_machines,"materials":definition().get("staging",{}).duplicate(),"fixtures":fixtures,"destinations":destinations}

## Material issued at an operation: the bill lines whose issuing operation is this one. Staged
## subassemblies the operation merges are drawn by Routes.complete_operation, not here.
func op_materials(order: Dictionary, op_id: String) -> Dictionary:
	var needed: Dictionary={}
	var merged: Array=op_record(order,op_id).get("consumes",[]).map(func(c): return c.item)
	for line in order.definition.item.get("bom",[]):
		if line.item in merged: continue
		if str(line.get("issue_op",""))==op_id: needed[line.item]=int(needed.get(line.item,0))+int(line.qty)*int(order.quantity)
	return needed

func record_wait(order: Dictionary, op_id: String, kind: String, reason: String) -> void:
	if not waits.has(int(order.id)): waits[int(order.id)]=[]
	var event_log: Array=waits[int(order.id)]
	if not event_log.is_empty() and event_log.back().op==op_id and event_log.back().kind==kind and event_log.back().reason==reason: return
	event_log.append({"minute":minute(),"op":op_id,"kind":kind,"reason":reason})

## Reserves everything a ready operation needs, or records and returns the specific wait.
## production_surface.gd:reserve
func reserve(order_id: int, op_id: String) -> Dictionary:
	if order_id<0 or order_id>=orders().size(): return {"error":L.t("Unknown work order.")}
	var order: Dictionary=orders()[order_id]
	if order.status!="released" or op_id not in Routes.ready_ops(order_route(order),order.done): return {"error":L.f("%s is not ready on work order %d.",[op_id,order_id+1])}
	if active_tasks().any(func(task_entry): return int(task_entry.work_order)==order_id and task_entry.op==op_id): return {"error":L.t("This operation already has a task.")}
	var op: Dictionary=op_record(order,op_id)
	var short: Array=Routes.shortages(definition(),op,int(order.quantity))
	if not short.is_empty():
		var text: String=L.f("Waiting for components: %s.","; ".join(short.map(func(s): return shortage_text(s))))
		record_wait(order,op_id,"components",text)
		return {"wait":"components","reason":text}
	var request: Dictionary={"work_order":order_id,"op":op_id,"materials":op_materials(order,op_id),"qualification":str(op.get("qualification","")),
		"fixture":str(op.get("fixture","")),"source":"store"}
	var pool: Dictionary=resource_pool()
	if op.has("outside"):
		request.machine="outside"
		request.outside={"lead_minutes":int(op.outside.lead_minutes),"fee_cents":int(op.outside.get("fee_cents",0)),"due":int(order.get("due",-1))}
		pool.machines.append({"id":"outside","name":str(op.outside.supplier)})
		pool.destinations[destination_for("outside")]={"capacity":Routes.MAX_TASKS,"used":0}
	else:
		var picked: Dictionary=choice(order,op_id)
		if picked.machine.is_empty():
			var text: String=L.dynamic(str(picked.get("reason",L.t("No machine can run it."))))
			record_wait(order,op_id,"machine",text)
			return {"wait":"machine","reason":text}
		if main.model.routed_station_matches(main.model.s,str(picked.machine)).size()>1:
			var text: String=L.t("Task resources are unavailable.")
			record_wait(order,op_id,"machine",text)
			return {"wait":"machine","reason":text}
		request.machine=picked.machine
		request.required_minutes=int(picked.options[0].minutes)+Model.FiveS.charge(main.model.s) # five_s.gd hook: search minutes, 0 without s.five_s
		# #341: a floor machine needs an operator qualified for its process even when the operation names none.
		var floor_index: int=main.model.routed_station_index(str(picked.machine))
		if request.qualification.is_empty() and floor_index>=0: request.qualification=station_capability(int(main.model.s.stations[floor_index].kind))
	request.destination=destination_for(request.machine)
	var result: Dictionary=Routes.reserve_task(definition(),pool,request)
	if result.has("wait"):
		record_wait(order,op_id,result.wait,L.dynamic(result.reason))
		return {"wait":result.wait,"reason":L.dynamic(result.reason)}
	for item in request.materials: definition().staging[item]=int(definition().staging.get(item,0))-int(request.materials[item])
	result.task.reserved_at=minute()
	if not op.has("outside"):
		var setup: int=int(Routes.occupancy(op,machine(request.machine),int(order.quantity)).get("setup_minutes",0))
		var prep: Dictionary=Routes.take_prep(definition(),order_id,op_id,request.machine,str(op.get("family","")))
		var saved: int=0 if prep.is_empty() else mini(int(prep.required_minutes),setup)
		result.task.required_minutes=maxi(0,int(result.task.required_minutes)-saved)
		result.task.setup_minutes=setup-saved
		result.task.prepared_minutes=saved
	return result

## Setup minutes of this operation on this machine that can be done while another batch runs.
func external_minutes(op: Dictionary, record: Dictionary) -> int:
	if record.is_empty() or op.has("outside"): return 0
	return mini(int(Routes.resolve_time(op,record).values.get("external_setup",0)),int(Routes.occupancy(op,record,1).get("setup_minutes",0)))

## #271: assigns a free qualified preparer to the next batch's external setup, on the factory clock.
## production_surface.gd:prepare
func prepare(order_id: int, op_id: String) -> Dictionary:
	if order_id<0 or order_id>=orders().size(): return {"error":L.t("Unknown work order.")}
	var order: Dictionary=orders()[order_id]
	if order.status!="released" or op_id not in Routes.ready_ops(order_route(order),order.done): return {"error":L.f("%s is not ready on work order %d.",[op_id,order_id+1])}
	if active_tasks().any(func(entry): return int(entry.work_order)==order_id and entry.op==op_id): return {"error":L.t("This operation already has a task.")}
	var op: Dictionary=op_record(order,op_id)
	var machine_id: String=str(choice(order,op_id).machine)
	var record: Dictionary=machine(machine_id)
	var qualification: String=str(op.get("qualification",""))
	var floor_index: int=int(record.get("station",-1))
	if qualification.is_empty() and floor_index>=0: qualification=station_capability(int(main.model.s.stations[floor_index].kind))
	var pool: Dictionary=resource_pool()
	var fixture: String=str(op.get("fixture",""))
	if not fixture.is_empty() and int(pool.fixtures.get(fixture,0))<1:
		return {"error":L.dynamic("Waiting for the %s fixture." % fixture)}
	var result: Dictionary=Routes.reserve_prep(definition(),pool,{"work_order":order_id,"op":op_id,"machine":machine_id,
		"family":str(op.get("family","")),"minutes":external_minutes(op,record),"qualification":qualification,"minute":minute()})
	return result if result.has("prep") else {"error":L.dynamic(str(result.reason))}

func prep_text(prep: Dictionary) -> String:
	var state: String={"running":"preparing","ready":"ready for the changeover","used":"used at the changeover","cancelled":"cancelled, no minutes credited"}[prep.status]
	return L.f("Changeover preparation by %s · %d of %d minutes · %s",[str(prep.person),int(prep.worked_minutes),int(prep.required_minutes),L.t(state)])

## #272: what the changeover and the batch measured on the factory clock, apart from any forecast.
func measured_text(record: Dictionary, order: Dictionary) -> String:
	if record.status!="finished" or not record.has("setup_minutes"): return ""
	var due: int=int(order.get("due",-1))
	var text: String=L.f("Measured: machine held %dm · stopped setup %dm · prepared outside %dm · %d person-minutes",
		[int(record.actual_finish)-int(record.actual_start),int(record.setup_minutes),int(record.prepared_minutes),int(record.worked_minutes)+int(record.prepared_minutes)])
	if due>=0: text+=" · "+L.f("finished %dm, due %dm (%s)",[int(record.actual_finish),due,L.t("late" if int(record.actual_finish)>due else "on time")])
	return text

func task(id: int) -> Dictionary:
	var tasks: Array=definition().get("tasks",[])
	return tasks[id] if id>=0 and id<tasks.size() else {}

## production_surface.gd:skip
func skip(order_id: int, op_id: String) -> String:
	if active_tasks().any(func(entry): return int(entry.work_order)==order_id and entry.op==op_id): return L.t("This operation already has a task.")
	return L.dynamic(Routes.skip_operation(definition(),orders()[order_id],op_id))

## Starts, pauses, resumes, finishes or sends/receives outside work for a task. Finishing completes
## the operation on its work order; a failed check reopens its rework operations instead.
## production_surface.gd:act
func act(task_id: int, action: String, detail: String="") -> String:
	var record: Dictionary=task(task_id)
	if record.is_empty(): return L.t("Unknown task.")
	if record.has("required_minutes") and action in ["start","resume"]:
		if not main.model.routed_task_available(record):
			return L.t("Task resources are unavailable.")
	var order: Dictionary=orders()[int(record.work_order)]
	var issue: String=""
	match action:
		"start": issue=Routes.start_task(record,minute())
		"pause": issue=Routes.pause_task(record,minute(),detail)
		"resume": issue=Routes.resume_task(record,minute())
		"send":
			var fee: int=int(record.get("outside",{}).get("fee_cents",0))
			if record.has("outside") and record.outside.status=="not sent" and fee>0 and float(main.model.s.cash)<fee/100.0: return L.t("Not enough cash for the outside fee.")
			issue=Routes.send_outside(record,minute())
			# The fee posts once, at dispatch: send only works on an unsent task and the ledger refuses a repeated ref.
			if issue.is_empty() and fee>0: main.model.post_outside_fee(fee,int(record.id))
		"receive":
			issue=Routes.receive_outside(record,minute())
			if issue.is_empty(): issue=finish(record,order,true)
		"finish","pass","fail":
			if record.has("outside") and record.outside.status!="returned": return L.t("Outside work must return first.")
			issue=finish(record,order,action!="fail")
		_: issue=L.t("Unknown task action.")
	return L.dynamic(issue)

func finish(record: Dictionary, order: Dictionary, passed: bool) -> String:
	var op: Dictionary=op_record(order,record.op)
	if record.has("required_minutes"):
		if record.status!="running": return "Only a running task can finish."
		if int(record.worked_minutes)<int(record.required_minutes): return "Task needs more working time."
		if not main.model.routed_task_available(record): return "Task resources are unavailable."
		if order.status!="released" or record.op not in Routes.ready_ops(order_route(order),order.done):
			return "%s is not ready on work order %d." % [record.op,int(order.id)+1]
		if passed or not op.get("check",false):
			var short: Array=Routes.shortages(definition(),op,int(order.quantity))
			if not short.is_empty():
				return "Waiting for components: "+"; ".join(short.map(func(entry): return entry.text))+"."
	var good: int=Items.expected_good(order.definition.item,int(order.quantity)) if passed else 0
	if record.status=="running" or record.status=="paused":
		if record.status=="paused": Routes.resume_task(record,minute())
		var pool: Dictionary=resource_pool()
		var issue: String=Routes.finish_task(pool,record,minute(),good,int(order.quantity)-good)
		if not issue.is_empty(): return issue
	elif not record.has("outside") or record.outside.status!="returned": return L.t("Start the task first.")
	else:
		record.status="finished"
		record.actual_finish=minute()
		record.good=good
		if int(record.actual_start)<0: record.actual_start=minute()
	if op.get("check",false) and not passed:
		var reopened: Array=Routes.record_check(order_route(order),order.done,record.op,false)
		record.reopened=reopened
		return ""
	return Routes.complete_operation(definition(),order,record.op)

func task_state(record: Dictionary) -> String:
	match str(record.status):
		"reserved": return L.f("reserved at %dm · waiting to start, resources held",int(record.get("reserved_at",record.actual_start)))
		"running": return L.f("working since %dm",int(record.actual_start))
		"paused": return L.f("paused at %dm: %s",[int(record.pauses.back().from),record.pauses.back().reason])
		_: return L.f("finished at %dm · %d good, %d scrap",[int(record.actual_finish),int(record.good),int(record.scrap)])

## Ordered timeline of one work order: receiving (material issued from store), production (each
## task, reservation and wait) and dispatch (staged good quantity). Kinds name the wait or "working".
## production_surface.gd:timeline
func timeline(order_id: int) -> Array[Dictionary]:
	var entries: Array[Dictionary]=[]
	if order_id<0 or order_id>=orders().size(): return entries
	var order: Dictionary=orders()[order_id]
	entries.append({"minute":-1,"phase":"Release","kind":"released","text":L.f("Released for %s rev %d · %d pcs",[item_name(order.item),int(order.revision),int(order.quantity)])})
	for wait in waits.get(order_id,[]):
		var phase: String="Receiving" if wait.kind=="material" else ("Dispatch" if wait.kind=="downstream" else "Production")
		entries.append({"minute":int(wait.minute),"phase":phase,"kind":wait.kind,"text":L.f("Waiting (%s) at %s: %s",[L.t(wait_word(wait.kind)),L.t(str(op_record(order,wait.op).get("name",wait.op))),wait.reason])})
	for record in definition().get("tasks",[]):
		if int(record.work_order)!=order_id: continue
		var op_name: String=L.t(str(op_record(order,record.op).get("name",record.op)))
		var at: int=int(record.get("reserved_at",max(0,int(record.actual_start))))
		if not record.materials.is_empty():
			entries.append({"minute":at,"phase":"Receiving","kind":"issued","text":L.f("%s issued from %s for %s",[", ".join(record.materials.keys().map(func(id): return "%s ×%d" % [item_name(id),int(record.materials[id])])),L.t("store"),op_name])})
		var kind: String="working" if record.status=="running" else ("paused" if record.status=="paused" else ("waiting to start" if record.status=="reserved" else "finished"))
		var where: String=str(op_record(order,record.op).get("outside",{}).get("supplier","")) if record.machine=="outside" else L.t(str(machine(record.machine).get("name",record.machine)))
		var who: String=L.f("%s on %s with %s",[op_name,where,record.person])
		var text: String=L.f("%s · %s",[who,task_state(record)])
		if record.has("required_minutes"):
			text+=" · "+L.f("%d of %d working minutes",[int(record.worked_minutes),int(record.required_minutes)])
		if record.has("outside"): text+=" · "+outside_text(record)
		var measured: String=measured_text(record,order)
		if not measured.is_empty(): text+=" · "+measured
		if record.has("reopened"): text+=" · "+L.f("check failed; reopened %s",", ".join(record.reopened.map(func(id): return L.t(str(op_record(order,id).get("name",id))))))
		entries.append({"minute":at,"phase":"Production","kind":kind,"text":text})
	for prep in definition().get("preps",[]):
		if int(prep.work_order)==order_id: entries.append({"minute":int(prep.started),"phase":"Production","kind":"preparation","text":prep_text(prep)})
	if order.status=="complete":
		entries.append({"minute":minute(),"phase":"Dispatch","kind":"staged","text":L.f("%d good staged as %s for the next operation or dispatch",[int(order.get("good",0)),item_name(order.item)])})
	var stable: Array=entries.duplicate()
	entries.sort_custom(func(a,b): return a.minute<b.minute if a.minute!=b.minute else stable.find(a)<stable.find(b))
	return entries

func wait_word(kind: String) -> String:
	match kind:
		"material": return "material"
		"operator": return "qualified operator"
		"machine": return "machine"
		"fixture": return "fixture"
		"downstream": return "downstream buffer full"
		"components": return "components"
	return kind

func outside_text(record: Dictionary) -> String:
	var outside: Dictionary=record.outside
	match str(outside.status):
		"not sent": return L.f("outside work not sent · %dm lead",int(outside.lead_minutes))
		"sent":
			var text: String=L.f("sent outside · due back at %dm",int(outside.return_due))
			if int(outside.get("due",-1))>=0 and int(outside.return_due)>int(outside.due): text+=" · "+L.f("misses the due time of %dm",int(outside.due))
			return text
	if int(outside.get("due",-1))>=0 and int(outside.get("returned_at",0))>int(outside.due): return L.f("returned late at %dm, due %dm",[int(outside.returned_at),int(outside.due)])
	return L.t("returned from outside processing")

# ---------------------------------------------------------------- revisions and release (HF-01, MF-009)

## production_surface.gd:set_default
func set_default(item_id: String, revision: int) -> String:
	var item: Dictionary=Items.find(definition().get("items",[]),item_id)
	if item.is_empty(): return L.t("Unknown item.")
	var issue: String=Routes.change_default(definition(),item_id,revision,minute())
	if not issue.is_empty(): return L.dynamic(issue)
	return L.f("%s: future work orders use rev %d. Released orders keep their approved revision.",[item.name,revision])

## Engineering changes (MF-035): what a changed revision still needs before its first release, and its dated review.
func change_block(lines: Array, reopen: Callable) -> void:
	var changes: Array=definition().get("changes",[])
	if changes.is_empty(): return
	lines.append(L.t("ENGINEERING CHANGES"))
	if main.model.is_business(): add_placed_machines(definition().machines)
	for index in changes.size():
		var change: Dictionary=changes[index]
		var item: Dictionary=Items.find(definition().items,change.item)
		var head: String=L.f("%s rev %d to rev %d",[item.get("name",change.item),int(change.from),int(change.revision)])
		if int(change.released)<0:
			var record: Dictionary=Items.revision(item,int(change.revision))
			var check: Dictionary=Routes.readiness(definition(),record,Routes.find_route(definition(),record.route),1,operators(),bill_stock())
			lines.append("  "+L.f("%s · not released · for one piece: tooling %s · skills %s · materials %s",[head,ready_text(check.tooling),ready_text(check.skills),ready_text(check.materials)]))
		elif change.has("review"):
			lines.append("  "+L.f("%s · released at %dm · reviewed at %dm by %s: %s",[head,int(change.released),int(change.review.minute),change.review.by,L.dynamic(change.review.note)]))
		else:
			lines.append("  "+L.f("%s · released at %dm · review due at %dm",[head,int(change.released),int(change.review_due)]))
			var row: int=index
			main.report_dialogs.report_link(L.f("Review the change to %s",item.get("name",change.item)),func():
				var worker: String=str(main.model.s.workers[0].name) if not main.model.s.workers.is_empty() else L.t("Quality lead")
				var issue: String=Routes.review_change(definition(),row,worker,"Output, time and cost checked against the old revision.",minute())
				main.answer(issue,L.t("Review recorded."))
				reopen.call())

## Usable ledger stock of each item's default revision, or null on a site without a ledger.
func bill_stock():
	if not main.model.s.has(Inventory.KEY): return null
	var book: Dictionary=main.model.s[Inventory.KEY]
	var stock: Dictionary={}
	for item in definition().items: stock[item.id]=Inventory.on_hand(book,"%s@%d" % [item.id,int(item.default_revision)],minute())
	return stock

func ready_text(missing: Array) -> String:
	return L.t("ready") if missing.is_empty() else "; ".join(missing.map(func(text): return L.dynamic(text)))

## A campaign has no authored production block: its planned product becomes the first item revision, with the
## placed machines as the machines a changed revision is readiness-checked against (#21).
func planned_product() -> String:
	var plan: Dictionary=main.model.s.get("business",{}).get("product_plan",{})
	return Model.Catalog.product_id(int(plan.sector),int(plan.module)) if plan.has("module") else ""

func planned_product_missing() -> bool:
	return not planned_product().is_empty() and Items.find(definition().get("items",[]),planned_product()).is_empty()

## Straight to the drawing of the product this business sells (#989), from the product configurator.
func draw_planned_product() -> void:
	var said: String=setup_revisions()
	if not said.is_empty(): main.set_status(said)
	open()
	if not planned_product_missing(): open_route_builder(planned_product(),-1)

func setup_revisions() -> String:
	if not main.model.is_business() or not planned_product_missing(): return ""
	var plan: Dictionary=main.model.s.business.product_plan
	var made: Dictionary=Model.Catalog.item_definition(int(plan.sector),int(plan.module),maxi(1,int(plan.revision)),Model.TYPES,Model.DURATIONS,plan.get("simplified",false),Model.Catalog.chapter_steps(main.model.s))
	if has_definition():
		if definition().items.size()+made.items.size()>Items.MAX_ITEMS or definition().routes.size()>=Routes.MAX_ROUTES: return L.t("This site already keeps as many products as it can.")
		for item in made.items:
			if Items.find(definition().items,item.id).is_empty(): definition().items.append(item)
		definition().routes.append_array(made.routes)
		return L.t("Revisions are set up. Release a work order, or create a new revision first.")
	add_placed_machines(made.machines)
	var issue: String=Routes.configure(main.model,{"items":made.items,"routes":made.routes,"machines":made.machines})
	if not issue.is_empty(): return L.dynamic(issue)
	return L.t("Revisions are set up. Release a work order, or create a new revision first.")

## Campaign readiness reads only the recorded machines, so every placed machine without a record (matched by
## name, as station_for does) is recorded: at setup and again before readiness is shown or a release is made.
func add_placed_machines(list: Array) -> void:
	for index in main.model.s.stations.size():
		var record: Dictionary=derived_machine(index)
		record.erase("derived")
		if list.size()>=Routes.MAX_MACHINES or list.any(func(other): return other.name==record.name): continue
		var number: int=index+1
		while list.any(func(other): return other.id==record.id):
			number+=1
			record.id="station-%d" % number
		list.append(record)

## A new revision copied from the default one with `fields` changed. Made the default through change_default,
## so its first release is readiness-checked like any other engineering change.
func new_revision(item_id: String, fields: Dictionary, make_default: bool) -> String:
	var item: Dictionary=Items.find(definition().get("items",[]),item_id)
	if item.is_empty(): return L.t("Unknown item.")
	var record: Dictionary=Items.revision(item,int(item.default_revision)).duplicate(true)
	record.merge(fields,true)
	var issue: String=Items.add_revision(item,record,false)
	if not issue.is_empty(): return L.dynamic(issue)
	var number: int=int(item.revisions.back().revision)
	if not make_default: return L.f("Saved %s rev %d. New work orders still use rev %d.",[item.name,number,int(item.default_revision)])
	issue=Routes.change_default(definition(),item_id,number,minute())
	return L.dynamic(issue) if not issue.is_empty() else L.f("Saved %s rev %d. New work orders will be built to it.",[item.name,number])

## A route's operations as boxes for the diagram builder; a repeated name is numbered.
func route_task(route: Dictionary) -> Dictionary:
	var seen: Dictionary={}
	var nodes: Array=[]
	for op in route.get("ops",[]):
		seen[op.name]=int(seen.get(op.name,0))+1
		nodes.append({"id":op.id,"label":L.t(op.name)+(" %d" % seen[op.name] if seen[op.name]>1 else "")})
	return {"nodes":nodes,"meaning":"order"}

## Saves the drawn operations as a new route and a revision built to it (#989). `draft` is the route with the player's
## own operations added or taken out. "" or why it was refused.
func save_drawn_route(item_id: String, drawn: Array, make_default: bool, draft: Dictionary={}) -> String:
	var item: Dictionary=Items.find(definition().get("items",[]),item_id)
	var current: Dictionary=Routes.find_route(definition(),str(Items.revision(item,int(item.default_revision)).route))
	var task: Dictionary=route_task(current)
	var route: Dictionary=Routes.redrawn(current if draft.is_empty() else draft,drawn)
	if Routes.op_index(route).keys()==Routes.op_index(current).keys() and Diagram.meaning_of(task,drawn)==Diagram.meaning_of(task,Routes.links(current)): return L.t("That is the order you already use.")
	var refused: Array=Routes.drawing_issue(route)
	if not refused.is_empty(): return L.f(refused[0],refused.slice(1).map(func(name): return L.t(name)))
	Routes.aim_rework(route)
	if definition().routes.size()>=Routes.MAX_ROUTES: return L.f("This site already has %d routes.",Routes.MAX_ROUTES)
	var number: int=1
	while not Routes.find_route(definition(),"drawn-%d" % number).is_empty(): number+=1
	route.id="drawn-%d" % number
	route.drawn=true
	var issue: String=Routes.route_issue(route)
	if not issue.is_empty(): return L.dynamic(issue)
	var revisions: int=item.revisions.size()
	definition().routes.append(route)
	var result: String=new_revision(item_id,{"route":route.id},make_default)
	if item.revisions.size()==revisions:
		definition().routes.pop_back()
		return result
	main.set_status(result)
	return ""

## What a drawing does to one piece and, in a campaign, to the customer orders of the next shift.
func drawing_effect(item_id: String, current: Dictionary, route: Dictionary) -> String:
	var now: Dictionary=Routes.span(current)
	var next: Dictionary=Routes.span(route)
	var lines: Array[String]=[L.f("One piece: %dm of work, finished in %dm at the soonest (%dm the way you build it now).",[next.work,next.earliest,now.earliest])]
	if main.model.is_business():
		var plan: Dictionary=main.model.s.business.product_plan
		var steps: Array=[]
		if item_id==planned_product(): steps=Model.Catalog.steps_of(route,int(plan.sector),int(plan.module),plan.get("simplified",false),Model.TYPES,Model.Catalog.chapter_steps(main.model.s))
		if steps.is_empty(): lines.append(L.t("Customer orders keep the standard order for this product."))
		else: lines.append(L.f("Customer orders from the next shift go one operation at a time: %s.",[" → ".join(steps.map(func(kind): return L.t(Model.TYPES[kind])))]))
		for kind in Model.TYPES.size():
			if kind in steps and not main.model.s.stations.any(func(station): return int(station.kind)==kind): lines.append(L.f("No %s machine on the floor yet: customer orders would wait there.",[L.t(Model.TYPES[kind])]))
	return "\n".join(lines)

func open_route_builder(item_id: String, focus_station: int) -> void:
	var item: Dictionary=Items.find(definition().items,item_id)
	var current: Dictionary=Routes.find_route(definition(),str(Items.revision(item,int(item.default_revision)).route))
	var work: Dictionary={"draft":current.duplicate(true)}
	var dialog=ConfirmationDialog.new()
	dialog.title=L.f("Operations of %s",item.name)
	dialog.ok_button_text=L.t("Save revision")
	dialog.dialog_hide_on_ok=false # A refused drawing stays open to be put right.
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var effect=Label.new()
	effect.name="Effect"
	effect.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var intro=Label.new()
	intro.text=L.t("Link what must finish before what. Operations with no link between them can run at the same time on different machines.")
	intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(intro)
	body.add_child(effect)
	var scroll=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.follow_focus=true
	scroll.custom_minimum_size=Vector2(620,260) # Without a height of its own the drawing collapses to nothing.
	body.add_child(scroll)
	var column=VBoxContainer.new()
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var tools=HBoxContainer.new()
	column.add_child(tools)
	var kinds=OptionButton.new()
	kinds.name="NewOperation"
	kinds.accessibility_name=L.t("Operation to add")
	for kind in Model.TYPES.size(): kinds.add_item(L.t(Model.TYPES[kind])+" · "+L.duration(Model.DURATIONS[kind]),kind)
	kinds.select(kinds.get_item_index(Model.INSPECTION))
	tools.add_child(kinds)
	var builder=preload("res://game/ui/diagram_builder.gd").new()
	builder.name="Operations"
	builder.links=Routes.links(current)
	var removals=HBoxContainer.new()
	var show_removals=func(redraw: Callable) -> void:
		for node in removals.get_children(): node.queue_free()
		for op in work.draft.ops:
			if not op.get("added",false): continue
			var gone: String=op.id
			var button=tool_button(removals,L.f("Take out %s",[builder.names[gone]]))
			button.pressed.connect(func():
				var links: Array=Diagram.without(builder.links,gone)
				work.draft.ops=work.draft.ops.filter(func(other): return other.id!=gone)
				builder.set_nodes(route_task(work.draft).nodes,links)
				kinds.grab_focus()
				redraw.call(redraw))
	tool_button(tools,L.t("Add operation")).pressed.connect(func():
		var kind: int=kinds.get_selected_id()
		var draft: Dictionary=Routes.redrawn(work.draft,builder.links)
		if Routes.add_op(draft,Model.TYPES[kind],Model.DURATIONS[kind],kind==Model.INSPECTION).is_empty():
			effect.text=L.f("A route has at most %d operations.",[Routes.MAX_OPS])
			return
		work.draft=draft
		builder.set_nodes(route_task(draft).nodes,Routes.links(draft))
		show_removals.call(show_removals))
	column.add_child(removals)
	builder.changed.connect(func(): effect.text=drawing_effect(item_id,current,Routes.redrawn(work.draft,builder.links)))
	column.add_child(builder)
	builder.setup(route_task(current))
	show_removals.call(show_removals)
	var default_box=CheckBox.new()
	default_box.name="make_default"
	default_box.text=L.t("Build new work orders to it")
	default_box.button_pressed=true
	body.add_child(default_box)
	dialog.confirmed.connect(func():
		var refused: String=save_drawn_route(item_id,builder.links,default_box.button_pressed,work.draft)
		if not refused.is_empty():
			effect.text=refused
			return
		dialog.queue_free()
		show_page(focus_station))
	Dialogs.present(main,dialog,Vector2i(760,560))

func tool_button(row: Control, text: String) -> Button:
	var button=Button.new()
	button.text=text
	button.custom_minimum_size.y=44
	row.add_child(button)
	return button

func open_revision(item_id: String, focus_station: int) -> void:
	var item: Dictionary=Items.find(definition().items,item_id)
	var record: Dictionary=Items.revision(item,int(item.default_revision))
	var dialog=ConfirmationDialog.new()
	dialog.title=L.f("New revision of %s",item.name)
	dialog.ok_button_text=L.t("Save revision")
	var grid=GridContainer.new()
	grid.columns=2
	dialog.add_child(grid)
	var spin=func(id: String, text: String, value: int, low: int, high: int) -> SpinBox:
		var caption=Label.new()
		caption.text=text
		grid.add_child(caption)
		var box=SpinBox.new()
		box.name=id
		box.min_value=low
		box.max_value=high
		box.value=value
		box.accessibility_name=text
		grid.add_child(box)
		return box
	var yield_box: SpinBox=spin.call("yield_percent",L.t("Expected yield %"),int(record.yield_percent),1,100)
	var sizes: Array=[]
	for axis in 3: sizes.append(spin.call("dim_%d" % axis,L.t(["Length cm","Width cm","Height cm"][axis]),int(record.dims_cm[axis]),1,Items.MAX_CM))
	var mass: SpinBox=spin.call("mass_kg",L.t("Mass kg"),int(record.mass_kg),1,Items.MAX_KG)
	var lines: Array=[]
	for index in record.bom.size(): lines.append(spin.call("bom_%d" % index,L.f("%s per piece",item_name(record.bom[index].item)),int(record.bom[index].qty),1,1000))
	var caption=Label.new()
	caption.text=L.t("Route")
	grid.add_child(caption)
	var routes: Array=definition().routes.map(func(route): return route.id)
	var route=OptionButton.new()
	route.name="route"
	route.accessibility_name=caption.text
	for id in routes: route.add_item("%s: %s" % [id,route_text(Routes.find_route(definition(),id))]) # an id alone says nothing about the work
	route.clip_text=true
	route.fit_to_longest_item=false
	route.custom_minimum_size.x=320
	route.select(maxi(0,routes.find(record.route)))
	grid.add_child(route)
	grid.add_child(Control.new())
	var default_box=CheckBox.new()
	default_box.name="make_default"
	default_box.text=L.t("Build new work orders to it")
	default_box.button_pressed=true
	grid.add_child(default_box)
	dialog.confirmed.connect(func():
		var bom: Array=record.bom.duplicate(true)
		for index in bom.size(): bom[index].qty=int(lines[index].value)
		var fields: Dictionary={"yield_percent":int(yield_box.value),"dims_cm":sizes.map(func(box): return int(box.value)),"mass_kg":int(mass.value),"bom":bom}
		if route.selected>=0: fields.route=routes[route.selected]
		main.set_status(new_revision(item_id,fields,default_box.button_pressed))
		dialog.queue_free()
		show_page(focus_station)
	)
	Dialogs.present(main,dialog,Vector2i(420,360))

## production_surface.gd:release
func release(item_id: String, quantity: int, due: int=-1) -> Dictionary:
	if main.model.is_business() and has_definition(): add_placed_machines(definition().machines)
	var order: Dictionary=Routes.release_work_order(definition(),item_id,quantity,-1,operators(),minute(),bill_stock())
	if order.has("error"): return {"error":L.dynamic(order.error)}
	order.due=due if due>=0 else minute()+DEFAULT_LEAD
	return order

## Release in lots: one work order per lot through the same release (#1258).
func release_lots(item_id: String, quantity: int, lot: int, due: int=-1) -> Dictionary:
	if main.model.is_business() and has_definition(): add_placed_machines(definition().machines)
	var result: Dictionary=Routes.release_lots(definition(),item_id,quantity,lot,-1,operators(),minute(),bill_stock())
	if result.has("error"): return {"error":L.dynamic(result.error)}
	for order in result.orders: order.due=due if due>=0 else minute()+DEFAULT_LEAD
	return result

## One lot against the chosen lot size: setup, first delivery, finish and expected scrap, and what the split gives up (#1258).
func lot_lines(item_id: String, quantity: int, lot: int) -> Array[String]:
	var lines: Array[String]=[]
	var runs: Array=[]
	for size in [quantity,lot]:
		var run: Dictionary=Routes.lot_run(definition(),machines(),item_id,quantity,int(size),minute(),operators())
		if run.has("error"): return [L.dynamic(run.error)]
		runs.append(run)
		lines.append(L.f("%d lot(s) of up to %d · setup %dm · first delivery at %dm · all done at %dm · expected scrap %d of %d",[run.lots.size(),int(run.lots[0]),int(run.setup_minutes),int(run.first_delivery),int(run.last_finish),int(run.expected_scrap),quantity]))
	if runs[1].lots.size()>1:
		lines.append(L.f("The split gives up: setup %+dm · first delivery %+dm · all done %+dm · expected scrap %+d",[int(runs[1].setup_minutes)-int(runs[0].setup_minutes),int(runs[1].first_delivery)-int(runs[0].first_delivery),int(runs[1].last_finish)-int(runs[0].last_finish),int(runs[1].expected_scrap)-int(runs[0].expected_scrap)]))
	return lines

# ---------------------------------------------------------------- clipboard pages

func open(focus_station: int=-1) -> void:
	main.report_dialogs.clear_report_links()
	show_page(focus_station)
	main.report_dialogs.open_detail_report()

## The PRODUCTION ROUTING clipboard: the selected machine first, then items and revisions, machines,
## work orders, staging and outside work, with release, default, reservation and batch-plan actions.
## production_surface.gd:show_page
func show_page(focus_station: int=-1) -> void:
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("PRODUCTION ROUTING")
	var lines: Array[String]=[]
	if not has_definition():
		main.report_text.text=L.t("This site has no production definition. Load a workplace scenario with a production block to plan item revisions, routes and machine capabilities.")
		if main.model.is_business():
			var plan: Dictionary=main.model.s.business.product_plan
			main.report_text.text=L.t("Set up revisions to change how your product is built: each work order keeps the revision it was released at.")
			main.report_dialogs.report_link(L.f("Set up revisions for %s",L.t(Model.Catalog.NAMES[int(plan.sector)][0])),func(): main.set_status(setup_revisions()); show_page(focus_station))
		return
	var reopen=func(): show_page(focus_station)
	if focus_station>=0 and focus_station<main.model.s.stations.size():
		var record: Dictionary=station_machine(focus_station)
		lines.append(L.f("MACHINE · %s",L.t(record.name)))
		lines.append("  "+L.f("Capabilities %s · envelope %s cm · %d kg · %s",[", ".join(record.capabilities),dims(record.envelope_cm),int(record.max_kg),L.t("available") if record.get("available",true) else L.f("unavailable (%s)",L.t(str(record.get("unavailable_reason","offline"))))]))
		for row in station_rows(focus_station): lines.append("  "+row.text)
		if batch_plans(record.id).size()>0:
			var id: String=record.id
			main.report_dialogs.report_navigation_link(L.f("Compare batch plans on %s",L.t(record.name)),reopen,func(): show_plans(id,focus_station))
		lines.append("")
	change_block(lines,reopen)
	if main.model.is_business() and planned_product_missing():
		var plan: Dictionary=main.model.s.business.product_plan
		main.report_dialogs.report_link(L.f("Set up revisions for %s",L.t(Model.Catalog.MODULES[int(plan.module)].name)),func(): main.set_status(setup_revisions()); show_page(focus_station))
	lines.append(L.t("ITEMS AND REVISIONS"))
	for item in definition().items:
		lines.append_array(item_lines(item))
		if item.kind=="manufactured":
			var id: String=item.id
			for record in item.revisions:
				var number: int=int(record.revision)
				if number!=int(item.default_revision):
					main.report_dialogs.report_link(L.f("Make %s rev %d the default for future orders",[item.name,number]),func(): main.set_status(set_default(id,number)); show_page(focus_station))
			main.report_dialogs.report_link(L.f("Release a work order for %s (rev %d)",[item.name,int(item.default_revision)]),func(): open_release(id,focus_station))
			main.report_dialogs.report_link(L.f("New revision of %s…",item.name),func(): open_revision(id,focus_station))
			main.report_dialogs.report_link(L.f("Draw the operations of %s…",item.name),func(): open_route_builder(id,focus_station))
			if item.revisions.size()>1: main.report_dialogs.report_navigation_link(L.f("Compare waste and resources for %s",item.name),reopen,func(): show_resources(id))
	lines.append("")
	lines.append(L.t("MACHINES"))
	for record in machines():
		var state: String=L.t("available") if record.get("available",true) else L.f("unavailable (%s)",L.t(str(record.get("unavailable_reason","offline"))))
		lines.append(L.f("  %s · %s · %s cm · %d kg · %s/h · %s",[L.t(record.name),", ".join(record.capabilities),dims(record.envelope_cm),int(record.max_kg),L.money(int(record.get("hourly_cost",0))),state]))
	lines.append("")
	lines.append(L.t("WORK ORDERS"))
	if orders().is_empty(): lines.append("  "+L.t("No work orders released yet."))
	for order in orders():
		lines.append_array(order_lines(order))
		var order_id: int=int(order.id)
		main.report_dialogs.report_navigation_link(L.f("Timeline for WO %d",order_id+1),reopen,func(): show_timeline(order_id,focus_station))
	lines.append("")
	if main.model.s.has(Model.FiveS.KEY):
		main.report_dialogs.report_navigation_link(L.t("Workplace organisation (5S)"),reopen,func(): show_five_s(focus_station))
	var staged: Dictionary=definition().get("staging",{})
	lines.append(L.f("STAGING · %s",", ".join(staged.keys().map(func(id): return "%s %d" % [item_name(id),int(staged[id])])) if not staged.is_empty() else L.t("nothing staged")))
	main.report_text.text="\n".join(lines)

## ACC-1543 (MF-041): the same good pieces by each revision's route.
func show_resources(item_id: String) -> void:
	main.report_dialogs.clear_report_links()
	var item: Dictionary=Items.find(definition().items,item_id)
	var lines: Array[String]=[L.f("WASTE AND RESOURCES · %d good %s",[Resources.GOOD,item.name])]
	var priced: Dictionary=main.model.s.get(Inventory.KEY,{}).get("items",{})
	var rows: Array=[]
	var assumed: Array=[]
	var exceptions: Array=[]
	for record in item.revisions:
		var row: Dictionary=Resources.footprint(definition(),priced,item_id,int(record.revision))
		if row.has("error"):
			exceptions.append(L.f("Rev %d: %s",[int(record.revision),L.dynamic(row.error)]))
			continue
		rows.append(row)
		lines.append("")
		lines.append(L.f("Rev %d · %d%% yield · start %d, scrap %d (%d kg)",[row.revision,row.yield_percent,row.started,row.scrap,row.scrap_kg]))
		lines.append("  "+L.f("%dm machine time · %.1f kWh · material %s · machine %s",[row.machine_minutes,row.energy_kwh,L.money(roundi(row.material_cost)),L.money(roundi(row.machine_cost))]))
		lines.append("  "+L.f("%d bought parts to store and issue · %.0f L water · %dm outsourced lead time",[row.parts_stored,row.water_l,row.outsourced_minutes]))
		for name in row.assumed:
			if name not in assumed: assumed.append(name)
		for text in row.exceptions: exceptions.append(L.f("Rev %d: %s",[row.revision,L.dynamic(text)]))
	if rows.size()>1:
		var was: Dictionary=rows[0]
		var now: Dictionary=rows[-1]
		lines.append("")
		lines.append(L.f("Rev %d against rev %d: %+d scrapped pieces · %+dm · %+.1f kWh · total cost %s",[now.revision,was.revision,now.scrap-was.scrap,now.machine_minutes-was.machine_minutes,
			now.energy_kwh-was.energy_kwh,L.signed_money(roundi(now.material_cost+now.machine_cost-was.material_cost-was.machine_cost))]))
	lines.append("")
	lines.append(L.f("Assumptions: yield is the revision's declared figure, not measured; electricity is %.1f kW while a machine is occupied; water counts only where an operation declares litres per piece.",Resources.Rollup.MACHINE_KW))
	if not assumed.is_empty(): lines.append(L.f("Times not measured: %s",", ".join(assumed)))
	for text in exceptions: lines.append(L.f("Exception: %s",text))
	main.report_text.text="\n".join(lines)

## Workplace organisation screen: measured search minutes, process and outcome scored apart, and the five practices as actions.
## production_surface.gd:show_five_s
func show_five_s(focus_station: int=-1) -> void:
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("WORKPLACE ORGANISATION")
	var F=Model.FiveS
	var model=main.model
	main.report_text.text="
".join(F.page_lines(model.s))
	var shown: int=model.s.hash()
	var act=func(message: String): main.answer(message if model.s.hash()==shown else "",message); show_five_s(focus_station)
	for area in model.s[F.KEY].areas:
		var area_id: String=area.id
		for item in area.items:
			var item_id: String=item.id
			if item.state=="floor": main.report_dialogs.report_link(L.f("Sort: red-tag %s",L.t(item.name)),func(): act.call(F.sort(model,area_id,item_id)))
			if item.state=="floor" and F.needed(item) and not item.placed: main.report_dialogs.report_link(L.f("Set in order: give %s a location",L.t(item.name)),func(): act.call(F.set_in_order(model,area_id,item_id)))
			if item.state=="tagged":
				main.report_dialogs.report_link(L.f("Dispose of %s",L.t(item.name)),func(): act.call(F.dispose(model,area_id,item_id)))
				main.report_dialogs.report_link(L.f("Return %s to the floor",L.t(item.name)),func(): act.call(F.restore(model,area_id,item_id)))
		main.report_dialogs.report_link(L.f("Shine: clean and inspect %s",L.t(area.name)),func(): act.call(F.shine(model,area_id)))
		main.report_dialogs.report_link(L.f("Audit %s (standardise, sustain)",L.t(area.name)),func(): act.call(F.audit(model,area_id)))
	main.report_dialogs.report_link(L.t("Back to production routing"),func(): show_page(focus_station))
	main.report_dialogs.open_detail_report()

func open_release(item_id: String, focus_station: int) -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title=L.t("Release work order")
	dialog.ok_button_text=L.t("Release")
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var quantity=SpinBox.new()
	quantity.min_value=1
	quantity.max_value=10000
	quantity.value=2
	quantity.prefix=L.t("Pieces")
	body.add_child(quantity)
	var due=SpinBox.new()
	due.min_value=0
	due.max_value=100000
	due.value=minute()+DEFAULT_LEAD
	due.prefix=L.t("Due at minute")
	body.add_child(due)
	var lot=SpinBox.new()
	lot.min_value=0
	lot.max_value=10000
	lot.prefix=L.t("Lot size (0 = one lot)")
	body.add_child(lot)
	var preview=Label.new()
	body.add_child(preview)
	var refresh=func(_value: float=0.0): preview.text="\n".join(lot_lines(item_id,int(quantity.value),int(lot.value)))
	quantity.value_changed.connect(refresh)
	lot.value_changed.connect(refresh)
	dialog.confirmed.connect(func():
		if int(lot.value)>0 and int(lot.value)<int(quantity.value):
			var split: Dictionary=release_lots(item_id,int(quantity.value),int(lot.value),int(due.value))
			main.answer(split.get("error",""),L.f("Released %d work orders for %s.",[split.get("orders",[]).size(),item_name(item_id)]))
			dialog.queue_free()
			show_page(focus_station)
			return
		var order: Dictionary=release(item_id,int(quantity.value),int(due.value))
		main.answer(order.get("error",""),L.f("Released WO %d for %s rev %d.",[int(order.get("id",0))+1,item_name(item_id),int(order.get("revision",0))]))
		dialog.queue_free()
		show_page(focus_station)
	)
	Dialogs.present(main,dialog,Vector2i(360,140))

## In house against outside for each unreserved outside operation that is ready (#1268).
func outsourcing_lines(order: Dictionary) -> Array[String]:
	var lines: Array[String]=[]
	if order.status!="released": return lines
	for op_id in Routes.ready_ops(order_route(order),order.done):
		var op: Dictionary=op_record(order,op_id)
		if not op.has("outside") or active_tasks().any(func(task_entry): return int(task_entry.work_order)==int(order.id) and task_entry.op==op_id): continue
		var compared: Dictionary=Routes.compare_outsourcing(op.outside,int(order.quantity),minute(),int(order.get("due",-1)))
		lines.append("")
		lines.append(L.f("IN HOUSE OR OUTSIDE · %s",L.t(op.name)))
		lines.append("  "+L.f("In house: %dm on the machine · done at %dm · %s",[int(compared.in_house.minutes),int(compared.in_house.finish),L.t("late" if compared.in_house.late else "on time")]))
		lines.append("  "+L.f("Outside at %s: fee %s · back and inspected in %dm · done at %dm · %s · frees %dm of machine time",[op.outside.supplier,L.money_cents(int(compared.outside.fee)/100.0),int(compared.outside.minutes),int(compared.outside.finish),L.t("late" if compared.outside.late else "on time"),int(compared.outside.freed_minutes)]))
	return lines

## The order's recorded work against the clock; null until something has started.
func timeline_chart(order_id: int):
	var rows: Array=[]
	for record in definition().get("tasks",[]):
		if int(record.work_order)!=order_id or int(record.actual_start)<0: continue
		var open: bool=int(record.actual_finish)<0
		rows.append({"name":L.t(str(op_record(orders()[order_id],record.op).get("name",record.op))),"from":int(record.actual_start),"to":minute() if open else int(record.actual_finish),"open":open})
	if rows.is_empty(): return null
	return PageChart.spans(L.t("Recorded work against the clock"),rows,waits.get(order_id,[]).map(func(wait): return int(wait.minute)),minute())

## One work order's timeline, stepped an entry at a time, with reservation and task actions.
## production_surface.gd:show_timeline
func show_timeline(order_id: int, focus_station: int=-1) -> void:
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("ORDER TIMELINE")
	var order: Dictionary=orders()[order_id]
	var entries: Array[Dictionary]=timeline(order_id)
	var step: int=clampi(int(steps.get(order_id,entries.size()-1)),0,entries.size()-1)
	steps[order_id]=step
	var lines: Array[String]=order_lines(order)
	lines.append("")
	var current: Dictionary=entries[step]
	lines.append(L.f("Step %d of %d · %s · %s",[step+1,entries.size(),L.t(current.phase),L.t(current.kind)]))
	lines.append("  "+current.text)
	lines.append("")
	for index in entries.size():
		var entry: Dictionary=entries[index]
		lines.append(L.f("%s %s · %s · %s",["»" if index==step else " ",("%dm" % entry.minute) if entry.minute>=0 else "—",L.t(entry.phase),entry.text]))
	lines.append_array(outsourcing_lines(order))
	main.report_text.text="\n".join(lines)
	main.session_panels.add_chart(timeline_chart(order_id),L.t("No work has started on this order yet, so there is no timeline to draw."))
	var previous: Button=main.report_dialogs.report_link(L.t("Previous step"),func(): steps[order_id]=maxi(0,step-1); show_timeline(order_id,focus_station))
	previous.disabled=step==0
	var following: Button=main.report_dialogs.report_link(L.t("Next step"),func(): steps[order_id]=mini(entries.size()-1,step+1); show_timeline(order_id,focus_station))
	following.disabled=step>=entries.size()-1
	if order.status=="released":
		for op_id in Routes.ready_ops(order_route(order),order.done):
			var id: String=op_id
			if active_tasks().any(func(task_entry): return int(task_entry.work_order)==order_id and task_entry.op==id): continue
			main.report_dialogs.report_link(L.f("Reserve %s",L.t(op_record(order,id).name)),func():
				var result: Dictionary=reserve(order_id,id)
				main.answer(result.get("reason",result.get("error","")),L.f("Reserved %s.",L.t(op_record(order,id).name)))
				steps.erase(order_id)
				show_timeline(order_id,focus_station)
			)
			if op_record(order,id).get("optional",false):
				main.report_dialogs.report_link(L.f("Skip %s (optional)",L.t(op_record(order,id).name)),func():
					var issue: String=skip(order_id,id)
					main.answer(issue,L.f("Skipped %s.",L.t(op_record(order,id).name)))
					steps.erase(order_id)
					show_timeline(order_id,focus_station)
				)
			var picked: String=str(choice(order,id).get("machine",""))
			if external_minutes(op_record(order,id),machine(picked))>0 and active_tasks().any(func(entry): return entry.machine==picked and entry.status!="reserved") \
				and not Routes.open_preps(definition()).any(func(prep): return prep.machine==picked):
				main.report_dialogs.report_link(L.f("Prepare the %s changeover (%dm outside the machine)",[L.t(op_record(order,id).name),external_minutes(op_record(order,id),machine(picked))]),func():
					var result: Dictionary=prepare(order_id,id)
					main.answer(result.get("error",""),L.t("Preparer assigned. The minutes count on the factory clock."))
					steps.erase(order_id)
					show_timeline(order_id,focus_station)
				)
	for record in definition().get("tasks",[]):
		if int(record.work_order)!=order_id or record.status=="finished": continue
		var task_id: int=int(record.id)
		var name: String=L.t(str(op_record(order,record.op).get("name",record.op)))
		var actions: Array=[]
		match str(record.status):
			"reserved": actions=[["send","Send %s outside"]] if record.has("outside") else [["start","Start %s"]]
			"running": actions=[["pause","Pause %s"]]+([["pass","Record %s passed"],["fail","Record %s failed"]] if op_record(order,record.op).get("check",false) else [["finish","Finish %s"]])
			"paused": actions=[["resume","Resume %s"]]
		if record.has("outside") and record.outside.status=="sent": actions=[["receive","Receive %s from outside"]]
		for action in actions:
			var verb: String=action[0]
			main.report_dialogs.report_link(L.f(action[1],name),func():
				var issue: String=act(task_id,verb,L.t("Paused by the owner"))
				main.answer(issue,L.f("%s updated.",name))
				steps.erase(order_id)
				show_timeline(order_id,focus_station)
			)
	main.report_dialogs.report_link(L.t("Back to production routing"),func(): show_page(focus_station))

## Batch plans for one machine with a choose action each (HF-05, MF-013).
## production_surface.gd:show_plans
func show_plans(machine_id: String, focus_station: int=-1, preparer: bool=false) -> void:
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("BATCH PLANS")
	var lines: Array[String]=[L.f("%s · queued batches compared",L.t(str(machine(machine_id).get("name",machine_id)))),""]
	lines.append(L.t("Forecast with a preparer for each later changeover.") if preparer else L.t("Forecast with every setup stopping the machine."))
	lines.append("")
	main.report_dialogs.report_link(L.t("Forecast without a preparer") if preparer else L.t("Forecast with a preparer"),func(): show_plans(machine_id,focus_station,not preparer))
	for plan in batch_plans(machine_id,preparer):
		lines.append_array(plan_lines(machine_id,plan))
		lines.append("")
		var name: String=plan.name
		main.report_dialogs.report_link(L.f("Use plan: %s",L.t(name)),func(): main.set_status(choose_plan(machine_id,name)); show_plans(machine_id,focus_station,preparer))
	main.report_text.text="\n".join(lines)
	main.report_dialogs.report_link(L.t("Back to production routing"),func(): show_page(focus_station))

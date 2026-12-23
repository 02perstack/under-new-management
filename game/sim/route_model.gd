extends RefCounted
## Production definition core (ACC-130 to ACC-137). Model and schema only; the live
## floor still runs the stage routes, and the production surface shows these records in the game.
##
## state.production_definition = {
##   "items":       item master records (item_master.gd),
##   "routes":      [{"id","revision","ops":[operation]}],
##   "machines":    [capability records: id, name, group, capabilities, envelope_cm, max_kg, fixtures, tools,
##                   tolerance_class, batch, available, hourly_cost],
##   "work_orders": released orders, each holding a frozen copy of its item revision and route,
##   "staging":     {item id: staged good quantity},
##   "tasks":       reservations with actual start, finish, pauses, counts and material location,
##   "changes":     optional engineering changes {item, from, revision, raised, released, review_due, review} }
##
## Operation: id, name, capability, predecessors, optional, check, rework_to, repeat, family,
## time {setup, cleanup, first_piece, load, unload, cycle, external_setup, per, source}, overrides {machine id or
## "group:<name>": partial time}, changeover {family: setup minutes}, batch [min, max], fixture, tool,
## tolerance_class, qualification, orientation ("any"|"fixed"), outside {lead_minutes}, consumes [{item, qty}].

const Items=preload("res://game/sim/item_master.gd")
const Diagram=preload("res://game/sim/diagram.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="production_definition"
const MAX_ROUTES=64
const MAX_OPS=32
const MAX_MACHINES=64
const MAX_WORK_ORDERS=256
const MAX_TASKS=512
const TIME_FIELDS=["setup","cleanup","first_piece","load","unload","cycle","external_setup"]
const SOURCES=["measured","estimated","assumed"]
const TASK_STATES=["reserved","running","paused","finished"]
const WORK_ORDER_STATES=["released","complete"]
const OUTSIDE_STATES=["not sent","sent","returned"]
## With no routes defined, items naming a route are still checked against this list. Its one entry has
## surrounding spaces, which no valid id can have, so it never matches.
const NO_ROUTES: Array=[" no routes "]

# ---------------------------------------------------------------- routes (HF-02, MF-010)

static func op_index(route: Dictionary) -> Dictionary:
	var index: Dictionary={}
	for op in route.get("ops",[]): index[op.id]=op
	return index

static func time_issue(record, label: String, partial: bool) -> String:
	if not record is Dictionary: return "%s time must be an object." % label
	for key in record:
		if key in TIME_FIELDS:
			if not Units.whole(record[key],0,1440): return "%s %s must be 0–1,440 minutes." % [label,key]
		elif key=="per":
			if record[key] not in ["piece","batch"]: return "%s cycle is per piece or per batch." % label
		elif key=="source":
			if record[key] not in SOURCES: return "%s time source is measured, estimated or assumed." % label
		else: return "%s time has an unknown field %s." % [label,key]
	if not partial and not record.has("source"): return "%s time must say whether it is measured, estimated or assumed." % label
	return ""

## Empty when the route's operations have unique ids, known acyclic predecessors and bounded rework.
static func route_issue(route) -> String:
	if not route is Dictionary or not Items.valid_id(route.get("id")) or not Units.whole(route.get("revision"),1,100000):
		return "Each route needs an id and a revision."
	var ops=route.get("ops")
	if not ops is Array or ops.size()>MAX_OPS: return "Route %s may have at most %d operations." % [route.id,MAX_OPS]
	var ids: Dictionary={}
	for op in ops:
		if not op is Dictionary or not Items.valid_id(op.get("id")) or not Items.valid_name(op.get("name")) or not Items.valid_id(op.get("capability")):
			return "Route %s operations need an id, a name and a capability." % route.id
		if ids.has(op.id): return "Route %s uses operation id %s twice." % [route.id,op.id]
		ids[op.id]=op
	for op in ops:
		var label: String="%s/%s" % [route.id,op.id]
		var preds=op.get("predecessors",[])
		if not preds is Array or not preds.all(func(p): return p is String and ids.has(p) and p!=op.id): return "%s predecessors must be other operations of the route." % label
		for flag in ["optional","check"]:
			if not op.get(flag,false) is bool: return "%s %s must be true or false." % [label,flag]
		if not Units.whole(op.get("repeat",1),1,5): return "%s repeats 1–5 times." % label
		var timing=op.get("time",{})
		var issue: String=time_issue(timing,label,false) if not op.has("outside") else (time_issue(timing,label,true) if not timing.is_empty() else "")
		if not issue.is_empty(): return issue
		if not op.has("outside") and not timing.has("cycle"): return "%s needs a cycle time (measured, estimated or assumed)." % label
		var overrides=op.get("overrides",{})
		if not overrides is Dictionary: return "%s overrides must map a machine or group:<name> to times." % label
		for key in overrides:
			issue=time_issue(overrides[key],"%s override %s" % [label,key],true)
			if not issue.is_empty(): return issue
		var changeover=op.get("changeover",{})
		if not changeover is Dictionary or not changeover.values().all(func(v): return Units.whole(v,0,1440)): return "%s changeover maps a previous family to setup minutes." % label
		if op.has("batch"):
			var batch=op.batch
			if not batch is Array or batch.size()!=2 or not Units.whole(batch[0],1,10000) or not Units.whole(batch[1],int(batch[0]) if Units.whole(batch[0],1,10000) else 1,10000):
				return "%s batch range is [minimum, maximum]." % label
		for field in ["family","fixture","tool","qualification"]:
			if op.has(field) and not Items.valid_id(op[field]): return "%s %s must be a short id." % [label,field]
		if op.has("tolerance_class") and not Units.whole(op.tolerance_class,1,5): return "%s tolerance class is 1 (finest) to 5." % label
		if op.get("orientation","any") not in ["any","fixed"]: return "%s orientation is any or fixed." % label
		if op.has("outside") and (not op.outside is Dictionary or not Units.whole(op.outside.get("lead_minutes"),1,10080) or not Items.valid_name(op.outside.get("supplier",""))):
			return "%s outside work needs a supplier and lead_minutes (1–10,080)." % label
		if op.has("outside") and ["fee_cents","inspection_minutes","in_house_cycle"].any(func(field): return op.outside.has(field) and not Units.whole(op.outside[field],0,10000000)):
			return "%s outside fee, inspection minutes and in-house cycle are whole numbers." % label
		var consumes=op.get("consumes",[])
		if not consumes is Array or consumes.size()>8 or not consumes.all(func(c): return c is Dictionary and Items.valid_id(c.get("item")) and Units.whole(c.get("qty"),1,1000)):
			return "%s consumes up to eight [item, qty] components." % label
		if op.has("rework_to"):
			if not op.get("check",false): return "%s: only a check operation has a rework route." % label
			if not ids.has(op.rework_to) or (op.rework_to!=op.id and op.rework_to not in ancestors(route,op.id)):
				return "%s rework must return to this check or an operation before it." % label
	if order(route).size()!=ops.size(): return "Route %s predecessors form a loop." % route.id
	return ""

## Operation ids in a predecessor-respecting order; declaration order breaks ties. A loop leaves ids out.
static func order(route: Dictionary) -> Array:
	var placed: Array=[]
	var ops: Array=route.get("ops",[])
	var progress: bool=true
	while progress and placed.size()<ops.size():
		progress=false
		for op in ops:
			if op.id in placed: continue
			if op.get("predecessors",[]).all(func(p): return p in placed):
				placed.append(op.id)
				progress=true
				break
	return placed

## The operations and "comes before" links of a route, as the diagram builder draws them (#989).
static func links(route: Dictionary) -> Array:
	var out: Array=[]
	for op in route.get("ops",[]):
		for before in op.get("predecessors",[]): out.append([str(before),str(op.id)])
	return out

## The route with its operations put in the drawn order. Everything else about each operation is kept.
static func redrawn(route: Dictionary, drawn: Array) -> Dictionary:
	var out: Dictionary=route.duplicate(true)
	var kept: Array=Diagram.reduced(drawn)
	for op in out.ops: op.predecessors=kept.filter(func(l): return l[1]==op.id).map(func(l): return l[0])
	return out

## Adds one of the player's own operations just before the last check, and returns its id ("" when the route is full).
static func add_op(route: Dictionary, name: String, minutes: int, checks: bool) -> String:
	if route.ops.size()>=MAX_OPS: return ""
	var number: int=1
	while route.ops.any(func(op): return op.id=="added-%d" % number): number+=1
	var op: Dictionary={"id":"added-%d" % number,"name":name,"capability":name.to_lower(),"predecessors":[],"time":{"cycle":minutes,"source":"assumed"},"added":true}
	if checks: op.check=true
	var last: Array=route.ops.filter(func(other): return other.get("check",false))
	if last.is_empty(): op.predecessors=order(route).slice(-1)
	else:
		op.predecessors=last.back().predecessors
		last.back().predecessors=[op.id]
	route.ops.append(op)
	return op.id

## Why a drawn route cannot be used, or "": a check comes after the work it checks, and nothing leaves unchecked.
static func drawing_issue(route: Dictionary) -> Array:
	var index: Dictionary=op_index(route)
	for op in route.ops:
		if op.has("rework_to") and op.rework_to!=op.id and op.rework_to not in ancestors(route,op.id):
			return ["%s checks the work of %s, so it has to come after it.",op.name,index[op.rework_to].name]
	if not route.ops.any(func(op): return op.get("check",false)): return []
	for op in route.ops:
		if op.get("check",false) or route.ops.any(func(other): return other.get("check",false) and op.id in ancestors(route,other.id)): continue
		return ["Nothing checks %s after it is done. Link it to an inspection.",op.name]
	return []

## Failed pieces at a check the player added go back to the work just before it.
static func aim_rework(route: Dictionary) -> void:
	var index: Dictionary=op_index(route)
	var placed: Array=order(route)
	for op in route.ops:
		if not op.get("added",false) or not op.get("check",false): continue
		var work: Array=ancestors(route,op.id).filter(func(id): return not index[id].get("check",false))
		work.sort_custom(func(a,b): return placed.find(a)<placed.find(b))
		if work.is_empty(): op.erase("rework_to")
		else: op.rework_to=work.back()

## Minutes for one piece with nothing else in the way: all the work, and the longest chain of operations that must
## follow each other, which is the soonest it can finish.
static func span(route: Dictionary) -> Dictionary:
	var index: Dictionary=op_index(route)
	var done: Dictionary={}
	var work: int=0
	for id in order(route):
		var op: Dictionary=index[id]
		var minutes: int=int(op.get("outside",{}).get("lead_minutes",0))
		for field in ["setup","first_piece","load","cycle","unload","cleanup"]: minutes+=int(op.get("time",{}).get(field,0))
		minutes*=int(op.get("repeat",1))
		work+=minutes
		done[id]=minutes+int(op.get("predecessors",[]).map(func(p): return done[p]).reduce(func(a,b): return maxi(a,b),0))
	return {"work":work,"earliest":int(done.values().reduce(func(a,b): return maxi(a,b),0))}

static func ancestors(route: Dictionary, op_id: String) -> Array:
	var index: Dictionary=op_index(route)
	var found: Array=[]
	var queue: Array=index.get(op_id,{}).get("predecessors",[]).duplicate()
	while not queue.is_empty():
		var next: String=queue.pop_front()
		if next in found or not index.has(next): continue
		found.append(next)
		queue.append_array(index[next].get("predecessors",[]))
	return found

## Operations whose predecessors are complete and which still need passes: parallel branches appear together.
## `done` maps an operation id to completed passes; a skipped optional check counts as complete.
static func ready_ops(route: Dictionary, done: Dictionary) -> Array:
	var ready: Array=[]
	for id in order(route):
		var op: Dictionary=op_index(route)[id]
		if complete(op,done): continue
		if op.get("predecessors",[]).all(func(p): return complete(op_index(route)[p],done)): ready.append(id)
	return ready

static func complete(op: Dictionary, done: Dictionary) -> bool:
	return int(done.get(op.id,0))>=int(op.get("repeat",1))

static func route_complete(route: Dictionary, done: Dictionary) -> bool:
	return route.get("ops",[]).all(func(op): return complete(op,done))

## Skips an optional operation; a required one cannot be bypassed at run time.
static func skip_optional(route: Dictionary, done: Dictionary, op_id: String) -> String:
	var op: Dictionary=op_index(route).get(op_id,{})
	if op.is_empty(): return "Unknown operation."
	if not op.get("optional",false): return "%s is required on this route." % op.name
	done[op_id]=int(op.get("repeat",1))
	return ""

## Records a check result. A failure reopens the rework operation and every operation between it and
## the check; the returned list names them in route order.
static func record_check(route: Dictionary, done: Dictionary, op_id: String, passed: bool) -> Array:
	var op: Dictionary=op_index(route).get(op_id,{})
	if op.is_empty() or not op.get("check",false): return []
	if passed:
		done[op_id]=int(done.get(op_id,0))+1
		return []
	var target: String=op.get("rework_to",op_id)
	var reopened: Array=[]
	for id in order(route):
		if id==target or id==op_id or (target in ancestors(route,id) and id in ancestors(route,op_id)):
			reopened.append(id)
			done.erase(id)
	return reopened

# ---------------------------------------------------------------- capability (HF-03, MF-012)

static func machine_issue(machine) -> String:
	if not machine is Dictionary or not Items.valid_id(machine.get("id")) or not Items.valid_name(machine.get("name")):
		return "Each machine capability record needs an id and a name."
	var caps=machine.get("capabilities")
	if not caps is Array or caps.is_empty() or caps.size()>16 or not caps.all(func(c): return Items.valid_id(c)): return "%s needs 1–16 capabilities." % machine.id
	if not Items.valid_dims(machine.get("envelope_cm")) or not Units.whole(machine.get("max_kg"),1,Items.MAX_KG): return "%s needs an envelope_cm and max_kg." % machine.id
	for field in ["fixtures","tools"]:
		if not machine.get(field,[]) is Array or not machine.get(field,[]).all(func(c): return Items.valid_id(c)): return "%s %s must be ids." % [machine.id,field]
	if not Units.whole(machine.get("tolerance_class",3),1,5) or not machine.get("available",true) is bool or not Units.whole(machine.get("hourly_cost",0),0,100000): return "%s tolerance class, availability or hourly cost is invalid." % machine.id
	if machine.has("group") and not Items.valid_id(machine.group): return "%s group must be an id." % machine.id
	if machine.has("batch"):
		var batch=machine.batch
		if not batch is Array or batch.size()!=2 or not Units.whole(batch[0],1,10000) or not Units.whole(batch[1],1,10000) or batch[0]>batch[1]: return "%s batch range is [minimum, maximum]." % machine.id
	return ""

## Empty when the machine can run the operation on this workpiece and quantity; otherwise the first
## reason it cannot, in the order a planner checks them. `operators` lists people's qualification ids.
static func fit_issue(machine: Dictionary, op: Dictionary, geometry: Dictionary, quantity: int, operators=null) -> String:
	var name: String=machine.name
	if op.capability not in machine.capabilities: return "%s does not provide %s." % [name,op.capability]
	if not machine.get("available",true): return "%s is unavailable (%s)." % [name,machine.get("unavailable_reason","out of service")]
	if not Items.fits(geometry.dims_cm,machine.envelope_cm,op.get("orientation","any")=="fixed"):
		return "%s: the %s cm workpiece does not fit its %s cm envelope." % [name,"×".join(geometry.dims_cm.map(func(v): return str(int(v)))),"×".join(machine.envelope_cm.map(func(v): return str(int(v))))]
	if int(geometry.mass_kg)>int(machine.max_kg): return "%s: the %d kg workpiece exceeds its %d kg limit." % [name,int(geometry.mass_kg),int(machine.max_kg)]
	if op.has("fixture") and op.fixture not in machine.get("fixtures",[]): return "%s has no %s fixture." % [name,op.fixture]
	if op.has("tool") and op.tool not in machine.get("tools",[]): return "%s has no %s tool." % [name,op.tool]
	if op.has("tolerance_class") and int(machine.get("tolerance_class",3))>int(op.tolerance_class):
		return "%s holds tolerance class %d; %s needs class %d." % [name,int(machine.get("tolerance_class",3)),op.name,int(op.tolerance_class)]
	for range_owner in [op,machine]:
		if range_owner.has("batch") and (quantity<int(range_owner.batch[0]) or quantity>int(range_owner.batch[1])):
			return "%s: a batch of %d is outside %d–%d." % [name,quantity,int(range_owner.batch[0]),int(range_owner.batch[1])]
	if operators is Array and op.has("qualification") and not operators.any(func(q): return op.qualification in q):
		return "No operator qualified for %s is available for %s." % [op.qualification,name]
	return ""

## Picks a machine for the operation: an exact assignment first, then its approved alternates, then
## the operation's resource group, then any machine with the capability. Every rejected machine keeps
## its reason; every eligible one carries its time and cost so an alternate shows the change.
static func eligible(machines: Array, op: Dictionary, geometry: Dictionary, quantity: int, operators=null, previous_family: String="") -> Dictionary:
	var candidates: Array=[]
	if op.has("machine"): candidates.append(op.machine)
	for id in op.get("alternates",[]):
		if id not in candidates: candidates.append(id)
	for machine in machines:
		if op.has("group") and machine.get("group","")!=op.group: continue
		if not op.has("group") and (op.has("machine") or op.has("alternates")): continue
		if machine.id not in candidates: candidates.append(machine.id)
	var result: Dictionary={"machine":"","alternate":false,"options":[],"rejected":{}}
	for id in candidates:
		var machine: Dictionary={}
		for record in machines:
			if record.id==id: machine=record
		if machine.is_empty():
			result.rejected[id]="%s is not in the machine list." % id
			continue
		var issue: String=fit_issue(machine,op,geometry,quantity,operators)
		if issue.is_empty():
			var timing: Dictionary=occupancy(op,machine,quantity,previous_family)
			if timing.has("error"): issue=timing.error
			else:
				result.options.append({"machine":id,"minutes":timing.machine_minutes,"cost":roundi(timing.machine_minutes*float(machine.get("hourly_cost",0))/60.0),"profile":timing.profile})
				continue
		result.rejected[id]=issue
	if not result.options.is_empty():
		result.machine=result.options[0].machine
		result.alternate=op.has("machine") and result.machine!=op.machine
	else:
		result.reason="No machine can run %s: %s" % [op.name," ".join(result.rejected.values())] if not result.rejected.is_empty() else "No machine provides %s." % op.capability
	return result

# ---------------------------------------------------------------- timing (HF-04, HF-05, MF-013)

## Resolves each time field: machine override, then resource-group override, then the operation's
## route default (which belongs to one product revision and route revision). Records each field's
## origin and source, and lists required values that are missing.
static func resolve_time(op: Dictionary, machine: Dictionary) -> Dictionary:
	var layers: Array=[]
	var overrides: Dictionary=op.get("overrides",{})
	if overrides.has(machine.get("id","")): layers.append(["machine "+machine.id,overrides[machine.id]])
	if machine.has("group") and overrides.has("group:"+machine.group): layers.append(["group "+machine.group,overrides["group:"+machine.group]])
	layers.append(["route default",op.get("time",{})])
	var values: Dictionary={}
	var origin: Dictionary={}
	var source: Dictionary={}
	for field in TIME_FIELDS+["per"]:
		for layer in layers:
			if layer[1].has(field):
				values[field]=layer[1][field]
				origin[field]=layer[0]
				source[field]=layer[1].get("source",op.get("time",{}).get("source","assumed"))
				break
	var missing: Array=[]
	if not values.has("cycle") and not op.has("outside"): missing.append("cycle")
	return {"values":values,"origin":origin,"source":source,"missing":missing,
		"profile":origin.get("cycle","outside work" if op.has("outside") else "missing")}

## Machine-occupied, labour and elapsed minutes for one batch. Setup applies on a changeover from a
## different family (a family-specific changeover time replaces the default setup); first-piece
## approval and cleanup apply once per batch; load, unload and a per-piece cycle scale with quantity.
static func occupancy(op: Dictionary, machine: Dictionary, quantity: int, previous_family: String="", queue_minutes: int=0) -> Dictionary:
	var timing: Dictionary=resolve_time(op,machine)
	if not timing.missing.is_empty(): return {"error":"%s has no %s time for %s." % [op.name,", ".join(timing.missing),machine.get("name","this machine")]}
	var t: Dictionary=timing.values
	var family: String=op.get("family","")
	var setup: int=int(t.get("setup",0))
	if not previous_family.is_empty() and previous_family==family and not family.is_empty(): setup=0
	elif op.get("changeover",{}).has(previous_family): setup=int(op.changeover[previous_family])
	var handling: int=(int(t.get("load",0))+int(t.get("unload",0)))*(quantity if t.get("per","piece")=="piece" else 1)
	var run: int=int(t.get("cycle",0))*(quantity if t.get("per","piece")=="piece" else 1)
	var first_piece: int=int(t.get("first_piece",0))
	var cleanup: int=int(t.get("cleanup",0))
	var machine_minutes: int=setup+first_piece+handling+run+cleanup
	var labour: int=setup+first_piece+handling+cleanup+(run if op.get("attended",true) else 0)
	var outside: int=int(op.get("outside",{}).get("lead_minutes",0))
	return {"machine_minutes":machine_minutes,"labour_minutes":labour,"elapsed_minutes":queue_minutes+machine_minutes+outside,
		"setup_minutes":setup,"profile":timing.profile,"source":timing.source.get("cycle","assumed")}

## Runs batches in sequence on one machine. Each entry is {"name","op","quantity","due"}; returns
## each batch's start, run start, finish and lateness and the machine's total setup and occupied minutes.
## SMED: with a qualified, free preparer, the external_setup part of each later changeover is done while
## the previous batch runs (after its own setup), so only the internal part stops the machine. Preparation
## that cannot fit inside the previous run is not credited. Person minutes do not change: the work moves.
static func sequence(machine: Dictionary, batches: Array, start_minute: int=0, previous_family: String="", preparer: bool=false) -> Dictionary:
	var clock: int=start_minute
	var family: String=previous_family
	var rows: Array=[]
	var setup_total: int=0
	var external_total: int=0
	var person_total: int=0
	for batch in batches:
		var timing: Dictionary=occupancy(batch.op,machine,int(batch.quantity),family)
		if timing.has("error"): return timing
		var setup: int=int(timing.setup_minutes)
		var external: int=mini(int(resolve_time(batch.op,machine).values.get("external_setup",0)),setup)
		var prep=null
		if preparer and external>0 and not rows.is_empty() and rows[-1].finish-rows[-1].run_start>=external:
			prep={"start":clock-external,"finish":clock}
		else: external=0
		var start: int=clock
		clock+=int(timing.machine_minutes)-external
		setup_total+=setup-external
		external_total+=external
		person_total+=int(timing.labour_minutes)
		family=batch.op.get("family","")
		rows.append({"name":batch.name,"start":start,"run_start":start+setup-external,"finish":clock,"internal_setup":setup-external,
			"external_setup":external,"external_preparation":prep,"late":batch.has("due") and clock>int(batch.due)})
	var finishes: Dictionary={}
	for row in rows: finishes[row.name]=row.finish
	return {"rows":rows,"finish":finishes,"setup_minutes":setup_total,"occupied_minutes":clock-start_minute,
		"external_person_minutes":external_total,"person_minutes":person_total}

# ---------------------------------------------------------------- work orders and staging (MF-009, MF-011, PX-066)

## Releases a work order for the item's default revision. The order keeps a frozen copy of that
## revision and its route, so a later revision or default change affects only future orders.
## `operators` lists each person's qualification ids, `minute` dates the review and `stock` maps a bill item to its
## usable quantity (null when the site keeps no inventory ledger): all three matter only for a changed process.
static func release_work_order(definition: Dictionary, item_id: String, quantity: int, parent: int=-1, operators: Array=[], minute: int=0, stock=null) -> Dictionary:
	var item: Dictionary=Items.find(definition.items,item_id)
	if item.is_empty(): return {"error":"Unknown item %s." % item_id}
	if item.kind!="manufactured": return {"error":"%s is %s; it is received, not made." % [item.name,item.kind]}
	if not Units.whole(quantity,1,10000): return {"error":"Release 1–10,000 pieces."}
	var record: Dictionary=Items.revision(item,int(item.default_revision))
	var route: Dictionary=find_route(definition,record.route)
	if route.is_empty(): return {"error":"%s revision %d has no route." % [item.name,int(record.revision)]}
	if definition.work_orders.size()>=MAX_WORK_ORDERS: return {"error":"The work order list is full."}
	var change: Dictionary=pending_change(definition,item_id,int(record.revision))
	if not change.is_empty():
		var check: Dictionary=readiness(definition,record,route,quantity,operators,stock)
		if not check.ready: return {"error":"%s revision %d is not ready: %s" % [item.name,int(record.revision),"; ".join(check.tooling+check.skills+check.materials)],"readiness":check}
		change.released=minute
		change.review_due=minute+REVIEW_AFTER
	var order_entry: Dictionary={"id":definition.work_orders.size(),"item":item_id,"revision":int(record.revision),"quantity":quantity,
		"definition":{"item":record.duplicate(true),"route":route.duplicate(true)},"done":{},"status":"released"}
	if parent>=0: order_entry.parent=parent
	definition.work_orders.append(order_entry)
	return order_entry

## Releases `quantity` pieces as work orders of `lot` pieces each (one order when `lot` covers the quantity), through
## release_work_order. Returns the orders, or an error with nothing released (#1258).
static func release_lots(definition: Dictionary, item_id: String, quantity: int, lot: int, parent: int=-1, operators: Array=[], minute: int=0, stock=null) -> Dictionary:
	if not Units.whole(quantity,1,10000): return {"error":"Release 1–10,000 pieces."}
	var lots: Array=Items.lot_split(quantity,lot)
	if definition.work_orders.size()+lots.size()>MAX_WORK_ORDERS: return {"error":"The work order list is full."}
	var orders: Array=[]
	for size in lots:
		var order_entry: Dictionary=release_work_order(definition,item_id,int(size),parent,operators,minute,stock)
		if order_entry.has("error"): return order_entry if orders.is_empty() else {"error":order_entry.error,"orders":orders}
		orders.append(order_entry)
	return {"orders":orders}

## One run of `quantity` pieces in lots of `lot` through the default revision's route from `minute`: lots queue behind one
## another on each operation's machine, so a small lot finishes its first piece sooner and pays setup more often (#1258).
## Returns lots, setup_minutes, first_delivery, last_finish, expected_good and expected_scrap. Outside work adds only its lead time.
static func lot_run(definition: Dictionary, machines: Array, item_id: String, quantity: int, lot: int, minute: int=0, operators=null) -> Dictionary:
	var item: Dictionary=Items.find(definition.items,item_id)
	if item.is_empty(): return {"error":"Unknown item %s." % item_id}
	var record: Dictionary=Items.revision(item,int(item.default_revision))
	var route: Dictionary=find_route(definition,str(record.get("route","")))
	if route.is_empty(): return {"error":"%s revision %d has no route." % [item.name,int(record.revision)]}
	var lots: Array=Items.lot_split(quantity,lot)
	var ops: Dictionary=op_index(route)
	var geometry: Dictionary={"dims_cm":record.dims_cm,"mass_kg":record.mass_kg}
	var chosen: Dictionary={}
	for op_id in order(route):
		var op: Dictionary=ops[op_id]
		if op.has("outside"): continue
		var pick: Dictionary=eligible(machines,op,geometry,int(lots.max()),operators)
		if pick.machine.is_empty(): return {"error":str(pick.reason)}
		chosen[op_id]=pick.machine
	var free: Dictionary={}
	var setup: int=0
	var first: int=-1
	var clock: int=minute
	for size in lots:
		clock=minute
		for op_id in order(route):
			var op: Dictionary=ops[op_id]
			if op.has("outside"):
				clock+=int(op.outside.get("lead_minutes",0))
				continue
			var machine: Dictionary={}
			for entry in machines:
				if entry.id==chosen[op_id]: machine=entry
			var timing: Dictionary=occupancy(op,machine,int(size)) # every lot is its own batch, so each pays its setup
			if timing.has("error"): return timing
			clock=maxi(clock,int(free.get(machine.id,minute)))+int(timing.machine_minutes)
			free[machine.id]=clock
			setup+=int(timing.setup_minutes)
		if first<0: first=clock
	var good: int=Items.expected_good_lots(record,lots)
	return {"lots":lots,"setup_minutes":setup,"first_delivery":first,"last_finish":clock,"expected_good":good,"expected_scrap":quantity-good}

# ---------------------------------------------------------------- engineering change (MF-035)

const MAX_CHANGES=64
const REVIEW_AFTER=220 ## one shift after the first release

## Makes another revision the default and records the change: its first release needs readiness. A revision that
## was already released once (or the one the item left) is not a new change. Released orders keep their frozen copy.
static func change_default(definition: Dictionary, item_id: String, revision: int, minute: int) -> String:
	var item: Dictionary=Items.find(definition.get("items",[]),item_id)
	if item.is_empty(): return "Unknown item %s." % item_id
	var from: int=int(item.default_revision)
	var changes: Array=definition.get("changes",[])
	var known: bool=changes.any(func(entry): return entry.item==item_id and (int(entry.revision)==revision or int(entry.from)==revision))
	if from!=revision and not known and changes.size()>=MAX_CHANGES: return "The engineering change log is full."
	var issue: String=Items.set_default_revision(item,revision)
	if not issue.is_empty(): return issue
	if from!=revision and not known:
		changes.append({"item":item_id,"from":from,"revision":revision,"raised":minute,"released":-1,"review_due":-1})
		definition.changes=changes
	return ""

static func pending_change(definition: Dictionary, item_id: String, revision: int) -> Dictionary:
	for entry in definition.get("changes",[]):
		if entry.item==item_id and int(entry.revision)==revision and int(entry.released)<0: return entry
	return {}

## Tooling (a capable machine with the fixture and tool), skills (a qualified person) and materials (staged
## components, and bill items against usable stock) for the whole route; each list names what is missing.
static func readiness(definition: Dictionary, record: Dictionary, route: Dictionary, quantity: int, operators: Array, stock=null) -> Dictionary:
	var out: Dictionary={"tooling":[],"skills":[],"materials":[]}
	var needed: Dictionary={}
	var done: Array=[]
	for id in order(route):
		var op: Dictionary=op_index(route)[id]
		if not op.has("outside") and eligible(definition.machines,op,Items.geometry_after(record,done),quantity).machine.is_empty():
			out.tooling.append("no machine is tooled for %s" % op.name)
		if op.has("qualification") and not operators.any(func(list): return op.qualification in list):
			out.skills.append("nobody is qualified for %s" % op.qualification)
		for line in op.get("consumes",[]): needed[line.item]=int(needed.get(line.item,0))+int(line.qty)*quantity
		done.append(id)
	for item in needed:
		var have: int=int(definition.staging.get(item,0))
		if have<int(needed[item]): out.materials.append("%s: %d of %d staged" % [item,have,int(needed[item])])
	for line in record.get("bom",[]) if stock is Dictionary else []:
		if needed.has(line.item): continue
		var usable: int=int(stock.get(line.item,0))+int(definition.staging.get(line.item,0))
		for other in record.get("substitutes",{}).get(line.item,[]): usable+=int(stock.get(other,0))
		if usable<int(line.qty)*quantity: out.materials.append("%s: %d of %d in stock" % [line.item,usable,int(line.qty)*quantity])
	out.ready=out.tooling.is_empty() and out.skills.is_empty() and out.materials.is_empty()
	return out

## The dated review of a released change.
static func review_change(definition: Dictionary, index: int, by: String, note: String, minute: int) -> String:
	var changes: Array=definition.get("changes",[])
	if index<0 or index>=changes.size() or int(changes[index].released)<0 or changes[index].has("review"): return "Choose a released change awaiting review."
	if minute<int(changes[index].review_due): return "The review is due at minute %d." % int(changes[index].review_due)
	if not Items.valid_name(by) or note.strip_edges().is_empty() or note.length()>160: return "A review needs a reviewer and a finding."
	changes[index].review={"by":by,"note":note.strip_edges(),"minute":minute}
	return ""

static func find_route(definition: Dictionary, id: String) -> Dictionary:
	for route in definition.get("routes",[]):
		if route.id==id: return route
	return {}

## Completes one pass of an operation on a work order (a passed check for a check). A merge operation consumes its staged
## components first and is blocked, with the missing component named, when any is short. Finishing
## the last operation stages the good quantity at the revision's yield.
static func complete_operation(definition: Dictionary, order_entry: Dictionary, op_id: String) -> String:
	var route: Dictionary=order_entry.definition.route
	if order_entry.status!="released": return "Work order %d is already complete." % (int(order_entry.id)+1)
	if op_id not in ready_ops(route,order_entry.done): return "%s is not ready on work order %d." % [op_id,int(order_entry.id)+1]
	var op: Dictionary=op_index(route)[op_id]
	if not op.get("consumes",[]).is_empty():
		var short: Array=shortages(definition,op,int(order_entry.quantity))
		if not short.is_empty(): return "Waiting for components: "+"; ".join(short.map(func(s): return s.text))+"."
		for line in op.consumes:
			definition.staging[line.item]=int(definition.staging.get(line.item,0))-int(line.qty)*int(order_entry.quantity)
	order_entry.done[op_id]=int(order_entry.done.get(op_id,0))+1
	if order_entry.has("skipped"): order_entry.skipped.erase(op_id) # a failed check can reopen a skipped operation
	close_if_complete(definition,order_entry)
	return ""

## Skips an optional operation on a work order, closing the order when nothing else remains.
static func skip_operation(definition: Dictionary, order_entry: Dictionary, op_id: String) -> String:
	if order_entry.status!="released" or op_id not in ready_ops(order_entry.definition.route,order_entry.done): return "%s is not ready on work order %d." % [op_id,int(order_entry.id)+1]
	var issue: String=skip_optional(order_entry.definition.route,order_entry.done,op_id)
	if issue.is_empty():
		order_entry.skipped=order_entry.get("skipped",[])+[op_id] # done for routing, but no work was done
		close_if_complete(definition,order_entry)
	return issue

## A finished route stages its good quantity at the revision's yield.
static func close_if_complete(definition: Dictionary, order_entry: Dictionary) -> void:
	if order_entry.status!="released" or not route_complete(order_entry.definition.route,order_entry.done): return
	order_entry.status="complete"
	order_entry.good=Items.expected_good(order_entry.definition.item,int(order_entry.quantity))
	definition.staging[order_entry.item]=int(definition.staging.get(order_entry.item,0))+int(order_entry.good)

## Each component the merge cannot yet draw: staged against needed, and the component order's next operation.
static func shortages(definition: Dictionary, op: Dictionary, quantity: int) -> Array:
	var missing: Array=[]
	# A part listed twice needs the sum: checking line by line let staged stock go below zero.
	var totals: Dictionary={}
	for line in op.get("consumes",[]): totals[line.item]=int(totals.get(line.item,0))+int(line.qty)*quantity
	for part in totals:
		var needed: int=totals[part]
		var staged: int=int(definition.staging.get(part,0))
		if staged>=needed: continue
		var next_op: String=""
		for order_entry in definition.work_orders:
			if order_entry.item==part and order_entry.status=="released":
				var ready: Array=ready_ops(order_entry.definition.route,order_entry.done)
				if not ready.is_empty(): next_op=op_index(order_entry.definition.route)[ready[0]].name
				break
		var item: Dictionary=Items.find(definition.items,part)
		var text: String="%s %d of %d staged" % [item.get("name",part),staged,needed]
		if not next_op.is_empty(): text+=", next %s" % next_op
		missing.append({"item":part,"staged":staged,"needed":needed,"next_op":next_op,"text":text})
	return missing

# ---------------------------------------------------------------- external changeover preparation (#271)

const PREP_STATES=["running","ready","used","cancelled"]

## Preparations that still hold something: a running one holds its person, either holds the machine's preparation space.
static func open_preps(definition: Dictionary) -> Array:
	return definition.get("preps",[]).filter(func(prep): return prep.status in ["running","ready"])

## Starts external setup for the next batch while another batch runs. The pool's people are reserved the
## same way as for a task; the machine is not reserved, because the running batch already holds it.
## request: {work_order, op, machine, family, minutes, qualification, minute}
static func reserve_prep(definition: Dictionary, pool: Dictionary, request: Dictionary) -> Dictionary:
	if int(request.minutes)<=0: return {"reason":"This operation has no external setup to prepare."}
	if open_preps(definition).any(func(prep): return prep.machine==request.machine): return {"reason":"The machine already has a preparation."}
	if not definition.tasks.any(func(task): return task.machine==request.machine and task.status in ["running","paused"] \
		and (int(task.work_order)!=int(request.work_order) or task.op!=request.op)):
		return {"reason":"Preparation is external only while another batch runs on the machine."}
	for person in pool.people:
		if person.get("busy",false) or (not str(request.qualification).is_empty() and request.qualification not in person.qualifications): continue
		person.busy=true
		if not definition.has("preps"): definition.preps=[]
		var prep: Dictionary={"id":definition.preps.size(),"work_order":int(request.work_order),"op":str(request.op),"machine":str(request.machine),
			"family":str(request.family),"person":person.id,"status":"running","required_minutes":int(request.minutes),"worked_minutes":0,
			"started":int(request.minute),"last_progress_minute":int(request.minute)}
		definition.preps.append(prep)
		return {"prep":prep}
	return {"reason":"Waiting for a free qualified preparer."}

## One shared-clock minute of preparation; work that is no longer wanted releases the person.
static func advance_prep(definition: Dictionary, prep: Dictionary, minute: int, available: bool) -> void:
	var order_entry: Dictionary=definition.work_orders[int(prep.work_order)]
	if order_entry.status!="released" or int(order_entry.done.get(prep.op,0))>=int(op_index(order_entry.definition.route)[prep.op].get("repeat",1)):
		prep.status="cancelled"
		return
	advance_timed_task(prep,minute,available)
	if prep.status=="running" and int(prep.worked_minutes)>=int(prep.required_minutes): prep.status="ready"

## At the changeover: the finished preparation matching this batch is consumed once and returns the minutes
## the machine no longer stops for. An unfinished or mismatched one for this batch is cancelled with no credit.
static func take_prep(definition: Dictionary, work_order: int, op_id: String, machine_id: String, family: String) -> Dictionary:
	for prep in open_preps(definition):
		if int(prep.work_order)!=work_order or prep.op!=op_id: continue
		if prep.status=="ready" and prep.machine==machine_id and prep.family==family:
			prep.status="used"
			return prep
		prep.status="cancelled"
	return {}

# ---------------------------------------------------------------- tasks (HF-06)

## Reserves people, a machine, materials, a fixture and a destination slot together, or nothing.
## The pool: {"people":[{id, qualifications, busy}], "machines":[capability records with busy],
## "materials":{item: quantity}, "fixtures":{id: free count}, "destinations":{id: {capacity, used}}}.
## A refusal names the specific wait: material, qualified operator, machine, fixture or full buffer.
static func reserve_task(definition: Dictionary, pool: Dictionary, request: Dictionary) -> Dictionary:
	if request.has("required_minutes") and (request.has("outside") or not Units.whole(request.required_minutes,0,2147483647)):
		return {"wait":"duration","reason":"Task duration is invalid."}
	for item in request.get("materials",{}):
		var have: int=int(pool.materials.get(item,0))
		if have<int(request.materials[item]):
			return {"wait":"material","reason":"Waiting for material: %s (%d of %d)." % [item,have,int(request.materials[item])]}
	var person: Dictionary={}
	for candidate in pool.people:
		if not candidate.get("busy",false) and (request.get("qualification","").is_empty() or request.qualification in candidate.qualifications):
			person=candidate
			break
	if person.is_empty(): return {"wait":"operator","reason":"Waiting for a qualified operator (%s)." % request.get("qualification","any")}
	var machine: Dictionary={}
	for candidate in pool.machines:
		if candidate.id==request.machine: machine=candidate
	if machine.is_empty() or machine.get("busy",false) or not machine.get("available",true):
		return {"wait":"machine","reason":"Waiting for %s." % machine.get("name",request.machine)}
	var fixture: String=request.get("fixture","")
	if not fixture.is_empty() and int(pool.fixtures.get(fixture,0))<1: return {"wait":"fixture","reason":"Waiting for the %s fixture." % fixture}
	var destination: Dictionary=pool.destinations.get(request.destination,{})
	if destination.is_empty() or destination.get("blocked",false) or int(destination.used)>=int(destination.capacity):
		return {"wait":"downstream","reason":"Waiting: downstream buffer %s is full." % request.destination}
	if definition.tasks.size()>=MAX_TASKS: return {"wait":"capacity","reason":"The task list is full."}
	for item in request.get("materials",{}): pool.materials[item]=int(pool.materials[item])-int(request.materials[item])
	person.busy=true
	machine.busy=true
	if not fixture.is_empty(): pool.fixtures[fixture]=int(pool.fixtures[fixture])-1
	destination.used=int(destination.used)+1
	var task: Dictionary={"id":definition.tasks.size(),"work_order":int(request.get("work_order",-1)),"op":request.get("op",""),
		"person":person.id,"machine":machine.id,"materials":request.get("materials",{}).duplicate(),"fixture":fixture,
		"destination":request.destination,"status":"reserved","location":request.get("source","store"),
		"actual_start":-1,"actual_finish":-1,"pauses":[],"good":0,"scrap":0}
	if request.has("outside"): task.outside={"status":"not sent","lead_minutes":int(request.outside.lead_minutes),"return_due":-1,"fee_cents":int(request.outside.get("fee_cents",0)),"due":int(request.outside.get("due",-1))}
	if request.has("required_minutes"):
		task.required_minutes=int(request.required_minutes)
		task.worked_minutes=0
		task.last_progress_minute=-1
	definition.tasks.append(task)
	return {"task":task}

static func start_task(task: Dictionary, minute: int) -> String:
	if task.status!="reserved": return "Only a reserved task can start."
	task.status="running"
	task.actual_start=minute
	if task.has("required_minutes"): task.last_progress_minute=minute
	task.location=task.machine
	return ""

## A pause keeps the material where it is (at the machine) and records why work stopped.
static func pause_task(task: Dictionary, minute: int, reason: String) -> String:
	if task.status!="running" or reason.strip_edges().is_empty(): return "Pause a running task with a reason."
	task.status="paused"
	task.pauses.append({"from":minute,"to":-1,"reason":reason.strip_edges()})
	return ""

static func resume_task(task: Dictionary, minute: int) -> String:
	if task.status!="paused": return "Only a paused task can resume."
	task.status="running"
	task.pauses.back().to=minute
	if task.has("required_minutes"): task.last_progress_minute=minute
	return ""

## Credit at most one eligible minute from the shared simulation clock.
## Missing ticks, duplicate ticks and unavailable resources earn no work.
static func advance_timed_task(task: Dictionary, minute: int, available: bool) -> void:
	if not task.has("required_minutes") or task.status!="running": return
	var previous: int=int(task.last_progress_minute)
	if minute<=previous: return
	task.last_progress_minute=minute
	if not available or minute!=previous+1: return
	task.worked_minutes=mini(int(task.required_minutes),int(task.worked_minutes)+1)

static func finish_task(pool: Dictionary, task: Dictionary, minute: int, good: int, scrap: int=0) -> String:
	if task.status!="running": return "Only a running task can finish."
	if task.has("required_minutes"):
		if int(task.worked_minutes)<int(task.required_minutes) or minute<int(task.last_progress_minute):
			return "Task needs more working time."
	task.status="finished"
	task.actual_finish=minute
	task.good=good
	task.scrap=scrap
	task.location=task.destination
	for person in pool.people:
		if person.id==task.person: person.busy=false
	for machine in pool.machines:
		if machine.id==task.machine: machine.busy=false
	if not task.fixture.is_empty(): pool.fixtures[task.fixture]=int(pool.fixtures.get(task.fixture,0))+1
	return ""

## Paused minutes so far, closing an open pause at `minute`.
static func paused_minutes(task: Dictionary, minute: int) -> int:
	var total: int=0
	for pause in task.pauses: total+=(minute if int(pause.to)<0 else int(pause.to))-int(pause.from)
	return total

## Outside processing (MF-013): send, then receive no earlier than the lead time allows.
static func send_outside(task: Dictionary, minute: int) -> String:
	if not task.has("outside") or task.outside.status!="not sent": return "This task has no unsent outside work."
	task.outside.status="sent"
	task.outside.return_due=minute+int(task.outside.lead_minutes)
	task.location="outside"
	return ""

static func receive_outside(task: Dictionary, minute: int) -> String:
	if not task.has("outside") or task.outside.status!="sent": return "Nothing is out for processing."
	if minute<int(task.outside.return_due): return "Due back at minute %d." % int(task.outside.return_due)
	task.outside.status="returned"
	task.outside.returned_at=minute
	task.location=task.destination
	return ""

## In house against outside for one operation of `quantity` from `minute` (#1268). `outside` is the operation's outside
## block: lead_minutes, fee_cents, inspection_minutes and in_house_cycle (minutes per piece). A due of -1 means none.
## shortcut: no machine queue or calendar in the in-house time; add the machine's queue when the floor exposes one.
static func compare_outsourcing(outside: Dictionary, quantity: int, minute: int, due: int) -> Dictionary:
	var own: int=int(outside.get("in_house_cycle",0))*quantity
	var back: int=int(outside.lead_minutes)+int(outside.get("inspection_minutes",0))
	return {"in_house":{"fee":0,"minutes":own,"finish":minute+own,"late":due>=0 and minute+own>due,"machine_minutes":own},
		"outside":{"fee":int(outside.get("fee_cents",0)),"minutes":back,"finish":minute+back,"late":due>=0 and minute+back>due,"machine_minutes":0,"freed_minutes":own}}

# ---------------------------------------------------------------- schema (ACC-136)

## Empty, or the first reason the authored definition is not valid. Used by scenarios and saves.
static func definition_issue(definition) -> String:
	if not definition is Dictionary: return "The production definition must be an object."
	for key in definition:
		if key not in ["items","routes","machines","work_orders","staging","tasks","changes","preps"]: return "Unknown production definition field %s." % key
	var changes=definition.get("changes",[])
	if not changes is Array or changes.size()>MAX_CHANGES: return "Engineering changes are invalid."
	for entry in changes:
		if not entry is Dictionary or not entry.get("item") is String or not Units.whole(entry.get("from"),1,100000) or not Units.whole(entry.get("revision"),1,100000) \
			or not Units.whole(entry.get("raised"),0,2147483647) or not Units.whole(entry.get("released"),-1,2147483647) or not Units.whole(entry.get("review_due"),-1,2147483647) \
			or (entry.has("review") and (not entry.review is Dictionary or not entry.review.get("by") is String or not entry.review.get("note") is String)):
			return "Engineering changes are invalid."
	for key in ["items","routes","machines","work_orders","tasks"]:
		if not definition.get(key,[]) is Array: return "Production %s must be a list." % key
	var routes: Array=definition.get("routes",[])
	if routes.size()>MAX_ROUTES: return "Provide at most %d routes." % MAX_ROUTES
	var route_ids: Array=[]
	for route in routes:
		var issue: String=route_issue(route)
		if not issue.is_empty(): return issue
		if route.id in route_ids: return "Route id %s is used twice." % route.id
		route_ids.append(route.id)
	var items: Array=definition.get("items",[])
	var item_issue: String=Items.catalog_issue(items,route_ids if not route_ids.is_empty() else NO_ROUTES)
	if not item_issue.is_empty(): return item_issue
	for route in routes:
		for op in route.ops:
			for line in op.get("consumes",[]):
				if Items.find(items,line.item).is_empty(): return "%s/%s consumes unknown item %s." % [route.id,op.id,line.item]
	var machines: Array=definition.get("machines",[])
	if machines.size()>MAX_MACHINES: return "Provide at most %d machines." % MAX_MACHINES
	var machine_ids: Array=[]
	for machine in machines:
		var issue: String=machine_issue(machine)
		if not issue.is_empty(): return issue
		if machine.id in machine_ids: return "Machine id %s is used twice." % machine.id
		machine_ids.append(machine.id)
	var staging=definition.get("staging",{})
	if not staging is Dictionary or not staging.keys().all(func(k): return not Items.find(items,k).is_empty()) or not staging.values().all(func(v): return Units.whole(v,0,1000000)):
		return "Staged quantities must be known items with whole quantities."
	var orders: Array=definition.get("work_orders",[])
	if orders.size()>MAX_WORK_ORDERS: return "Too many work orders."
	for index in orders.size():
		var order_entry=orders[index]
		if not order_entry is Dictionary or not Units.whole(order_entry.get("id"),index,index) or order_entry.get("status") not in WORK_ORDER_STATES or not Units.whole(order_entry.get("quantity"),1,10000):
			return "Work order %d needs its id, quantity and status." % (index+1)
		var item: Dictionary=Items.find(items,str(order_entry.get("item","")))
		if item.is_empty() or not Units.whole(order_entry.get("revision"),1,100000) or Items.revision(item,int(order_entry.revision)).is_empty(): return "Work order %d refers to an unknown item revision." % (index+1)
		var frozen=order_entry.get("definition")
		if not frozen is Dictionary or not frozen.get("route") is Dictionary or not route_issue(frozen.route).is_empty(): return "Work order %d route snapshot is invalid." % (index+1)
		if not Items.revision_issue(item,frozen.get("item")).is_empty() or int(frozen.item.revision)!=int(order_entry.revision): return "Work order %d item snapshot is invalid." % (index+1)
		var done=order_entry.get("done")
		if not done is Dictionary: return "Work order %d progress is invalid." % (index+1)
		var ops: Dictionary=op_index(frozen.route)
		for key in done:
			if not ops.has(key) or not Units.whole(done[key],0,int(ops[key].get("repeat",1))): return "Work order %d records progress on an unknown operation." % (index+1)
		var skipped=order_entry.get("skipped",[])
		if not skipped is Array or not skipped.all(func(id): return id is String and ops.has(id)): return "Work order %d skipped operations are invalid." % (index+1)
		if (order_entry.status=="complete")!=route_complete(frozen.route,done): return "Work order %d status does not match its progress." % (index+1)
		if order_entry.status=="complete" and not Units.whole(order_entry.get("good"),0,int(order_entry.quantity)): return "Work order %d good count is invalid." % (index+1)
		if order_entry.has("parent") and not Units.whole(order_entry.parent,0,orders.size()-1): return "Work order %d parent is invalid." % (index+1)
	var tasks: Array=definition.get("tasks",[])
	if tasks.size()>MAX_TASKS: return "Too many tasks."
	for index in tasks.size():
		var task=tasks[index]
		if not task is Dictionary or not Units.whole(task.get("id"),index,index) or task.get("status") not in TASK_STATES: return "Task %d needs an id and status." % (index+1)
		for field in ["person","machine","destination","location","op","fixture"]:
			if not task.get(field) is String: return "Task %d %s is invalid." % [index+1,field]
		if not Units.whole(task.get("work_order"),-1,orders.size()-1) or not task.get("materials") is Dictionary or not task.materials.values().all(func(v): return Units.whole(v,0,1000000)):
			return "Task %d work order or materials are invalid." % (index+1)
		var started: bool=task.status!="reserved"
		if not Units.whole(task.get("actual_start"),-1,2147483647) or (int(task.actual_start)>=0)!=started: return "Task %d start does not match its status." % (index+1)
		if not Units.whole(task.get("actual_finish"),-1,2147483647) or (int(task.actual_finish)>=0)!=(task.status=="finished"): return "Task %d finish does not match its status." % (index+1)
		if task.status=="finished" and int(task.actual_finish)<int(task.actual_start): return "Task %d finishes before it starts." % (index+1)
		if not Units.whole(task.get("good"),0,1000000) or not Units.whole(task.get("scrap"),0,1000000): return "Task %d counts are invalid." % (index+1)
		var pauses=task.get("pauses")
		if not pauses is Array: return "Task %d pauses are invalid." % (index+1)
		var last: int=int(task.actual_start)
		for pause_index in pauses.size():
			var pause=pauses[pause_index]
			if not pause is Dictionary or not Units.whole(pause.get("from"),last,2147483647) or not Items.valid_name(pause.get("reason")) or not Units.whole(pause.get("to"),-1,2147483647):
				return "Task %d pause %d is invalid." % [index+1,pause_index+1]
			var open: bool=int(pause.to)<0
			if open!=(task.status=="paused" and pause_index==pauses.size()-1) or (not open and int(pause.to)<int(pause.from)): return "Task %d pause %d does not match its status." % [index+1,pause_index+1]
			last=int(pause.to) if not open else int(pause.from)
		if task.has("required_minutes") or task.has("worked_minutes") or task.has("last_progress_minute"):
			if task.has("outside") or not Units.whole(task.get("required_minutes"),0,2147483647):
				return "Task %d required duration is invalid." % (index+1)
			if not Units.whole(task.get("worked_minutes"),0,int(task.required_minutes)):
				return "Task %d working duration is invalid." % (index+1)
			var latest=task.get("last_progress_minute")
			if not Units.whole(latest,-1,2147483647):
				return "Task %d progress time is invalid." % (index+1)
			if task.status=="reserved":
				if int(latest)!=-1 or int(task.worked_minutes)!=0:
					return "Task %d has progress before starting." % (index+1)
			else:
				if int(latest)<int(task.actual_start) or int(task.worked_minutes)>int(latest)-int(task.actual_start):
					return "Task %d working time exceeds elapsed time." % (index+1)
			if task.status=="finished" and (int(task.worked_minutes)!=int(task.required_minutes) or int(latest)>int(task.actual_finish)):
				return "Task %d finished without its required work." % (index+1)
		if task.has("outside"):
			var outside=task.outside
			if not outside is Dictionary or outside.get("status") not in OUTSIDE_STATES or not Units.whole(outside.get("lead_minutes"),1,10080) or not Units.whole(outside.get("return_due"),-1,2147483647):
				return "Task %d outside work is invalid." % (index+1)
			if (outside.status=="not sent")!=(int(outside.return_due)<0): return "Task %d outside return time does not match its status." % (index+1)
	var preps=definition.get("preps",[])
	if not preps is Array or preps.size()>MAX_TASKS: return "Changeover preparations are invalid."
	for index in preps.size():
		var prep=preps[index]
		if not prep is Dictionary or not Units.whole(prep.get("id"),index,index) or prep.get("status") not in PREP_STATES \
			or not Units.whole(prep.get("work_order"),0,orders.size()-1) or not prep.get("op") is String or not prep.get("machine") is String \
			or not prep.get("person") is String or not prep.get("family") is String or not Units.whole(prep.get("started"),0,2147483647) \
			or not Units.whole(prep.get("required_minutes"),1,100000) or not Units.whole(prep.get("worked_minutes"),0,int(prep.required_minutes)) \
			or not Units.whole(prep.get("last_progress_minute"),int(prep.started),2147483647) \
			or (prep.status in ["ready","used"] and int(prep.worked_minutes)!=int(prep.required_minutes)):
			return "Changeover preparation %d is invalid." % (index+1)
	return ""

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	return definition_issue(state[KEY]).is_empty()

## Scenario input: items, routes and machines (no live orders or tasks are authored).
static func configure(model, data) -> String:
	if not data is Dictionary: return "Production definition must be an object."
	for key in data:
		if key not in ["items","routes","machines"]: return "Authored production definitions contain items, routes and machines."
	var definition: Dictionary={"items":[],"routes":[],"machines":[],"work_orders":[],"staging":{},"tasks":[]}
	for key in ["items","routes","machines"]:
		if data.has(key):
			if not data[key] is Array: return "Production %s must be a list." % key
			definition[key]=data[key].duplicate(true)
	for item in definition.items:
		if item is Dictionary: Items.normalize_item(item)
	var issue: String=definition_issue(definition)
	if not issue.is_empty(): return "Production definition: "+issue
	model.s[KEY]=definition
	return ""

## Save migration: a definition written before a field existed gains its default. Saves without a
## definition are unchanged. Idempotent.
static func migrate(state) -> void:
	if not state is Dictionary or not state.get(KEY) is Dictionary: return
	var definition: Dictionary=state[KEY]
	for key in ["items","routes","machines","work_orders","tasks"]:
		if not definition.has(key): definition[key]=[]
	if not definition.has("staging"): definition.staging={}
	for item in definition.items if definition.items is Array else []:
		if item is Dictionary: Items.normalize_item(item)
	for order_entry in definition.work_orders if definition.work_orders is Array else []:
		if order_entry is Dictionary and order_entry.get("definition") is Dictionary and order_entry.definition.get("item") is Dictionary: Items.normalize_revision(order_entry.definition.item)

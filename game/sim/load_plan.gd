extends RefCounted
## Outbound staging, load building, carriers and order fulfilment events (MF-019, HF-10, MF-020,
## HF-12, MF-022). `state.outbound` (optional) holds a staging area,
## carriers (scheduled, small parcel and a paid dedicated option) with pickup slots, cutoff, transit,
## cost, interior, door, payload, floor positions and eligible container kinds; customers with
## consolidation, partial-shipment, maximum-wait and payment terms; orders; shipments built from
## packed loads (state.packaging); a fulfilment event log; payments; and returns (returns.gd).
## Ready, packed, staged, loading, loaded, departed, in transit, delivered, refused/returned and paid
## are separate events. Production (ready), service (on time in full) and collections (paid) are
## measured independently.

const Items=preload("res://game/sim/item_master.gd")
const Packaging=preload("res://game/sim/packaging.gd")
const Returns=preload("res://game/sim/returns.gd")
const Units=preload("res://game/sim/units.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")
const KEY="outbound"
const SERVICES=["scheduled","parcel","dedicated"]
const SHIPMENT_STATES=["built","loading","loaded","missed","departed","delivered","refused"]
const EVENTS=["ready","packed","staged","loading","loaded","missed","departed","in_transit","delivered","refused","returned","paid"]
const MAX_CARRIERS=8
const MAX_CUSTOMERS=32
const MAX_ORDERS=256
const MAX_SHIPMENTS=256
const MAX_EVENTS=4000
const MAX_PAYMENTS=512
const MAX_MINUTE=2147483647

static func find(records: Array, id: String) -> Dictionary:
	return Packaging.find(records,id)

static func log_event(plan: Dictionary, minute: int, ref: String, event: String) -> void:
	if plan.events.size()>=MAX_EVENTS: plan.events.pop_front()
	plan.events.append({"minute":minute,"ref":ref,"event":event})

static func events_for(plan: Dictionary, ref: String) -> Array:
	return plan.events.filter(func(entry): return entry.ref==ref)

static func mark_load(_pk: Dictionary, plan: Dictionary, unit_load: Dictionary, state: String, minute: int, event: String="") -> void:
	unit_load.state=state
	var name: String=state if event.is_empty() else event
	Packaging.log_event(unit_load,minute,name)
	log_event(plan,minute,unit_load.id,name)

# ---- production: ready (MF-022) ----

static func mark_ready(plan: Dictionary, order_id: String, qty: int, minute: int) -> String:
	var order: Dictionary=find(plan.orders,order_id)
	if order.is_empty(): return "Unknown order %s." % order_id
	if qty<1 or int(order.ready)+qty>int(order.qty): return "Order %s has %d of %d ready." % [order.id,int(order.ready),int(order.qty)]
	order.ready=int(order.ready)+qty
	log_event(plan,minute,order.id,"ready")
	return ""

# ---- finished lots from the inventory ledger (#21) ----
## Where the ledger stocks a manufactured item, a desk order is packed from its finished lots: the load names the order,
## the exact revision and the lots; the lots ship when the truck leaves; the floor order that names the desk order
## (outbound_order) is invoiced per delivered shipment. Other orders keep the desk's own ready count.

## The floor order that names a desk order, or an empty record.
static func floor_order(model, order_id: String) -> Dictionary:
	for job in model.s.jobs:
		if not order_id.is_empty() and job.get("outbound_order","")==order_id: return job
	return {}

static func from_stock(model, order_id: String) -> bool:
	var order: Dictionary=find(model.s.get(KEY,{}).get("orders",[]),order_id)
	if order.is_empty() or not model.s.has(Ledger.KEY): return false
	var family: String=Ledger.item_id(str(order.item))
	if Items.find(model.s.get("production_definition",{}).get("items",[]),family).get("kind","")!="manufactured": return false
	if not model.s[Ledger.KEY].items.keys().any(func(key): return Ledger.item_id(key)==family): return false
	# A save from before lots were packed: an order with a load that names no lot stays with the floor.
	for unit_load in model.s.get(Packaging.KEY,{}).get("loads",[]):
		if unit_load.contents.any(func(line): return line.get("order","")==order_id and line.get("lots",[]).is_empty()): return false
	# An order the floor already started, or one shared by several floor orders, keeps the floor's own handover.
	var jobs: Array=model.s.jobs.filter(func(job): return job.get("outbound_order","")==order_id)
	return jobs.is_empty() or (jobs.size()==1 and int(jobs[0].get("started",-1))<0)

## Units of an order packed from stock, whether still here or already shipped. A recalled lot no longer counts.
static func packed_from_stock(model, order_id: String) -> int:
	var total: int=0
	for unit_load in model.s.get(Packaging.KEY,{}).get("loads",[]):
		if order_id in Packaging.orders_of(unit_load):
			total+=Ledger.quantity_in(Ledger.lots_in_load(model.s[Ledger.KEY],unit_load.id).filter(func(record): return record.state!="blocked"))
	return total

static func lot_label(id: int) -> String:
	return "LOT-%d" % (id+1)

## The finished lots `quantity` units of an order may be packed from: {"rows"} or {"error"}. `chosen` names lots (LOT-3).
static func stock_for(model, order: Dictionary, quantity: int, chosen: Array=[]) -> Dictionary:
	var key: String=str(order.item)
	if not key.contains("@"): return {"error":"Order %s names no revision of %s, so it cannot be packed." % [order.id,key]}
	var ledger: Dictionary=model.s[Ledger.KEY]
	for name in chosen:
		var record: Dictionary=Ledger.lot(ledger,str(name).trim_prefix("LOT-").to_int()-1)
		if not record.is_empty() and record.item!=key: return {"error":"Order %s needs %s; %s is %s." % [order.id,key,name,record.item]}
	var rows: Array=Ledger.packable(ledger,key,int(floor_order(model,order.id).get("id",-1))).filter(func(record): return chosen.is_empty() or lot_label(int(record.id)) in chosen)
	# shortcut: one load takes units from at most 16 lots, as its line can name no more; pack the rest as another load.
	rows=rows.slice(0,Packaging.MAX_LINE_LOTS)
	var total: int=packed_from_stock(model,order.id)+quantity
	if total>int(order.qty): return {"error":"Order %s would ship %d of %d." % [order.id,total,int(order.qty)]}
	if quantity>Ledger.quantity_in(rows): return {"error":"Order %s needs %d of %s; %d finished and not packed." % [order.id,quantity,key,Ledger.quantity_in(rows)]}
	if Ledger.lots_full(ledger,rows.size()): return {"error":Ledger.LOTS_FULL}
	return {"rows":rows}

## Joins a load just packed for one order to the lots it was packed from.
static func take_stock(model, order: Dictionary, unit_load: Dictionary, rows: Array) -> void:
	var line: Dictionary=unit_load.contents[0]
	line.lots=Ledger.pack_lots(model.s[Ledger.KEY],rows,int(line.qty),unit_load.id,int(floor_order(model,order.id).get("id",-1)),int(model.s.minute)).map(func(id): return lot_label(id))
	var unmarked: int=packed_from_stock(model,order.id)-int(order.ready)
	if unmarked>0: mark_ready(model.s[KEY],order.id,unmarked,int(model.s.minute))

## Starts loading. A carrier with a dock_skill is loaded by one of our people, who does nothing else until it is done.
static func load_truck(model, shipment_id: String) -> String:
	var plan: Dictionary=model.s[KEY]
	var shipment: Dictionary=find(plan.shipments,shipment_id)
	var skill: int=int(find(plan.carriers,str(shipment.get("carrier",""))).get("dock_skill",-1))
	var handler: int=-1
	if skill>=0 and shipment.state=="built" and int(model.s.minute)<int(shipment.slot):
		handler=model.s.workers.find_custom(func(worker): return model.available_for_assignment(worker,skill) and not model.Practice.is_active(worker))
		if handler<0: return "Nobody qualified is free to load shipment %s." % shipment_id
	var issue: String=start_loading(plan,model.s[Packaging.KEY],shipment_id,int(model.s.minute))
	if handler>=0 and shipment.state=="loading": shipment.handler=handler
	return issue

## Whether a worker is loading a truck (simulation.gd available_for_assignment).
## shortcut: once started, loading finishes on time even if its handler goes on a break; stop it if breaks should cost the slot.
static func at_dock(model, worker: Dictionary) -> bool:
	for shipment in model.s.get(KEY,{}).get("shipments",[]):
		if shipment.state=="loading" and shipment.has("handler") and int(model.s.minute)<int(shipment.loading_finish) and is_same(model.s.workers[int(shipment.handler)],worker): return true
	return false

## Releases a loaded truck. Its lots leave the ledger with it; a held lot keeps the whole truck here.
static func depart(model, shipment_id: String) -> String:
	var plan: Dictionary=model.s[KEY]
	var pk: Dictionary=model.s[Packaging.KEY]
	var ledger: Dictionary=model.s.get(Ledger.KEY,{})
	var shipment: Dictionary=find(plan.shipments,shipment_id)
	for id in shipment.get("loads",[]):
		for record in Ledger.lots_in_load(ledger,id):
			if record.state!="finished": return "Load %s cannot leave: lot %d is %s." % [id,int(record.id)+1,record.state]
	var issue: String=release(plan,pk,shipment_id,int(model.s.minute))
	if issue.is_empty():
		for id in shipment.loads: Ledger.ship_load(ledger,id,shipment_id,int(shipment.departed_at))
	return issue

## The loads of a shipment that hold a lot which may not leave.
static func held_loads(model, shipment: Dictionary) -> Array:
	return shipment.loads.filter(func(id): return Ledger.lots_in_load(model.s.get(Ledger.KEY,{}),id).any(func(record): return record.state!="finished"))

## Puts the held loads of a loaded truck back in staging, so the others can still leave.
static func take_off_held(model, shipment_id: String) -> String:
	var plan: Dictionary=model.s[KEY]
	var pk: Dictionary=model.s[Packaging.KEY]
	var shipment: Dictionary=find(plan.shipments,shipment_id)
	if shipment.is_empty() or shipment.state!="loaded": return "Shipment %s is not loaded." % shipment_id
	var held: Array=held_loads(model,shipment)
	if held.is_empty() or held.size()==shipment.loads.size(): return "Shipment %s has no held load to take off, or nothing else to send." % shipment_id
	for id in held: mark_load(pk,plan,Packaging.load_record(pk,id),"staged",int(model.s.minute))
	shipment.loads=shipment.loads.filter(func(id): return id not in held)
	shipment.positions=reserve(find(plan.carriers,shipment.carrier),shipment_loads(pk,shipment)).positions
	return ""

## Bills the floor orders of a delivered shipment: each order for its own received units, once.
static func bill_delivery(model, shipment_id: String) -> void:
	var received: Dictionary=find(model.s[KEY].shipments,shipment_id).pod.received
	for order_id in received:
		var job: Dictionary=floor_order(model,order_id)
		if job.is_empty() or int(received[order_id])<1 or not from_stock(model,order_id): continue
		var order: Dictionary=find(model.s[KEY].orders,order_id)
		if model.s.has("finance"): model.invoice_shipment(int(job.id),shipment_id,int(received[order_id]),int(order.qty),str(order.item))
		elif delivered(model.s[KEY],order_id)>=int(order.qty): model.deliver_order(job)

## The customer paid a floor order's invoice for a desk shipment: the desk shows the same payment.
static func collected(model, job: Dictionary, shipment_id: String) -> void:
	var plan: Dictionary=model.s.get(KEY,{})
	var shipment: Dictionary=find(plan.get("shipments",[]),shipment_id)
	if shipment.is_empty(): return
	var order_id: String=str(job.get("outbound_order",""))
	record_payment(plan,order_id,mini(int(shipment.pod.received.get(order_id,0))*int(find(plan.orders,order_id).get("price",0)),balance(plan,order_id)),int(model.s.minute))

## Every packed lot names a load that lists it at its revision, and has shipped exactly when that load has.
## The ledger is shared by the sites and the loads stay with the floor that packed them, so parked floors count too.
static func lots_issue(state: Dictionary) -> String:
	var units: Dictionary={}
	var loads: Array=state.get(Packaging.KEY,{}).get("loads",[]).duplicate()
	var sites=state.get("sites",{}) # site_market.gd KEY; its own check refuses a malformed one
	var parked=sites.get("parked",{}) if sites is Dictionary else {}
	for site in parked.values() if parked is Dictionary else []:
		var floor=site.get("floor") if site is Dictionary else null
		var packed=floor.get(Packaging.KEY) if floor is Dictionary else null
		if packed is Dictionary and Packaging.state_issue(packed).is_empty(): loads.append_array(packed.loads)
	for record in state.get(Ledger.KEY,{}).get("lots",[]):
		if not record.has("load"): continue
		var unit_load: Dictionary=find(loads,record.load)
		var lines: Array=unit_load.get("contents",[]).filter(func(line): return line.item==record.item and lot_label(int(record.id)) in line.get("lots",[]))
		if lines.size()!=1 or (record.state=="shipped")!=(unit_load.state in ["departed","delivered","refused","returned"]): return "Lot %d does not match load %s." % [int(record.id)+1,record.load]
		units[record.load]=int(units.get(record.load,0))+int(record.quantity)
		if units[record.load]>int(lines[0].qty): return "Lot %d does not match load %s." % [int(record.id)+1,record.load]
	return ""

# ---- staging (MF-019, HF-10) ----

static func staged_count(pk: Dictionary) -> int:
	return pk.loads.filter(func(unit_load): return unit_load.state=="staged").size()

## Release a packed load to staging. A full staging area blocks the release and returns the decision.
static func stage(plan: Dictionary, pk: Dictionary, load_id: String, minute: int) -> Dictionary:
	var unit_load: Dictionary=Packaging.load_record(pk,load_id)
	if unit_load.is_empty(): return {"error":"Unknown load %s." % load_id}
	if unit_load.state!="packed": return {"error":"Load %s is not waiting at packing." % unit_load.id}
	if minute<int(unit_load.ready_at): return {"error":"Load %s is still being packed until minute %d." % [unit_load.id,int(unit_load.ready_at)]}
	var used: int=staged_count(pk)
	if used>=int(plan.staging_capacity):
		return {"error":"Staging is full (%d of %d). Load %s stays at packing." % [used,int(plan.staging_capacity),unit_load.id],
			"options":["Add staging space","Book an earlier pickup","Hold at packing"]}
	mark_load(pk,plan,unit_load,"staged",minute)
	return {}

static func add_staging(plan: Dictionary, extra: int) -> String:
	if extra<1 or int(plan.staging_capacity)+extra>256: return "Staging holds 1–256 loads."
	plan.staging_capacity=int(plan.staging_capacity)+extra
	return ""

# ---- vehicle fit (MF-017, MF-020) ----

static func position_cm(carrier: Dictionary) -> int:
	return maxi(1,int(carrier.interior_cm[0])/int(carrier.positions))

static func positions_needed(carrier: Dictionary, unit_load: Dictionary) -> int:
	var foot: Array=[int(unit_load.outer_cm[0]),int(unit_load.outer_cm[1])]
	foot.sort()
	return maxi(1,ceili(float(foot[1])/float(position_cm(carrier))))

## Empty when one load fits the vehicle by kind, height (interior and door) and width; otherwise the reason.
static func load_fit_issue(carrier: Dictionary, unit_load: Dictionary) -> String:
	if unit_load.kind not in carrier.eligible: return "%s does not carry %s loads." % [carrier.name,unit_load.kind]
	var tall: int=int(unit_load.outer_cm[2])
	var headroom: int=mini(int(carrier.interior_cm[2]),int(carrier.door_cm[1]))
	if tall>headroom: return "Load %s is %d cm high; %s takes %d cm." % [unit_load.id,tall,carrier.name,headroom]
	var foot: Array=[int(unit_load.outer_cm[0]),int(unit_load.outer_cm[1])]
	foot.sort()
	var span: int=mini(int(carrier.interior_cm[1]),int(carrier.door_cm[0]))
	if foot[0]>span: return "Load %s is %d cm wide; %s takes %d cm." % [unit_load.id,foot[0],carrier.name,span]
	if foot[1]>int(carrier.interior_cm[0]): return "Load %s is %d cm long; %s is %d cm deep." % [unit_load.id,foot[1],carrier.name,int(carrier.interior_cm[0])]
	return ""

## Reserve specific floor positions for loads in order. Returns {"positions": {load: [first, count]}, "gross": kg} or {"error"}.
static func reserve(carrier: Dictionary, loads: Array) -> Dictionary:
	var positions: Dictionary={}
	var next: int=0
	var gross: int=0
	for unit_load in loads:
		var issue: String=load_fit_issue(carrier,unit_load)
		if not issue.is_empty(): return {"error":issue}
		gross+=int(unit_load.gross_kg)
		if gross>int(carrier.payload_kg):
			return {"error":"Payload %d kg of %d kg: load %s adds %d kg." % [gross,int(carrier.payload_kg),unit_load.id,int(unit_load.gross_kg)]}
		var need: int=positions_needed(carrier,unit_load)
		if next+need>int(carrier.positions):
			return {"error":"No floor position left for load %s: it needs %d, %d free." % [unit_load.id,need,int(carrier.positions)-next]}
		positions[unit_load.id]=[next,need]
		next+=need
	return {"positions":positions,"gross":gross}

# ---- load-position preview and axle limits (HF-11) ----
## Optional carrier fields: axle_cm [front, rear] measured from the deck front, axle_limits_kg
## [front, rear], tare_axle_kg [front, rear], and jurisdiction (a short label). When axle data is
## missing, or a load lacks dimensions or mass, the preview is marked requires_review instead of
## claiming a fit.

static func axle_profile_issue(carrier: Dictionary) -> String:
	var label: String=str(carrier.get("id","carrier"))
	var keys: Array=["axle_cm","axle_limits_kg","tare_axle_kg"]
	var present: Array=keys.filter(func(k): return carrier.has(k))
	if present.is_empty():
		if carrier.has("jurisdiction") and not Items.valid_name(carrier.jurisdiction): return "%s jurisdiction must be a short name." % label
		return ""
	if present.size()!=keys.size(): return "%s axle data needs axle_cm, axle_limits_kg and tare_axle_kg together." % label
	for key in keys:
		var pair=carrier[key]
		if not pair is Array or pair.size()!=2 or not pair.all(func(v): return Units.whole(v,0,100000)): return "%s %s must be [front, rear]." % [label,key]
	if int(carrier.axle_cm[0])>=int(carrier.axle_cm[1]): return "%s front axle must be ahead of the rear axle." % label
	if int(carrier.axle_limits_kg[0])<=0 or int(carrier.axle_limits_kg[1])<=0: return "%s axle limits must be positive." % label
	if carrier.has("jurisdiction") and not Items.valid_name(carrier.jurisdiction): return "%s jurisdiction must be a short name." % label
	return ""

static func has_axle_profile(carrier: Dictionary) -> bool:
	return carrier.has("axle_cm") and carrier.has("axle_limits_kg") and carrier.has("tare_axle_kg")

## Preview where each load sits (front-to-back positions and deck span in cm), the axle loads when
## known, and one status: "fits", "rejected" (with a specific reason) or "requires_review" (with the
## unknown details). Does not change any state.
static func preview(carrier: Dictionary, loads: Array) -> Dictionary:
	var unknown: PackedStringArray=[]
	var known: Array=[]
	for unit_load in loads:
		if not unit_load is Dictionary or not unit_load.has("outer_cm") or not unit_load.has("gross_kg"):
			unknown.append("load %s has no dimensions or mass" % str(unit_load.get("id","?") if unit_load is Dictionary else "?"))
		else: known.append(unit_load)
	var reserved: Dictionary=reserve(carrier,known)
	if reserved.has("error"): return {"status":"rejected","reason":reserved.error,"placements":[],"unknown":unknown}
	var step: int=position_cm(carrier)
	var placements: Array=[]
	var front_kg := 0.0
	var rear_kg := 0.0
	var axles: bool=has_axle_profile(carrier)
	var front: float=float(carrier.get("axle_cm",[0,1])[0])
	var rear: float=float(carrier.get("axle_cm",[0,1])[1])
	for unit_load in known:
		var slot: Array=reserved.positions[unit_load.id]
		var from_cm: int=int(slot[0])*step
		var to_cm: int=(int(slot[0])+int(slot[1]))*step
		var centre: float=(from_cm+to_cm)/2.0
		var row: Dictionary={"load":unit_load.id,"first_position":int(slot[0]),"positions":int(slot[1]),"from_cm":from_cm,"to_cm":to_cm,"kg":int(unit_load.gross_kg)}
		if axles:
			var share_rear: float=clampf((centre-front)/(rear-front),-1.0,2.0)
			row.rear_kg=roundi(float(unit_load.gross_kg)*share_rear)
			row.front_kg=int(unit_load.gross_kg)-int(row.rear_kg)
			front_kg+=row.front_kg
			rear_kg+=row.rear_kg
		placements.append(row)
	var result: Dictionary={"status":"fits","placements":placements,"gross":int(reserved.gross),"unknown":unknown,
		"jurisdiction":str(carrier.get("jurisdiction",""))}
	if axles:
		var axle_front: int=int(carrier.tare_axle_kg[0])+roundi(front_kg)
		var axle_rear: int=int(carrier.tare_axle_kg[1])+roundi(rear_kg)
		result.axle_kg=[axle_front,axle_rear]
		result.axle_limits_kg=[int(carrier.axle_limits_kg[0]),int(carrier.axle_limits_kg[1])]
		if axle_front>int(carrier.axle_limits_kg[0]):
			result.status="rejected"
			result.reason="Front axle %d kg of %d kg on %s; move weight rearward." % [axle_front,int(carrier.axle_limits_kg[0]),carrier.name]
		elif axle_rear>int(carrier.axle_limits_kg[1]):
			result.status="rejected"
			result.reason="Rear axle %d kg of %d kg on %s; move weight forward." % [axle_rear,int(carrier.axle_limits_kg[1]),carrier.name]
		elif rear_kg<0.0 or front_kg<0.0:
			result.status="requires_review"
			unknown.append("load sits outside the axle span; check overhang")
	else:
		unknown.append("%s has no axle profile%s" % [carrier.name," for "+str(carrier.jurisdiction) if carrier.has("jurisdiction") else ""])
	if result.status=="fits" and not unknown.is_empty(): result.status="requires_review"
	result.unknown=unknown
	return result

# ---- consolidation and carrier slots (MF-019, HF-10, MF-020) ----

static func order_qty_in(loads: Array) -> Dictionary:
	var by_order: Dictionary={}
	for unit_load in loads:
		for line in unit_load.contents: by_order[line.order]=int(by_order.get(line.order,0))+int(line.qty)
	return by_order

static func shipped_before(plan: Dictionary, pk: Dictionary, order_id: String, skip: String="") -> int:
	var total: int=0
	for shipment in plan.shipments:
		if shipment.id==skip: continue
		total+=int(order_qty_in(shipment_loads(pk,shipment)).get(order_id,0))
	return total

static func shipment_loads(pk: Dictionary, shipment: Dictionary) -> Array:
	var loads: Array=[]
	for id in shipment.loads: loads.append(Packaging.load_record(pk,id))
	return loads

## Empty when these loads may travel together under their customers' consolidation and partial rules.
static func consolidation_issue(plan: Dictionary, pk: Dictionary, loads: Array, skip: String="") -> String:
	var by_order: Dictionary=order_qty_in(loads)
	var customers: Array=[]
	for order_id in by_order:
		var order: Dictionary=find(plan.orders,order_id)
		if order.is_empty(): return "Unknown order %s." % order_id
		if order.customer not in customers: customers.append(order.customer)
		var customer: Dictionary=find(plan.customers,order.customer)
		var total: int=int(by_order[order_id])+shipped_before(plan,pk,order_id,skip)
		if total>int(order.qty): return "Order %s would ship %d of %d." % [order.id,total,int(order.qty)]
		if total<int(order.qty) and not customer.partial:
			return "%s does not accept partial shipments: order %s has %d of %d here." % [customer.name,order.id,total,int(order.qty)]
	if by_order.size()>1:
		for id in customers:
			var customer: Dictionary=find(plan.customers,id)
			if not customer.consolidate: return "%s does not allow its orders to share a shipment." % customer.name
	return ""

## The first pickup after `after` whose cutoff has not passed at `minute`; -1 when none is left.
static func next_slot(carrier: Dictionary, minute: int, after: int=-1) -> int:
	for slot in carrier.slots:
		if int(slot)>after and int(slot)-int(carrier.cutoff_minutes)>=minute: return int(slot)
	return -1

static func slot_issue(carrier: Dictionary, slot: int, minute: int) -> String:
	if carrier.service=="dedicated":
		if slot<minute+int(carrier.lead_minutes): return "%s needs %d minutes' notice; earliest pickup minute %d." % [carrier.name,int(carrier.lead_minutes),minute+int(carrier.lead_minutes)]
		return ""
	if not carrier.slots.any(func(s): return int(s)==slot): return "%s has no pickup at minute %d." % [carrier.name,slot]
	if minute>slot-int(carrier.cutoff_minutes): return "Missed the cutoff for the pickup at minute %d (cutoff minute %d)." % [slot,slot-int(carrier.cutoff_minutes)]
	return ""

## Build a shipment on a carrier slot from staged loads, reserving truck positions. {"shipment"} or {"error"}.
static func build(plan: Dictionary, pk: Dictionary, carrier_id: String, slot: int, load_ids: Array, minute: int) -> Dictionary:
	var carrier: Dictionary=find(plan.carriers,carrier_id)
	if carrier.is_empty(): return {"error":"Unknown carrier %s." % carrier_id}
	if load_ids.is_empty(): return {"error":"Choose at least one staged load."}
	if plan.shipments.size()>=MAX_SHIPMENTS: return {"error":"The shipment list is full."}
	var loads: Array=[]
	for id in load_ids:
		var unit_load: Dictionary=Packaging.load_record(pk,str(id))
		if unit_load.is_empty(): return {"error":"Unknown load %s." % id}
		if unit_load.state!="staged": return {"error":"Load %s is not in staging." % unit_load.id}
		if plan.shipments.any(func(s): return unit_load.id in s.loads): return {"error":"Load %s is already on a shipment." % unit_load.id}
		loads.append(unit_load)
	var issue: String=slot_issue(carrier,slot,minute)
	if issue.is_empty(): issue=consolidation_issue(plan,pk,loads)
	if not issue.is_empty(): return {"error":issue}
	var reserved: Dictionary=reserve(carrier,loads)
	if reserved.has("error"): return reserved
	if has_axle_profile(carrier):
		var axle_check: Dictionary=preview(carrier,loads)
		if axle_check.status=="rejected": return {"error":axle_check.reason}
	var shipment: Dictionary={"id":"SH-%04d" % int(plan.next_shipment),"carrier":carrier.id,"slot":slot,"loads":load_ids.duplicate(),
		"positions":reserved.positions,"state":"built","loading_start":-1,"loading_finish":-1,"departed_at":-1,
		"eta":slot+int(carrier.transit_minutes),"freight_cost":int(carrier.cost),"pod":{},"split_from":""}
	plan.next_shipment=int(plan.next_shipment)+1
	plan.shipments.append(shipment)
	return {"shipment":shipment}

## Start loading on the shared loader (forklift). Loading that cannot finish by the pickup misses it.
static func start_loading(plan: Dictionary, pk: Dictionary, shipment_id: String, minute: int) -> String:
	var shipment: Dictionary=find(plan.shipments,shipment_id)
	if shipment.is_empty(): return "Unknown shipment %s." % shipment_id
	if shipment.state!="built": return "Shipment %s is not waiting to load." % shipment.id
	var used: int=0
	for id in shipment.positions: used+=int(shipment.positions[id][1])
	var start: int=maxi(minute,int(plan.loader_free_at))
	var finish: int=start+used*int(plan.loader_minutes_per_position)
	if finish>int(shipment.slot):
		shipment.state="missed"
		log_event(plan,minute,shipment.id,"missed")
		if start>minute:
			return "Shipment %s misses the pickup at minute %d: the shared forklift is busy until minute %d, so loading would finish at minute %d." % [shipment.id,int(shipment.slot),start,finish]
		return "Shipment %s misses the pickup at minute %d: loading would finish at minute %d." % [shipment.id,int(shipment.slot),finish]
	shipment.state="loading"
	shipment.loading_start=start
	shipment.loading_finish=finish
	plan.loader_free_at=finish
	log_event(plan,start,shipment.id,"loading")
	for unit_load in shipment_loads(pk,shipment): mark_load(pk,plan,unit_load,"loading",start)
	return ""

static func finish_loading(plan: Dictionary, pk: Dictionary, shipment_id: String, minute: int) -> String:
	var shipment: Dictionary=find(plan.shipments,shipment_id)
	if shipment.is_empty() or shipment.state!="loading": return "Shipment %s is not loading." % shipment_id
	if minute<int(shipment.loading_finish): return "Shipment %s finishes loading at minute %d." % [shipment.id,int(shipment.loading_finish)]
	shipment.state="loaded"
	log_event(plan,minute,shipment.id,"loaded")
	for unit_load in shipment_loads(pk,shipment): mark_load(pk,plan,unit_load,"loaded",minute)
	return ""

## Verify every load's identity and release the shipment; it departs at its pickup and is in transit.
static func release(plan: Dictionary, pk: Dictionary, shipment_id: String, minute: int) -> String:
	var shipment: Dictionary=find(plan.shipments,shipment_id)
	if shipment.is_empty() or shipment.state!="loaded": return "Shipment %s is not loaded." % shipment_id
	if minute>int(shipment.slot):
		# A loaded truck that was not released in time is a missed pickup too, so the desk can rebook it.
		shipment.state="missed"
		log_event(plan,minute,shipment.id,"missed")
		return "Shipment %s missed its pickup at minute %d." % [shipment.id,int(shipment.slot)]
	for unit_load in shipment_loads(pk,shipment):
		var issue: String=Packaging.verify_label(pk,unit_load.id,minute)
		if not issue.is_empty(): return issue
		if not unit_load.hold.is_empty(): return "Load %s is on hold (%s); it cannot leave." % [unit_load.id,unit_load.hold]
	shipment.state="departed"
	shipment.departed_at=int(shipment.slot)
	log_event(plan,shipment.departed_at,shipment.id,"departed")
	log_event(plan,shipment.departed_at,shipment.id,"in_transit")
	for unit_load in shipment_loads(pk,shipment): mark_load(pk,plan,unit_load,"departed",shipment.departed_at)
	return ""

# ---- missed slot: hold, partial, expedite (MF-020) ----

static func promise_for(plan: Dictionary, arrivals: Dictionary) -> Dictionary:
	var promise: Dictionary={}
	for order_id in arrivals:
		var order: Dictionary=find(plan.orders,order_id)
		var first: int=arrivals[order_id].min()
		var last: int=arrivals[order_id].max()
		promise[order_id]="on time" if last<=int(order.due) else ("partial" if first<=int(order.due) else "late")
	return promise

static func arrivals_of(loads: Array, eta: int, into: Dictionary) -> Dictionary:
	for unit_load in loads:
		for line in unit_load.contents:
			if not into.has(line.order): into[line.order]=[]
			into[line.order].append(eta)
	return into

## Combined against separate shipping for two groups of load ids, from `minute` (#1265). Each option has
## possible, reason, shipments, freight, loading_minutes, arrivals {order: ETA} and promise {order: outcome}.
static func compare_shipping(plan: Dictionary, pk: Dictionary, carrier_id: String, group_a: Array, group_b: Array, minute: int) -> Dictionary:
	var carrier: Dictionary=find(plan.carriers,carrier_id)
	if carrier.is_empty(): return {"error":"Unknown carrier %s." % carrier_id}
	var loads_a: Array=_group_loads(pk,group_a)
	var loads_b: Array=_group_loads(pk,group_b)
	if loads_a.is_empty() or loads_b.is_empty() or loads_a.has(null) or loads_b.has(null): return {"error":"Choose two groups of known loads."}
	var both: Array=loads_a+loads_b
	var free: int=maxi(minute,int(plan.loader_free_at))
	var combined: Dictionary=_option(plan,pk,carrier,[both],minute,[free])
	var issue: String=consolidation_issue(plan,pk,both)
	if not issue.is_empty(): combined=_blocked(issue)
	var separate: Dictionary=_option(plan,pk,carrier,[loads_a,loads_b],minute,[free,free])
	return {"combined":combined,"separate":separate}

static func _group_loads(pk: Dictionary, ids: Array) -> Array:
	var loads: Array=[]
	for id in ids:
		var unit_load: Dictionary=Packaging.load_record(pk,str(id))
		loads.append(unit_load if not unit_load.is_empty() else null)
	return loads

static func _blocked(reason: String) -> Dictionary:
	return {"possible":false,"reason":reason,"shipments":0,"freight":0,"loading_minutes":0,"arrivals":{},"promise":{},"slots":[]}

## One shipment per group of loads, loaded in order on the shared forklift from the given start minutes.
static func _option(plan: Dictionary, pk: Dictionary, carrier: Dictionary, groups: Array, minute: int, starts: Array) -> Dictionary:
	var arrivals: Dictionary={}
	var slots: Array=[]
	var total_load: int=0
	var finish: int=int(starts[0])
	for index in groups.size():
		var reserved: Dictionary=reserve(carrier,groups[index])
		if reserved.has("error"): return _blocked(reserved.error)
		var used: int=0
		for id in reserved.positions: used+=int(reserved.positions[id][1])
		var minutes: int=used*int(plan.loader_minutes_per_position)
		var start: int=maxi(int(starts[index]),finish)
		finish=start+minutes
		total_load+=minutes
		var slot: int=first_slot(carrier,minute,finish)
		if slot<0: return _blocked("No pickup on %s leaves enough time to load by minute %d." % [carrier.name,finish])
		slots.append(slot)
		arrivals_of(groups[index],slot+int(carrier.transit_minutes),arrivals)
	return {"possible":true,"reason":"","shipments":groups.size(),"freight":groups.size()*int(carrier.cost),"loading_minutes":total_load,"arrivals":arrivals,"promise":promise_for(plan,arrivals),"slots":slots}

## The first pickup that is still bookable at `minute` and leaves after loading ends at `ready`; -1 when none.
static func first_slot(carrier: Dictionary, minute: int, ready: int) -> int:
	if carrier.service=="dedicated": return maxi(minute+int(carrier.lead_minutes),ready)
	for slot in carrier.slots:
		if int(slot)-int(carrier.cutoff_minutes)>=minute and ready<=int(slot): return int(slot)
	return -1

## Compare holding for the next slot, shipping part on another service, and booking the dedicated option.
static func missed_options(plan: Dictionary, pk: Dictionary, shipment_id: String, minute: int) -> Array:
	var shipment: Dictionary=find(plan.shipments,shipment_id)
	if shipment.is_empty() or shipment.state!="missed": return []
	var carrier: Dictionary=find(plan.carriers,shipment.carrier)
	var loads: Array=shipment_loads(pk,shipment)
	var fee: int=int(carrier.missed_fee)
	var options: Array=[]
	var hold: Dictionary={"kind":"hold","available":false,"reason":"","eta":-1,"freight_cost":0,"promise":{}}
	var held: int=next_slot(carrier,minute,int(shipment.slot)) if carrier.service!="dedicated" else -1
	if held<0: hold.reason="No later pickup from %s." % carrier.name
	else:
		hold.slot=held
		hold.eta=held+int(carrier.transit_minutes)
		hold.freight_cost=int(carrier.cost)+fee
		hold.promise=promise_for(plan,arrivals_of(loads,hold.eta,{}))
		hold.available=true
		for order_id in hold.promise:
			var customer: Dictionary=find(plan.customers,find(plan.orders,order_id).customer)
			var waited: int=held-int(shipment.slot)
			if waited>int(customer.max_wait_minutes):
				hold.available=false
				hold.reason="Holding waits %d min; %s allows %d." % [waited,customer.name,int(customer.max_wait_minutes)]
	options.append(hold)
	var partial: Dictionary={"kind":"partial","available":false,"reason":"No other service can take part of this shipment.","eta":-1,"freight_cost":0,"promise":{}}
	for id in order_qty_in(loads):
		var customer: Dictionary=find(plan.customers,find(plan.orders,id).customer)
		if not customer.partial:
			partial.reason="%s does not accept partial shipments." % customer.name
			break
	if partial.reason.begins_with("No other") and held>=0:
		for other in plan.carriers:
			if other.id==carrier.id or other.service=="dedicated": continue
			var slot: int=next_slot(other,minute)
			if slot<0 or slot>=held: continue
			var subset: Array=[]
			for unit_load in loads:
				if not reserve(other,subset+[unit_load]).has("error"): subset.append(unit_load)
			if subset.is_empty() or subset.size()==loads.size(): continue
			var rest: Array=loads.filter(func(unit_load): return unit_load not in subset)
			partial.available=true
			partial.reason=""
			partial.carrier=other.id
			partial.slot=slot
			partial.loads=subset.map(func(unit_load): return unit_load.id)
			partial.eta=slot+int(other.transit_minutes)
			partial.freight_cost=int(other.cost)+int(carrier.cost)+fee
			partial.promise=promise_for(plan,arrivals_of(rest,held+int(carrier.transit_minutes),arrivals_of(subset,partial.eta,{})))
			break
	options.append(partial)
	var expedite: Dictionary={"kind":"expedite","available":false,"reason":"No dedicated service is configured.","eta":-1,"freight_cost":0,"promise":{}}
	for other in plan.carriers:
		if other.service!="dedicated": continue
		var fit: Dictionary=reserve(other,loads)
		if fit.has("error"):
			expedite.reason=fit.error
			continue
		expedite.available=true
		expedite.reason=""
		expedite.carrier=other.id
		expedite.slot=minute+int(other.lead_minutes)
		expedite.eta=expedite.slot+int(other.transit_minutes)
		expedite.freight_cost=int(other.cost)+fee
		expedite.promise=promise_for(plan,arrivals_of(loads,expedite.eta,{}))
		break
	options.append(expedite)
	return options

## Apply one missed-slot option. ETA, freight cost and the promise change with it.
static func rebook(plan: Dictionary, pk: Dictionary, shipment_id: String, kind: String, minute: int) -> String:
	var shipment: Dictionary=find(plan.shipments,shipment_id)
	var chosen: Dictionary={}
	for option in missed_options(plan,pk,shipment_id,minute):
		if option.kind==kind: chosen=option
	if chosen.is_empty(): return "Shipment %s has no %s option." % [shipment_id,kind]
	if not chosen.available: return chosen.reason
	var carrier: Dictionary=find(plan.carriers,shipment.carrier)
	for unit_load in shipment_loads(pk,shipment): mark_load(pk,plan,unit_load,"staged",minute)
	if kind=="partial":
		if plan.shipments.size()>=MAX_SHIPMENTS: return "The shipment list is full."
		var other: Dictionary=find(plan.carriers,chosen.carrier)
		var subset: Array=chosen.loads
		var split: Dictionary={"id":"SH-%04d" % int(plan.next_shipment),"carrier":other.id,"slot":chosen.slot,"loads":subset.duplicate(),
			"positions":reserve(other,subset.map(func(id): return Packaging.load_record(pk,id))).positions,"state":"built",
			"loading_start":-1,"loading_finish":-1,"departed_at":-1,"eta":chosen.eta,"freight_cost":int(other.cost),"pod":{},"split_from":shipment.id}
		plan.next_shipment=int(plan.next_shipment)+1
		plan.shipments.append(split)
		shipment.loads=shipment.loads.filter(func(id): return id not in subset)
		kind="hold"
		chosen={"slot":next_slot(carrier,minute,int(shipment.slot)),"freight_cost":int(carrier.cost)+int(carrier.missed_fee)}
	elif kind=="expedite":
		carrier=find(plan.carriers,chosen.carrier)
		shipment.carrier=carrier.id
	shipment.slot=int(chosen.slot)
	shipment.positions=reserve(carrier,shipment_loads(pk,shipment)).positions
	shipment.eta=int(shipment.slot)+int(carrier.transit_minutes)
	shipment.freight_cost=int(chosen.freight_cost)
	shipment.state="built"
	return ""

# ---- delivery, proof of delivery and payment (HF-12, MF-022) ----

## Record arrival with proof of delivery. `received` maps order -> units accepted (empty = everything);
## `refused` records a refusal with no units accepted.
static func deliver(plan: Dictionary, pk: Dictionary, shipment_id: String, minute: int, signed_by: String, received: Dictionary={}, refused: bool=false) -> String:
	var shipment: Dictionary=find(plan.shipments,shipment_id)
	if shipment.is_empty() or shipment.state!="departed": return "Shipment %s is not in transit." % shipment_id
	if minute<int(shipment.departed_at): return "Delivery cannot be before departure."
	if not Items.valid_name(signed_by): return "Proof of delivery needs a name."
	var on_board: Dictionary=order_qty_in(shipment_loads(pk,shipment))
	var accepted: Dictionary={}
	if not refused:
		for order_id in on_board: accepted[order_id]=int(received.get(order_id,on_board[order_id]))
		for order_id in received:
			if not on_board.has(order_id) or not Units.whole(received[order_id],0,int(on_board[order_id])):
				return "Shipment %s carried no %s units for order %s." % [shipment.id,str(received[order_id]),order_id]
	shipment.pod={"minute":minute,"signed_by":signed_by,"received":accepted}
	Returns.record_support(plan,accepted,minute)
	shipment.state="refused" if refused else "delivered"
	log_event(plan,minute,shipment.id,shipment.state)
	for unit_load in shipment_loads(pk,shipment): mark_load(pk,plan,unit_load,shipment.state,minute)
	return ""

static func credits(plan: Dictionary, order_id: String) -> int:
	var total: int=0
	for case in plan.returns:
		if case.order==order_id and case.resolution.get("kind","")=="credit": total+=int(case.resolution.amount)
	return total

static func delivered(plan: Dictionary, order_id: String, by_minute: int=MAX_MINUTE) -> int:
	var total: int=0
	for shipment in plan.shipments:
		if shipment.state=="delivered" and int(shipment.pod.minute)<=by_minute: total+=int(shipment.pod.received.get(order_id,0))
	return total

static func paid(plan: Dictionary, order_id: String) -> int:
	var total: int=0
	for payment in plan.payments:
		if payment.order==order_id: total+=int(payment.amount)
	return total

## Gross invoice for delivered units; credits are separate, so a credit after payment leaves a credit balance.
static func invoiced(plan: Dictionary, order_id: String) -> int:
	var order: Dictionary=find(plan.orders,order_id)
	return delivered(plan,order_id)*int(order.price)

static func balance(plan: Dictionary, order_id: String) -> int:
	return invoiced(plan,order_id)-credits(plan,order_id)-paid(plan,order_id)

static func record_payment(plan: Dictionary, order_id: String, amount: int, minute: int) -> String:
	var order: Dictionary=find(plan.orders,order_id)
	if order.is_empty(): return "Unknown order %s." % order_id
	var outstanding: int=balance(plan,order_id)
	if amount<1 or amount>outstanding: return "Order %s has %d outstanding." % [order.id,outstanding]
	if plan.payments.size()>=MAX_PAYMENTS: return "The payment list is full."
	plan.payments.append({"order":order.id,"amount":amount,"minute":minute})
	if balance(plan,order_id)<=0 and delivered(plan,order_id)>=int(order.qty): log_event(plan,minute,order.id,"paid")
	return ""

## Every fulfilment quantity for one order, measured separately, and its OTIF outcome.
static func order_status(plan: Dictionary, pk: Dictionary, order_id: String) -> Dictionary:
	var order: Dictionary=find(plan.orders,order_id)
	if order.is_empty(): return {}
	var counts: Dictionary={"packed":0,"staged":0,"loaded":0,"shipped":0,"refused":0,"returned":0}
	for unit_load in pk.loads:
		for line in unit_load.contents:
			if line.order!=order_id: continue
			var qty: int=int(line.qty)
			counts.packed+=qty
			if unit_load.state=="staged": counts.staged+=qty
			if unit_load.state in ["loading","loaded"]: counts.loaded+=qty
			if unit_load.state in ["departed","delivered","refused","returned"]: counts.shipped+=qty
			if unit_load.state=="refused": counts.refused+=qty
	for case in plan.returns:
		if case.order==order_id: counts.returned+=int(case.qty)
	var on_time: int=delivered(plan,order_id,int(order.due))
	var total: int=delivered(plan,order_id)
	var outcome: String="open"
	if on_time>=int(order.qty): outcome="on time in full"
	elif on_time>0: outcome="partial"
	elif total>=int(order.qty): outcome="late"
	elif total>0: outcome="late partial"
	var status: Dictionary={"order":order.id,"ordered":int(order.qty),"ready":int(order.ready),"delivered":total,
		"delivered_on_time":on_time,"invoiced":invoiced(plan,order_id),"credited":credits(plan,order_id),
		"paid":paid(plan,order_id),"balance":balance(plan,order_id),"outcome":outcome}
	status.merge(counts)
	return status

## Production, service and collections measured independently across all orders.
static func measures(plan: Dictionary, pk: Dictionary, minute: int) -> Dictionary:
	var result: Dictionary={"ready":0,"ordered":0,"shipped":0,"delivered":0,"due":0,"otif":0,"invoiced":0,"credited":0,"paid":0}
	for order in plan.orders:
		var status: Dictionary=order_status(plan,pk,order.id)
		result.ready+=status.ready
		result.ordered+=status.ordered
		result.shipped+=status.shipped
		result.delivered+=status.delivered
		result.invoiced+=status.invoiced
		result.credited+=status.credited
		result.paid+=status.paid
		if int(order.due)<=minute:
			result.due+=1
			if status.outcome=="on time in full": result.otif+=1
	result.otif_percent=0 if result.due==0 else int(round(100.0*result.otif/result.due))
	result.outstanding=result.invoiced-result.credited-result.paid
	return result

# ---- state ----

static func carrier_issue(carrier) -> String:
	if not carrier is Dictionary or not Items.valid_id(carrier.get("id")) or not Items.valid_name(carrier.get("name")): return "Each carrier needs an id and a name."
	var label: String=carrier.id
	if carrier.get("service") not in SERVICES: return "%s service must be %s." % [label,", ".join(SERVICES)]
	var slots=carrier.get("slots")
	if not slots is Array or slots.size()>64 or not slots.all(func(s): return Units.whole(s,0,MAX_MINUTE)): return "%s pickup slots must be minutes." % label
	for index in range(1,slots.size()):
		if int(slots[index])<=int(slots[index-1]): return "%s pickup slots must be in order." % label
	if (carrier.service=="dedicated")!=slots.is_empty(): return "%s: a dedicated service is booked on demand; other services list their slots." % label
	for field in ["cutoff_minutes","transit_minutes","lead_minutes"]:
		if not Units.whole(carrier.get(field),0,100000): return "%s needs %s." % [label,field]
	if not Units.whole(carrier.get("cost"),0,10000000) or not Units.whole(carrier.get("missed_fee"),0,10000000): return "%s needs a cost and a missed-pickup fee." % label
	if not Items.valid_dims(carrier.get("interior_cm")): return "%s needs interior_cm [length, width, height]." % label
	var door=carrier.get("door_cm")
	if not door is Array or door.size()!=2 or not door.all(func(v): return Units.whole(v,1,Items.MAX_CM)): return "%s needs door_cm [width, height]." % label
	if not Units.whole(carrier.get("payload_kg"),1,100000) or not Units.whole(carrier.get("positions"),1,64): return "%s needs a payload and 1–64 floor positions." % label
	var eligible=carrier.get("eligible")
	if not eligible is Array or eligible.is_empty() or not eligible.all(func(k): return k in Packaging.KINDS): return "%s must list the container kinds it carries." % label
	if not Units.whole(carrier.get("dock_skill",-1),-1,100): return "%s dock_skill must be a process number." % label
	var axle_issue: String=axle_profile_issue(carrier)
	if not axle_issue.is_empty(): return axle_issue
	return ""

static func customer_issue(customer) -> String:
	if not customer is Dictionary or not Items.valid_id(customer.get("id")) or not Items.valid_name(customer.get("name")): return "Each customer needs an id and a name."
	if not customer.get("consolidate") is bool or not customer.get("partial") is bool: return "%s consolidate and partial are true or false." % customer.id
	if not Units.whole(customer.get("max_wait_minutes"),0,100000) or not Units.whole(customer.get("terms_minutes"),0,1000000): return "%s needs a maximum wait and payment terms." % customer.id
	return ""

static func order_issue(order, customers: Array) -> String:
	if not order is Dictionary or not Items.valid_id(order.get("id")) or not Items.valid_id(order.get("item")): return "Each order needs an id and an item."
	if not customers.any(func(c): return c.id==order.get("customer")): return "Order %s names an unknown customer." % order.id
	if not Units.whole(order.get("qty"),1,100000) or not Units.whole(order.get("ready"),0,int(order.qty)): return "Order %s needs a quantity and a ready count." % order.id
	if not Units.whole(order.get("due"),0,MAX_MINUTE) or not Units.whole(order.get("price"),0,10000000): return "Order %s needs a due minute and a unit price." % order.id
	if not order.get("replaces","") is String: return "Order %s replaces must be a return id." % order.id
	if order.has("support") and not (order.support is Dictionary and Units.whole(order.support.get("until"),0,MAX_MINUTE+Returns.SUPPORT_MINUTES)): return "Order %s support needs an end minute." % order.id
	if not order.get("refunded_on_floor",false) is bool: return "Order %s floor refund must be true or false." % order.id
	return ""

static func shipment_issue(shipment, plan: Dictionary, pk: Dictionary, used: Dictionary) -> String:
	if not shipment is Dictionary or not shipment.get("id") is String or not shipment.id.begins_with("SH-"): return "Each shipment needs an id."
	var carrier: Dictionary=find(plan.carriers,str(shipment.get("carrier")))
	if carrier.is_empty(): return "Shipment %s names an unknown carrier." % shipment.id
	if shipment.get("state") not in SHIPMENT_STATES: return "Shipment %s has an unknown state." % shipment.id
	for field in ["slot","eta","freight_cost"]:
		if not Units.whole(shipment.get(field),0,MAX_MINUTE): return "Shipment %s needs %s." % [shipment.id,field]
	for field in ["loading_start","loading_finish","departed_at"]:
		if not Units.whole(shipment.get(field),-1,MAX_MINUTE): return "Shipment %s needs %s." % [shipment.id,field]
	if shipment.has("handler") and not Units.whole(shipment.handler,0,MAX_MINUTE): return "Shipment %s needs %s." % [shipment.id,"handler"]
	if not shipment.get("split_from") is String or not shipment.get("pod") is Dictionary: return "Shipment %s is incomplete." % shipment.id
	var loads=shipment.get("loads")
	var positions=shipment.get("positions")
	if not loads is Array or loads.is_empty() or not positions is Dictionary or positions.size()!=loads.size(): return "Shipment %s needs loads with reserved positions." % shipment.id
	var taken: Array=[]
	for id in loads:
		var unit_load: Dictionary=Packaging.load_record(pk,str(id))
		if unit_load.is_empty() or used.has(id): return "Shipment %s load %s is unknown or on two shipments." % [shipment.id,str(id)]
		used[id]=true
		var place=positions.get(id)
		if not place is Array or place.size()!=2 or not Units.whole(place[0],0,63) or not Units.whole(place[1],1,64) or int(place[0])+int(place[1])>int(carrier.positions):
			return "Shipment %s position for %s is outside the vehicle." % [shipment.id,str(id)]
		for index in range(int(place[0]),int(place[0])+int(place[1])):
			if index in taken: return "Shipment %s reserves position %d twice." % [shipment.id,index]
			taken.append(index)
	if shipment.state in ["delivered","refused"]:
		var pod: Dictionary=shipment.pod
		if not Units.whole(pod.get("minute"),0,MAX_MINUTE) or not Items.valid_name(pod.get("signed_by")) or not pod.get("received") is Dictionary:
			return "Shipment %s needs proof of delivery." % shipment.id
		var on_board: Dictionary=order_qty_in(shipment_loads(pk,shipment))
		for order_id in pod.received:
			if not on_board.has(order_id) or not Units.whole(pod.received[order_id],0,int(on_board[order_id])): return "Shipment %s proof of delivery exceeds its contents." % shipment.id
	return ""

static func plan_issue(plan, pk) -> String:
	if not plan is Dictionary: return "Outbound must be an object."
	for field in ["carriers","customers","orders","shipments","events","payments","returns","authorisers"]:
		if not plan.get(field) is Array: return "Outbound needs %s." % field
	if not Units.whole(plan.get("staging_capacity"),1,256) or not Units.whole(plan.get("loader_minutes_per_position"),0,120) or not Units.whole(plan.get("loader_free_at"),0,MAX_MINUTE):
		return "Outbound needs staging_capacity, loader_minutes_per_position and loader_free_at."
	if not Units.whole(plan.get("next_shipment"),1,1000000) or not Units.whole(plan.get("next_return"),1,1000000): return "Outbound needs next_shipment and next_return."
	if plan.carriers.size()>MAX_CARRIERS or plan.customers.size()>MAX_CUSTOMERS or plan.orders.size()>MAX_ORDERS or plan.shipments.size()>MAX_SHIPMENTS \
		or plan.events.size()>MAX_EVENTS or plan.payments.size()>MAX_PAYMENTS: return "Outbound lists too many records."
	for group in [plan.carriers,plan.customers,plan.orders]:
		var ids: Array=[]
		for record in group:
			if record is Dictionary and record.get("id") in ids: return "%s is listed twice." % str(record.id)
			if record is Dictionary: ids.append(record.get("id"))
	for carrier in plan.carriers:
		var issue: String=carrier_issue(carrier)
		if not issue.is_empty(): return issue
	for customer in plan.customers:
		var issue: String=customer_issue(customer)
		if not issue.is_empty(): return issue
	for order in plan.orders:
		var issue: String=order_issue(order,plan.customers)
		if not issue.is_empty(): return issue
	if not plan.authorisers.all(func(name): return Items.valid_name(name)): return "Return authorisers are names."
	if not plan.shipments.is_empty() and not pk is Dictionary: return "Shipments need packed loads."
	var used: Dictionary={}
	var shipment_ids: Array=[]
	for shipment in plan.shipments:
		var issue: String=shipment_issue(shipment,plan,pk,used)
		if not issue.is_empty(): return issue
		if shipment.id in shipment_ids or int(shipment.id.substr(3))>=int(plan.next_shipment): return "Shipment %s id is reused." % shipment.id
		shipment_ids.append(shipment.id)
	for entry in plan.events:
		if not entry is Dictionary or not Units.whole(entry.get("minute"),0,MAX_MINUTE) or not entry.get("ref") is String or entry.get("event") not in EVENTS:
			return "Outbound events need a minute, a reference and a known event."
	for payment in plan.payments:
		if not payment is Dictionary or find(plan.orders,str(payment.get("order"))).is_empty() or not Units.whole(payment.get("amount"),1,10000000) or not Units.whole(payment.get("minute"),0,MAX_MINUTE):
			return "Payments need a known order, an amount and a minute."
	for order in plan.orders:
		if paid(plan,order.id)>invoiced(plan,order.id): return "Order %s is paid beyond its invoice." % order.id
	return Returns.cases_issue(plan)

static func valid_state(state) -> bool:
	if not state is Dictionary: return true
	if state.has(KEY):
		if not plan_issue(state[KEY],state.get(Packaging.KEY)).is_empty(): return false
		if state[KEY].shipments.any(func(shipment): return shipment.has("handler") and int(shipment.handler)>=state.workers.size()): return false
	return lots_issue(state).is_empty()

static func empty() -> Dictionary:
	return {"staging_capacity":4,"loader_minutes_per_position":2,"loader_free_at":0,"carriers":[],"customers":[],"orders":[],
		"shipments":[],"events":[],"payments":[],"returns":[],"authorisers":[],"next_shipment":1,"next_return":1}

## Scenario key `outbound`: staging, loader, carriers, customers, orders and return authorisers.
static func configure(model, data) -> String:
	if not data is Dictionary: return "Outbound must be an object."
	var plan: Dictionary=empty()
	for key in data:
		if key not in ["staging_capacity","loader_minutes_per_position","carriers","customers","orders","authorisers"]:
			return "Outbound contains staging_capacity, loader_minutes_per_position, carriers, customers, orders and authorisers."
		plan[key]=data[key].duplicate(true) if data[key] is Array else data[key]
	migrate({KEY:plan}) # record defaults
	var issue: String=plan_issue(plan,model.s.get(Packaging.KEY))
	if not issue.is_empty(): return "Outbound: "+issue
	model.s[KEY]=plan
	return ""

## ACC-229: save migration. Outbound state written before a field existed gains the
## defaults configure() gives new records (top-level lists and counters including returns and
## authorisers; carrier slots, cutoff, lead and missed fee; customer consolidation, partial,
## maximum wait and terms; order ready). Idempotent; saves without outbound are unchanged.
static func migrate(state) -> void:
	if not state is Dictionary or not state.get(KEY) is Dictionary: return
	var plan: Dictionary=state[KEY]
	var defaults: Dictionary=empty()
	var missing: Array=defaults.keys().filter(func(key): return not plan.has(key))
	for key in defaults:
		if not plan.has(key): plan[key]=defaults[key].duplicate() if defaults[key] is Array else defaults[key]
	for carrier in plan.carriers if plan.carriers is Array else []:
		if carrier is Dictionary:
			for field in [["slots",[]],["cutoff_minutes",0],["lead_minutes",0],["missed_fee",0]]:
				if not carrier.has(field[0]): carrier[field[0]]=field[1].duplicate() if field[1] is Array else field[1]
	for customer in plan.customers if plan.customers is Array else []:
		if customer is Dictionary:
			for field in [["consolidate",false],["partial",false],["max_wait_minutes",100000],["terms_minutes",0]]:
				if not customer.has(field[0]): customer[field[0]]=field[1]
	for order in plan.orders if plan.orders is Array else []:
		if order is Dictionary and not order.has("ready"): order.ready=0
	# A missing counter starts after the newest saved record; a saved counter is never rewritten.
	for counter in [["next_shipment",plan.shipments,"SH-"],["next_return",plan.returns,"RMA-"]]:
		if counter[0] not in missing or not counter[1] is Array: continue
		var highest: int=0
		for record in counter[1]:
			if record is Dictionary and record.get("id") is String and record.id.begins_with(counter[2]): highest=maxi(highest,record.id.substr(counter[2].length()).to_int())
		plan[counter[0]]=highest+1

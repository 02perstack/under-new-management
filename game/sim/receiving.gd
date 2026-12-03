extends RefCounted
const Units=preload("res://game/sim/units.gd")

const MAX_UNITS=10000
const MAX_MINUTE=2147483647

static func valid_delivery(delivery, kinds: int, capacity: int=MAX_UNITS) -> bool:
	if not delivery is Dictionary: return false
	if not Units.whole(delivery.get("kind"),0,kinds-1) or not Units.whole(delivery.get("arrival"),0,MAX_MINUTE): return false
	if not Units.whole(delivery.get("units"),1,capacity) or not Units.whole(delivery.get("expected_units",delivery.units),1,MAX_UNITS): return false
	if not delivery.get("requires_inspection",false) is bool: return false
	if delivery.has("sku") and (not delivery.sku is String or delivery.sku.is_empty() or delivery.sku.length()>60 or not Units.whole(delivery.get("sku_price"),1,100000) or not Units.whole(delivery.get("sku_order"),1,10000000)): return false
	if not Units.whole(delivery.get("return_credit",0),0,1000000): return false
	if delivery.has("supplier") and (not delivery.supplier is String or delivery.supplier.strip_edges().is_empty() or delivery.supplier.length()>60 or "\n" in delivery.supplier or "\r" in delivery.supplier): return false
	return true

static func configure(supply: Dictionary, spec, kinds: int, minimum_capacity: int, shift_length: int, run_length: int=0) -> String:
	var horizon: int=run_length if run_length>0 else shift_length
	if not spec is Dictionary or not Units.whole(spec.get("dock_capacity"),minimum_capacity,MAX_UNITS) or not Units.whole(spec.get("unload_minutes"),1,shift_length):
		return "Receiving needs dock_capacity (%d–%d units) and unload_minutes (1–%d)." % [minimum_capacity,MAX_UNITS,shift_length]
	if not Units.whole(spec.get("dock_skill",-1),-1,2): return "Choose a receiving dock qualification from -1 to 2."
	if spec.has("yard_gate") and not valid_yard_cell(spec.yard_gate): return "Inbound yard gate needs two nonnegative tile coordinates."
	var shipments=spec.get("shipments",[])
	if not shipments is Array or shipments.size()>16:
		return "Use at most 16 scheduled receiving shipments."
	var pending: Array=[]
	for shipment in shipments:
		if not valid_delivery(shipment,kinds,int(spec.dock_capacity)) or not Units.whole(shipment.arrival,1,horizon-1) or not shipment.has("supplier"):
			return "Each shipment needs a material kind, units within dock capacity, a supplier, and arrival before minute %d." % horizon
		pending.append({"kind":int(shipment.kind),"units":int(shipment.units),
			"expected_units":int(shipment.get("expected_units",shipment.units)),
			"arrival":int(shipment.arrival),"supplier":shipment.supplier,
			"requires_inspection":shipment.get("requires_inspection",false),
			"return_credit":int(shipment.get("return_credit",0))})
	pending.sort_custom(func(a,b): return a.arrival<b.arrival)
	supply.incoming=pending
	supply.receiving={"capacity":int(spec.dock_capacity),"unload_minutes":int(spec.unload_minutes),"dock":{},"receipts":[]}
	if spec.get("dock_skill",-1)>=0: supply.receiving.dock_skill=int(spec.dock_skill)
	if spec.has("yard_gate"): supply.receiving.yard_gate=[int(spec.yard_gate[0]),int(spec.yard_gate[1])]
	return ""

static func valid_state(supply: Dictionary, kinds: int, minute: int, minimum_capacity: int, shift_length: int, workers: Array=[]) -> bool:
	if not supply.has("receiving"): return true
	var receiving=supply.receiving
	if not receiving is Dictionary or not Units.whole(receiving.get("capacity"),minimum_capacity,MAX_UNITS) or not Units.whole(receiving.get("unload_minutes"),1,shift_length):
		return false
	var dock=receiving.get("dock")
	var receipts=receiving.get("receipts")
	if not dock is Dictionary or not receipts is Array: return false
	if receiving.has("yard_gate") and not valid_yard_cell(receiving.yard_gate): return false
	if receiving.has("yard_truck"):
		var truck=receiving.yard_truck
		if not receiving.has("yard_gate") or not truck is Dictionary or not valid_yard_cell(truck.get("cell")): return false
		if truck.get("phase") not in ["Approaching","At dock","Departing"]: return false
		if (truck.phase=="At dock")!=not dock.is_empty(): return false
		if truck.phase=="Approaching" and supply.incoming.is_empty(): return false
		if truck.has("heading") and not valid_heading(truck.heading): return false
	var skill=receiving.get("dock_skill",-1)
	if not Units.whole(skill,-1,2): return false
	if receiving.has("handler"):
		if skill<0 or dock.is_empty() or not Units.whole(receiving.handler,0,workers.size()-1): return false
		var worker: Dictionary=workers[int(receiving.handler)]
		if worker.get("job")!=-1 or worker.get("task")!="Inbound dock duty" or skill not in worker.get("skills",[]): return false
	for i in workers.size():
		if workers[i].get("task")=="Inbound dock duty" and i!=receiving.get("handler",-1): return false
	var last_arrival: int=-1
	for delivery in supply.incoming:
		if not valid_delivery(delivery,kinds,int(receiving.capacity)) or delivery.arrival<last_arrival: return false
		last_arrival=int(delivery.arrival)
	var lots=supply.get("lots",[])
	if not lots is Array: return false
	var used_lots: Dictionary={}
	var last_receipt: int=0
	var unload: int=int(receiving.unload_minutes)
	for receipt in receipts:
		if not valid_delivery(receipt,kinds,int(receiving.capacity)): return false
		if not Units.whole(receipt.get("unloaded_at"),maxi(last_receipt,int(receipt.arrival))+unload,minute): return false
		if not Units.whole(receipt.get("checked_at"),int(receipt.unloaded_at),minute): return false
		if not Units.whole(receipt.get("rejected"),0,int(receipt.units)): return false
		var counted: int=int(receipt.rejected)
		if receipt.has("sku"):
			if receipt.has("available_lot") or receipt.has("held_lot"): return false
			for field in ["sku_intake_lot","sku_held_lot"]:
				if not Units.whole(receipt.get(field),-1,999): return false
			last_receipt=int(receipt.checked_at)
			continue
		for field in ["available_lot","held_lot"]:
			var id=receipt.get(field)
			if not Units.whole(id,-1,lots.size()-1): return false
			if id==-1: continue
			if used_lots.has(int(id)) or (field=="available_lot" and receipt.get("requires_inspection",false)): return false
			var lot=lots[int(id)]
			if not lot is Dictionary or lot.get("kind")!=receipt.kind or lot.get("minute")!=receipt.checked_at or lot.get("supplier")!=receipt.get("supplier","Unrecorded supplier"):
				return false
			if not Units.whole(lot.get("received"),1,int(receipt.units)): return false
			if field=="held_lot" and receipt.get("requires_inspection",false) and lot.get("inspection_required",false)!=true: return false
			used_lots[int(id)]=true
			counted+=int(lot.received)
		if counted!=receipt.units: return false
		last_receipt=int(receipt.checked_at)
	if not dock.is_empty():
		if not valid_delivery(dock,kinds,int(receiving.capacity)): return false
		if skill<0:
			if not Units.whole(dock.get("unloaded_at"),maxi(last_receipt,int(dock.arrival))+unload,minute+unload): return false
		else:
			if not Units.whole(dock.get("unload_left"),0,unload): return false
			if dock.unload_left==0:
				if not Units.whole(dock.get("unloaded_at"),maxi(last_receipt,int(dock.arrival))+unload,minute) or receiving.has("handler"): return false
			elif dock.get("unloaded_at",-1)!=-1: return false
	return true

static func ready(delivery: Dictionary, minute: int) -> bool:
	return not delivery.is_empty() and int(delivery.get("unloaded_at",-1))>=0 and int(delivery.unloaded_at)<=minute

static func valid_yard_cell(point) -> bool:
	return point is Array and point.size()==2 and Units.whole(point[0],0,500) and Units.whole(point[1],0,500)

static func valid_heading(direction) -> bool:
	return (direction is Array and direction.size()==2 and Units.whole(direction[0],-1,1) and Units.whole(direction[1],-1,1)
		and absi(int(direction[0]))+absi(int(direction[1]))==1)

static func valid_yard_layout(model) -> bool:
	var receiving: Dictionary=model.s.supply.get("receiving",{})
	if not receiving.has("yard_gate"): return true
	var gate: Vector2i=model.cell_vec(receiving.yard_gate)
	var dock: Vector2i=model.receiving_cell()
	return (gate!=dock and not model.Shipping.corner_route(model,gate,dock,Vector2i.ZERO,{}).is_empty()
		and not model.Shipping.corner_route(model,dock,gate,Vector2i.ZERO,{}).is_empty())

static func approach_ready(model, receiving: Dictionary, incoming: Array) -> bool:
	if not receiving.has("yard_gate"): return true
	if not receiving.has("yard_truck"):
		if incoming.is_empty() or incoming[0].arrival>model.s.minute: return false
		var outbound: Dictionary=model.s.get("shipping",{}).get("yard_truck",{})
		if outbound.get("cell",[])==receiving.yard_gate: return false
		if not model.Shipping.yard_entry_available(model,true): return false
		receiving.yard_truck={"cell":receiving.yard_gate.duplicate(),"phase":"Approaching"}
		model.log_event("%s arrived at the inbound yard gate." % incoming[0].get("supplier","Supplier truck"))
	var truck: Dictionary=receiving.yard_truck
	var returning: bool=truck.phase in ["At dock","Departing"]
	if returning: truck.phase="Departing"
	var target: Vector2i=model.cell_vec(receiving.yard_gate) if returning else model.receiving_cell()
	var origin: Vector2i=model.cell_vec(truck.cell)
	if origin!=target:
		var heading: Vector2i=model.cell_vec(truck.get("heading",[0,0]))
		var restrictions: Dictionary=model.SafetyIncidents.restricted_tiles(model.s)
		var outbound: Dictionary=model.s.get("shipping",{}).get("yard_truck",{})
		if not outbound.is_empty(): restrictions[model.cell_vec(outbound.cell)]=true
		var path: Array=model.Shipping.corner_route(model,origin,target,heading,restrictions)
		if path.is_empty(): return false
		truck.cell=path.front().duplicate()
		var direction: Vector2i=model.cell_vec(truck.cell)-origin
		truck.heading=[direction.x,direction.y]
	if model.cell_vec(truck.cell)!=target: return false
	if returning:
		receiving.erase("yard_truck")
		return false
	truck.phase="At dock"
	return true

static func begin_yard_departure(receiving: Dictionary) -> void:
	if receiving.has("yard_truck"): receiving.yard_truck.phase="Departing"

static func advance_unload(model, receiving: Dictionary) -> void:
	var delivery: Dictionary=receiving.dock
	if ready(delivery,model.s.minute): return
	var destination: Vector2i=model.receiving_cell()
	if model.SafetyIncidents.restricted_tiles(model.s).has(destination):
		release_handler(model,receiving)
		return
	if receiving.has("handler") and not model.Shipping.dock_handler_available(model,model.s.workers[receiving.handler]):
		release_handler(model,receiving)
	if not receiving.has("handler"):
		for index in model.s.workers.size():
			var worker: Dictionary=model.s.workers[index]
			if not model.available_for_assignment(worker,int(receiving.dock_skill)): continue
			if worker.get("practice_learner",-1)>=0 or model.Practice.is_active(worker): continue
			var origin: Vector2i=model.cell_vec(worker.cell)
			if origin!=destination and model.operational_path(origin,destination).is_empty(): continue
			receiving.handler=index
			worker.task="Inbound dock duty"
			model.log_event("%s assigned to unload %s." % [worker.name,delivery.supplier])
			return
	if not receiving.has("handler"): return
	var handler: Dictionary=model.s.workers[receiving.handler]
	var origin_cell: Vector2i=model.cell_vec(handler.cell)
	if origin_cell!=destination:
		var route: Array=model.operational_path(origin_cell,destination)
		if route.is_empty():
			release_handler(model,receiving)
			return
		handler.cell=route.front().duplicate()
		return
	if not model.Vehicles.unload_ready(model,delivery): return
	delivery.unload_left-=1
	if delivery.unload_left==0:
		delivery.unloaded_at=model.s.minute
		model.log_event("%s finished unloading %s. Ready for check-in." % [handler.name,delivery.supplier])
		release_handler(model,receiving)

static func release_handler(model, receiving: Dictionary) -> void:
	if not receiving.has("handler"): return
	model.s.workers[receiving.handler].task="Available"
	receiving.erase("handler")

# ---------------------------------------------------------------- dock appointments (build 13A, MF-003, ACC-162)
## Model only; 14B surfaces it. A truck needs a free door and a qualified receiver at the dock, and
## its load needs room in bounded inbound staging until it is checked. The receiver unloads, then
## checks; the truck's dwell ends when it is unloaded and the stock is usable when the check ends.
## Fast receiving (simple sites) skips the separate check for loads that need no inspection.
## trucks: [{id, arrival, units, unload_minutes, check_minutes, inspect}]
## site:   {doors, staging_capacity, fast, workers [{id, qualified, at}]}

static func dock_issue(trucks, site) -> String:
	if not trucks is Array or trucks.is_empty() or trucks.size()>32: return "Plan 1–32 trucks."
	if not site is Dictionary or not Units.whole(site.get("doors"),1,16) or not Units.whole(site.get("staging_capacity"),1,MAX_UNITS) or not site.get("fast",false) is bool: return "A dock needs 1–16 doors, a staging capacity and a fast-receiving flag."
	var workers=site.get("workers")
	if not workers is Array or workers.size()>32: return "List the site's receiving workers."
	for worker in workers:
		if not worker is Dictionary or not worker.get("id") is String or not worker.get("qualified") is bool or not worker.get("at") is String: return "Each worker needs an id, a receiving qualification and a location."
	var ids: Dictionary={}
	for truck in trucks:
		if not truck is Dictionary or not truck.get("id") is String or ids.has(truck.id) or not Units.whole(truck.get("arrival"),0,MAX_MINUTE) or not Units.whole(truck.get("units"),1,int(site.staging_capacity)) \
			or not Units.whole(truck.get("unload_minutes"),1,1440) or not Units.whole(truck.get("check_minutes"),0,1440) or not truck.get("inspect",false) is bool:
			return "Each truck needs a unique id, an arrival, units within staging capacity, unload and check minutes."
		ids[truck.id]=true
	return ""

static func dock_plan(trucks: Array, site: Dictionary) -> Dictionary:
	var issue: String=dock_issue(trucks,site)
	if not issue.is_empty(): return {"error":issue}
	var receivers: Array=site.workers.filter(func(worker): return worker.qualified and worker.at=="dock").map(func(worker): return {"id":worker.id,"free":0})
	if receivers.is_empty(): return {"error":"No qualified receiver is at the dock."}
	var doors: Array=[]
	for door in int(site.doors): doors.append(0)
	var order: Array=trucks.duplicate(true)
	order.sort_custom(func(a,b): return int(a.arrival)<int(b.arrival) or (int(a.arrival)==int(b.arrival) and a.id<b.id))
	var staged: Array=[]
	var rows: Array=[]
	var total_dwell: int=0
	var last_usable: int=0
	for truck in order:
		var arrival: int=int(truck.arrival)
		var door: int=0
		for index in doors.size():
			if doors[index]<doors[door]: door=index
		var receiver: Dictionary=receivers[0]
		for candidate in receivers:
			if int(candidate.free)<int(receiver.free): receiver=candidate
		var start: int=arrival
		var waited: String=""
		if doors[door]>start:
			start=doors[door]
			waited="door"
		if int(receiver.free)>start:
			start=int(receiver.free)
			waited="receiver"
		var releases: Array=staged.map(func(entry): return entry.until)
		releases.sort()
		while staging_used(staged,start)+int(truck.units)>int(site.staging_capacity):
			var next: int=start
			for minute in releases:
				if minute>start:
					next=minute
					break
			if next==start: break
			start=next
			waited="staging"
		var unloaded: int=start+int(truck.unload_minutes)
		var check: int=0 if site.get("fast",false) and not truck.get("inspect",false) else int(truck.check_minutes)
		var usable: int=unloaded+check
		doors[door]=unloaded
		receiver.free=usable
		staged.append({"from":start,"until":usable,"units":int(truck.units)})
		var dwell: int=unloaded-arrival
		total_dwell+=dwell
		last_usable=maxi(last_usable,usable)
		rows.append({"id":truck.id,"arrival":arrival,"start":start,"unloaded":unloaded,"usable_at":usable,"dwell":dwell,"waited_for":waited,"receiver":receiver.id,
			"text":"%s: arrives %d, unloaded %d (dwell %d min), usable at %d%s." % [truck.id,arrival,unloaded,dwell,usable,"" if waited.is_empty() else ", waited for %s" % waited]})
	return {"trucks":rows,"total_dwell":total_dwell,"last_usable":last_usable}

static func staging_used(staged: Array, minute: int) -> int:
	var used: int=0
	for entry in staged:
		if int(entry.from)<=minute and int(entry.until)>minute: used+=int(entry.units)
	return used

## The same appointments with one truck moved to a new arrival minute.
static func reschedule_truck(trucks: Array, id: String, arrival: int) -> Array:
	var copy: Array=trucks.duplicate(true)
	for truck in copy:
		if truck.id==id: truck.arrival=arrival
	return copy

## The same site with a qualified worker moved to the dock; an unqualified worker cannot receive.
static func move_receiver(site: Dictionary, id: String) -> Dictionary:
	var copy: Dictionary=site.duplicate(true)
	for worker in copy.workers:
		if worker.id==id:
			if not worker.qualified: return {"error":"%s is not qualified to receive." % id}
			worker.at="dock"
			return {"site":copy}
	return {"error":"Unknown worker %s." % id}

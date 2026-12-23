extends RefCounted
## Inventory ledger (ACC-160 to ACC-166).
## Builds on the item master (item_master.gd): every stock key is "ITEM@revision".
##
## state.inventory_ledger = {
##   "items":         {key: {unit, packs {name: base units}, inspect, expiry_minutes,
##                           reorder {point, quantity}, suppliers [{id, lead_minutes, unit_cost, approved}]}},
##   "substitutions": [{"for": key, "use": key, "approved_by": name}],
##   "zones":         [{id, kind, capacity, cell [x, y], parent (zone id, optional), items [keys it takes, optional]}],
##   "recalls":       optional supplier recalls (recall.gd),
##   "lots":          [lot],  every quantity sits in exactly one lot and one state,
##   "orders":        purchase-order lines,
##   "reservations":  [{id, ref, item, quantity, lots [ids], status}],
##   "queue":         moves waiting for space in a full zone,
##   "moves":         movement log,
##   "discrepancies": open count differences [{zone, item, system, counted, minute}],
##   "sources":       {key: {opening, received, produced, customer_returned, count_gain, count_loss}},
##   "minutes_per_tile": travel minutes per tile between zones,
##   "pick_policy":   the player's picking strategy (PICK_POLICIES), used by every reservation,
##   "wave":          {} or the shift's outbound picks {ends, picks [{ref, item, quantity}], done {minute, policy, travel}} }
##
## Lot: id, item, quantity, state, zone, received_at, expires_at (-1 none), supplier, supplier_lot,
## po (-1), parent (-1), origin, inputs [lot ids], work_order (-1), route, shipment, reservation (-1),
## ready / to_zone / next_state while in transit, reason while blocked, waiting_hold while held stock
## waits outside a full quarantine zone.

const Items=preload("res://game/sim/item_master.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="inventory_ledger"
const STATES=["available","reserved","in_transit","blocked","quarantined","expired","returned","wip","consumed","finished","shipped","scrapped"]
## States that hold usable stock for a requirement (in transit counts when it will arrive usable).
const USABLE=["available","reserved"]
const ZONE_KINDS=["receiving","raw","kitting","lineside","wip","quarantine","finished","returns","scrap","outbound"]
## Zone kinds that may hold each state; states not listed may sit in any zone (or none when terminal).
const ZONE_FOR={"available":["receiving","raw","kitting","lineside","outbound"],"reserved":["receiving","raw","kitting","lineside"],
	"quarantined":["quarantine"],"wip":["lineside","wip","kitting"],"finished":["finished","outbound"],"returned":["returns"],"scrapped":["scrap"]}
## Terminal states leave the floor and take no zone space.
const OFF_FLOOR=["consumed","shipped"]
const ORIGINS=["opening","receipt","split","produced","customer_return","count"]
const MOVE_KINDS=["putaway","pick","kit","lineside","transfer"]
## Handling minutes added to tile travel for each movement kind.
const HANDLING={"putaway":2,"pick":2,"kit":3,"lineside":1,"transfer":1}
const PO_STATES=["open","closed"]
const RESERVATION_STATES=["open","issued","short","released"]
const MAX_LOTS=2000
const MAX_COUNT=10000000
const PICK_POLICIES={"fifo":"oldest first","fefo":"earliest expiry first","nearest":"nearest first"}
const MAX_MINUTE=2147483647
## Fulfilment (#1259): a policy and a stock target in units for each product family.
const FULFILMENT_POLICIES=["make_to_order","make_to_stock"]
## Game rule, a placeholder the owner can tune: finished stock costs 25% of its unit value a year to carry (the middle of the
## 20-30% textbook range). It is converted to minutes from the real shift length passed in by the caller.
const CARRYING_RATE_PER_YEAR=0.25
const WORKING_SHIFTS_PER_YEAR=250

static func empty_ledger() -> Dictionary:
	return {"items":{},"substitutions":[],"zones":[],"lots":[],"orders":[],"reservations":[],"queue":[],"moves":[],"discrepancies":[],"sources":{},"minutes_per_tile":1,"pick_policy":"fifo","wave":{},"fulfilment":{}}

static func valid_key(key) -> bool:
	return key is String and key.length()<=60 and key.get_slice_count("@")==2 and Items.valid_id(key.get_slice("@",0)) \
		and str(key.get_slice("@",1).to_int())==key.get_slice("@",1) and key.get_slice("@",1).to_int()>=1

static func item_id(key: String) -> String:
	return key.get_slice("@",0)

# ---------------------------------------------------------------- fulfilment policy per product family (#1259)

## The family an item belongs to: its own `family` name, else the item id (an item without one is its own family).
static func family_of(ledger: Dictionary, key: String) -> String:
	return str(ledger.items.get(key,{}).get("family",item_id(key)))

static func families(ledger: Dictionary) -> Array:
	var found: Array=[]
	for key in ledger.items:
		var family: String=family_of(ledger,key)
		if family not in found: found.append(family)
	found.sort()
	return found

static func family_keys(ledger: Dictionary, family: String) -> Array:
	return ledger.items.keys().filter(func(key): return family_of(ledger,key)==family)

static func fulfilment(ledger: Dictionary, family: String) -> Dictionary:
	return ledger.get("fulfilment",{}).get(family,{"policy":"make_to_order","target":0})

static func set_fulfilment(ledger: Dictionary, family: String, policy: String, target: int) -> String:
	if family not in families(ledger): return "Choose a product family the ledger stocks."
	if policy not in FULFILMENT_POLICIES: return "Choose make to order or make to stock."
	if not Units.whole(target,0,MAX_COUNT): return "A stock target is 0 to %d units." % MAX_COUNT
	ledger.fulfilment[family]={"policy":policy,"target":target}
	return ""

static func fulfilment_issue(ledger: Dictionary) -> String:
	var book=ledger.get("fulfilment",{})
	if not book is Dictionary: return "Fulfilment policies must be an object keyed by product family."
	for family in book:
		var entry=book[family]
		if family not in families(ledger): return "Fulfilment names unknown product family %s." % str(family)
		if not entry is Dictionary or entry.size()!=2 or entry.get("policy") not in FULFILMENT_POLICIES or not Units.whole(entry.get("target"),0,MAX_COUNT):
			return "%s needs a fulfilment policy and a stock target of 0 to %d units." % [family,MAX_COUNT]
	return ""

## Finished units of a stocked item that no customer order holds.
static func finished_free(ledger: Dictionary, key: String) -> int:
	var total: int=0
	for record in ledger.lots:
		if record.item==key and record.state=="finished" and not record.has("order") and not record.has("load"): total+=int(record.quantity)
	return total

## Finished lots of one exact revision that are not packed and that no other customer order holds, oldest first.
static func packable(ledger: Dictionary, key: String, order: int=-1) -> Array:
	var rows: Array=ledger.lots.filter(func(record): return record.item==key and record.state=="finished" and int(record.quantity)>0 and not record.has("load") and int(record.get("order",order))==order)
	rows.sort_custom(func(a,b): return int(a.received_at)<int(b.received_at) or (int(a.received_at)==int(b.received_at) and int(a.id)<int(b.id)))
	return rows

## Under make to stock, holds free finished units of the ordered item for the customer order, oldest first.
## Returns how many units are held; the rest of the order is made. Under make to order nothing is held.
static func reserve_finished(ledger: Dictionary, order: int, key: String, quantity: int) -> Dictionary:
	if not ledger.items.has(key) or quantity<1 or not Units.whole(order,0,100000): return {"error":"Choose a stocked item, a quantity and an order."}
	if fulfilment(ledger,family_of(ledger,key)).policy!="make_to_stock": return {"held":0,"lots":[]}
	var rows: Array=packable(ledger,key)
	var free: int=0
	for record in rows: free+=int(record.quantity)
	if free>0 and lots_full(ledger,rows.size()): return {"error":LOTS_FULL}
	var left: int=mini(quantity,free)
	var held: Array=[]
	for record in rows:
		if left==0: break
		var take: int=mini(left,int(record.quantity))
		held.append(int(split(ledger,record,take,"finished",record.zone,{"order":order}).id))
		left-=take
	return {"held":mini(quantity,free),"lots":held}

const DEMO_LEAD=60 ## minutes to make what stock cannot fill
const DEMO_HORIZON=100

## Teaching demand for a family: two orders for its first item, then one for its last, each due 20 minutes after it arrives.
static func demo_demand(keys: Array) -> Array:
	return [{"order":"O1","key":keys[0],"qty":2,"arrival":10,"due":30},{"order":"O2","key":keys[0],"qty":2,"arrival":20,"due":40},{"order":"O3","key":keys[-1],"qty":1,"arrival":30,"due":50}]

## Units to make so finished stock reaches the family's target, spread over its items from the lowest stock up.
## `pending` maps an item key to units already being made. Nothing under make to order.
static func build_needs(ledger: Dictionary, family: String, pending: Dictionary={}) -> Array:
	var setting: Dictionary=fulfilment(ledger,family)
	var keys: Array=family_keys(ledger,family)
	if setting.policy!="make_to_stock" or keys.is_empty(): return []
	var level: Dictionary={}
	var total: int=0
	for key in keys:
		level[key]=finished_free(ledger,key)+int(pending.get(key,0))
		total+=int(level[key])
	var make: Dictionary={}
	for _unit in maxi(0,int(setting.target)-total):
		var lowest: String=keys[0]
		for key in keys:
			if int(level[key])<int(level[lowest]): lowest=key
		level[lowest]+=1
		make[lowest]=int(make.get(lowest,0))+1
	return keys.filter(func(key): return make.has(key)).map(func(key): return {"key":key,"units":int(make[key])})

## One demand set run under both policies from minute 0 to `horizon`. Demand rows: {order, key, qty, arrival, due}.
## Make to stock starts with `target` finished units spread evenly over `keys`; units of the wrong item stay as stock.
## What stock cannot fill is made after the order arrives, taking `lead` minutes. `values` maps an item to its unit value in whole currency units.
## Per policy: on_time, orders, service_percent, closing_units, closing_value and carrying_cost (whole currency units over the horizon).
static func compare_fulfilment(keys: Array, values: Dictionary, demand: Array, target: int, lead: int, shift_minutes: int, horizon: int) -> Dictionary:
	var result: Dictionary={}
	var rows: Array=demand.duplicate(true)
	rows.sort_custom(func(a,b): return int(a.arrival)<int(b.arrival))
	for policy in FULFILMENT_POLICIES:
		var stock: Dictionary={}
		for index in keys.size(): stock[keys[index]]=(target/keys.size()+(1 if index<target%keys.size() else 0)) if policy=="make_to_stock" else 0
		var held: float=0.0
		var on_time: int=0
		for order in rows:
			var take: int=mini(int(order.qty),int(stock.get(order.key,0)))
			stock[order.key]=int(stock.get(order.key,0))-take
			held+=float(take)*int(values.get(order.key,0))*int(order.arrival)
			if int(order.arrival)+(lead if take<int(order.qty) else 0)<=int(order.due): on_time+=1
		var units: int=0
		var value: int=0
		for key in stock:
			units+=int(stock[key])
			value+=int(stock[key])*int(values.get(key,0))
			held+=float(stock[key])*int(values.get(key,0))*horizon
		result[policy]={"on_time":on_time,"orders":rows.size(),"service_percent":on_time*100/maxi(1,rows.size()),"closing_units":units,"closing_value":value,
			"carrying_cost":roundi(held*CARRYING_RATE_PER_YEAR/(WORKING_SHIFTS_PER_YEAR*shift_minutes))}
	return result

static func zone(ledger: Dictionary, id: String) -> Dictionary:
	for record in ledger.zones:
		if record.id==id: return record
	return {}

static func lot(ledger: Dictionary, id: int) -> Dictionary:
	return ledger.lots[id] if id>=0 and id<ledger.lots.size() else {}

static func sources(ledger: Dictionary, key: String) -> Dictionary:
	if not ledger.sources.has(key): ledger.sources[key]={"opening":0,"received":0,"produced":0,"customer_returned":0,"count_gain":0,"count_loss":0}
	return ledger.sources[key]

## The log is history only (nothing refers to a move by index), so a full log drops its oldest record.
static func log_move(ledger: Dictionary, kind: String, lot_id: int, quantity: int, from: String, to: String, minute: int, ref: String="") -> void:
	if ledger.moves.size()>=MAX_LOTS*4: ledger.moves.pop_front()
	ledger.moves.append({"kind":kind,"lot":lot_id,"quantity":quantity,"from":from,"to":to,"minute":minute,"ref":ref})

const LOTS_FULL="The inventory lot ledger is full."

## Whether `adding` more lots would pass the saved-ledger limit; commands refuse before changing anything.
static func lots_full(ledger: Dictionary, adding: int=1) -> bool:
	return ledger.lots.size()+adding>MAX_LOTS

## A new root or child lot. Children copy their supplier identity so a split stays attached to the supplier lot.
static func new_lot(ledger: Dictionary, fields: Dictionary) -> Dictionary:
	var record: Dictionary={"id":ledger.lots.size(),"item":"","quantity":0,"state":"available","zone":"","received_at":0,"expires_at":-1,
		"supplier":"","supplier_lot":"","po":-1,"parent":-1,"origin":"opening","inputs":[],"work_order":-1,"route":"","shipment":"","reservation":-1}
	record.merge(fields,true)
	ledger.lots.append(record)
	return record

## Moves `quantity` of a lot into a child lot with a new state and zone; the whole lot changes in place.
static func split(ledger: Dictionary, source: Dictionary, quantity: int, state: String, zone_id: String, extra: Dictionary={}) -> Dictionary:
	if quantity==int(source.quantity) and source.inputs.is_empty():
		source.state=state
		source.zone=zone_id
		source.merge(extra,true)
		return source
	source.quantity=int(source.quantity)-quantity
	var fields: Dictionary={"item":source.item,"quantity":quantity,"state":state,"zone":zone_id,"received_at":source.received_at,"expires_at":source.expires_at,
		"supplier":source.supplier,"supplier_lot":source.supplier_lot,"po":source.po,"parent":source.id,"origin":"split",
		"work_order":source.work_order,"route":source.route,"shipment":source.shipment,"reservation":source.reservation}
	if source.has("order"): fields.order=source.order # part of a lot held for an order is still held for it
	fields.merge(extra,true)
	return new_lot(ledger,fields)

# ---------------------------------------------------------------- units and revisions (MF-001)

## Base units in the item's own unit (ea, kg, m, l) for a quantity in a named pack (case, length, ...).
static func to_base(ledger: Dictionary, key: String, quantity: int, pack: String="") -> int:
	if pack.is_empty() or pack==ledger.items.get(key,{}).get("unit",""): return quantity
	var packs: Dictionary=ledger.items.get(key,{}).get("packs",{})
	return quantity*int(packs[pack]) if packs.has(pack) else -1

## Whole packs and the remainder in base units: 62 ea of a 12-piece case is {"case":5,"ea":2}.
static func in_packs(ledger: Dictionary, key: String, base: int, pack: String) -> Dictionary:
	var record: Dictionary=ledger.items.get(key,{})
	var size: int=int(record.get("packs",{}).get(pack,0))
	if size<=0: return {record.get("unit","ea"):base}
	return {pack:base/size,record.get("unit","ea"):base%size}

## Empty when the candidate stock key may fill the requirement. A lookalike (same item, another
## revision) or any other item needs an approved substitution.
static func fill_issue(ledger: Dictionary, requirement: String, candidate: String) -> String:
	if requirement==candidate: return ""
	for entry in ledger.substitutions:
		if entry.get("for")==requirement and entry.get("use")==candidate: return ""
	if item_id(requirement)==item_id(candidate):
		return "%s is a different revision of %s; it needs an approved substitution." % [candidate,requirement]
	return "%s is not approved for %s." % [candidate,requirement]

static func approve_substitution(ledger: Dictionary, requirement: String, candidate: String, approved_by: String) -> String:
	if not ledger.items.has(requirement) or not ledger.items.has(candidate) or requirement==candidate: return "Choose two different stocked revisions."
	if not Items.valid_name(approved_by): return "Name who approved the substitution."
	if fill_issue(ledger,requirement,candidate).is_empty(): return "That substitution is already approved."
	ledger.substitutions.append({"for":requirement,"use":candidate,"approved_by":approved_by})
	return ""

# ---------------------------------------------------------------- zones and handling (MF-005, MF-006)

## Units occupying a zone and the zones inside it, including stock already travelling there.
static func zone_used(ledger: Dictionary, zone_id: String) -> int:
	var total: int=0
	for record in ledger.lots:
		if record.state=="in_transit":
			if record.get("to_zone","")==zone_id: total+=int(record.quantity)
		elif record.zone==zone_id and record.state not in OFF_FLOOR: total+=int(record.quantity)
	for inner in ledger.zones:
		if inner.get("parent","")==zone_id: total+=zone_used(ledger,inner.id)
	return total

## Whether the zone's material rule lets it hold this stock key.
static func takes(zone_record: Dictionary, item: String) -> bool:
	var items: Array=zone_record.get("items",[])
	return items.is_empty() or item in items

## Units a zone can still take: the tightest of it and every location it sits in; none of an ineligible item.
## Capacity is hard: nothing may enter a zone beyond this.
static func free_space(ledger: Dictionary, zone_id: String, item: String="") -> int:
	var record: Dictionary=zone(ledger,zone_id)
	if record.is_empty() or (not item.is_empty() and not takes(record,item)): return 0
	var space: int=int(record.capacity)-zone_used(ledger,zone_id)
	if record.has("parent"): space=mini(space,free_space(ledger,record.parent))
	return maxi(0,space)

## The player's material rule for a zone ([] takes anything). Refused while stock there would break it.
static func assign_zone(ledger: Dictionary, zone_id: String, items: Array) -> String:
	var record: Dictionary=zone(ledger,zone_id)
	if record.is_empty() or not items.all(func(key): return ledger.items.has(key)): return "Choose a zone and stocked items."
	for entry in ledger.lots:
		var there: String=entry.get("to_zone",entry.zone)
		if there==zone_id and int(entry.quantity)>0 and entry.state not in OFF_FLOOR and not items.is_empty() and entry.item not in items:
			return "%s still holds %s: move it out before changing what the zone takes." % [zone_id,entry.item]
	if items.is_empty(): record.erase("items")
	else: record.items=items.duplicate()
	ledger.queue=ledger.queue.filter(func(entry): return takes(zone(ledger,entry.to_zone),lot(ledger,int(entry.lot)).item))
	return ""

static func zone_accepts(zone_record: Dictionary, state: String) -> bool:
	return not ZONE_FOR.has(state) or zone_record.kind in ZONE_FOR[state]

## Each zone's use against capacity, the work queued for it and whether the floor should highlight it.
static func zone_status(ledger: Dictionary) -> Array:
	var rows: Array=[]
	for record in ledger.zones:
		var used: int=zone_used(ledger,record.id)
		var queued: Array=ledger.queue.filter(func(entry): return entry.to_zone==record.id)
		rows.append({"id":record.id,"kind":record.kind,"cell":record.cell.duplicate(),"used":used,"capacity":int(record.capacity),
			"full":used>=int(record.capacity),"queued":queued.size(),"highlight":not queued.is_empty(),
			"text":"%s %d/%d%s" % [record.id,used,int(record.capacity)," · %d waiting for space" % queued.size() if not queued.is_empty() else ""]})
	return rows

## Tile distance between two zones times the travel rate, plus the handling for the kind of move.
static func travel_minutes(ledger: Dictionary, from: String, to: String, kind: String) -> int:
	var a: Dictionary=zone(ledger,from)
	var b: Dictionary=zone(ledger,to)
	var tiles: int=0
	if not a.is_empty() and not b.is_empty(): tiles=absi(int(a.cell[0])-int(b.cell[0]))+absi(int(a.cell[1])-int(b.cell[1]))
	return maxi(1,tiles*int(ledger.minutes_per_tile)+int(HANDLING.get(kind,1)))

## Starts moving part of a lot. The stock is in transit (not usable at either end) until it arrives.
## A full destination queues the move and names the zone. Quarantined, blocked or expired stock cannot be picked.
static func move(ledger: Dictionary, lot_id: int, quantity: int, to: String, minute: int, kind: String="transfer") -> Dictionary:
	var source: Dictionary=lot(ledger,lot_id)
	var destination: Dictionary=zone(ledger,to)
	if source.is_empty() or destination.is_empty() or kind not in MOVE_KINDS: return {"error":"Choose a lot, a destination zone and a kind of move."}
	if source.state=="quarantined": return {"error":"Lot %d is quarantined: release it by inspection before picking." % (lot_id+1)}
	if source.state in ["blocked","expired"]: return {"error":"Lot %d is %s and cannot be moved to use." % [lot_id+1,source.state]}
	if source.state not in ["available","reserved","finished"]: return {"error":"Lot %d is %s and cannot move." % [lot_id+1,source.state]}
	if source.has("load"): return {"error":"Lot %d is packed in load %s." % [lot_id+1,source.load]}
	if quantity<1 or quantity>int(source.quantity): return {"error":"Move 1–%d units of lot %d." % [int(source.quantity),lot_id+1]}
	if not zone_accepts(destination,source.state): return {"error":"%s cannot hold %s stock." % [to,source.state]}
	if source.zone==to: return {"error":"Lot %d is already in %s." % [lot_id+1,to]}
	if not takes(destination,source.item): return {"error":"%s does not take %s." % [to,source.item]}
	if lots_full(ledger): return {"error":LOTS_FULL}
	if quantity>free_space(ledger,to):
		ledger.queue.append({"lot":lot_id,"quantity":quantity,"to_zone":to,"kind":kind,"since":minute})
		return {"queued":true,"reason":"%s is full (%d/%d): %d units wait for space." % [to,zone_used(ledger,to),int(destination.capacity),quantity]}
	var minutes: int=travel_minutes(ledger,source.zone,to,kind)
	var from: String=source.zone
	var moving: Dictionary=split(ledger,source,quantity,"in_transit",from,{"ready":minute+minutes,"to_zone":to,"next_state":source.state})
	log_move(ledger,kind,int(moving.id),quantity,from,to,minute)
	return {"lot":moving,"ready":minute+minutes,"minutes":minutes}

## Arrivals, expiry and queued moves at `minute`. Returns the lots that expired.
static func advance(ledger: Dictionary, minute: int) -> Array:
	for record in ledger.lots:
		if record.state=="in_transit" and int(record.ready)<=minute:
			record.state=record.next_state
			record.zone=record.to_zone
			for field in ["ready","to_zone","next_state"]: record.erase(field)
	var expired: Array=[]
	for record in ledger.lots:
		if record.state in USABLE and int(record.expires_at)>=0 and int(record.expires_at)<=minute and int(record.quantity)>0:
			if record.state=="reserved": mark_short(ledger,int(record.reservation))
			record.state="expired"
			record.reservation=-1
			expired.append(record.id)
	for record in ledger.lots.duplicate():
		if not record.has("waiting_hold") or int(record.quantity)==0: continue
		var quarantine: String=first_zone(ledger,"quarantine",record.item)
		var fits: int=mini(int(record.quantity),free_space(ledger,quarantine))
		if fits<1 or (fits<int(record.quantity) and lots_full(ledger)): continue
		var from: String=record.zone
		var held: Dictionary=split(ledger,record,fits,"quarantined",quarantine,{"reason":record.reason})
		held.erase("waiting_hold")
		log_move(ledger,"hold",int(held.id),fits,from,quarantine,minute,held.reason)
	var waiting: Array=ledger.queue.duplicate()
	ledger.queue.clear()
	for entry in waiting:
		var source: Dictionary=lot(ledger,int(entry.lot))
		if source.is_empty() or int(source.quantity)<int(entry.quantity) or source.state not in ["available","reserved","finished"]: continue
		var result: Dictionary=move(ledger,int(entry.lot),int(entry.quantity),entry.to_zone,minute,entry.kind)
		if result.get("error","")==LOTS_FULL: ledger.queue.append(entry)
		if result.get("queued",false): ledger.queue.back().since=int(entry.since)
	return expired

# ---------------------------------------------------------------- reservations, FIFO and expiry (MF-006)

## Lots of a key that may be allocated now: FIFO (oldest receipt), FEFO (earliest expiry) or nearest to outbound first.
static func pick_order(ledger: Dictionary, key: String, minute: int, policy: String="fifo") -> Array:
	var rows: Array=ledger.lots.filter(func(record): return record.item==key and record.state=="available" and int(record.quantity)>0 \
		and (int(record.expires_at)<0 or int(record.expires_at)>minute))
	if policy=="fefo":
		rows.sort_custom(func(a,b): return (int(a.expires_at) if int(a.expires_at)>=0 else MAX_MINUTE)<(int(b.expires_at) if int(b.expires_at)>=0 else MAX_MINUTE) \
			or (int(a.expires_at)==int(b.expires_at) and int(a.id)<int(b.id)))
	elif policy=="nearest":
		var to: String=first_zone(ledger,"outbound")
		rows.sort_custom(func(a,b):
			var x: int=travel_minutes(ledger,a.zone,to,"pick")
			var y: int=travel_minutes(ledger,b.zone,to,"pick")
			return x<y or (x==y and int(a.id)<int(b.id)))
	else:
		rows.sort_custom(func(a,b): return int(a.received_at)<int(b.received_at) or (int(a.received_at)==int(b.received_at) and int(a.id)<int(b.id)))
	return rows

## Reserves a whole quantity for one order or kit, or nothing. Reserved stock is never offered again.
## `requirement` names what the order needs; the key used must be it or an approved substitute.
static func reserve(ledger: Dictionary, ref: String, key: String, quantity: int, minute: int, policy: String="", requirement: String="") -> Dictionary:
	var needed: String=key if requirement.is_empty() else requirement
	var problem: String=fill_issue(ledger,needed,key)
	if not problem.is_empty(): return {"error":problem}
	if quantity<1: return {"error":"Reserve at least one unit."}
	var rows: Array=pick_order(ledger,key,minute,str(ledger.get("pick_policy","fifo")) if policy.is_empty() else policy)
	var free: int=0
	for record in rows: free+=int(record.quantity)
	if free<quantity: return {"error":"Only %d of %d %s are free to reserve for %s." % [free,quantity,key,ref],"short":quantity-free}
	if lots_full(ledger,rows.size()): return {"error":LOTS_FULL}
	var reservation: Dictionary={"id":ledger.reservations.size(),"ref":ref,"item":key,"requirement":needed,"quantity":quantity,"lots":[],"status":"open"}
	var remaining: int=quantity
	for record in rows:
		var take: int=mini(remaining,int(record.quantity))
		var held: Dictionary=split(ledger,record,take,"reserved",record.zone,{"reservation":reservation.id})
		reservation.lots.append(held.id)
		remaining-=take
		if remaining==0: break
	ledger.reservations.append(reservation)
	return {"reservation":reservation}

# ---------------------------------------------------------------- slotting (#1264)

## Picks per stock key, counted from the movement log: stock leaving a zone for an order, a work order or a shipment.
static func picks_per_item(ledger: Dictionary) -> Dictionary:
	var counts: Dictionary={}
	for entry in ledger.moves:
		if entry.kind not in ["pick","issue","ship"]: continue
		var key: String=str(lot(ledger,int(entry.lot)).get("item",""))
		if not key.is_empty(): counts[key]=int(counts.get(key,0))+1
	return counts

## Where the item's free stock sits now: the zone holding most of it.
static func home_zone(ledger: Dictionary, item: String) -> String:
	var by_zone: Dictionary={}
	for record in ledger.lots:
		if record.item==item and record.state in ["available","finished"] and int(record.quantity)>0: by_zone[record.zone]=int(by_zone.get(record.zone,0))+int(record.quantity)
	var best: String=""
	for id in by_zone:
		if best.is_empty() or by_zone[id]>by_zone[best]: best=id
	return best

## What moving `item` to `to_zone` does to picking travel toward `out_zone`, and what the lot it displaces pays.
## The displaced lot goes to the zone the item leaves. Nothing changes in the ledger.
static func slotting_preview(ledger: Dictionary, item: String, to_zone: String, out_zone: String) -> Dictionary:
	var from: String=home_zone(ledger,item)
	if from.is_empty() or from==to_zone or zone(ledger,to_zone).is_empty() or zone(ledger,out_zone).is_empty(): return {"error":"Choose a stocked item, a different zone and an outbound zone."}
	if not takes(zone(ledger,to_zone),item): return {"error":"%s does not take %s." % [to_zone,item]}
	var moving: int=0
	var moved_lots: Array=[]
	for record in ledger.lots:
		if record.item==item and record.zone==from and record.state in ["available","finished"] and int(record.quantity)>0 and not record.has("load"):
			moving+=int(record.quantity)
			moved_lots.append(record.id)
	var counts: Dictionary=picks_per_item(ledger)
	var picks: int=int(counts.get(item,0))
	var now: int=travel_minutes(ledger,from,out_zone,"pick")
	var after: int=travel_minutes(ledger,to_zone,out_zone,"pick")
	var result: Dictionary={"item":item,"from":from,"to":to_zone,"picks":picks,"travel_now":now,"travel_new":after,"minutes_saved":picks*(now-after),"lots":moved_lots,"displaced":{},"minutes_added":0}
	if moving>free_space(ledger,to_zone,item):
		var need: int=moving-free_space(ledger,to_zone,item)
		for record in ledger.lots:
			if record.zone==to_zone and record.item!=item and not record.has("load") and record.state in ["available","finished"] and int(record.quantity)>=need and free_space(ledger,from,record.item)>=int(record.quantity):
				var other: int=int(counts.get(record.item,0))
				var back: int=travel_minutes(ledger,from,out_zone,"pick")
				var here: int=travel_minutes(ledger,to_zone,out_zone,"pick")
				result.displaced={"item":record.item,"lot":int(record.id),"quantity":int(record.quantity),"picks":other,"travel_now":here,"travel_new":back}
				result.minutes_added=other*(back-here)
				break
		if result.displaced.is_empty(): return {"error":"%s has no room for %d units of %s, and no lot that can move to %s first." % [to_zone,moving,item,from]}
	result.net=int(result.minutes_saved)-int(result.minutes_added)
	return result

## Applies a slotting preview through `move`: the displaced lot goes first, then the item's lots.
static func slot_item(ledger: Dictionary, item: String, to_zone: String, out_zone: String, minute: int) -> Dictionary:
	var plan: Dictionary=slotting_preview(ledger,item,to_zone,out_zone)
	if plan.has("error"): return plan
	if not plan.displaced.is_empty():
		var out: Dictionary=move(ledger,int(plan.displaced.lot),int(plan.displaced.quantity),plan.from,minute)
		if out.has("error"): return out
	for id in plan.lots:
		var record: Dictionary=lot(ledger,int(id))
		var result: Dictionary=move(ledger,int(id),int(record.quantity),to_zone,minute)
		if result.has("error"): return result
	return plan

# ---------------------------------------------------------------- outbound picks (#1261)

## Dated units that have expired, or will have, by the end of the picking shift without being picked.
static func lost_units(ledger: Dictionary) -> int:
	var total: int=0
	for record in ledger.lots:
		if record.state in ["available","reserved","in_transit","expired"] and int(record.expires_at)>=0 and int(record.expires_at)<=int(ledger.wave.ends): total+=int(record.quantity)
	return total

## Picks and dispatches every outbound line with the stored strategy, or nothing. Travel is one trip per lot taken.
static func pick_wave(ledger: Dictionary, minute: int) -> Dictionary:
	var wave: Dictionary=ledger.wave
	if wave.is_empty(): return {"error":"This site has no outbound picks."}
	if wave.has("done"): return {"error":"This shift's picks are already made."}
	if minute>=int(wave.ends): return {"error":"The picking shift is over."}
	var trial: Dictionary=ledger.duplicate(true)
	var out: String=first_zone(trial,"outbound")
	var travel: int=0
	for index in trial.wave.picks.size():
		var line: Dictionary=trial.wave.picks[index]
		var result: Dictionary=reserve(trial,line.ref,line.item,int(line.quantity),minute)
		if result.has("error"): return result
		for id in result.reservation.lots:
			var held: Dictionary=trial.lots[int(id)]
			travel+=travel_minutes(trial,held.zone,out,"pick")
			held.state="shipped"
			held.shipment="PICK-%d" % (index+1)
			log_move(trial,"ship",int(id),int(held.quantity),held.zone,out,minute,line.ref)
		result.reservation.status="issued"
	trial.wave.done={"minute":minute,"policy":trial.pick_policy,"travel":travel}
	for key in trial: ledger[key]=trial[key]
	return {"travel":travel,"lost":lost_units(ledger)}

## What each strategy would do if the picks were made now, without changing the ledger.
static func pick_preview(ledger: Dictionary, minute: int) -> Dictionary:
	var rows: Dictionary={}
	for policy in PICK_POLICIES:
		var trial: Dictionary=ledger.duplicate(true)
		trial.pick_policy=policy
		rows[policy]=pick_wave(trial,minute)
	return rows

static func wave_issue(ledger: Dictionary) -> String:
	if ledger.get("pick_policy","fifo") not in PICK_POLICIES: return "Unknown picking strategy."
	var wave=ledger.get("wave",{})
	if not wave is Dictionary: return "Outbound picks must be an object."
	if wave.is_empty(): return ""
	if not Units.whole(wave.get("ends"),1,MAX_MINUTE) or not wave.get("picks") is Array or wave.picks.is_empty() or wave.picks.size()>16 \
		or not wave.picks.all(func(line): return line is Dictionary and Items.valid_name(line.get("ref")) and ledger.items.has(line.get("item","")) and Units.whole(line.get("quantity"),1,MAX_COUNT)):
		return "Outbound picks need the shift end and lines of order, stocked item and quantity."
	var done=wave.get("done",{})
	if not done is Dictionary or (not done.is_empty() and (done.get("policy") not in PICK_POLICIES or not Units.whole(done.get("minute"),0,MAX_MINUTE) or not Units.whole(done.get("travel"),0,MAX_MINUTE))):
		return "The picking result is invalid."
	return ""

static func reserved_quantity(ledger: Dictionary, reservation_id: int) -> int:
	var total: int=0
	for record in ledger.lots:
		if int(record.reservation)==reservation_id and (record.state=="reserved" or (record.state=="in_transit" and record.next_state=="reserved")): total+=int(record.quantity)
	return total

static func mark_short(ledger: Dictionary, reservation_id: int) -> void:
	if reservation_id>=0 and reservation_id<ledger.reservations.size() and ledger.reservations[reservation_id].status=="open":
		ledger.reservations[reservation_id].status="short"

## Issues a reservation to a work order. Stock must already be at line side, a kit or WIP location:
## being in the warehouse is not being at the machine.
static func issue(ledger: Dictionary, reservation_id: int, work_order: int, minute: int) -> String:
	if reservation_id<0 or reservation_id>=ledger.reservations.size(): return "Unknown reservation."
	var reservation: Dictionary=ledger.reservations[reservation_id]
	if reservation.status!="open": return "Reservation %d is %s." % [reservation_id+1,reservation.status]
	var held: Array=ledger.lots.filter(func(record): return int(record.reservation)==reservation_id and int(record.quantity)>0 and record.state in ["reserved","in_transit"])
	for record in held:
		if record.state=="in_transit": return "Lot %d is still travelling to %s (ready at minute %d)." % [int(record.id)+1,record.to_zone,int(record.ready)]
		var place: Dictionary=zone(ledger,record.zone)
		if place.get("kind","") not in ZONE_FOR.wip:
			return "Lot %d is still in %s; move it line-side first (%d min)." % [int(record.id)+1,record.zone,travel_minutes(ledger,record.zone,line_side(ledger),"lineside")]
	if reserved_quantity(ledger,reservation_id)<int(reservation.quantity): return "Reservation %d is short." % (reservation_id+1)
	for record in held:
		record.state="wip"
		record.work_order=work_order
		log_move(ledger,"issue",int(record.id),int(record.quantity),record.zone,"WO %d" % (work_order+1),minute,reservation.ref)
	reservation.status="issued"
	return ""

static func line_side(ledger: Dictionary) -> String:
	for record in ledger.zones:
		if record.kind=="lineside": return record.id
	return ""

## Finishes a work order: its WIP lots are consumed and one finished lot records them as inputs with the route.
static func complete(ledger: Dictionary, work_order: int, key: String, quantity: int, minute: int, route: String, zone_id: String) -> Dictionary:
	var place: Dictionary=zone(ledger,zone_id)
	if place.is_empty() or not zone_accepts(place,"finished") or not ledger.items.has(key) or quantity<1: return {"error":"Choose a stocked finished item, a quantity and a finished-goods zone."}
	if not takes(place,key): return {"error":"%s does not take %s." % [zone_id,key]}
	if quantity>free_space(ledger,zone_id): return {"error":"%s is full: finished work queues at the machine." % zone_id}
	if lots_full(ledger): return {"error":LOTS_FULL}
	var inputs: Array=[]
	if ledger.lots.any(func(entry): return entry.state=="wip" and int(entry.work_order)==work_order and recalled(ledger,entry)):
		return {"error":"Work order %d holds recalled material and cannot finish." % (work_order+1)}
	for record in ledger.lots:
		if record.state=="wip" and int(record.work_order)==work_order:
			record.state="consumed"
			inputs.append(record.id)
	if inputs.is_empty(): return {"error":"Work order %d has no issued material." % (work_order+1)}
	sources(ledger,key).produced+=quantity
	var made: Dictionary=new_lot(ledger,{"item":key,"quantity":quantity,"state":"finished","zone":zone_id,"received_at":minute,"origin":"produced",
		"inputs":inputs,"work_order":work_order,"route":route})
	log_move(ledger,"produce",int(made.id),quantity,"WO %d" % (work_order+1),zone_id,minute)
	return {"lot":made}

## Stocks a finished route_model.gd work order under its frozen revision (ITEM@revision) at its good quantity.
## A second call is refused by complete(): the order's WIP lots are already consumed. A later revision of an item
## the ledger already stocks becomes a stocked item with its first output; a refusal takes it out again.
static func complete_work_order(ledger: Dictionary, order_entry: Dictionary, minute: int, zone_id: String) -> Dictionary:
	if order_entry.get("status","")!="complete": return {"error":"Work order %d has not finished its route." % (int(order_entry.id)+1)}
	var revision: int=int(order_entry.revision)
	var key: String="%s@%d" % [order_entry.item,revision]
	var earlier: Array=ledger.items.keys().filter(func(other): return item_id(other)==str(order_entry.item))
	var added: bool=not ledger.items.has(key) and not earlier.is_empty()
	if added: ledger.items[key]=ledger.items[earlier.back()].duplicate(true)
	var result: Dictionary=complete(ledger,int(order_entry.id),key,int(order_entry.good),minute,"%s r%d" % [order_entry.definition.route.id,revision],zone_id)
	if added and result.has("error"): ledger.items.erase(key)
	return result

## `order` is the customer order the shipment is for; only that order may invoice it (-1: not decided yet).
static func ship(ledger: Dictionary, lot_id: int, quantity: int, shipment: String, minute: int, order: int=-1) -> Dictionary:
	var source: Dictionary=lot(ledger,lot_id)
	if source.is_empty() or source.state!="finished" or quantity<1 or quantity>int(source.quantity) or not Items.valid_id(shipment): return {"error":"Ship 1 or more units of a finished lot on a named shipment."}
	if source.has("load"): return {"error":"Lot %d is packed in load %s." % [lot_id+1,source.load]}
	if order>=0 and int(source.get("order",order))!=order: return {"error":"Lot %d is held for order %02d." % [lot_id+1,int(source.order)+1]}
	if lots_full(ledger): return {"error":LOTS_FULL}
	var from: String=source.zone
	var shipped: Dictionary=split(ledger,source,quantity,"shipped","",{"shipment":shipment} if order<0 else {"shipment":shipment,"order":order})
	log_move(ledger,"ship",int(shipped.id),quantity,from,shipment,minute)
	return {"lot":shipped}

## Splits `quantity` units off the given finished lots (packable) into one packed load; they stay in their zone until
## the load's truck leaves (ship_load). Returns the packed lots' ids. The caller has checked quantity and lots_full.
static func pack_lots(ledger: Dictionary, rows: Array, quantity: int, load_id: String, order: int, minute: int) -> Array:
	var packed: Array=[]
	for record in rows:
		if quantity<1: break
		var take: int=mini(quantity,int(record.quantity))
		var part: Dictionary=split(ledger,record,take,"finished",record.zone,{"load":load_id} if order<0 else {"load":load_id,"order":order})
		log_move(ledger,"pack",int(part.id),take,part.zone,load_id,minute)
		packed.append(int(part.id))
		quantity-=take
	return packed

static func lots_in_load(ledger: Dictionary, load_id: String) -> Array:
	return ledger.get("lots",[]).filter(func(record): return record.get("load","")==load_id)

## The packed lots leave with their truck.
static func ship_load(ledger: Dictionary, load_id: String, shipment: String, minute: int) -> void:
	for record in lots_in_load(ledger,load_id):
		log_move(ledger,"ship",int(record.id),int(record.quantity),record.zone,shipment,minute)
		record.state="shipped"
		record.zone=""
		record.shipment=shipment

## Units already returned against a shipped lot; the shipped lot keeps its original quantity as history.
static func returned_from(ledger: Dictionary, shipped_id: int) -> int:
	var total: int=0
	for record in ledger.lots:
		if record.get("origin","")=="customer_return" and int(record.get("parent",-1))==shipped_id: total+=family_units(ledger,int(record.id)) # grading splits the returned lot
	return total

## Units sent at no charge in place of a shipped lot that was recalled (#544).
static func replaced_for(ledger: Dictionary, shipped_id: int) -> int:
	var total: int=0
	for record in ledger.lots:
		if int(record.get("replaces",-1))==shipped_id: total+=int(record.quantity)
	return total

## Ships unaffected finished stock in place of a recalled shipped lot, as much as one lot can cover.
## Affected finished stock is blocked by the recall, so whatever is still "finished" and free may go.
static func replace_shipped(ledger: Dictionary, shipped_id: int, minute: int) -> Dictionary:
	var old: Dictionary=lot(ledger,shipped_id)
	var left: int=int(old.quantity)-returned_from(ledger,shipped_id)-replaced_for(ledger,shipped_id)
	for record in packable(ledger,str(old.item),int(old.get("order",-1))) if left>0 else []: # never stock packed or held for another order
		var sent: Dictionary=ship(ledger,int(record.id),mini(left,int(record.quantity)),"REPL-%d" % (ledger.lots.filter(func(other): return other.has("replaces")).size()+1),minute,int(old.get("order",-1)))
		if sent.has("lot"): sent.lot.replaces=shipped_id
		return sent
	return {"error":"No unaffected finished stock of %s is ready to replace them." % old.item}

## A customer return comes back as its own lot whose parent is the shipped lot.
static func customer_return(ledger: Dictionary, shipment: String, key: String, quantity: int, minute: int, zone_id: String) -> Dictionary:
	var place: Dictionary=zone(ledger,zone_id)
	if place.is_empty() or not zone_accepts(place,"returned"): return {"error":"Customer returns go to a returns zone."}
	if not takes(place,key): return {"error":"%s does not take %s." % [zone_id,key]}
	if quantity>free_space(ledger,zone_id): return {"error":"%s is full: the customer return waits outside." % zone_id}
	if lots_full(ledger): return {"error":LOTS_FULL}
	for record in ledger.lots:
		if record.state=="shipped" and record.shipment==shipment and record.item==key and quantity>0 				and int(record.quantity)-returned_from(ledger,int(record.id))-replaced_for(ledger,int(record.id))>=quantity:
			sources(ledger,key).customer_returned+=quantity
			var back: Dictionary=new_lot(ledger,{"item":key,"quantity":quantity,"state":"returned","zone":zone_id,"received_at":minute,"origin":"customer_return",
				"parent":record.id,"work_order":record.work_order,"route":record.route,"shipment":shipment})
			log_move(ledger,"customer return",int(back.id),quantity,shipment,zone_id,minute)
			return {"lot":back}
	return {"error":"No shipment %s carried %d of %s." % [shipment,quantity,key]}

## Who may send a returned product to inspection and grade it (ACC-3450, ACC-3451).
const RETURN_AUTHORISERS=["Warehouse manager","Quality lead"]

## Returned lot to quarantine for inspection; it keeps its shipment and cannot be reserved until graded.
static func inspect_return(ledger: Dictionary, lot_id: int, by: String, minute: int) -> Dictionary:
	var source: Dictionary=lot(ledger,lot_id)
	if by not in RETURN_AUTHORISERS: return {"error":"%s is not authorised to disposition returns." % by}
	if source.is_empty() or source.state!="returned" or source.origin!="customer_return": return {"error":"Only a returned customer lot can be sent to inspection."}
	var to: String=first_zone(ledger,"quarantine",source.item)
	if to.is_empty() or int(source.quantity)>free_space(ledger,to): return {"error":"Inspection needs a quarantine zone with space for the returned lot."}
	log_move(ledger,"inspect return",lot_id,int(source.quantity),source.zone,to,minute,by)
	source.state="quarantined"
	source.zone=to
	return {"lot":source}

const RECALL_GOOD="No fault found: held by the recall."
const FAULT_GRADES=["Rejected at inspection.","Repairable: held for repair."]

## Whether a supplier recall (not a drill) reaches this lot.
static func under_recall(ledger: Dictionary, lot_id: int) -> bool:
	return ledger.get("recalls",[]).any(func(entry): return entry.trigger=="supplier" and lot_id in affected_lots(ledger,entry.supplier,entry.supplier_lot))

## Splits an inspected return: saleable units become finished stock, repairable and rejected units stay
## blocked with the grade as the reason. All stay children of the returned lot on the same shipment.
static func grade_return(ledger: Dictionary, lot_id: int, saleable: int, repairable: int, rejected: int, by: String, minute: int) -> Dictionary:
	var source: Dictionary=lot(ledger,lot_id)
	if by not in RETURN_AUTHORISERS: return {"error":"%s is not authorised to disposition returns." % by}
	if source.is_empty() or source.state!="quarantined" or source.origin!="customer_return": return {"error":"Only a returned lot under inspection can be graded."}
	if mini(saleable,mini(repairable,rejected))<0 or saleable+repairable+rejected!=int(source.quantity): return {"error":"Saleable, repairable and rejected units must add up to the %d inspected." % int(source.quantity)}
	var recalled_lot: bool=under_recall(ledger,lot_id)
	var to: String=source.zone if recalled_lot else first_zone(ledger,"finished",source.item)
	if saleable>0 and not recalled_lot and (to.is_empty() or saleable>free_space(ledger,to)): return {"error":"Saleable stock needs a finished-goods zone with space."}
	if lots_full(ledger,2): return {"error":LOTS_FULL}
	var from: String=source.zone
	var result: Dictionary={}
	# Saleable last: split() turns the source itself into the final grade.
	for part in [["rejected",rejected,"blocked",from,"Rejected at inspection."],["repairable",repairable,"blocked",from,"Repairable: held for repair."],["saleable",saleable,"blocked" if recalled_lot else "finished",to,RECALL_GOOD if recalled_lot else ""]]:
		if part[1]<1: continue
		var graded: Dictionary=split(ledger,source,part[1],part[2],part[3],{"reason":part[4],"graded_by":by})
		log_move(ledger,"grade "+part[0],int(graded.id),part[1],from,part[3],minute,by)
		result[part[0]]=graded
	return result

# ---------------------------------------------------------------- purchase orders and receiving (MF-002, MF-004)

static func add_order(ledger: Dictionary, spec: Dictionary) -> Dictionary:
	var problem: String=order_spec_issue(ledger,spec)
	if not problem.is_empty(): return {"error":problem}
	# Checked here, not in order_spec_issue: a later disqualification must not invalidate past orders or saves.
	var listed: Array=ledger.items[spec.item].get("suppliers",[])
	if not listed.is_empty() and not listed.any(func(entry): return entry.id==spec.supplier and entry.approved):
		return {"error":"%s is not a qualified supplier of %s." % [spec.supplier,spec.item]}
	var line: Dictionary={"id":ledger.orders.size(),"supplier":spec.supplier,"item":spec.item,"ordered":int(spec.ordered),"unit_cost":int(spec.unit_cost),
		"window":[int(spec.window[0]),int(spec.window[1])],"jobs":spec.get("jobs",[]).duplicate(),"status":"open","received":0,"returned":0,"credit":0,"receipts":[],"flags":[]}
	ledger.orders.append(line)
	return {"order":line}

static func order_spec_issue(ledger: Dictionary, spec) -> String:
	if not spec is Dictionary or not Items.valid_name(spec.get("supplier")) or not ledger.items.has(spec.get("item","")): return "A purchase line needs a supplier and a stocked item revision."
	if not Units.whole(spec.get("ordered"),1,MAX_COUNT) or not Units.whole(spec.get("unit_cost"),0,1000000): return "A purchase line needs an ordered quantity and a unit cost."
	var window=spec.get("window")
	if not window is Array or window.size()!=2 or not Units.whole(window[0],0,MAX_MINUTE) or not Units.whole(window[1],int(window[0]),MAX_MINUTE): return "A purchase line needs a delivery window [from, to]."
	var jobs=spec.get("jobs",[])
	if not jobs is Array or jobs.size()>32 or not jobs.all(func(job): return Items.valid_id(job)): return "Linked jobs must be order references."
	return ""

static func flag(line: Dictionary, name: String) -> void:
	if name not in line.flags: line.flags.append(name)

## Receives against a purchase line. `options`: item (the key actually delivered), pack, supplier_lot,
## damaged (units to quarantine on arrival). Early, late, partial and wrong deliveries are flagged.
## An inspection-required item lands in quarantine and cannot be picked until released.
static func receive(ledger: Dictionary, po_id: int, quantity: int, minute: int, options: Dictionary={}) -> Dictionary:
	if po_id<0 or po_id>=ledger.orders.size(): return {"error":"Unknown purchase line."}
	var line: Dictionary=ledger.orders[po_id]
	var delivered: String=options.get("item",line.item)
	var base: int=to_base(ledger,delivered,quantity,options.get("pack",""))
	if base<1 or not ledger.items.has(delivered): return {"error":"Receive a positive quantity of a stocked item in one of its units."}
	if line.status!="open": return {"error":"Purchase line %d is closed." % (po_id+1)}
	var damaged: int=int(options.get("damaged",0))
	if damaged<0 or damaged>base: return {"error":"Damaged units cannot exceed the delivery."}
	var inspect: bool=ledger.items[delivered].get("inspect",false)
	var landing: String=first_zone(ledger,"quarantine" if inspect else "receiving",delivered)
	if landing.is_empty() or (damaged>0 and first_zone(ledger,"quarantine",delivered).is_empty()): return {"error":"This site needs a %s zone for that receipt." % ("quarantine" if inspect or damaged>0 else "receiving")}
	if base>free_space(ledger,landing): return {"error":"%s is full: the truck waits at the dock." % landing}
	# A damaged part larger than the free quarantine space splits twice.
	var held_space: int=free_space(ledger,first_zone(ledger,"quarantine",delivered))
	if lots_full(ledger,1+int(damaged>0)+int(held_space>0 and damaged>held_space)): return {"error":LOTS_FULL}
	var wrong: bool=delivered!=line.item
	var state: String="blocked" if wrong else ("quarantined" if inspect else "available")
	var expiry: int=int(ledger.items[delivered].get("expiry_minutes",0))
	var received: Dictionary=new_lot(ledger,{"item":delivered,"quantity":base,"state":state,"zone":landing,"received_at":minute,
		"expires_at":minute+expiry if expiry>0 else -1,"supplier":line.supplier,"supplier_lot":str(options.get("supplier_lot","")),"po":po_id,"origin":"receipt"})
	if wrong: received.reason="Wrong item for purchase line %d (%s ordered)." % [po_id+1,line.item]
	elif recalled(ledger,received):
		received.state="blocked"
		received.reason="Supplier lot under recall."
	sources(ledger,delivered).received+=base
	log_move(ledger,"receive",int(received.id),base,line.supplier,landing,minute,"PO %d" % (po_id+1))
	line.receipts.append(received.id)
	if wrong:
		flag(line,"wrong")
		return {"lot":received,"flags":line.flags.duplicate()}
	line.received=int(line.received)+base
	if minute<int(line.window[0]): flag(line,"early")
	if minute>int(line.window[1]): flag(line,"late")
	if int(line.received)<int(line.ordered): flag(line,"partial")
	else: line.flags.erase("partial")
	if int(line.received)>int(line.ordered): flag(line,"over")
	if damaged>0:
		hold(ledger,int(received.id),damaged,"Damaged in transit.",minute)
		flag(line,"damaged")
	return {"lot":received,"flags":line.flags.duplicate()}

static func first_zone(ledger: Dictionary, kind: String, item: String="") -> String:
	for record in ledger.zones:
		if record.kind==kind and (item.is_empty() or takes(record,item)): return record.id
	return ""

## Holds part of a usable lot in quarantine; the held child stays attached to the supplier lot.
## Units over the quarantine capacity stay where they are, blocked (never usable), until space frees.
static func hold(ledger: Dictionary, lot_id: int, quantity: int, reason: String, minute: int) -> Dictionary:
	var source: Dictionary=lot(ledger,lot_id)
	var quarantine: String=first_zone(ledger,"quarantine",str(source.get("item","")))
	if source.is_empty() or source.state!="available" or quantity<1 or quantity>int(source.quantity) or quarantine.is_empty() or not Items.valid_name(reason):
		return {"error":"Hold 1 or more available units with a reason; the site needs a quarantine zone."}
	var fits: int=mini(quantity,free_space(ledger,quarantine))
	var excess: int=quantity-fits
	if lots_full(ledger,int(fits>0)+int(excess>0)): return {"error":LOTS_FULL}
	var from: String=source.zone
	var result: Dictionary={"held":fits,"waiting":excess,"quarantine":quarantine,"waits_in":from}
	if fits>0:
		result.lot=split(ledger,source,fits,"quarantined",quarantine,{"reason":reason})
		log_move(ledger,"hold",int(result.lot.id),fits,from,quarantine,minute,reason)
	if excess>0:
		var left: Dictionary=split(ledger,source,excess,"blocked",from,{"reason":reason,"waiting_hold":true})
		if fits==0: result.lot=left
	return result

## Inspection result for a quarantined lot: accepted units become available, rejected units are
## blocked awaiting return. Both remain children of the same supplier lot.
static func disposition(ledger: Dictionary, lot_id: int, accepted: int, rejected: int, minute: int, accept_zone: String="") -> Dictionary:
	var source: Dictionary=lot(ledger,lot_id)
	if source.is_empty() or source.state!="quarantined": return {"error":"Only a quarantined lot can be dispositioned."}
	if source.origin=="customer_return": return {"error":"Grade a customer return as saleable, repairable or rejected."}
	if accepted<0 or rejected<0 or accepted+rejected!=int(source.quantity): return {"error":"Accepted and rejected units must add up to the %d held." % int(source.quantity)}
	var to: String=accept_zone if not accept_zone.is_empty() else first_zone(ledger,"receiving",source.item)
	if accepted>0 and (zone(ledger,to).is_empty() or not zone_accepts(zone(ledger,to),"available")): return {"error":"Accepted stock needs a receiving or storage zone."}
	if accepted>0 and not takes(zone(ledger,to),source.item): return {"error":"%s does not take %s." % [to,source.item]}
	if accepted>0 and accepted>free_space(ledger,to): return {"error":"%s is full (%d/%d): the units stay quarantined." % [to,zone_used(ledger,to),int(zone(ledger,to).capacity)]}
	if lots_full(ledger,2): return {"error":LOTS_FULL}
	var result: Dictionary={}
	if rejected>0:
		result.rejected=split(ledger,source,rejected,"blocked",source.zone,{"reason":"Rejected at inspection."})
		log_move(ledger,"reject",int(result.rejected.id),rejected,source.zone,source.zone,minute)
	if accepted>0:
		var from: String=source.zone
		result.accepted=split(ledger,source,accepted,"available",to,{"reason":""})
		result.accepted.erase("reason")
		log_move(ledger,"release",int(result.accepted.id),accepted,from,to,minute)
	# A rejection of a supplier lot that has already reached production starts a recall by itself.
	if rejected>0 and not str(source.supplier_lot).is_empty() and ledger.lots.any(func(entry): return entry.supplier==source.supplier and entry.supplier_lot==source.supplier_lot and entry.state in ["wip","consumed"]):
		var opened: Dictionary=open_recall(ledger,source.supplier,source.supplier_lot,"Inspection rejected %d units of a lot already in production." % rejected,"Quality lead","supplier",minute)
		if opened.has("recall"): result.recall=opened.recall
	return result

## Sends rejected (or still quarantined) purchased stock back; the supplier credits its cost to the line.
static func return_to_supplier(ledger: Dictionary, lot_id: int, minute: int) -> Dictionary:
	var source: Dictionary=lot(ledger,lot_id)
	var returns: String=first_zone(ledger,"returns",str(source.get("item","")))
	if source.is_empty() or source.state not in ["blocked","quarantined"] or int(source.po)<0 or int(source.quantity)<1 or returns.is_empty():
		return {"error":"Return a held or rejected purchased lot; the site needs a returns zone."}
	if source.zone!=returns and int(source.quantity)>free_space(ledger,returns): return {"error":"%s is full: the lot stays held." % returns}
	var line: Dictionary=ledger.orders[int(source.po)]
	var credit: int=int(source.quantity)*int(line.unit_cost)
	var from: String=source.zone
	source.state="returned"
	source.zone=returns
	source.erase("reason")
	source.erase("waiting_hold")
	line.credit=int(line.credit)+credit
	if source.item==line.item: line.returned=int(line.returned)+int(source.quantity)
	log_move(ledger,"supplier return",lot_id,int(source.quantity),from,line.supplier,minute,"credit %d" % credit)
	return {"lot":source,"credit":credit}

## Close a short line: the outstanding quantity is no longer expected.
static func close_short(ledger: Dictionary, po_id: int) -> String:
	if po_id<0 or po_id>=ledger.orders.size() or ledger.orders[po_id].status!="open": return "Choose an open purchase line."
	var line: Dictionary=ledger.orders[po_id]
	line.status="closed"
	if int(line.received)<int(line.ordered): flag(line,"short")
	return ""

## Whether a list of lot ids (ints, or whole floats after a JSON load) contains `id`.
static func has_id(ids: Array, id: int) -> bool:
	for value in ids:
		if int(value)==id: return true
	return false

## Every lot descended from a root lot (splits) and every lot made from it (inputs), forward.
static func descendants(ledger: Dictionary, root: int) -> Array:
	var found: Array=[root]
	var index: int=0
	while index<found.size():
		var id: int=found[index]
		for record in ledger.lots:
			if (int(record.parent)==id or has_id(record.inputs,id)) and not has_id(found,int(record.id)): found.append(int(record.id))
		index+=1
	return found

## Ordered, received, usable, held, rejected, returned and outstanding quantities on a line, with
## the jobs it feeds and the cash committed, received, held and credited.
static func order_status(ledger: Dictionary, po_id: int) -> Dictionary:
	var line: Dictionary=ledger.orders[po_id]
	var counts: Dictionary={"usable":0,"held":0,"rejected":0,"returned":0,"wrong":0}
	for root in line.receipts:
		var wrong_item: bool=ledger.lots[int(root)].item!=line.item
		for id in descendants(ledger,int(root)):
			var record: Dictionary=ledger.lots[id]
			if record.item!=ledger.lots[int(root)].item: continue
			if wrong_item:
				if record.state!="returned": counts.wrong+=int(record.quantity)
				continue
			match record.state:
				"available","reserved","wip","consumed": counts.usable+=int(record.quantity)
				"in_transit": counts.usable+=int(record.quantity) if record.next_state in USABLE else 0
				"quarantined": counts.held+=int(record.quantity)
				"blocked": counts["held" if record.has("waiting_hold") else "rejected"]+=int(record.quantity)
				"returned": counts.returned+=int(record.quantity)
	var outstanding: int=maxi(0,int(line.ordered)-int(line.received)) if line.status=="open" else 0
	var cost: int=int(line.unit_cost)
	return {"ordered":int(line.ordered),"received":int(line.received),"usable":counts.usable,"held":counts.held,"rejected":counts.rejected,
		"returned":counts.returned,"wrong":counts.wrong,"outstanding":outstanding,"flags":line.flags.duplicate(),"jobs":line.jobs.duplicate(),
		"cash":{"committed":int(line.ordered)*cost,"received":int(line.received)*cost,"held":counts.held*cost,"outstanding":outstanding*cost,"credit":int(line.credit)},
		"text":"PO %d %s: %d usable, %d held, %d outstanding of %d ordered." % [po_id+1,line.item,counts.usable,counts.held,outstanding,int(line.ordered)]}

# ---------------------------------------------------------------- forecasting, reorder and counts (MF-007)

static func on_hand(ledger: Dictionary, key: String, minute: int) -> int:
	var total: int=0
	for record in ledger.lots:
		if record.item==key and record.state in USABLE and (int(record.expires_at)<0 or int(record.expires_at)>minute): total+=int(record.quantity)
	return total

## Open purchase receipts expected for a key: the outstanding quantity at the end of its window.
static func expected_receipts(ledger: Dictionary, key: String) -> Array:
	var rows: Array=[]
	for line in ledger.orders:
		if line.item==key and line.status=="open" and int(line.ordered)>int(line.received):
			rows.append({"po":line.id,"minute":int(line.window[1]),"quantity":int(line.ordered)-int(line.received),"supplier":line.supplier})
	rows.sort_custom(func(a,b): return a.minute<b.minute)
	return rows

## Walks demand by due time against stock on hand and expected receipts. Each order that cannot be
## covered is named with its shortfall and the choices: expedite from an approved faster supplier,
## an approved substitute with stock, adjusting the plan to start when supply arrives, or a later promise.
static func forecast(ledger: Dictionary, key: String, demand: Array, minute: int) -> Dictionary:
	var rows: Array=demand.duplicate(true)
	rows.sort_custom(func(a,b): return int(a.due)<int(b.due))
	var supply: Array=expected_receipts(ledger,key)
	var stock: int=on_hand(ledger,key,minute)
	var shortages: Array=[]
	var used: int=0
	for order in rows:
		var available: int=stock
		for receipt in supply:
			if int(receipt.minute)<=int(order.due): available+=int(receipt.quantity)
		used+=int(order.qty)
		if used<=available: continue
		var short: int=mini(int(order.qty),used-available)
		var cover: int=-1
		var cumulative: int=stock
		for receipt in supply:
			cumulative+=int(receipt.quantity)
			if cumulative>=used:
				cover=int(receipt.minute)
				break
		shortages.append({"order":order.order,"due":int(order.due),"short":short,"covered_at":cover,"options":shortage_options(ledger,key,short,int(order.due),minute,cover),
			"text":"%s is short %d of %s for minute %d." % [order.order,short,key,int(order.due)]})
	return {"on_hand":stock,"expected":supply,"shortages":shortages}

static func shortage_options(ledger: Dictionary, key: String, short: int, due: int, minute: int, cover: int) -> Array:
	var options: Array=[]
	var item: Dictionary=ledger.items.get(key,{})
	for supplier in item.get("suppliers",[]):
		if supplier.get("approved",false) and minute+int(supplier.lead_minutes)<=due:
			options.append({"kind":"expedite","supplier":supplier.id,"arrival":minute+int(supplier.lead_minutes),"cost":short*int(supplier.unit_cost),
				"text":"Expedite %d from %s: arrives minute %d." % [short,supplier.id,minute+int(supplier.lead_minutes)]})
	for entry in ledger.substitutions:
		if entry.for==key and on_hand(ledger,entry.use,minute)>=short:
			options.append({"kind":"substitute","use":entry.use,"text":"Substitute approved %s (%d on hand)." % [entry.use,on_hand(ledger,entry.use,minute)]})
	if cover>=0:
		options.append({"kind":"adjust_plan","start_after":cover,"text":"Adjust the plan: start after minute %d when supply arrives." % cover})
	var promise: int=cover
	if promise<0:
		var leads: Array=item.get("suppliers",[]).filter(func(s): return s.get("approved",false)).map(func(s): return int(s.lead_minutes))
		promise=minute+(leads.min() if not leads.is_empty() else 0)
	options.append({"kind":"later_promise","minute":promise,"text":"Accept a later promise: minute %d." % promise})
	return options

## Units nobody has claimed: available, unexpired, including putaway still under way. Reserved kits are not free.
static func free_stock(ledger: Dictionary, key: String, minute: int) -> int:
	var total: int=0
	for record in ledger.lots:
		var state: String=record.next_state if record.state=="in_transit" else record.state
		if record.item==key and state=="available" and (int(record.expires_at)<0 or int(record.expires_at)>minute): total+=int(record.quantity)
	return total

## Free stock plus purchase lines still inside their delivery window; an overdue line is not confirmed supply.
static func net_position(ledger: Dictionary, key: String, minute: int) -> int:
	var position: int=free_stock(ledger,key,minute)
	for receipt in expected_receipts(ledger,key):
		if int(receipt.minute)>=minute: position+=int(receipt.quantity)
	return position

## Saves the manager's rule for one item. Returns "" or why nothing was saved.
static func set_reorder_rule(ledger: Dictionary, key: String, point, quantity) -> String:
	if not ledger.get("items",{}).has(key): return "Choose a stocked item."
	if not Units.whole(point,0,MAX_COUNT) or not Units.whole(quantity,1,MAX_COUNT): return "%s reorder needs a point and a quantity." % key
	var rule: Dictionary=ledger.items[key].get("reorder",{})
	rule.point=int(point)
	rule.quantity=int(quantity)
	ledger.items[key].reorder=rule
	return ""

## One model tick of every saved rule: returns a proposal line once per breach, and keeps this shift's
## stock-out minutes (no free stock) and stock value held for the shift report.
static func watch(ledger: Dictionary, minute: int, shift: int) -> Array[String]:
	var raised: Array[String]=[]
	for key in ledger.items:
		var rule: Dictionary=ledger.items[key].get("reorder",{})
		if rule.is_empty(): continue
		var stats: Dictionary=rule.get("stats",{})
		if stats.is_empty() or int(stats.shift)!=shift: stats={"shift":shift,"last":minute,"minutes":0,"stockout":0,"value_minutes":0}
		var passed: int=maxi(0,minute-int(stats.last))
		stats.last=minute
		stats.minutes=int(stats.minutes)+passed
		if free_stock(ledger,key,minute)==0: stats.stockout=int(stats.stockout)+passed
		stats.value_minutes=int(stats.value_minutes)+stock_value(ledger,key)*passed
		rule.stats=stats
		var due: Dictionary=reorder_due(ledger,key,minute)
		if not due.is_empty() and not rule.get("breached",false): raised.append(due.text)
		rule.breached=not due.is_empty()
	return raised

## Cash tied up in the units still on site, at the price on their purchase line, else the first approved supplier's.
static func stock_value(ledger: Dictionary, key: String) -> int:
	var usual: int=0
	for supplier in ledger.items[key].get("suppliers",[]):
		if supplier.get("approved",false):
			usual=int(supplier.unit_cost)
			break
	var total: int=0
	for record in ledger.lots:
		if record.item==key and record.state in ["available","reserved","in_transit","blocked","quarantined","expired"]:
			total+=int(record.quantity)*(int(ledger.orders[int(record.po)].unit_cost) if int(record.po)>=0 else usual)
	return total

## Reorder proposal when the net position falls below the reorder point.
static func reorder_due(ledger: Dictionary, key: String, minute: int) -> Dictionary:
	var item: Dictionary=ledger.items.get(key,{})
	var settings: Dictionary=item.get("reorder",{})
	if settings.is_empty(): return {}
	var position: int=net_position(ledger,key,minute)
	if position>=int(settings.point): return {}
	var primary: Array=item.get("suppliers",[]).filter(func(s): return s.get("approved",false))
	return {"item":key,"position":position,"point":int(settings.point),"quantity":int(settings.quantity),"supplier":primary[0].id if not primary.is_empty() else "",
		"text":"Reorder %d of %s: %d free and on order against a reorder point of %d." % [int(settings.quantity),key,position,int(settings.point)]}

## The lots a count of one key in one zone covers: free stock first, then reservations.
static func counted_rows(ledger: Dictionary, zone_id: String, key: String) -> Array:
	var rows: Array=ledger.lots.filter(func(record): return record.item==key and record.zone==zone_id and record.state in ["available","reserved","quarantined"] and int(record.quantity)>0)
	rows.sort_custom(func(a,b): return (a.state=="available" and b.state!="available") or (a.state==b.state and int(a.id)>int(b.id)))
	return rows

static func quantity_in(rows: Array) -> int:
	var total: int=0
	for record in rows: total+=int(record.quantity)
	return total

static func discrepancy(ledger: Dictionary, zone_id: String, key: String) -> Dictionary:
	for entry in ledger.get("discrepancies",[]):
		if entry.zone==zone_id and entry.item==key: return entry
	return {}

## Counts one key in one zone. A difference is recorded as an open discrepancy and no stock changes
## until it is closed (write_off, locate, or a recount that matches). Counting again is the recount.
static func cycle_count(ledger: Dictionary, zone_id: String, key: String, counted: int, minute: int) -> Dictionary:
	if zone(ledger,zone_id).is_empty() or not ledger.items.has(key) or counted<0 or counted>MAX_COUNT: return {"error":"Count a stocked item in a known zone."}
	var system: int=quantity_in(counted_rows(ledger,zone_id,key))
	var difference: int=counted-system
	if difference>0 and difference>free_space(ledger,zone_id,key): return {"error":"%s cannot hold %d more units: recount or move stock first." % [zone_id,difference]}
	if difference>0 and lots_full(ledger): return {"error":LOTS_FULL}
	ledger.discrepancies.erase(discrepancy(ledger,zone_id,key))
	if difference!=0: ledger.discrepancies.append({"zone":zone_id,"item":key,"system":system,"counted":counted,"minute":minute})
	return {"system":system,"counted":counted,"discrepancy":difference,
		"text":"Counted %d of %s in %s against %d recorded (%+d)." % [counted,key,zone_id,system,difference]}

## Recent movements of an item into, out of or within a zone, newest last.
static func zone_history(ledger: Dictionary, zone_id: String, key: String, limit: int=12) -> Array:
	var rows: Array=ledger.moves.filter(func(entry): return (entry.from==zone_id or entry.to==zone_id) and ledger.lots[int(entry.lot)].item==key)
	return rows.slice(maxi(0,rows.size()-limit))

## Looks for missing units in another zone. What is found goes back to the counted zone with no loss;
## the records already hold it there, so only the open count and the log change.
static func locate(ledger: Dictionary, zone_id: String, key: String, searched: String, found: int, minute: int) -> Dictionary:
	var open: Dictionary=discrepancy(ledger,zone_id,key)
	if open.is_empty(): return {"error":"No open discrepancy for that item and zone."}
	var missing: int=int(open.system)-int(open.counted)
	if missing<=0 or searched==zone_id or zone(ledger,searched).is_empty(): return {"error":"Look for missing units in another zone."}
	if found<0 or found>missing: return {"error":"Find 0–%d units." % missing}
	var lot_id: int=ledger.lots.filter(func(record): return record.item==key)[0].id
	log_move(ledger,"found" if found>0 else "searched",lot_id,found,searched,zone_id,minute)
	open.counted=int(open.counted)+found
	if found==missing: ledger.discrepancies.erase(open)
	return {"found":found,"missing":missing-found}

## Posts the difference with the manager's reason. A shortfall removes units from free stock first,
## then reservations, which marks the affected order short; a surplus becomes a new counted lot.
static func write_off(ledger: Dictionary, zone_id: String, key: String, reason: String, minute: int) -> Dictionary:
	var open: Dictionary=discrepancy(ledger,zone_id,key)
	if open.is_empty(): return {"error":"No open discrepancy for that item and zone."}
	if not Items.valid_name(reason): return {"error":"Choose a reason for the write-off."}
	var difference: int=int(open.counted)-int(open.system)
	var rows: Array=counted_rows(ledger,zone_id,key)
	if -difference>quantity_in(rows): return {"error":"Records for %s in %s changed since the count: recount first." % [key,zone_id]}
	if difference>0 and difference>free_space(ledger,zone_id,key): return {"error":"%s cannot hold %d more units: recount or move stock first." % [zone_id,difference]}
	if difference>0 and lots_full(ledger): return {"error":LOTS_FULL}
	var affected: Array=[]
	if difference<0:
		var missing: int=-difference
		for record in rows:
			var take: int=mini(missing,int(record.quantity))
			record.quantity=int(record.quantity)-take
			if record.state=="reserved":
				mark_short(ledger,int(record.reservation))
				var ref: String=ledger.reservations[int(record.reservation)].ref
				if ref not in affected: affected.append(ref)
			log_move(ledger,"count",int(record.id),-take,zone_id,zone_id,minute,reason)
			missing-=take
			if missing==0: break
		sources(ledger,key).count_loss+=-difference
	else:
		var found: Dictionary=new_lot(ledger,{"item":key,"quantity":difference,"state":"quarantined" if zone(ledger,zone_id).kind=="quarantine" else "available","zone":zone_id,"received_at":minute,"origin":"count"})
		sources(ledger,key).count_gain+=difference
		log_move(ledger,"count",int(found.id),difference,zone_id,zone_id,minute,reason)
	ledger.discrepancies.erase(open)
	return {"discrepancy":difference,"affected":affected}

# ---------------------------------------------------------------- supplier recall (MF-039)

const MAX_RECALLS=32
const MAX_NOTICES=32
const RECALL_TRIGGERS=["drill","supplier"]

static func recalled(ledger: Dictionary, record: Dictionary) -> bool:
	return ledger.get("recalls",[]).any(func(entry): return entry.supplier==record.supplier and entry.supplier_lot==record.supplier_lot)

static func recall_roots(ledger: Dictionary, supplier: String, supplier_lot: String) -> Array:
	return ledger.lots.filter(func(record): return record.origin in ["receipt","opening"] and record.supplier==supplier and record.supplier_lot==supplier_lot)

## Every lot the supplier lot reached: splits, products made from it and what came back.
static func affected_lots(ledger: Dictionary, supplier: String, supplier_lot: String) -> Array:
	var found: Dictionary={}
	for root in recall_roots(ledger,supplier,supplier_lot):
		for id in descendants(ledger,int(root.id)): found[int(id)]=true
	var ids: Array=found.keys()
	ids.sort()
	return ids

## Opens a recall with its reason and owner and holds every affected unit still on site; work in process keeps its
## place and cannot be finished. A drill leaves the supplier qualified; a supplier failure disqualifies it.
static func open_recall(ledger: Dictionary, supplier: String, supplier_lot: String, reason: String, owner: String, trigger: String, minute: int) -> Dictionary:
	if supplier_lot.is_empty() or recall_roots(ledger,supplier,supplier_lot).is_empty(): return {"error":"Choose a received supplier lot."}
	if reason.strip_edges().is_empty() or reason.length()>160 or not Items.valid_name(owner) or trigger not in RECALL_TRIGGERS: return {"error":"A recall needs a reason and an owner."}
	var book: Array=ledger.get("recalls",[])
	if book.any(func(entry): return entry.supplier==supplier and entry.supplier_lot==supplier_lot): return {"error":"Supplier lot %s is already recalled." % supplier_lot}
	if book.size()>=MAX_RECALLS: return {"error":"The recall log is full."}
	var record: Dictionary={"id":book.size(),"supplier":supplier,"supplier_lot":supplier_lot,"reason":reason.strip_edges(),"owner":owner,"trigger":trigger,"minute":minute}
	book.append(record)
	ledger.recalls=book
	for id in affected_lots(ledger,supplier,supplier_lot):
		var entry: Dictionary=ledger.lots[id]
		if int(entry.quantity)==0 or entry.state not in ["available","reserved","in_transit","finished"]: continue
		if int(entry.reservation)>=0:
			mark_short(ledger,int(entry.reservation))
			entry.reservation=-1
		# Stock on the way already counts against its destination, so it is held there.
		if entry.state=="in_transit": entry.zone=entry.to_zone
		for field in ["ready","to_zone","next_state"]: entry.erase(field)
		entry.state="blocked"
		entry.reason="Supplier recall."
		log_move(ledger,"recall",int(entry.id),int(entry.quantity),entry.zone,entry.zone,minute,reason)
	ledger.queue=ledger.queue.filter(func(entry): return lot(ledger,int(entry.lot)).state in ["available","reserved","finished"])
	if trigger=="supplier": set_qualified(ledger,supplier,false)
	return {"recall":record}

static func set_qualified(ledger: Dictionary, supplier: String, approved: bool) -> int:
	var changed: int=0
	for item in ledger.items.values():
		for entry in item.get("suppliers",[]):
			if entry.id==supplier and entry.approved!=approved:
				entry.approved=approved
				changed+=1
	return changed

## Restores a disqualified supplier, recording who checked what.
static func requalify(ledger: Dictionary, recall_id: int, by: String, evidence: String, minute: int) -> String:
	var book: Array=ledger.get("recalls",[])
	if recall_id<0 or recall_id>=book.size() or book[recall_id].trigger!="supplier" or book[recall_id].has("requalified"): return "Choose a recall that disqualified a supplier."
	if not Items.valid_name(by) or evidence.strip_edges().is_empty() or evidence.length()>160: return "Record who requalified the supplier and the evidence."
	book[recall_id].requalified={"by":by,"evidence":evidence.strip_edges(),"minute":minute}
	set_qualified(ledger,book[recall_id].supplier,true)
	return ""

## Where every recalled component is, counted in component units (inside products too), against what was received,
## and the unaffected units of the same items. A product made from mixed lots is held whole; its component split is pro rata.
static func recall_custody(ledger: Dictionary, recall: Dictionary) -> Dictionary:
	var roots: Array=recall_roots(ledger,recall.supplier,recall.supplier_lot)
	var items: Array=roots.map(func(record): return record.item)
	var ids: Array=affected_lots(ledger,recall.supplier,recall.supplier_lot)
	var out: Dictionary={"stock":0.0,"wip":0.0,"products":0.0,"external":0.0,"returned":0.0,"sent_back":0.0,"scrapped":0.0,"unaffected":0,"mixed":false,"expected":0.0}
	var factor: Dictionary={}
	var made: Dictionary={}
	var came_back: Dictionary={}
	for id in ids:
		var record: Dictionary=ledger.lots[id]
		var parent: int=int(record.parent)
		if factor.has(parent):
			factor[id]=factor[parent]
			made[id]=made.has(parent)
			came_back[id]=came_back.has(parent) and came_back[parent] or record.origin=="customer_return"
		elif record.origin=="produced":
			var used: float=0.0
			for input in record.inputs:
				if factor.has(int(input)): used+=factor[int(input)]*int(ledger.lots[int(input)].quantity)
				else: out.mixed=true
			factor[id]=used/maxi(1,family_units(ledger,id))
			made[id]=true
		else: factor[id]=1.0
		if not made.get(id,false): made.erase(id)
		var units: float=factor[id]*int(record.quantity)
		if not made.has(id) and not came_back.get(id,false): out.expected+=units
		if came_back.get(id,false):
			out.returned+=units
			out.external-=units
		elif record.state=="consumed": continue
		elif record.state=="shipped": out.external+=units
		elif record.state in ["wip","scrapped"]: out[record.state]+=units
		elif record.state=="returned": out.sent_back+=units
		elif made.has(id): out.products+=units
		else: out.stock+=units
	for record in ledger.lots:
		if record.item in items and record.origin!="customer_return" and int(record.id) not in ids: out.unaffected+=int(record.quantity)
	out.total=out.stock+out.wip+out.products+out.external+out.returned+out.sent_back+out.scrapped
	out.reconciled=absf(out.total-out.expected)<0.001
	return out

## The quantity of a produced lot before it was split; returns are not new output.
static func family_units(ledger: Dictionary, id: int) -> int:
	var total: int=int(ledger.lots[id].quantity)
	for record in ledger.lots:
		if int(record.parent)==id and record.origin!="customer_return": total+=family_units(ledger,int(record.id))
	return total

## What the customers of a recall were told (recall_notice.gd): ref -> [{minute, told, held, checked, failures}].
static func valid_notices(book, refs: int, now: int) -> bool:
	if not book is Dictionary: return false
	for ref in book:
		if not ref is String or not ref.is_valid_int() or str(ref.to_int())!=ref or ref.to_int()<0 or ref.to_int()>=refs: return false
		if not book[ref] is Array or book[ref].is_empty() or book[ref].size()>MAX_NOTICES: return false
		var before: int=0
		for entry in book[ref]:
			if not entry is Dictionary or not Units.whole(entry.get("minute"),before,now) or not entry.get("told") is bool or not entry.get("held") is bool: return false
			if not Units.whole(entry.get("checked"),0,MAX_COUNT) or not Units.whole(entry.get("failures"),0,int(entry.checked)): return false
			before=int(entry.minute)
	return true

static func recall_issue(book) -> String:
	if not book is Array or book.size()>MAX_RECALLS: return "The recall log is invalid."
	for index in book.size():
		var entry=book[index]
		if not entry is Dictionary or not Units.whole(entry.get("id"),index,index) or not Units.whole(entry.get("minute"),0,MAX_MINUTE) or entry.get("trigger") not in RECALL_TRIGGERS: return "A recall record is invalid."
		for field in ["supplier","supplier_lot","reason","owner"]:
			if not entry.get(field) is String: return "A recall record is invalid."
		if entry.has("requalified") and (not entry.requalified is Dictionary or not entry.requalified.get("by") is String or not entry.requalified.get("evidence") is String): return "A recall record is invalid."
		if entry.has("notices") and not valid_notices(entry.notices,MAX_LOTS,MAX_MINUTE): return "A recall record is invalid."
	return ""

# ---------------------------------------------------------------- tracing (MF-008)

## Forward from a suspect lot: every stock, WIP and shipped quantity it reached.
static func trace_forward(ledger: Dictionary, lot_id: int) -> Dictionary:
	var stock: Array=[]
	var wip: Array=[]
	var shipments: Array=[]
	var work_orders: Array=[]
	var by_state: Dictionary={}
	for id in descendants(ledger,lot_id):
		var record: Dictionary=ledger.lots[id]
		if int(record.quantity)==0: continue
		by_state[record.state]=int(by_state.get(record.state,0))+int(record.quantity)
		if int(record.work_order)>=0 and int(record.work_order) not in work_orders: work_orders.append(int(record.work_order))
		match record.state:
			"wip": wip.append(id)
			"shipped":
				if record.shipment not in shipments: shipments.append(record.shipment)
			"consumed": pass
			_: stock.append(id)
	return {"lots":descendants(ledger,lot_id),"stock":stock,"wip":wip,"work_orders":work_orders,"shipments":shipments,"by_state":by_state}

## Backward from any lot (a customer return, a finished lot): the material lots with their supplier
## lots and purchase lines, the work orders and routes, and the shipment.
static func trace_backward(ledger: Dictionary, lot_id: int) -> Dictionary:
	var materials: Array=[]
	var work_orders: Array=[]
	var routes: Array=[]
	var shipments: Array=[]
	var pending: Array=[lot_id]
	var seen: Dictionary={}
	while not pending.is_empty():
		var id: int=pending.pop_back()
		if seen.has(id): continue
		seen[id]=true
		var record: Dictionary=ledger.lots[id]
		if not record.shipment.is_empty() and record.shipment not in shipments: shipments.append(record.shipment)
		if int(record.work_order)>=0 and int(record.work_order) not in work_orders: work_orders.append(int(record.work_order))
		if not record.route.is_empty() and record.route not in routes: routes.append(record.route)
		if int(record.parent)>=0: pending.append(int(record.parent))
		for input in record.inputs: pending.append(int(input))
		if record.origin in ["receipt","opening"]:
			materials.append({"lot":id,"item":record.item,"supplier":record.supplier,"supplier_lot":record.supplier_lot,"po":int(record.po)})
	materials.sort_custom(func(a,b): return a.lot<b.lot)
	return {"materials":materials,"work_orders":work_orders,"routes":routes,"shipments":shipments}

# ---------------------------------------------------------------- reconciliation (HF-26)

## Quantity of a key in each state.
static func balances(ledger: Dictionary, key: String) -> Dictionary:
	var rows: Dictionary={}
	for state in STATES: rows[state]=0
	for record in ledger.lots:
		if record.item==key: rows[record.state]=int(rows[record.state])+int(record.quantity)
	return rows

## Every reason the ledger does not reconcile; empty when every unit is in exactly one state, every
## source is accounted for, reservations match their lots and stock sits in a zone that may hold it.
static func reconcile(ledger: Dictionary) -> Array:
	var issues: Array=[]
	var keys: Array=ledger.sources.keys()
	for record in ledger.lots:
		if record.item not in keys: keys.append(record.item)
	for key in keys:
		var source: Dictionary=ledger.sources.get(key,{})
		var expected: int=int(source.get("opening",0))+int(source.get("received",0))+int(source.get("produced",0))+int(source.get("customer_returned",0))+int(source.get("count_gain",0))-int(source.get("count_loss",0))
		var total: int=0
		for value in balances(ledger,key).values(): total+=int(value)
		if total!=expected: issues.append("%s: %d units in lots against %d from sources." % [key,total,expected])
	for reservation in ledger.reservations:
		if reservation.status=="open" and reserved_quantity(ledger,int(reservation.id))!=int(reservation.quantity):
			issues.append("Reservation %d holds %d of %d." % [int(reservation.id)+1,reserved_quantity(ledger,int(reservation.id)),int(reservation.quantity)])
	for record in ledger.lots:
		if record.state=="reserved" and (int(record.reservation)<0 or int(record.reservation)>=ledger.reservations.size()): issues.append("Lot %d is reserved for nothing." % (int(record.id)+1))
		if record.state in OFF_FLOOR or record.state=="in_transit" or int(record.quantity)==0: continue
		var place: Dictionary=zone(ledger,record.zone)
		if place.is_empty() or not zone_accepts(place,record.state) or not takes(place,record.item): issues.append("Lot %d (%s) is in %s." % [int(record.id)+1,record.state,record.zone])
	for row in zone_status(ledger):
		if int(row.used)>int(row.capacity): issues.append("%s holds %d of %d." % [row.id,int(row.used),int(row.capacity)])
	return issues

# ---------------------------------------------------------------- schema, scenarios and migration (ACC-166)

static func item_issue(key, record) -> String:
	if not valid_key(key) or not record is Dictionary: return "Ledger items are keyed ITEM@revision."
	if record.get("unit") not in Items.UNITS: return "%s needs a unit (%s)." % [key,", ".join(Items.UNITS)]
	var packs=record.get("packs",{})
	if not packs is Dictionary or packs.size()>4 or not packs.keys().all(func(k): return Items.valid_id(k) and k not in Items.UNITS) or not packs.values().all(func(v): return Units.whole(v,2,100000)):
		return "%s packs map a pack name to 2–100,000 base units." % key
	if record.has("family") and (not Items.valid_id(record.family) or "@" in record.family): return "%s family is a short name." % key
	if not Units.whole(record.get("unit_value",0),0,1000000000): return "%s unit value is whole currency units." % key
	if not record.get("inspect",false) is bool or not Units.whole(record.get("expiry_minutes",0),0,MAX_MINUTE): return "%s inspection is true/false and expiry is whole minutes." % key
	var reorder=record.get("reorder",{})
	if not reorder is Dictionary or (not reorder.is_empty() and (not Units.whole(reorder.get("point"),0,MAX_COUNT) or not Units.whole(reorder.get("quantity"),1,MAX_COUNT))): return "%s reorder needs a point and a quantity." % key
	if not reorder.get("breached",false) is bool: return "%s reorder breach mark is true or false." % key
	var stats=reorder.get("stats",{})
	if not stats is Dictionary or (not stats.is_empty() and not ["shift","last","minutes","stockout","value_minutes"].all(func(field): return Units.whole(stats.get(field),0,9007199254740991))):
		return "%s reorder shift totals are invalid." % key
	var suppliers=record.get("suppliers",[])
	if not suppliers is Array or suppliers.size()>8: return "%s lists at most 8 suppliers." % key
	for supplier in suppliers:
		if not supplier is Dictionary or not Items.valid_name(supplier.get("id")) or not Units.whole(supplier.get("lead_minutes"),0,MAX_MINUTE) or not Units.whole(supplier.get("unit_cost"),0,1000000) or not supplier.get("approved") is bool:
			return "%s suppliers need an id, lead time, unit cost and approval." % key
	return ""

static func zone_issue(record) -> String:
	if not record is Dictionary or not Items.valid_id(record.get("id")) or record.get("kind") not in ZONE_KINDS or not Units.whole(record.get("capacity"),1,MAX_COUNT):
		return "Zones need an id, a kind (%s) and a capacity." % ", ".join(ZONE_KINDS)
	var cell=record.get("cell")
	if not cell is Array or cell.size()!=2 or not Units.whole(cell[0],0,255) or not Units.whole(cell[1],0,255): return "Zone %s needs a floor cell [x, y]." % record.id
	var items=record.get("items",[])
	if not items is Array or items.size()>32 or not items.all(func(key): return valid_key(key)): return "Zone %s takes a list of stock keys." % record.id
	if not record.get("parent","") is String: return "Zone %s parent must be a zone id." % record.id
	return ""

## Empty, or the first reason a ledger is malformed or does not reconcile. Used by saves and scenarios.
static func ledger_issue(ledger) -> String:
	if not ledger is Dictionary: return "The inventory ledger must be an object."
	for key in ledger:
		if key not in empty_ledger() and key not in ["recalls","tracking"]: return "Unknown inventory ledger field %s." % key
	var recall_problem: String=recall_issue(ledger.get("recalls",[]))
	if not recall_problem.is_empty(): return recall_problem
	for key in ["substitutions","zones","lots","orders","reservations","queue","moves"]:
		if not ledger.get(key) is Array: return "Inventory %s must be a list." % key
	if not ledger.get("items") is Dictionary or not ledger.get("sources") is Dictionary or not Units.whole(ledger.get("minutes_per_tile"),1,60): return "Inventory items, sources and travel rate are required."
	if ledger.items.size()>256 or ledger.lots.size()>MAX_LOTS or ledger.zones.size()>32 or ledger.orders.size()>256 or ledger.moves.size()>MAX_LOTS*4: return "The inventory ledger is too large."
	for key in ledger.items:
		var problem: String=item_issue(key,ledger.items[key])
		if not problem.is_empty(): return problem
	var fulfilment_problem: String=fulfilment_issue(ledger)
	if not fulfilment_problem.is_empty(): return fulfilment_problem
	for entry in ledger.substitutions:
		if not entry is Dictionary or not ledger.items.has(entry.get("for","")) or not ledger.items.has(entry.get("use","")) or entry.for==entry.use or not Items.valid_name(entry.get("approved_by")):
			return "Substitutions name two stocked revisions and who approved them."
	var zone_ids: Array=[]
	for record in ledger.zones:
		var problem: String=zone_issue(record)
		if not problem.is_empty(): return problem
		if record.id in zone_ids: return "Zone %s is listed twice." % record.id
		zone_ids.append(record.id)
	for record in ledger.zones:
		var seen: Array=[record.id]
		var above: String=record.get("parent","")
		while not above.is_empty():
			if above not in zone_ids or above in seen: return "Zone %s sits in an unknown zone or a loop." % record.id
			seen.append(above)
			above=zone(ledger,above).get("parent","")
	for key in ledger.sources:
		var source=ledger.sources[key]
		if not ledger.items.has(key) or not source is Dictionary or source.size()!=6: return "Inventory sources are kept per stocked item."
		for field in ["opening","received","produced","customer_returned","count_gain","count_loss"]:
			if not Units.whole(source.get(field),0,MAX_COUNT): return "%s source %s is invalid." % [key,field]
	for index in ledger.orders.size():
		var line=ledger.orders[index]
		if not line is Dictionary or not Units.whole(line.get("id"),index,index) or not order_spec_issue(ledger,line).is_empty() or line.get("status") not in PO_STATES: return "Purchase line %d is invalid." % (index+1)
		for field in ["received","returned","credit"]:
			if not Units.whole(line.get(field),0,MAX_COUNT*1000): return "Purchase line %d %s is invalid." % [index+1,field]
		if not line.get("receipts") is Array or not line.receipts.all(func(id): return Units.whole(id,0,ledger.lots.size()-1)) or not line.get("flags") is Array: return "Purchase line %d receipts are invalid." % (index+1)
	for index in ledger.lots.size():
		var problem: String=lot_issue(ledger,index,zone_ids)
		if not problem.is_empty(): return problem
	for index in ledger.reservations.size():
		var reservation=ledger.reservations[index]
		if not reservation is Dictionary or not Units.whole(reservation.get("id"),index,index) or not ledger.items.has(reservation.get("item","")) or not ledger.items.has(reservation.get("requirement","")) \
			or not Units.whole(reservation.get("quantity"),1,MAX_COUNT) or reservation.get("status") not in RESERVATION_STATES or not reservation.get("ref") is String or not reservation.get("lots") is Array:
			return "Reservation %d is invalid." % (index+1)
		if not fill_issue(ledger,reservation.requirement,reservation.item).is_empty(): return "Reservation %d uses an unapproved revision." % (index+1)
	for entry in ledger.queue:
		if not entry is Dictionary or not Units.whole(entry.get("lot"),0,ledger.lots.size()-1) or not Units.whole(entry.get("quantity"),1,MAX_COUNT) or entry.get("to_zone") not in zone_ids \
			or entry.get("kind") not in MOVE_KINDS or not Units.whole(entry.get("since"),0,MAX_MINUTE): return "A queued move is invalid."
	for entry in ledger.moves:
		if not entry is Dictionary or not entry.get("kind") is String or not Units.whole(entry.get("lot"),0,ledger.lots.size()-1) or not Units.whole(entry.get("minute"),0,MAX_MINUTE): return "A movement record is invalid."
	var open=ledger.get("discrepancies",[])
	if not open is Array or open.size()>MAX_LOTS: return "Inventory discrepancies must be a list."
	var counted_pairs: Dictionary={}
	for entry in open:
		if not entry is Dictionary or entry.get("zone") not in zone_ids or not ledger.items.has(entry.get("item","")) or not Units.whole(entry.get("system"),0,MAX_COUNT) \
			or not Units.whole(entry.get("counted"),0,MAX_COUNT) or int(entry.system)==int(entry.counted) or not Units.whole(entry.get("minute"),0,MAX_MINUTE) or counted_pairs.has([entry.zone,entry.item]):
			return "An open discrepancy is invalid."
		counted_pairs[[entry.zone,entry.item]]=true
	var wave_problem: String=wave_issue(ledger)
	if not wave_problem.is_empty(): return wave_problem
	var issues: Array=reconcile(ledger)
	return "" if issues.is_empty() else "Inventory does not reconcile: "+issues[0]

static func lot_issue(ledger: Dictionary, index: int, zone_ids: Array) -> String:
	var record=ledger.lots[index]
	var label: String="Lot %d" % (index+1)
	if not record is Dictionary or not Units.whole(record.get("id"),index,index) or not ledger.items.has(record.get("item","")) or record.get("state") not in STATES or record.get("origin") not in ORIGINS:
		return "%s needs an id, a stocked item, a state and an origin." % label
	if not Units.whole(record.get("quantity"),0,MAX_COUNT) or not Units.whole(record.get("received_at"),0,MAX_MINUTE) or not Units.whole(record.get("expires_at"),-1,MAX_MINUTE): return "%s quantity or times are invalid." % label
	for field in ["zone","supplier","supplier_lot","route","shipment"]:
		if not record.get(field) is String: return "%s %s is invalid." % [label,field]
	if not Units.whole(record.get("parent"),-1,index-1) or not Units.whole(record.get("po"),-1,ledger.orders.size()-1) or not Units.whole(record.get("work_order"),-1,100000) or not Units.whole(record.get("reservation"),-1,ledger.reservations.size()-1):
		return "%s links are invalid." % label
	if (record.origin=="split" or record.origin=="customer_return")!=(int(record.parent)>=0): return "%s parent does not match its origin." % label
	if not record.get("inputs") is Array or not record.inputs.all(func(id): return Units.whole(id,0,index-1)) or (record.origin=="produced")!=(not record.inputs.is_empty()): return "%s inputs are invalid." % label
	if record.origin=="receipt" and (int(record.po)<0 or index not in ledger.orders[int(record.po)].receipts.map(func(id): return int(id))): return "%s is not on its purchase line." % label
	var transit: bool=record.state=="in_transit"
	if transit!=record.has("ready") or transit!=record.has("to_zone") or transit!=record.has("next_state"): return "%s transit fields do not match its state." % label
	if transit and (not Units.whole(record.ready,0,MAX_MINUTE) or record.to_zone not in zone_ids or record.next_state not in ["available","reserved","finished"]): return "%s transit is invalid." % label
	if record.state in ["reserved"] or (transit and record.next_state=="reserved"):
		if int(record.reservation)<0: return "%s is reserved without a reservation." % label
	if record.state=="shipped" and not Items.valid_id(record.shipment): return "%s is shipped without a shipment." % label
	if record.has("order") and not Units.whole(record.order,0,100000): return "%s order link is invalid." % label
	if record.has("replaces") and (record.state!="shipped" or not Units.whole(record.replaces,0,ledger.lots.size()-1) or int(record.replaces)==index): return "%s replacement link is invalid." % label
	if record.has("load") and (not record.load is String or record.state not in ["finished","shipped","blocked"]): return "%s load link is invalid." % label
	if record.has("reason") and not record.reason is String: return "%s reason is invalid." % label
	if record.has("waiting_hold") and (record.state!="blocked" or not record.get("reason") is String): return "%s waiting hold is invalid." % label
	return ""

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	return ledger_issue(state[KEY]).is_empty()

## Scenario input: items, substitutions, zones, purchase lines and opening stock (no live movements).
static func configure(model, data) -> String:
	if not data is Dictionary: return "Inventory ledger must be an object."
	for key in data:
		if key not in ["items","substitutions","zones","orders","opening","minutes_per_tile","wave","fulfilment"]: return "Authored inventory contains items, substitutions, zones, orders, opening stock and minutes_per_tile."
	var ledger: Dictionary=empty_ledger()
	if data.has("items"):
		if not data.items is Dictionary: return "Inventory items must be an object."
		ledger.items=data.items.duplicate(true)
	for key in ["substitutions","zones"]:
		if data.has(key):
			if not data[key] is Array: return "Inventory %s must be a list." % key
			ledger[key]=data[key].duplicate(true)
	ledger.minutes_per_tile=data.get("minutes_per_tile",1)
	ledger.wave=data.wave.duplicate(true) if data.get("wave") is Dictionary else {}
	if data.has("fulfilment"): ledger.fulfilment=data.fulfilment.duplicate(true) if data.fulfilment is Dictionary else data.fulfilment
	var problem: String=ledger_issue(ledger)
	if not problem.is_empty(): return "Inventory ledger: "+problem
	for spec in data.get("orders",[]):
		var result: Dictionary=add_order(ledger,spec if spec is Dictionary else {})
		if result.has("error"): return "Inventory ledger: "+result.error
	var opening=data.get("opening",[])
	if not opening is Array: return "Opening stock must be a list."
	for spec in opening:
		if not spec is Dictionary or not ledger.items.has(spec.get("item","")) or not Units.whole(spec.get("quantity"),1,MAX_COUNT) or zone(ledger,str(spec.get("zone",""))).is_empty() \
			or not Units.whole(spec.get("expires_at",-1),-1,MAX_MINUTE) or not str(spec.get("supplier_lot","")).length()<=40:
			return "Inventory ledger: opening stock needs a stocked item, a quantity and a zone."
		var state: String="quarantined" if zone(ledger,spec.zone).kind=="quarantine" else "available"
		new_lot(ledger,{"item":spec.item,"quantity":int(spec.quantity),"state":state,"zone":spec.zone,"expires_at":int(spec.get("expires_at",-1)),"supplier":str(spec.get("supplier","")),"supplier_lot":str(spec.get("supplier_lot","")),"origin":"opening"})
		sources(ledger,spec.item).opening+=int(spec.quantity)
	problem=ledger_issue(ledger)
	if not problem.is_empty(): return "Inventory ledger: "+problem
	model.s[KEY]=ledger
	return ""

## Save migration: a ledger written before a field existed gains its default. Idempotent; saves
## without a ledger are unchanged.
static func migrate(state) -> void:
	if not state is Dictionary or not state.get(KEY) is Dictionary: return
	var ledger: Dictionary=state[KEY]
	var defaults: Dictionary=empty_ledger()
	for key in defaults:
		if not ledger.has(key): ledger[key]=defaults[key]
	for record in ledger.lots if ledger.lots is Array else []:
		if not record is Dictionary: continue
		for field in [["expires_at",-1],["supplier",""],["supplier_lot",""],["po",-1],["parent",-1],["inputs",[]],["work_order",-1],["route",""],["shipment",""],["reservation",-1]]:
			if not record.has(field[0]): record[field[0]]=field[1].duplicate() if field[1] is Array else field[1]

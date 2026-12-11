extends RefCounted
## Material-handling fleet, dock doors and trucks. State lives under s.fleet and is JSON-safe.
## Units come from the workplace catalogue handling section (hand cart, pallet jack, electric pallet
## truck, counterbalance forklift, reach truck, order picker, tugger). They carry pallets between
## receiving, warehouse racks, machine service tiles, dispatch and dock doors one tile at a time,
## obey aisle widths and one-way rules, keep powered vehicles off pedestrian walkways (except at
## marked crossings) and, when vehicle lanes are marked, on those lanes. Licensed units need an
## operator holding a forklift licence. Trucks occupy a dock door while their pallets are moved.

const Terrain=preload("res://game/sim/planner_terrain.gd")
const Equipment=preload("res://game/sim/equipment_profiles.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Zones=preload("res://game/sim/planner_zones.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Units=preload("res://game/sim/units.gd")
const SectorFloor=preload("res://game/sim/environment_pack.gd")
const LICENCES=["forklift","crane"]
const DRIVEN_KINDS=["cart","vehicle"]
const HAND_CART="h00"
## Loads longer than this need a pallet-handling unit even when light enough for a hand cart.
const HAND_CART_CM=120
const DEFAULT_LIFT={"h00":0.0,"h01":0.2,"h02":0.2}
const DUTY="Vehicle duty"
const DIRECTIONS=["in","out","both"]
const ENDPOINTS=["receiving","dispatch","rack","station","door"]
const MOVE_STATUS=["Queued","To pickup","Carrying","Done"]
const TRUCK_PHASES=["Scheduled","Yard","At door","Departed"]
const CLAIMANTS=["receiving","shipping"]
const MAX_UNITS=12
const MAX_DOCKS=8
const MAX_TRUCKS=32
const MAX_PALLETS=26
const MAX_MOVES=256
const KEEP_DONE=48
const MAX_KG=40000
const MAX_CM=2000
const MAX_LIFT=20.0
const DEFAULT_UNIT_KG=60
const PALLET_CM=120
## Minutes before a carrier pickup that a vehicle is sent to stand at an outbound door.
const OUTBOUND_LEAD=15
const STEPS=[Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]


# --- Catalogue rows ------------------------------------------------------------------------------

static func row(type: String) -> Dictionary:
	for entry in Catalogue.data().get("handling",[]):
		if entry.get("id")==type and entry.get("kind") in DRIVEN_KINDS: return entry
	return {}

static func driven_types() -> Array:
	return Catalogue.data().get("handling",[]).filter(func(entry): return entry.get("kind") in DRIVEN_KINDS).map(func(entry): return entry.id)

static func lift_m(entry: Dictionary) -> float:
	return float(entry.get("lift_m",DEFAULT_LIFT.get(entry.get("id",""),0.0)))

static func hand_cart_kg() -> int:
	return int(row(HAND_CART).get("capacity_kg",150))

static func powered(entry: Dictionary) -> bool:
	return entry.get("kind")=="vehicle" or entry.get("licence",false)

static func needs_vehicle(kg: int, cm: int) -> bool:
	return kg>hand_cart_kg() or cm>HAND_CART_CM

static func suitability(entry: Dictionary, kg: int, cm: int, lift: float) -> String:
	if entry.is_empty(): return "Unknown handling unit."
	if entry.id==HAND_CART and needs_vehicle(kg,cm):
		return "A hand cart is limited to %d kg and %d cm; this load needs a pallet truck or forklift." % [hand_cart_kg(),HAND_CART_CM]
	if kg>int(entry.capacity_kg): return "%s is rated for %d kg; the load is %d kg." % [entry.name,int(entry.capacity_kg),kg]
	if lift>lift_m(entry)+0.001: return "%s lifts %.1f m; the rack level is %.1f m." % [entry.name,lift_m(entry),lift]
	return ""


# --- Workers and licences ------------------------------------------------------------------------

static func licensed(worker: Dictionary, entry: Dictionary) -> bool:
	if not entry.get("licence",false): return true
	var needed: String="crane" if entry.get("kind")=="crane" else "forklift"
	return needed in worker.get("licences",[])

static func grant_licence(model, index: int, licence: String) -> String:
	if index<0 or index>=model.s.workers.size(): return "Choose a worker."
	if licence not in LICENCES: return "Licences are forklift or crane."
	var worker: Dictionary=model.s.workers[index]
	var held: Array=worker.get("licences",[])
	if licence in held: return "%s already holds a %s licence." % [worker.name,licence]
	held.append(licence)
	worker.licences=held
	model.log_event("%s was certified to operate %s equipment." % [worker.name,licence])
	return ""

static func valid_licences(workers: Array) -> bool:
	for worker in workers:
		if not worker is Dictionary or not worker.has("licences"): continue
		var held=worker.licences
		if not held is Array or held.size()>LICENCES.size(): return false
		var seen: Dictionary={}
		for licence in held:
			if not licence is String or licence not in LICENCES or seen.has(licence): return false
			seen[licence]=true
	return true

static func operator_free(model, worker: Dictionary) -> bool:
	return (not model.routed_worker_reserved(worker) and worker.job<0 and worker.task=="Available" and worker.training==0 and model.within_worker_calendar(worker)
		and not model.calendar_break_active(worker) and worker.get("break_until",0)<=model.s.minute
		and worker.get("trial_absence_until",0)<=model.s.minute and worker.get("practice_learner",-1)<0
		and not model.Practice.is_active(worker) and not model.worker_incident_active(worker))

static func operator_holds(model, worker: Dictionary) -> bool:
	return (worker.job<0 and worker.task==DUTY and worker.training==0 and model.within_worker_calendar(worker)
		and not model.calendar_break_active(worker) and worker.get("break_until",0)<=model.s.minute
		and worker.get("trial_absence_until",0)<=model.s.minute and not model.worker_incident_active(worker))


# --- Configuration -------------------------------------------------------------------------------

static func number(value, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value>=low and value<=high

static func label(value, limit: int=40) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length()<=limit and not "\n" in value and not "\r" in value

static func point(value, size: int) -> bool:
	return value is Array and value.size()==2 and Units.whole(value[0],0,size-1) and Units.whole(value[1],0,size-1)

static func open_tile(model, cell: Vector2i) -> bool:
	return model.floor_has(cell) and not model.blocked(cell)

static func configure(model, spec) -> String:
	if not spec is Dictionary: return "Fleet needs units and dock doors."
	if model.s.get("equipment",{}).get("units",[]).any(func(unit): return int(unit.get("fleet",-1))>=0): return "Disconnect equipment operating records before replacing the fleet."
	var units=spec.get("units",[])
	var docks=spec.get("docks",[])
	var trucks=spec.get("trucks",[])
	if not units is Array or units.is_empty() or units.size()>MAX_UNITS: return "Fleet needs 1 to %d handling units." % MAX_UNITS
	if not docks is Array or docks.size()>MAX_DOCKS: return "Use at most %d dock doors." % MAX_DOCKS
	if not trucks is Array or trucks.size()>MAX_TRUCKS: return "Schedule at most %d trucks." % MAX_TRUCKS
	if not number(spec.get("unit_kg",DEFAULT_UNIT_KG),1,2000) or float(spec.get("unit_kg",DEFAULT_UNIT_KG))!=floor(float(spec.get("unit_kg",DEFAULT_UNIT_KG))):
		return "Material unit weight must be 1 to 2000 kg."
	var fleet: Dictionary={"units":[],"docks":[],"trucks":[],"moves":[],"next_move":0,
		"unit_kg":int(spec.get("unit_kg",DEFAULT_UNIT_KG)),"walkways":[],"crossings":[],"lanes":[],"rack_heights_m":[]}
	var used: Dictionary={}
	for unit in units:
		if not unit is Dictionary: return "Each unit needs a catalogue type and a floor tile."
		var entry: Dictionary=row(str(unit.get("type","")))
		if entry.is_empty(): return "Fleet units must be catalogue carts or vehicles: %s." % ", ".join(driven_types())
		if not point(unit.get("cell"),model.MAX_SITE_SIZE) or not open_tile(model,model.cell_vec(unit.cell)): return "%s must park on an open floor tile." % entry.name
		var cell: Vector2i=model.cell_vec(unit.cell)
		if used.has(cell): return "Park each unit on its own tile."
		used[cell]=true
		var title=unit.get("name","%s %d" % [entry.name,fleet.units.size()+1])
		if not label(title): return "Unit names need 1 to 40 characters."
		fleet.units.append({"type":entry.id,"name":title.strip_edges(),"cell":[cell.x,cell.y],"heading":[1,0],
			"operator":-1,"move":-1,"progress":0,"worked":0,"waits":0,"home":[cell.x,cell.y]})
	var door_cells: Dictionary={}
	for dock in docks:
		if not dock is Dictionary or dock.get("direction") not in DIRECTIONS: return "Dock doors need in, out or both."
		if not point(dock.get("cell"),model.MAX_SITE_SIZE) or not open_tile(model,model.cell_vec(dock.cell)): return "Dock doors must be on open floor tiles."
		var cell: Vector2i=model.cell_vec(dock.cell)
		if door_cells.has(cell): return "Each dock door needs its own tile."
		# A pallet move from a door to the tile it stands on cannot be scheduled, so the truck would leave unloaded.
		if (dock.direction!="out" and cell==model.receiving_cell()) or (dock.direction!="in" and cell==model.dispatch_cell()):
			return "Dock doors need their own tile, apart from the receiving and dispatch tiles they serve."
		door_cells[cell]=true
		var title=dock.get("name","Door %d" % (fleet.docks.size()+1))
		if not label(title): return "Door names need 1 to 40 characters."
		fleet.docks.append({"name":title.strip_edges(),"cell":[cell.x,cell.y],"direction":dock.direction,"occupant":"","claimed":-1})
	for key in ["walkways","crossings","lanes"]:
		var tiles=spec.get(key,[])
		if not tiles is Array or tiles.size()>model.MAX_SITE_SIZE*model.MAX_SITE_SIZE: return "%s must be a list of tiles." % key.capitalize()
		for tile in tiles:
			if not point(tile,model.MAX_SITE_SIZE) or not model.floor_has(model.cell_vec(tile)): return "%s tiles must be on the factory floor." % key.capitalize()
			var normal=[int(tile[0]),int(tile[1])]
			if normal in fleet[key]: return "%s lists a tile twice." % key.capitalize()
			fleet[key].append(normal)
	for tile in fleet.crossings:
		if tile not in fleet.walkways: return "Crossings must be marked on a pedestrian walkway."
	var heights=spec.get("rack_heights_m",[])
	if not heights is Array or heights.size()>8: return "Give at most one rack height per warehouse location."
	for height in heights:
		if not number(height,0.0,MAX_LIFT): return "Rack heights must be 0 to %d m." % int(MAX_LIFT)
		fleet.rack_heights_m.append(float(height))
	for truck in trucks:
		if not truck is Dictionary or truck.get("direction") not in ["in","out"]: return "Trucks need an in or out direction."
		if not Units.whole(truck.get("arrival"),model.s.minute+1,2147483647): return "Truck arrivals must be after minute %d." % model.s.minute
		if not Units.whole(truck.get("pallet_width_cm",0),0,MAX_CM) or not Units.whole(truck.get("pallets"),1,MAX_PALLETS) or not Units.whole(truck.get("pallet_kg"),1,MAX_KG) or not Units.whole(truck.get("pallet_cm",PALLET_CM),1,MAX_CM):
			return "Trucks carry 1 to %d pallets with a weight and length." % MAX_PALLETS
		if not fleet.docks.any(func(dock): return dock.direction in [truck.direction,"both"]): return "No %sbound dock door for this truck." % truck.direction
		var reasons: Array=fleet.units.map(func(unit): return suitability(row(unit.type),int(truck.pallet_kg),int(truck.get("pallet_cm",PALLET_CM)),0.0))
		if not reasons.has(""): return "No unit in the fleet can move a %d kg pallet: %s" % [int(truck.pallet_kg),reasons[0]]
		var carrier=truck.get("carrier","Carrier")
		if not label(carrier): return "Carrier names need 1 to 40 characters."
		fleet.trucks.append({"id":fleet.trucks.size(),"direction":truck.direction,"arrival":int(truck.arrival),"pallets":int(truck.pallets),
			"pallet_width_cm":int(truck.get("pallet_width_cm",0)),"pallet_kg":int(truck.pallet_kg),"pallet_cm":int(truck.get("pallet_cm",PALLET_CM)),"carrier":carrier.strip_edges(),
			"phase":"Scheduled","door":-1,"handled":0})
	if spec.has("reserve_endpoints"):
		if not spec.reserve_endpoints is bool: return "reserve_endpoints must be true or false."
		if spec.reserve_endpoints: fleet.reserve_endpoints=true
	model.s.fleet=fleet
	return ""

static func request_move(model, from: Dictionary, to: Dictionary, kg: int, cm: int=PALLET_CM, truck: int=-1, width_cm: int=0) -> String:
	if not model.s.has("fleet"): return "Configure a handling fleet first."
	var fleet: Dictionary=model.s.fleet
	if not valid_endpoint(model.s,from) or not valid_endpoint(model.s,to): return "Choose receiving, dispatch, a rack, a machine or a dock door."
	if endpoint_cell(model,from)==endpoint_cell(model,to): return "Pickup and drop-off are the same tile."
	if not Units.whole(kg,1,MAX_KG) or not Units.whole(cm,1,MAX_CM): return "Loads need 1 to %d kg and 1 to %d cm." % [MAX_KG,MAX_CM]
	if not Units.whole(width_cm,0,MAX_CM): return "Invalid pallet width."
	if fleet.moves.size()>=MAX_MOVES: return "The move queue is full."
	var lift: float=maxf(endpoint_lift(fleet,from),endpoint_lift(fleet,to))
	var reasons: Array=fleet.units.map(func(unit): return suitability(row(unit.type),kg,cm,lift))
	if not reasons.has(""): return reasons[0]
	fleet.moves.append({"id":int(fleet.next_move),"from":{"kind":from.kind,"index":int(from.get("index",-1))},
		"to":{"kind":to.kind,"index":int(to.get("index",-1))},"kg":kg,"cm":cm,"lift_m":lift,"status":"Queued",
		"unit":-1,"truck":truck,"created":int(model.s.minute),"finished":-1})
	if width_cm>0: fleet.moves.back().width_cm=width_cm
	fleet.next_move=int(fleet.next_move)+1
	return ""

static func valid_endpoint(state: Dictionary, endpoint) -> bool:
	if not endpoint is Dictionary or endpoint.get("kind") not in ENDPOINTS: return false
	var index=endpoint.get("index",-1)
	match endpoint.kind:
		"receiving","dispatch": return Units.whole(index,-1,-1)
		"rack": return Units.whole(index,0,state.get("supply",{}).get("warehouse",{}).get("locations",[]).size()-1)
		"station": return Units.whole(index,0,state.get("stations",[]).size()-1)
		"door": return Units.whole(index,0,state.get("fleet",{}).get("docks",[]).size()-1)
	return false

static func endpoint_cell(model, endpoint: Dictionary) -> Vector2i:
	var index: int=int(endpoint.get("index",-1))
	match endpoint.kind:
		"receiving": return model.receiving_cell()
		"dispatch": return model.dispatch_cell()
		"rack": return model.warehouse_location_cell(index)
		"station": return model.service_cell(index)
		"door": return model.cell_vec(model.s.fleet.docks[index].cell)
	return Vector2i(-1,-1)

static func endpoint_lift(fleet: Dictionary, endpoint: Dictionary) -> float:
	if endpoint.kind!="rack": return 0.0
	var heights: Array=fleet.get("rack_heights_m",[])
	var index: int=int(endpoint.index)
	return float(heights[index]) if index<heights.size() else 0.0

static func endpoint_name(model, endpoint: Dictionary) -> String:
	var index: int=int(endpoint.get("index",-1))
	match endpoint.kind:
		"receiving": return "receiving"
		"dispatch": return "dispatch"
		"rack": return model.warehouse_location_name(index)
		"station": return model.station_name(model.s.stations[index])
		"door": return model.s.fleet.docks[index].name
	return "?"


# --- Routing -------------------------------------------------------------------------------------

static func tile_cm(model) -> int:
	var site: Dictionary=model.s.get("site",{})
	return int(site.get("tile_cm",roundi(float(Catalogue.data().get("tile_m",2.0))*100.0)))

## Clear aisle width per marked aisle tile: lanes from the aisle rule multiplied by the tile pitch.
## Reads the site as stored, like Zones.direction_map: zones are validated on load and on every edit.
static func aisle_widths(model) -> Dictionary:
	var site: Dictionary=model.s.get("site",{})
	var widths: Dictionary={}
	var pitch: int=tile_cm(model)
	for tile in site.get("zones",{}).get("aisle",[]): widths[Vector2i(int(tile[0]),int(tile[1]))]=pitch
	for rule in site.get("aisle_rules",[]): widths[Vector2i(int(rule.tile[0]),int(rule.tile[1]))]=pitch*int(rule.width)
	return widths

static func tile_set(points: Array) -> Dictionary:
	var result: Dictionary={}
	for tile in points: result[Vector2i(int(tile[0]),int(tile[1]))]=true
	return result

## Static obstacles and floor rules, computed once per minute.
static func floor_rules(model) -> Dictionary:
	var obstacles: Dictionary=model.belt_occupancy().duplicate()
	for station in model.s.stations:
		for tile in model.station_cells(station): obstacles[tile]=true
	for tile in model.SafetyIncidents.restricted_tiles(model.s): obstacles[tile]=true
	for tile in Placement.obstacles(model.s): obstacles[tile]=true
	var fleet: Dictionary=model.s.fleet
	return {"room_edges":model.room_edges(),"door_width":tile_cm(model),"obstacles":obstacles,"aisles":aisle_widths(model),"directions":Zones.direction_map(model.s.get("site",{})),
		"terrain":Terrain.tiles(model.s.get("site",{})),"walkways":tile_set(fleet.walkways),"crossings":tile_set(fleet.crossings),"lanes":tile_set(fleet.lanes)}

static func passable(model, rules: Dictionary, entry: Dictionary, from: Vector2i, to: Vector2i, ends: Dictionary) -> bool:
	if not model.floor_has(to) or rules.obstacles.has(to): return false
	if not Terrain.step_reason(model.s.get("site",{}),rules.get("terrain",{}),entry,from,to).is_empty(): return false
	if not rules.directions.is_empty() and not Zones.allows_step(rules.directions,from,to): return false
	if rules.aisles.has(to) and int(entry.get("width_cm",0))>int(rules.aisles[to]): return false
	var edges: Dictionary=rules.get("room_edges",{})
	if edges.has(from+to) and (not edges[from+to] or int(entry.get("width_cm",0))>int(rules.door_width)): return false
	if ends.has(to): return true
	if powered(entry) and rules.walkways.has(to) and not rules.crossings.has(to): return false
	if entry.get("kind")=="vehicle" and not rules.lanes.is_empty() and not rules.lanes.has(to) and not rules.crossings.has(to): return false
	return true

## Breadth-first route for one unit type; returns tiles after start, ending at goal. Empty when unreachable.
static func route(model, rules: Dictionary, entry: Dictionary, start: Vector2i, goal: Vector2i, avoid: Dictionary={}) -> Array:
	if start==goal: return []
	var ends: Dictionary={start:true,goal:true}
	var previous: Dictionary={start:start}
	var queue: Array[Vector2i]=[start]
	var cursor: int=0
	while cursor<queue.size():
		var here: Vector2i=queue[cursor]
		cursor+=1
		for step in STEPS:
			var next: Vector2i=here+step
			if previous.has(next) or (avoid.has(next) and next!=goal) or not passable(model,rules,entry,here,next,ends): continue
			previous[next]=here
			if next==goal:
				var path: Array=[]
				var back: Vector2i=next
				while back!=start:
					path.push_front(back)
					back=previous[back]
				return path
			queue.append(next)
	return []

# --- Dock doors (integration with receiving and shipping) ----------------------------------------

static func door_for(model, direction: String, claimant: String, near: Vector2i) -> int:
	var docks: Array=model.s.fleet.docks
	for index in docks.size():
		if docks[index].occupant==claimant: return index
	var best: int=-1
	var distance: int=2147483647
	for index in docks.size():
		var dock: Dictionary=docks[index]
		if dock.occupant!="" or dock.direction not in [direction,"both"]: continue
		var gap: int=absi(int(dock.cell[0])-near.x)+absi(int(dock.cell[1])-near.y)
		if gap<distance:
			distance=gap
			best=index
	return best

## Called by receiving and shipping before a load crosses a dock. Without a fleet this always allows
## the existing behaviour. With a fleet the load needs a free dock door, and a load over the hand-cart
## limit needs a suitable unit with an operator standing at that door.
static func dock_handling(model, direction: String, kg: int, cm: int, claimant: String) -> bool:
	if not model.s.has("fleet"): return true
	var fleet: Dictionary=model.s.fleet
	if fleet.docks.is_empty(): return true
	var near: Vector2i=model.receiving_cell() if direction=="in" else model.dispatch_cell()
	var door: int=door_for(model,direction,claimant,near)
	if door<0: return false
	var dock: Dictionary=fleet.docks[door]
	if dock.occupant!=claimant: model.log_event("%s door assigned to %s." % [dock.name,"inbound unloading" if direction=="in" else "outbound loading"])
	dock.occupant=claimant
	dock.claimed=int(model.s.minute)
	if not needs_vehicle(kg,cm): return true
	var target: Vector2i=model.cell_vec(dock.cell)
	var chosen: int=-1
	for index in fleet.units.size():
		if fleet.units[index].has("duty") and int(fleet.units[index].duty.door)==door: chosen=index
	if chosen>=0 and (not Equipment.fleet_available(model,chosen) or not suitability(row(fleet.units[chosen].type),kg,cm,0.0).is_empty()):
		fleet.units[chosen].erase("duty")
		chosen=-1
	if chosen<0:
		var rules: Dictionary=floor_rules(model)
		var distance: int=2147483647
		for index in fleet.units.size():
			var unit: Dictionary=fleet.units[index]
			if int(unit.move)>=0 or unit.has("duty") or not Equipment.fleet_available(model,index): continue
			var entry: Dictionary=row(unit.type)
			if not suitability(entry,kg,cm,0.0).is_empty(): continue
			var origin: Vector2i=model.cell_vec(unit.cell)
			if origin!=target and route(model,rules,entry,origin,target).is_empty(): continue
			var gap: int=absi(origin.x-target.x)+absi(origin.y-target.y)
			if gap<distance:
				distance=gap
				chosen=index
		if chosen<0: return false
		model.log_event("%s sent to %s for a %d kg %s." % [fleet.units[chosen].name,dock.name,kg,"unload" if direction=="in" else "load"])
	var fleet_unit: Dictionary=fleet.units[chosen]
	fleet_unit.duty={"door":door,"minute":int(model.s.minute)}
	if model.cell_vec(fleet_unit.cell)!=target or int(fleet_unit.operator)<0: return false
	fleet_unit.worked=int(fleet_unit.worked)+1
	return true

static func receiving_kg(model, delivery: Dictionary) -> int:
	return int(delivery.get("units",1))*int(model.s.get("fleet",{}).get("unit_kg",DEFAULT_UNIT_KG))

## Receiving hook: true when this unloading minute may proceed.
static func unload_ready(model, delivery: Dictionary) -> bool:
	return dock_handling(model,"in",receiving_kg(model,delivery),PALLET_CM,"receiving")

## Shipping hook: true when this staged package can be loaded onto the departing carrier.
static func load_ready(model, job: Dictionary) -> bool:
	var package: Dictionary=job.get("package",{})
	return dock_handling(model,"out",int(package.get("kg",1)),int(package.get("cm",PALLET_CM)),"shipping")


# --- Minute advance ------------------------------------------------------------------------------

## Ends crane bookings (crane_zones.gd) that have run out or whose operator left.
static func release_cranes(model) -> void:
	for worker in model.s.workers:
		if not worker.has("crane"): continue
		if int(worker.crane.until)>int(model.s.minute) and (worker.task!=DUTY or operator_holds(model,worker)): continue
		if worker.task==DUTY: worker.task="Available"
		worker.erase("crane")

static func valid_crane_booking(worker: Dictionary) -> bool:
	if not worker.has("crane"): return true
	var booking=worker.crane
	return (booking is Dictionary and Units.whole(booking.get("until"),0,2147483647) and booking.get("bounds") is Array
		and booking.bounds.size()==4 and booking.bounds.all(func(v): return Units.whole(v,-256,256)))

static func advance(model) -> void:
	release_cranes(model)
	if not model.s.has("fleet"): return
	var fleet: Dictionary=model.s.fleet
	var minute: int=int(model.s.minute)
	prestage_docks(model)
	for dock in fleet.docks:
		if dock.occupant in CLAIMANTS and int(dock.claimed)<minute:
			dock.occupant=""
			dock.claimed=-1
	for unit in fleet.units:
		if unit.has("duty") and int(unit.duty.minute)<minute: unit.erase("duty")
	advance_trucks(model)
	check_operators(model)
	assign_moves(model)
	var rules: Dictionary=floor_rules(model)
	for index in fleet.units.size(): drive(model,rules,index)
	for index in fleet.units.size():
		var unit: Dictionary=fleet.units[index]
		if int(unit.move)<0 and not unit.has("duty") and not unit.get("parking",false): release_operator(model,unit)
	prune_moves(fleet)

## Claims the inbound door while a receiving load is waiting, and an outbound door and vehicle shortly
## before a carrier pickup, so that units are standing at the door when the dock needs them.
static func prestage_docks(model) -> void:
	var receiving: Dictionary=model.s.get("supply",{}).get("receiving",{})
	var delivery: Dictionary=receiving.get("dock",{})
	if not delivery.is_empty() and not model.Receiving.ready(delivery,model.s.minute) and receiving.has("dock_skill"):
		unload_ready(model,delivery)
	var shipping: Dictionary=model.s.get("shipping",{})
	if shipping.is_empty(): return
	var pickup: int=model.Shipping.next_pickup(shipping,model.s.minute+1)
	if pickup-int(model.s.minute)>OUTBOUND_LEAD: return
	for job in model.s.jobs:
		if job.status=="Ready to dispatch" and job.has("packed_at") and job.has("package"):
			load_ready(model,job)
			return

static func advance_trucks(model) -> void:
	var fleet: Dictionary=model.s.fleet
	var minute: int=int(model.s.minute)
	for truck in fleet.trucks:
		if truck.phase=="Scheduled" and int(truck.arrival)<=minute:
			truck.phase="Yard"
			model.log_event("%s %sbound truck arrived with %d pallet(s)." % [truck.carrier,truck.direction,int(truck.pallets)])
		if truck.phase=="At door" and int(truck.handled)>=int(truck.pallets):
			truck.phase="Departed"
			truck.departed=minute
			var dock: Dictionary=fleet.docks[int(truck.door)]
			dock.occupant=""
			dock.claimed=-1
			model.log_event("%s truck left %s after %d pallet move(s)." % [truck.carrier,dock.name,int(truck.handled)])
	for truck in fleet.trucks:
		if truck.phase!="Yard": continue
		var near: Vector2i=model.receiving_cell() if truck.direction=="in" else model.dispatch_cell()
		var door: int=door_for(model,truck.direction,"truck:%d" % int(truck.id),near)
		if door<0: continue
		var dock: Dictionary=fleet.docks[door]
		dock.occupant="truck:%d" % int(truck.id)
		dock.claimed=-1
		truck.phase="At door"
		truck.door=door
		truck.docked=minute
		model.log_event("%s truck backed onto %s." % [truck.carrier,dock.name])
		var door_end: Dictionary={"kind":"door","index":door}
		var floor_end: Dictionary={"kind":"receiving" if truck.direction=="in" else "dispatch","index":-1}
		for pallet in int(truck.pallets):
			var from: Dictionary=door_end if truck.direction=="in" else floor_end
			var to: Dictionary=floor_end if truck.direction=="in" else door_end
			var error: String=request_move(model,from,to,int(truck.pallet_kg),int(truck.pallet_cm),int(truck.id),int(truck.get("pallet_width_cm",0)))
			if not error.is_empty():
				truck.handled=int(truck.handled)+1
				model.log_event("%s pallet could not be scheduled: %s" % [truck.carrier,error])

static func check_operators(model) -> void:
	for unit in model.s.fleet.units:
		var index: int=int(unit.operator)
		if index<0: continue
		var worker: Dictionary=model.s.workers[index]
		if not operator_holds(model,worker) or not licensed(worker,row(unit.type)):
			if worker.task==DUTY: worker.task="Available"
			unit.operator=-1
			model.log_event("%s stopped: %s left the controls." % [unit.name,worker.name])

static func release_operator(model, unit: Dictionary) -> void:
	var index: int=int(unit.operator)
	if index<0: return
	var worker: Dictionary=model.s.workers[index]
	if worker.task==DUTY: worker.task="Available"
	unit.operator=-1

static func find_operator(model, unit: Dictionary) -> bool:
	if int(unit.operator)>=0: return true
	var entry: Dictionary=row(unit.type)
	var origin: Vector2i=model.cell_vec(unit.cell)
	var best: int=-1
	var distance: int=2147483647
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if not operator_free(model,worker) or not licensed(worker,entry): continue
		var gap: int=absi(int(worker.cell[0])-origin.x)+absi(int(worker.cell[1])-origin.y)
		if gap<distance:
			distance=gap
			best=index
	if best<0:
		if unit.get("note","")!="licence":
			unit.note="licence"
			model.log_event("%s is waiting for %s operator." % [unit.name,"a licensed" if entry.get("licence",false) else "an"])
		return false
	unit.erase("note")
	unit.operator=best
	model.s.workers[best].task=DUTY
	model.log_event("%s took the controls of %s." % [model.s.workers[best].name,unit.name])
	return true

static func move_by_id(fleet: Dictionary, id: int) -> Dictionary:
	for move in fleet.moves:
		if int(move.id)==id: return move
	return {}

static func loaded_entry(entry: Dictionary, move: Dictionary) -> Dictionary:
	if int(move.get("width_cm",0))<=int(entry.width_cm): return entry
	var loaded=entry.duplicate()
	loaded.width_cm=int(move.width_cm)
	return loaded

## Compare against the same floor rules to explain a rejected route without moving the unit.
static func obstruction(model, rules: Dictionary, entry: Dictionary, from: Vector2i, to: Vector2i, move: Dictionary) -> String:
	var loaded=loaded_entry(entry,move)
	if loaded!=entry and not route(model,rules,entry,from,to).is_empty():
		return "The empty unit fits but the %d cm load is too wide for this route. Check doorways, aisles and ramps." % int(move.width_cm)
	if not rules.room_edges.is_empty():
		var without_walls=rules.duplicate()
		without_walls.room_edges={}
		if not route(model,without_walls,loaded,from,to).is_empty():
			return "The room doorway is blocked or too narrow. Clear the opening or change the route."
	return "Check aisle clearance, floor restrictions and the destination."

static func assign_moves(model) -> void:
	var fleet: Dictionary=model.s.fleet
	var rules: Dictionary={}
	for move in fleet.moves:
		if move.status!="Queued": continue
		if rules.is_empty(): rules=floor_rules(model)
		var pickup: Vector2i=endpoint_cell(model,move.from)
		var drop: Vector2i=endpoint_cell(model,move.to)
		if fleet.get("reserve_endpoints",false) and endpoint_reserved(fleet,move):
			if move.get("note","")!="reserved":
				move.note="reserved"
				model.log_event("Pallet move %d waits: %s or %s is reserved by another move." % [int(move.id),endpoint_name(model,move.from),endpoint_name(model,move.to)])
			continue
		var reason="No suitable unit is free."
		var pickup_reached=false
		var rejected_unit: Dictionary={}
		var chosen: int=-1
		var best: int=2147483647
		for index in fleet.units.size():
			var unit: Dictionary=fleet.units[index]
			if int(unit.move)>=0 or unit.has("duty") or not Equipment.fleet_available(model,index): continue
			var entry: Dictionary=row(unit.type)
			if not suitability(entry,int(move.kg),int(move.cm),float(move.lift_m)).is_empty(): continue
			var origin: Vector2i=model.cell_vec(unit.cell)
			var first: Array=route(model,rules,entry,origin,pickup)
			if origin!=pickup and first.is_empty():
				if not pickup_reached: reason="Pickup route is blocked."
				continue
			pickup_reached=true
			var second: Array=route(model,rules,loaded_entry(entry,move),pickup,drop)
			if second.is_empty():
				reason="Delivery route is blocked."
				rejected_unit=entry
				continue
			var cost: int=(first.size()+second.size())*int(entry.minutes_per_tile)
			if cost<best:
				best=cost
				chosen=index
		if chosen<0:
			if move.get("note","")!="unreachable":
				move.note="unreachable"
				if not rejected_unit.is_empty(): reason+=" "+obstruction(model,rules,rejected_unit,pickup,drop,move)
				model.log_event("Pallet move %d (%d kg, %s to %s) waits. %s" % [
					int(move.id),int(move.kg),endpoint_name(model,move.from),endpoint_name(model,move.to),reason])
			continue
		move.erase("note")
		move.status="To pickup"
		move.unit=chosen
		note_location(move,int(model.s.minute),"at "+endpoint_name(model,move.from),"reserved for "+str(fleet.units[chosen].name))
		fleet.units[chosen].move=int(move.id)
		fleet.units[chosen].progress=0

static func drive(model, rules: Dictionary, index: int) -> void:
	if not Equipment.fleet_available(model,index):
		release_operator(model,model.s.fleet.units[index])
		return
	var fleet: Dictionary=model.s.fleet
	var unit: Dictionary=fleet.units[index]
	var move: Dictionary=move_by_id(fleet,int(unit.move)) if int(unit.move)>=0 else {}
	var target: Vector2i
	if not move.is_empty():
		unit.erase("parking")
		target=endpoint_cell(model,move.from if move.status=="To pickup" else move.to)
	elif unit.has("duty"):
		unit.erase("parking")
		target=model.cell_vec(fleet.docks[int(unit.duty.door)].cell)
	elif should_park(model,unit):
		unit.parking=true
		target=model.cell_vec(unit.home)
	else: return
	if not find_operator(model,unit): return
	var here: Vector2i=model.cell_vec(unit.cell)
	var entry: Dictionary=row(unit.type)
	if move.get("status")=="Carrying": entry=loaded_entry(entry,move)
	if here!=target:
		unit.progress=int(unit.progress)+1
		if int(unit.progress)<int(entry.minutes_per_tile): return
		var others: Dictionary={}
		for other_index in fleet.units.size():
			if other_index!=index: others[model.cell_vec(fleet.units[other_index].cell)]=other_index
		var path: Array=route(model,rules,entry,here,target,others)
		if path.is_empty(): path=route(model,rules,entry,here,target)
		if path.is_empty():
			if unit.get("note","")!="route":
				unit.note="route"
				var cargo=move if move.get("status")=="Carrying" else {}
				var reason=obstruction(model,rules,row(unit.type),here,target,cargo)
				model.log_event("%s has no legal route to %s. %s" % [unit.name,"the dock door" if move.is_empty() else endpoint_name(model,move.from if move.status=="To pickup" else move.to),reason])
			unit.progress=0
			return
		var next: Vector2i=path[0]
		# Sector floors (#160): pedestrians have the shared crossing; vehicles enter only on its turn.
		var wait: int=SectorFloor.crossing_wait(model)
		if wait>0 and rules.crossings.has(next) and not rules.crossings.has(here) and int(model.s.minute)%(wait+1)!=0:
			unit.waits=int(unit.waits)+1
			unit.progress=int(entry.minutes_per_tile)-1
			return
		if others.has(next) and not nudge(model,rules,fleet.units[int(others[next])],others,here,give_way(fleet,move,fleet.units[int(others[next])])):
			unit.waits=int(unit.waits)+1
			unit.progress=int(entry.minutes_per_tile)-1
			return
		if unit.get("note","")=="route": unit.erase("note")
		unit.heading=[next.x-here.x,next.y-here.y]
		unit.cell=[next.x,next.y]
		unit.progress=0
		unit.worked=int(unit.worked)+1
		here=next
	if here==target and unit.get("parking",false):
		unit.erase("parking")
		return
	if here!=target or move.is_empty(): return
	if move.status=="To pickup":
		move.status="Carrying"
		move.picked=int(model.s.minute)
		note_location(move,int(model.s.minute),"on "+str(unit.name),"picked up at "+endpoint_name(model,move.from))
		# Build 9 dock leveller rule: a unit picking up at a door with a placed leveller drives off the
		# levelled dock plate without slowing, so its first tile away from the door takes one minute.
		if move.from.kind=="door" and Placement.levelled_doors(model.s).has(int(move.from.index)):
			unit.progress=maxi(0,int(entry.minutes_per_tile)-1)
		if here==endpoint_cell(model,move.to): finish_move(model,unit,move)
		return
	finish_move(model,unit,move)

## Parking (build 8): an idle unit left on the receiving or dispatch tile drives back to its home bay
## with its operator, so it never boxes in a loaded unit delivering to that tile. Dock doors are left
## alone: units are pre-staged there on purpose. Units from older saves have no home and stay put.
static func should_park(model, unit: Dictionary) -> bool:
	if not unit.has("home"): return false
	var here: Vector2i=model.cell_vec(unit.cell)
	if here==model.cell_vec(unit.home): return false
	if unit.get("parking",false): return true
	return here==model.receiving_cell() or here==model.dispatch_cell()

## Right of way (build 8): a unit carrying a pallet outranks an empty unit driving to a pickup.
## Without it two units facing each other at a door and the receiving tile wait forever.
static func give_way(fleet: Dictionary, move: Dictionary, blocker: Dictionary) -> bool:
	if move.is_empty() or move.status!="Carrying" or int(blocker.move)<0: return false
	var other: Dictionary=move_by_id(fleet,int(blocker.move))
	return not other.is_empty() and other.status=="To pickup"

## A parked unit standing in the way is pushed one tile aside (deterministic step order). With
## yielding=true an empty unit on its way to a pickup also steps aside for a loaded one.
static func nudge(model, rules: Dictionary, blocker: Dictionary, others: Dictionary, mover: Vector2i, yielding: bool=false) -> bool:
	if not Equipment.fleet_available(model,model.s.fleet.units.find(blocker)): return false
	if not yielding and (int(blocker.move)>=0 or blocker.has("duty")): return false
	var from: Vector2i=model.cell_vec(blocker.cell)
	var entry: Dictionary=row(blocker.type)
	for step in STEPS:
		var aside: Vector2i=from+step
		if aside==mover or others.has(aside) or not passable(model,rules,entry,from,aside,{}): continue
		var moved=others[from]
		others.erase(from)
		others[aside]=moved
		blocker.cell=[aside.x,aside.y]
		blocker.heading=[step.x,step.y]
		return true
	return false

static func finish_move(model, unit: Dictionary, move: Dictionary) -> void:
	var fleet: Dictionary=model.s.fleet
	move.status="Done"
	move.finished=int(model.s.minute)
	note_location(move,int(model.s.minute),"at "+endpoint_name(model,move.to),"put down by "+str(unit.name))
	if move.has("job"):
		var job: Dictionary=model.s.jobs[int(move.job)]
		var drop: Vector2i=endpoint_cell(model,move.to)
		job.cell=[drop.x,drop.y]
		job.erase("vehicle")
		model.trace_order(job,"%s delivered the batch to %s." % [unit.name,endpoint_name(model,move.to)])
	unit.move=-1
	unit.progress=0
	model.log_event("%s delivered a %d kg pallet from %s to %s." % [unit.name,int(move.kg),endpoint_name(model,move.from),endpoint_name(model,move.to)])
	if int(move.truck)>=0:
		var truck: Dictionary=fleet.trucks[int(move.truck)]
		truck.handled=int(truck.handled)+1

static func prune_moves(fleet: Dictionary) -> void:
	var done: Array=fleet.moves.filter(func(move): return move.status=="Done")
	if done.size()<=KEEP_DONE: return
	var drop: int=done.size()-KEEP_DONE
	var kept: Array=[]
	for move in fleet.moves:
		if move.status=="Done" and drop>0:
			drop-=1
			continue
		kept.append(move)
	fleet.moves=kept


# --- Reservations and load location (HF-14, sweep) ------------------------------------------------
## With fleet.reserve_endpoints, a queued move waits while another active move (To pickup or
## Carrying) uses the same rack, machine or door as its pickup or destination. Receiving and
## dispatch are shared staging tiles and are never reserved. Every move keeps a short trail of
## where its load is: at the pickup, on the unit, at the destination.

const MAX_TRAIL=8

static func endpoint_key(endpoint: Dictionary) -> String:
	if endpoint.kind in ["receiving","dispatch"]: return ""
	return "%s:%d" % [endpoint.kind,int(endpoint.get("index",-1))]

static func endpoint_reserved(fleet: Dictionary, move: Dictionary) -> bool:
	var mine: Array=[endpoint_key(move.from),endpoint_key(move.to)].filter(func(k): return not k.is_empty())
	if mine.is_empty(): return false
	for other in fleet.moves:
		if int(other.id)==int(move.id) or other.status not in ["To pickup","Carrying"]: continue
		for key in [endpoint_key(other.from),endpoint_key(other.to)]:
			if not key.is_empty() and key in mine: return true
	return false

static func note_location(move: Dictionary, minute: int, place: String, event: String) -> void:
	var trail: Array=move.get("trail",[])
	trail.append({"minute":minute,"at":place.left(80),"event":event.left(80)})
	while trail.size()>MAX_TRAIL: trail.pop_front()
	move.trail=trail

static func valid_trail(trail, created: int, minute: int) -> bool:
	if not trail is Array or trail.size()>MAX_TRAIL: return false
	var last: int=created
	for entry in trail:
		if not entry is Dictionary or not Units.whole(entry.get("minute"),last,minute): return false
		if not label(entry.get("at"),80) or not label(entry.get("event"),80): return false
		last=int(entry.minute)
	return true

# --- Queries for UI ------------------------------------------------------------------------------

# --- Save validation -----------------------------------------------------------------------------

static func valid_state(state) -> bool:
	if not state is Dictionary: return false
	var workers=state.get("workers",[])
	if not workers is Array or not valid_licences(workers): return false
	if workers.any(func(worker): return worker is Dictionary and not valid_crane_booking(worker)): return false
	if not state.has("fleet"):
		return not workers.any(func(worker): return worker is Dictionary and worker.get("task")==DUTY and not worker.has("crane"))
	var fleet=state.fleet
	if not fleet is Dictionary: return false
	var size: int=24 # simulation.gd MAX_SITE_SIZE; not preloaded to avoid a preload cycle.
	var units=fleet.get("units")
	var docks=fleet.get("docks")
	var trucks=fleet.get("trucks")
	var moves=fleet.get("moves")
	if fleet.has("placed") and fleet.placed!=true: return false
	# A fleet started from the Build screen (placed) may hold only doors or floor markings for a while.
	if not units is Array or (units.is_empty() and not fleet.get("placed",false)) or units.size()>MAX_UNITS: return false
	if not docks is Array or docks.size()>MAX_DOCKS or not trucks is Array or trucks.size()>MAX_TRUCKS: return false
	if not moves is Array or moves.size()>MAX_MOVES or not Units.whole(fleet.get("next_move"),0,2147483647): return false
	if not Units.whole(fleet.get("unit_kg"),1,2000): return false
	var minute: int=int(state.get("minute",0))
	for key in ["walkways","crossings","lanes"]:
		var tiles=fleet.get(key)
		if not tiles is Array or tiles.size()>size*size: return false
		for tile in tiles:
			if not point(tile,size): return false
	for tile in fleet.crossings:
		if not fleet.walkways.any(func(walk): return int(walk[0])==int(tile[0]) and int(walk[1])==int(tile[1])): return false
	var heights=fleet.get("rack_heights_m")
	if not heights is Array or heights.size()>8: return false
	for height in heights:
		if not number(height,0.0,MAX_LIFT): return false
	var by_id: Dictionary={}
	var last_id: int=-1
	for move in moves:
		if not move is Dictionary or not Units.whole(move.get("id"),last_id+1,int(fleet.next_move)-1): return false
		last_id=int(move.id)
		if not valid_endpoint(state,move.get("from")) or not valid_endpoint(state,move.get("to")): return false
		if not Units.whole(move.get("width_cm",0),0,MAX_CM) or not Units.whole(move.get("kg"),1,MAX_KG) or not Units.whole(move.get("cm"),1,MAX_CM) or not number(move.get("lift_m"),0.0,MAX_LIFT): return false
		if move.get("status") not in MOVE_STATUS or not Units.whole(move.get("created"),0,minute): return false
		if not Units.whole(move.get("truck"),-1,trucks.size()-1) or not Units.whole(move.get("unit"),-1,units.size()-1): return false
		if (move.status=="Queued")!=(int(move.unit)<0) and move.status!="Done": return false
		if move.status=="Done" and not Units.whole(move.get("finished"),int(move.created),minute): return false
		if move.status!="Done" and move.get("finished")!=-1: return false
		if move.status=="Carrying" and not Units.whole(move.get("picked"),int(move.created),minute): return false
		if move.has("note") and move.note not in ["unreachable","reserved"]: return false
		if move.has("job") and not Units.whole(move.job,0,state.jobs.size()-1): return false
		if move.has("trail") and not valid_trail(move.trail,int(move.created),minute): return false
		by_id[int(move.id)]=move
	var operators: Dictionary={}
	var cells: Dictionary={}
	for index in units.size():
		var unit=units[index]
		if not unit is Dictionary or not label(unit.get("name")) or not point(unit.get("cell"),size): return false
		var entry: Dictionary=row(str(unit.get("type","")))
		if entry.is_empty() or not Units.whole(unit.get("progress"),0,int(entry.minutes_per_tile)-1): return false
		if not Units.whole(unit.get("worked"),0,2147483647) or not Units.whole(unit.get("waits"),0,2147483647): return false
		var heading=unit.get("heading")
		if not heading is Array or heading.size()!=2 or not Units.whole(heading[0],-1,1) or not Units.whole(heading[1],-1,1) or absi(int(heading[0]))+absi(int(heading[1]))!=1: return false
		if unit.has("home") and not point(unit.home,size): return false
		if unit.has("parking") and (unit.parking!=true or not unit.has("home") or int(unit.move)>=0): return false
		var cell: Vector2i=Vector2i(int(unit.cell[0]),int(unit.cell[1]))
		if cells.has(cell): return false
		cells[cell]=true
		if not Units.whole(unit.get("operator"),-1,workers.size()-1) or not Units.whole(unit.get("move"),-1,2147483647): return false
		if int(unit.operator)>=0:
			if operators.has(int(unit.operator)) or not licensed(workers[int(unit.operator)],entry): return false
			operators[int(unit.operator)]=true
		if int(unit.move)>=0:
			var move=by_id.get(int(unit.move))
			if move==null or move.status not in ["To pickup","Carrying"] or int(move.unit)!=index or unit.has("duty"): return false
			if not suitability(entry,int(move.kg),int(move.cm),float(move.lift_m)).is_empty(): return false
		if unit.has("duty"):
			var duty=unit.duty
			if not duty is Dictionary or not Units.whole(duty.get("door"),0,docks.size()-1) or not Units.whole(duty.get("minute"),0,minute): return false
		if unit.has("note") and unit.note not in ["licence","route"]: return false
	for move in moves:
		if move.status in ["To pickup","Carrying"] and int(units[int(move.unit)].move)!=int(move.id): return false
	for index in workers.size():
		if workers[index] is Dictionary and workers[index].get("task")==DUTY and not operators.has(index) and not workers[index].has("crane"): return false
	var occupants: Dictionary={}
	for index in docks.size():
		var dock=docks[index]
		if not dock is Dictionary or not label(dock.get("name")) or not point(dock.get("cell"),size) or dock.get("direction") not in DIRECTIONS: return false
		var occupant=dock.get("occupant")
		if not occupant is String or not Units.whole(dock.get("claimed"),-1,minute): return false
		if occupant in CLAIMANTS:
			if int(dock.claimed)<0: return false
		elif occupant.begins_with("truck:"):
			var id: String=occupant.trim_prefix("truck:")
			if not id.is_valid_int() or not Units.whole(int(id),0,trucks.size()-1) or int(dock.claimed)!=-1: return false
			if occupants.has(int(id)): return false
			occupants[int(id)]=index
		elif occupant!="" or int(dock.claimed)!=-1: return false
	for index in trucks.size():
		var truck=trucks[index]
		if not truck is Dictionary or not Units.whole(truck.get("id"),index,index) or truck.get("direction") not in ["in","out"]: return false
		if not Units.whole(truck.get("arrival"),1,2147483647) or not Units.whole(truck.get("pallets"),1,MAX_PALLETS) or not label(truck.get("carrier")): return false
		if not Units.whole(truck.get("pallet_width_cm",0),0,MAX_CM) or not Units.whole(truck.get("pallet_kg"),1,MAX_KG) or not Units.whole(truck.get("pallet_cm"),1,MAX_CM) or not Units.whole(truck.get("handled"),0,int(truck.get("pallets",0))): return false
		if truck.get("phase") not in TRUCK_PHASES or not Units.whole(truck.get("door"),-1,docks.size()-1): return false
		match truck.phase:
			"Scheduled":
				if int(truck.arrival)<=minute or int(truck.door)!=-1 or int(truck.handled)!=0: return false
			"Yard":
				if int(truck.arrival)>minute or int(truck.door)!=-1 or int(truck.handled)!=0: return false
			"At door":
				if occupants.get(index,-1)!=int(truck.door) or not Units.whole(truck.get("docked"),int(truck.arrival),minute): return false
				if docks[int(truck.door)].direction not in [truck.direction,"both"]: return false
			"Departed":
				if int(truck.door)<0 or int(truck.handled)!=int(truck.pallets) or not Units.whole(truck.get("departed"),int(truck.arrival),minute): return false
		if truck.phase!="At door" and occupants.has(index): return false
	return true

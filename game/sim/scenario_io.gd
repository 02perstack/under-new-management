extends RefCounted

const Model = preload("res://game/sim/simulation.gd")
const FileVersion=preload("res://game/sim/file_version.gd")
const Timeline = preload("res://game/sim/scenario_timeline.gd")
const ItemInventory=preload("res://game/sim/item_inventory.gd")
const NameAfter=preload("res://game/sim/name_after_cases.gd")
const SupplierPerformance=preload("res://game/sim/supplier_performance.gd")
const RegionalNetwork=preload("res://game/sim/regional_network.gd")
const PlannerStructure=preload("res://game/sim/planner_structure.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const PlannerTerrain=preload("res://game/sim/planner_terrain.gd")
const PlannerZones=preload("res://game/sim/planner_zones.gd")
const MachineServices=preload("res://game/sim/machine_services.gd")
const SiteAreas=preload("res://game/sim/site_areas.gd")
const Units=preload("res://game/sim/units.gd")
const CustomProduct=preload("res://game/sim/custom_product.gd")
const ReplayObjectives=preload("res://game/sim/replay_objectives.gd")
const MAX_TEXT = 65536
const OTHER_KIND = "This file is not a scenario but another kind of file. Open it in the place where that kind of file is opened."
const MAX_BRIEF = 600
const MAX_HINTS = 5
const MAX_HINT = 200
## ACC-019: mature workshops carry up to 50 people with roles, a fleet and crane zones.
const MAX_WORKERS = 50

static func template() -> String:
	return JSON.stringify({
		"version":1,"name":"Workshop comparison","cash":12000,"wip_cap":4,
		"stock":[16,0,0],
		"site":{"width":12,"height":10,"receiving":[0,5]},
		"process_minutes":[8,14,6],
		"input_sources":{"process_minutes":"estimate","workers":"estimate","orders":"estimate"},
		"workers":[
			{"name":"Mara","skills":[0],"x":1,"y":8,"hourly_wage":30},
			{"name":"Jules","skills":[0,1],"x":2,"y":8,"hourly_wage":30},
			{"name":"Ren","skills":[1,2],"x":3,"y":8,"hourly_wage":30},
			{"name":"Sam","skills":[2],"x":4,"y":8,"hourly_wage":30}
		],
		"stations":[{"kind":0,"x":2,"y":2},{"kind":1,"x":8,"y":2},{"kind":2,"x":8,"y":7}],
		"orders":[
			{"name":"Panel batch","material":0,"units":2,"due":85,"price":820,"setup":0,"route":[0,1,2]},
			{"name":"Precision enclosure","material":0,"units":3,"due":125,"price":1080,"setup":2},
			{"name":"Mounting plate batch","material":0,"units":2,"due":150,"price":880,"setup":0},
			{"name":"Guard panel batch","material":0,"units":2,"due":165,"price":880,"setup":0}
		]
	},"\t")

static func valid_name(value) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length()<=60 and not value.contains("\n") and not value.contains("\r")

static func parse(text: String) -> Dictionary:
	if text.length()>MAX_TEXT: return {"error":"Scenario exceeds 64 KiB of text."}
	var json=JSON.new()
	if json.parse(text)!=OK: return {"error":"Invalid JSON near line %d." % json.get_error_line()}
	var data=json.data
	if data is Dictionary and data.has("format"): return {"error":OTHER_KIND}
	var wrong_version: String=FileVersion.unmarked(data)
	if not wrong_version.is_empty(): return {"error":wrong_version}
	if not data is Dictionary or not Units.whole(data.get("version"),1,1): return {"error":"Expected a version 1 scenario object."}
	if not valid_name(data.get("name")) or not Units.whole(data.get("cash"),0,1000000) or not Units.whole(data.get("wip_cap"),1,8):
		return {"error":"Check the scenario name, starting cash, and WIP limit (1–8)."}
	var stock=data.get("stock")
	if not stock is Array or stock.size()!=3:
		return {"error":"Stock needs three quantities: sheet stock, electrical kits, and mechanical kits."}
	for units in stock:
		if not Units.whole(units,0,10000): return {"error":"Stock quantities must be whole numbers from 0 to 10,000."}
	var orders=data.get("orders")
	if not orders is Array or orders.size()<1 or orders.size()>64:
		return {"error":"Provide 1–64 orders."}
	var stations=data.get("stations")
	if not stations is Array or stations.size()<3 or stations.size()>32:
		return {"error":"Provide 3–32 stations."}
	var model=Model.new()
	model.start_business(1)
	model.s.workplace={"name":data.name}
	model.s.mode="workplace"
	if data.has("brief"):
		if not data.brief is String or data.brief.strip_edges().is_empty() or data.brief.length()>MAX_BRIEF:
			return {"error":"The case brief must be 1–%d characters of text." % MAX_BRIEF}
		model.s.workplace.brief=data.brief.strip_edges()
	var case_error: String=apply_case(model,data)
	if not case_error.is_empty(): return {"error":case_error}
	if data.has("run_minutes"):
		if not Units.whole(data.run_minutes,Model.SHIFT_LENGTH,Model.MINUTES_PER_WEEK):
			return {"error":"Workplace run length must be 220–10,080 minutes."}
		model.s.workplace.run_minutes=int(data.run_minutes)
	if data.has("site"):
		var site_error=apply_site(model,data.site)
		if not site_error.is_empty(): return {"error":site_error}
	model.s.cash=int(data.cash)
	model.s.finance.opening_cash=int(data.cash)
	model.Ledger.open(model.s)
	model.begin_shift_finances()
	model.s.cap=int(data.wip_cap)
	model.s.supply.stock=stock.map(func(units): return int(units))
	model.s.supply.received=model.s.supply.stock.duplicate()
	model.declare_opening_stock()
	if data.has("receiving"):
		var receiving_error=Model.Receiving.configure(model.s.supply,data.receiving,Model.MATERIALS.size(),Model.SUPPLY_LOT,Model.SHIFT_LENGTH,model.shift_limit())
		if not receiving_error.is_empty(): return {"error":receiving_error}
	if data.has("warehouse"):
		var warehouse_error=Model.Warehouse.configure(model,data.warehouse)
		if not warehouse_error.is_empty(): return {"error":warehouse_error}
	if data.has("shipping"):
		var shipping_error=Model.Shipping.configure(model,data.shipping)
		if not shipping_error.is_empty(): return {"error":shipping_error}
	if data.has("stock_inspection"):
		var specification=data.stock_inspection
		if not specification is Dictionary or not Units.whole(specification.get("material"),0,2) or not Units.whole(specification.get("seed"),0,10000) or not Units.whole(specification.get("tolerance_um"),1,50):
			return {"error":"Stock inspection requires material, seed (0–10,000) and tolerance_um (1–50)."}
		if model.s.supply.stock[int(specification.material)]==0: return {"error":"Stock inspection requires starting stock for the selected material."}
		model.ensure_material_lots()
		for lot in model.s.supply.lots:
			if lot.kind!=int(specification.material): continue
			lot.inspection_seed=int(specification.seed)
			lot.inspection_tolerance=int(specification.tolerance_um)
	if data.has("production"):
		var production_error: String=Model.RouteModel.configure(model,data.production)
		if not production_error.is_empty(): return {"error":production_error}
	NameAfter.activate(model,data)
	if data.has("five_s"):
		var five_s_error: String=Model.FiveS.configure(model,data.five_s)
		if not five_s_error.is_empty(): return {"error":"5S: "+five_s_error}
	if data.has("kaizen_event"):
		var kaizen_error: String=Model.KaizenEvent.configure(model,data.kaizen_event)
		if not kaizen_error.is_empty(): return {"error":"Kaizen event: "+kaizen_error}
	if data.has("gemba_walk"):
		var gemba_error: String=Model.GembaWalk.configure(model,data.gemba_walk)
		if not gemba_error.is_empty(): return {"error":"Gemba walk: "+gemba_error}
	if data.has("poka_yoke"):
		var poka_error: String=Model.PokaYoke.configure(model,data.poka_yoke)
		if not poka_error.is_empty(): return {"error":"Poka-yoke: "+poka_error}
	if data.has("hoshin"):
		var hoshin_error: String=Model.Hoshin.configure(model,data.hoshin)
		if not hoshin_error.is_empty(): return {"error":"Hoshin Kanri: "+hoshin_error}
	if data.has("inventory_ledger"):
		var ledger_error: String=Model.InventoryPolicy.configure(model,data.inventory_ledger)
		if not ledger_error.is_empty(): return {"error":ledger_error}
	if data.has("scheduling"):
		var rules_error: String=Model.Scheduling.configure(model,data.scheduling)
		if not rules_error.is_empty(): return {"error":rules_error}
	if data.has("packaging"):
		var packaging_error: String=Model.Packaging.configure(model,data.packaging)
		if not packaging_error.is_empty(): return {"error":packaging_error}
	if data.has("outbound"):
		var outbound_error: String=Model.LoadPlan.configure(model,data.outbound)
		if not outbound_error.is_empty(): return {"error":outbound_error}
	var input_error=apply_optional_inputs(model,data)
	if not input_error.is_empty(): return {"error":input_error}
	if data.has("item_inventory"):
		var inventory_error=ItemInventory.configure(model,data.item_inventory)
		if not inventory_error.is_empty(): return {"error":inventory_error}
		if model.s.item_inventory.values().any(func(record): return record.has("lots")):
			var location=data.get("item_store_cell")
			if not location is Array or location.size()!=2 or not Units.whole(location[0],0,model.site_width()-1) or not Units.whole(location[1],0,model.site_height()-1):
				return {"error":"Physical parts lots require an item_store_cell within the site."}
			model.s.item_store_cell=[int(location[0]),int(location[1])]
			if not model.floor_has(model.cell_vec(model.s.item_store_cell)):
				return {"error":"The parts store must be on an accessible floor tile."}
	var product_error: String=products_error(data.get("products",[]),orders)
	if not product_error.is_empty(): return {"error":product_error}
	model.s.jobs.clear()
	for order in orders:
		var order_error=add_order(model,order,0,-1,model.s.workplace.get("run_minutes",Model.SHIFT_LENGTH))
		if not order_error.is_empty(): return {"error":order_error}
	if data.has("timeline"):
		var timeline_error=apply_timeline(model,data.timeline)
		if not timeline_error.is_empty(): return {"error":timeline_error}
	for index in orders.size():
		var component_error=add_components(model,model.s.jobs[index],orders[index].get("components",[]))
		if not component_error.is_empty(): return {"error":component_error}
	model.s.stations.clear()
	var kinds: Dictionary={}
	for station in stations:
		var station_result: Dictionary=add_station(model,station)
		if station_result.has("error"): return station_result
		kinds[int(station.kind)]=true
	if data.has("links"):
		var link_error=apply_links(model,data.links)
		if not link_error.is_empty(): return {"error":link_error}
	if data.has("overhead_cranes"):
		var crane_result: Dictionary=apply_cranes(model,data.overhead_cranes)
		if crane_result.has("error"): return crane_result
	if data.has("fleet"):
		var fleet_error: String=Model.Vehicles.configure(model,data.fleet)
		if not fleet_error.is_empty(): return {"error":"Fleet: "+fleet_error}
	if data.has("safety_incidents"):
		var safety_error=Model.SafetyIncidents.configure(model,data.safety_incidents)
		if not safety_error.is_empty(): return {"error":safety_error}
	if data.has("site_roles") or data.has("site_cases"):
		var site_error: String=apply_site_continuity(model,data.get("site_roles",[]),data.get("site_cases",[]))
		if not site_error.is_empty(): return {"error":site_error}
	if data.has("supplier_profiles"):
		var profile_error: String=SupplierPerformance.configure(model,data.supplier_profiles)
		if not profile_error.is_empty(): return {"error":profile_error}
	if data.has("commitment"):
		var commitment_error: String=apply_commitment(model,data.commitment)
		if not commitment_error.is_empty(): return {"error":commitment_error}
	if data.has("inherited"):
		var inherited_error: String=Model.InheritedOpening.configure(model,data.inherited)
		if not inherited_error.is_empty(): return {"error":"Inherited opening: "+inherited_error}
	var safety_operations_error: String=apply_safety_operations(model,data)
	if not safety_operations_error.is_empty(): return {"error":safety_operations_error}
	if not model.warehouse_layout_valid():
		return {"error":"Keep each warehouse rack on a reachable free tile away from receiving, dispatch, and machine service points."}
	if data.has("regional_network"):
		var regional_error=RegionalNetwork.configure(model,data.regional_network)
		if not regional_error.is_empty(): return {"error":regional_error}
	if not Model.Receiving.valid_yard_layout(model): return {"error":"Inbound yard gate requires a clear vehicle route to and from the receiving dock."}
	if not range(Model.CORE_STAGES).all(func(kind): return kinds.has(kind)): return {"error":"Include all three station types and keep their access tiles connected to receiving in both directions. Check any one-way aisles."}
	var problem: String=model.state_problem()
	if not problem.is_empty(): return {"error":"Include all three station types and keep their access tiles connected to receiving in both directions. Check any one-way aisles. %s" % problem}
	model.s.events.clear()
	model.log_event("The shift opens at "+data.name+".")
	if data.has("brief") or data.has("objective") or data.has("hints"): model.log_event("Read the case brief on the People desk, Site cases page.")
	return {"model":model}

## Everybody, the entry and the exit back onto the floor after the plan changed (T-112), each to the nearest free tile:
## [{"name","from","to"}] for what was moved. A machine stays where it is: the author places those.
static func move_inside(draft: Dictionary) -> Array:
	var site=draft.get("site")
	if not site is Dictionary or not Units.whole(site.get("width"),1,Model.MAX_SITE_SIZE) or not Units.whole(site.get("height"),1,Model.MAX_SITE_SIZE): return []
	var mask=site.get("mask",[])
	var floor_tiles: Array[Vector2i]=[]
	for y in int(site.height):
		for x in int(site.width):
			if not mask is Array or y>=mask.size() or str(mask[y]).substr(x,1)!="#": floor_tiles.append(Vector2i(x,y))
	var whole=func(x, y) -> bool: return Units.whole(x,0,Model.MAX_SITE_SIZE-1) and Units.whole(y,0,Model.MAX_SITE_SIZE-1)
	var taken: Dictionary={}
	var lists=func(key: String) -> Array: return draft[key].filter(func(item): return item is Dictionary) if draft.get(key) is Array else []
	for station in lists.call("stations"):
		var size=station.get("footprint",[1,1])
		if not whole.call(station.get("x"),station.get("y")) or not size is Array or size.size()!=2 or not whole.call(size[0],size[1]): continue
		var facing: int=int(station.get("rotation",0)) if Units.whole(station.get("rotation",0),0,3) else 0
		var turned: bool=facing%2==1
		taken[Model.service_tile(Vector2i(int(station.x),int(station.y)),facing,Vector2i(int(size[0]),int(size[1])))]=true
		for y in int(size[0 if turned else 1]):
			for x in int(size[1 if turned else 0]): taken[Vector2i(int(station.x)+x,int(station.y)+y)]=true
	for link in lists.call("links"):
		for tile in link.get("route",[]):
			if tile is Array and tile.size()==2 and whole.call(tile[0],tile[1]): taken[Vector2i(int(tile[0]),int(tile[1]))]=true
	# Everything that stands somewhere: its name, its tile, and how to write a new one.
	var placed: Array=[]
	for door in [["receiving","Entry"],["dispatch","Exit"]]:
		if site.get(door[0]) is Array and site[door[0]].size()==2 and whole.call(site[door[0]][0],site[door[0]][1]):
			placed.append([door[1],Vector2i(int(site[door[0]][0]),int(site[door[0]][1])),func(to: Vector2i): site[door[0]]=[to.x,to.y]])
	for worker in lists.call("workers"):
		if Units.whole(worker.get("x"),0,999) and Units.whole(worker.get("y"),0,999): placed.append([str(worker.get("name","Unnamed worker")),Vector2i(int(worker.x),int(worker.y)),func(to: Vector2i): worker.merge({"x":to.x,"y":to.y},true)])
	for item in placed:
		if item[1] in floor_tiles: taken[item[1]]=true
	var moved: Array=[]
	for item in placed:
		if item[1] in floor_tiles: continue
		var free: Array=floor_tiles.filter(func(tile): return not taken.has(tile))
		if free.is_empty(): break
		var to: Vector2i=free.reduce(func(best,tile): return tile if tile.distance_squared_to(item[1])<best.distance_squared_to(item[1]) else best)
		taken[to]=true
		item[2].call(to)
		moved.append({"name":item[0],"from":item[1],"to":to})
	return moved

## Why a text cannot even be opened as an unfinished design, or "" (T-113). A design that does not start yet may be
## saved and opened again; the plan only needs a floor it can draw and lists it can edit.
static func draft_problem(text: String) -> String:
	var parsed: Dictionary=parse(text)
	if not parsed.has("error"): return ""
	if text.length()>MAX_TEXT: return parsed.error
	var json=JSON.new()
	if json.parse(text)!=OK: return parsed.error
	var draft=json.data
	if not draft is Dictionary or not Units.whole(draft.get("version"),1,1) or not draft.get("site") is Dictionary: return parsed.error
	for key in ["workers","stations","orders","links"]:
		if draft.has(key) and (not draft[key] is Array or draft[key].any(func(item): return not item is Dictionary)): return parsed.error
	var site: Dictionary=draft.site
	if not Units.whole(site.get("width"),Model.MIN_SITE_SIZE,Model.MAX_SITE_SIZE) or not Units.whole(site.get("height"),Model.MIN_SITE_SIZE,Model.MAX_SITE_SIZE): return parsed.error
	for key in ["receiving","dispatch"]:
		if site.has(key) and (not site[key] is Array or site[key].size()!=2): return parsed.error
	if not site.has("receiving"): return parsed.error
	if site.has("mask") and (not site.mask is Array or site.mask.size()!=int(site.height) or site.mask.any(func(row): return not row is String or row.length()!=int(site.width))): return parsed.error
	return ""

## #148: the author's measured objective (one of the planner's goal presets) and learner hints.
static func apply_case(model, data: Dictionary) -> String:
	if data.has("objective"):
		var objective=data.objective
		if not objective is Dictionary or not objective.get("preset") is String or not objective.keys().all(func(key): return key in ["preset","target","name"]):
			return "The case objective needs a goal preset and an optional target and name."
		var edits: Dictionary=objective.duplicate()
		edits.erase("preset")
		# load, not preload: the planner script preloads this one.
		var error: String=load("res://game/planner/scenario_planner.gd").set_goal(model,objective.preset,edits)
		if not error.is_empty(): return "Case objective: "+error
	if data.has("hints"):
		var hints=data.hints
		if not hints is Array or hints.is_empty() or hints.size()>MAX_HINTS \
			or not hints.all(func(hint): return hint is String and not hint.strip_edges().is_empty() and hint.length()<=MAX_HINT):
			return "Case hints are 1–%d lines of up to %d characters." % [MAX_HINTS,MAX_HINT]
		model.s.workplace.hints=hints.map(func(hint): return hint.strip_edges())
	if data.has("objective_variants"):
		var variant_error: String=ReplayObjectives.problem(data.objective_variants)
		if not variant_error.is_empty(): return variant_error
		model.s.workplace.objective_variants=data.objective_variants.duplicate(true)
	return ""

## Validate and register one scenario machine.
static func add_station(model, station) -> Dictionary:
	if not station is Dictionary or not Units.whole(station.get("kind"),0,Model.TYPES.size()-1) \
		or not Units.whole(station.get("x"),0,model.site_width()-1) or not Units.whole(station.get("y"),0,model.site_height()-1) \
		or not Units.whole(station.get("rotation",0),0,3):
		return {"error":"Check station %d. Use valid kind (0–%d), grid coordinates and rotation (0–3)." % [model.s.stations.size()+1,Model.TYPES.size()-1]}
	var cell=Vector2i(int(station.x),int(station.y))
	if model.blocked(cell) or cell==model.receiving_cell() or cell==model.dispatch_cell() or model.s.workers.any(func(worker): return model.cell_vec(worker.cell)==cell):
		return {"error":"Station %d overlaps a machine, worker, receiving, dispatch, or a missing floor tile." % (model.s.stations.size()+1)}
	var kind=int(station.kind)
	var machine={"kind":kind,"cell":[cell.x,cell.y],"rotation":int(station.get("rotation",0)),"busy":-1,"worked":0}
	if station.has("footprint"):
		var footprint=station.footprint
		if not footprint is Array or footprint.size()!=2 or not Units.whole(footprint[0],1,6) or not Units.whole(footprint[1],1,6):
			return {"error":"Machine footprint must contain width and height from 1 to 6."}
		machine.footprint=[int(footprint[0]),int(footprint[1])]
	if station.has("name"):
		if not valid_name(station.name): return {"error":"Each machine name must be 1–60 characters."}
		machine.name=station.name.strip_edges()
		var catalogue_stage: int=Model.catalogue_stage_for_name(machine.name)
		if catalogue_stage>=0 and catalogue_stage!=kind:
			return {"error":"Station %d is named %s, a catalogue %s machine, but is placed as %s. Use kind %d or another name." % [model.s.stations.size()+1,machine.name,Model.TYPES[catalogue_stage],Model.TYPES[kind],catalogue_stage]}
	if station.has("process_minutes"):
		if not Units.whole(station.process_minutes,1,220): return {"error":"Machine processing time must be 1–220 minutes."}
		machine.process_minutes=int(station.process_minutes)
	if station.has("max_workpiece"):
		if not Model.Parts.valid_size(station.max_workpiece): return {"error":"Machine workpiece limits need kg (1–10,000) and cm (1–2,000)."}
		machine.max_workpiece={"kg":int(station.max_workpiece.kg),"cm":int(station.max_workpiece.cm)}
	if not MachineServices.valid_station(station):
		return {"error":"Machine ports are sides 0–3, utilities are power, air, extraction or water, and an attachment is none, stowed or fitted."}
	for key in ["infeed","outfeed","utilities","attachment"]:
		if station.has(key): machine[key]=int(station[key]) if key in MachineServices.PORTS else station[key].duplicate() if station[key] is Array else station[key]
	if station.has("shape"):
		if not Model.valid_shape(station.shape,machine.get("footprint",[1,1])): return {"error":"A machine shape is one row of # and . per tile of depth, touching every side of the footprint."}
		machine.shape=station.shape.duplicate()
	if station.has("tool_pool"):
		if not Units.whole(station.tool_pool,0,8): return {"error":"Shared tool pool must be 0–8."}
		machine.tool_pool=int(station.tool_pool)
	if station.has("output_buffer"):
		if not Units.whole(station.output_buffer,0,8): return {"error":"Station output buffer must hold 0–8 batches."}
		machine.output_buffer=int(station.output_buffer)
	if station.has("outages"):
		var parsed=parse_windows(station.outages,"Machine outages")
		if parsed.has("error"): return parsed
		machine.outages=parsed.windows
	if station.has("outage_cause"):
		if not valid_name(station.outage_cause): return {"error":"A machine outage cause must be 1–60 characters."}
		machine.outage_cause=station.outage_cause.strip_edges()
	model.s.stations.append(machine)
	return {}


## Validate and register scenario overhead crane zones.
static func apply_cranes(model, cranes) -> Dictionary:
	if not cranes is Array or cranes.is_empty() or cranes.size()>Model.MAX_CRANE_ZONES: return {"error":"Provide one to %d overhead crane zones." % Model.MAX_CRANE_ZONES}
	var zones: Array=[]
	for crane in cranes:
		if not crane is Dictionary or not valid_name(crane.get("name")) or not Units.whole(crane.get("capacity_kg"),100,100000) or not Units.whole(crane.get("hook_cm"),200,2000):
			return {"error":"Each crane zone needs a name, capacity_kg (100–100,000) and hook_cm (200–2,000)."}
		var bounds=crane.get("bounds")
		if not bounds is Array or bounds.size()!=4 or not Units.whole(bounds[0],0,model.site_width()-1) or not Units.whole(bounds[1],0,model.site_height()-1) 				or not Units.whole(bounds[2],1,model.site_width()-int(bounds[0])) or not Units.whole(bounds[3],1,model.site_height()-int(bounds[1])):
			return {"error":"Crane zone bounds must be [x, y, width, height] inside the site."}
		zones.append({"name":crane.name.strip_edges(),"bounds":bounds.map(func(v): return int(v)),"capacity_kg":int(crane.capacity_kg),"hook_cm":int(crane.hook_cm)})
	model.s.workplace.overhead_cranes=zones
	return {}


static func add_order(model, order, arrival: int=0, parent_id: int=-1, latest_due: int=Model.SHIFT_LENGTH) -> String:
	var id: int=model.s.jobs.size()
	if not order is Dictionary or not valid_name(order.get("name")) or not Units.whole(order.get("material"),0,2) \
		or not Units.whole(order.get("units"),1,100) or not Units.whole(order.get("due"),arrival+1,latest_due) \
		or not Units.whole(order.get("price"),0,100000) or not Units.whole(order.get("setup",0),0,2):
		return "Check order %d. Supply a name, material (0–2), units, due minute after arrival, price and setup (0–2)." % (id+1)
	var job: Dictionary=model.new_order(id,id)
	if order.has("recipe_snapshot"):
		if not valid_recipe_snapshot(order.recipe_snapshot): return "Check recipe ID, revision and component references."
		job.recipe_snapshot=order.recipe_snapshot.duplicate(true)
	job.merge({"name":order.name,"sector":int(order.material),"units":int(order.units),"due":int(order.due),
		"price":int(order.price),"spec":int(order.get("setup",0))},true)
	if order.has("workpiece"):
		if not Model.Parts.valid_size(order.workpiece): return "Order workpiece needs kg (1–10,000) and cm (1–2,000)."
		job.workpiece={"kg":int(order.workpiece.kg),"cm":int(order.workpiece.cm)}
	if parent_id>=0:
		job.component_for=parent_id
		if order.has("package") or order.has("components"): return "Components cannot have packages or child components."
	elif model.s.has("shipping"):
		var package=order.get("package")
		if not Model.Shipping.valid_load(package):
			return "Order %d needs a package that fits a packing station, staging and the carrier." % (id+1)
		if not Model.Shipping.fits(model.s.shipping,package):
			return "Order %d. %s" % [id+1,Model.Shipping.fit_issue(model.s.shipping,package)]
		job.package={"format":package.format,"kg":int(package.kg),"cm":int(package.cm),"slots":int(package.slots)}
		for dimension in ["width_cm","height_cm","count"]:
			if package.has(dimension): job.package[dimension]=int(package[dimension])
	elif order.has("package"):
		return "Configure shipping before assigning order packages."
	if order.has("route"):
		var route=order.route
		if not route is Array or route.size()<1 or route.size()>8 or not Units.whole(route.back(),2,2):
			return "Order %d route needs 1–8 steps ending in Inspection (2)." % (id+1)
		for step in route.slice(0,-1):
			if not Units.whole(step,0,Model.TYPES.size()-1) or int(step)==2: return "Order %d may use Inspection only as its final step." % (id+1)
		if job.spec==2 and 1 not in route: return "Order %d needs Assembly for complex setup and rework." % (id+1)
		job.route=route.map(func(step): return int(step))
		job.route_index=0
		job.stage=job.route[0]
	if order.has("outbound_order"):
		# HC-18: the outbound desk order this floor order fills once it passes inspection.
		if not order.outbound_order is String or order.outbound_order.is_empty() or order.outbound_order.length()>40 or parent_id>=0:
			return "Order %d outbound_order must name an outbound desk order." % (id+1)
		job.outbound_order=order.outbound_order
	if order.has("operation_minutes"):
		var times=order.operation_minutes
		if not job.has("route") or not times is Array or times.size()!=job.route.size():
			return "Order %d needs one processing time per route operation." % (id+1)
		for minutes in times:
			if not Units.whole(minutes,1,220): return "Operation processing time must be 1-220 minutes."
		job.operation_minutes=times.map(func(minutes): return int(minutes))
	if arrival>0:
		job.scenario_arrival=arrival
		job.status="Scheduled"
	model.s.jobs.append(job)
	return ""

## #207: a product is checked as an order for one of it, on a bare floor without shipping.
static func products_error(products, orders) -> String:
	if not orders is Array: return "Provide 1–64 orders."
	var scratch=Model.new()
	return CustomProduct.problem(products,orders,func(order):
		scratch.s.jobs.clear()
		return add_order(scratch,order))

static func valid_recipe_snapshot(record) -> bool:
	if not record is Dictionary or not valid_name(record.get("id")) or not Units.whole(record.get("revision"),1,100000): return false
	var items=record.get("items")
	return items is Array and items.size()>=1 and items.size()<=64 and items.all(valid_name) and (not record.has("bom") or ItemInventory.valid_bom(record.bom))

static func add_components(model, parent: Dictionary, entries) -> String:
	if not entries is Array or entries.size()>4: return "Use at most four components per customer order."
	if entries.is_empty(): return ""
	parent.components=[]
	for record in entries:
		if not record is Dictionary: return "Each component needs a name, material, units and optional route."
		var child=record.duplicate()
		child.due=parent.due
		child.price=0
		var index: int=model.s.jobs.size()
		var error=add_order(model,child,0,parent.id,model.s.workplace.get("run_minutes",Model.SHIFT_LENGTH))
		if not error.is_empty(): return "Component for %s: %s" % [parent.name,error]
		parent.components.append(index)
	return ""

static func apply_timeline(model, timeline) -> String:
	if not timeline is Array or timeline.size()>Timeline.MAX_EVENTS:
		return "Provide up to %d supply or demand events." % Timeline.MAX_EVENTS
	var horizon: int=model.shift_limit()
	var events: Array[Dictionary]=[]
	for event in timeline:
		if not event is Dictionary or not Units.whole(event.get("minute"),1,horizon-1):
			return "Timeline events need a whole minute from 1 to %d." % (horizon-1)
		var minute: int=int(event.minute)
		match event.get("kind"):
			Timeline.SUPPLY_DELAY:
				if not Units.whole(event.get("material"),0,Model.MATERIALS.size()-1) or not Units.whole(event.get("delay_minutes"),1,Model.SHIFT_LENGTH):
					return "Supply delays need a material and 1–%d minutes of delay." % Model.SHIFT_LENGTH
				events.append({"kind":Timeline.SUPPLY_DELAY,"minute":minute,"material":int(event.material),"delay_minutes":int(event.delay_minutes)})
			Timeline.RUSH_ORDER:
				var id: int=model.s.jobs.size()
				if event.get("order") is Dictionary and event.order.has("components"):
					return "Scheduled rush orders use a single production route. Use opening orders for assemblies."
				var order_error=add_order(model,event.get("order"),minute,-1,horizon)
				if not order_error.is_empty(): return "Scheduled rush order: "+order_error
				events.append({"kind":Timeline.RUSH_ORDER,"minute":minute,"job_id":id})
			_:
				return "Timeline event must be a supply delay or rush order."
	events.sort_custom(func(a,b): return a.minute<b.minute)
	model.s.timeline=events
	return ""

static func apply_links(model, links) -> String:
	if not links is Array or links.size()>32: return "Provide up to 32 automated handoff links."
	model.s.links=[]
	var directions: Dictionary={}
	for link in links:
		if not link is Dictionary or not Units.whole(link.get("minutes"),1,220) or not Units.whole(link.get("capacity"),1,8):
			return "Each link needs a travel time (1–220 minutes) and capacity (1–8 batches)."
		for key in ["from","to"]:
			var point=link.get(key)
			if not point is Array or point.size()!=2 or not Units.whole(point[0],0,model.site_width()-1) or not Units.whole(point[1],0,model.site_height()-1):
				return "Each link endpoint must be an [x, y] tile inside the site."
			if model.blocked(model.cell_vec(point)): return "Link endpoints must be on unoccupied floor tiles."
		var start=model.cell_vec(link.from)
		var finish=model.cell_vec(link.to)
		if start==finish or model.path_between(start,finish).is_empty(): return "Link endpoints must be distinct and connected."
		if not model.has_service_endpoint(finish):
			return "Link destination (%d, %d) must be a machine service tile. Check the machine's orientation and footprint." % [finish.x,finish.y]
		var direction="%s:%s" % [start,finish]
		if directions.has(direction): return "Duplicate directed handoff link."
		directions[direction]=true
		var parsed=parse_windows(link.get("outages",[]),"Link outages")
		if parsed.has("error"): return parsed.error
		var handoff={"from":[start.x,start.y],"to":[finish.x,finish.y],"minutes":int(link.minutes),
			"capacity":int(link.capacity),"outages":parsed.windows}
		if link.has("route"):
			var route=link.route
			if not route is Array or route.size()<3 or route.size()>model.site_width()*model.site_height():
				return "A physical belt requires at least three route tiles."
			for tile in route:
				if not tile is Array or tile.size()!=2 or not Units.whole(tile[0],0,model.site_width()-1) or not Units.whole(tile[1],0,model.site_height()-1):
					return "Each belt tile must be an [x, y] coordinate inside the site."
			if not Units.whole(link.get("buffer",1),1,8): return "Belt output buffer must hold 1–8 batches."
			handoff.buffer=int(link.get("buffer",1))
			handoff.route=route.map(func(tile): return [int(tile[0]),int(tile[1])])
		model.s.links.append(handoff)
		var error: String=model.belt_error(handoff)
		if not error.is_empty(): return error
	return ""

static func parse_windows(value, label: String) -> Dictionary:
	if not value is Array or value.size()>16: return {"error":label+" allow up to 16 windows."}
	var windows: Array=[]
	var end: int=0
	for interval in value:
		if not interval is Array or interval.size()!=2 or not Units.whole(interval[0],end,Model.SHIFT_LENGTH-1) or not Units.whole(interval[1],int(interval[0])+1,Model.SHIFT_LENGTH):
			return {"error":label+" must be ordered [start, end] minutes without overlap."}
		windows.append([int(interval[0]),int(interval[1])])
		end=int(interval[1])
	return {"windows":windows}

static func apply_site(model, site) -> String:
	if not site is Dictionary or not Units.whole(site.get("width"),Model.MIN_SITE_SIZE,Model.MAX_SITE_SIZE) \
		or not Units.whole(site.get("height"),Model.MIN_SITE_SIZE,Model.MAX_SITE_SIZE):
		return "Site width and height must be whole numbers from %d to %d." % [Model.MIN_SITE_SIZE,Model.MAX_SITE_SIZE]
	var width: int=int(site.width)
	var height: int=int(site.height)
	var receiving=site.get("receiving")
	if not receiving is Array or receiving.size()!=2 or not Units.whole(receiving[0],0,width-1) or not Units.whole(receiving[1],0,height-1):
		return "Site receiving must be an [x, y] tile inside the site."
	var mask: Array=[]
	if site.has("mask"):
		if not site.mask is Array or site.mask.size()!=height: return "Site mask needs one string per row."
		for row in site.mask:
			if not row is String or row.length()!=width or not row.replace(".","").replace("#","").is_empty():
				return "Each site mask row needs exactly %d characters, using . for floor and # for no floor." % width
			mask.append(row)
	model.s.site={"width":width,"height":height,"receiving":[int(receiving[0]),int(receiving[1])],"mask":mask}
	var structure=PlannerStructure.parse(site)
	if structure.has("error"): return structure.error
	if site.has("structure") and not site.structure.is_empty(): model.s.site.structure=site.structure.duplicate(true)
	var rooms=PlannerRooms.parse(site)
	if rooms.has("error"): return rooms.error
	if site.has("rooms") and not site.rooms.is_empty(): model.s.site.rooms=site.rooms.duplicate(true)
	if not site.get("windows",[]).is_empty(): model.s.site.windows=site.windows.duplicate(true)
	if site.has("look"): model.s.site.look=site.look.duplicate()
	if site.has("tile_cm"):
		if not Units.whole(site.tile_cm,25,500): return "Tile size must be a whole number from 25 to 500 cm."
		model.s.site.tile_cm=int(site.tile_cm)
	if not Units.valid_tile_tenths(site): return "The exact tile length must round to the tile size in cm."
	if site.has("tile_tenths"): model.s.site.tile_tenths=int(site.tile_tenths)
	if site.get("locked",false)==true: model.s.site.locked=true
	if not MachineServices.valid_supplies(site): return "Utility supply points are power, air, extraction or water tiles inside the site."
	if not site.get("utilities",{}).is_empty(): model.s.site.utilities=site.utilities.duplicate(true)
	if not SiteAreas.valid(site): return "Each area needs a name, tiles, allowed stock, capacity (0–99), access and a vehicle rule."
	if not site.get("areas",[]).is_empty(): model.s.site.areas=site.areas.duplicate(true)
	if not Units.valid_underlay(site): return "The plan underlay needs a scaled site, an image name, its real size, an offset and 0–3 quarter turns."
	if site.has("underlay"): model.s.site.underlay=site.underlay.duplicate(true)
	var terrain=PlannerTerrain.parse(site)
	if terrain.has("error"): return terrain.error
	if not terrain.terrain.is_empty(): model.s.site.terrain=terrain.terrain
	if not model.floor_has(model.receiving_cell()): return "Receiving must be on a floor tile."
	if site.has("dispatch"):
		var dispatch=site.dispatch
		if not dispatch is Array or dispatch.size()!=2 or not Units.whole(dispatch[0],0,width-1) or not Units.whole(dispatch[1],0,height-1):
			return "Site dispatch must be an [x, y] tile inside the site."
		model.s.site.dispatch=[int(dispatch[0]),int(dispatch[1])]
		if not model.floor_has(model.dispatch_cell()): return "Dispatch must be on a floor tile."
	var zone_result=PlannerZones.parse(site)
	if zone_result.has("error"): return zone_result.error
	if not zone_result.zones.is_empty(): model.s.site.zones=zone_result.zones
	if not zone_result.aisle_rules.is_empty(): model.s.site.aisle_rules=zone_result.aisle_rules
	if site.has("aisle_capacity"):
		if not Units.whole(site.aisle_capacity,0,8): return "Aisle capacity must be 0 (unlimited) or 1–8 entries per lane per minute."
		if int(site.aisle_capacity)>0: model.s.site.aisle_capacity=int(site.aisle_capacity)
	return ""

static func apply_optional_inputs(model, data: Dictionary) -> String:
	if data.has("process_minutes"):
		var rates=data.process_minutes
		if not rates is Array or rates.size()!=3: return "Provide three process times in minutes."
		for minutes in rates:
			if not Units.whole(minutes,1,220): return "Process times must be whole minutes from 1 to 220."
		model.s.workplace.process_minutes=rates.map(func(minutes): return int(minutes))
	if data.has("input_sources"):
		var sources=data.input_sources
		if not sources is Dictionary: return "Input sources must be an object."
		for key in sources:
			if key not in ["cash","wip_cap","stock","stations","orders","workers","process_minutes","site","links","timeline"] or sources[key] not in ["measured","estimate","assumption"]:
				return "Input sources must identify known inputs as measured, estimate, or assumption."
			if not data.has(key): return "Input source refers to a field that was not supplied."
		model.s.workplace.input_sources=sources.duplicate()
	if not data.has("workers"): return ""
	if not data.workers is Array or data.workers.size()<1 or data.workers.size()>MAX_WORKERS:
		return "Provide one to %d workers." % MAX_WORKERS
	var roster: Array=[]
	var names: Dictionary={}
	var locations: Dictionary={}
	for worker in data.workers:
		if not worker is Dictionary or not valid_name(worker.get("name")) \
			or not Units.whole(worker.get("x"),0,model.site_width()-1) or not Units.whole(worker.get("y"),0,model.site_height()-1) \
			or not Units.whole(worker.get("hourly_wage"),0,1000):
			return "Check worker name, floor position and hourly wage (0–1,000)."
		var skills=worker.get("skills")
		if not skills is Array or skills.size()<1 or skills.size()>Model.TYPES.size(): return "Each worker needs one to %d skills." % Model.TYPES.size()
		var qualifications: Array=[]
		for skill in skills:
			if not Units.whole(skill,0,Model.TYPES.size()-1) or int(skill) in qualifications: return "Worker skills must be distinct values from 0 to %d." % (Model.TYPES.size()-1)
			qualifications.append(int(skill))
		var name: String=worker.name.strip_edges()
		var cell=Vector2i(int(worker.x),int(worker.y))
		if names.has(name.to_lower()) or locations.has(cell): return "Worker names and starting tiles must be distinct."
		names[name.to_lower()]=true
		locations[cell]=true
		roster.append({"name":name,"skills":qualifications,"cell":[cell.x,cell.y],"previous":[cell.x,cell.y],
			"path":[],"job":-1,"station":-1,"task":"Available","remaining":0,"training":0,"train_kind":-1,
			"worked":0,"note":"","wage":float(worker.hourly_wage)/60.0})
		if worker.has("role"):
			if not worker.role is String or worker.role not in Model.WORKER_ROLES: return "Worker roles are %s." % ", ".join(Model.WORKER_ROLES)
			roster.back().role=worker.role
		if worker.has("licences"):
			if not Model.Vehicles.valid_licences([{"licences":worker.licences}]): return "Worker licences are forklift or crane, each at most once."
			roster.back().licences=worker.licences.duplicate()
		for key in ["availability","incident_absences"]:
			if not worker.has(key): continue
			var parsed=parse_windows(worker[key],"Worker "+key.replace("_"," "))
			if parsed.has("error"): return parsed.error
			roster.back()[key]=parsed.windows
		if worker.has("weekly_availability"):
			if not Model.valid_weekly_availability(worker.weekly_availability):
				return "Weekly availability needs up to 16 ordered, non-overlapping windows between 0 and 10,080."
			roster.back().weekly_availability=worker.weekly_availability.map(
				func(interval): return [int(interval[0]),int(interval[1])])
		if not Model.valid_roster_breaks(worker):
			return "Weekly paid and unpaid breaks must be ordered, non-overlapping, and inside a roster window."
		for field in ["weekly_breaks","weekly_unpaid_breaks"]:
			if worker.has(field):
				roster.back()[field]=worker[field].map(func(interval): return [int(interval[0]),int(interval[1])])
	model.s.workplace.custom_roster=true
	model.s.workers=roster
	return ""

## HF-29, ACC-252: scenario site roles and scripted continuity cases. Roles name a
## holder and backup by worker name with a spending limit; cases name the affected worker by name and
## the machine by station index, and are owned by a role.
static func apply_site_continuity(model, roles, cases) -> String:
	if not roles is Array or roles.size()>Model.Delegation.ROLE_ORDER.size(): return "Site roles are a list of up to four roles."
	if not cases is Array or cases.size()>Model.Delegation.MAX_CASES: return "Site cases are a list of up to %d cases." % Model.Delegation.MAX_CASES
	var names: Dictionary={}
	for index in model.s.workers.size(): names[str(model.s.workers[index].name).to_lower()]=index
	var seen: Dictionary={}
	for role in roles:
		if not role is Dictionary or not role.get("holder") is String or not role.get("backup") is String or seen.has(role.get("role")):
			return "Each site role needs a role, a holder and a backup named on the roster."
		seen[role.get("role")]=true
		if not Units.whole(role.get("limit",0),0,Model.Delegation.MAX_LIMIT): return "Site role limits run from 0 to 100,000."
		var holder: int=int(names.get(role.holder.strip_edges().to_lower(),-1))
		var backup: int=int(names.get(role.backup.strip_edges().to_lower(),-1))
		if holder<0 or backup<0: return "Site role holders and backups must be named on the roster."
		var result: String=Model.Delegation.appoint(model,str(role.get("role","")),holder,backup,int(role.get("limit",0)))
		if not result.contains("backup "): return "Site role: "+result
	for entry in cases:
		if not entry is Dictionary: return "Each site case needs a kind, minute and owning role."
		var spec: Dictionary=entry.duplicate()
		if entry.has("worker"):
			if not entry.worker is String or not names.has(entry.worker.strip_edges().to_lower()): return "Site case workers must be named on the roster."
			spec.worker=int(names[entry.worker.strip_edges().to_lower()])
		var result: String=Model.Delegation.script_case(model,spec)
		if not result.contains(" scheduled: "): return "Site case: "+result
		var added: Dictionary=model.s.delegation.cases.back()
		if model.s.delegation.cases.slice(0,-1).any(func(other): return cases_contradict(added,other)):
			return "Site case: two cases put the same person or machine out at the same time."
	return ""

static func cases_contradict(a: Dictionary, b: Dictionary) -> bool:
	if a.minute>=b.minute+b.duration or b.minute>=a.minute+a.duration: return false
	var away: Array=["absence","injury"]
	return (a.kind in away and b.kind in away and a.worker==b.worker) or (a.kind=="breakdown" and b.kind=="breakdown" and a.station==b.station)

## MF-015, MF-016, MF-024, MF-025, MF-040: optional hazard areas, emergency route and floor
## items, quality gates, maintenance work orders and scripted disruptions. Each block uses the model's
## own configure call, so a scenario cannot hold a state the game would refuse.
static func apply_safety_operations(model, data: Dictionary) -> String:
	if data.has("hazards"):
		var spec=data.hazards
		if not spec is Dictionary: return "Hazards need areas, an emergency route and floor items."
		for area in spec.get("areas",[]):
			if not area is Dictionary or not Units.whole(area.get("station"),0,model.s.stations.size()-1) or not Units.whole(area.get("rate"),1,Model.Hazards.MAX_RATE):
				return "Each hazard area needs a station index, a hazard and a rate from 1 to 10."
			var result: String=Model.Hazards.add_area(model,int(area.station),str(area.get("kind","")),int(area.rate))
			if not result.contains(" recorded at "): return "Hazard: "+result
		if spec.has("egress"):
			if not spec.egress is Array: return "The emergency route is a list of tiles."
			var marked: String=Model.Hazards.mark_egress(model,spec.egress)
			if not marked.begins_with("Emergency route marked"): return marked
		for item in spec.get("obstructions",[]):
			if not item is Dictionary or not item.get("cell") is Array or not Units.whole(item.get("height_cm",120),1,Model.Hazards.MAX_HEIGHT_CM): return "Each floor item needs a name, kind, tile and height."
			var placed: String=Model.Hazards.place(model,str(item.get("name","")),str(item.get("kind","")),item.cell,int(item.get("height_cm",120)))
			if not placed.contains(" placed at "): return "Floor item: "+placed
	if data.has("quality_gates"):
		var gate_error: String=Model.QualityGates.configure(model,data.quality_gates)
		if not gate_error.is_empty(): return "Quality gates: "+gate_error
	if data.has("maintenance"):
		var maintenance_error: String=Model.Maintenance.configure(model,data.maintenance)
		if not maintenance_error.is_empty(): return "Maintenance: "+maintenance_error
	if data.has("disruptions"):
		if not data.disruptions is Array or data.disruptions.size()>Model.Maintenance.MAX_EVENTS: return "Disruptions are a list of up to %d events." % Model.Maintenance.MAX_EVENTS
		for event in data.disruptions:
			if not event is Dictionary or not Units.whole(event.get("start"),0,Model.MINUTES_PER_WEEK) or not Units.whole(event.get("duration"),1,Model.MINUTES_PER_DAY):
				return "Each disruption needs a kind, start minute, duration and response."
			var stations=event.get("stations",[])
			if not stations is Array or not stations.all(func(index): return Units.whole(index,0,model.s.stations.size()-1)): return "Disruption stations are station indexes."
			var scheduled: String=Model.Maintenance.disrupt(model,str(event.get("kind","")),int(event.start),int(event.duration),str(event.get("response","")),
				stations.map(func(index): return int(index)),str(event.get("supplier","")))
			if not scheduled.contains(" scheduled from "): return "Disruption: "+scheduled
	return ""

## PX-011: an authored scenario designates its own customer commitment. `order` is the
## 1-based number of a top-level order in the scenario's list; `reason` is an optional short note.
static func apply_commitment(model, commitment) -> String:
	if not commitment is Dictionary: return "Commitment must be an object with an order number."
	var order=commitment.get("order")
	var top: Array=model.s.jobs.filter(func(job): return not job.has("component_for"))
	if not Units.whole(order,1,top.size()): return "Commitment order must be one of the scenario's orders (1–%d)." % top.size()
	var reason=commitment.get("reason","")
	if not reason is String or reason.length()>120 or reason.contains("
"): return "Commitment reason must be at most 120 characters on one line."
	model.s.workplace.commitment={"job":int(top[int(order)-1].id)}
	if not reason.strip_edges().is_empty(): model.s.workplace.commitment.reason=reason.strip_edges()
	return ""

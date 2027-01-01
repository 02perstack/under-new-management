extends RefCounted

const Scenario=preload("res://game/sim/scenario_io.gd")
const Model=Scenario.Model
const Zones=preload("res://game/sim/planner_zones.gd")
const Traffic=preload("res://game/sim/planner_traffic.gd")
const Units=preload("res://game/sim/units.gd")

const GROUPS=["Floor access","Machines","Logistics","Crew and safety","Scenario"]
const NO_TILE=Vector2i(-1,-1)
const L=preload("res://game/ui/localization.gd")
## Parts the rest of a scenario is built on. A fault there is told, and what comes after it waits until it is right.
const BASE=["version","site","stations","orders","production","products","workers"]
const BASICS=["name","cash","wip_cap","stock"]
const MAX_FAULTS=12

static func inspect(text: String) -> Array[Dictionary]:
	var findings: Array[Dictionary]=[]
	if text.length()>Scenario.MAX_TEXT:
		add(findings,"Scenario",true,"Scenario exceeds 64 KiB of text.","source")
		return findings
	var result=Scenario.parse(text)
	if result.has("error"):
		var draft=JSON.parse_string(text) if JSON.new().parse(text)==OK else null
		if draft is Dictionary: check_faults(draft,findings)
		else: fault(findings,result.error)
		return findings
	if result.has("model"):
		var model=result.model
		check_access(model,findings,true)
		check_operations(model,findings)
		check_logistics(model,findings)
		check_safety(model,findings)
	return findings

static func fault(findings: Array[Dictionary], message: String) -> void:
	var target=validation_target(message)
	add(findings,target.group,true,message,target.action)

## The reader stops at the first fault. To show them all (T-115), each fault is told, its part is left out of a copy or
## put back to the starting value, and the copy is read again. A part is only blamed when it brings the same fault on its
## own, so that leaving it out does not make up faults elsewhere.
## shortcut: after a fault in a BASE part the later parts are not read; go on past those once each part is read on its own.
static func check_faults(draft: Dictionary, findings: Array[Dictionary]) -> void:
	var rest: Dictionary=draft.duplicate(true)
	for moved in Scenario.move_inside(rest):
		add(findings,"Crew and safety",true,L.f("%s is off the floor, at (%d, %d).",[L.t(moved.name),moved.from.x,moved.from.y]),"people")
	check_partial_geometry(rest,findings)
	var fallback: Dictionary=JSON.parse_string(Scenario.template())
	for round in MAX_FAULTS:
		var error: String=Scenario.parse(JSON.stringify(rest)).get("error","")
		if error.is_empty(): return
		if not findings.any(func(row): return row.text.ends_with(error)): fault(findings,error)
		var next: Dictionary={}
		var alone: Dictionary={}
		for key in rest: if key in BASE+BASICS: alone[key]=rest[key]
		if Scenario.parse(JSON.stringify(alone)).get("error","")==error:
			for part in BASICS.map(func(key): return [key])+[BASICS]:
				var put_back: Dictionary=rest.duplicate(true)
				for key in part: put_back[key]=fallback[key]
				if Scenario.parse(JSON.stringify(put_back)).get("error","")==error: continue
				next=put_back
				break
		else:
			for key in rest:
				if key in alone or Scenario.parse(JSON.stringify(alone.merged({key:rest[key]}))).get("error","")!=error: continue
				next=rest.duplicate(true)
				next.erase(key)
				next.erase("input_sources") # it names the other parts
				break
		if next.is_empty(): return
		rest=next

static func add(findings: Array[Dictionary], group: String, blocking: bool, text: String, action: String, tile: Vector2i=NO_TILE, index: int=-1) -> void:
	findings.append({"group":group,"blocking":blocking,"text":text,"action":action,"tile":tile,"index":index})

static func validation_target(message: String) -> Dictionary:
	var text=message.to_lower()
	if "belt" in text or "link" in text or "handoff" in text:
		return {"group":"Floor access","action":"links"}
	if "safety" in text or "incident" in text:
		return {"group":"Crew and safety","action":"safety"}
	if "packag" in text or "shipping" in text or "carrier" in text:
		return {"group":"Logistics","action":"shipping"}
	if "warehouse" in text or "rack" in text:
		return {"group":"Logistics","action":"warehouse"}
	if "dock" in text or "shipment" in text:
		return {"group":"Logistics","action":"receiving"}
	if "aisle" in text or "zone tiles" in text or "site " in text or "floor tile" in text:
		return {"group":"Floor access","action":"floor"}
	if "starting cash" in text or "stock needs" in text or "stock quantities" in text or "run length" in text:
		return {"group":"Scenario","action":"basics"}
	if "worker" in text or "availability" in text:
		return {"group":"Crew and safety","action":"source"}
	if "order" in text or "component" in text:
		return {"group":"Machines","action":"orders"}
	if "machine" in text or "station" in text:
		return {"group":"Machines","action":"stations"}
	return {"group":"Scenario","action":"source"}

static func check_partial_geometry(draft: Dictionary, findings: Array[Dictionary]) -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.workplace={}
	model.s.mode="workplace"
	if draft.has("site") and not Scenario.apply_site(model,draft.site).is_empty(): return
	if not Scenario.apply_optional_inputs(model,draft).is_empty(): return
	var stations=draft.get("stations")
	if not stations is Array or stations.size()<3 or stations.size()>32: return
	model.s.stations=[]
	for station in stations:
		var normalized=diagnostic_station(station)
		if normalized.is_empty(): return
		model.s.stations.append(normalized)
	var links=draft.get("links",[])
	var link_error=Scenario.apply_links(model,links)
	if not link_error.is_empty():
		var index: int=model.s.links.size()
		if index>0 and not model.belt_error(model.s.links.back()).is_empty(): index-=1
		if links is Array and index<links.size() and links[index] is Dictionary:
			var link: Dictionary=links[index]
			var finish=point(link.get("to"))
			add(findings,"Floor access",true,L.f("Handoff %d · %s",[index+1,L.dynamic(link_error)]),"links",finish,index)
		model.s.links=[]
	check_access(model,findings,link_error.is_empty())
	var racks=draft.get("warehouse",{})
	if racks is Dictionary and racks.get("locations",[]) is Array:
		for rack in racks.get("locations",[]):
			if not rack is Dictionary: continue
			var cell=point(rack.get("cell"))
			if not rack_reachable(model,cell):
				add(findings,"Logistics",true,"%s needs an accessible free tile away from docks and machine service points." % str(rack.get("name","Warehouse rack")),"warehouse",cell)

static func diagnostic_station(station) -> Dictionary:
	if not station is Dictionary: return {}
	var anchor=point([station.get("x"),station.get("y")])
	var kind=station.get("kind")
	var rotation=station.get("rotation",0)
	var footprint=station.get("footprint",[1,1])
	if anchor==NO_TILE or not Units.whole(kind,0,2) or not Units.whole(rotation,0,3):
		return {}
	if not footprint is Array or footprint.size()!=2 or not Units.whole(footprint[0],1,6) or not Units.whole(footprint[1],1,6):
		return {}
	var normalized={"kind":int(kind),"cell":[anchor.x,anchor.y],"rotation":int(rotation),"footprint":[int(footprint[0]),int(footprint[1])]}
	if Scenario.valid_name(station.get("name")): normalized.name=station.name
	return normalized

static func point(value) -> Vector2i:
	if not value is Array or value.size()!=2 or not Units.whole(value[0],0,Model.MAX_SITE_SIZE-1) or not Units.whole(value[1],0,Model.MAX_SITE_SIZE-1):
		return NO_TILE
	return Vector2i(int(value[0]),int(value[1]))

static func check_access(model, findings: Array[Dictionary], connected_links: bool) -> void:
	var entry: Vector2i=model.receiving_cell()
	var exit: Vector2i=model.dispatch_cell()
	var blocked_tiles: Dictionary=model.belt_occupancy()
	var ways: Dictionary=model.path_context()
	ways.single=false # one search from the entry answers for every tile
	for index in model.s.stations.size():
		var machine: Dictionary=model.s.stations[index]
		var label: String=L.t(model.station_name(machine))
		var service: Vector2i=model.service_cell(index)
		for cell in model.station_cells(machine):
			if not model.floor_has(cell) or cell==entry or cell==exit or blocked_tiles.has(cell):
				add(findings,"Floor access",true,L.f("%s has an obstructed footprint at (%d, %d).",[label,cell.x,cell.y]),"stations",cell,index)
				break
		for cell in model.station_cells(machine): blocked_tiles[cell]=true
		if not reachable(model,service,ways):
			add(findings,"Floor access",true,L.f("%s service tile (%d, %d) needs walking access to and from Receiving.",[label,service.x,service.y]),"stations",service,index)
		elif open_neighbours(model,service)<2:
			add(findings,"Floor access",false,"%s service tile has fewer than two usable exits." % label,"stations",service,index)
	if exit!=entry and not reachable(model,exit,ways):
		add(findings,"Floor access",true,L.t("Dispatch needs walking access to and from Receiving."),"floor",exit)
	for worker in model.s.workers:
		var start: Vector2i=model.cell_vec(worker.cell)
		if not reachable(model,start,ways):
			add(findings,"Crew and safety",true,L.f("%s starts on a tile without walking access to and from Receiving.",[worker.name]),"source",start)
	if not connected_links: return
	var marked=Zones.tiles(model.s.get("site",{}))
	var belt_occupancy: Dictionary=model.belt_occupancy()
	for cell in Traffic.belt_tiles(model):
		if marked.get(cell)=="aisle" and belt_occupancy.has(cell):
			add(findings,"Floor access",false,"A belt occupies marked aisle tile (%d, %d)." % [cell.x,cell.y],"links",cell,link_at(model,cell))

## Without one-way aisles a way there is also a way back.
static func reachable(model, tile: Vector2i, ways: Dictionary=model.path_context()) -> bool:
	var entry: Vector2i=model.receiving_cell()
	return (not model.blocked(tile) and not model.blocked(entry)
		and (tile==entry or (not model.route_in(ways,entry,tile).is_empty() and (ways.directions.is_empty() or not model.route_in(ways,tile,entry,false).is_empty()))))

static func rack_reachable(model, tile: Vector2i) -> bool:
	return tile!=model.receiving_cell() and tile!=model.dispatch_cell() and not model.has_service_endpoint(tile) and reachable(model,tile)

static func open_neighbours(model, tile: Vector2i) -> int:
	var exits: int=0
	for offset in Model.SERVICE_DIRECTIONS:
		if not model.blocked(tile+offset) and model.walking_step_allowed(tile,tile+offset): exits+=1
	return exits

static func link_at(model, tile: Vector2i) -> int:
	for index in model.s.links.size():
		if [tile.x,tile.y] in model.s.links[index].get("route",[]): return index
	return -1

static func check_operations(model, findings: Array[Dictionary]) -> void:
	var required: Dictionary={}
	var issues: Dictionary={}
	for job in model.s.jobs:
		for operation in job.get("route",range(Model.CORE_STAGES)):
			required[operation]=true
			if not job.has("workpiece"): continue
			var key=Vector2i(job.id,operation)
			if issues.has(key): continue
			var index: int=model.s.stations.find_custom(func(machine): return machine.kind==operation)
			var compatible: bool=model.s.stations.any(func(machine):
				return machine.kind==operation and Model.Parts.compatible(machine,job))
			if compatible or index<0: continue
			issues[key]=true
			var workpiece: Dictionary=job.workpiece
			var line="Order %d · %s needs a %s machine that fits %d kg and %d cm." % [job.id+1,job.name,Model.TYPES[operation],workpiece.kg,workpiece.cm]
			add(findings,"Machines",false,line,"stations",model.service_cell(index),index)
	for operation in required:
		# #1044: a route step with no machine of that kind at all is missing equipment, not a size mismatch.
		if not model.s.stations.any(func(machine): return machine.kind==operation):
			add(findings,"Machines",false,"No %s machine is on the floor, but an order's route needs one." % Model.TYPES[operation],"stations")
		var skilled: Array=model.s.workers.filter(func(worker): return operation in worker.skills)
		var first: int=model.s.stations.find_custom(func(machine): return machine.kind==operation)
		if skilled.is_empty():
			add(findings,"Crew and safety",false,"No worker is qualified for %s." % Model.TYPES[operation],"source",model.service_cell(first) if first>=0 else NO_TILE)
		elif skilled.size()==1:
			add(findings,"Crew and safety",false,"%s is the only worker qualified for %s." % [skilled[0].name,Model.TYPES[operation]],"source",model.cell_vec(skilled[0].cell))

static func check_logistics(model, findings: Array[Dictionary]) -> void:
	var receiving: Vector2i=model.receiving_cell()
	for shipment in model.s.supply.get("incoming",[]):
		var delta: int=shipment.units-shipment.get("expected_units",shipment.units)
		if delta==0: continue
		var line="%s at minute %d: %d units %s." % [shipment.get("supplier","Delivery"),shipment.arrival,absi(delta),"short" if delta<0 else "over"]
		add(findings,"Logistics",false,line,"receiving",receiving)
	if not model.s.has("shipping"): return
	var config: Dictionary=model.s.shipping
	var pickup: int=Model.Shipping.next_pickup(config,1)
	var horizon: int=int(model.s.workplace.get("run_minutes",Model.SHIFT_LENGTH))
	if pickup>horizon:
		add(findings,"Logistics",false,"Every carrier pickup in this run is cancelled.","shipping",model.dispatch_cell())
	elif pickup>Model.SHIFT_LENGTH:
		# #1044: a run longer than one shift still has a later pickup, so it is not "every pickup cancelled".
		add(findings,"Logistics",false,"No carrier pickup in the first shift. The first available pickup is minute %d." % pickup,"shipping",model.dispatch_cell())
	elif not config.get("cancelled_pickups",[]).is_empty():
		add(findings,"Logistics",false,"%d carrier pickups are cancelled. The first available pickup is minute %d." % [
			config.cancelled_pickups.size(),pickup],"shipping",model.dispatch_cell())

static func check_safety(model, findings: Array[Dictionary]) -> void:
	for incident in model.s.get("safety_incidents",[]):
		var station: Dictionary=model.s.stations[incident.station]
		var tile: Vector2i=model.service_cell(incident.station)
		if not incident.get("zone",[]).is_empty(): tile=model.cell_vec(incident.zone[0])
		add(findings,"Crew and safety",false,"%s at %s, minute %d. Review the stop and affected tiles." % [
			incident.hazard,model.station_name(station),incident.minute],"safety",tile)

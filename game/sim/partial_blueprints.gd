extends RefCounted

## HF-23: portable, inert design data, never live jobs, employees or incident records.
const Model=preload("res://game/sim/simulation.gd")
const Zones=preload("res://game/sim/planner_zones.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Units=preload("res://game/sim/units.gd")
const SitePlacement=preload("res://game/sim/site_placement.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const COPY_KEYS=["footprint","shape","name","process_minutes","max_workpiece","output_buffer","cost","infeed","outfeed","utilities","attachment"]

static func point(value, size: Vector2i) -> bool:
	return value is Array and value.size()==2 and Units.whole(value[0],0,size.x-1) and Units.whole(value[1],0,size.y-1)

static func vec(value: Array) -> Vector2i:
	return Vector2i(int(value[0]),int(value[1]))

static func pair(value: Vector2i) -> Array:
	return [value.x,value.y]

static func dimensions(station: Dictionary) -> Vector2i:
	var size=vec(station.get("footprint",[1,1]))
	return Vector2i(size.y,size.x) if int(station.rotation)%2 else size

static func service(station: Dictionary) -> Vector2i:
	var size=dimensions(station)
	var offset: Vector2i=Model.SERVICE_DIRECTIONS[int(station.rotation)]
	if offset==Vector2i.DOWN: offset.y=size.y
	if offset==Vector2i.RIGHT: offset.x=size.x
	if station.has("shape"):
		var along: Vector2i=Vector2i.RIGHT if offset.x==0 else Vector2i.DOWN
		var inward: Vector2i=offset-Model.SERVICE_DIRECTIONS[int(station.rotation)]
		for step in (size.x if offset.x==0 else size.y):
			if Model.shape_filled(station,inward+along*step): return vec(station.cell)+offset+along*step
	return vec(station.cell)+offset

## `only` keeps these machines by their place in the list, with the links between them and no zones.
static func capture(model, name: String, area: Rect2i, only: Array=[]) -> Dictionary:
	if area.size.x<1 or area.size.y<1 or area.position.x<0 or area.position.y<0 or area.end.x>model.site_width() or area.end.y>model.site_height(): return {}
	var result={"version":2,"partial":true,"name":name.strip_edges(),"size":pair(area.size),"stations":[],"links":[],"zones":{},"aisle_rules":[]}
	var endpoints: Dictionary={}
	for index in model.s.stations.size():
		if not only.is_empty() and index not in only: continue
		var station: Dictionary=model.s.stations[index]
		var bounds=Rect2i(model.cell_vec(station.cell),model.footprint_size(station))
		if not area.encloses(bounds): continue
		var design={"kind":int(station.kind),"cell":pair(bounds.position-area.position),"rotation":int(station.get("rotation",0))}
		for key in COPY_KEYS:
			if station.has(key): design[key]=station[key].duplicate(true) if station[key] is Array or station[key] is Dictionary else station[key]
		endpoints[service(design)+area.position]=result.stations.size()
		result.stations.append(design)
	for link in model.s.get("links",[]):
		if not endpoints.has(vec(link.from)) or not endpoints.has(vec(link.to)): continue
		var inside=area.has_point(vec(link.from)) and area.has_point(vec(link.to))
		for tile in link.get("route",[]):
			if not area.has_point(vec(tile)): inside=false
		if not inside: continue
		var design={"from":pair(vec(link.from)-area.position),"to":pair(vec(link.to)-area.position),"minutes":int(link.minutes),"capacity":int(link.capacity),"source":endpoints[vec(link.from)],"target":endpoints[vec(link.to)]}
		if link.has("route"):
			design.route=[]
			for tile in link.route: design.route.append(pair(vec(tile)-area.position))
			design.buffer=int(link.get("buffer",1))
		result.links.append(design)
	if not only.is_empty(): return result if validate(result) else {}
	for kind in model.s.get("site",{}).get("zones",{}):
		var tiles: Array=[]
		for tile in model.s.site.zones[kind]:
			if area.has_point(vec(tile)): tiles.append(pair(vec(tile)-area.position))
		if not tiles.is_empty(): result.zones[kind]=tiles
	for rule in model.s.get("site",{}).get("aisle_rules",[]):
		if area.has_point(vec(rule.tile)):
			var design: Dictionary=rule.duplicate(true)
			design.tile=pair(vec(rule.tile)-area.position)
			result.aisle_rules.append(design)
	return result if validate(result) else {}

static func validate(value) -> bool:
	if not value is Dictionary or not Units.whole(value.get("version"),2,2) or value.get("partial")!=true: return false
	if not value.get("name") is String or value.name.strip_edges().is_empty() or value.name.length()>48: return false
	if not point(value.get("size"),Vector2i.ONE*(Model.MAX_SITE_SIZE+1)): return false
	var size=vec(value.size)
	if size.x<1 or size.y<1: return false
	var stations=value.get("stations")
	if not stations is Array or stations.size()>size.x*size.y: return false
	var occupied: Dictionary={}
	for station in stations:
		if not station is Dictionary or not point(station.get("cell"),size) or not Units.whole(station.get("kind"),0,Model.TYPES.size()-1) or not Units.whole(station.get("rotation"),0,3): return false
		if not Model.valid_station_record(station) or not Model.MachineServices.valid_station(station): return false
		if station.has("shape") and not Model.valid_shape(station.shape,station.get("footprint",[1,1])): return false
		if station.has("footprint") and (not point(station.footprint,Vector2i(7,7)) or station.footprint[0]<1 or station.footprint[1]<1): return false
		if station.has("cost") and not Units.whole(station.cost,1,1000000): return false
		if station.has("output_buffer") and not Units.whole(station.output_buffer,0,8): return false
		if station.has("max_workpiece"):
			var workpiece=station.max_workpiece
			if not workpiece is Dictionary or not Units.whole(workpiece.get("kg"),1,10000) or not Units.whole(workpiece.get("cm"),1,2000): return false
		var bounds=Rect2i(vec(station.cell),dimensions(station))
		if not Rect2i(Vector2i.ZERO,size).encloses(bounds): return false
		for y in range(bounds.position.y,bounds.end.y):
			for x in range(bounds.position.x,bounds.end.x):
				var tile=Vector2i(x,y)
				if occupied.has(tile): return false
				occupied[tile]=true
	var zones=value.get("zones")
	var rules=value.get("aisle_rules")
	if not zones is Dictionary or not rules is Array: return false
	if Zones.parse({"width":size.x,"height":size.y,"zones":zones,"aisle_rules":rules}).has("error"): return false
	if stations.is_empty() and zones.is_empty(): return false
	var links=value.get("links")
	if not links is Array or links.size()>32: return false
	var seen: Dictionary={}
	for link in links:
		if not link is Dictionary or not Units.whole(link.get("source"),0,stations.size()-1) or not Units.whole(link.get("target"),0,stations.size()-1): return false
		if not point(link.get("from"),size) or not point(link.get("to"),size) or link.from==link.to: return false
		if vec(link.from)!=service(stations[int(link.source)]) or vec(link.to)!=service(stations[int(link.target)]): return false
		if not Units.whole(link.get("minutes"),1,220) or not Units.whole(link.get("capacity"),1,8): return false
		var key=str(link.from)+":"+str(link.to)
		if seen.has(key): return false
		seen[key]=true
		if link.has("route"):
			if not link.route is Array or link.route.size()<3 or link.route.size()>size.x*size.y or not Units.whole(link.get("buffer",1),1,8): return false
			for tile in link.route:
				if not point(tile,size): return false
	return true

static func rotated_point(tile: Vector2i, size: Vector2i) -> Vector2i:
	return Vector2i(size.y-1-tile.y,tile.x)

static func rotate(blueprint: Dictionary, quarter_turns: int=1) -> Dictionary:
	if not validate(blueprint): return {}
	var result: Dictionary=blueprint.duplicate(true)
	for turn in posmod(quarter_turns,4):
		var size=vec(result.size)
		for station in result.stations:
			var extent=dimensions(station)
			station.cell=pair(rotated_point(vec(station.cell)+Vector2i(0,extent.y-1),size))
			station.rotation=(int(station.rotation)+1)%4
		for kind in result.zones:
			result.zones[kind]=result.zones[kind].map(func(tile): return pair(rotated_point(vec(tile),size)))
		for rule in result.aisle_rules:
			rule.tile=pair(rotated_point(vec(rule.tile),size))
			if rule.direction!="both": rule.direction={"north":"east","east":"south","south":"west","west":"north"}[rule.direction]
		for link in result.links:
			link.from=pair(service(result.stations[int(link.source)]))
			link.to=pair(service(result.stations[int(link.target)]))
			if link.has("route"):
				link.route=link.route.map(func(tile): return pair(rotated_point(vec(tile),size)))
				# Non-square service corners can move relative to their rotated footprint.
				# The placement validator rejects an incompatible physical route atomically.
				link.route[0]=link.from.duplicate()
				link.route[-1]=link.to.duplicate()
		result.size=[size.y,size.x]
	return result if validate(result) else {}

## The machine the floor sells for this one of a blueprint (#1910): at the catalogue's pace, as a machine bought alone,
## whatever a plan or a changed machine says. Without a row in the catalogue it is the plain one of its kind.
## A bigger output buffer (0 has no end) or workpiece limit than the catalogue's is not sold with it; a smaller one stays.
static func sold(station: Dictionary) -> Dictionary:
	var machine: Dictionary=station.duplicate(true)
	machine.erase("process_minutes")
	for row in Catalogue.machines(int(station.kind)):
		if row.name==station.get("name",""): 
			var most: int=clampi(int(row.output_buffer),0,8)
			var buffer: int=int(machine.get("output_buffer",0))
			var limit: Dictionary=machine.get("max_workpiece",{})
			machine.merge({"process_minutes":int(row.minutes),"cost":Catalogue.game_price(row),
				"output_buffer":most if buffer==0 or most>0 and buffer>most else buffer,
				"max_workpiece":{"kg":mini(int(limit.get("kg",row.max_kg)),int(row.max_kg)),"cm":mini(int(limit.get("cm",row.max_cm)),int(row.max_cm))}},true)
	return machine

## How many machines of a blueprint work at another pace once they are bought.
static func retimed(model, blueprint: Dictionary) -> int:
	var rates: Array=model.s.get("workplace",{}).get("process_minutes",[])
	return blueprint.stations.filter(func(station):
		var kind: int=int(station.kind)
		return station.has("process_minutes") and int(station.process_minutes)!=int(sold(station).get("process_minutes",rates[kind] if kind<rates.size() else model.DURATIONS[kind]))).size()

## How many machines of a blueprint lose a bigger output buffer or workpiece limit once they are bought.
static func relimited(blueprint: Dictionary) -> int:
	return blueprint.stations.filter(func(station):
		var bought: Dictionary=sold(station)
		var limit: Dictionary=station.get("max_workpiece",{})
		return station.has("output_buffer") and int(station.output_buffer)!=int(bought.output_buffer) or not limit.is_empty() and (int(limit.kg)!=int(bought.max_workpiece.kg) or int(limit.cm)!=int(bought.max_workpiece.cm))).size()

## What the player reads before buying about machines that differ from the ones in the plan.
static func sold_note(model, blueprint: Dictionary) -> Array:
	return [["Machines that get the catalogue's working time: %d.",retimed(model,blueprint)],["Machines that get the catalogue's output buffer and workpiece limit: %d.",relimited(blueprint)]].filter(func(line): return line[1]>0)

static func cost(model, blueprint: Dictionary) -> int:
	if not validate(blueprint): return 0
	var total=0
	for station in blueprint.stations.map(sold): total+=int(station.get("cost",model.PRICES[int(station.kind)]))
	return total

static func paste(model, blueprint: Dictionary, anchor: Vector2i) -> String:
	if not validate(blueprint): return "Blueprint is missing or invalid."
	if model.shift_ended(): return model.layout_closed()
	var area=Rect2i(anchor,vec(blueprint.size))
	if not Rect2i(Vector2i.ZERO,Vector2i(model.site_width(),model.site_height())).encloses(area): return "Blueprint selection extends outside the floor."
	var staged=model.copy_model()
	var before_stations: Array=model.s.stations.duplicate(true)
	var before_context=model.layout_context()
	var before_cash: float=model.s.cash
	for station in blueprint.stations.map(sold):
		var message: String=SitePlacement.machine_blocker(staged,anchor+vec(station.cell),int(station.rotation),vec(station.get("footprint",[1,1])))
		if message.is_empty(): message=staged.place(int(station.kind),anchor+vec(station.cell),-1,int(station.rotation),false,vec(station.get("footprint",[1,1])),int(station.get("cost",-1)))
		if not message.begins_with("Layout updated"): return "Blueprint could not be placed: "+message
		for key in COPY_KEYS:
			if station.has(key): staged.s.stations.back()[key]=station[key].duplicate(true) if station[key] is Array or station[key] is Dictionary else station[key]
	if not blueprint.zones.is_empty():
		if not staged.s.has("site"): staged.s.site={"width":staged.site_width(),"height":staged.site_height(),"receiving":pair(staged.receiving_cell())}
		var assigned=Zones.tiles(staged.s.site)
		for kind in blueprint.zones:
			for tile in blueprint.zones[kind]:
				var destination=anchor+vec(tile)
				if not staged.floor_has(destination) or assigned.has(destination): return "Blueprint zones need unmarked floor tiles."
				Zones.set_tile(staged.s.site,destination,kind)
		for rule in blueprint.aisle_rules: Zones.set_rule(staged.s.site,anchor+vec(rule.tile),rule.direction,int(rule.width))
	var links: Array=staged.s.get("links",[]).duplicate(true)
	for link in blueprint.links:
		var design: Dictionary=link.duplicate(true)
		design.from=pair(anchor+vec(link.from))
		design.to=pair(anchor+vec(link.to))
		if design.has("route"): design.route=design.route.map(func(tile): return pair(anchor+vec(tile)))
		design.erase("source")
		design.erase("target")
		links.append(design)
	if not blueprint.links.is_empty():
		var error: String=Scenario.apply_links(staged,links)
		if error.is_empty(): error=SitePlacement.belt_blocker(staged,staged.s.links.slice(-blueprint.links.size()))
		if not error.is_empty(): return "Blueprint could not be placed: "+error
	if not staged.valid_layout() or not staged.validate_state(): return "Blueprint would block access or create an invalid factory."
	model.adopt(staged)
	model.record_layout(before_stations,before_cash-model.s.cash)
	model.layout_history.back().context_before=before_context
	model.layout_history.back().context_after=model.layout_context()
	model.replan_travel()
	model.log_event("Placed %s (%d machines)." % [blueprint.name,blueprint.stations.size()])
	return ""

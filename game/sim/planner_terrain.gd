extends RefCounted

## Authored measured ground geometry. Vehicle limits below are game assumptions,
## not manufacturer specifications or real-factory safety certification.
const Equipment=preload("res://game/sim/equipment_profiles.gd")
const GRADE_LIMITS={"h00":5.0,"h01":8.0,"h05":3.0,"h06":10.0}
const INDOOR_UNITS=["h01","h02","h04","h05"]
const DIRECTIONS=["east","west","north","south"]

static func whole(value, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value==floor(value) and value>=low and value<=high

static func parse(site: Dictionary) -> Dictionary:
	var records=site.get("terrain",[])
	if not records is Array or records.size()>64: return {"error":"Use up to 64 yard or ramp regions."}
	if records.is_empty(): return {"terrain":[]}
	if not whole(site.get("tile_cm"),25,500): return {"error":"Set a measured tile size before adding yards or ramps."}
	if not whole(site.get("width"),4,24) or not whole(site.get("height"),4,24): return {"error":"Terrain requires a valid measured site."}
	var occupied: Dictionary={}
	var normalized: Array=[]
	var mask=site.get("mask",[])
	if not mask is Array or (not mask.is_empty() and mask.size()!=int(site.height)): return {"error":"Repair the floor mask before editing terrain."}
	for record in records:
		if not record is Dictionary or record.get("kind") not in ["yard","ramp"] or record.get("surface") not in ["paved","gravel"]: return {"error":"Choose a paved or gravel yard or ramp."}
		var name=record.get("name")
		if not name is String or name.strip_edges().is_empty() or name.length()>48 or "\n" in name or "\r" in name: return {"error":"Terrain needs a name of 1 to 48 characters."}
		var bounds=record.get("bounds")
		if not bounds is Array or bounds.size()!=4 or not whole(bounds[0],0,int(site.width)-1) or not whole(bounds[1],0,int(site.height)-1) or not whole(bounds[2],1,int(site.width)) or not whole(bounds[3],1,int(site.height)): return {"error":"Terrain bounds need whole x, y, width and depth values inside the site."}
		var area=Rect2i(int(bounds[0]),int(bounds[1]),int(bounds[2]),int(bounds[3]))
		if area.end.x>int(site.width) or area.end.y>int(site.height): return {"error":"Terrain bounds extend outside the site."}
		var item={"name":name.strip_edges(),"kind":record.kind,"surface":record.surface,"bounds":bounds.map(func(v): return int(v))}
		if record.kind=="ramp":
			if record.get("direction") not in DIRECTIONS or not whole(record.get("rise_cm"),1,500): return {"error":"Ramps need a cardinal direction and a rise from 1 to 500 cm."}
			item.direction=record.direction
			item.rise_cm=int(record.rise_cm)
			if grade(site,item)>50.0: return {"error":"Ramp rise exceeds half its measured run."}
		for y in range(area.position.y,area.end.y):
			for x in range(area.position.x,area.end.x):
				var tile=Vector2i(x,y)
				if occupied.has(tile): return {"error":"Yard and ramp regions cannot overlap."}
				if not mask.is_empty() and (not mask[y] is String or mask[y].length()!=int(site.width) or mask[y][x]!="."): return {"error":"Terrain must be on passable floor tiles."}
				occupied[tile]=true
		normalized.append(item)
	return {"terrain":normalized}

static func grade(site: Dictionary, record: Dictionary) -> float:
	if record.get("kind")!="ramp" or not whole(site.get("tile_cm"),25,500): return 0.0
	var along: int=int(record.bounds[2]) if record.direction in ["east","west"] else int(record.bounds[3])
	return float(record.rise_cm)*100.0/(along*int(site.tile_cm))

static func width_cm(site: Dictionary, record: Dictionary) -> int:
	var across: int=int(record.bounds[3]) if record.get("direction") in ["east","west"] else int(record.bounds[2])
	return across*int(site.get("tile_cm",0))

static func set_region(site: Dictionary, record: Dictionary, index: int=-1) -> String:
	var candidate: Dictionary=site.duplicate(true)
	var records=candidate.get("terrain",[])
	if not records is Array or index < -1 or index>=records.size(): return "Choose an existing terrain region or add a new one."
	if index<0: records.append(record.duplicate(true))
	else: records[index]=record.duplicate(true)
	candidate.terrain=records
	var result=parse(candidate)
	if result.has("error"): return result.error
	site.terrain=result.terrain
	return ""

static func remove_region(site: Dictionary, index: int) -> bool:
	var records=site.get("terrain",[])
	if not records is Array or index<0 or index>=records.size(): return false
	records.remove_at(index)
	if records.is_empty(): site.erase("terrain")
	return true

## Drop whole regions cut by a resize, preserving authored rise/run proportions.
static func crop(site: Dictionary) -> void:
	if not site.get("terrain") is Array: return
	site.terrain=site.terrain.filter(func(record): return int(record.bounds[0])+int(record.bounds[2])<=int(site.width) and int(record.bounds[1])+int(record.bounds[3])<=int(site.height))
	if site.terrain.is_empty(): site.erase("terrain")

static func tiles(site: Dictionary) -> Dictionary:
	var result: Dictionary={}
	for record in site.get("terrain",[]):
		var b: Array=record.bounds
		for y in range(int(b[1]),int(b[1])+int(b[3])):
			for x in range(int(b[0]),int(b[0])+int(b[2])): result[Vector2i(x,y)]=record
	return result

static func grade_limit(type: String) -> float:
	for profile in Equipment.FLEET_TYPES:
		if Equipment.FLEET_TYPES[profile]==type: return float(Equipment.PROFILES[profile].max_grade_percent)
	return float(GRADE_LIMITS.get(type,0.0))

static func step_reason(site: Dictionary, terrain: Dictionary, entry: Dictionary, from: Vector2i, to: Vector2i) -> String:
	for tile in [from,to]:
		if not terrain.has(tile): continue
		var record: Dictionary=terrain[tile]
		if record.surface=="gravel" and entry.get("id") in INDOOR_UNITS: return "This unit requires a paved surface in the game model."
		if record.kind!="ramp": continue
		if grade(site,record)>grade_limit(str(entry.get("id","")))+0.0001: return "Ramp grade exceeds this unit's game-model limit."
		if int(entry.get("width_cm",0))>width_cm(site,record): return "The ramp is narrower than this handling unit."
		var step=to-from
		if (record.direction in ["east","west"] and step.y!=0) or (record.direction in ["north","south"] and step.x!=0): return "Travel along the ramp direction; cross-slope travel is blocked."
	return ""

static func assess(model, vehicle_type: String, target: Vector2i, kg: int=1, cm: int=120, width: int=0) -> Dictionary:
	var entry: Dictionary=model.Vehicles.row(vehicle_type)
	var result={"ok":false,"reason":"","grade_limit":grade_limit(vehicle_type),"route":[]}
	var parsed=parse(model.s.get("site",{}))
	if parsed.has("error"):
		result.reason=parsed.error
		return result
	var unsuitable: String=model.Vehicles.suitability(entry,kg,cm,0.0)
	if not unsuitable.is_empty():
		result.reason=unsuitable
		return result
	if kg<1 or cm<1:
		result.reason="Enter a positive load weight and length."
		return result
	entry=model.Vehicles.loaded_entry(entry,{"width_cm":width})
	var copy=model.copy_model()
	if not copy.s.has("fleet"): copy.s.fleet={"walkways":[],"crossings":[],"lanes":[]}
	var rules: Dictionary=model.Vehicles.floor_rules(copy)
	var start: Vector2i=copy.receiving_cell()
	if not copy.floor_has(target) or copy.blocked(target):
		result.reason="Choose an open machine service or destination tile."
		return result
	var route: Array=model.Vehicles.route(copy,rules,entry,start,target)
	if start!=target and route.is_empty():
		var without_terrain: Dictionary=rules.duplicate(true)
		without_terrain.terrain={}
		var unrestricted: Array=model.Vehicles.route(copy,without_terrain,entry,start,target)
		var previous=start
		for tile in unrestricted:
			var reason=step_reason(copy.s.get("site",{}),rules.terrain,entry,previous,tile)
			if not reason.is_empty():
				result.reason=reason
				return result
			previous=tile
		result.reason="No vehicle route satisfies floor, clearance and lane rules."
		return result
	result.ok=true
	result.reason="Vehicle route fits the authored terrain and game-model limits."
	result.route=route.map(func(tile): return [tile.x,tile.y])
	return result

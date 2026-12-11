extends RefCounted

const Zones=preload("res://game/sim/planner_zones.gd")
const SiteAreas=preload("res://game/sim/site_areas.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")

# Preset footprints are editable starting examples, expressed in tiles.
const AREAS=[
	["Sheet stock",2,3,"storage"],["Bar stock",1,4,"storage"],["Component bins",2,2,"storage"],
	["Bulk pallet storage",3,3,"storage"],["Tool crib",2,2,"storage"],["Consumables store",2,1,"storage"],
	["Finished goods",3,2,"storage"],["Quarantine buffer",2,2,"storage"],["Return stock",1,2,"storage"],
	["Spare parts cage",1,2,"storage"],["Packaging store",2,2,"storage"],["Kitting lane",2,3,"storage"],
	["Receiving staging",3,2,"handoff"],["Putaway staging",2,2,"handoff"],["Assembly feed",2,2,"handoff"],
	["Bench handoff",1,2,"handoff"],["Line-side WIP",3,1,"handoff"],["Inspection queue",2,1,"handoff"],
	["Rework staging",2,2,"handoff"],["Packing queue",2,2,"handoff"],["Dispatch staging",3,2,"handoff"],
	["Carrier consolidation",3,3,"handoff"],["Oversize staging",3,4,"handoff"],["Finished batch transfer",1,3,"handoff"],
	["Pedestrian aisle",1,4,"aisle"],["Main walkway",2,5,"aisle"],["Cross aisle",4,1,"aisle"],
	["Equipment aisle",2,4,"aisle"],["Service approach",1,3,"aisle"],["Dock access lane",3,4,"aisle"]
]

static func apply(draft: Dictionary,index: int,anchor: Vector2i,rotate: bool) -> Dictionary:
	if index<0 or index>=AREAS.size(): return {"error":"Choose an area template."}
	var data: Array=AREAS[index]
	var width: int=data[2] if rotate else data[1]
	var height: int=data[1] if rotate else data[2]
	var candidate: Dictionary=draft.duplicate(true)
	var site: Dictionary=candidate.site
	var existing=Zones.parse(site)
	if existing.has("error"): return existing
	var opening=Scenario.parse(JSON.stringify(candidate))
	if opening.has("error"): return opening
	var occupied=Zones.tiles({"zones":existing.zones})
	var model=opening.model
	var mask: Array=site.get("mask",[])
	# HF-22 (sweep): compare dock tiles as integer cells; JSON-parsed drafts hold floats, so the
	# earlier array comparison never matched and a template could cover receiving or dispatch.
	var docks: Array=[dock_cell(site.get("receiving",[-1,-1])),dock_cell(site.get("dispatch",site.get("receiving",[-1,-1])))]
	var covered: Array=[]
	for y in range(anchor.y,anchor.y+height):
		for x in range(anchor.x,anchor.x+width):
			var cell=Vector2i(x,y)
			if x<0 or y<0 or x>=site.width or y>=site.height or (not mask.is_empty() and mask[y][x]!="."):
				return {"error":"The template must fit entirely on floor tiles."}
			if model.blocked(cell): return {"error":"The template overlaps a machine or belt footprint."}
			if occupied.has(cell) or cell in docks:
				return {"error":"The template overlaps an existing area or dock."}
			Zones.set_tile(site,cell,data[3])
			covered.append([x,y])
	var areas: Array=site.get("areas",[])
	if areas.size()>=SiteAreas.MAX_AREAS: return {"error":"A site holds up to 32 named areas."}
	areas.append(SiteAreas.from_template(site,data[0],data[3],covered))
	site.areas=areas
	var checked=Scenario.parse(JSON.stringify(candidate))
	if checked.has("error"): return checked
	return {"draft":candidate}

static func dock_cell(point) -> Vector2i:
	if not point is Array or point.size()!=2: return Vector2i(-1,-1)
	return Vector2i(int(point[0]),int(point[1]))

extends RefCounted

## HF-22 (sweep): what each area is for and who and what may use it, read from the same site
## geometry the planner draws (planner_zones.gd storage/handoff/aisle tiles, warehouse racks,
## receiving and dispatch). Every area kind has a purpose, allowed stock, a unit capacity per tile,
## permitted people and equipment and the tasks done there. location() gives the hierarchy from
## building to area to rack and bin; occupancy() counts the people and batches standing in an area
## so a view can show tasks and people occupying it. Read-only.

const Zones=preload("res://game/sim/planner_zones.gd")
const PROFILES := {
	"storage":{"purpose":"Hold stock between deliveries and use","stock":["raw","components","finished","quarantine","returns","tools"],
		"units_per_tile":8,"people":["handlers","operators","quality"],"equipment":["pedestrian","cart","pallet jack","forklift"],
		"tasks":["putaway","picking","cycle count"]},
	"handoff":{"purpose":"Stage work between steps","stock":["components","wip","finished"],"units_per_tile":2,
		"people":["handlers","operators","quality"],"equipment":["pedestrian","cart","pallet jack"],"tasks":["staging","handoff","packing"]},
	"aisle":{"purpose":"Keep people and equipment moving","stock":[],"units_per_tile":0,
		"people":["handlers","operators","quality","maintenance","supervisors"],"equipment":["pedestrian","cart","pallet jack","forklift","tugger"],
		"tasks":["travel"]},
	"receiving":{"purpose":"Unload, check in and inspect deliveries","stock":["raw","components","quarantine"],"units_per_tile":16,
		"people":["handlers","quality"],"equipment":["pedestrian","cart","pallet jack","forklift"],"tasks":["unloading","check-in","inspection"]},
	"dispatch":{"purpose":"Stage, load and ship finished work","stock":["finished"],"units_per_tile":16,
		"people":["handlers"],"equipment":["pedestrian","cart","pallet jack","forklift"],"tasks":["staging","loading","dispatch"]},
	"floor":{"purpose":"Open floor","stock":["wip"],"units_per_tile":1,"people":["handlers","operators","quality","maintenance","supervisors"],
		"equipment":["pedestrian","cart","pallet jack","forklift"],"tasks":["work"]},
}
## Template names in planner_area_templates.gd that narrow the storage stock they allow.
const TEMPLATE_STOCK := {
	"Quarantine buffer":["quarantine"],"Return stock":["returns"],"Finished goods":["finished"],"Tool crib":["tools"],
	"Spare parts cage":["tools"],"Sheet stock":["raw"],"Bar stock":["raw"],"Component bins":["components"],"Kitting lane":["components"],
}

static func kind_at(model, cell: Vector2i) -> String:
	if cell==model.receiving_cell(): return "receiving"
	if cell==model.dispatch_cell(): return "dispatch"
	var site: Dictionary=model.s.get("site",{})
	var zones: Dictionary=site.get("zones",{}) if site.get("zones",{}) is Dictionary else {}
	for kind in zones:
		for point in zones[kind]:
			if point is Array and point.size()==2 and int(point[0])==cell.x and int(point[1])==cell.y: return str(kind)
	return "floor"

static func profile(kind: String, template: String="") -> Dictionary:
	var row: Dictionary=PROFILES.get(kind,PROFILES.floor).duplicate(true)
	if template!="" and TEMPLATE_STOCK.has(template) and kind=="storage": row.stock=TEMPLATE_STOCK[template].duplicate()
	row.kind=kind
	return row

## Empty when the stock kind, role and equipment are all permitted at the cell, else the reason.
static func check(model, cell: Vector2i, stock: String="", role: String="", equipment: String="", template: String="") -> String:
	var kind: String=kind_at(model,cell)
	var rules: Dictionary=profile(kind,template)
	var label: String=Zones.LABELS.get(kind,kind.capitalize())
	if not stock.is_empty() and stock not in rules.stock:
		return "%s does not hold %s stock%s." % [label,stock,"" if rules.stock.is_empty() else " (it holds %s)" % ", ".join(rules.stock)]
	if not role.is_empty() and role not in rules.people: return "%s is not a place for %s." % [label,role]
	if not equipment.is_empty() and equipment not in rules.equipment: return "%s does not allow %s traffic." % [label,equipment]
	return ""

## Connected tiles of the same kind around a cell (4-neighbour), the area a player sees.
static func area_tiles(model, cell: Vector2i) -> Array:
	var kind: String=kind_at(model,cell)
	if kind in ["receiving","dispatch","floor"]: return [cell]
	var seen: Dictionary={cell:true}
	var queue: Array=[cell]
	var steps: Array=[Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]
	while not queue.is_empty() and seen.size()<576:
		var here: Vector2i=queue.pop_front()
		for step in steps:
			var next: Vector2i=here+step
			if seen.has(next) or kind_at(model,next)!=kind: continue
			seen[next]=true
			queue.append(next)
	return seen.keys()

static func capacity(model, cell: Vector2i, template: String="") -> int:
	return area_tiles(model,cell).size()*int(profile(kind_at(model,cell),template).units_per_tile)

## Building › area › rack › bin for a cell. Racks come from the warehouse; a rack's bins are its
## capacity slots, so bin is the next free slot when stock is put away.
static func location(model, cell: Vector2i) -> Dictionary:
	var site_name: String=str(model.s.get("workplace",{}).get("name","Factory"))
	var kind: String=kind_at(model,cell)
	var path: Array=[site_name,Zones.LABELS.get(kind,kind.capitalize()) if kind in Zones.LABELS else kind.capitalize()]
	var rack: Dictionary={}
	for entry in model.s.get("supply",{}).get("warehouse",{}).get("locations",[]):
		if int(entry.cell[0])==cell.x and int(entry.cell[1])==cell.y: rack=entry
	if not rack.is_empty():
		path.append(str(rack.name))
		var used: int=int(rack.get("used",rack.get("units",0)))
		path.append("Bin %d of %d" % [mini(used+1,int(rack.capacity)),int(rack.capacity)])
	return {"path":path,"text":" › ".join(path),"kind":kind,"tile":[cell.x,cell.y]}

## People and batches standing in the area around a cell, with what they are doing.
static func occupancy(model, cell: Vector2i) -> Dictionary:
	var tiles: Dictionary={}
	for tile in area_tiles(model,cell): tiles[tile]=true
	var people: Array=[]
	for worker in model.s.workers:
		if worker.has("departed"): continue
		if tiles.has(model.cell_vec(worker.cell)): people.append({"name":worker.name,"task":str(worker.task)})
	var batches: Array=[]
	for job in model.s.jobs:
		if job.status in ["Delivered","Consumed","Scheduled","Backlog","In transit"]: continue
		if job.has("cell") and tiles.has(model.cell_vec(job.cell)): batches.append({"id":int(job.id),"status":str(job.status)})
	var rules: Dictionary=profile(kind_at(model,cell))
	var units: int=batches.size()
	var cap: int=tiles.size()*int(rules.units_per_tile)
	return {"kind":rules.kind,"purpose":rules.purpose,"tiles":tiles.size(),"people":people,"batches":batches,
		"capacity":cap,"over_capacity":cap>0 and units>cap or (cap==0 and units>0 and rules.kind=="aisle"),
		"text":"%s · %d people · %d batches%s" % [rules.purpose,people.size(),batches.size(),(" of %d" % cap) if cap>0 else ""]}

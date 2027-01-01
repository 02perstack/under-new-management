extends RefCounted
## ACC-050..ACC-054: place, move and dismantle every non-machine workplace-catalogue item from
## the Build screen at its real footprint and price, with its effect working in the simulation.
##
## State (JSON-safe, saved with save format 3, validated by valid()):
##   s.site_items      [{uid, id, section, cell [x,y], rotation 0-3, size [w,h] tiles, cost, effect, link?}]
##   s.site_item_next  next uid
##   s.site_base       originals of the scenario values that placed items add to (shipping, fleet marks)
##
## Effects (the `effect` field; "none" means the item is placed and priced but this site has nothing for
## it to change, which the Build screen says before purchase):
##   rack      storage on a site with a warehouse: a warehouse rack location (slots x UNITS_PER_SLOT
##             units) whose pick face is the access tile in front of the item
##   staging   finished-goods bay (s11) / outbound staging lane (p05) on a shipping site: + staging slots
##   packing   packing benches p00-p04 on a shipping site: add or upgrade the Carton/Pallet/Crate packing
##             profile (heavier, longer, faster); weigh-and-label (p03) takes 1 minute off every profile
##   carrier   own box truck (p06) / trailer (p07) parked at an outbound or shared door: + carrier slots
##   unit      handling h00-h06: a fleet unit in vehicles.gd parked (home) on its tile
##   crane     overhead crane runway bay (h07) and jib crane (h08): the crane rule in crane_zones.gd
##   dock      dock doors y00-y02 on an outer wall: fleet dock doors (vehicles.gd door rules)
##   leveller  dock leveller y03 in front of a door: pallet trucks cross the levelled dock without slowing
##   room      rooms r00-r15: a planner room with that catalogue kind (room_abilities.gd)
##   wall      wall section y06: the tiles become walls in the site mask and structure
##   walkway   pedestrian walkway y07: fleet walkways (powered vehicles keep off except at crossings)
##   lane      vehicle lane y08: fleet lanes; laid over a walkway it becomes a marked crossing
## Placed racks, packing benches, the jib crane, conveyors and the gatehouse are obstacles: people and
## vehicles keep a reachable access tile in front of each, and every service tile, worker, batch, rack,
## door and unit stays reachable from receiving (the same rule machines follow). Dismantling refunds
## REFUND_PERCENT of the price, exactly like machines; moving costs MOVE_COST like a machine relocation.
## Undo and redo share one order with machine layout edits (undo/redo below).

const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Zones=preload("res://game/sim/planner_zones.gd")
const Structure=preload("res://game/sim/planner_structure.gd")
const Cranes=preload("res://game/sim/crane_zones.gd")
const L=preload("res://game/ui/localization.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const Units=preload("res://game/sim/units.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")

const SECTIONS=["storage","handling","packing","rooms","site"]
const EFFECTS=["none","rack","staging","packing","carrier","unit","crane","dock","leveller","room","wall","walkway","lane"]
const REFUND_PERCENT=40
const MOVE_COST=100
const MAX_ITEMS=160
const MAX_AREA=12
const UNITS_PER_SLOT=8
const MAX_SITE=24
const HISTORY_LIMIT=32
const MAX_UNITS=12
const MAX_DOCKS=8
const MAX_ROOMS=16
const MAX_RACKS=8
const SERVICE=[Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT]

## id -> [layer, footprint w, h (tiles, default for areas), reference cost $, per-tile reference $].
## Footprints match the real-scale sprites (floor_art item_size); a 2 m tile is the catalogue default.
## layer: object (blocks the floor), floor (painted/flat), unit, door, zone (room), overhead, truck, wall.
const SPECS={
	"s00":["object",2,1,1200,0],"s01":["object",3,2,9000,0],"s02":["object",3,1,4500,0],"s03":["object",2,1,3800,0],
	"s04":["object",1,1,400,0],"s05":["object",2,1,2600,0],"s06":["object",3,2,28000,0],"s07":["object",3,1,300,0],
	"s08":["object",1,1,2200,0],"s09":["object",2,1,1800,0],"s10":["object",1,1,1600,0],"s11":["object",2,2,600,0],
	"h00":["unit",1,1,250,0],"h01":["unit",1,1,600,0],"h02":["unit",1,1,4500,0],"h03":["unit",1,1,28000,0],
	"h04":["unit",1,1,38000,0],"h05":["unit",1,1,32000,0],"h06":["unit",1,1,24000,0],
	"h07":["overhead",6,9,60000,600],"h08":["object",2,1,6500,0],"h09":["object",1,1,900,0],
	"p00":["object",1,1,1400,0],"p01":["object",2,2,6000,0],"p02":["object",2,2,9000,0],"p03":["object",1,1,5500,0],
	"p04":["object",2,1,7500,0],"p05":["object",3,1,400,0],"p06":["truck",1,1,55000,0],"p07":["truck",1,1,38000,0],
	"r00":["zone",3,2,4000,400],"r01":["zone",2,2,6000,400],"r02":["zone",1,1,2500,400],"r03":["zone",2,2,7000,400],
	"r04":["zone",2,2,5000,400],"r05":["zone",2,2,5500,400],"r06":["zone",3,2,6000,400],"r07":["zone",1,1,800,400],
	"r08":["zone",3,2,24000,400],"r09":["zone",2,2,3000,400],"r10":["zone",3,2,9000,400],"r11":["zone",2,2,4500,400],
	"r12":["zone",2,2,2000,400],"r13":["zone",2,2,2500,400],"r14":["zone",2,2,3500,400],"r15":["zone",3,3,30000,400],
	"y00":["door",2,1,14000,0],"y01":["door",2,1,14000,0],"y02":["door",2,1,14000,0],"y03":["floor",2,2,9500,0],
	"y04":["floor",9,2,2000,0],"y05":["object",2,2,18000,0],"y06":["wall",2,1,2400,0],"y07":["floor",1,1,0,150],"y08":["floor",1,1,0,200]
}
## Areas the player sizes with [ and ] (rooms, crane runway bay, walkways and lanes).
const RESIZABLE_LAYERS=["zone","overhead"]
const RESIZABLE_IDS=["y07","y08"]
const STAGING_SLOTS={"s11":12,"p05":3}
const CARRIER_SLOTS={"p06":4,"p07":13}
const PACKING_FORMATS={"p00":"Carton","p01":"Crate","p02":"Pallet","p04":"Pallet"}
const ROOM_PURPOSE={"r00":"break","r04":"office"}
const DOOR_DIRECTION={"y00":"in","y01":"out","y02":"both"}

## Player-facing text keys (English is the key; L.f translates the template before filling it). Money
## placeholders take L.money(value); Spanish lives in localization_es.gd PLACE.
const TEXT={
	"tab_subtitle":"%d items · placed on the floor at real size",
	"place_help":"Choose a floor tile next. R rotates, [ and ] resize rooms and areas, Escape cancels.",
	"placing":"Placing %s (%d × %d tiles) for %s. Click a tile or press %s for the floor cursor; R rotates, [ ] resize.",
	"ready":"Fits. %s · Enter or click places · R rotates",
	"selected":"%s selected · Delete dismantles for a %s refund · M moves it (%s)",
	"room_selected":"%s selected · click it again or press Delete for room works: resize, renovate, demolish · M moves it (%s)",
	"moving":"Moving %s · click its new tile · R rotates · Escape cancels",
	"effect":"Effect: %s",
	"planner":"Open site planner…",
	"blocked":"Blocked: %s"
}

static func history(model) -> Array:
	if not model.has_meta("site_history"): model.set_meta("site_history",[])
	return model.get_meta("site_history")

static func redo_stack(model) -> Array:
	if not model.has_meta("site_redo"): model.set_meta("site_redo",[])
	return model.get_meta("site_redo")


# ------------------------------------------------------------------ catalogue facts

static func row(id: String) -> Dictionary:
	for section in SECTIONS:
		for entry in Catalogue.data().get(section,[]):
			if entry.get("id")==id: return entry.merged({"section":section})
	return {}

static func placeable(id: String) -> bool:
	return SPECS.has(id) and not row(id).is_empty()

static func layer(id: String) -> String:
	return str(SPECS.get(id,["none"])[0])

static func resizable(id: String) -> bool:
	return layer(id) in RESIZABLE_LAYERS or id in RESIZABLE_IDS

static func default_size(id: String) -> Vector2i:
	var spec: Array=SPECS.get(id,["",1,1])
	return Vector2i(int(spec[1]),int(spec[2]))

## Footprint in tiles for a rotation: odd rotations turn the item a quarter.
static func footprint(id: String, rotation: int, size: Vector2i=Vector2i.ZERO) -> Vector2i:
	var dims: Vector2i=size if resizable(id) and size.x>0 and size.y>0 else default_size(id)
	if resizable(id): return dims
	return Vector2i(dims.y,dims.x) if rotation%2==1 else dims

static func reference_cost(id: String, size: Vector2i=Vector2i.ZERO) -> int:
	var spec: Array=SPECS.get(id,["",1,1,0,0])
	var dims: Vector2i=footprint(id,0,size)
	return int(spec[3])+int(spec[4])*dims.x*dims.y

## In-game price, the same rule as machines: a quarter of the reference cost to $50, never below $150.
static func price(id: String, size: Vector2i=Vector2i.ZERO) -> int:
	return maxi(150,roundi(float(reference_cost(id,size))*0.25/50.0)*50)

static func refund(item: Dictionary) -> int:
	return int(int(item.get("cost",0))*REFUND_PERCENT/100)

static func tile_cm(state: Dictionary) -> int:
	var site=state.get("site",{})
	return int(site.get("tile_cm",roundi(float(Catalogue.data().get("tile_m",2.0))*100.0))) if site is Dictionary else 200

static func crane_span_tiles(state: Dictionary) -> int:
	return maxi(1,floori(float(row("h07").get("span_m",18))*100.0/tile_cm(state)))

## What placing the item would do on this site, for the Build screen and the event log.
static func effect_for(state: Dictionary, id: String) -> String:
	var section: String=str(row(id).get("section",""))
	var shipping: bool=state.get("shipping") is Dictionary
	var warehouse: bool=state.get("supply",{}).get("warehouse",{}) is Dictionary and not state.get("supply",{}).get("warehouse",{}).is_empty()
	if STAGING_SLOTS.has(id) and shipping: return "staging"
	if section=="storage": return "rack" if warehouse else "none"
	if PACKING_FORMATS.has(id) or id=="p03": return "packing" if shipping else "none"
	if id=="p05": return "none"
	if CARRIER_SLOTS.has(id): return "carrier" if shipping else "none"
	match id:
		"h07","h08": return "crane"
		"h09","y04","y05": return "none"
		"y00","y01","y02": return "dock"
		"y03": return "leveller"
		"y06": return "wall"
		"y07": return "walkway"
		"y08": return "lane"
	if section=="handling": return "unit"
	if section=="rooms": return "room"
	return "none"

static func effect_text(state: Dictionary, id: String) -> String:
	var entry: Dictionary=row(id)
	match effect_for(state,id):
		"rack": return L.f("adds a %s-unit warehouse rack location",L.number(int(entry.get("capacity",1))*UNITS_PER_SLOT))
		"staging": return L.f("adds %d outbound staging slots",int(STAGING_SLOTS[id]))
		"packing": return L.t("every packing profile takes a minute less") if id=="p03" else L.f("%s packing up to %s kg / %d cm in %d min",[L.t(PACKING_FORMATS[id]),L.number(int(entry.max_kg)),int(entry.max_cm),int(entry.minutes)])
		"carrier": return L.f("own vehicle at an outbound door: +%d slots per pickup",int(CARRIER_SLOTS[id]))
		"unit": return L.f("joins the handling fleet (%s kg)",L.number(int(entry.get("capacity_kg",0))))
		"crane": return L.f("machines under it rated %s kg or more change over in half the time",L.number(Cranes.HEAVY_KG))
		"dock": return L.t("an inbound dock door on an outer wall") if id=="y00" else L.t("an outbound dock door on an outer wall") if id=="y01" else L.t("a shared in- and outbound dock door on an outer wall")
		"leveller": return L.t("pallet trucks cross the levelled dock without slowing")
		"room":
			var ability: String=str(entry.get("ability",""))
			var shown: String=L.catalogue("ability."+ability,ability.replace("_"," ")) if L.spanish() else ability.replace("_"," ")
			return "%s ×%s" % [shown,L.num(entry.get("multiplier",1))]
		"wall": return L.t("a wall that people and vehicles cannot cross")
		"walkway": return L.t("pedestrian walkway: powered vehicles keep off it")
		"lane": return L.t("vehicle lane: vehicles keep to marked lanes")
	if row(id).get("section","")=="storage": return L.t("layout only: this site has no warehouse")
	if row(id).get("section","")=="packing": return L.t("layout only: this site has no shipping area")
	return L.t("layout only")


# ------------------------------------------------------------------ geometry

static func items(state: Dictionary) -> Array:
	var list=state.get("site_items",[])
	return list if list is Array else []

static func item_cells(item: Dictionary) -> Array:
	var cells: Array=[]
	if layer(str(item.id))=="truck": return cells
	if item.has("tiles"): return PlannerRooms.cells(item)
	for y in int(item.size[1]):
		for x in int(item.size[0]): cells.append(Vector2i(int(item.cell[0])+x,int(item.cell[1])+y))
	return cells

static func cells_of(cell: Vector2i, dims: Vector2i) -> Array:
	var cells: Array=[]
	for y in dims.y:
		for x in dims.x: cells.append(cell+Vector2i(x,y))
	return cells

## Access tile in front of an object (the side its rotation faces), like a machine service tile.
static func access_tile(cell: Vector2i, dims: Vector2i, rotation: int) -> Vector2i:
	var offset: Vector2i=SERVICE[posmod(rotation,4)]
	if offset==Vector2i.DOWN: offset.y=dims.y
	if offset==Vector2i.RIGHT: offset.x=dims.x
	return cell+offset

static func find(state: Dictionary, uid: int) -> int:
	var list: Array=items(state)
	for index in list.size():
		if int(list[index].uid)==uid: return index
	return -1

## uid of the placed item on a tile (objects and units first, then floor items, rooms, cranes), or -1.
static func item_at(state: Dictionary, cell: Vector2i) -> int:
	var best: int=-1
	var rank: int=99
	var order: Array=["object","wall","unit","door","floor","zone","overhead"]
	for item in items(state):
		if cell in item_cells(item):
			var r: int=order.find(layer(str(item.id)))
			if r<rank:
				rank=r
				best=int(item.uid)
	return best

## Tiles placed obstacles occupy (people, vehicles and machines keep off them).
static func obstacles(state: Dictionary, ignore_uid: int=-1) -> Dictionary:
	var found: Dictionary={}
	for item in items(state):
		if int(item.uid)!=ignore_uid and layer(str(item.id))=="object":
			for cell in item_cells(item): found[cell]=true
	return found

static func layer_tiles(state: Dictionary, layers: Array, ignore_uid: int=-1) -> Dictionary:
	var found: Dictionary={}
	for item in items(state):
		if int(item.uid)==ignore_uid or layer(str(item.id)) not in layers: continue
		for cell in item_cells(item): found[cell]=item
	return found

static func door_tiles(model, ignore_uid: int=-1) -> Dictionary:
	var found: Dictionary={}
	for dock in model.s.get("fleet",{}).get("docks",[]): found[model.cell_vec(dock.cell)]=str(dock.name)
	for item in items(model.s):
		if int(item.uid)!=ignore_uid and layer(str(item.id))=="door":
			for cell in item_cells(item): found[cell]=str(item.get("link",""))
	return found

static func dock_index(state: Dictionary, name: String) -> int:
	var docks: Array=state.get("fleet",{}).get("docks",[])
	for index in docks.size():
		if str(docks[index].name)==name: return index
	return -1

static func boundary(model, cell: Vector2i) -> bool:
	return cell.x==0 or cell.y==0 or cell.x==model.site_width()-1 or cell.y==model.site_height()-1

## A dock door sits along the outer wall its anchor tile is on (rotation picks the wall at a corner).
static func door_dims(model, cell: Vector2i, rotation: int) -> Vector2i:
	var vertical: bool=cell.x==0 or cell.x==model.site_width()-1
	var horizontal: bool=cell.y==0 or cell.y==model.site_height()-1
	if vertical and horizontal: return Vector2i(1,2) if rotation%2==1 else Vector2i(2,1)
	return Vector2i(1,2) if vertical else Vector2i(2,1)

static func dims_for(model, id: String, cell: Vector2i, rotation: int, size: Vector2i) -> Vector2i:
	return door_dims(model,cell,rotation) if layer(id)=="door" else footprint(id,rotation,size)


# ------------------------------------------------------------------ placement rules

static func unique_name(names: Array, base: String) -> String:
	var lowered: Array=names.map(func(n): return str(n).to_lower())
	if not base.to_lower() in lowered: return base
	var number: int=2
	while ("%s %d" % [base,number]).to_lower() in lowered: number+=1
	return "%s %d" % [base,number]

static func station_tiles(model) -> Dictionary:
	var found: Dictionary={}
	for index in model.s.stations.size():
		for cell in model.station_cells(model.s.stations[index]): found[cell]="station"
		found[model.service_cell(index)]=found.get(model.service_cell(index),"service")
	return found

## Tiles everyone must still reach from receiving (the existing clearance rule plus placed items).
static func clearance_targets(model, extra_targets: Array) -> Array:
	var targets: Array=[]
	if model.s.get("site",{}).has("dispatch"): targets.append(model.dispatch_cell())
	for index in model.s.stations.size(): targets.append(model.service_cell(index))
	for worker in model.s.workers:
		if not worker.has("departed"): targets.append(model.cell_vec(worker.cell))
	for job in model.s.jobs:
		if OrderStatus.is_on_floor(job): targets.append(model.cell_vec(job.cell))
	var warehouse: Dictionary=model.s.get("supply",{}).get("warehouse",{})
	for rack in warehouse.get("locations",[]): targets.append(model.cell_vec(rack.cell))
	for dock in model.s.get("fleet",{}).get("docks",[]): targets.append(model.cell_vec(dock.cell))
	for unit in model.s.get("fleet",{}).get("units",[]): targets.append(model.cell_vec(unit.cell))
	for item in items(model.s):
		if layer(str(item.id))=="object": targets.append(access_tile(model.cell_vec(item.cell),Vector2i(int(item.size[0]),int(item.size[1])),int(item.rotation)))
	targets.append_array(extra_targets)
	return targets

## "" when every target stays reachable from receiving (and back, on one-way aisles) with `blocked`
## tiles closed, otherwise the reason.
static func clearance_error(model, blocked: Dictionary, extra_targets: Array=[]) -> String:
	var entry: Vector2i=model.receiving_cell()
	if blocked.has(entry) or blocked.has(model.dispatch_cell()): return L.t("Keep receiving and dispatch clear.")
	var directional: bool=not Zones.direction_map(model.s.get("site",{})).is_empty()
	var checked: Dictionary={}
	for target in clearance_targets(model,extra_targets):
		if checked.has(target) or target==entry: continue
		checked[target]=true
		if blocked.has(target) or not model.floor_has(target): return L.t("Keep service tiles, people, racks, doors and access tiles reachable.")
		if model.path_between(entry,target,Vector2i(-1,-1),blocked).is_empty(): return L.t("Keep service tiles, people, racks, doors and access tiles reachable from receiving.")
		if directional and model.path_between(target,entry,Vector2i(-1,-1),blocked).is_empty(): return L.t("Keep a way back to receiving on one-way aisles.")
	return ""

## The rooms nobody can walk into from receiving, and those with somebody or something in them that is cut off; "" stands
## for a spot outside every room.
static func cut_off(model) -> Array:
	var context: Dictionary=model.path_context(Vector2i(-1,-1),obstacles(model.s))
	var entry: Vector2i=model.receiving_cell()
	var came_from: PackedInt32Array=model.search_from(context,entry,Vector2i(-1,-1))
	var reached=func(tile: Vector2i) -> bool: return Rect2i(0,0,context.width,context.height).has_point(tile) and came_from[tile.y*context.width+tile.x]>=0
	var lost: Array=clearance_targets(model,[]).filter(func(target): return not reached.call(target) \
		or not context.directions.is_empty() and target!=entry and model.route_in(context,target,entry).is_empty())
	var names: Array=[]
	for room in model.s.get("site",{}).get("rooms",[]):
		var own: Array=PlannerRooms.cells(room)
		var floor: Array=own.filter(func(tile): return model.floor_has(tile))
		var free: Array=floor.filter(func(tile): return not context.blocked.has(tile))
		if floor.is_empty() or own.any(func(tile): return tile in lost) or not free.is_empty() and not room.has("drawn") and not free.any(reached): names.append(str(room.name))
		lost=lost.filter(func(target): return target not in own)
	return names if lost.is_empty() else names+[""]

## Why `after`, the floor of `model` once something changed, cannot stay: a room lost its last way out, or the save would
## be refused. What was cut off before is no reason, so an old floor can still be repaired.
static func sealed(model, after) -> String:
	var fresh: Array=cut_off(after)
	if not fresh.is_empty():
		var before: Array=cut_off(model)
		fresh=fresh.filter(func(name): return name not in before)
	if not fresh.is_empty() and not fresh[0].is_empty(): return L.f("There would be no way out of %s. Leave a door that people can reach.",L.site_name(fresh[0]))
	if fresh.is_empty() and (after.valid_layout() or not model.valid_layout()): return ""
	return L.t("Keep service tiles, people, racks, doors and access tiles reachable from receiving.")

static func sealed_by(model, site: Dictionary) -> String:
	var after=model.get_script().new()
	after.s=model.s.duplicate() # only the site differs, and nothing is written
	after.s.site=site
	return sealed(model,after)

## The site with the room called `own` at other tiles, or with a new room when nothing is called that.
static func site_with_room(model, own: String, id: String, bounds: Rect2i, tiles: Array=[]) -> Dictionary:
	var site: Dictionary=model.s.get("site",{}).duplicate(true)
	var room: Dictionary={}
	for entry in site.get_or_add("rooms",[]):
		if str(entry.name)==own: room=entry
	if room.is_empty():
		room.name=unique_name(site.rooms.map(func(entry): return entry.name),str(row(id).name))
		room.drawn=true # an empty new room may still wait for its door; this mark is never saved
		site.rooms.append(room)
	else: PlannerRooms.carry_openings(room,bounds,{"width":model.site_width(),"height":model.site_height()})
	room.bounds=[bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y]
	if not tiles.is_empty(): room.tiles=tiles.map(func(tile): return [tile.x,tile.y])
	return site

static func site_with_wall(model, tiles: Array) -> Dictionary:
	var site: Dictionary=model.s.get("site",{}).duplicate()
	var mask: Array=site.get("mask",[])
	site.mask=range(model.site_height()).map(func(y):
		var line: String=mask[y] if not mask.is_empty() else ".".repeat(model.site_width())
		for tile in tiles: if tile.y==y: line[tile.x]="#"
		return line)
	return site

static func site_without(model, name: String) -> Dictionary:
	var site: Dictionary=model.s.site.duplicate()
	site.rooms=site.rooms.filter(func(room): return str(room.name)!=name)
	return site

## #1943: nothing new goes into a room that is closed for works, or onto the tiles between its old and its new walls.
static func works_error(model, cells: Array) -> String:
	for work in model.s.get("room_works",[]):
		for room in model.s.get("site",{}).get("rooms",[]):
			if str(room.name)!=str(work.room): continue
			var now: Array=PlannerRooms.cells(room)
			var then: Array=PlannerRooms.cells({"bounds":work.to}) if work.kind=="resize" else []
			if cells.any(func(cell): return (cell in now)!=(cell in then)): return L.f("Building work goes on there, ready at minute %d.",int(work.finish))
	return ""

## Shared tile checks for anything that stands on the floor.
static func floor_error(model, cells: Array, ignore_uid: int, allow_floor_marks: bool=false) -> String:
	var building: String=works_error(model,cells)
	if not building.is_empty(): return building
	var stations: Dictionary=station_tiles(model)
	var belts: Dictionary=model.belt_occupancy()
	var zones: Dictionary=Zones.tiles(model.s.get("site",{}))
	var taken: Dictionary=layer_tiles(model.s,["object","wall","unit","door"] if allow_floor_marks else ["object","wall","unit","door","floor"],ignore_uid)
	var doors: Dictionary=door_tiles(model,ignore_uid)
	var units: Dictionary={}
	for unit in model.s.get("fleet",{}).get("units",[]): units[model.cell_vec(unit.cell)]=true
	var racks: Dictionary={}
	for rack in model.s.get("supply",{}).get("warehouse",{}).get("locations",[]): racks[model.cell_vec(rack.cell)]=true
	for cell in cells:
		if not model.floor_has(cell): return L.t("Choose floor tiles inside the building.")
		if cell==model.receiving_cell() or cell==model.dispatch_cell(): return L.t("Keep receiving and dispatch clear.")
		if stations.has(cell): return L.t("A machine or its service tile is there.")
		if belts.has(cell): return L.t("A belt runs over that tile.")
		if zones.get(cell,"")=="aisle": return L.t("Keep marked aisles clear.")
		if taken.has(cell) or doors.has(cell) or units.has(cell): return L.t("Another placed item is there.")
		if racks.has(cell): return L.t("A warehouse rack face is there.")
	for worker in model.s.workers:
		if not worker.has("departed") and model.cell_vec(worker.cell) in cells: return L.t("A person is occupying that tile. Run the shift until they move, or choose another tile.")
	for job in model.s.jobs:
		if OrderStatus.is_on_floor(job) and model.cell_vec(job.cell) in cells: return L.t("Work in progress occupies that tile. Run the shift until it moves on, or choose another tile.")
	return ""

## A room that is pulled or moved already stands, so the one in its way is named (#1936).
static func overlap_error(own: String, other: String) -> String:
	return L.t("Rooms may not overlap.") if own.is_empty() else L.f("Rooms may not overlap: %s is in the way.",L.site_name(other))

static func rect_overlaps(a: Array, b: Array) -> bool:
	return a[0]<b[0]+b[2] and b[0]<a[0]+a[2] and a[1]<b[1]+b[3] and b[1]<a[1]+a[3]

## Validates a placement (or a move when ignore_uid>=0). Returns "" or the reason.
static func check(model, id: String, cell: Vector2i, rotation: int=0, size: Vector2i=Vector2i.ZERO, ignore_uid: int=-1, tiles: Array=[]) -> String:
	if model.shift_ended(): return L.t(model.layout_closed())
	if not placeable(id): return L.t("Choose a catalogue item.")
	if items(model.s).size()>=MAX_ITEMS and ignore_uid<0: return L.f("This site already has %d placed items.",MAX_ITEMS)
	var dims: Vector2i=dims_for(model,id,cell,rotation,size)
	if dims.x<1 or dims.y<1 or dims.x>MAX_AREA or dims.y>MAX_AREA: return L.f("Areas are 1 to %d tiles per side.",MAX_AREA)
	var cells: Array=cells_of(cell,dims) if tiles.is_empty() else tiles
	var kind: String=layer(id)
	if not tiles.is_empty() and not PlannerRooms.connected(tiles): return L.t("The painted tiles must join up into one room.")
	var effect: String=effect_for(model.s,id)
	for tile in cells:
		if tile.x<0 or tile.y<0 or tile.x>=model.site_width() or tile.y>=model.site_height(): return L.f("%s does not fit on the floor there.",L.row_text(row(id),"name"))
	match kind:
		"object","wall":
			var error: String=floor_error(model,cells,ignore_uid)
			if not error.is_empty(): return error
			var structure: Dictionary=Structure.parse(model.s.get("site",{})).get("tiles",{}) if model.s.get("site",{}).has("width") else {}
			if kind=="wall" and cells.any(func(t): return structure.has(t) or Zones.tiles(model.s.get("site",{})).has(t)): return L.t("Walls cannot cross marked zones or structure.")
			var blocked: Dictionary=obstacles(model.s,ignore_uid)
			for tile in cells: blocked[tile]=true
			var extra: Array=[]
			if kind=="object":
				var access: Vector2i=access_tile(cell,dims,rotation)
				var building: String=works_error(model,[access])
				if not building.is_empty(): return building
				if not model.floor_has(access) or blocked.has(access) or station_tiles(model).get(access,"")=="station": return L.t("Leave the access tile in front of it clear (R turns it).")
				extra.append(access)
			if effect=="rack":
				var warehouse: Dictionary=model.s.supply.warehouse
				var face: Vector2i=access_tile(cell,dims,rotation)
				if warehouse.locations.size()>=MAX_RACKS and ignore_uid<0: return L.f("The warehouse already has %d rack locations.",MAX_RACKS)
				if warehouse.locations.any(func(rack): return model.cell_vec(rack.cell)==face and str(rack.name)!=item_link(model.s,ignore_uid)): return L.t("Another rack already uses that pick face.")
				if face==model.receiving_cell() or face==model.dispatch_cell(): return L.t("A rack pick face cannot be receiving or dispatch.")
				if model.has_service_endpoint(face): return L.t("A machine or its service tile is there.")
			var unreachable: String=clearance_error(model,blocked,extra)
			return sealed_by(model,site_with_wall(model,cells)) if kind=="wall" and unreachable.is_empty() else unreachable
		"unit":
			var error: String=floor_error(model,cells,ignore_uid,true)
			if not error.is_empty(): return error
			if obstacles(model.s).has(cell): return L.t("Park units on open floor.")
			if ignore_uid<0 and model.s.get("fleet",{}).get("units",[]).size()>=MAX_UNITS: return L.f("The fleet already has %d units.",MAX_UNITS)
			return ""
		"door":
			if not boundary(model,cell) or not cells.all(func(t): return boundary(model,t)): return L.t("Dock doors go on an outer wall.")
			var error: String=floor_error(model,cells,ignore_uid)
			if not error.is_empty(): return error
			if ignore_uid<0 and model.s.get("fleet",{}).get("docks",[]).size()>=MAX_DOCKS: return L.f("The site already has %d dock doors.",MAX_DOCKS)
			return ""
		"floor":
			var error: String=floor_error(model,cells,ignore_uid,id=="y08")
			if not error.is_empty(): return error
			var marks: Dictionary=layer_tiles(model.s,["floor"],ignore_uid)
			for tile in cells:
				if marks.has(tile) and not (id=="y08" and str(marks[tile].id)=="y07"): return L.t("Another floor marking is there.")
			if id=="y03":
				var doors: Dictionary=door_tiles(model,ignore_uid)
				if leveller_door(model,cells,doors).is_empty(): return L.t("Put a dock leveller right inside a dock door.")
			return ""
		"zone":
			var site: Dictionary=model.s.get("site",{})
			var rooms: Array=site.get("rooms",[])
			var own: String=item_link(model.s,ignore_uid)
			if ignore_uid<0 and rooms.size()>=MAX_ROOMS: return L.f("The site already has %d rooms.",MAX_ROOMS)
			var bounds: Array=[cell.x,cell.y,dims.x,dims.y]
			for room in rooms:
				if str(room.get("name",""))!=own and room.get("bounds") is Array and rect_overlaps(bounds,room.bounds) \
					and PlannerRooms.cells(room).any(func(t): return t in cells): return overlap_error(own,str(room.name))
			for work in model.s.get("room_works",[]):
				if work.kind=="resize" and str(work.room)!=own and rect_overlaps(bounds,work.to): return overlap_error(own,str(work.room))
			if not cells.any(func(t): return model.floor_has(t)): return L.t("A room needs at least one floor tile.")
			return sealed_by(model,site_with_room(model,own,id,Rect2i(cell,dims),tiles))
		"overhead":
			if mini(dims.x,dims.y)<2: return L.t("A crane runway bay is at least 2 × 2 tiles.")
			if mini(dims.x,dims.y)>crane_span_tiles(model.s): return L.f("The crane bridge spans %d tiles; make the bay narrower.",crane_span_tiles(model.s))
			var bounds: Array=[cell.x,cell.y,dims.x,dims.y]
			for zone in Cranes.zones(model.s):
				if zone.kind=="overhead" and zone.name!=item_link(model.s,ignore_uid) and rect_overlaps(bounds,zone.bounds): return L.t("Crane runway bays may not overlap.")
			return ""
		"truck":
			var docks: Array=model.s.get("fleet",{}).get("docks",[])
			var name: String=str(door_tiles(model).get(cell,""))
			var index: int=dock_index(model.s,name)
			if index<0: return L.t("Park the vehicle at a dock door.")
			if docks[index].direction not in ["out","both"]: return L.t("Own vehicles load at an outbound or shared door.")
			for item in items(model.s):
				if int(item.uid)!=ignore_uid and layer(str(item.id))=="truck" and str(item.get("link",""))==name: return L.f("A vehicle is already parked at %s.",name)
			return ""
	return L.t("Choose a catalogue item.")

## True when the last place, move or dismantle call changed the floor (callers test this, not the
## localised message text).
static func succeeded(model) -> bool:
	return bool(model.get_meta("site_done",false))

## Display name: a linked rack, unit, door, room or crane name as typed, else the localised catalogue name.
static func shown_label(item: Dictionary) -> String:
	if item.get("effect","") in ["rack","unit","dock","room","crane"] and str(item.get("link","")).length()>0: return str(item.link)
	return L.row_text(row(str(item.id)),"name")

## Name shown for a placed item: its rack, unit, door, room or crane name, else the catalogue name.
static func label(item: Dictionary) -> String:
	if item.get("effect","") in ["rack","unit","dock","room","crane"] and str(item.get("link","")).length()>0: return str(item.link)
	return str(row(str(item.id)).get("name",item.id))

static func item_link(state: Dictionary, uid: int) -> String:
	var index: int=find(state,uid)
	return str(items(state)[index].get("link","")) if index>=0 else ""

static func leveller_door(_model, cells: Array, doors: Dictionary) -> String:
	for tile in cells:
		for step in SERVICE:
			if doors.has(tile+step): return str(doors[tile+step])
	return ""

## Tiles that placed items, dock doors and parked units keep clear of machines and belts.
static func taken_tiles(model) -> Dictionary:
	var taken: Dictionary=layer_tiles(model.s,["object","wall","unit","door","floor"])
	taken.merge(door_tiles(model))
	for unit in model.s.get("fleet",{}).get("units",[]): taken[model.cell_vec(unit.cell)]=true
	return taken

## The same rule for belts that were just laid (#1910): off what is placed, and every placed item still in reach.
static func belt_blocker(model, links: Array) -> String:
	var taken: Dictionary=taken_tiles(model)
	for link in links:
		for tile in link.get("route",[]).slice(1,-1):
			if taken.has(model.cell_vec(tile)): return L.t("A placed item is there; dismantle or move it first.")
		var building: String=works_error(model,link.get("route",[]).map(func(tile): return model.cell_vec(tile)))
		if not building.is_empty(): return building
	return "" if items(model.s).is_empty() else clearance_error(model,obstacles(model.s))

## Extra rule for machines placed through the Build screen: keep off placed obstacles, walls, doors,
## parked units and floor markings, and keep placed items reachable.
static func machine_blocker(model, cell: Vector2i, rotation: int, dims: Vector2i, move_index: int=-1) -> String:
	var candidate: Dictionary={"cell":[cell.x,cell.y],"rotation":rotation,"footprint":[dims.x,dims.y]}
	if move_index>=0: candidate=model.s.stations[move_index].merged({"cell":[cell.x,cell.y],"rotation":rotation},true)
	var cells: Array=model.station_cells(candidate)
	var taken: Dictionary=taken_tiles(model)
	for tile in cells:
		if taken.has(tile): return L.t("A placed item is there; dismantle or move it first.")
	if items(model.s).is_empty(): return ""
	var blocked: Dictionary=obstacles(model.s)
	for tile in cells: blocked[tile]=true
	var size: Vector2i=model.footprint_size(candidate)
	var offset: Vector2i=SERVICE[rotation%4]
	if offset==Vector2i.DOWN: offset.y=size.y
	if offset==Vector2i.RIGHT: offset.x=size.x
	var building: String=works_error(model,cells+[cell+offset])
	if not building.is_empty(): return building
	return clearance_error(model,blocked,[cell+offset])


# ------------------------------------------------------------------ snapshot, history

static func snapshot(state: Dictionary) -> Dictionary:
	var snap: Dictionary={}
	for key in ["site_items","site_item_next","site_base","fleet","shipping","site","room_works"]:
		if state.has(key): snap[key]=state[key].duplicate(true) if state[key] is Dictionary or state[key] is Array else state[key]
	var supply=state.get("supply",{})
	if supply is Dictionary:
		if supply.has("warehouse"): snap.warehouse=supply.warehouse.duplicate(true)
		if supply.has("lots"): snap.lots=supply.lots.duplicate(true)
	for job in state.get("jobs",[]):
		if job.has("material_lots") or job.has("warehouse_pickups"):
			snap.job_lots=state.jobs.map(func(j): return {"material_lots":j.get("material_lots",null),"warehouse_pickups":j.get("warehouse_pickups",null)}).duplicate(true)
			break
	return snap

static func restore(model, snap: Dictionary) -> void:
	for key in ["site_items","site_item_next","site_base","fleet","shipping","site","room_works"]:
		if snap.has(key): model.s[key]=snap[key].duplicate(true) if snap[key] is Dictionary or snap[key] is Array else snap[key]
		else: model.s.erase(key)
	if model.s.get("supply") is Dictionary:
		if snap.has("warehouse"): model.s.supply.warehouse=snap.warehouse.duplicate(true)
		if snap.has("lots"): model.s.supply.lots=snap.lots.duplicate(true)
	if snap.has("job_lots"):
		for index in mini(snap.job_lots.size(),model.s.jobs.size()):
			for key in ["material_lots","warehouse_pickups"]:
				if snap.job_lots[index][key]!=null: model.s.jobs[index][key]=snap.job_lots[index][key].duplicate(true)

static func record(model, before: Dictionary, cost: int, caption: String) -> void:
	var list: Array=history(model)
	if not list.is_empty() and (int(list.back().minute)!=int(model.s.minute) or list.back().after!=before):
		close_older(list.back())
		list.clear()
	redo_stack(model).clear()
	model.layout_redo.clear()
	list.append({"minute":int(model.s.minute),"before":before,"after":snapshot(model.s),"cost":cost,"label":caption,
		"tail":model.layout_history.back() if not model.layout_history.is_empty() else null})
	if list.size()>HISTORY_LIMIT: close_older(list.pop_front())

## Undo goes back in one order through both histories, so it stops where a step was forgotten (#1910): the machine edits
## before a forgotten site step, and the site steps before a forgotten machine edit, could bring one back onto the other.
static func close_older(forgotten: Dictionary) -> void:
	if forgotten.tail!=null: forgotten.tail.closed=true

static func drop_oldest(model) -> void:
	model.set_meta("site_history",history(model).filter(func(edit): return edit.tail!=null))

static func tail_matches(tail, stack: Array) -> bool:
	if stack.is_empty(): return tail==null
	return tail!=null and is_same(tail,stack.back())

## Undo shared with machine layout edits: the newest edit of either kind is undone first.
static func undo(model) -> String:
	var list: Array=history(model)
	if list.is_empty() or not tail_matches(list.back().tail,model.layout_history): return model.undo_layout()
	var edit: Dictionary=list.back()
	if int(model.s.minute)!=int(edit.minute) or snapshot(model.s)!=edit.after: return L.t("Undo requires an unchanged floor and no elapsed time.")
	if int(edit.cost)<0 and model.s.cash < -int(edit.cost): return L.t("Insufficient cash to reverse the resale credit. Wait for customer payments or choose a cheaper option.")
	restore(model,edit.before)
	model.spend(-int(edit.cost),"site_items")
	if model.s.get("friday",false): model.s.interventions-=int(edit.cost)
	list.pop_back()
	edit.rtail=model.layout_redo.back() if not model.layout_redo.is_empty() else null
	redo_stack(model).append(edit)
	model.replan_travel()
	model.log_event("Undid site change: %s." % edit.label)
	return L.t("Layout change undone.")

static func redo(model) -> String:
	var stack: Array=redo_stack(model)
	if stack.is_empty() or not tail_matches(stack.back().get("rtail"),model.layout_redo): return model.redo_layout()
	var edit: Dictionary=stack.back()
	if int(model.s.minute)!=int(edit.minute) or snapshot(model.s)!=edit.before: return L.t("Redo requires an unchanged floor and no elapsed time.")
	if int(edit.cost)>0 and model.s.cash<int(edit.cost): return L.t("Insufficient cash to redo this layout change. Wait for customer payments or choose a cheaper option.")
	restore(model,edit.after)
	model.spend(int(edit.cost),"site_items")
	if model.s.get("friday",false): model.s.interventions+=int(edit.cost)
	stack.pop_back()
	edit.tail=model.layout_history.back() if not model.layout_history.is_empty() else null
	history(model).append(edit)
	model.replan_travel()
	model.log_event("Redid site change: %s." % edit.label)
	return L.t("Layout change redone.")


# ------------------------------------------------------------------ place, move, dismantle

static func ensure_site(model) -> void:
	var site=model.s.get("site",{})
	if not site is Dictionary: return
	if not site.has("width"):
		site.width=model.site_width()
		site.height=model.site_height()
		var entry: Vector2i=model.receiving_cell()
		site.receiving=[entry.x,entry.y]
		model.s.site=site

static func ensure_fleet(model) -> void:
	if model.s.has("fleet"): return
	model.s.fleet={"units":[],"docks":[],"trucks":[],"moves":[],"next_move":0,"unit_kg":model.Vehicles.DEFAULT_UNIT_KG,
		"walkways":[],"crossings":[],"lanes":[],"rack_heights_m":[],"placed":true}

## Places a catalogue item. Returns a message starting with "Placed" on success.
## `tiles` paints a room tile by tile; `cell` and `size` are then their bounding box.
static func place(model, id: String, cell: Vector2i, rotation: int=0, size: Vector2i=Vector2i.ZERO, tiles: Array=[]) -> String:
	model.set_meta("site_done",false)
	var error: String=check(model,id,cell,rotation,size,-1,tiles)
	if not error.is_empty(): return error
	var dims: Vector2i=dims_for(model,id,cell,rotation,size)
	var painted: bool=not tiles.is_empty() and tiles.size()<dims.x*dims.y # a full rectangle stays a plain room
	var cost: int=price(id,Vector2i(tiles.size(),1) if painted else dims)
	if model.s.cash<cost: return L.t("Insufficient cash for this change. Wait for customer payments or choose a cheaper option.")
	var before: Dictionary=snapshot(model.s)
	if not model.s.get("site_items") is Array: model.s.site_items=[]
	var uid: int=int(model.s.get("site_item_next",0))
	var item: Dictionary={"uid":uid,"id":id,"section":str(row(id).section),"cell":[cell.x,cell.y],"rotation":posmod(rotation,4),
		"size":[dims.x,dims.y],"cost":cost,"effect":effect_for(model.s,id)}
	if painted: item.tiles=tiles.map(func(t): return [t.x,t.y])
	var applied: String=apply(model,item)
	if not applied.is_empty():
		restore(model,before)
		return applied
	model.s.site_items.append(item)
	model.s.site_item_next=uid+1
	refresh(model)
	model.spend(cost,"site_items")
	if model.s.get("friday",false): model.s.interventions+=cost
	model.replan_travel()
	record(model,before,cost,str(row(id).name))
	var name: String=label(item)
	model.log_event("Installed %s ($%d)." % [name,cost])
	model.set_meta("site_done",true)
	return L.f("Placed %s for %s: %s.",[shown_label(item),L.money(cost),effect_text(model.s,id) if item.effect!="none" else L.t("layout only on this site")])

## Writes the item's effect into the simulation state; returns "" or why it cannot.
static func apply(model, item: Dictionary) -> String:
	var entry: Dictionary=row(str(item.id))
	var cell: Vector2i=model.cell_vec(item.cell)
	var dims: Vector2i=Vector2i(int(item.size[0]),int(item.size[1]))
	if layer(str(item.id))=="truck": item.link=str(door_tiles(model).get(cell,""))
	match str(item.effect):
		"rack":
			var warehouse: Dictionary=model.s.supply.warehouse
			var face: Vector2i=access_tile(cell,dims,int(item.rotation))
			item.link=unique_name(warehouse.locations.map(func(r): return r.name)+["Receiving"],str(entry.name))
			warehouse.locations.append({"name":item.link,"cell":[face.x,face.y],"capacity":int(entry.get("capacity",1))*UNITS_PER_SLOT})
		"unit":
			ensure_fleet(model)
			var fleet: Dictionary=model.s.fleet
			item.link=unique_name(fleet.units.map(func(u): return u.name),str(entry.name))
			fleet.units.append({"type":str(item.id),"name":item.link,"cell":[cell.x,cell.y],"heading":[1,0],"operator":-1,"move":-1,
				"progress":0,"worked":0,"waits":0,"home":[cell.x,cell.y]})
		"dock":
			ensure_fleet(model)
			var fleet: Dictionary=model.s.fleet
			item.link=unique_name(fleet.docks.map(func(d): return d.name),"Door %d" % (fleet.docks.size()+1))
			fleet.docks.append({"name":item.link,"cell":[cell.x,cell.y],"direction":DOOR_DIRECTION[item.id],"occupant":"","claimed":-1})
		"leveller":
			item.link=leveller_door(model,item_cells(item),door_tiles(model))
		"room":
			ensure_site(model)
			var site: Dictionary=model.s.site
			if not site.has("rooms") or not site.rooms is Array: site.rooms=[]
			item.link=unique_name(site.rooms.map(func(r): return r.name),str(entry.name))
			site.rooms.append({"name":item.link,"kind":str(item.id),"bounds":[cell.x,cell.y,dims.x,dims.y],"capacity":16,"access":"qualified",
				"purpose":ROOM_PURPOSE.get(item.id,"work")})
			if item.has("tiles"): site.rooms.back().tiles=item.tiles.duplicate(true)
			if PlannerRooms.parse(site).has("error"): return L.t("That room does not fit the site plan.")
		"crane":
			var names: Array=Cranes.zones(model.s).map(func(z): return z.name)
			item.link=unique_name(names,str(entry.name))
		"wall":
			ensure_site(model)
			var site: Dictionary=model.s.site
			if site.get("mask",[]).is_empty():
				site.mask=[]
				for y in int(site.height): site.mask.append(".".repeat(int(site.width)))
			var doors: Array=section_doors(item)
			for tile in item_cells(item):
				var line: String=site.mask[tile.y]
				var open: bool=tile in doors
				site.mask[tile.y]=line.substr(0,tile.x)+("." if open else "#")+line.substr(tile.x+1)
				Structure.set_tile(site,tile,"door" if open else "wall")
			if Structure.parse(site).has("error") or Zones.parse(site).has("error"): return L.t("That wall does not fit the site plan.")
	return ""

## Recomputes the values placed items add to (shipping capacity, packing profiles, fleet markings).
static func refresh(model) -> void:
	refresh_shipping(model)
	refresh_marks(model)
	# #1935: a window in an outer wall or a wall section goes with its wall.
	var site: Dictionary=model.s.get("site",{})
	if not site.has("windows"): return
	site.windows=site.windows.filter(func(window):
		var cell:=Vector2i(int(window[0]),int(window[1]))
		return model.floor_has(cell) and not model.floor_has(cell+PlannerRooms.DOOR_DIRECTIONS[window[2]]))
	if site.windows.is_empty(): site.erase("windows")

## #1935: the tiles of a wall section that are doors.
static func section_doors(item: Dictionary) -> Array:
	return item.get("doors",[]).map(func(tile): return Vector2i(int(tile[0]),int(tile[1])))

static func refresh_shipping(model) -> void:
	var shipping=model.s.get("shipping")
	var placed: Array=items(model.s).filter(func(i): return i.effect in ["staging","packing","carrier"])
	var base_all: Dictionary=model.s.get("site_base",{})
	if not shipping is Dictionary: return
	if placed.is_empty():
		if base_all.has("shipping"):
			for key in ["staging_slots","carrier_slots","stations"]: shipping[key]=base_all.shipping[key].duplicate(true) if base_all.shipping[key] is Array else base_all.shipping[key]
			base_all.erase("shipping")
			if base_all.is_empty(): model.s.erase("site_base")
		return
	if not base_all.has("shipping"):
		base_all.shipping={"staging_slots":int(shipping.staging_slots),"carrier_slots":int(shipping.carrier_slots),"stations":shipping.stations.duplicate(true)}
		model.s.site_base=base_all
	var base: Dictionary=base_all.shipping
	var staging: int=int(base.staging_slots)
	var carrier: int=int(base.carrier_slots)
	var stations: Array=base.stations.duplicate(true)
	var caption: bool=false
	for item in placed:
		var entry: Dictionary=row(str(item.id))
		match str(item.effect):
			"staging": staging+=int(STAGING_SLOTS[item.id])
			"carrier": carrier+=int(CARRIER_SLOTS[item.id])
			"packing":
				if item.id=="p03":
					caption=true
					continue
				var format: String=PACKING_FORMATS[item.id]
				var found: Dictionary={}
				for station in stations:
					if station.format==format: found=station
				if found.is_empty(): stations.append({"format":format,"max_kg":int(entry.max_kg),"max_cm":int(entry.max_cm),"minutes":maxi(1,int(entry.minutes))})
				else:
					found.max_kg=maxi(int(found.max_kg),int(entry.max_kg))
					found.max_cm=maxi(int(found.max_cm),int(entry.max_cm))
					found.minutes=mini(int(found.minutes),maxi(1,int(entry.minutes)))
	if caption:
		for station in stations: station.minutes=maxi(1,int(station.minutes)-1)
	shipping.staging_slots=mini(64,staging)
	shipping.carrier_slots=mini(64,carrier)
	shipping.stations=stations

static func refresh_marks(model) -> void:
	var placed: Array=items(model.s).filter(func(i): return i.effect in ["walkway","lane"])
	var base_all: Dictionary=model.s.get("site_base",{})
	if placed.is_empty() and not base_all.has("marks"): return
	if not model.s.has("fleet"):
		if placed.is_empty(): return
		ensure_fleet(model)
	var fleet: Dictionary=model.s.fleet
	if placed.is_empty():
		for key in ["walkways","lanes","crossings"]: fleet[key]=base_all.marks[key].duplicate(true)
		base_all.erase("marks")
		if base_all.is_empty(): model.s.erase("site_base")
		return
	if not base_all.has("marks"):
		base_all.marks={"walkways":fleet.walkways.duplicate(true),"lanes":fleet.lanes.duplicate(true),"crossings":fleet.crossings.duplicate(true)}
		model.s.site_base=base_all
	var walkways: Array=base_all.marks.walkways.duplicate(true)
	var lanes: Array=base_all.marks.lanes.duplicate(true)
	var crossings: Array=base_all.marks.crossings.duplicate(true)
	for item in placed:
		if item.effect=="walkway":
			for tile in item_cells(item):
				if not [tile.x,tile.y] in walkways: walkways.append([tile.x,tile.y])
	for item in placed:
		if item.effect=="lane":
			for tile in item_cells(item):
				var point: Array=[tile.x,tile.y]
				if point in walkways:
					if not point in crossings: crossings.append(point)
				elif not point in lanes: lanes.append(point)
	fleet.walkways=walkways
	fleet.lanes=lanes
	fleet.crossings=crossings

## Why an item cannot come out now ("" when it can).
static func dismantle_blocker(model, item: Dictionary) -> String:
	if model.shift_ended(): return L.t("Start a new shift to change the layout.")
	var link: String=str(item.get("link",""))
	match str(item.effect):
		"rack":
			var index: int=rack_index(model.s,link)
			if index<0: return ""
			var warehouse: Dictionary=model.s.supply.warehouse
			if model.warehouse_load(index)>0: return L.f("Empty %s before dismantling it.",link)
			var move_entry: Dictionary=warehouse.get("move",{})
			if not move_entry.is_empty() and (int(move_entry.get("from",-2))==index or int(move_entry.get("to",-2))==index): return L.f("Wait for the stock transfer at %s.",link)
			for job in model.s.jobs:
				if job.status in ["Delivered","Consumed","In transit"]: continue
				if index in job.get("warehouse_pickups",[]) or job.get("material_lots",[]).any(func(a): return a is Dictionary and int(a.get("source_location",-9))==index):
					return L.f("An open order still picks from %s.",link)
		"unit":
			var index: int=unit_index(model.s,link)
			if index<0: return ""
			var unit: Dictionary=model.s.fleet.units[index]
			if int(unit.move)>=0 or unit.has("duty") or int(unit.operator)>=0: return L.f("Wait until %s is parked and idle.",link)
			if model.s.get("equipment",{}).get("units",[]).any(func(entry): return int(entry.get("fleet",-1))==index): return L.t("Disconnect the equipment operating record before removing this vehicle.")
			if model.s.fleet.units.size()==1 and not model.s.fleet.get("placed",false): return L.t("This site's fleet needs at least one unit.")
		"dock":
			var index: int=dock_index(model.s,link)
			if index<0: return ""
			var dock: Dictionary=model.s.fleet.docks[index]
			if str(dock.occupant)!="" or int(dock.claimed)!=-1: return L.f("%s is in use.",link)
			if model.s.fleet.trucks.any(func(t): return int(t.door)==index and t.phase!="Departed"): return L.f("A truck is booked at %s.",link)
			if model.s.fleet.moves.any(func(m): return m.status!="Done" and ((m.from.kind=="door" and int(m.from.index)==index) or (m.to.kind=="door" and int(m.to.index)==index))): return L.f("Pallet moves still use %s.",link)
			if model.s.fleet.units.any(func(u): return u.has("duty") and int(u.duty.door)==index): return L.f("A unit is on duty at %s.",link)
			if items(model.s).any(func(i): return (i.effect=="leveller" or layer(str(i.id))=="truck") and str(i.get("link",""))==link): return L.f("Remove the leveller or vehicle at %s first.",link)
		"wall":
			pass
	return ""

static func rack_index(state: Dictionary, name: String) -> int:
	var racks: Array=state.get("supply",{}).get("warehouse",{}).get("locations",[])
	for index in racks.size():
		if str(racks[index].name)==name: return index
	return -1

static func unit_index(state: Dictionary, name: String) -> int:
	var units: Array=state.get("fleet",{}).get("units",[])
	for index in units.size():
		if str(units[index].name)==name: return index
	return -1

static func renumber(value: int, removed: int) -> int:
	if value==removed: return -1
	return value-1 if value>removed else value

## Takes the item's effect out of the simulation state (after dismantle_blocker passed).
static func unapply(model, item: Dictionary) -> void:
	var link: String=str(item.get("link",""))
	match str(item.effect):
		"rack":
			var index: int=rack_index(model.s,link)
			if index<0: return
			model.s.supply.warehouse.locations.remove_at(index)
			for lot in model.s.supply.get("lots",[]):
				if lot.has("location"): lot.location=renumber(int(lot.location),index)
			for job in model.s.jobs:
				if job.has("warehouse_pickups"): job.warehouse_pickups=job.warehouse_pickups.map(func(p): return renumber(int(p),index))
				for allocation in job.get("material_lots",[]):
					if allocation is Dictionary and allocation.has("source_location"): allocation.source_location=renumber(int(allocation.source_location),index)
		"unit":
			var index: int=unit_index(model.s,link)
			if index<0: return
			model.s.fleet.units.remove_at(index)
			for entry in model.s.get("equipment",{}).get("units",[]):
				if int(entry.get("fleet",-1))>index: entry.fleet=int(entry.fleet)-1
			for move_entry in model.s.fleet.moves: move_entry.unit=renumber(int(move_entry.unit),index)
		"dock":
			var index: int=dock_index(model.s,link)
			if index<0: return
			model.s.fleet.docks.remove_at(index)
			for truck in model.s.fleet.trucks: truck.door=renumber(int(truck.door),index)
			for move_entry in model.s.fleet.moves:
				for end in [move_entry.from,move_entry.to]:
					if end.kind=="door": end.index=maxi(0,renumber(int(end.index),index))
			for unit in model.s.fleet.units:
				if unit.has("duty"): unit.duty.door=renumber(int(unit.duty.door),index)
		"room":
			var site: Dictionary=model.s.get("site",{})
			site.rooms=site.get("rooms",[]).filter(func(r): return str(r.name)!=link)
			if site.rooms.is_empty(): site.erase("rooms")
		"wall":
			var site: Dictionary=model.s.site
			for tile in item_cells(item):
				var line: String=site.mask[tile.y]
				site.mask[tile.y]=line.substr(0,tile.x)+"."+line.substr(tile.x+1)
				Structure.set_tile(site,tile,"")
			if site.mask.all(func(line): return not "#" in line) and not items(model.s).any(func(other): return other!=item and other.has("doors")): site.erase("mask")

static func drop_empty_fleet(model) -> void:
	var fleet=model.s.get("fleet")
	if fleet is Dictionary and fleet.get("placed",false) and fleet.units.is_empty() and fleet.docks.is_empty() and fleet.trucks.is_empty() \
		and fleet.moves.is_empty() and fleet.walkways.is_empty() and fleet.lanes.is_empty() and not model.s.get("site_base",{}).has("marks"):
		model.s.erase("fleet")

## A room comes down only through RoomWorks (demolition=true, when its closed demolition finishes).
static func dismantle(model, uid: int, demolition: bool=false) -> String:
	model.set_meta("site_done",false)
	var index: int=find(model.s,uid)
	if index<0: return L.t("Select a placed item first.")
	var item: Dictionary=model.s.site_items[index]
	if str(item.effect)=="room" and not demolition: return L.t("Demolish a room from its Room works panel.")
	var blocker: String=dismantle_blocker(model,item)
	if blocker.is_empty() and str(item.effect)=="room": blocker=sealed_by(model,site_without(model,str(item.link)))
	if not blocker.is_empty(): return blocker
	var before: Dictionary=snapshot(model.s)
	var credit: int=refund(item)
	unapply(model,item)
	model.s.site_items.remove_at(index)
	refresh(model)
	drop_empty_fleet(model)
	if model.s.site_items.is_empty():
		model.s.erase("site_items")
		model.s.erase("site_item_next")
	if item.effect=="wall":
		var error: String=clearance_error(model,obstacles(model.s))
		if not error.is_empty():
			restore(model,before)
			return error
	model.spend(-credit,"site_items")
	if model.s.get("friday",false): model.s.interventions-=credit
	model.replan_travel()
	if not demolition: record(model,before,-credit,"dismantle "+label(item))
	model.log_event("Dismantled %s. Resale credit: $%d." % [label(item),credit])
	model.set_meta("site_done",true)
	return L.f("Dismantled %s. Resale credit: %s.",[shown_label(item),L.money(credit)])

## Moves a placed item for MOVE_COST (fleet units change their parking home). Rooms and crane bays keep
## their size; the item's effect follows it.
static func move(model, uid: int, cell: Vector2i, rotation: int=-1) -> String:
	model.set_meta("site_done",false)
	var index: int=find(model.s,uid)
	if index<0: return L.t("Select a placed item first.")
	var item: Dictionary=model.s.site_items[index]
	if model.s.get("room_works",[]).any(func(work): return int(work.uid)==uid): return L.t("The room is under works; wait for them to finish.")
	if rotation<0: rotation=int(item.rotation)
	var size: Vector2i=Vector2i(int(item.size[0]),int(item.size[1]))
	var blocker: String=dismantle_blocker(model,item) if item.effect in ["dock","rack"] else ""
	if item.effect=="unit":
		var unit: Dictionary=model.s.fleet.units[unit_index(model.s,str(item.link))]
		if int(unit.move)>=0 or unit.has("duty") or int(unit.operator)>=0: blocker=L.f("Wait until %s is parked and idle.",item.link)
	if not blocker.is_empty(): return blocker
	var shifted: Array=[]
	if item.has("tiles"):
		var by: Vector2i=cell-model.cell_vec(item.cell)
		shifted=item_cells(item).map(func(t): return t+by)
	var error: String=check(model,str(item.id),cell,rotation,size,uid,shifted)
	if not error.is_empty(): return error
	if model.s.cash<MOVE_COST: return L.t("Insufficient cash for this change. Wait for customer payments or choose a cheaper option.")
	var before: Dictionary=snapshot(model.s)
	var dims: Vector2i=dims_for(model,str(item.id),cell,rotation,size)
	match str(item.effect):
		"unit":
			var unit: Dictionary=model.s.fleet.units[unit_index(model.s,str(item.link))]
			unit.cell=[cell.x,cell.y]
			unit.home=[cell.x,cell.y]
		"dock":
			model.s.fleet.docks[dock_index(model.s,str(item.link))].cell=[cell.x,cell.y]
		"rack":
			var face: Vector2i=access_tile(cell,dims,rotation)
			model.s.supply.warehouse.locations[rack_index(model.s,str(item.link))].cell=[face.x,face.y]
		"room":
			for room in model.s.site.rooms:
				if str(room.name)==str(item.link):
					PlannerRooms.carry_openings(room,Rect2i(cell,dims),model.s.site)
					room.bounds=[cell.x,cell.y,dims.x,dims.y]
					if not shifted.is_empty():
						room.tiles=shifted.map(func(t): return [t.x,t.y])
						item.tiles=room.tiles.duplicate(true)
		"wall":
			unapply(model,item)
			if item.has("doors"): # the doors turn and move with their section
				var turned: bool=dims.x!=int(item.size[0])
				item.doors=section_doors(item).map(func(tile):
					var offset: Vector2i=tile-model.cell_vec(item.cell)
					return [cell.x+(offset.y if turned else offset.x),cell.y+(offset.x if turned else offset.y)])
	item.cell=[cell.x,cell.y]
	item.rotation=posmod(rotation,4)
	item.size=[dims.x,dims.y]
	if item.effect=="wall": apply(model,item)
	if item.effect=="leveller": item.link=leveller_door(model,item_cells(item),door_tiles(model,uid))
	if layer(str(item.id))=="truck": item.link=str(door_tiles(model).get(cell,""))
	refresh(model)
	model.spend(MOVE_COST,"site_items")
	if model.s.get("friday",false): model.s.interventions+=MOVE_COST
	model.replan_travel()
	record(model,before,MOVE_COST,"move "+label(item))
	model.log_event("Moved %s ($%d)." % [label(item),MOVE_COST])
	model.set_meta("site_done",true)
	return L.f("Moved %s (%s).",[shown_label(item),L.money(MOVE_COST)])


# ------------------------------------------------------------------ queries used by the simulation

## Doors (by fleet dock index) that have a placed leveller in front of them.
static func levelled_doors(state: Dictionary) -> Dictionary:
	var found: Dictionary={}
	for item in items(state):
		if item.get("effect")=="leveller":
			var index: int=dock_index(state,str(item.get("link","")))
			if index>=0: found[index]=true
	return found

## Floor storage slots placed on this site (all storage items, whatever the site has).
static func storage_slots(state: Dictionary) -> int:
	var total: int=0
	for item in items(state):
		if item.get("section")=="storage": total+=int(row(str(item.id)).get("capacity",0))
	return total


# ------------------------------------------------------------------ save validation (new fields only)

static func valid(state) -> bool:
	if not state is Dictionary: return false
	if state.has("site_base"):
		var base=state.site_base
		if not base is Dictionary or base.is_empty(): return false
		for key in base:
			if key not in ["shipping","marks"] or not base[key] is Dictionary: return false
		if base.has("shipping"):
			var ship: Dictionary=base.shipping
			if not state.get("shipping") is Dictionary or not Units.whole(ship.get("staging_slots"),1,64) or not Units.whole(ship.get("carrier_slots"),1,64) or not ship.get("stations") is Array: return false
		if base.has("marks"):
			if not state.get("fleet") is Dictionary: return false
			for key in ["walkways","lanes","crossings"]:
				if not base.marks.get(key) is Array: return false
				for tile in base.marks[key]:
					if not tile is Array or tile.size()!=2 or not Units.whole(tile[0],0,MAX_SITE-1) or not Units.whole(tile[1],0,MAX_SITE-1): return false
	if not state.has("site_items"): return not state.has("site_item_next")
	var list=state.site_items
	if not list is Array or list.is_empty() or list.size()>MAX_ITEMS or not Units.whole(state.get("site_item_next"),list.size(),2147483647): return false
	var uids: Dictionary={}
	for item in list:
		if not item is Dictionary or not item.get("id") is String or not placeable(item.id): return false
		if not Units.whole(item.get("uid"),0,int(state.site_item_next)-1) or uids.has(int(item.uid)): return false
		uids[int(item.uid)]=true
		if item.get("section")!=row(item.id).section or item.get("effect") not in EFFECTS: return false
		var cell=item.get("cell"); var size=item.get("size")
		if not cell is Array or cell.size()!=2 or not Units.whole(cell[0],0,MAX_SITE-1) or not Units.whole(cell[1],0,MAX_SITE-1): return false
		if not size is Array or size.size()!=2 or not Units.whole(size[0],1,MAX_AREA) or not Units.whole(size[1],1,MAX_AREA): return false
		if int(cell[0])+int(size[0])>MAX_SITE or int(cell[1])+int(size[1])>MAX_SITE: return false
		if not Units.whole(item.get("rotation"),0,3) or not Units.whole(item.get("cost"),1,10000000): return false
		if item.has("link") and (not item.link is String or item.link.length()>60): return false
		if item.has("tiles") and (item.effect!="room" or not PlannerRooms.valid_tiles({"tiles":item.tiles,"bounds":[cell[0],cell[1],size[0],size[1]]})): return false
		if item.has("doors"):
			if item.effect!="wall" or not item.doors is Array or item.doors.is_empty(): return false
			for tile in item.doors:
				if not tile is Array or tile.size()!=2 or not Units.whole(tile[0],cell[0],int(cell[0])+int(size[0])-1) or not Units.whole(tile[1],cell[1],int(cell[1])+int(size[1])-1): return false
		if not linked(state,item): return false
	return true

static func linked(state: Dictionary, item: Dictionary) -> bool:
	var link: String=str(item.get("link",""))
	match str(item.effect):
		"rack": return rack_index(state,link)>=0
		"unit": return unit_index(state,link)>=0 and str(state.fleet.units[unit_index(state,link)].type)==item.id
		"dock": return dock_index(state,link)>=0 and str(state.fleet.docks[dock_index(state,link)].direction)==DOOR_DIRECTION[item.id]
		"leveller","carrier": return dock_index(state,link)>=0
		"room":
			var rooms=state.get("site",{}).get("rooms",[])
			return rooms is Array and rooms.any(func(r): return r is Dictionary and str(r.get("name",""))==link and str(r.get("kind",""))==item.id)
		"staging","packing": return state.get("site_base",{}).has("shipping")
		"walkway","lane": return state.get("site_base",{}).has("marks")
		"wall":
			var mask=state.get("site",{}).get("mask",[])
			if not mask is Array: return false
			var doors: Array=section_doors(item)
			for y in int(item.size[1]):
				for x in int(item.size[0]):
					var row_y: int=int(item.cell[1])+y
					if row_y>=mask.size() or not mask[row_y] is String or int(item.cell[0])+x>=mask[row_y].length() or mask[row_y][int(item.cell[0])+x]!=("." if Vector2i(int(item.cell[0])+x,row_y) in doors else "#"): return false
			return true
	return true


# ---------------------------------------------------------------- Planner preview

## HF-21: a machine's body, work envelope, service clearance and installation route, checked
## separately so a player sees which one fails. Each check is {"ok","reason","cells"}; reasons are
## English keys translated by the caller. move_index ignores that station (relocation).
static func machine_checks(model, cell: Vector2i, rotation: int=0, dims: Vector2i=Vector2i.ONE, move_index: int=-1, depth: int=1) -> Dictionary:
	var candidate: Dictionary={"cell":[cell.x,cell.y],"rotation":rotation,"footprint":[dims.x,dims.y]}
	if move_index>=0: candidate=model.s.stations[move_index].merged({"cell":[cell.x,cell.y],"rotation":rotation},true)
	var body: Array=model.station_cells(candidate)
	var size: Vector2i=model.footprint_size(candidate)
	var free=func(tile: Vector2i) -> bool:
		return model.floor_has(tile) and not model.blocked(tile,move_index) and tile!=model.receiving_cell() and tile!=model.dispatch_cell()
	var result: Dictionary={}
	var body_bad: Array=body.filter(func(tile): return not free.call(tile))
	result.body={"ok":body_bad.is_empty(),"reason":"" if body_bad.is_empty() else "The machine body does not fit on open floor.","cells":body_bad}
	var offset: Vector2i=SERVICE[rotation%4]
	if offset==Vector2i.DOWN: offset.y=size.y
	if offset==Vector2i.RIGHT: offset.x=size.x
	var work: Vector2i=cell+offset
	var work_ok: bool=free.call(work) and work not in body
	result.envelope={"ok":work_ok,"reason":"" if work_ok else "The operator work position in front of the machine is blocked.","cells":[work]}
	# Service clearance: one whole side other than the work face must stay clear for cabinet access.
	var sides: Array=[]
	for side in 4:
		if side==rotation%4: continue
		var strip: Array=[]
		var direction: Vector2i=SERVICE[side]
		for step in depth:
			if direction==Vector2i.DOWN or direction==Vector2i.UP:
				for x in size.x: strip.append(cell+Vector2i(x,size.y+step if direction==Vector2i.DOWN else -1-step))
			else:
				for y in size.y: strip.append(cell+Vector2i(size.x+step if direction==Vector2i.RIGHT else -1-step,y))
		sides.append(strip)
	var clear: Array=sides.filter(func(strip): return strip.all(func(tile): return free.call(tile) and tile!=work))
	var all_sides: Array=[]
	for strip in sides: all_sides.append_array(strip)
	var closed: String="No side of the machine stays clear for servicing its cabinet." if depth<=1 else "No side keeps %d clear tiles, which this machine needs for servicing." % depth
	result.service={"ok":not clear.is_empty(),"depth":depth,"reason":"" if not clear.is_empty() else closed,"cells":clear[0] if not clear.is_empty() else all_sides}
	result.install=install_route(model,body,size,move_index)
	return result


## HF-21: can the machine travel from the receiving door to its spot? It is carried as a square as wide
## as its narrow side; every tile it sweeps must be open floor (its own destination tiles count as open).
static func install_route(model, body: Array, size: Vector2i, move_index: int=-1) -> Dictionary:
	var width: int=maxi(1,mini(size.x,size.y))
	var target: Dictionary={}
	for tile in body: target[tile]=true
	var open=func(tile: Vector2i) -> bool:
		return target.has(tile) or (model.floor_has(tile) and not model.blocked(tile,move_index))
	var fits=func(anchor: Vector2i) -> bool:
		for y in width:
			for x in width:
				if not open.call(anchor+Vector2i(x,y)): return false
		return true
	var entry: Vector2i=model.receiving_cell()
	var queue: Array=[]
	var previous: Dictionary={}
	for y in width:
		for x in width:
			var anchor: Vector2i=entry-Vector2i(x,y)
			if fits.call(anchor) and not previous.has(anchor):
				previous[anchor]=anchor
				queue.append(anchor)
	var found: bool=false
	var goal: Vector2i=Vector2i.ZERO
	var index: int=0
	while index<queue.size() and not found:
		var here: Vector2i=queue[index]
		index+=1
		var inside: bool=true
		for y in width:
			for x in width:
				if not target.has(here+Vector2i(x,y)): inside=false
		if inside:
			found=true
			goal=here
			break
		for step in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
			var next: Vector2i=here+step
			if previous.has(next) or not fits.call(next): continue
			previous[next]=here
			queue.append(next)
	if not found:
		return {"ok":false,"reason":"No route wide enough lets the machine be brought in from receiving.","width":width,"cells":[]}
	var route: Array=[goal]
	while previous[route.front()]!=route.front(): route.push_front(previous[route.front()])
	return {"ok":true,"reason":"","width":width,"cells":route}


## PX-034: what placing (or relocating) a machine would do, from the same rules that commit it:
## footprint, cost, connectivity, access and affected work. "error" is exactly what committing returns.
static func machine_preview(model, kind: int, cell: Vector2i, rotation: int=0, dims: Vector2i=Vector2i.ONE, move_index: int=-1, unit_price: int=-1, machine_name: String="") -> Dictionary:
	var error: String=model.place(kind,cell,move_index,rotation,true,dims,unit_price)
	if error.is_empty(): error=machine_blocker(model,cell,rotation,dims,move_index)
	var candidate: Dictionary={"cell":[cell.x,cell.y],"rotation":rotation,"footprint":[dims.x,dims.y]}
	if move_index>=0: candidate=model.s.stations[move_index].merged({"cell":[cell.x,cell.y],"rotation":rotation},true)
	var footprint_size: Array=model.station_cells(candidate)
	if move_index>=0: machine_name=model.station_name(model.s.stations[move_index])
	var checks: Dictionary=machine_checks(model,cell,rotation,dims,move_index,Catalogue.service_tiles(machine_name))
	var cost: int=MOVE_COST if move_index>=0 else (unit_price if unit_price>=0 else int(model.PRICES[kind]))
	var work: Vector2i=checks.envelope.cells[0]
	var reach: Array=[]
	if checks.envelope.ok:
		var before: Array=model.s.stations
		model.s.stations=before.duplicate(true)
		if move_index>=0: model.s.stations[move_index].merge({"cell":[cell.x,cell.y],"rotation":rotation},true)
		else: model.s.stations.append(candidate.merged({"kind":kind,"busy":-1,"worked":0}))
		reach=model.path_between(model.receiving_cell(),work)
		model.s.stations=before
	var affected: Array=[]
	for index in model.s.jobs.size():
		var job: Dictionary=model.s.jobs[index]
		if job.status=="Waiting" and int(job.stage)==kind: affected.append({"job":index,"why":"waits for this process"})
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if worker.get("path",[]).any(func(step): return model.cell_vec(step) in footprint_size): affected.append({"worker":index,"why":"walks through the footprint and will be rerouted"})
	# HF-21: a machine being moved keeps its ports and utility needs; the preview says which would fail there.
	var services: Array=[]
	if move_index>=0: services=model.MachineServices.findings(model,model.s.stations[move_index].merged({"cell":[cell.x,cell.y],"rotation":rotation},true),move_index).filter(func(finding): return not finding.ok)
	return {"error":error,"ok":error.is_empty(),"footprint":footprint_size,"cost":cost,"checks":checks,"services":services,
		"connectivity":{"ok":not reach.is_empty() or work==model.receiving_cell(),"steps":reach.size()},
		"access":{"ok":checks.envelope.ok and checks.service.ok},"affected":affected}


## One line for the placement hint: cost, the four checks and affected work, in the player's language.
static func preview_text(preview: Dictionary) -> String:
	var parts: Array=[L.f("Preview %s",L.money(int(preview.cost)))]
	for name in ["body","envelope","service","install"]:
		parts.append(L.f("%s %s",[L.t(CHECK_NAMES[name]),L.t("ok") if preview.checks[name].ok else L.t("blocked")]))
	if int(preview.checks.service.get("depth",1))>1: parts.append(L.f("needs %d clear tiles to service",int(preview.checks.service.depth)))
	parts.append(L.t("connected") if preview.connectivity.ok else L.t("not connected"))
	parts.append(L.f("%d affected",preview.affected.size()))
	for finding in preview.get("services",[]): parts.append(L.dynamic(str(finding.text)))
	return " · ".join(parts)

const CHECK_NAMES={"body":"Body","envelope":"Work position","service":"Service side","install":"Install route"}


## #14: the connections, access and affected work of placing or moving a site item, from the rules check() uses.
static func site_preview(model, id: String, cell: Vector2i, rotation: int=0, size: Vector2i=Vector2i.ZERO, move_uid: int=-1) -> Dictionary:
	var dims: Vector2i=dims_for(model,id,cell,rotation,size)
	var cells: Array=cells_of(cell,dims)
	var kind: String=layer(id)
	var out: Dictionary={"effect":effect_text(model.s,id),"access":null,"steps":-1,"door":"","machines":-1,"orders":0,"people":0}
	var blocked: Dictionary=obstacles(model.s,move_uid)
	if kind in ["object","wall"]:
		for tile in cells: blocked[tile]=true
		for worker in model.s.workers:
			if not worker.has("departed") and worker.get("path",[]).any(func(step): return model.cell_vec(step) in cells): out.people+=1
	if kind=="object": out.access=access_tile(cell,dims,rotation)
	elif kind in ["door","unit"]: out.access=cell
	if out.access!=null:
		var entry: Vector2i=model.receiving_cell()
		var path: Array=model.path_between(entry,out.access,Vector2i(-1,-1),blocked)
		if out.access==entry: out.steps=0
		elif not path.is_empty(): out.steps=path.size()
	if kind=="truck": out.door=str(door_tiles(model).get(cell,""))
	elif id=="y03": out.door=leveller_door(model,cells,door_tiles(model,move_uid))
	if kind=="overhead":
		var served: Array=model.s.stations.filter(func(station): return model.station_cells(station).any(func(tile): return tile in cells))
		var kinds: Array=served.map(func(station): return int(station.kind))
		out.machines=served.size()
		out.orders=model.s.jobs.filter(func(job): return OrderStatus.is_wip(job) and int(job.stage) in kinds).size()
	elif effect_for(model.s,id) in ["staging","packing","carrier"]:
		out.orders=model.s.jobs.filter(func(job): return OrderStatus.is_on_floor(job) or OrderStatus.is_unreleased(job)).size()
	return out

static func site_preview_text(preview: Dictionary) -> String:
	var parts: Array=[str(preview.effect)]
	if preview.access!=null: parts.append(L.f("access %d steps from receiving",int(preview.steps)) if preview.steps>=0 else L.t("access cannot be reached from receiving"))
	if not str(preview.door).is_empty(): parts.append(L.f("serves %s",str(preview.door)))
	if preview.machines>=0: parts.append(L.f("%d machine(s) under it",int(preview.machines)))
	if preview.orders>0: parts.append(L.f("%d order(s) affected",int(preview.orders)))
	if preview.people>0: parts.append(L.f("%d person(s) rerouted",int(preview.people)))
	return " · ".join(parts)


const DETOUR=5

## The steps from receiving to each machine and to dispatch, -1 where nobody can walk.
static func walks(model) -> Dictionary:
	var found: Dictionary={}
	var entry: Vector2i=model.receiving_cell()
	for index in model.s.stations.size():
		found[str(index)]={"name":model.station_name(model.s.stations[index]),"steps":walk_steps(model,entry,model.service_cell(index))}
	found.dispatch={"name":"dispatch","steps":walk_steps(model,entry,model.dispatch_cell())}
	return found

static func walk_steps(model, from: Vector2i, to: Vector2i) -> int:
	var path: Array=model.path_between(from,to)
	return path.size() if from==to or not path.is_empty() else -1

## G-135: the walk that a change made longest, or cut, in one sentence; "" when none grew by DETOUR steps.
static func detour(before: Dictionary, after: Dictionary) -> String:
	var worst: int=DETOUR-1
	var text: String=""
	for key in before:
		if not after.has(key) or int(before[key].steps)<0: continue
		var name: String=L.t("dispatch") if key=="dispatch" else L.dynamic(str(after[key].name))
		if int(after[key].steps)<0: return L.f("Nobody can walk from receiving to %s any more.",name)
		var longer: int=int(after[key].steps)-int(before[key].steps)
		if longer<=worst: continue
		worst=longer
		text=L.f("The walk from receiving to %s is now %d steps longer.",[name,longer])
	return text


## #14: what removing a machine (station>=0) or placed item would do, run on a copy so it agrees with the commit.
static func removal_preview(model, station: int, uid: int=-1) -> Dictionary:
	var sample=model.copy_model()
	var out: Dictionary={"ok":false,"reason":"","credit":0,"cells":[],"waiting":0,"remaining":0,"belts":0,"name":"","effect":""}
	if station>=0 and station<model.s.stations.size():
		var entry: Dictionary=model.s.stations[station]
		out.name=model.station_name(entry)
		out.cells=model.station_cells(entry)
		out.waiting=model.s.jobs.filter(func(job): return job.status=="Waiting" and int(job.stage)==int(entry.kind)).size()
		out.remaining=model.s.stations.filter(func(other): return int(other.kind)==int(entry.kind)).size()-1
		var face: Vector2i=model.service_cell(station)
		out.belts=model.s.get("links",[]).filter(func(link): return model.cell_vec(link.from)==face or model.cell_vec(link.to)==face).size()
		var result: String=sample.dismantle_station(station)
		out.ok=result.begins_with("Dismantled")
		if not out.ok: out.reason=result
	else:
		var index: int=find(model.s,uid)
		if index<0:
			out.reason="Select a station first."
			return out
		out.name=shown_label(model.s.site_items[index])
		out.cells=item_cells(model.s.site_items[index])
		out.effect=effect_text(model.s,str(model.s.site_items[index].id))
		var result: String=dismantle(sample,uid)
		out.ok=succeeded(sample)
		if not out.ok: out.reason=result
	out.credit=roundi(float(sample.s.cash)-float(model.s.cash))
	return out

static func removal_text(preview: Dictionary) -> String:
	if not preview.ok: return L.f("Cannot remove: %s",L.dynamic(str(preview.reason)))
	if int(preview.credit)<0: return L.f("Removing %s: it is broken, so haulage costs %s · frees %d tile(s) · Ctrl+Z undoes",[L.dynamic(str(preview.name)),L.money(-int(preview.credit)),preview.cells.size()])
	if not str(preview.effect).is_empty(): return L.f("Removing %s: frees %d tile(s) · credit %s · the site loses what it does (%s) · Ctrl+Z undoes",
		[L.dynamic(str(preview.name)),preview.cells.size(),L.money(int(preview.credit)),str(preview.effect)])
	return L.f("Removing %s: frees %d tile(s) · credit %s · %d order(s) wait for this process · %d such machine(s) remain · %d belt end(s) cut · Ctrl+Z undoes",
		[L.dynamic(str(preview.name)),preview.cells.size(),L.money(int(preview.credit)),int(preview.waiting),int(preview.remaining),int(preview.belts)])


## PX-035: every selectable object projected on a floor tile, top first: machines, people, then placed
## site items (rooms and areas last, since they lie under the others). Each {"kind","index","label"}.
static func objects_at(model, cell: Vector2i) -> Array:
	var found: Array=[]
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		if cell in model.station_cells(station): found.append({"kind":"station","index":index,"label":str(station.get("name",model.TYPES[int(station.kind)]))})
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if model.cell_vec(worker.cell)==cell and not worker.has("departed"): found.append({"kind":"worker","index":index,"label":str(worker.name)})
	var placed: Array=[]
	for item in items(model.s):
		if cell in item_cells(item): placed.append({"kind":"item","index":int(item.uid),"label":shown_label(item),"area":layer(str(item.id)) in RESIZABLE_LAYERS})
	placed.sort_custom(func(a,b): return int(a.area)<int(b.area))
	found.append_array(placed)
	return found


## HF-24: overlay findings for a placement preview, one per check, each classified as proven by the
## layout inputs, a scenario warning or unknown, and linked to the tiles it concerns.
static func overlay_findings(model, preview: Dictionary) -> Array:
	var findings: Array=[]
	for name in ["body","envelope","service","install"]:
		var check_entry: Dictionary=preview.checks[name]
		findings.append({"check":name,"ok":check_entry.ok,"cells":check_entry.cells,"class":"proven","reason":check_entry.reason})
	findings.append({"check":"connectivity","ok":preview.connectivity.ok,"cells":preview.footprint,"class":"proven",
		"reason":"" if preview.connectivity.ok else "The work position cannot be reached from receiving."})
	var exits: Array=model.s.get("site",{}).get("exits",[])
	findings.append({"check":"egress","ok":true,"cells":[],"class":"warning" if not exits.is_empty() else "unknown",
		"reason":"Egress is not modelled for this site: no exits are recorded." if exits.is_empty() else "Exits are recorded; egress width is a scenario warning, not proven."})
	return findings

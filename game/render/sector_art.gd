extends RefCounted
## Build 13C sector dressing (PX-022). Each sector (fabrication, electrical, industrial) gets a signature set of
## real-scale storage props, so a floor capture says which sector it is from shapes and materials, not from a label
## or a colour. Storage stands inside the building, against the back walls, clear of machines, their service tiles,
## receiving, dispatch, fixtures and the walking routes from receiving to each machine. Props are art only and never
## change the simulation. Which silhouettes are told apart by a person at play zoom is a human check; the tests prove
## only that the three signature sets differ in shape and material.
const FloorArt=preload("res://game/render/floor_art.gd")
## Sprite ids from Art/Floor. fabrication: sheet and bar stock, hand tools. electrical: small-parts shelving and
## flow racks, ESD-quarantine cage. industrial: pallet racking and a finished-goods bay.
const SIGNATURE={
	0:["s03","s02","s08"],
	1:["s04","s05","s09"],
	2:["s00","s01","s11"],
}
const NAMES=["fabrication","electrical","industrial"]
const MAX_PROPS=6

static var _cache: Dictionary={}


static func props(sector: int) -> Array:
	return SIGNATURE.get(sector,[])


## Outline numbers of a prop (sprite box and footprint). Different sectors should differ here.
static func silhouette(id: String) -> Array:
	var rec: Dictionary=FloorArt.sprite(id)
	if rec.is_empty(): return []
	return [int(rec.footprint[0]),int(rec.footprint[1]),int(rec.w),int(rec.h)]


## Sector of the running business, or -1 when there is none (no dressing is drawn then).
static func sector_of(model) -> int:
	var business=model.s.get("business",{})
	if not business is Dictionary or not business.has("sector"): return -1
	var sector: int=int(business.sector)
	return sector if SIGNATURE.has(sector) else -1


## Tiles the dressing must stay clear of: receiving, dispatch, the yard truck and placed fixtures, with a margin.
static func reserved(model) -> Array:
	var keep: Array=[model.receiving_cell()]
	if model.s.get("site",{}).has("dispatch"): keep.append(model.dispatch_cell())
	var truck: Dictionary=model.s.get("supply",{}).get("receiving",{}).get("yard_truck",{})
	if not truck.is_empty(): keep.append(model.cell_vec(truck.cell))
	for fixture in FloorArt.fixtures(model.s.get("site",{})): keep.append(fixture.cell)
	for fixture in FloorArt.placed(model): keep.append(fixture.cell)
	return keep


## Floor tiles storage must keep off: each machine and its service tile with a one-tile aisle, the walking route
## from receiving to every service tile and to dispatch, and the crew's tiles.
static func busy_tiles(model) -> Dictionary:
	var busy: Dictionary={}
	var entry: Vector2i=model.receiving_cell()
	var targets: Array=[]
	if model.s.get("site",{}).has("dispatch"): targets.append(model.dispatch_cell())
	for index in model.s.stations.size():
		var cells: Array=model.station_cells(model.s.stations[index])
		cells.append(model.service_cell(index))
		targets.append(model.service_cell(index))
		for cell in cells:
			for dx in range(-1,2):
				for dy in range(-1,2): busy[model.cell_vec(cell)+Vector2i(dx,dy)]=true
	for target in targets:
		for tile in model.path_between(entry,model.cell_vec(target)): busy[model.cell_vec(tile)]=true
	# Where the crew stand when the layout is drawn, which at shift start is where they line up.
	for worker in model.s.workers:
		if worker.has("departed"): continue
		for dx in range(-1,2):
			for dy in range(-1,2): busy[model.cell_vec(worker.cell)+Vector2i(dx,dy)]=true
	return busy

## A floor tile against a back wall (the far edges of the iso view), where storage hides no floor.
static func against_back_wall(model, cell: Vector2i) -> bool:
	return model.floor_has(cell) and (not model.floor_has(cell+Vector2i.LEFT) or not model.floor_has(cell+Vector2i.UP))

## Placements [{id, cell, size}] for the model's sector: free floor tiles along the back walls, scanned row by row,
## spaced one tile apart, cycling through the sector's props.
static func placements(model, sector: int) -> Array:
	var out: Array=[]
	var ids: Array=props(sector)
	if ids.is_empty(): return out
	var keep: Array=reserved(model)
	var busy: Dictionary=busy_tiles(model)
	var taken: Array=[]
	var next: int=0
	for y in model.site_height():
		for x in model.site_width():
			var cell: Vector2i=Vector2i(x,y)
			if out.size()>=MAX_PROPS or not against_back_wall(model,cell): continue
			var id: String=str(ids[next%ids.size()])
			var size: Vector2i=FloorArt.item_size(id)
			var ok: bool=true
			for dx in size.x:
				for dy in size.y:
					var tile: Vector2i=cell+Vector2i(dx,dy)
					if not model.floor_has(tile) or busy.has(tile) or model.blocked(tile): ok=false
					for other in keep:
						if absi(tile.x-other.x)<=2 and absi(tile.y-other.y)<=2: ok=false
					for other in taken:
						if absi(tile.x-other.x)<=1 and absi(tile.y-other.y)<=1: ok=false
			if not ok: continue
			var tiles: Array=[]
			for dx in size.x:
				for dy in size.y: tiles.append(cell+Vector2i(dx,dy))
			out.append({"id":id,"cell":cell,"size":size})
			taken.append_array(tiles)
			next+=1
	return out

## Cached by layout so the scan runs when the site changes, not every frame.
static func cached(model, sector: int) -> Array:
	var key: int=hash([sector,model.site_width(),model.site_height(),model.s.get("site",{}).get("mask",[]).size(),model.receiving_cell(),
		model.s.get("site",{}).get("fixtures",[]).size(),model.s.get("site",{}).get("dispatch",null),model.s.stations.map(func(station): return [station.cell,station.get("rotation",0)])])
	if not _cache.has(key):
		if _cache.size()>16: _cache.clear()
		_cache[key]=placements(model,sector)
	return _cache[key]


static func draw_dressing(canvas, model, zoom: float) -> void:
	var sector: int=sector_of(model)
	if sector<0: return
	var items: Array=[]
	for item in cached(model,sector):
		var blocked: bool=false
		for dx in item.size.x:
			for dy in item.size.y:
				if not model.floor_has(item.cell+Vector2i(dx,dy)) or model.blocked(item.cell+Vector2i(dx,dy)): blocked=true
		if not blocked: items.append(item)
	for item in items: item.depth=FloorArt.depth(canvas,Vector2(item.cell)+Vector2(item.size-Vector2i.ONE)*0.5)
	items.sort_custom(func(a,b): return a.depth<b.depth)
	for item in items: FloorArt.draw_item(canvas,item.id,item.cell,item.size,zoom)

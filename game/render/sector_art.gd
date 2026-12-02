extends RefCounted
## Build 13C sector dressing (PX-022). Each sector (fabrication, electrical, industrial) gets a signature set of
## real-scale storage props placed on the yard apron outside the floor, so a floor capture says which sector it
## is from shapes and materials, not from a label or a colour. Props are art only: they sit on tiles that are
## not floor, away from the receiving, dispatch, yard-truck and fixture tiles, and never change the simulation.
## Which silhouettes are told apart by a person at play zoom is a human check; the tests prove only that the
## three signature sets differ in shape and material.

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
const APRON=3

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


static func near_floor(model, cell: Vector2i) -> bool:
	for dx in range(-1,2):
		for dy in range(-1,2):
			if model.floor_has(cell+Vector2i(dx,dy)): return true
	return false


## Placements [{id, cell, size}] for the model's sector: apron tiles on the back, east and south sides (never the
## west side, where the entrance markers are), spaced one tile apart, cycling through the sector's props.
static func placements(model, sector: int) -> Array:
	var out: Array=[]
	var ids: Array=props(sector)
	if ids.is_empty(): return out
	var keep: Array=reserved(model)
	var w: int=model.site_width()
	var h: int=model.site_height()
	var taken: Array=[]
	var order: Array=[]
	for y in range(-APRON,0):
		for x in range(0,w+APRON): order.append(Vector2i(x,y))
	for x in range(w,w+APRON):
		for y in range(0,h+APRON): order.append(Vector2i(x,y))
	for y in range(h,h+APRON):
		for x in range(0,w): order.append(Vector2i(x,y))
	var next: int=0
	for cell in order:
		if out.size()>=MAX_PROPS: break
		var id: String=str(ids[next%ids.size()])
		var size: Vector2i=FloorArt.item_size(id)
		var ok: bool=near_floor(model,cell) or near_floor(model,cell+size-Vector2i.ONE)
		var tiles: Array=[]
		for dx in size.x:
			for dy in size.y: tiles.append(cell+Vector2i(dx,dy))
		for tile in tiles:
			if not ok: break
			if model.floor_has(tile): ok=false
			for other in keep:
				if absi(tile.x-other.x)<=2 and absi(tile.y-other.y)<=2: ok=false
			for other in taken:
				if absi(tile.x-other.x)<=1 and absi(tile.y-other.y)<=1: ok=false
		if not ok: continue
		out.append({"id":id,"cell":cell,"size":size})
		taken.append_array(tiles)
		next+=1
	return out


## Cached by layout so the scan runs when the site changes, not every frame.
static func cached(model, sector: int) -> Array:
	var key: int=hash([sector,model.site_width(),model.site_height(),model.s.get("site",{}).get("mask",[]).size(),model.receiving_cell(),
		model.s.get("site",{}).get("fixtures",[]).size(),model.s.get("site",{}).get("dispatch",null),model.s.stations.size()])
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
				if model.floor_has(item.cell+Vector2i(dx,dy)): blocked=true
		if not blocked: items.append(item)
	for item in items: item.depth=FloorArt.depth(canvas,Vector2(item.cell)+Vector2(item.size-Vector2i.ONE)*0.5)
	items.sort_custom(func(a,b): return a.depth<b.depth)
	for item in items: FloorArt.draw_item(canvas,item.id,item.cell,item.size,zoom)

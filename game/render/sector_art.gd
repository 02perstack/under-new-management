extends RefCounted
## Sector dressing (PX-022). Each sector (fabrication, electrical, industrial) gets a signature set of
## real-scale storage props, so a floor capture says which sector it is from shapes and materials, not from a label
## or a colour. Storage stands inside the building, against the back walls, clear of machines, their service tiles,
## receiving, dispatch, fixtures and the walking routes from receiving to each machine. Props are art only and never
## change the simulation. Which silhouettes are told apart by a person at play zoom is a human check; the tests prove
## only that the three signature sets differ in shape and material.
const Batched=preload("res://game/render/batched.gd")
const Catalog=preload("res://game/sim/product_catalog.gd")
const CraneBay=preload("res://game/sim/crane_bay.gd")
const FloorArt=preload("res://game/render/floor_art.gd")
## Sprite ids from Art/Floor. fabrication: sheet and bar stock, hand tools. electrical: small-parts shelving and
## flow racks, ESD-quarantine cage. industrial: pallet racking and a finished-goods bay.
const SIGNATURE={
	"electronics":["gown_rail","esd_cabinet","ground_post"],
	"food":["hand_sink","hose_reel","allergen_board"],
	"moulding":["resin_dryer","granulator","resin_box"],
	"cleanroom":["flow_cabinet","gown_bench","pass_hatch"],
	0:["s03","s02","s08"],
	1:["s04","s05","s09"],
	2:["s00","s01","s11"],
}
const NAMES=["fabrication","electrical","industrial"]
const MAX_PROPS=6

static var _cache: Dictionary={}

## #155 #157-#159: the sector floors (quality_gates.environment.sector). Their props, bench mats and machine
## toppers are drawn from boxes, so they add no image files. A box is [x, y, width, depth, base, height, colour]:
## the first four in tiles from the centre, base and height in screen pixels at zoom 1.
const WORDS={"electronic":"electronics","food":"food","mould":"moulding","cleanroom":"cleanroom"}
## The stage whose machines carry the sector's topper.
const PROCESS_STAGE={"electronics":7,"food":1,"moulding":0,"cleanroom":1}
const MAT={"electronics":Color("2f7f86"),"food":Color("7fa6bd"),"moulding":Color("b08a45"),"cleanroom":Color("dfe8ea")}
const BARE=Color("d98b2b")
const BOXES={
	"gown_rail":[[-0.36,0.0,0.05,0.05,0,38,"4a5557"],[0.36,0.0,0.05,0.05,0,38,"4a5557"],[-0.22,0.0,0.16,0.1,12,22,"7fb6d9"],[0.0,0.0,0.16,0.1,12,22,"a9d0ea"],[0.22,0.0,0.16,0.1,12,22,"7fb6d9"],[0.0,0.0,0.78,0.05,36,3,"4a5557"]],
	"esd_cabinet":[[0.0,0.0,0.66,0.4,0,30,"39454a"],[0.0,0.0,0.7,0.44,30,4,"e5c23a"],[0.0,0.22,0.5,0.03,10,3,"e5c23a"],[0.0,0.22,0.5,0.03,20,3,"e5c23a"]],
	"ground_post":[[0.0,0.0,0.22,0.22,0,3,"2b3133"],[0.0,0.0,0.07,0.07,3,30,"e5c23a"],[0.0,0.0,0.3,0.14,33,10,"e5c23a"],[0.0,0.08,0.12,0.03,35,6,"20282a"]],
	"hand_sink":[[0.0,0.0,0.7,0.42,0,20,"b9c4c8"],[0.0,0.02,0.5,0.26,20,2,"5f8ea6"],[0.0,-0.18,0.06,0.06,20,14,"8d999e"],[0.0,-0.11,0.05,0.18,32,3,"8d999e"]],
	"hose_reel":[[0.0,0.0,0.09,0.09,0,18,"8d999e"],[0.0,0.0,0.42,0.12,18,20,"b23a32"],[0.0,0.07,0.16,0.03,25,6,"d9dee0"],[0.24,0.12,0.05,0.05,0,22,"2b3133"]],
	"allergen_board":[[0.0,0.0,0.72,0.08,8,32,"e9e6dc"],[-0.2,0.06,0.08,0.03,14,20,"7a4fa0"],[0.02,0.06,0.18,0.03,26,8,"7a4fa0"],[0.24,0.06,0.07,0.03,16,18,"7a4fa0"]],
	"resin_dryer":[[0.0,0.0,0.5,0.5,0,10,"4a5557"],[0.0,0.0,0.3,0.3,10,8,"8d999e"],[0.0,0.0,0.46,0.46,18,28,"c3ccd0"],[0.0,0.0,0.3,0.3,46,5,"d9732f"]],
	"granulator":[[0.0,0.0,0.62,0.48,0,22,"5d7355"],[0.0,0.0,0.4,0.34,22,10,"4a5557"],[0.0,0.0,0.56,0.46,32,6,"6c8463"],[0.0,0.26,0.14,0.03,8,7,"d9732f"]],
	"resin_box":[[0.0,0.0,0.76,0.76,0,4,"8a6a43"],[0.0,0.0,0.68,0.68,4,22,"b58e5c"],[0.0,0.0,0.54,0.54,26,3,"f1ede0"]],
	"flow_cabinet":[[0.0,0.0,0.72,0.46,0,20,"e7eef0"],[0.0,-0.17,0.72,0.1,20,22,"cfdadd"],[0.0,0.0,0.76,0.5,42,7,"eef4f5"],[0.0,0.0,0.6,0.36,41,1,"8fd4e6"]],
	"gown_bench":[[0.0,0.0,0.74,0.3,0,9,"b9c4c8"],[-0.18,0.0,0.26,0.22,9,5,"f4f7f8"],[0.16,0.0,0.22,0.22,9,9,"f4f7f8"],[0.0,-0.24,0.7,0.06,18,18,"e7eef0"]],
	"pass_hatch":[[0.0,0.0,0.56,0.46,0,16,"8d999e"],[0.0,0.0,0.62,0.5,16,26,"cfd8db"],[0.0,0.26,0.36,0.02,22,14,"6fa9c4"],[0.2,0.28,0.04,0.02,24,8,"2b3133"]],
	"electronics":[[-0.3,-0.2,0.06,0.06,20,22,"4a5557"],[-0.18,-0.12,0.28,0.05,40,3,"4a5557"],[-0.04,-0.04,0.2,0.2,37,4,"e5c23a"]],
	"food":[[0.0,0.0,0.14,0.14,30,8,"8d999e"],[0.0,0.0,0.44,0.44,38,14,"c3ccd0"],[0.0,0.0,0.48,0.48,52,3,"dfe6e8"],[-0.18,0.16,0.06,0.06,22,12,"8d999e"],[0.18,0.16,0.06,0.06,22,12,"8d999e"]],
	"moulding":[[0.0,0.0,0.16,0.16,30,8,"4a5557"],[0.0,0.0,0.28,0.28,38,6,"d9732f"],[0.0,0.0,0.44,0.44,44,12,"e8913f"],[0.0,0.0,0.3,0.3,56,3,"4a5557"]],
	"cleanroom":[[-0.42,-0.42,0.05,0.05,0,52,"cfd8db"],[0.42,-0.42,0.05,0.05,0,52,"cfd8db"],[-0.42,0.42,0.05,0.05,0,52,"cfd8db"],[0.42,0.42,0.05,0.05,0,52,"cfd8db"],[0.0,0.0,0.9,0.9,52,5,"eef4f5c8"]],
}


static func props(sector) -> Array:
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


## "electronics", "food", "moulding", "cleanroom" or "" for a floor without one of these sector packs.
static func environment_of(model) -> String:
	var text: String=str(model.s.get("quality_gates",{}).get("environment",{}).get("sector","")).to_lower()
	for word in WORDS:
		if text.contains(word): return WORDS[word]
	return ""


## What dresses this floor: a sector pack's name, else the business sector number, else -1.
static func dressing_of(model):
	var pack: String=environment_of(model)
	return sector_of(model) if pack.is_empty() else pack


## Names of this sector's controls for a machine's stage that are not in place yet.
static func missing_controls(model, stage: int) -> Array:
	var environment: Dictionary=model.s.get("quality_gates",{}).get("environment",{})
	return environment.get("controls",[]).filter(func(entry): return not entry.get("crossing",false) and int(entry.get("stage",0))==stage and entry.id not in environment.on).map(func(entry): return entry.name)


## "ready" (every control for this stage is in place), "bare" (one is missing) or "" (no control here).
static func mat_state(model, stage: int) -> String:
	if environment_of(model).is_empty(): return ""
	if not model.s.quality_gates.environment.controls.any(func(entry): return not entry.get("crossing",false) and int(entry.get("stage",0))==stage): return ""
	return "ready" if missing_controls(model,stage).is_empty() else "bare"


## G-065: from the wiring chapter on, each Electrical bench of a campaign stands on a clean mat under its own lamp.
static func wiring_area(model, station: Dictionary) -> bool:
	return int(station.kind)==PROCESS_STAGE.electronics and Catalog.chapter_steps(model.s)>=Catalog.WIRED_CHAPTER and sector_of(model)>=Catalog.ELECTRICAL_SECTOR and environment_of(model).is_empty()


## Under a machine: the sector's mat once its controls are in place, a broken amber edge while one is missing,
## so the state reads from the shape and not only from the colour.
static func draw_mat(canvas, model, station: Dictionary, zoom: float) -> void:
	var lit: bool=wiring_area(model,station)
	var state: String="ready" if lit else mat_state(model,int(station.kind))
	if state.is_empty(): return
	var pack: String="electronics" if lit else environment_of(model)
	# One apron round the whole footprint, wide enough to show past the machine standing on it.
	var low:=Vector2(INF,INF)
	var high:=-low
	for tile in model.station_cells(station):
		low=low.min(Vector2(model.cell_vec(tile)))
		high=high.max(Vector2(model.cell_vec(tile)))
	if lit: # the light the lamp throws on the floor
		var near: Vector2=low-Vector2(1.3,1.3)
		var far: Vector2=high+Vector2(1.3,1.3)
		Batched.polygon(canvas,PackedVector2Array([canvas.iso(near),canvas.iso(Vector2(far.x,near.y)),canvas.iso(far),canvas.iso(Vector2(near.x,far.y))]),Color(1.0,0.94,0.72,0.3))
	low-=Vector2(0.68,0.68)
	high+=Vector2(0.68,0.68)
	var points: PackedVector2Array=[canvas.iso(low),canvas.iso(Vector2(high.x,low.y)),canvas.iso(high),canvas.iso(Vector2(low.x,high.y))]
	if state=="ready":
		Batched.polygon(canvas,points,MAT[pack])
		points.append(points[0])
		Batched.polyline(canvas,points,MAT[pack].darkened(0.4),maxf(1.0,2.0*zoom),true)
	else:
		for side in 4: canvas.draw_dashed_line(points[side],points[(side+1)%4],BARE,maxf(1.0,3.0*zoom),6.0*zoom)


## Over a machine of the sector's own process: filler heads, resin hoppers, a bench lamp or a clean-air canopy.
static func has_topper(model, station: Dictionary) -> bool:
	var pack: String=environment_of(model)
	return wiring_area(model,station) or (not pack.is_empty() and int(station.kind)==PROCESS_STAGE[pack])


static func draw_topper(canvas, model, station: Dictionary, zoom: float) -> void:
	if not has_topper(model,station): return
	var centre:=Vector2.ZERO
	var cells: Array=model.station_cells(station)
	for tile in cells: centre+=Vector2(model.cell_vec(tile))
	draw_boxes(canvas,BOXES["electronics" if wiring_area(model,station) else environment_of(model)],centre/cells.size(),zoom)


## G-065: the crane bay of the industrial chapter. The floor gets a dashed edge; the crane stands over everything on it.
static func draw_bay_floor(canvas, model, zoom: float) -> void:
	var bay: Rect2=Rect2(CraneBay.bay(model.s))
	if not bay.has_area(): return
	var a: Vector2=bay.position-Vector2(0.42,0.42)
	var b: Vector2=bay.end-Vector2(0.58,0.58)
	var points: Array=[canvas.iso(a),canvas.iso(Vector2(b.x,a.y)),canvas.iso(b),canvas.iso(Vector2(a.x,b.y))]
	for side in 4: canvas.draw_dashed_line(points[side],points[(side+1)%4],CRANE,maxf(1.0,3.0*zoom),9.0*zoom)


const CRANE=Color("e8b923")
const CRANE_HEIGHT=92.0
## The bridge stands over the way out. Its hook hangs low while a frame is on it, high while the crane is free.
static func draw_crane(canvas, model, zoom: float) -> void:
	var bay: Rect2=Rect2(CraneBay.bay(model.s))
	if not bay.has_area(): return
	var up:=Vector2(0,-CRANE_HEIGHT*zoom)
	var from: Vector2=bay.position-Vector2(0.4,0.4)
	var to: Vector2=bay.end-Vector2(0.6,0.6)
	for x in [from.x,to.x]:
		for y in [from.y,to.y]: Batched.line(canvas,canvas.iso(Vector2(x,y)),canvas.iso(Vector2(x,y))+up,Color("4a5557"),4.0*zoom,true)
		Batched.line(canvas,canvas.iso(Vector2(x,from.y))+up,canvas.iso(Vector2(x,to.y))+up,CRANE.darkened(0.25),3.0*zoom,true)
	var over: Vector2=Vector2(model.dispatch_cell()) if bay.has_point(Vector2(model.dispatch_cell())) else bay.get_center()
	Batched.line(canvas,canvas.iso(Vector2(from.x,over.y))+up,canvas.iso(Vector2(to.x,over.y))+up,CRANE,7.0*zoom,true)
	var trolley: Vector2=canvas.iso(over)+up
	var busy: bool=int(model.s.minute)<int(CraneBay.record(model.s).get("free_at",0))
	var hook: Vector2=trolley+Vector2(0,(62.0 if busy else 26.0)*zoom)
	Batched.line(canvas,trolley,hook,Color("20282a"),2.0*zoom,true)
	Batched.circle(canvas,trolley,5.0*zoom,Color("4a5557"))
	Batched.circle(canvas,hook,4.0*zoom,CRANE)


## Boxes drawn bottom up, then far to near, with each box's far sides first, so every camera turn reads right.
static func draw_boxes(canvas, boxes: Array, centre: Vector2, zoom: float) -> void:
	var order: Array=boxes.duplicate()
	var key=func(box: Array): return float(box[4])*100.0+FloorArt.depth(canvas,centre+Vector2(box[0],box[1]))
	order.sort_custom(func(a,b): return key.call(a)<key.call(b))
	for box in order:
		var half:=Vector2(box[2],box[3])*0.5
		var at: Vector2=centre+Vector2(box[0],box[1])
		var base: Array=[canvas.iso(at-half),canvas.iso(at+Vector2(half.x,-half.y)),canvas.iso(at+half),canvas.iso(at+Vector2(-half.x,half.y))]
		var low:=Vector2(0,-float(box[4])*zoom)
		var high:=Vector2(0,-float(box[4]+box[5])*zoom)
		var colour:=Color(str(box[6]))
		var sides: Array=[0,1,2,3]
		sides.sort_custom(func(a,b): return base[a].y+base[(a+1)%4].y<base[b].y+base[(b+1)%4].y)
		for side in [sides[2],sides[3]]:
			var from: Vector2=base[side]
			var to: Vector2=base[(side+1)%4]
			if absf(from.x-to.x)<0.5: continue
			Batched.polygon(canvas,PackedVector2Array([from+low,to+low,to+high,from+high]),colour.darkened(0.35 if side%2==0 else 0.18))
		Batched.polygon(canvas,PackedVector2Array([base[0]+high,base[1]+high,base[2]+high,base[3]+high]),colour)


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
static func placements(model, sector) -> Array:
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
			var size: Vector2i=Vector2i.ONE if BOXES.has(id) else FloorArt.item_size(id)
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
static func cached(model, sector) -> Array:
	var key: int=hash([sector,model.site_width(),model.site_height(),model.s.get("site",{}).get("mask",[]).size(),model.receiving_cell(),
		model.s.get("site",{}).get("fixtures",[]).size(),model.s.get("site",{}).get("dispatch",null),model.s.stations.map(func(station): return [station.cell,station.get("rotation",0)])])
	if not _cache.has(key):
		if _cache.size()>16: _cache.clear()
		_cache[key]=placements(model,sector)
	return _cache[key]


static func draw_dressing(canvas, model, zoom: float) -> void:
	var sector=dressing_of(model)
	if sector is int and sector<0: return
	var items: Array=[]
	for item in cached(model,sector):
		var blocked: bool=false
		for dx in item.size.x:
			for dy in item.size.y:
				if not model.floor_has(item.cell+Vector2i(dx,dy)) or model.blocked(item.cell+Vector2i(dx,dy)): blocked=true
		if not blocked: items.append(item)
	for item in items: item.depth=FloorArt.depth(canvas,Vector2(item.cell)+Vector2(item.size-Vector2i.ONE)*0.5)
	items.sort_custom(func(a,b): return a.depth<b.depth)
	for item in items:
		if BOXES.has(item.id): draw_boxes(canvas,BOXES[item.id],Vector2(item.cell),zoom)
		else: FloorArt.draw_item(canvas,item.id,item.cell,item.size,zoom)

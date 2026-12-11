extends RefCounted
## HF-21: a machine's infeed and outfeed ports, the utilities it needs, its infeed attachment and the
## long-stock rule, checked against the floor. Utility supply points are authored on the site.

const Units=preload("res://game/sim/units.gd")
const Parts=preload("res://game/sim/production_parts.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const KINDS=["power","air","extraction","water"]
const KIND_NAMES={"power":"Power","air":"Compressed air","extraction":"Extraction","water":"Water"}
## A drop, hose or duct reaches this many tiles from the machine body (game assumption).
const REACH=3
const PORTS=["infeed","outfeed"]
## Port sides turn with the machine: 0 is the operator side, then clockwise.
const SIDES=["Operator side","Clockwise from operator","Opposite operator","Anticlockwise from operator"]
const ATTACHMENTS=["none","stowed","fitted"]
## Catalogue default, used for the long-stock rule on an unmeasured site.
const DEFAULT_TILE_CM=200

static func valid_station(station: Dictionary) -> bool:
	for port in PORTS:
		if station.has(port) and not Units.whole(station[port],0,3): return false
	var needs=station.get("utilities",[])
	if not needs is Array or not needs.all(func(kind): return kind in KINDS): return false
	return station.get("attachment","none") in ATTACHMENTS

static func valid_supplies(site: Dictionary) -> bool:
	var supplies=site.get("utilities",{})
	if not supplies is Dictionary: return false
	for kind in supplies:
		if kind not in KINDS or not supplies[kind] is Array: return false
		for point in supplies[kind]:
			if not point is Array or point.size()!=2 or not Units.whole(point[0],0,int(site.width)-1) or not Units.whole(point[1],0,int(site.height)-1): return false
	return true

static func set_supply(site: Dictionary, cell: Vector2i, kind: String) -> void:
	var supplies: Dictionary=site.get("utilities",{})
	var had: bool=supplies.get(kind,[]).any(func(point): return int(point[0])==cell.x and int(point[1])==cell.y)
	var points: Array=supplies.get(kind,[]).filter(func(point): return int(point[0])!=cell.x or int(point[1])!=cell.y)
	if not had: points.append([cell.x,cell.y])
	if points.is_empty(): supplies.erase(kind)
	else: supplies[kind]=points
	if supplies.is_empty(): site.erase("utilities")
	else: site.utilities=supplies

## Tiles the stock needs clear beyond a port: its length in tiles, plus one for a fitted infeed table.
static func run_tiles(model, station: Dictionary, port: String) -> int:
	var tile_cm: int=int(model.s.get("site",{}).get("tile_cm",DEFAULT_TILE_CM))
	var length: int=int(station.get("max_workpiece",{}).get("cm",0))
	var run: int=maxi(1,ceili(float(length)/tile_cm))
	return run+(1 if port=="infeed" and station.get("attachment","none")=="fitted" else 0)

## The straight run of tiles out from the middle of a port's side.
static func port_cells(model, station: Dictionary, port: String) -> Array[Vector2i]:
	var cells: Array[Vector2i]=[]
	if not station.has(port): return cells
	var anchor: Vector2i=model.cell_vec(station.cell)
	var size: Vector2i=model.footprint_size(station)
	var direction: Vector2i=model.SERVICE_DIRECTIONS[(int(station.get("rotation",0))+int(station[port]))%4]
	var start: Vector2i=anchor+Vector2i((size.x-1)/2,(size.y-1)/2)
	if direction.x!=0: start.x=anchor.x+(size.x-1 if direction.x>0 else 0)
	else: start.y=anchor.y+(size.y-1 if direction.y>0 else 0)
	for step in run_tiles(model,station,port): cells.append(start+direction*(step+1))
	return cells

## One finding per port and per needed utility: {check, ok, class, cells, text}. `class` is proven (by the
## layout), warning (a scenario rule) or unknown (the site records nothing to check against).
static func findings(model, station: Dictionary, skip: int=-1) -> Array:
	var out: Array=[]
	var taken: Dictionary={}
	for index in model.s.stations.size():
		var other: Dictionary=model.s.stations[index]
		if index==skip or other==station: continue
		for tile in model.station_cells(other): taken[tile]=true
	for port in PORTS:
		var cells: Array[Vector2i]=port_cells(model,station,port)
		if cells.is_empty(): continue
		var bad: Array=cells.filter(func(tile): return not model.floor_has(tile) or taken.has(tile))
		var long_stock: bool=cells.size()>1
		var text: String="%s: %d clear tile(s) needed, %d blocked." % [port.capitalize(),cells.size(),bad.size()]
		if long_stock and not bad.is_empty(): text="%s: long stock cannot be presented safely. %d clear tile(s) needed, %d blocked." % [port.capitalize(),cells.size(),bad.size()]
		out.append({"check":port,"ok":bad.is_empty(),"class":"warning" if long_stock else "proven","cells":cells,"text":text})
	var body: Array=model.station_cells(station)
	for kind in station.get("utilities",[]):
		var points: Array=model.s.get("site",{}).get("utilities",{}).get(kind,[])
		var near: int=9999
		for point in points:
			for tile in body: near=mini(near,absi(tile.x-int(point[0]))+absi(tile.y-int(point[1])))
		var name: String=KIND_NAMES[kind]
		if points.is_empty(): out.append({"check":kind,"ok":false,"class":"unknown","cells":body,"text":"%s: no supply point is recorded on this site." % name})
		else: out.append({"check":kind,"ok":near<=REACH,"class":"proven","cells":body,"text":"%s: nearest supply is %d tile(s) away; it reaches %d." % [name,near,REACH]})
	return out

## HF-24 compatibility: of the open orders waiting for this machine's process, which will not fit it.
static func compatibility(model, station: Dictionary) -> Dictionary:
	var open: Array=model.s.jobs.filter(func(job): return not OrderStatus.is_finished(job) and int(job.stage)==int(station.kind))
	var refused: Array=open.filter(func(job): return not Parts.compatible(station,job)).map(func(job): return int(job.id))
	return {"waiting":open.size(),"refused":refused}

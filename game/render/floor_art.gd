extends RefCounted
## Real-scale floor art for everything that is not a production machine: handling vehicles (both
## rendered headings plus a mirror cover all four), trucks, dock doors and levellers, storage, packing,
## site items, the overhead and jib cranes, room furniture and room floor finishes. Sprites come from
## harness/art_source/render_floor.py (Art/Floor/<id>.svg and Art/Floor/sprites.json).
##
## What is drawn where on the live floor:
## - rooms (site.rooms): the catalogue room type (room_abilities.gd) picks a floor finish for every room
##   tile and alternates its two 2 x 2 m furniture kits on every other tile, leaving walkways and
##   station tiles clear. Untyped work rooms keep the plain floor;
## - warehouse locations: a pallet stack that fills with the location's load (or the catalogue storage
##   item whose name the location carries);
## - site.fixtures [{item, cell:[x,y], rotation 0|1}]: placed catalogue storage, packing, handling
##   fixtures and site items. These are art only (the overhead and jib cranes have no simulation
##   behaviour) and are ignored by the simulation.
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const Batched=preload("res://game/render/batched.gd")

const META_PATH="res://Art/Floor/sprites.json"
const FOLDER="res://Art/Floor"
const RealArt=preload("res://game/render/real_art.gd")
const SpriteArt=preload("res://game/render/sprite_art.gd")
const Rooms=preload("res://game/sim/room_abilities.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const FLAT=["y04","y07","y08","s07","s11"]
const OVERHEAD=["h07"]
const DOOR_IDS={"in":"y00","out":"y01","both":"y02"}

static var _meta: Dictionary={}


static func meta() -> Dictionary:
	if _meta.is_empty():
		var parsed=JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
		_meta=parsed if parsed is Dictionary else {"scale":0.5,"sprites":{},"vehicles":{},"rooms":{}}
	return _meta


static func sprite(id: String) -> Dictionary:
	return meta().get("sprites",{}).get(id,{})


static func texture(id: String, hd: bool=false) -> Texture2D:
	return SpriteArt.texture(FOLDER,id,hd)


static func base_scale() -> float:
	return float(meta().get("scale",0.5))


# ------------------------------------------------------------------ placement (pure geometry)

## Footprint in tiles of a placed item (rotation 1 turns it a quarter).
static func item_size(id: String, rotation: int=0) -> Vector2i:
	var rec: Dictionary=sprite(id)
	if rec.is_empty(): return Vector2i.ONE
	var size: Vector2i=Vector2i(int(rec.footprint[0]),int(rec.footprint[1]))
	return Vector2i(size.y,size.x) if rotation%2==1 else size


## Sprite ids for a vehicle seen moving along `screen_dir`: body (and carriage for lifting trucks), plus mirror.
static func vehicle_view(vehicle: String, screen_dir: Vector2, loaded: bool) -> Dictionary:
	var face: Dictionary=SpriteArt.facing(screen_dir)
	var info: Dictionary=meta().get("vehicles",{}).get(vehicle,{})
	if info.is_empty(): return {}
	var load_name: String="loaded" if loaded else "empty"
	var view: Dictionary={"view":face.view,"mirror":face.mirror,"lift":bool(info.get("lift",false))}
	if view.lift:
		view.body="%s_%s_body" % [vehicle,face.view]
		view.carriage="%s_%s_carriage_%s" % [vehicle,face.view,load_name]
	else:
		view.body="%s_%s_%s" % [vehicle,face.view,load_name]
	return view


## Dock door sprite for a door whose outward direction appears as `screen_out` on screen: doors in the far
## walls are seen from inside (leveller in front), doors in the near walls from outside (shelter, bumpers).
static func dock_view(direction: String, screen_out: Vector2) -> Dictionary:
	var inside: bool=screen_out.y<0.0
	var id: String=DOOR_IDS.get(direction,"y02")+("" if inside else "_outside")
	return {"id":id,"inside":inside,"mirror":screen_out.x<0.0 if inside else screen_out.x>0.0}


## Catalogue room type for a placed room (or a stand-in for untyped break rooms and offices).
static func room_kind(room: Dictionary) -> String:
	var row: Dictionary=Rooms.room_type(room)
	if not row.is_empty(): return str(row.id)
	if room.get("purpose","work")=="office": return "r04"
	return ""


## Tiles of a room that get a furniture kit: every other tile from the room's first corner, alternating
## the two kits. Returns {cell: kit id}.
static func room_kits(room: Dictionary, blocked: Dictionary={}) -> Dictionary:
	var kind: String=room_kind(room)
	var kits: Array=meta().get("rooms",{}).get(kind,{}).get("kits",[])
	var found: Dictionary={}
	if kits.is_empty(): return found
	var b: Array=room.get("bounds",[0,0,0,0])
	for dy in range(0,int(b[3]),2):
		for dx in range(0,int(b[2]),2):
			var cell: Vector2i=Vector2i(int(b[0])+dx,int(b[1])+dy)
			if blocked.has(cell) or (room.has("tiles") and not cell in PlannerRooms.cells(room)): continue
			found[cell]=kits[(int(dx/2.0)+int(dy/2.0))%kits.size()]
	return found


## Valid art fixtures of a site (unknown items or bad cells are skipped; drawing never errors).
static func fixtures(site: Dictionary) -> Array:
	var found: Array=[]
	var list=site.get("fixtures",[])
	if not list is Array: return found
	for entry in list:
		if not entry is Dictionary or not entry.get("item") is String or sprite(entry.item).get("kind","")!="static": continue
		var cell=entry.get("cell")
		if not cell is Array or cell.size()!=2: continue
		var rotation: int=int(entry.get("rotation",0))%2
		found.append({"item":entry.item,"cell":Vector2i(int(cell[0]),int(cell[1])),"rotation":rotation,"size":item_size(entry.item,rotation)})
	return found


## Adds an art-only fixture to a site. Returns "" or the reason it does not fit.
static func add_fixture(site: Dictionary, item: String, cell: Vector2i, rotation: int=0) -> String:
	if sprite(item).get("kind","")!="static": return "%s is not a placeable floor item." % item
	var size: Vector2i=item_size(item,rotation)
	if cell.x<0 or cell.y<0 or cell.x+size.x>int(site.get("width",0)) or cell.y+size.y>int(site.get("height",0)):
		return "%s does not fit on the site there." % sprite(item).get("name",item)
	if not site.has("fixtures") or not site.fixtures is Array: site.fixtures=[]
	site.fixtures.append({"item":item,"cell":[cell.x,cell.y],"rotation":rotation%2})
	return ""


## Pallet stack sprite (stack1..stack4) for a storage location holding `load` of `capacity`.
static func stack_id(stored: int, capacity: int) -> String:
	if stored<=0 or capacity<=0: return ""
	return "stack%d" % clampi(ceili(4.0*float(stored)/float(capacity)),1,4)


# ------------------------------------------------------------------ drawing

## Draws a footprint item with its first cell at `cell`. Returns false when no sprite exists.
## True when the 3D floor already shows this as a model. Tinted pictures are previews, which have no model yet.
static func modelled(canvas, tint: Color) -> bool:
	return tint==Color.WHITE and "floor_3d" in canvas and canvas.floor_3d.on

static func draw_item(canvas, id: String, cell: Vector2i, size: Vector2i, zoom: float, tint: Color=Color.WHITE) -> bool:
	if modelled(canvas,tint): return true
	var rec: Dictionary=sprite(id)
	if rec.is_empty() or texture(id)==null: return false
	var fp: Dictionary=SpriteArt.footprint_corners(canvas,cell,size)
	var at: Dictionary=SpriteArt.placement(rec,fp.corners,fp.view_size,zoom,base_scale())
	if tint==Color.WHITE and RealArt.machine(canvas,id,0,at.top,fp.view_size,Vector2i(int(rec.footprint[0]),int(rec.footprint[1])),zoom): return true
	SpriteArt.blit(canvas,SpriteArt.pick(canvas,FOLDER,id,at.scale),rec,at.top,at.scale,at.mirror,tint)
	return true


## Draws a sprite with its anchor at a screen point (vehicles, crew, dock doors).
static func draw_at(canvas, id: String, at: Vector2, zoom: float, mirror: bool, tint: Color=Color.WHITE) -> bool:
	if modelled(canvas,tint): return true
	var rec: Dictionary=sprite(id)
	if rec.is_empty() or texture(id)==null: return false
	if tint==Color.WHITE and rec.get("kind","")=="dock":
		var outside: bool=rec.view=="outside"
		if RealArt.turned(canvas,id,RealArt.side(Vector2(1.0 if mirror==outside else -1.0,1.0 if outside else -1.0)),at,zoom): return true
	var scale: float=base_scale()*zoom
	SpriteArt.blit(canvas,SpriteArt.pick(canvas,FOLDER,id,scale),rec,at,scale,mirror,tint)
	return true


## Draws a vehicle centred on `centre` (screen), moving along `screen_dir`. Lifting trucks raise their
## carriage `lift_m` metres; `operator` adds the driver (or the walking operator behind a pallet truck).
static func draw_vehicle(canvas, vehicle: String, centre: Vector2, screen_dir: Vector2, zoom: float, loaded: bool,
		lift_m: float=0.0, operator: bool=false) -> bool:
	var view: Dictionary=vehicle_view(vehicle,screen_dir,loaded)
	if view.is_empty() or sprite(view.body).is_empty(): return false
	if not modelled(canvas,Color.WHITE) and RealArt.vehicle(canvas,vehicle,centre,screen_dir,zoom,loaded,lift_m,operator): return true
	var scale: float=base_scale()*zoom
	var raised: Vector2=centre-Vector2(0,maxf(0.0,lift_m-0.1)*float(meta().get("height_px_per_m",37.2))*scale)
	var info: Dictionary=meta().vehicles[vehicle]
	var away: bool=view.view=="away"
	if view.lift and away: draw_at(canvas,view.carriage,raised,zoom,view.mirror)
	draw_at(canvas,view.body,centre,zoom,view.mirror)
	if operator and info.has("operator"):
		var op: Dictionary=info.operator
		var offset: Vector2=Vector2(op[view.view][0],op[view.view][1])*scale
		if view.mirror: offset.x=-offset.x
		draw_at(canvas,"crew_%s_%s" % [op.pose,view.view],centre+offset,zoom,view.mirror)
	if view.lift and not away: draw_at(canvas,view.carriage,raised,zoom,view.mirror)
	return true


static func depth(canvas, cell: Vector2) -> float:
	if "wall_view" in canvas and canvas.wall_view!=null and canvas.wall_view.has_method("depth"): return canvas.wall_view.depth(cell)
	return cell.x+cell.y


static func room_tiles(model, room: Dictionary) -> Array:
	var tiles: Array=[]
	var b=room.get("bounds",[])
	if not b is Array or b.size()!=4: return tiles
	for cell in PlannerRooms.cells(room):
		if model.floor_has(cell): tiles.append(cell)
	return tiles


## Floor pass (before walls and floor objects): room finishes and painted floor items.
static func draw_floors(canvas, model, zoom: float) -> void:
	var site: Dictionary=model.s.get("site",{})
	for room in site.get("rooms",[]):
		if not room is Dictionary: continue
		var kind: String=room_kind(room)
		var finish: String=PlannerRooms.finish_of(room,"floor").get("art",meta().get("rooms",{}).get(kind,{}).get("finish",""))
		if finish.is_empty(): continue
		for tile in room_tiles(model,room): draw_item(canvas,finish,tile,Vector2i.ONE,zoom,Color(1,1,1,0.62) if RealArt.covers(canvas) else Color.WHITE) # the worn concrete shows through
	for fixture in fixtures(site):
		if fixture.item in FLAT: draw_item(canvas,fixture.item,fixture.cell,fixture.size,zoom)
	for fixture in placed(model):
		if fixture.flat: draw_placed(canvas,fixture,zoom)


## Fixture pass (before stations and crew): room furniture, storage locations and placed site items.
static func draw_fixtures(canvas, model, zoom: float) -> void:
	var site: Dictionary=model.s.get("site",{})
	var items: Array=[]
	var blocked: Dictionary={}
	for index in model.s.stations.size():
		for tile in model.station_cells(model.s.stations[index]): blocked[tile]=true
		blocked[model.service_cell(index)]=true
	for room in site.get("rooms",[]):
		if not room is Dictionary: continue
		var kits: Dictionary=room_kits(room,blocked)
		for cell in kits:
			if model.floor_has(cell): items.append({"id":kits[cell],"cell":cell,"size":Vector2i.ONE})
	var racks: Dictionary={}
	for fixture in placed(model):
		if fixture.effect=="rack": racks[fixture.link]=true
		if not fixture.flat: items.append({"id":fixture.id,"cell":fixture.cell,"size":fixture.size})
	var warehouse: Dictionary=model.s.get("supply",{}).get("warehouse",{})
	for index in warehouse.get("locations",[]).size():
		var location: Dictionary=warehouse.locations[index]
		var cell: Vector2i=model.warehouse_location_cell(index)
		if racks.has(str(location.get("name",""))): continue
		var named: String=storage_id(str(location.get("name","")))
		if not named.is_empty():
			items.append({"id":named,"cell":cell,"size":item_size(named)})
			continue
		var stack: String=stack_id(model.warehouse_load(index),model.warehouse_capacity(index))
		if not stack.is_empty(): items.append({"id":stack,"cell":cell,"size":Vector2i.ONE})
	for fixture in fixtures(site):
		if fixture.item in FLAT or fixture.item in OVERHEAD: continue
		items.append({"id":fixture.item,"cell":fixture.cell,"size":fixture.size})
	for item in items: item.depth=depth(canvas,Vector2(item.cell)+Vector2(item.size-Vector2i.ONE)*0.5)
	items.sort_custom(func(a,b): return a.depth<b.depth)
	for item in items: draw_item(canvas,item.id,item.cell,item.size,zoom)


## Overhead pass (after stations and crew): bridge cranes run above everything on the floor.
static func draw_overhead(canvas, model, zoom: float) -> void:
	for fixture in fixtures(model.s.get("site",{})):
		if fixture.item in OVERHEAD: draw_item(canvas,fixture.item,fixture.cell,fixture.size,zoom)
	for item in Placement.items(model.s):
		if str(item.id)=="h07": draw_runway(canvas,model.cell_vec(item.cell),Vector2i(int(item.size[0]),int(item.size[1])),zoom)


## Placed overhead crane: runway rails along the long sides of the bay and the real-scale bridge
## crane sprite at the bay's first end when the bay is at least the sprite's footprint.
static func draw_runway(canvas, cell: Vector2i, size: Vector2i, zoom: float, tint: Color=Color.WHITE) -> void:
	var along_x: bool=size.x>=size.y
	var a: Vector2=Vector2(cell)-Vector2(0.5,0.5)
	var rails: Array=[[a,a+Vector2(size.x,0)],[a+Vector2(0,size.y),a+Vector2(size)]] if along_x else [[a,a+Vector2(0,size.y)],[a+Vector2(size.x,0),a+Vector2(size)]]
	for rail in rails:
		var lift: Vector2=Vector2(0,-8.2*float(meta().get("height_px_per_m",37.2))*base_scale()*zoom)
		Batched.line(canvas,canvas.iso(rail[0])+lift,canvas.iso(rail[1])+lift,Color(Color("e8b923"),tint.a),maxf(2.0,4.0*zoom),true)
	var sprite_size: Vector2i=item_size("h07")
	var fit: Vector2i=sprite_size if size.x>=sprite_size.x and size.y>=sprite_size.y else Vector2i(sprite_size.y,sprite_size.x)
	if size.x>=fit.x and size.y>=fit.y: draw_item(canvas,"h07",cell,fit,zoom,tint)


## Placed catalogue items (s.site_items) that draw from the floor sprites: {id, cell, size, flat, effect, link}.
## Rooms draw through site.rooms, doors and units through the fleet, walls through the site mask.
static func placed(model) -> Array:
	var found: Array=[]
	for item in Placement.items(model.s):
		var id: String=str(item.id)
		var kind: String=Placement.layer(id)
		if kind not in ["object","floor"] or sprite(id).get("kind","")!="static": continue
		found.append({"id":id,"cell":model.cell_vec(item.cell),"size":Vector2i(int(item.size[0]),int(item.size[1])),"flat":kind=="floor" or id in FLAT,
			"effect":str(item.get("effect","")),"link":str(item.get("link","")),"rotation":int(item.get("rotation",0))})
	return found


## Flat items fill their area tile by tile when the area is larger than the sprite (walkways, lanes).
static func draw_placed(canvas, fixture: Dictionary, zoom: float, tint: Color=Color.WHITE) -> void:
	var native: Vector2i=item_size(fixture.id,fixture.rotation)
	if native==fixture.size or native.x*native.y>1:
		draw_item(canvas,fixture.id,fixture.cell,fixture.size,zoom,tint)
		return
	for y in fixture.size.y:
		for x in fixture.size.x: draw_item(canvas,fixture.id,fixture.cell+Vector2i(x,y),Vector2i.ONE,zoom,tint)


## Catalogue storage id whose name matches (case-insensitive), or "".
static func storage_id(name: String) -> String:
	var wanted: String=name.strip_edges().to_lower()
	if wanted.is_empty(): return ""
	for id in meta().get("sprites",{}):
		var rec: Dictionary=meta().sprites[id]
		if rec.get("section","")=="storage" and rec.get("kind","")=="static" and str(rec.get("name","")).to_lower()==wanted: return id
	return ""

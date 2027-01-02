extends Node3D
## The player's own floor in 3D, built from the Foundry models (Art/Foundry). It only reads the simulation.
## things() says what stands where, from the model alone; refresh() moves, adds and removes the figures to match.
##
## Cell (x,y) is at (x,0,y) times the site's tile size, in metres. Models face +Z, which is a machine's service side at
## rotation 0. A model larger than its footprint is drawn smaller, so nothing covers a tile it does not hold.

const FOLDER="res://Art/Foundry"
const PACK=FOLDER+"/models.zip"  # every model, compressed; made by Art/Foundry/source/pack.py
const FloorArt=preload("res://game/render/floor_art.gd")
const FloorPainter=preload("res://game/render/floor_painter.gd")
const MachineArt=preload("res://game/render/machine_art.gd")
const Company=preload("res://game/sim/company.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const RoomWorks=preload("res://game/sim/room_works.gd")
const VehicleArt=preload("res://game/render/vehicle_art.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const SectorArt=preload("res://game/render/sector_art.gd")
const Zones=preload("res://game/sim/planner_zones.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const IdleDuties=preload("res://game/sim/idle_duties.gd")
const CrewProfile=preload("res://game/sim/crew_profile.gd")
const WallView=preload("res://game/ui/wall_view.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const ReferenceCatalogue=preload("res://game/sim/reference_catalogue.gd")

const RECIPES=["FR","ER","HR"]  # product models per sector
const PACKED={"Carton":"kit_carton","Crate":"kit_crate","Pallet":"kit_rackload"}
const RAW=["kit_coil","kit_reel","kit_drum"]  # sheet, electrical and hydraulic stock
const DOORS={"in":"y00","out":"y01","both":"y02"}
const ROOM_FLOORS={"r00":"tile","r01":"tile","r02":"office","r03":"tile","r04":"office","r05":"office","r06":"plywood","r07":"office",
	"r08":"cleanroom","r09":"rubber","r10":"grate","r11":"epoxy","r12":"epoxy","r13":"epoxy","r14":"worn","r15":"cleanroom"}
const ZONE_FLOORS={"storage":"worn","handoff":"epoxy","aisle":"pedestrian"}
const LAMPS={"working":Color("35c07a"),"blocked":Color("e0483a"),"failed":Color("e0483a"),"serviced":Color("3f8fd8"),"material":Color("f0af35"),"starved":Color("8d9a9d")}
const CLIPS={"Carrying":"Carry","Processing":"Reach"}
const WALL_HEIGHT=4.2
const ROOM_HEIGHT=1.1
const STACKS={"pallet":"kit_crate","cart":"kit_cage","bin":"kit_tote","stock":"kit_carton"}  # what an item left on the floor is drawn as
const BODY=0.12  # how close first person comes to such an item, in tiles
const LOADS=[["F-04",Vector3(0.55,14,0.55)],["kit_reel",Vector3(0.7,0.7,0.7)],["H-01",Vector3.ONE]]  # what is lifted by hand, per sector (Hazards.KINDS examples)
const PAINTS={"steel":[Color("8d979b"),0.5],"dark":[Color("394144"),0.8],"route":[Color("3f8f5a"),0.8],"brass":[Color("c9a24a"),0.4],
	"wet":[Color(0.08,0.07,0.05,0.74),0.06],"dust":[Color(0.36,0.33,0.28,0.95),1.0],"scorch":[Color(0.06,0.05,0.05,0.85),1.0],
	"curtain":[Color(0.62,0.25,0.08,0.78),0.4],"mesh":[Color(0.45,0.5,0.52,0.4),0.6]}

static var _records: Dictionary={}   # id -> {name, size [W,D,H], clips}
static var _shapes: Dictionary={}    # id -> prototype Node3D

var figures: Dictionary={}   # key -> {id, node, player, clip}
var shell: Node3D            # walls, floors and scenery: rebuilt only when the site changes
var shell_key: int=0
var shell_walls: Array=[]    # [node, outward] so the walls nearest the camera can be left out
var tile: float=2.0


# ------------------------------------------------------------------ the library

static func records() -> Dictionary:
	if _records.is_empty():
		var parsed=JSON.parse_string(FileAccess.get_file_as_string(FOLDER+"/models.json")) if FileAccess.file_exists(FOLDER+"/models.json") else null
		if parsed is Array:
			for row in parsed: _records[str(row.id)]={"name":str(row.name).split(" · ")[0],"family":str(row.family),"size":row.metres_WDH,"clips":row.clips}
	return _records

static func available() -> bool: return FileAccess.file_exists(PACK)

static var _pack: ZIPReader
static func model_bytes(id: String) -> PackedByteArray:
	if _pack==null:
		_pack=ZIPReader.new()
		if _pack.open(PACK)!=OK: push_error("The 3D models could not be opened.")
	return _pack.read_file(id+".glb") if _pack.file_exists(id+".glb") else PackedByteArray()

## A new copy of a model; copies share their meshes. Null when the file is missing or damaged.
static func make(id: String) -> Node3D:
	load_model(id)
	return _shapes[id].duplicate() if _shapes[id]!=null else null

static func load_model(id: String) -> void:
	if _shapes.has(id): return
	var bytes: PackedByteArray=model_bytes(id)
	var document:=GLTFDocument.new()
	var state:=GLTFState.new()
	_shapes[id]=document.generate_scene(state) if not bytes.is_empty() and document.append_from_buffer(bytes,"",state)==OK else null
	if _shapes[id]!=null:
		for part in _shapes[id].find_children("*","MeshInstance3D",true,false): part.mesh=combined(part.mesh)

## One surface for all matt paints and one for all metals, with the colours in the points: a person is drawn in 10 calls
## instead of 38. Glass and lit screens keep their own surface.
static func combined(mesh: Mesh) -> ArrayMesh:
	var made:=ArrayMesh.new()
	var groups: Dictionary={}
	for index in mesh.get_surface_count():
		var paint: BaseMaterial3D=mesh.surface_get_material(index)
		var arrays: Array=mesh.surface_get_arrays(index)
		if paint==null or paint.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or paint.emission_enabled or arrays[Mesh.ARRAY_INDEX]==null:
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			made.surface_set_material(made.get_surface_count()-1,paint)
			continue
		var group: Array=groups.get_or_add(paint.metallic>=0.5,[PackedVector3Array(),PackedVector3Array(),PackedColorArray(),PackedInt32Array()])
		var first: int=group[0].size()
		var colours:=PackedColorArray()
		colours.resize(arrays[Mesh.ARRAY_VERTEX].size())
		colours.fill(paint.albedo_color)
		group[0].append_array(arrays[Mesh.ARRAY_VERTEX])
		group[1].append_array(arrays[Mesh.ARRAY_NORMAL])
		group[2].append_array(colours)
		var corners: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		for at in corners.size(): corners[at]+=first
		group[3].append_array(corners)
	for metal in groups:
		var arrays: Array=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=groups[metal][0]
		arrays[Mesh.ARRAY_NORMAL]=groups[metal][1]
		arrays[Mesh.ARRAY_COLOR]=groups[metal][2]
		arrays[Mesh.ARRAY_INDEX]=groups[metal][3]
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		made.surface_set_material(made.get_surface_count()-1,point_paint(metal))
	return made

static var _paints: Dictionary={}
## #1940: the tiles of the model are beige, so the finish called Blue tiles is the same model under blue paint.
const BLUE_TILES=Color(0.36,0.62,1.0)
static func blue_tiles() -> StandardMaterial3D:
	if not _paints.has("blue"):
		_paints.blue=point_paint(false).duplicate()
		_paints.blue.albedo_color=BLUE_TILES.linear_to_srgb()
	return _paints.blue
static func point_paint(metal: bool) -> StandardMaterial3D:
	if not _paints.has(metal):
		var paint:=StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo=true
		paint.vertex_color_is_srgb=true
		paint.metallic=0.6 if metal else 0.05
		paint.roughness=0.35 if metal else 0.55
		_paints[metal]=paint
	return _paints[metal]

## The models this floor needs that are not loaded yet.
static func missing(model) -> Array:
	var ids: Dictionary={"world_clad":true,"world_clerestory":true,"crew_office":true}
	for row in things(model).values(): ids[row.id]=true
	for piece in surroundings(model)+safety_props(model): if not SHAPES.has(piece[0]): ids[piece[0]]=true
	return ids.keys().filter(func(id): return not _shapes.has(id))

## Frees the loaded models. They are kept while the view is open and dropped when it closes.
static func unload() -> void:
	for id in _shapes: if _shapes[id]!=null: _shapes[id].free()
	_shapes.clear()

static func size_of(id: String) -> Vector3:
	var size: Array=records().get(id,{}).get("size",[1,1,1])
	return Vector3(size[0],size[2],size[1])

## The scale at which a model stays inside `room` metres (across, deep); never larger than life.
static func fitted(id: String, room: Vector2) -> float:
	var size: Vector3=size_of(id)
	return minf(1.0,minf(room.x/maxf(0.01,size.x),room.y/maxf(0.01,size.z)))


# ------------------------------------------------------------------ what stands where (reads the model, changes nothing)

static func tile_m(model) -> float: return float(model.s.get("site",{}).get("tile_cm",200))/100.0

static func spot(cell: Vector2, size: float, height: float=0.0) -> Vector3: return Vector3(cell.x*size,height,cell.y*size)

static func facing(direction: Vector2) -> float: return atan2(direction.x,direction.y) if direction!=Vector2.ZERO else 0.0

static func entry(id: String, at: Vector3, turn: float=0.0, scale: float=1.0, clip: String="") -> Dictionary:
	return {"id":id,"at":at,"turn":turn,"scale":scale,"clip":clip}

## Every figure that stands for something in the simulation: key -> entry. `state_of(index)` gives a machine's light.
static func things(model, state_of: Callable=Callable()) -> Dictionary:
	var found: Dictionary={}
	var size: float=tile_m(model)
	for index in model.s.stations.size(): add_station(found,model,index,size,state_of)
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if not worker.has("departed"): found["crew:%d" % index]=crew_entry(model,worker,size)
	add_jobs(found,model,size)
	add_storage(found,model,size)
	add_yard(found,model,size)
	if Company.chosen(model.s):
		for key in found: if key.begins_with("crew:") or key.begins_with("unit:"): found[key].company=Company.colour_of(model.s)
	return found

## Which model a machine is, the middle of its tiles, the way it faces and its scale.
static func machine_stand(model, station: Dictionary, size: float) -> Dictionary:
	var id: String="p03" if str(station.get("name",""))=="Filling and labelling line" else MachineArt.machine_id(station) # only the 3D floor has a weigh and label station
	var tiles: Vector2i=model.footprint_size(station)
	var front: Vector2=Vector2(Placement.SERVICE[int(station.get("rotation",0))%4])
	var room: Vector2=Vector2(tiles)*size*0.98
	if front.x!=0.0: room=Vector2(room.y,room.x)
	return {"id":id,"middle":Vector2(station.cell[0],station.cell[1])+Vector2(tiles-Vector2i.ONE)*0.5,"front":front,"scale":fitted(id,room)}

static func add_station(found: Dictionary, model, index: int, size: float, state_of: Callable) -> void:
	var station: Dictionary=model.s.stations[index]
	var stand: Dictionary=machine_stand(model,station,size)
	var id: String=stand.id
	if id.is_empty(): return
	var tiles: Vector2i=model.footprint_size(station)
	var middle: Vector2=stand.middle
	var clips: Array=records().get(id,{}).get("clips",[])
	found["station:%d" % index]=entry(id,spot(middle,size),facing(stand.front),stand.scale,str(clips[0]) if not clips.is_empty() and model.station_activity(index)=="Working" else "")
	var corner: Vector2=middle+Vector2(tiles)*0.5*Vector2(0.86,-0.86)
	var lamp: Dictionary=entry("kit_light",spot(corner,size))
	lamp.light=LAMPS.get(str(state_of.call(index)) if state_of.is_valid() else "starved",LAMPS.starved)
	found["lamp:%d" % index]=lamp

static func crew_entry(_model, worker: Dictionary, size: float) -> Dictionary:
	var here: Array=IdleDuties.shown_cell(worker)
	var before: Array=IdleDuties.shown_previous(worker)
	var step:=Vector2(float(here[0])-float(before[0]),float(here[1])-float(before[1]))
	var clip: String=CLIPS.get(str(worker.task),"Walk" if step!=Vector2.ZERO else "Look")
	var made: Dictionary=entry("crew_"+CrewProfile.department(worker),spot(Vector2(here[0],here[1]),size),facing(step),1.0,clip)
	made.from=spot(Vector2(before[0],before[1]),size)
	if step==Vector2.ZERO: made.turn=PI  # at a machine the operator faces it from its service side
	return made

## The finished product of a job: its catalogue recipe, by sector and module or by name.
static func product_id(job: Dictionary) -> String:
	if job.has("product"): return "%s-%02d" % [RECIPES[int(job.get("sector",0))%3],int(job.product.module)%8+1]
	for recipe in reference("recipes"): if str(job.name).begins_with(str(recipe.name)): return str(recipe.id)
	return ""

## A part of a job in progress: one from its recipe, else a catalogue item of its material.
static func part_id(job: Dictionary) -> String:
	var wanted: String=product_id(job)
	for recipe in reference("recipes"):
		if recipe.id==wanted and not recipe.get("components",[]).is_empty(): return str(recipe.components[int(job.id)%recipe.components.size()])
	var same: Array=reference("items").filter(func(item): return int(item.material)==int(job.get("material",0)))
	return str(same[int(job.id)%same.size()].id) if not same.is_empty() else ""

static var _reference: Dictionary={}
static func reference(section: String) -> Array:
	if _reference.is_empty(): _reference=JSON.parse_string(FileAccess.get_file_as_string(ReferenceCatalogue.PATH))
	return _reference.get(section,[])

static func add_jobs(found: Dictionary, model, size: float) -> void:
	var piles: Dictionary={}  # tile -> batches already standing there
	var links: Array=model.s.get("links",[])
	var carriers: Dictionary={}  # job -> person; the batch itself still says "Assigned" while it is carried
	for index in model.s.workers.size():
		if model.s.workers[index].task=="Carrying": carriers[int(model.s.workers[index].job)]="crew:%d" % index
	for job in model.floor_jobs():
		var key: String="job:%d" % int(job.id)
		if carriers.has(int(job.id)):
			add_batch(found,key,job,Vector3(0,0.97,0.4),false)
			for part in [key,key+":goods"]: if found.has(part): found[part].on=carriers[int(job.id)]
		elif job.status=="Automated transfer":
			var link: Dictionary=links[int(job.transfer_link)]
			var route: Array=link.get("route",[])
			if route.is_empty(): route=[link.from,link.to]
			var along: float=clampf(1.0-float(job.transfer_remaining)/maxf(1.0,float(link.minutes)),0.0,1.0)*(route.size()-1)
			var leg: int=mini(int(along),route.size()-2)
			add_batch(found,key,job,spot(Vector2(model.cell_vec(route[leg])).lerp(Vector2(model.cell_vec(route[leg+1])),along-leg),size,0.76),false)
		elif job.status in ["Waiting","Blocked output","Ready to dispatch","Assigned"]:
			var cell: Vector2i=model.cell_vec(job.cell)
			var held: int=int(piles.get(cell,0))
			piles[cell]=held+1
			var offset:=Vector2((held%3-1)*0.3,0.32-(held/3)*0.3)
			add_batch(found,key,job,spot(Vector2(cell)+offset,size),true)

## A batch: a product or packed goods when its work is done, else a tray with one of its parts.
static func add_batch(found: Dictionary, key: String, job: Dictionary, at: Vector3, on_floor: bool) -> void:
	var finished: bool=job.status=="Ready to dispatch"
	var goods: String=PACKED.get(str(job.get("package",{}).get("format","")),"") if finished else ""
	if goods.is_empty(): goods=product_id(job) if finished else part_id(job)
	var base: String="kit_pallet" if finished and on_floor else "kit_tray"
	var lift: float=size_of(base).y*(0.7 if base=="kit_pallet" else 1.0)
	found[key]=entry(base,at,0.0,0.7 if base=="kit_pallet" else 1.0)
	if goods.is_empty(): return
	var bulk: Vector3=size_of(goods)
	var scale: float=clampf(0.3/maxf(0.01,maxf(bulk.x,bulk.z)),1.0,3.0) if not finished else 1.0  # a 15 cm terminal block would not be seen
	scale=minf(scale,0.75/maxf(0.01,maxf(bulk.x,bulk.z)))
	found[key+":goods"]=entry(goods,at+Vector3(0,lift*0.6 if base=="kit_tray" else lift,0),0.0,scale)

static func add_storage(found: Dictionary, model, size: float) -> void:
	var receiving: Vector2=Vector2(model.receiving_cell())
	var stock: Array=model.s.get("stock",[])
	for kind in mini(stock.size(),RAW.size()):  # raw stock stands at receiving while there is any
		if float(stock[kind])>0.0: found["stock:%d" % kind]=entry(RAW[kind],spot(receiving+Vector2(0.12,(kind-1)*0.32),size),0.0,0.5)
	var racks: Dictionary={}
	for item in Placement.items(model.s):
		var id: String=str(item.id)
		if Placement.layer(id) not in ["object","floor","overhead"] or not records().has(id): continue
		if str(item.get("effect",""))=="rack": racks[str(item.get("link",""))]=true
		var tiles:=Vector2(float(item.size[0]),float(item.size[1]))
		var native: Vector2i=Placement.default_size(id)
		if Placement.resizable(id) and Placement.layer(id)=="floor":
			for y in int(tiles.y): for x in int(tiles.x):
				found["item:%d:%d:%d" % [int(item.uid),x,y]]=entry(id,spot(Vector2(item.cell[0]+x,item.cell[1]+y),size),0.0,fitted(id,Vector2(size,size)))
			continue
		var turned: bool=int(item.get("rotation",0))%2==1 if not Placement.resizable(id) else tiles.x<tiles.y
		var room: Vector2=(Vector2(tiles.y,tiles.x) if turned else tiles)*size
		if native==Vector2i.ZERO: room=Vector2(size,size)
		found["item:%d" % int(item.uid)]=entry(id,spot(Vector2(item.cell[0],item.cell[1])+(tiles-Vector2.ONE)*0.5,size),facing(Vector2(Placement.SERVICE[int(item.get("rotation",0))%4])) if not Placement.resizable(id) else (PI*0.5 if turned else 0.0),fitted(id,room))
	for fixture in FloorArt.fixtures(model.s.get("site",{})):
		if records().has(fixture.item): found["fixture:%s:%s" % [fixture.item,fixture.cell]]=entry(fixture.item,spot(Vector2(fixture.cell)+Vector2(fixture.size-Vector2i.ONE)*0.5,size),0.0,fitted(fixture.item,Vector2(fixture.size)*size))
	var places: Array=model.s.get("supply",{}).get("warehouse",{}).get("locations",[])
	for index in places.size():
		var name: String=str(places[index].get("name",""))
		if racks.has(name): continue
		var id: String=FloorArt.storage_id(name)
		if id.is_empty(): id="s04"
		var at: Vector3=spot(Vector2(model.warehouse_location_cell(index)),size)
		found["rack:%d" % index]=entry(id,at,0.0,fitted(id,Vector2(size,size)))
		if model.warehouse_load(index)>0: found["rack:%d:load" % index]=entry("kit_tote",at+Vector3(0,size_of(id).y*fitted(id,Vector2(size,size)),0))

static func add_yard(found: Dictionary, model, size: float) -> void:
	var fleet: Dictionary=model.s.get("fleet",{})
	var docks: Array=fleet.get("docks",[])
	for index in docks.size():
		var cell: Vector2i=model.cell_vec(docks[index].cell)
		var out: Vector2=VehicleArt.outward(model,cell)
		found["dock:%d" % index]=entry(DOORS.get(str(docks[index].direction),"y02"),spot(Vector2(cell)+out*0.5,size),facing(-out),0.8)
		var truck: String="p07" if str(docks[index].occupant).begins_with("truck:") else VehicleArt.own_vehicle(model,str(docks[index].name))
		if not truck.is_empty(): found["truck:%d" % index]=truck_entry(truck,Vector2(cell)+out*0.5,out,size)
	for index in fleet.get("units",[]).size():
		var unit: Dictionary=fleet.units[index]
		if not records().has(str(unit.type)): continue
		var heading:=Vector2(float(unit.heading[0]),float(unit.heading[1]))
		var busy: bool=int(unit.operator)>=0 and int(unit.move)>=0
		found["unit:%d" % index]=entry(str(unit.type),spot(Vector2(model.cell_vec(unit.cell)),size),facing(heading),fitted(str(unit.type),Vector2(size,size*1.5)),"WheelRoll" if busy else "")
	if docks.is_empty():
		var receiving: Vector2i=model.receiving_cell()
		var dispatch: Vector2i=model.dispatch_cell()
		for door in ([[receiving,"y02"]] if receiving==dispatch else [[receiving,"y00"],[dispatch,"y01"]]):
			var out: Vector2=VehicleArt.outward(model,door[0])
			found["door:"+door[1]]=entry(door[1],spot(Vector2(door[0])+out*0.5,size),facing(-out),minf(1.0,size/2.6))
	for truck in FloorPainter.yard_trucks(model,float(model.s.minute)):
		var inbound: bool=truck.get("inbound",false)
		var out: Vector2=Vector2.LEFT if inbound else Vector2.RIGHT
		found["yard:in" if inbound else "yard:out"]=truck_entry("p06",truck.at-out*0.3,out,size)
	var inbound: Dictionary=model.s.get("supply",{}).get("receiving",{}).get("yard_truck",{})
	if not inbound.is_empty(): found["yard:in"]=truck_entry("p06",Vector2(model.cell_vec(inbound.cell)),Vector2.LEFT,size)
	var pose: Dictionary=FloorPainter.DockTruckArt.outbound_pose(model.s.get("shipping",{}),model.s.jobs,float(model.s.minute)) if model.s.get("site",{}).has("dispatch") else {}
	if not pose.is_empty():
		var at: Vector2=Vector2(model.cell_vec(pose.cell)) if pose.has("cell") else Vector2(model.dispatch_cell())+Vector2(pose.offset,0)
		found["yard:out"]=truck_entry("p06",at,Vector2.RIGHT,size)
	var carts: Array=[model.s.shipping.cart_cell] if model.s.get("shipping",{}).has("cart_cell") else []
	for row in model.s.get("shipping",{}).get("fleet_positions",[]): carts.append(row.cart_cell)
	for index in carts.size(): found["cart:%d" % index]=entry("h00",spot(Vector2(model.cell_vec(carts[index]))+Vector2(0.1*index,0),size))

## A truck stands with its load doors at `edge` and its cab pointing out.
static func truck_entry(id: String, edge: Vector2, out: Vector2, size: float) -> Dictionary:
	return entry(id,spot(edge,size)+Vector3(out.x,0,out.y)*(size_of(id).z*0.5+0.3),facing(out))

## Fixed parts of the site: floor finishes, room furniture, belts, walls, and scenery outside. [id, Transform3D]; walls apart.
static func surroundings(model) -> Array:
	var size: float=tile_m(model)
	var placed: Array=[]
	var site: Dictionary=model.s.get("site",{})
	var fit: float=size/2.0
	var lay=func(id: String, cell: Vector2, lift: float):
		placed.append([id,Transform3D(Basis.from_scale(Vector3(fit,1,fit)),spot(cell,size,lift))])
	var floors: Dictionary={}
	var blue: Dictionary={}
	var raised: Dictionary={} # the model of a room brings a grey slab, up to 48 mm high: a chosen floor lies on it
	var zones: Dictionary=Zones.tiles(site)
	for cell in zones: if ZONE_FLOORS.has(zones[cell]): floors[cell]=ZONE_FLOORS[zones[cell]]
	for room in site.get("rooms",[]):
		var kind: String=FloorArt.room_kind(room)
		var chosen: Dictionary=PlannerRooms.finish_of(room,"floor")
		if kind.is_empty() and chosen.is_empty(): continue
		var cells: Array=FloorArt.room_tiles(model,room)
		for cell in cells:
			floors[cell]=chosen.get("model",ROOM_FLOORS.get(kind,"tile"))
			if chosen.get("model","")=="tile": blue[cell]=true
			else: blue.erase(cell)
		if kind.is_empty(): continue
		var taken: bool=cells.any(func(cell): return model.s.stations.any(func(station): return cell in model.station_cells(station)))
		if cells.is_empty() or taken: continue  # a machine stands in it: the room keeps its floor only
		var bounds:=Rect2(Vector2(cells[0]),Vector2.ONE)
		for cell in cells: bounds=bounds.merge(Rect2(Vector2(cell),Vector2.ONE))
		var turned: bool=bounds.size.y>bounds.size.x
		var room_size: Vector2=(Vector2(bounds.size.y,bounds.size.x) if turned else bounds.size)*size*0.96
		var scale: float=fitted(kind,room_size)
		if not chosen.is_empty(): for cell in cells: raised[cell]=true
		placed.append([kind,Transform3D(Basis(Vector3.UP,PI*0.5 if turned else 0.0).scaled(Vector3.ONE*scale),spot(bounds.get_center()-Vector2(0.5,0.5),size,0.01))])
	for station in model.s.stations: # G-065: the clean floor round a wiring bench
		if not SectorArt.wiring_area(model,station): continue
		for tile in model.station_cells(station):
			for y in range(-1,2):
				for x in range(-1,2):
					var near: Vector2i=model.cell_vec(tile)+Vector2i(x,y)
					if model.floor_has(near) and not floors.has(near): floors[near]="cleanroom"
	for cell in floors:
		lay.call("kit_floor_"+floors[cell],Vector2(cell),0.055 if raised.has(cell) else 0.004)
		if blue.has(cell) and floors[cell]=="tile": placed.back().append("blue")
	var bay: Rect2=Rect2(SectorArt.CraneBay.bay(model.s)) # G-065
	if bay.has_area():
		var crane_scale: float=fitted("h07",bay.size*size)
		placed.append(["h07",Transform3D(Basis.from_scale(Vector3.ONE*crane_scale),spot(bay.get_center()-Vector2(0.5,0.5),size,0.01))])
	for link in model.s.get("links",[]):
		var route: Array=link.get("route",[])
		for index in range(1,route.size()):
			var a:=Vector2(model.cell_vec(route[index-1]))
			var b:=Vector2(model.cell_vec(route[index]))
			var turn: Basis=Basis(Vector3.UP,PI*0.5 if a.x==b.x else 0.0).scaled(Vector3(fit if a.x!=b.x else 1.0,1,fit if a.x==b.x else 1.0))
			placed.append(["kit_belt",Transform3D(turn,spot((a+b)*0.5,size))])
		if route.size()>1: placed.append(["kit_gate",Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*0.6),spot(Vector2(model.cell_vec(route.back())),size))])
	var width: float=model.site_width()*size
	var depth: float=model.site_height()*size
	var put=func(id: String, x: float, z: float, turn: float=0.0): placed.append([id,Transform3D(Basis(Vector3.UP,turn),Vector3(x,-0.05,z))])
	# Scenery outside the walls. It stands for nothing in the simulation.
	put.call("world_mill",width*0.25,-22.0)
	put.call("world_office",width*0.25+20.0,-20.0)
	put.call("world_works",-34.0,depth*0.5,PI*0.5)
	put.call("world_silo",-20.0,-14.0)
	put.call("world_power",-12.0,-9.0)
	put.call("world_meter",-7.0,-6.0)
	put.call("world_air",-3.5,-6.0)
	put.call("world_cycle",width+7.0,-6.0)
	put.call("world_mast",width+12.0,-12.0)
	put.call("world_mast",-16.0,depth+8.0)
	for step in int(width/8.0)+1:
		put.call("world_verge",step*8.0,-4.2)
		put.call("world_planter",step*8.0+4.0,-8.5)
	for step in int((width+40.0)/4.0): put.call("world_fence",-20.0+step*4.0,-13.0 if step*4.0-20.0>-4.0 else -30.0)
	for step in int(width/2.0): put.call("world_curb",step*2.0,depth+6.0)
	return placed

## What a person could see of the recorded hazards and their fitted controls: [model or shape, Transform3D, paint].
## Nothing here is marked as a hazard; the player has to look. Noise has nothing to see, only its enclosure.
static func safety_props(model) -> Array:
	var placed: Array=[]
	var book: Dictionary=model.s.get(Hazards.KEY,{})
	var size: float=tile_m(model)
	for item in book.get("obstructions",[]): add_stack(placed,item,size)
	var route: Array=book.get("egress",[]).map(func(cell): return model.cell_vec(cell))
	for edge in edges(route): placed.append(["box",slab(edge,0.46,size,0.1,0.004,0.012),"route"])
	for area in book.get("areas",[]): add_area(placed,model,area,size)
	return placed

## The outside edges of a group of tiles: [tile, direction].
static func edges(cells: Array) -> Array:
	var found: Array=[]
	for cell in cells: for side in Placement.SERVICE: if cell+side not in cells: found.append([cell,side])
	return found

## A box along one edge of a tile, `out` tiles from its middle.
static func slab(edge: Array, out: float, size: float, thick: float, high: float, lift: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,facing(Vector2(edge[1])))*Basis.from_scale(Vector3(size,high,thick)),spot(Vector2(edge[0])+Vector2(edge[1])*out,size,lift))

## The part of its tile an item left on the floor stands on, in tiles: one corner, so there is always a way past it.
static func item_rect(cell: Vector2, size: float) -> Rect2:
	var across:=Vector2(minf(0.4,0.9/size),minf(0.5,1.15/size))
	return Rect2(cell+Vector2(0.48-across.x,-0.48),across)

static func add_stack(placed: Array, item: Dictionary, size: float) -> void:
	var rect: Rect2=item_rect(Vector2(item.cell[0],item.cell[1]),size)
	var room: Vector2=Vector2(rect.size.y,rect.size.x)*size  # its long side lies along the tile's depth
	var high: float=float(item.height_cm)/100.0
	var base: float=0.0
	if item.kind=="pallet":
		base=minf(high,size_of("kit_pallet").y)
		var flat_scale: float=fitted("kit_pallet",room)
		placed.append(["kit_pallet",Transform3D(Basis(Vector3.UP,PI*0.5)*Basis.from_scale(Vector3(flat_scale,base/size_of("kit_pallet").y,flat_scale)),spot(rect.get_center(),size))])
	if high-base<0.02: return
	var id: String=STACKS[item.kind]
	var bulk: Vector3=size_of(id)
	var scale: float=fitted(id,room)
	var rows: int=maxi(1,int(room.y/(bulk.z*scale)))
	var layers: int=maxi(1,roundi((high-base)/bulk.y))  # whole layers, each squeezed a little to reach the recorded height
	for row in rows: for layer in layers:
		placed.append([id,Transform3D(Basis(Vector3.UP,PI*0.5)*Basis.from_scale(Vector3(scale,(high-base)/layers/bulk.y,scale)),
			spot(rect.get_center(),size,base+layer*(high-base)/layers)+Vector3((row-(rows-1)*0.5)*bulk.z*scale,0,0))])

## True when a step in first person would go further into an item left on the floor. A step out is always free.
static func in_the_way(model, from: Vector2, to: Vector2) -> bool:
	for item in model.s.get(Hazards.KEY,{}).get("obstructions",[]):
		var rect: Rect2=item_rect(Vector2(item.cell[0],item.cell[1]),tile_m(model)).grow(BODY)
		if rect.has_point(to) and to.distance_to(rect.get_center())<=from.distance_to(rect.get_center()): return true
	return false

## One hazard area, against the front of its machine where the operator stands. x runs along the machine, z out towards the operator, in metres.
static func add_area(placed: Array, model, area: Dictionary, size: float) -> void:
	var station: Dictionary=model.s.stations[int(area.station)]
	var stand: Dictionary=machine_stand(model,station,size)
	var front: Vector2=stand.front
	var service:=Vector2(model.service_cell(int(area.station)))
	var face: Vector2=service+front*(front.dot(stand.middle-service)+size_of(stand.id).z*float(stand.scale)*0.5/size)
	var base:=Transform3D(Basis(Vector3.UP,facing(front)).scaled(Vector3.ONE*minf(1.0,size/2.0)),spot(face,size))
	var way: float=1.0 if front.x<0.0 else -1.0  # the half of the tile where no item can stand (item_rect)
	var put=func(id: String, at: Vector3, bulk: Vector3, paint: String="", turn: float=0.0):
		placed.append([id,base*Transform3D(Basis(Vector3.UP,turn)*Basis.from_scale(bulk),Vector3(at.x*way,at.y,at.z)),paint])
	var has=func(control: String) -> bool: return control in area.controls
	var spread: float=lerpf(0.5,0.95,sqrt(int(area.rate)*Hazards.residual(area)/1000.0))  # less is left where controls are in place
	match str(area.kind):
		"spill":
			if has.call("bunding"):
				put.call("box",Vector3(0.05,0.03,0.42),Vector3(1.2,0.05,0.66),"steel")
				put.call("patch",Vector3(0.05,0.06,0.42),Vector3(spread*0.55,1,0.26),"wet")
			else: put.call("patch",Vector3(0.1,0.022,0.6),Vector3(spread,1,spread*0.75),"wet")
		"dust":
			for layer in 3: put.call("haze",Vector3(layer*0.45-0.5,0.014+layer*0.003,0.3+0.12*(layer%2)),Vector3(spread*1.3,1,spread),"dust",layer*2.0)
			if has.call("extraction"): put.call("kit_fan",Vector3(-0.62,0,0.26),Vector3.ONE*0.6)
		"hot_work":
			for mark in 14:  # burn marks thin out away from the machine
				var out: float=sqrt((mark+0.5)/14.0)
				put.call("patch",Vector3(cos(mark*2.4)*out*spread,0.026,0.12+absf(sin(mark*2.4))*out*spread),Vector3.ONE*(0.11-0.07*out),"scorch",float(mark))
			if has.call("screens"):
				for edge in sides(model,station,front): placed.append(["box",slab(edge,0.52,size,0.03,1.7,1.0),"curtain"])
		"guarding":
			var shut: bool=has.call("interlock")  # without it the guard stands open
			put.call("box",Vector3(0,0.7,0.06),Vector3(0.06,1.4,0.06),"steel")
			var turn: float=(PI if way>0.0 else 0.0) if shut else -PI*0.5
			var leaf:=Basis(Vector3.UP,turn)
			for bar in [[0.3,0.62,0.6,0.04],[0.3,1.36,0.6,0.04],[0.58,0.99,0.04,0.74]]:
				put.call("box",Vector3(0,bar[1],0.06)+leaf*Vector3(bar[0],0,0)*Vector3(way,1,1),Vector3(bar[2],bar[3],0.04),"steel",turn)
			put.call("box",Vector3(0,0.99,0.06)+leaf*Vector3(0.3,0,0)*Vector3(way,1,1),Vector3(0.54,0.7,0.012),"mesh",turn)
			if shut: put.call("box",Vector3(-0.62,1.0,0.07),Vector3(0.09,0.18,0.09),"dark")
		"stored_energy":
			if sector(model)==1:  # charged capacitors in drives
				put.call("box",Vector3(0.8,0.35,0.16),Vector3(0.36,0.7,0.24),"dark")
				for can in 3: put.call("can",Vector3(0.69+can*0.11,0.8,0.16),Vector3(0.09,0.2,0.09),"steel")
			else:  # a pressure vessel with its gauge
				put.call("can",Vector3(0.8,0.55,0.16),Vector3(0.22,0.9,0.22),"steel")
				put.call("dome",Vector3(0.8,1.0,0.16),Vector3(0.11,0.09,0.11),"steel")
				put.call("can",Vector3(0.8,1.14,0.16),Vector3(0.05,0.14,0.05),"dark")
				put.call("box",Vector3(0.8,1.2,0.2),Vector3(0.11,0.11,0.03),"brass")
			if has.call("isolation"):
				put.call("box",Vector3(-0.9,0.55,0.06),Vector3(0.05,1.1,0.05),"steel")
				put.call("box",Vector3(-0.9,1.15,0.08),Vector3(0.18,0.26,0.1),"dark")
				put.call("box",Vector3(-0.9,1.1,0.15),Vector3(0.07,0.08,0.04),"brass")
		"lifting":
			var load_row: Array=LOADS[sector(model)]
			put.call(load_row[0],Vector3(0.36,0,0.28),load_row[1])
			if has.call("lift_assist"):
				put.call("box",Vector3(0.64,1.1,0.05),Vector3(0.08,2.2,0.08),"steel")
				put.call("box",Vector3(0.5,2.16,0.17),Vector3(0.44,0.07,0.07),"steel",0.7*way)
				put.call("can",Vector3(0.36,1.6,0.28),Vector3(0.025,1.1,0.025),"dark")
				put.call("can",Vector3(0.36,1.03,0.28),Vector3(0.24,0.06,0.24),"dark")
		"noise":
			if has.call("enclosure"):
				for edge in sides(model,station,front,true): placed.append(["box",slab(edge,0.5,size,0.05,1.5,0.75),"dark"])

static func sector(model) -> int: return clampi(int(model.s.get("business",{}).get("sector",0)),0,LOADS.size()-1)

## The left and right edges of a machine, and its back too when asked.
static func sides(model, station: Dictionary, front: Vector2, back: bool=false) -> Array:
	return edges(model.station_cells(station)).filter(func(edge): return Vector2(edge[1])!=front and (back or Vector2(edge[1])!=-front))

## Outer walls and room partitions as [a, b, outward, outer?, panes, paint, height from 0 to 1] in metres.
static func walls(model) -> Array:
	var size: float=tile_m(model)
	var found: Array=[]
	var view=WallView.new()
	for wall in view.segments(model): found.append([wall.a*size,wall.b*size,wall.normal,wall.kind=="building",wall.get("panes",[]).map(func(pane): return pane*size),wall.get("paint"),wall.get("rise",1.0)])
	return found


# ------------------------------------------------------------------ drawing it

var air:=Environment.new()
var sun:=DirectionalLight3D.new()

func _init() -> void:
	var world:=WorldEnvironment.new()
	air.background_mode=Environment.BG_COLOR
	air.background_color=Color("b9cdc4")
	air.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color=Color("d3e3ef")
	air.ambient_light_energy=0.42
	air.tonemap_mode=Environment.TONE_MAPPER_ACES
	air.tonemap_exposure=1.0
	world.environment=air
	add_child(world)
	sun.rotation_degrees=Vector3(-52,-58,0)
	sun.light_color=Color("ffedcf")
	sun.light_energy=0.62
	sun.shadow_enabled=true
	# A wide orthographic view stretches the shadow map; without this much bias flat floors show stripes.
	sun.shadow_bias=0.12
	sun.shadow_normal_bias=2.4
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	var sky:=DirectionalLight3D.new()
	sky.rotation_degrees=Vector3(-35,130,0)
	sky.light_color=Color("c1e4ff")
	sky.light_energy=0.14
	add_child(sky)

const SHARPEST=2.0  # shortcut: full sharpness up to 2880 x 1800; measure a 4K screen before raising it

## A 3D picture is as large as its holder, in units of the 1440 x 900 interface. A larger window stretched it, so
## the holder gets the window's own pixels and is scaled back to `room`.
static func fit_window(holder: SubViewportContainer, room: Vector2, share: float=1.0) -> void:
	var sharp: float=clampf(UiTheme.window_scale(holder.get_window().size),1.0,SHARPEST)*share
	holder.size=room*sharp
	holder.scale=Vector2.ONE/sharp

func set_shadow_reach(metres: float) -> void:
	sun.directional_shadow_max_distance=metres

static func finish(id: String, metres: float) -> StandardMaterial3D:
	var paint: StandardMaterial3D=load("%s/materials/%s/%s.tres" % [FOLDER,id,id]).duplicate()
	if id=="slab": paint.albedo_color=SLABS[0]  # the warm sun would turn grey concrete to sand
	paint.uv1_triplanar=true
	paint.uv1_world_triplanar=true
	paint.uv1_scale=Vector3.ONE/metres
	return paint

## G-219: the floor finish (Model.set_factory_finish) as the 3D floor shows it: warm, cool and stone.
const SLABS=[Color("c2cbcf"),Color("9dbdd0"),Color("cdbd9f")]

## Builds the site once and again only when its plan changes.
func refresh_shell(model) -> void:
	finish_cached("slab",5.0).albedo_color=SLABS[clampi(int(model.s.get("factory_finish",0)),0,SLABS.size()-1)]
	var site: Dictionary=model.s.get("site",{})
	var key: int=hash([model.site_width(),model.site_height(),site,RoomWorks.picture(model),model.s.get("links",[]).map(func(link): return link.get("route",[])),model.s.stations.map(func(st): return [st.cell,st.get("rotation",0),SectorArt.wiring_area(model,st)])])
	if key==shell_key and shell!=null: return
	shell_key=key
	if shell!=null: shell.queue_free()
	shell=Node3D.new()
	add_child(shell)
	shell_walls.clear()
	tile=tile_m(model)
	var width: float=model.site_width()*tile
	var depth: float=model.site_height()*tile
	box(shell,Vector3(width*0.5-tile*0.5,-0.45,depth*0.5-tile*0.5),Vector3(width+240.0,0.5,depth+240.0),ground())
	for y in model.site_height():  # one slab per unbroken run of floor tiles
		var start: int=-1
		for x in model.site_width()+1:
			var inside: bool=x<model.site_width() and model.floor_has(Vector2i(x,y))
			if inside and start<0: start=x
			elif not inside and start>=0:
				box(shell,Vector3((start+x-1)*0.5*tile,-0.1,y*tile),Vector3((x-start)*tile,0.2,tile),finish_cached("slab",5.0))
				start=-1
	for side in [-1.0,1.0]:  # the yard road at both ends, where the trucks stand
		box(shell,Vector3(-tile*0.5-9.0 if side<0 else width-tile*0.5+9.0,-0.12,depth*0.5-tile*0.5),Vector3(18.0,0.1,depth+12.0),asphalt())
	for wall in walls(model): add_wall(wall)
	for station in model.s.stations: if SectorArt.wiring_area(model,station): add_bench_lamp(machine_stand(model,station,tile))
	var groups: Dictionary={}
	for piece in surroundings(model):
		var side:=Vector2.ZERO
		if str(piece[0]).begins_with("world_"):  # scenery is left out with the wall it stands behind
			var from:=Vector2(piece[1].origin.x-width*0.5,piece[1].origin.z-depth*0.5)
			side=Vector2(signf(from.x),0) if absf(from.x)/width>absf(from.y)/depth else Vector2(0,signf(from.y))
		groups.get_or_add([piece[0],side]+piece.slice(2),[]).append(piece[1])
	for group in groups:
		var holder:=Node3D.new()
		shell.add_child(holder)
		scatter(group[0],groups[group],holder)
		if group.size()>2: for part in holder.get_children(): part.material_override=blue_tiles()
		if group[1]!=Vector2.ZERO: shell_walls.append([holder,group[1],true])

var _finishes: Dictionary={}
func finish_cached(id: String, metres: float) -> StandardMaterial3D:
	if not _finishes.has(id): _finishes[id]=finish(id,metres)
	return _finishes[id]

func ground() -> StandardMaterial3D: return flat("ground",Color("5f7a55"))
func asphalt() -> StandardMaterial3D: return flat("asphalt",Color("3f4748"))
func flat(id: String, colour: Color, roughness: float=0.95) -> StandardMaterial3D:
	if not _finishes.has(id):
		_finishes[id]=StandardMaterial3D.new()
		_finishes[id].albedo_color=colour
		_finishes[id].roughness=roughness
		if colour.a<1.0: _finishes[id].transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	return _finishes[id]

func box(parent: Node3D, at: Vector3, size: Vector3, paint: Material) -> MeshInstance3D:
	var made:=MeshInstance3D.new()
	made.mesh=BoxMesh.new()
	made.mesh.size=size
	made.material_override=paint
	made.position=at
	parent.add_child(made)
	return made

## G-065: the lamp over a wiring bench: a post behind it, an arm and a shade that lights the bench.
func add_bench_lamp(stand: Dictionary) -> void:
	var back: Vector2=stand.middle-stand.front*0.45
	var post: Vector3=spot(back,tile)
	var over: Vector3=spot(stand.middle,tile)
	box(shell,post+Vector3(0,1.2,0),Vector3(0.07,2.4,0.07),flat("lamp_post",Color("4a5557")))
	box(shell,(post+over)*0.5+Vector3(0,2.4,0),Vector3(absf(over.x-post.x)+0.07,0.07,absf(over.z-post.z)+0.07),flat("lamp_post",Color("4a5557")))
	box(shell,over+Vector3(0,2.3,0),Vector3(0.7,0.12,0.4),flat("lamp_shade",Color("e5c23a")))
	var light:=OmniLight3D.new()
	light.position=over+Vector3(0,2.1,0)
	light.light_color=Color("fff0c4")
	light.light_energy=1.6
	light.omni_range=tile*2.2
	shell.add_child(light)

const PANE_PAINTS={"builder_frame":Color("2b2622"),"builder_glass":Color("6fb6c4")}
## #1935: a window of the builder as [paint, middle, size]: glass with a bar in the middle and a frame round it, which stand
## out of the wall on both sides. Inner walls are low here, so their windows are low too.
static func pane_boxes(pane: Vector2, along_x: bool, outer: bool, size: float) -> Array:
	var wide: float=size*PlannerRooms.PANE_REACH*2.0
	var sill: float=1.3 if outer else 0.3
	var lintel: float=2.5 if outer else ROOM_HEIGHT-0.15
	var deep: float=0.5 if outer else 0.24
	var found: Array=[]
	for part in [["builder_frame",wide+0.16,lintel-sill+0.16,deep],["builder_glass",wide,lintel-sill,deep+0.04],["builder_frame",0.06,lintel-sill,deep+0.08]]:
		found.append([part[0],Vector3(pane.x,(sill+lintel)*0.5,pane.y),Vector3(part[1] if along_x else part[3],part[2],part[3] if along_x else part[1])])
	return found

func add_wall(wall: Array) -> void:
	var a: Vector2=wall[0]
	var b: Vector2=wall[1]
	var run: float=a.distance_to(b)
	if run<0.05: return
	var along_x: bool=is_equal_approx(a.y,b.y)
	var middle: Vector2=(a+b)*0.5
	var holder:=Node3D.new()
	shell.add_child(holder)
	for pane in wall[4] if wall[6]==1.0 else []:
		for part in pane_boxes(pane,along_x,wall[3],tile): box(holder,part[1],part[2],flat(part[0],PANE_PAINTS[part[0]],0.15 if part[0]=="builder_glass" else 0.95))
	if not wall[3]:
		shell_walls.append([holder,Vector2.ZERO,false]) # G-044: goes with Walls down, never for the camera's sake
		var high: float=maxf(0.05,ROOM_HEIGHT*wall[6]) # #1943
		box(holder,Vector3(middle.x,high*0.5,middle.y),Vector3(run if along_x else 0.12,high,0.12 if along_x else run),finish_cached("block",3.2) if wall[5]==null else flat("wall_"+wall[5].to_html(),wall[5]))
		return
	shell_walls.append([holder,wall[2],false])
	box(holder,Vector3(middle.x,0.55,middle.y),Vector3(run if along_x else 0.3,1.1,0.3 if along_x else run),finish_cached("block",3.2))
	# Above the plinth: insulated panels with every third one a window, each squeezed to share the run evenly.
	var count: int=maxi(1,roundi(run/4.0))
	var panels: Dictionary={"world_clad":[],"world_clerestory":[]}
	for index in count:
		var at: Vector2=a.lerp(b,(index+0.5)/count)
		var turn: Basis=Basis(Vector3.UP,facing(-wall[2]))*Basis.from_scale(Vector3(run/count/4.0,WALL_HEIGHT/6.0,0.6))
		var covered: bool=wall[4].any(func(pane): return pane.distance_to(at)<run/count*0.5+tile*PlannerRooms.PANE_REACH) # a window of the builder is there
		panels["world_clerestory" if index%3==1 and not covered else "world_clad"].append(Transform3D(turn,Vector3(at.x,0,at.y)))
	for id in panels: scatter(id,panels[id],holder)

const SHAPES=["box","can","dome","patch","haze"]
static func shape(id: String) -> Mesh:
	match id:
		"box": return BoxMesh.new()
		"can":
			var can:=CylinderMesh.new()
			can.height=1.0
			can.radial_segments=16
			return can
		"dome":
			var dome:=SphereMesh.new()
			dome.is_hemisphere=true
			dome.radius=1.0
			dome.height=1.0
			dome.radial_segments=16
			dome.rings=6
			return dome
	var tool:=SurfaceTool.new()  # a flat patch with an uneven edge; "haze" thins out towards it
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	var rim=func(step: int) -> Vector3:
		var turn: float=TAU*step/28.0
		return Vector3(cos(turn),0,sin(turn))*(0.8+0.12*sin(turn*3.0+0.6)+0.08*sin(turn*5.0+2.0))
	for step in 28: for corner in [Vector3.ZERO,rim.call(step),rim.call(step+1)]:
		tool.set_color(Color(1,1,1,0.0 if id=="haze" and corner!=Vector3.ZERO else 1.0))
		tool.add_vertex(corner)
	return tool.commit()

var props: Node3D            # what safety_props() lists: rebuilt only when that part of the state changes
var props_key: int=0
func refresh_props(model) -> void:
	var book: Dictionary=model.s.get(Hazards.KEY,{})
	var key: int=hash([book.get("obstructions"),book.get("egress"),book.get("areas",[]).map(func(area): return [area.station,area.kind,area.rate,area.controls]),
		tile_m(model),sector(model),model.s.stations.map(func(st): return [st.cell,st.get("rotation",0),st.get("footprint"),st.get("shape")])])
	if key==props_key and props!=null: return
	props_key=key
	if props!=null: props.queue_free()
	props=Node3D.new()
	add_child(props)
	var groups: Dictionary={}
	for piece in safety_props(model): groups.get_or_add([piece[0],piece[2] if piece.size()>2 else ""],[]).append(piece[1])
	for group in groups:
		if not SHAPES.has(group[0]):
			scatter(group[0],groups[group],props)
			continue
		var shown: MultiMeshInstance3D=copies(shape(group[0]),groups[group],Transform3D.IDENTITY,props)
		shown.material_override=flat(group[1],PAINTS[group[1]][0],PAINTS[group[1]][1])
		if group[0]=="haze": shown.material_override.vertex_color_use_as_albedo=true
		if group[0] in ["patch","haze"]: shown.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Many copies of a fixed model drawn in one go per part.
func scatter(id: String, spots: Array, parent: Node3D=null) -> void:
	if spots.is_empty(): return
	var pattern: Node3D=make(id)
	if pattern==null: return
	for part in pattern.find_children("*","MeshInstance3D",true,false):
		if id.begins_with("world_"):
			for surface in part.mesh.get_surface_count():
				var glass: Material=part.mesh.surface_get_material(surface)
				if glass is BaseMaterial3D and glass.resource_name.begins_with("Glazing") and glass not in windows: windows.append(glass)
		var place: Transform3D=part.transform
		var above: Node=part.get_parent()
		while above!=pattern and above is Node3D:
			place=above.transform*place
			above=above.get_parent()
		if part==pattern: place=Transform3D.IDENTITY
		copies(part.mesh,spots,pattern.transform*place,parent if parent!=null else shell)
	pattern.free()

func copies(mesh: Mesh, spots: Array, place: Transform3D, parent: Node3D) -> MultiMeshInstance3D:
	var many:=MultiMesh.new()
	many.transform_format=MultiMesh.TRANSFORM_3D
	many.mesh=mesh
	many.instance_count=spots.size()
	for index in spots.size(): many.set_instance_transform(index,spots[index]*place)
	var shown:=MultiMeshInstance3D.new()
	shown.multimesh=many
	parent.add_child(shown)
	return shown

## Leaves out the outer walls, and the scenery beyond them, between the camera and the floor.
func hide_near_walls(towards_camera: Vector2) -> void: show_walls(0,towards_camera)

## `mode` is the floor's own wall setting (WallView): up, cutaway or down.
func show_walls(mode: int, towards_camera: Vector2) -> void:
	for wall in shell_walls:
		var near: bool=wall[1].dot(towards_camera)>=0.15
		wall[0].visible=not near and (wall[2] or mode!=WallView.DOWN)

## G-048: `dark` runs from 0 by day to 1 at night: the sky goes dark and the windows light up.
var windows: Array=[]
func set_night(dark: float) -> void:
	air.background_color=Color("b9cdc4").lerp(Color("0d1626"),dark)
	for glass in windows:
		glass.emission_enabled=dark>=0.5
		glass.emission=Color("ffd98a")
		glass.emission_energy_multiplier=2.0

var seen: Array=[]
## Looks at the simulation again when its minute, its model or something the player changed has moved on. True if it did.
func follow(main, with_owner_hidden: bool=false) -> bool:
	var model=main.model
	var now: Array=[int(model.s.minute),model.get_instance_id(),main.owner_pos,with_owner_hidden,TranslationServer.get_locale(),RoomWorks.picture(model),main.building_show.picture(),
		0 if main.running else hash([model.s.stations,model.s.get("site",{}),model.s.workers.size(),model.s.jobs.size(),model.s.get(Hazards.KEY),model.s.get("factory_finish",0)])]
	if now==seen: return false
	seen=now
	var owner: Dictionary={} if with_owner_hidden else {"owner":entry("crew_office",spot(Vector2(main.owner_pos),tile_m(model)),PI,1.0,"Look")}
	refresh(model,func(index: int) -> String: return main.floor_painter.signal_state(model.station_activity(index),main.floor_painter.machine_state(index)),owner)
	return true

## Moves people and parts for this moment. True while anything is moving.
func animate_for(main) -> bool:
	var moving: bool=main.running and not main.reduced_motion
	for index in main.model.s.stations.size(): # #1943: still in its crate, which the floor painter draws
		if figures.has("station:%d" % index): figures["station:%d" % index].node.visible=main.building_show.station_step(main.model.s.stations[index])==2
	main.floor_camera.index_crowds()
	animate(clampf(main.accumulator/main.SECONDS_PER_TICK,0.0,1.0) if moving and main.speed<=4 else 1.0,moving,func(index: int) -> Vector3:
		var shift: Vector2=main.floor_camera.side_by_side(main.model.s.workers[index],IdleDuties.shown_cell,0)
		return Vector3(shift.x,0,shift.y))
	main.floor_camera.crowds=[]
	return moving

func refresh(model, state_of: Callable, extra: Dictionary={}) -> void:
	refresh_shell(model)
	refresh_props(model)
	var wanted: Dictionary=things(model,state_of).merged(extra)
	for key in figures.keys():
		if not wanted.has(key) or wanted[key].id!=figures[key].id:
			figures[key].node.queue_free()
			figures.erase(key)
	for key in wanted:
		var row: Dictionary=wanted[key]
		if not figures.has(key):
			var node: Node3D=make(row.id)
			if node==null: continue
			add_child(node)
			figures[key]={"id":row.id,"node":node,"player":node.find_child("AnimationPlayer",true,false),"clip":""}
			if row.has("light"):
				var bulb:=MeshInstance3D.new()
				bulb.mesh=SphereMesh.new()
				bulb.mesh.radius=0.16
				bulb.mesh.height=0.32
				bulb.position.y=0.78
				bulb.material_override=StandardMaterial3D.new()
				bulb.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
				node.add_child(bulb)
				figures[key].bulb=bulb.material_override
		var figure: Dictionary=figures[key]
		figure.row=row
		if figure.has("bulb"): figure.bulb.albedo_color=row.light
		if row.has("company") or figure.has("badge"): wear(figure,row)
		if not row.has("from"): pose(figure,row.at,row.turn)

## #1940: the company colour as a waistcoat on a person and a flag on a vehicle.
func wear(figure: Dictionary, row: Dictionary) -> void:
	if not figure.has("badge"):
		var person: bool=str(row.id).begins_with("crew_")
		var top: float=size_of(row.id).y
		figure.badge=StandardMaterial3D.new()
		figure.badge.roughness=0.9
		figure.cloth=box(figure.node,Vector3(0,top*0.72,0) if person else Vector3(0.18,top+0.3,0),Vector3(0.4,top*0.2,0.27) if person else Vector3(0.36,0.24,0.03),figure.badge)
		if not person: box(figure.cloth,Vector3(-0.18,-0.18,0),Vector3(0.03,0.6,0.03),flat("lamp_post",Color("4a5557")))
	figure.cloth.visible=row.has("company")
	figure.badge.albedo_color=row.get("company",Color.WHITE)

func pose(figure: Dictionary, at: Vector3, turn: float) -> void:
	figure.node.transform=Transform3D(Basis(Vector3.UP,turn).scaled(Vector3.ONE*float(figure.row.scale)),at)

## People glide between tiles during the minute, carried batches go with them, and clips play only while time runs.
func animate(progress: float, moving: bool, lean: Callable) -> void:
	for key in figures:
		var figure: Dictionary=figures[key]
		var row: Dictionary=figure.row
		if row.has("from"):
			var side: Vector3=lean.call(int(str(key).get_slice(":",1)))*tile
			pose(figure,row.from.lerp(row.at,progress)+side,row.turn)
		run_clip(figure,str(row.clip),moving)
	for key in figures:
		var row: Dictionary=figures[key].row
		if row.has("on") and figures.has(row.on):
			figures[key].node.transform=figures[row.on].node.transform*Transform3D(Basis.from_scale(Vector3.ONE*float(row.scale)),row.at)

static func run_clip(figure: Dictionary, clip: String, moving: bool) -> void:
	var player: AnimationPlayer=figure.player
	if player==null: return
	if figure.clip!=clip:
		figure.clip=clip
		if clip.is_empty() or not player.has_animation(clip): player.stop()
		else:
			player.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
			player.play(clip)
	player.speed_scale=1.0 if moving else 0.0

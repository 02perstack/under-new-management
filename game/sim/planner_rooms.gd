extends RefCounted

const Zones=preload("res://game/sim/planner_zones.gd")
const RoomAbilities=preload("res://game/sim/room_abilities.gd")
const SiteAreas=preload("res://game/sim/site_areas.gd")

const Company=preload("res://game/sim/company.gd")

## #1940: the finishes a builder chooses from, saved by id in `room.look`. `art` is the picture of the drawn and realistic
## floor, `model` that of the 3D floor; `colour` is the swatch of a floor and the paint of a wall. Ink keeps 4.5:1 on each.
const FINISHES={
	"floor":{
		"vinyl":{"name":"Warm vinyl","art":"floor_vinyl_warm","model":"plywood","colour":Color("e8d7ba")},
		"tile":{"name":"Blue tiles","art":"floor_tile_blue","model":"tile","colour":Color("bfd3df")},
		"carpet":{"name":"Grey carpet","art":"floor_carpet_grey","model":"office","colour":Color("a9adae")},
		"epoxy":{"name":"Green epoxy","art":"floor_epoxy_green","model":"epoxy","colour":Color("a9c7a5")},
		"white":{"name":"White laboratory floor","art":"floor_lab_white","model":"cleanroom","colour":Color("eef1f0")},
	},
	"wall":{
		"white":{"name":"White","colour":Color("f5f2ea")},
		"sage":{"name":"Sage green","colour":Color("c6d5b4")},
		"sky":{"name":"Sky blue","colour":Color("bfd8e3")},
		"rose":{"name":"Rose","colour":Color("ebc4b8")},
		"sand":{"name":"Sand","colour":Color("dcc592")},
	},
}

const DOOR_DIRECTIONS={"west":Vector2i.LEFT,"east":Vector2i.RIGHT,"north":Vector2i.UP,"south":Vector2i.DOWN}

## A room's tiles: the painted set when it has one, else its whole `bounds` rectangle.
static func cells(room: Dictionary) -> Array:
	var found: Array=[]
	if room.has("tiles"):
		for tile in room.tiles: found.append(Vector2i(int(tile[0]),int(tile[1])))
		return found
	var b=room.get("bounds",[])
	if not b is Array or b.size()!=4: return found
	for y in range(int(b[1]),int(b[1])+int(b[3])):
		for x in range(int(b[0]),int(b[0])+int(b[2])): found.append(Vector2i(x,y))
	return found

## Every tile shares a side with the rest, so the shape is one room.
static func connected(tiles: Array) -> bool:
	if tiles.is_empty(): return false
	var left: Dictionary={}
	for tile in tiles: left[tile]=true
	var queue: Array=[tiles[0]]
	left.erase(tiles[0])
	while not queue.is_empty():
		var at: Vector2i=queue.pop_back()
		for step in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
			if left.erase(at+step): queue.append(at+step)
	return left.is_empty()

## A saved tile list lies inside the room's bounds, without repeats.
static func valid_tiles(room: Dictionary) -> bool:
	if not room.has("tiles"): return true
	var tiles=room.tiles
	var b: Array=room.bounds
	var rect=Rect2i(int(b[0]),int(b[1]),int(b[2]),int(b[3]))
	if not tiles is Array or tiles.is_empty() or tiles.size()>rect.get_area(): return false
	var seen: Dictionary={}
	for tile in tiles:
		if not tile is Array or tile.size()!=2 or not Zones.coordinate(tile[0],rect.end.x) or not Zones.coordinate(tile[1],rect.end.y): return false
		var cell=Vector2i(int(tile[0]),int(tile[1]))
		if not rect.has_point(cell) or seen.has(cell): return false
		seen[cell]=true
	return true

static func valid_openings(room: Dictionary, site: Dictionary, key: String) -> bool:
	var doors=room.get(key,[])
	if not doors is Array or doors.size()>64: return false
	var own: Array=cells(room)
	var extent=Rect2i(0,0,int(site.width),int(site.height))
	for door in doors:
		if not door is Array or door.size()!=3 or not Zones.coordinate(door[0],site.width) or not Zones.coordinate(door[1],site.height) or not door[2] is String or not DOOR_DIRECTIONS.has(door[2]): return false
		var cell=Vector2i(int(door[0]),int(door[1]))
		var outside: Vector2i=cell+DOOR_DIRECTIONS[door[2]]
		if not cell in own or outside in own or not extent.has_point(outside): return false
	return true

static func valid_look(site: Dictionary) -> bool:
	if site.has("look") and (not site.look is Dictionary or site.look.keys()!=["colour"] or not Zones.coordinate(site.look.colour,Company.SIGNS.size())): return false
	for room in site.get("rooms",[]):
		if not room is Dictionary or not room.has("look"): continue
		if not room.look is Dictionary or room.look.is_empty(): return false
		for part in room.look:
			if not FINISHES.has(part) or not room.look[part] is String or not FINISHES[part].has(room.look[part]): return false
	return true

## What a room's `look` says about its floor or wall, or {}.
static func finish_of(room: Dictionary, part: String) -> Dictionary: return FINISHES[part].get(room.get("look",{}).get(part,""),{})

## The glass that the building itself has in a stretch of outer wall: [from, to] in tiles from its start, one in every
## three tiles or so, and none in a stretch of less than three. The drawn floor shows these.
static func glass_in(length: float) -> Array:
	var bays: int=floori((length+0.01)/3.0)
	return range(bays).map(func(bay): return [(bay+0.16)*length/bays,(bay+0.84)*length/bays])

## What a window of the builder covers of a wall, half its width to each side.
const PANE_REACH=0.34

## The glass of the building that no window of the builder takes the place of. `middles` are theirs, in tiles from the start.
static func open_glass(length: float, middles: Array) -> Array:
	return glass_in(length).filter(func(glass): return not middles.any(func(middle): return middle+PANE_REACH>glass[0] and middle-PANE_REACH<glass[1]))

## How many windows let daylight into these tiles (a dictionary): those of the builder and of the building, in walls with
## the open air behind them. A window between two rooms, or in a wall that stands on the floor, lets none in.
static func daylight(model, tiles: Dictionary) -> int:
	var site: Dictionary=model.s.get("site",{})
	var inner: Dictionary={}
	for record in site.get("structure",[]): inner[Vector2i(int(record.tile[0]),int(record.tile[1]))]=true
	var panes: Dictionary={}
	for pane in site.get("windows",[]): panes[[Vector2i(int(pane[0]),int(pane[1])),DOOR_DIRECTIONS[pane[2]]]]=true
	var open: Dictionary={model.receiving_cell():true,model.dispatch_cell():true}
	var wall:=func(cell: Vector2i, side: Vector2i) -> bool: return model.floor_has(cell) and not open.has(cell) and not model.floor_has(cell+side)
	var found: Dictionary={}
	for tile in tiles:
		for side in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
			if not wall.call(tile,side) or not open_air(model,tile+side,inner): continue
			if panes.has([tile,side]): found[[tile,side]]=true
			var along:=Vector2i(absi(side.y),absi(side.x))
			var start: Vector2i=tile
			while wall.call(start-along,side): start-=along
			var length: int=1
			while wall.call(start+along*length,side): length+=1
			var middles: Array=range(length).filter(func(step): return panes.has([start+along*step,side])).map(func(step): return step+0.5)
			var at: int=(tile-start).x+(tile-start).y
			for glass in open_glass(length,middles):
				if minf(at+1,glass[1])-maxf(at,glass[0])>0.1: found[[start,side,glass[0]]]=true
	return found.size()

static func open_air(model, tile: Vector2i, inner: Dictionary) -> bool:
	var seen: Dictionary={tile:true}
	var ahead: Array=[tile]
	while not ahead.is_empty():
		var at: Vector2i=ahead.pop_back()
		if model.floor_has(at) or inner.has(at): continue
		if not Rect2i(0,0,model.site_width(),model.site_height()).has_point(at): return true
		for side in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
			if not seen.has(at+side):
				seen[at+side]=true
				ahead.append(at+side)
	return false

## #1935: windows in outer walls and wall sections, as [x, y, side].
static func valid_windows(site: Dictionary) -> bool:
	var windows=site.get("windows",[])
	if not windows is Array or windows.size()>256: return false
	for window in windows:
		if not window is Array or window.size()!=3 or not Zones.coordinate(window[0],site.width) or not Zones.coordinate(window[1],site.height) \
			or not window[2] is String or not DOOR_DIRECTIONS.has(window[2]): return false
	return true

## Doors and windows go along when a room gets new bounds: with the whole room when it only moves, and with their wall
## when that is pulled. One that would open off the site is left out. Call it before the new bounds are written.
static func carry_openings(room: Dictionary, to: Rect2i, site: Dictionary) -> void:
	var from:=Rect2i(int(room.bounds[0]),int(room.bounds[1]),int(room.bounds[2]),int(room.bounds[3]))
	for key in ["doors","windows"]:
		if not room.has(key): continue
		var kept: Array=[]
		for record in room[key]:
			var cell:=Vector2i(int(record[0]),int(record[1]))
			var side: Vector2i=DOOR_DIRECTIONS[record[2]]
			if from.size==to.size: cell+=to.position-from.position
			else:
				if side.x!=0: cell.x=to.position.x if side.x<0 else to.end.x-1
				if side.y!=0: cell.y=to.position.y if side.y<0 else to.end.y-1
				cell=cell.clamp(to.position,to.end-Vector2i.ONE)
			var moved: Array=[cell.x,cell.y,record[2]]
			if Rect2i(0,0,int(site.width),int(site.height)).has_point(cell+side) and moved not in kept: kept.append(moved)
		if kept.is_empty(): room.erase(key)
		else: room[key]=kept

## Leaves out the windows that no longer stand in a wall when the site got another size, and the doors and windows of a
## room that would open off it. What cannot be read stays for the checks to name.
static func crop_openings(site: Dictionary) -> void:
	if site.has("windows") and valid_windows(site.merged({"width":100,"height":100},true)):
		var mask: Array=site.get("mask",[])
		var floor:=func(cell: Vector2i): return Rect2i(0,0,int(site.width),int(site.height)).has_point(cell) and (mask.is_empty() or mask[cell.y][cell.x]==".")
		site.windows=site.windows.filter(func(window):
			var cell:=Vector2i(int(window[0]),int(window[1]))
			return floor.call(cell) and not floor.call(cell+DOOR_DIRECTIONS[window[2]]))
		if site.windows.is_empty(): site.erase("windows")
	for room in site.get("rooms",[]) if site.get("rooms") is Array else []:
		if not room is Dictionary or not room.get("bounds") is Array or room.bounds.size()!=4: continue
		for key in ["doors","windows"]:
			if not room.has(key) or valid_openings(room,site,key) or not valid_openings(room,site.merged({"width":100,"height":100},true),key): continue
			room[key]=room[key].filter(func(record): return valid_openings(room.merged({key:[record]},true),site,key))
			if room[key].is_empty(): room.erase(key)

static func parse(site: Dictionary) -> Dictionary:
	var records=site.get("rooms",[])
	var room_tiles: Dictionary={}
	if not records is Array or records.size()>16: return {"error":"Author at most 16 work rooms."}
	if not valid_look(site): return {"error":"The look of the site names a finish or colour that does not exist."}
	if not valid_windows(site): return {"error":"Windows in outer walls need a tile inside the site and a side."}
	if records.is_empty(): return {"tiles":room_tiles}
	var names: Dictionary={}
	var occupied: Dictionary={}
	var mask: Array=site.get("mask",[])
	for room in records:
		if not room is Dictionary or not room.get("name") is String or room.name.strip_edges().is_empty() or room.name.length()>40 or "\n" in room.name or "\r" in room.name:
			return {"error":"Enter a work room name of 1–40 characters."}
		if names.has(room.name.to_lower()): return {"error":"Give each work room a unique name."}
		names[room.name.to_lower()]=true
		if not Zones.coordinate(room.get("capacity"),17) or room.capacity==0:
			return {"error":"A work room needs a concurrent crew capacity of 1–16."}
		if not room.get("access") is String or room.access not in ["qualified","lead"]:
			return {"error":"A work room needs qualified crew or lead-only access."}
		if room.get("purpose","work") not in ["work","break","office"]:
			return {"error":"Choose work, break room or office use."}
		if room.get("purpose","work")=="break" and room.access!="qualified":
			return {"error":"Break rooms must be open to any crew member."}
		if not RoomAbilities.kind_error(room).is_empty(): return {"error":RoomAbilities.kind_error(room)}
		if not room.get("closed",false) is bool: return {"error":"A room is either open or closed."}
		var bounds=room.get("bounds")
		if not bounds is Array or bounds.size()!=4 or not Zones.coordinate(bounds[0],site.width) or not Zones.coordinate(bounds[1],site.height):
			return {"error":"Enter a work room origin and size in tiles."}
		if not Zones.coordinate(bounds[2],site.width-bounds[0]+1) or bounds[2]==0 or not Zones.coordinate(bounds[3],site.height-bounds[1]+1) or bounds[3]==0:
			return {"error":"The work room must fit within the site."}
		if not valid_tiles(room): return {"error":"The work room's painted tiles must lie inside its bounds."}
		if not valid_openings(room,site,"doors"): return {"error":"Room doors must open across the room perimeter onto the site."}
		if not valid_openings(room,site,"windows"): return {"error":"Room windows must stand in the walls of the room."}
		var floor_count=0
		for cell in cells(room):
			if occupied.has(cell): return {"error":"Work rooms may not overlap."}
			occupied[cell]=true
			if mask.is_empty() or (cell.y<mask.size() and mask[cell.y] is String and cell.x<mask[cell.y].length() and mask[cell.y][cell.x]=="."):
				room_tiles[cell]=room
				floor_count+=1
		if floor_count==0: return {"error":"Each work room needs at least one floor tile."}
	return {"tiles":room_tiles}

static func access_issue(model, tiles: Dictionary, station: int, worker: int, transferring: bool=false) -> String:
	var area: Dictionary=SiteAreas.at(model.s.get("site",{}),model.service_cell(station))
	if area.get("access")=="lead" and model.s.get("business",{}).get("lead",-1)!=worker: return "%s requires the designated lead." % area.name
	if tiles.is_empty(): return ""
	var room: Dictionary=tiles.get(model.service_cell(station),{})
	if room.is_empty(): return ""
	if room.get("closed",false): return "%s is closed for works." % room.name
	if room.get("purpose","work")!="work": return "%s is reserved for %s tasks." % [room.name,room.purpose]
	if room.access=="lead" and model.s.get("business",{}).get("lead",-1)!=worker:
		return "%s requires the designated lead." % room.name
	if transferring: return ""
	var active=0
	for index in model.s.stations.size():
		if model.s.stations[index].busy>=0 and tiles.get(model.service_cell(index),{})==room: active+=1
	if active>=room.capacity: return "%s has reached its work capacity." % room.name
	return ""

## `routes` is the route context of this minute with its `room_tiles` (Simulation.advance_crew).
static func advance_break(model, worker: Dictionary, routes: Dictionary) -> bool:
	var tiles: Dictionary=routes.room_tiles
	var heading=worker.task in ["To break room","Break room"]
	var available: bool=model.roster_window_active(worker) and not model.worker_incident_active(worker)
	var on_break: bool=model.calendar_break_active(worker) or worker.get("break_until",0)>model.s.minute
	if not available or not on_break:
		if heading:
			worker.task="Available"
			worker.path=[]
		return false
	if worker.job>=0 or worker.training>0 or worker.task in ["Dock duty","Inbound dock duty","Equipment duty","To purchasing office"]: return false
	if worker.task=="Break room": return true
	if worker.task=="To break room" and not worker.path.is_empty():
		var next: Vector2i=model.cell_vec(worker.path.front())
		if not model.walking_step_allowed(model.cell_vec(worker.cell),next) or model.blocked(next) or model.SafetyIncidents.restricted_tiles(model.s).has(next):
			worker.task="Available"
			worker.path=[]
			return true
		worker.cell=worker.path.pop_front()
		model.s.travel+=1
		if worker.path.is_empty():
			worker.task="Break room"
			model.log_event("%s reached the break room." % worker.name)
			RoomAbilities.break_arrival(model,worker)
		return true
	var start: Vector2i=model.cell_vec(worker.cell)
	var shortest: Array=[]
	var at_room=false
	var seats: Dictionary={} # tile -> people resting there or on their way to it
	var guests: Dictionary={} # room name -> the same people
	for peer in model.s.workers:
		if peer.task not in ["To break room","Break room"]: continue
		var cell: Vector2i=model.cell_vec(peer.path.back() if not peer.path.is_empty() else peer.cell)
		seats[cell]=true
		if tiles.has(cell): guests[tiles[cell].name]=int(guests.get(tiles[cell].name,0))+1
	for location in tiles:
		var room: Dictionary=tiles[location]
		if room.get("purpose","work")!="break" or room.get("closed",false) or not model.floor_has(location) or routes.occupied.has(location): continue
		if seats.has(location) or guests.get(room.name,0)>=room.capacity: continue
		if start==location:
			at_room=true
			break
		var path: Array=model.route_in(routes,start,location)
		if not path.is_empty() and (shortest.is_empty() or path.size()<shortest.size()): shortest=path
	if at_room:
		worker.task="Break room"
		RoomAbilities.break_arrival(model,worker)
	elif not shortest.is_empty():
		worker.task="To break room"
		worker.path=shortest
	return at_room or not shortest.is_empty()

static func advance_office(model, worker: Dictionary) -> bool:
	if not has_office(model.s): return true
	var tiles: Dictionary=parse(model.s.get("site",{})).get("tiles",{})
	var lead: int=model.s.get("business",{}).get("lead",-1)
	var is_lead: bool=lead>=0 and lead<model.s.workers.size() and worker==model.s.workers[lead]
	var offices: Array=tiles.keys().filter(func(tile):
		return tiles[tile].get("purpose")=="office" and not tiles[tile].get("closed",false) and (tiles[tile].access=="qualified" or is_lead)
	)
	var start: Vector2i=model.cell_vec(worker.cell)
	if start in offices and not model.blocked(start) and not model.SafetyIncidents.restricted_tiles(model.s).has(start):
		worker.task="Available"
		worker.path=[]
		return true
	var shortest: Array=[]
	for office in offices:
		if model.blocked(office): continue
		var path: Array=model.operational_path(start,office)
		if not path.is_empty() and (shortest.is_empty() or path.size()<shortest.size()): shortest=path
	if shortest.is_empty(): return false
	worker.task="To purchasing office"
	worker.path=shortest
	return false

static func has_office(state: Dictionary) -> bool:
	for room in state.get("site",{}).get("rooms",[]):
		if room.get("purpose")=="office": return true
	return false

static func room_boundaries(model) -> Dictionary:
	var boundaries: Dictionary={}
	for room in model.s.get("site",{}).get("rooms",[]):
		for edge in room_edges(model,room):
			var key: Vector2i=edge[0]*2+edge[1]
			# A shared boundary opens only when both rooms have an opening.
			boundaries[key]=bool(boundaries.get(key,true)) and edge[2]
	return boundaries

static func room_edges(model, room: Dictionary) -> Array:
	var bounds=room.get("bounds",[]) if room is Dictionary else []
	if not bounds is Array or bounds.size()!=4: return []
	var left: int=int(bounds[0]); var top: int=int(bounds[1])
	var columns: int=int(bounds[2]); var rows: int=int(bounds[3])
	if columns<1 or rows<1: return []
	var door: Vector2i=Vector2i(left+columns/2,top+rows-1) if columns>=2 or rows<2 else Vector2i(left+columns-1,top+rows/2)
	var door_side: Vector2i=Vector2i.DOWN if columns>=2 or rows<2 else Vector2i.RIGHT
	var edges: Array=[]
	var own: Dictionary={}
	for tile in cells(room): own[tile]=true
	var best=-1
	var closest=2147483647
	for cell in own:
		for direction in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
			var outside: Vector2i=cell+direction
			if own.has(outside) or outside.x<0 or outside.y<0 or outside.x>=model.site_width() or outside.y>=model.site_height(): continue
			edges.append([cell,direction,false])
			var distance: int=cell.distance_squared_to(door)*4+(0 if direction==door_side else 1)
			if distance>=closest: continue
			var shared=false
			for other in model.s.site.rooms:
				if other==room: continue
				if other is Dictionary and outside in cells(other):
					shared=true
					break
			if not shared:
				closest=distance
				best=edges.size()-1
	if room.get("doors",[]).is_empty():
		if best>=0: edges[best][2]=true
	else:
		var openings: Dictionary={}
		for door_record in room.doors:
			var cell=Vector2i(int(door_record[0]),int(door_record[1]))
			var side: Vector2i=DOOR_DIRECTIONS[door_record[2]]
			openings[cell*2+side]=true
		for edge in edges: edge[2]=openings.has(edge[0]*2+edge[1])
	return edges

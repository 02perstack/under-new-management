extends RefCounted
## #1945: what can be measured about a room that people notice, and the one sentence each measure is worth. Windows,
## machines working close by, free floor, the walk to the break room and chosen finishes are counted on the floor as it
## is. Nothing here is stored or changes the shift, and nothing is about a person: whoever stands in the room says it.
## The limits are choices of the game, not standards.

const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const Placement=preload("res://game/sim/site_placement.gd")

const TILES_PER_WINDOW=6   # one window for so many tiles counts as bright
const NEAR=2               # a machine so many tiles outside the room is still heard in it
const LOUD_AT=2            # so many working machines make a work room loud; one does in any other room
const TIGHT_PERCENT=35
const ROOMY_PERCENT=75
const ROOMY_TILES=6        # a smaller room is never called roomy
const LONG_WALK=16
const SHORT_WALK=6

## Measure and whether it is liked -> [the sentence, where it comes from, what the builder can do]. The cause takes the
## numbers of remarks() in that order.
const SAID={
	"light:miss":["I never see daylight in here.","Windows to the outside: %d, for %d tiles.","Daylight comes only through an outer wall: put a window there (Build, Draw room, Window in a wall) or move the room to one."],
	"light:like":["It is nice and bright in here.","Windows to the outside: %d, for %d tiles.",""],
	"noise:miss":["It is hard to hear each other in here.","Machines at work in this room or up to %d tiles from it: %d.","Move a machine away, or use the room for something else."],
	"noise:like":["It is lovely and quiet in here.","Machines in this room or up to %d tiles from it: %d.",""],
	"space:miss":["There is hardly room to turn around in here.","Free floor in this room: %d of %d tiles.","Pull a wall out or move something."],
	"space:like":["There is room to move in here.","Free floor in this room: %d of %d tiles.",""],
	"walk:miss":["It is a long way to the break room.","Steps from here to the break room: %d. A long walk starts at %d.","Put a break room closer, or a door on the way."],
	"walk:like":["The break room is just around the corner.","Steps from here to the break room: %d. A short walk is up to %d.",""],
	"look:like":["I like how it looks in here.","The floor or the walls of this room have a finish of their own.",""]}


## The counts of a room: windows to the outside, tiles, free tiles, machines heard and at work, steps to the break room (-1: no way or none).
static func measure(model, room: Dictionary) -> Dictionary:
	var tiles: Dictionary={}
	for cell in PlannerRooms.cells(room): if model.floor_has(cell): tiles[cell]=true
	var taken: Dictionary=Placement.obstacles(model.s)
	var heard: int=0
	var working: int=0
	for index in model.s.stations.size():
		var cells: Array=model.station_cells(model.s.stations[index])
		for cell in cells: taken[cell]=true
		if not cells.any(func(cell): return tiles.keys().any(func(tile): return absi(tile.x-cell.x)<=NEAR and absi(tile.y-cell.y)<=NEAR)): continue
		heard+=1
		if model.station_activity(index)=="Working": working+=1
	var free: Array=tiles.keys().filter(func(cell): return not taken.has(cell))
	return {"tiles":tiles.size(),"windows":PlannerRooms.daylight(model,tiles),"free":free.size(),"heard":heard,"working":working,"walk":steps_to_break(model,room,free)}


static func steps_to_break(model, room: Dictionary, free: Array) -> int:
	if room.get("purpose","work")=="break" or free.is_empty(): return -1
	var nearest: int=-1
	for other in model.s.get("site",{}).get("rooms",[]):
		if other.get("purpose","work")!="break" or other.get("closed",false): continue
		var seats: Array=PlannerRooms.cells(other).filter(func(cell): return model.floor_has(cell) and not model.blocked(cell))
		if seats.is_empty(): continue
		var steps: int=Placement.walk_steps(model,free[free.size()/2],seats[seats.size()/2])
		if steps>=0 and (nearest<0 or steps<nearest): nearest=steps
	return nearest


## What people in the room have to say now: [{"id", "like", "values"}], what they miss first. Nothing for a closed room.
static func remarks(model, room: Dictionary) -> Array:
	if room.is_empty() or room.get("closed",false): return []
	var m: Dictionary=measure(model,room)
	if m.tiles==0: return []
	var share: int=m.free*100/m.tiles
	var found: Array=[]
	var say:=func(id: String, values: Array): found.append({"id":id,"like":id.ends_with("like"),"values":values})
	if m.windows==0: say.call("light:miss",[0,m.tiles])
	if m.working>=(LOUD_AT if room.get("purpose","work")=="work" else 1): say.call("noise:miss",[NEAR,m.working])
	if share<TIGHT_PERCENT: say.call("space:miss",[m.free,m.tiles])
	if m.walk>=LONG_WALK: say.call("walk:miss",[m.walk,LONG_WALK])
	if room.has("look"): say.call("look:like",[])
	if m.windows*TILES_PER_WINDOW>=m.tiles: say.call("light:like",[m.windows,m.tiles])
	if m.heard==0: say.call("noise:like",[NEAR,0])
	if share>=ROOMY_PERCENT and m.tiles>=ROOMY_TILES: say.call("space:like",[m.free,m.tiles])
	if m.walk>=0 and m.walk<=SHORT_WALK: say.call("walk:like",[m.walk,SHORT_WALK])
	return found

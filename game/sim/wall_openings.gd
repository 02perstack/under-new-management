extends RefCounted
## #1935: doors and windows that a builder puts into a wall that stands. A door of a room is a record in `room.doors`
## and a window one in `room.windows`, both [x, y, side]; a room without a door record keeps its one automatic door,
## which is written down as soon as another is added. A door in a wall section is a tile in the item's `doors`; a window
## in an outer wall or a wall section is a record in `site.windows`. Walking routes follow at once, and every step goes
## into the site history, so undo takes it back.
## A wall is pointed at by a floor tile beside it and a rotation: below, left, above or right of the tile.

const Placement=preload("res://game/sim/site_placement.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const L=preload("res://game/ui/localization.gd")

const KINDS={"door":{"name":"Door in a wall","closed":"Door walled up","price":200},"window":{"name":"Window in a wall","closed":"Window walled up","price":150}}
const CLOSE_COST=50


static func side_name(side: Vector2i) -> String: return PlannerRooms.DOOR_DIRECTIONS.find_key(side)

static func entry(cell: Vector2i, side: Vector2i) -> Array: return [cell.x,cell.y,side_name(side)]

static func at(records: Array, cell: Vector2i, side: Vector2i) -> int:
	return records.find_custom(func(record): return Vector2i(int(record[0]),int(record[1]))==cell and str(record[2])==side_name(side))


## The wall on one side of a tile, or {}: {"rooms": [[room, cell, side]]}, {"section": item, "tile": cell} or {"outer": true}.
## A section that stands against a room has "rooms" too, so that one door goes through both walls.
static func wall_at(model, cell: Vector2i, side: Vector2i) -> Dictionary:
	if not model.floor_has(cell): return {}
	var outside: Vector2i=cell+side
	var wall: Dictionary={}
	for item in Placement.items(model.s):
		if str(item.effect)=="wall" and outside in Placement.item_cells(item): wall={"section":item,"tile":outside}
	if wall.is_empty() and not model.floor_has(outside): return {} if cell in [model.receiving_cell(),model.dispatch_cell()] else {"outer":true}
	var rooms: Array=[]
	var crossed: Array=[cell*2+side]+([outside*2+side] if wall.has("section") else [])
	for room in model.s.get("site",{}).get("rooms",[]):
		for edge in PlannerRooms.room_edges(model,room):
			if edge[0]*2+edge[1] in crossed: rooms.append([room,edge[0],edge[1]])
	return wall if rooms.is_empty() else wall.merged({"rooms":rooms})


## The first rotation from `rotation` on with a wall beside the tile, or `rotation` itself when there is none.
static func turn_to_wall(model, cell: Vector2i, rotation: int) -> int:
	for step in 4:
		if not wall_at(model,cell,Placement.SERVICE[(rotation+step)%4]).is_empty(): return (rotation+step)%4
	return rotation


## The doors a room has now, its automatic one included.
static func doors_of(model, room: Dictionary) -> Array:
	if not room.get("doors",[]).is_empty(): return room.doors.duplicate(true)
	return PlannerRooms.room_edges(model,room).filter(func(edge): return edge[2]).map(func(edge): return entry(edge[0],edge[1]))


static func has_door(model, wall: Dictionary) -> bool:
	if wall.has("section") and not in_section(wall): return false
	return not wall.has("outer") and not wall.is_empty() and wall.get("rooms",[]).all(func(part): return at(doors_of(model,part[0]),part[1],part[2])>=0)


static func in_section(wall: Dictionary) -> bool: return wall.has("section") and wall.tile in Placement.section_doors(wall.section)


## Where the window of this wall is kept: [[records, cell, side]], the same opening seen from each side.
static func window_homes(model, wall: Dictionary, cell: Vector2i, side: Vector2i) -> Array:
	if wall.has("rooms") and not wall.has("section"): return wall.rooms.map(func(part): return [part[0].get("windows",[]),part[1],part[2]])
	return [[model.s.get("site",{}).get("windows",[]),cell,side]]


static func has_window(model, wall: Dictionary, cell: Vector2i, side: Vector2i) -> bool:
	return window_homes(model,wall,cell,side).any(func(home): return at(home[0],home[1],home[2])>=0)


## What a click would do: {"error", "closes", "cost", "warning"}. A door that is taken away always has a warning.
static func offer(model, kind: String, cell: Vector2i, rotation: int) -> Dictionary:
	var result: Dictionary={"error":"","closes":false,"cost":int(KINDS[kind].price),"warning":""}
	var side: Vector2i=Placement.SERVICE[posmod(rotation,4)]
	var wall: Dictionary=wall_at(model,cell,side)
	if model.shift_ended(): result.error=L.t(model.layout_closed())
	elif wall.is_empty(): result.error=L.t("Choose a floor tile beside a wall.")
	elif wall.get("rooms",[]).any(func(part): return model.s.get("room_works",[]).any(func(work): return str(work.room)==str(part[0].name))): result.error=L.t("The room is under works; wait for them to finish.")
	elif kind=="window":
		if has_door(model,wall) or in_section(wall): result.error=L.t("There is a door in that wall.")
		else: result.closes=has_window(model,wall,cell,side)
	elif wall.has("outer"): result.error=L.t("A door in an outer wall is a dock door. Choose one under Docks, yard & walls.")
	else:
		result.closes=has_door(model,wall)
		var beyond: Vector2i=cell+side*(2 if wall.has("section") else 1)
		if result.closes: closing(model,wall,cell,rotation,result)
		elif [cell,beyond].any(func(tile): return model.blocked(tile) or Placement.obstacles(model.s).has(tile)): result.error=L.t("Something stands in that doorway. Keep the tiles on both sides clear.")
		elif wall.get("rooms",[]).any(func(part): return doors_of(model,part[0]).size()>=64): result.error=L.t("That room has all the doors it can have.")
	if result.closes: result.cost=CLOSE_COST
	if result.error.is_empty() and model.s.cash<result.cost: result.error=L.t("Insufficient cash for this change. Wait for customer payments or choose a cheaper option.")
	return result


## Fills in the warning before a door is walled up, or why it has to stay. Tried on a copy, so nothing has changed yet.
static func closing(model, wall: Dictionary, cell: Vector2i, rotation: int, result: Dictionary) -> void:
	for part in wall.get("rooms",[]):
		if doors_of(model,part[0]).size()<2:
			result.error=L.f("This is the only way out of %s. Put in another door first.",L.site_name(str(part[0].name)))
			return
	var sample=model.copy_model()
	change(sample,"door",wall_at(sample,cell,Placement.SERVICE[posmod(rotation,4)]),cell,Placement.SERVICE[posmod(rotation,4)],true)
	var longer: String=Placement.detour(Placement.walks(model),Placement.walks(sample))
	var sealed: String=Placement.sealed(model,sample)
	if not sealed.is_empty():
		result.error=L.t("People need this way out.")+" "+sealed
		return
	var inside: int=0
	for part in wall.get("rooms",[]):
		var own: Array=PlannerRooms.cells(part[0])
		inside+=model.s.workers.filter(func(worker): return not worker.has("departed") and model.cell_vec(worker.cell) in own).size()
	result.warning=L.t("This is a way out.")
	if inside>0: result.warning+=" "+L.f("People inside now: %d.",inside)
	if not longer.is_empty(): result.warning+=" "+longer


## Writes the opening, or takes it away, without price or checks.
static func change(model, kind: String, wall: Dictionary, cell: Vector2i, side: Vector2i, closes: bool) -> void:
	if kind=="window":
		if not wall.has("section") and wall.has("rooms"):
			for part in wall.rooms: set_record(part[0],"windows",part[1],part[2],not closes)
		else:
			Placement.ensure_site(model)
			set_record(model.s.site,"windows",cell,side,not closes)
		return
	if wall.has("section"):
		Placement.unapply(model,wall.section)
		var doors: Array=Placement.section_doors(wall.section)
		if closes: doors.erase(wall.tile)
		elif wall.tile not in doors: doors.append(wall.tile)
		if doors.is_empty(): wall.section.erase("doors")
		else: wall.section.doors=doors.map(func(tile): return [tile.x,tile.y])
		Placement.apply(model,wall.section)
	for part in wall.get("rooms",[]):
		part[0].doors=doors_of(model,part[0])
		set_record(part[0],"doors",part[1],part[2],not closes)
		if not closes: set_record(part[0],"windows",part[1],part[2],false)


static func set_record(owner: Dictionary, key: String, cell: Vector2i, side: Vector2i, present: bool) -> void:
	var records: Array=owner.get(key,[])
	var index: int=at(records,cell,side)
	if present and index<0: records.append(entry(cell,side))
	elif not present and index>=0: records.remove_at(index)
	if records.is_empty(): owner.erase(key)
	else: owner[key]=records


## Puts the opening in, or takes the one that is there away. Placement.succeeded() tells whether anything changed.
static func place(model, kind: String, cell: Vector2i, rotation: int) -> String:
	model.set_meta("site_done",false)
	var found: Dictionary=offer(model,kind,cell,rotation)
	if not found.error.is_empty(): return found.error
	var before: Dictionary=Placement.snapshot(model.s)
	var side: Vector2i=Placement.SERVICE[posmod(rotation,4)]
	change(model,kind,wall_at(model,cell,side),cell,side,found.closes)
	Placement.refresh(model)
	if PlannerRooms.parse(model.s.site).has("error"):
		Placement.restore(model,before)
		return L.t("That room does not fit the site plan.")
	model.spend(found.cost,"site_items")
	if model.s.get("friday",false): model.s.interventions+=found.cost
	model.replan_travel()
	Placement.record(model,before,found.cost,str(KINDS[kind].closed if found.closes else KINDS[kind].name))
	var said: String={"door":"Put a door in a wall ($%d).","window":"Put a window in a wall ($%d)."}[kind]
	if found.closes: said={"door":"Walled up a door ($%d).","window":"Walled up a window ($%d)."}[kind]
	model.log_event(said % found.cost)
	model.set_meta("site_done",true)
	return L.f(said.replace("$%d","%s"),L.money(found.cost))

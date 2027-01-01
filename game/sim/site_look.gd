extends RefCounted
## #1940: the look a builder gives a place: a floor and a wall colour for each room, kept in `room.look`, and one company
## colour for signs, vehicles and clothing, kept in `site.look`. It is free and changes nothing but the look. Each choice
## is a step in the site history, so undo of what was built before it still works.

const Placement=preload("res://game/sim/site_placement.gd")
const Company=preload("res://game/sim/company.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")


## `part` is "floor" or "wall"; "" gives the room back the look of its kind. Returns whether the room has it now.
static func set_room(model, room: Dictionary, part: String, id: String) -> bool:
	if not PlannerRooms.FINISHES.has(part) or not id.is_empty() and not PlannerRooms.FINISHES[part].has(id): return false
	if str(room.get("look",{}).get(part,""))==id: return true
	var before: Dictionary=Placement.snapshot(model.s)
	var look: Dictionary=room.get("look",{})
	if id.is_empty(): look.erase(part)
	else: look[part]=id
	if look.is_empty(): room.erase("look")
	else: room.look=look
	Placement.record(model,before,0,"Look of a room")
	return true


static func colour_index(state: Dictionary) -> int: return int(state.site.look.colour) if Company.chosen(state) else -1


## -1 takes the choice back.
static func set_colour(model, index: int) -> bool:
	if index< -1 or index>=Company.SIGNS.size(): return false
	if colour_index(model.s)==index: return true
	var before: Dictionary=Placement.snapshot(model.s)
	Placement.ensure_site(model)
	if index<0: model.s.site.erase("look")
	else: model.s.site.look={"colour":index}
	Placement.record(model,before,0,"Company colour")
	return true

extends RefCounted
## #1943: what was just bought arrives in steps: a machine in a crate that opens, the walls of a room from a line to full
## height. It is a picture only: the purchase counts at once, as its price says, and nothing of it is in a save.
## Any press ends it, and with reduced motion everything stands at once. Works that take minutes are room_works.gd's.

const Works=preload("res://game/sim/room_works.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const SiteMarket=preload("res://game/sim/site_market.gd")
const STEP_MS=600

var main
## What stood at the last look: the site of which game, how many machines, the names of the rooms, and the steps to redo.
var known: Dictionary={}
## What is arriving: [kind, tile] of a machine or the name of a room -> when it was bought, in ms.
var arrivals: Dictionary={}


func _init(host) -> void:
	main=host


## After every change of the floor: what was bought since. A purchase puts a machine at the end of the list, so one that
## was moved has not arrived. What an undo brings back, another game, save or site simply stands there.
func notice() -> void:
	var model=main.model
	var now: Dictionary={"place":[model.get_instance_id(),SiteMarket.current(model.s)],"machines":model.s.stations.size(),
		"rooms":model.s.get("site",{}).get("rooms",[]).map(func(room): return str(room.name)),"undone":model.layout_redo.size()+Placement.redo_stack(model).size()}
	if known.get("place")!=now.place: arrivals.clear()
	elif now.undone<=known.undone and not main.reduced_motion:
		for station in model.s.stations.slice(known.machines): arrivals[key_of(station)]=Time.get_ticks_msec()
		if now.rooms.size()>known.rooms.size(): # a renovated room has a new name only
			for name in now.rooms: if name not in known.rooms: arrivals[name]=Time.get_ticks_msec()
	known=now


static func key_of(station: Dictionary) -> Array: return [int(station.kind),int(station.cell[0]),int(station.cell[1])]


## 0 and 1 are on the way, 2 stands.
func step(key) -> int:
	return clampi((Time.get_ticks_msec()-int(arrivals[key]))/STEP_MS,0,2) if arrivals.has(key) else 2


func station_step(station: Dictionary) -> int: return step(key_of(station)) if not arrivals.is_empty() else 2


func skip() -> void:
	arrivals.clear()
	watch()


## Each frame: lets go of what has arrived and tells the walls how high they stand.
func watch() -> void:
	# The press that bought it is over by then.
	if Input.is_anything_pressed() and arrivals.values().any(func(at): return Time.get_ticks_msec()-int(at)>STEP_MS/2): arrivals.clear()
	for key in arrivals.keys(): if step(key)==2: arrivals.erase(key)
	var rising: Dictionary={}
	for key in arrivals: if key is String: rising[key]=Works.RISE[step(key)]
	main.model.set_meta("rising",rising)
	main.model.set_meta("still_works",main.reduced_motion)


## What of it is on the picture now, for the layers that draw only when something changed.
func picture() -> Array: return arrivals.keys().map(func(key): return [key,step(key)])

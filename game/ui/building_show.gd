extends RefCounted
## #1943: what was just bought arrives in steps: a machine in a crate that opens, the walls of a room from a line to full
## height. It is a picture only: the purchase counts at once, as its price says, and nothing of it is in a save.
## Any press ends it, and with reduced motion everything stands at once. Works that take minutes are room_works.gd's.

const Works=preload("res://game/sim/room_works.gd")
const STEP_MS=600

var main
var known: Dictionary={}
var known_model: int=0
## What is arriving: [kind, tile] of a machine or the name of a room -> when it was bought, in ms.
var arrivals: Dictionary={}


func _init(host) -> void:
	main=host


## After every change of the floor: what stands now and did not before. Another game or save simply stands there.
func notice() -> void:
	var now: Dictionary={}
	for station in main.model.s.stations: now[key_of(station)]=true
	var rooms: Array=main.model.s.get("site",{}).get("rooms",[]).map(func(room): return str(room.name))
	var more: bool=rooms.size()>known.keys().filter(func(key): return key is String).size() # a renovated room has a new name only
	for name in rooms: now[name]=true
	if known_model==main.model.get_instance_id() and not main.reduced_motion:
		for key in now:
			if not known.has(key) and (key is Array or more): arrivals[key]=Time.get_ticks_msec()
	known=now
	known_model=main.model.get_instance_id()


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

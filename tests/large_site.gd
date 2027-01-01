extends RefCounted
## #1695: a test site ten times the largest sample: ten halls of the mature workshop side by side, 500 people and
## 220 stations on 120 x 48 tiles. It is invented and exists only in memory: the game itself still refuses more than
## 50 people, 24 x 24 tiles, 16 rooms and 8 racks (docs/PERFORMANCE.md).
const Scenario=preload("res://game/sim/scenario_io.gd")
const PATH="res://Training/mature-workshop.json"
const HALL=24
const ACROSS=5
const DOWN=2

static func workshop(): return Scenario.parse(FileAccess.get_file_as_string(PATH)).model

static func build():
	var model=workshop()
	var s: Dictionary=model.s
	var halls: int=ACROSS*DOWN
	var hall: Dictionary={"workers":s.workers,"stations":s.stations,"jobs":s.jobs,"rooms":s.site.rooms}
	for list in ["workers","stations","jobs"]: s[list]=[]
	s.site.rooms=[]
	for index in halls:
		var corner:=Vector2i(index%ACROSS,index/ACROSS)*HALL
		for person in hall.workers:
			var copy: Dictionary=person.duplicate(true)
			if index>0: copy.name="%s %d" % [person.name,index+1]
			for spot in ["cell","previous"]: copy[spot]=moved(person[spot],corner)
			s.workers.append(copy)
		for machine in hall.stations:
			var copy: Dictionary=machine.duplicate(true)
			copy.cell=moved(machine.cell,corner)
			s.stations.append(copy)
		for order in hall.jobs:
			var copy: Dictionary=order.duplicate(true)
			copy.id=s.jobs.size()
			s.jobs.append(copy)
		for room in hall.rooms:
			# The room list holds 16: every hall keeps its fabrication hall, and six keep their break room.
			if room.name!="Fabrication hall" and (room.name!="Break room" or index>=6): continue
			var copy: Dictionary=room.duplicate(true)
			copy.name="%s %d" % [room.name,index+1]
			copy.bounds=moved(room.bounds.slice(0,2),corner)+room.bounds.slice(2)
			for door in copy.get("doors",[]):
				door[0]+=corner.x
				door[1]+=corner.y
			s.site.rooms.append(copy)
	s.site.width=HALL*ACROSS
	s.site.height=HALL*DOWN
	s.site.dispatch=[HALL*ACROSS-1,12]
	s.cap*=halls
	var warehouse: Dictionary=s.supply.warehouse
	warehouse.intake_capacity*=halls
	for rack in warehouse.locations: rack.capacity*=halls
	for lot in s.supply.lots: for amount in ["received","remaining","value_cents"]: lot[amount]*=halls
	for list in [s.supply.stock,s.supply.received]: for kind in list.size(): list[kind]*=halls
	return model

static func moved(cell: Array, by: Vector2i) -> Array: return [int(cell[0])+by.x,int(cell[1])+by.y]

## One number for a whole state, so two runs can be compared.
static func digest(model) -> String: return JSON.stringify(model.s,"",false,true).sha256_text()

extends RefCounted
## #1740 #1749: what one tested shift asks of each person, tile by tile, and what they would say about it. Every kind counts
## minutes, so that places can be compared: a minute out of everybody's sight, a step past a corner that somebody else comes
## round, a minute at a machine whose far side is out of reach, and a step walked.
## Draft, not reviewed: a comparison aid in this game, not an ergonomic or safety assessment.
const Scenario=preload("res://game/sim/scenario_io.gd")
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const L=preload("res://game/ui/localization.gd")
const KINDS=["alone","blind","reach","walk"]
const LABELS={"alone":"Out of sight","blind":"Blind corner","reach":"Long reach","walk":"Walking"}
## The height people see from; a machine that is lower does not hide anybody.
const EYE_M=1.65
## A machine is within reach when its far side is on the next tile.
const REACH=1

## {"people":[{"name","places":{cell:{alone,blind,reach,walk,work}},"totals"}], "machines":{cell where people stand: {"name","far"}}, "tall":{cell:true}}
## `result` comes from LayoutTest.run and still has its frames.
static func study(result: Dictionary) -> Dictionary:
	var model=Scenario.parse(result.plan).model
	var tall: Dictionary={}
	for y in model.site_height(): for x in model.site_width(): if not model.floor_has(Vector2i(x,y)): tall[Vector2i(x,y)]=true
	var machines: Dictionary={}
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		var stand: Vector2i=model.service_cell(index)
		var cells: Array=model.station_cells(station)
		if hides(station): for cell in cells: tall[cell]=true
		machines[stand]={"name":model.station_name(station),"far":cells.map(func(cell): return maxi(absi(cell.x-stand.x),absi(cell.y-stand.y))).max()}
	var visitors: Dictionary={} # tile -> {person: true}
	for frame in result.frames: for person in result.crew: visitors.get_or_add(Vector2i(frame.crew[person][0]),{})[person]=true
	var seen: Dictionary={} # [from, to, strict] -> whether one sees the other
	var sees=func(from: Vector2i, to: Vector2i, strict: bool) -> bool:
		var key: Array=[from,to,strict]
		if not seen.has(key): seen[key]=clear(tall,from,to,strict)
		return seen[key]
	var people: Array=[]
	for person in result.crew:
		var places: Dictionary={}
		for index in range(1,result.frames.size()):
			var now: Array=result.frames[index].crew[person]
			var cell=Vector2i(now[0])
			var was=Vector2i(result.frames[index-1].crew[person][0])
			if now[2] or (now[1]=="Available" and cell==was): continue
			var place: Dictionary=places.get_or_add(cell,{"alone":0,"blind":0,"reach":0,"walk":0,"work":0})
			if cell!=was:
				place.walk+=1
				var corner: bool=[Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT].any(func(side):
					return cell+side!=was and visitors.get(cell+side,{}).keys().any(func(other): return other!=person) and not sees.call(was,cell+side,true))
				if corner: place.blind+=1
			elif now[1]=="Processing":
				place.work+=1
				if machines.has(cell) and machines[cell].far>REACH: place.reach+=1
			if not range(result.crew).any(func(other): return other!=person and not result.frames[index].crew[other][2] and sees.call(cell,Vector2i(result.frames[index].crew[other][0]),false)): place.alone+=1
		people.append({"name":result.people[person],"places":places,"totals":totals(places)})
	return {"people":people,"machines":machines,"tall":tall}

static func hides(station: Dictionary) -> bool:
	var name: String=str(station.get("name",Catalogue.stage_column("machine")[int(station.kind)]))
	for machine in Catalogue.machines(): if str(machine.name)==name: return float(machine.size_m[2])>=EYE_M
	return true

## Whether nothing tall stands on the straight line between two tiles. `strict` counts a corner that the line only touches.
static func clear(tall: Dictionary, from: Vector2i, to: Vector2i, strict: bool) -> bool:
	var way: Vector2i=to-from
	var reach: float=(absi(way.x)+absi(way.y))*0.5
	for y in range(mini(from.y,to.y),maxi(from.y,to.y)+1):
		for x in range(mini(from.x,to.x),maxi(from.x,to.x)+1):
			var cell=Vector2i(x,y)
			if cell==from or cell==to or not tall.has(cell): continue
			var off: float=absf(way.x*(y-from.y)-way.y*(x-from.x))
			if off<reach or (strict and off==reach): return false
	return true

static func score(place: Dictionary) -> int:
	return KINDS.reduce(func(sum,kind): return sum+int(place[kind]),0)

static func totals(places: Dictionary) -> Dictionary:
	var sum: Dictionary={}
	for kind in KINDS+["work"]: sum[kind]=places.values().reduce(func(count,place): return count+place[kind],0)
	return sum

## Everybody's places on one plan.
static func together(people: Array) -> Dictionary:
	var places: Dictionary={}
	for person in people:
		for cell in person.places:
			var place: Dictionary=places.get_or_add(cell,{"alone":0,"blind":0,"reach":0,"walk":0,"work":0})
			for kind in place: place[kind]+=person.places[cell][kind]
	return places

## The worst places, the hardest first. A tile beside one already named is part of the same place.
static func worst(places: Dictionary, count: int=3) -> Array:
	var order: Array=places.keys().filter(func(cell): return score(places[cell])>0)
	order.sort_custom(func(a,b): return score(places[a])>score(places[b]) or (score(places[a])==score(places[b]) and [a.y,a.x]<[b.y,b.x]))
	var found: Array=[]
	for cell in order:
		if found.size()==count: break
		if found.all(func(other): return maxi(absi(cell.x-other.x),absi(cell.y-other.y))>1): found.append(cell)
	return found

## What makes a place the hardest; at the same count the first of KINDS.
static func main_kind(place: Dictionary) -> String:
	return KINDS.reduce(func(best,kind): return kind if place[kind]>place[best] else best)

static func place_name(study_of: Dictionary, cell: Vector2i) -> String:
	if study_of.machines.has(cell): return L.f("At %s (%d, %d)",[LayoutTest.shown_name(study_of.machines[cell].name),cell.x,cell.y])
	return L.f("Tile (%d, %d)",[cell.x,cell.y])

## Why a place is hard, one line for each reason.
static func reasons(study_of: Dictionary, cell: Vector2i, place: Dictionary) -> Array:
	var lines: Array=[]
	if place.alone>0: lines.append(L.f("Out of sight of everybody: %d minutes.",[place.alone]))
	if place.blind>0: lines.append(L.f("Blind corner, where somebody else comes round: %d steps.",[place.blind]))
	if place.reach>0: lines.append(L.f("Long reach, the far side is %d tiles away: %d minutes.",[study_of.machines[cell].far,place.reach]))
	if place.walk>0: lines.append(L.f("Walking: %d steps.",[place.walk]))
	return lines

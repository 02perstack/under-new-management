extends RefCounted
## #341: a worker with nothing assigned does routine workshop duties instead of standing still: cleaning
## around a machine, calibrating a machine of a process they are qualified for, tidying the stores and,
## where a break room is close by, a short informal break there.
##
## A duty is ambient and cannot change results. The worker keeps the task "Available" and their model cell,
## so every assignment, route and walk is measured from where they would be without duties. The duty has
## its own area position (`at`), which steps out to a nearby spot, stays while the duty is done and steps
## back; the floor draws the worker there. It reserves no machine, holds no aisle slot, spends no cash,
## leaves fatigue alone and adds nothing to the travel stat. When real work arrives the duty ends and the
## figure glides back to the model cell. Choices depend on model state alone, so Plan and Ghost stay in step.
##
## worker.duty: {kind, until, count, at?, from?, route?, station?}. kind "" means standing by. The record is
## saved, so it holds only what differs from the post: no `at` at the post, no `from` or `route` when still.

const Units=preload("res://game/sim/units.gd")

const KINDS=["Cleaning","Calibrating","Tidying stores","Informal break"]
const MINUTES={"Cleaning":12,"Calibrating":10,"Tidying stores":8,"Informal break":15}
## A newly idle worker waits this long before starting a duty, and stands by this long between duties.
const SETTLE_MINUTES=3
## Duties stay close to the worker's post, so the glide back is short when work arrives.
const REACH=5
const BREAK_REACH=8
## Tasks that set their own walking route; the others never use worker.path while the worker holds no job.
const ROUTED_TASKS=["To purchasing office","To break room","Break room"]

## Called at the start of each worker's minute: ends the duty of a worker who has left "Available" or the floor.
static func release(model, worker: Dictionary, index: int, area: Dictionary) -> void:
	if worker.has("duty") and (worker.job>=0 or worker.task!="Available" or not model.within_worker_calendar(worker)):
		drop(worker)
		claim(area,worker,index)

## Ends a duty; the area glides the figure from the duty spot back to the model cell over one minute.
static func drop(worker: Dictionary) -> void:
	var duty: Dictionary=worker.duty
	worker.erase("duty")
	if duty.has("at") and duty.at!=worker.cell: worker.previous=duty.at.duplicate()

## Called for a worker with no job who is present, not training and not on an office or break-room trip. `area` is the route
## context of this minute (Simulation.path_context) with its `room_tiles`; what the duties read about the floor is kept in it.
static func advance(model, worker: Dictionary, index: int, area: Dictionary) -> void:
	take_turn(model,worker,index,area)
	claim(area,worker,index)

static func take_turn(model, worker: Dictionary, index: int, area: Dictionary) -> void:
	if not idle(model,worker):
		if worker.has("duty"): drop(worker)
		return
	var minute: int=int(model.s.minute)
	var home: Array=worker.cell
	if not worker.has("duty"):
		worker.duty={"kind":"","until":minute+SETTLE_MINUTES,"count":0}
		return
	var duty: Dictionary=worker.duty
	duty.erase("from")
	var at: Array=duty.get("at",home)
	if duty.has("route"):
		var next: Vector2i=model.cell_vec(duty.route.front())
		if not open(model,next,area): duty.erase("route")
		else:
			duty.from=at.duplicate()
			duty.at=duty.route.pop_front()
			if duty.route.is_empty(): duty.erase("route")
		return
	if at==home: duty.erase("at")
	# Someone took the machine for real work: step aside.
	if duty.has("station") and (int(duty.station)>=model.s.stations.size() or model.s.stations[int(duty.station)].busy>=0): duty.until=minute
	if minute<int(duty.until): return
	if at!=home:
		# Back to the post before the next duty.
		duty.kind=""
		duty.erase("station")
		var back: Array=steps(model,model.cell_vec(at),model.cell_vec(home),REACH*2,area)
		duty.until=minute+back.size()+SETTLE_MINUTES
		if back.is_empty(): duty.erase("at")
		else: duty.route=back
		return
	choose(model,worker,index,int(duty.count)+1,area)

## The caller (advance_crew) has already skipped workers off their calendar, training or in practice.
static func idle(model, worker: Dictionary) -> bool:
	return worker.job<0 and worker.task=="Available" and worker.get("break_until",0)<=model.s.minute \
		and worker.get("trial_absence_until",0)<=model.s.minute and worker.get("practice_learner",-1)<0 \
		and not model.worker_incident_active(worker) and not model.routed_worker_reserved(worker)

## Tries each kind in a rotation that differs per worker, so a crew spreads over different duties.
static func choose(model, worker: Dictionary, index: int, count: int, area: Dictionary) -> void:
	var minute: int=int(model.s.minute)
	var duty: Dictionary=worker.duty
	var start: Vector2i=model.cell_vec(worker.cell)
	survey(model,area)
	unclaim(area,index) # the others' spots count, not this worker's own
	for attempt in KINDS.size():
		var kind: String=KINDS[(index+count+attempt)%KINDS.size()]
		var target: Dictionary=target_for(model,worker,index,count,kind,area)
		if target.is_empty(): continue
		var cell: Vector2i=target.cell
		var route: Array=steps(model,start,cell,BREAK_REACH if kind=="Informal break" else REACH,area)
		if (route.is_empty() and cell!=start) or (not route.is_empty() and model.cell_vec(route.back())!=cell): continue
		duty.kind=kind
		duty.until=minute+route.size()+int(MINUTES[kind])
		duty.count=count
		if not route.is_empty(): duty.route=route
		if target.has("station"): duty.station=target.station
		else: duty.erase("station")
		return
	duty.kind=""
	duty.until=minute+SETTLE_MINUTES
	duty.count=count

## {cell, station?} for one kind of duty, or {} when this worker has nowhere close to do it.
static func target_for(model, worker: Dictionary, index: int, count: int, kind: String, area: Dictionary) -> Dictionary:
	var start: Vector2i=model.cell_vec(worker.cell)
	var taken: Dictionary=area.taken
	match kind:
		"Cleaning","Calibrating":
			var options: Array=[]
			for offset in NEAR:
				var cell: Vector2i=start+offset
				if not area.posts.has(cell) or taken.has(cell) or not open(model,cell,area): continue
				for si in area.posts[cell]:
					var station: Dictionary=model.s.stations[si]
					# Only a person qualified for the machine's process calibrates it.
					if kind=="Calibrating" and station.kind not in worker.skills: continue
					if model.station_open_for_work(station): options.append({"cell":cell,"station":si,"gap":absi(offset.x)+absi(offset.y)})
			if options.is_empty(): return {}
			options.sort_custom(func(a,b): return a.gap<b.gap if a.gap!=b.gap else a.station<b.station)
			return options[(index+count)%mini(3,options.size())]
		"Tidying stores":
			var store: Vector2i=model.receiving_cell()
			var gap: int=absi(store.x-start.x)+absi(store.y-start.y)
			if gap>REACH or taken.has(store) or not open(model,store,area): return {}
			return {"cell":store}
		"Informal break":
			for cell in area.break_tiles:
				if absi(cell.x-start.x)+absi(cell.y-start.y)<=BREAK_REACH and not taken.has(cell) and open(model,cell,area): return {"cell":cell}
	return {}

## A short walk of single tile steps toward a target, at most `limit` long; stops where it gets stuck.
## A greedy walk instead of a route search keeps the per-minute cost flat on large sites.
static func steps(model, start: Vector2i, target: Vector2i, limit: int, area: Dictionary) -> Array:
	var route: Array=[]
	var at: Vector2i=start
	while at!=target and route.size()<limit:
		var moved: bool=false
		var gap: Vector2i=target-at
		var options: Array=[Vector2i(signi(gap.x),0),Vector2i(0,signi(gap.y))]
		if absi(gap.y)>absi(gap.x): options.reverse()
		for step in options:
			if step==Vector2i.ZERO: continue
			var next: Vector2i=at+step
			if not open(model,next,area) or not area.boundaries.get(at+next,true) or not model.Zones.allows_step(area.directions,at,next): continue
			at=next
			route.append([at.x,at.y])
			moved=true
			break
		if not moved: break
	return route

## The tiles within REACH steps, so a duty looks at the machines close by and not at every machine of a large site.
static var NEAR: Array=near_tiles()
static func near_tiles() -> Array:
	var tiles: Array=[]
	for y in range(-REACH,REACH+1):
		for x in range(absi(y)-REACH,REACH+1-absi(y)): tiles.append(Vector2i(x,y))
	return tiles

## What the duty choices read about the floor, gathered at the first choice of a minute: no machine or room moves while
## the crew takes its turn. `taken` counts the duty spots per tile; claim() keeps it right as people take and leave them.
static func survey(model, area: Dictionary) -> void:
	if area.has("taken"): return
	area.taken={}
	area.spots={}
	for index in model.s.workers.size(): claim(area,model.s.workers[index],index)
	area.posts={}
	for index in model.s.stations.size(): area.posts.get_or_add(model.service_cell(index),[]).append(index)
	area.break_tiles=area.room_tiles.keys().filter(func(cell): return area.room_tiles[cell].get("purpose","work")=="break")

static func claim(area: Dictionary, worker: Dictionary, index: int) -> void:
	if not area.has("taken"): return
	unclaim(area,index)
	if str(worker.get("duty",{}).get("kind",""))=="": return
	var spot: Array=worker.duty.route.back() if worker.duty.has("route") else shown_cell(worker)
	var cell:=Vector2i(int(spot[0]),int(spot[1]))
	area.spots[index]=cell
	area.taken[cell]=int(area.taken.get(cell,0))+1

static func unclaim(area: Dictionary, index: int) -> void:
	if not area.spots.has(index): return
	var cell: Vector2i=area.spots[index]
	area.spots.erase(index)
	area.taken[cell]-=1
	if area.taken[cell]==0: area.taken.erase(cell)

static func open(model, cell: Vector2i, area: Dictionary) -> bool:
	return model.floor_has(cell) and not area.blocked.has(cell)

## The cell the floor draws a worker at: the duty spot while a duty lasts, else the model cell.
static func shown_cell(worker: Dictionary) -> Array:
	return worker.duty.get("at",worker.cell) if worker.has("duty") else worker.cell

## The cell the worker was drawn at a minute ago, for smooth area movement.
static func shown_previous(worker: Dictionary) -> Array:
	return worker.duty.get("from",shown_cell(worker)) if worker.has("duty") else worker.get("previous",worker.cell)

## True while the duty figure is stepping between spots.
static func walking(worker: Dictionary) -> bool:
	return worker.has("duty") and worker.duty.has("route")

## The area's word for what an idle worker is doing now, or "" when they are not on a duty.
static func label(worker: Dictionary) -> String:
	if worker.get("job",-1)>=0 or worker.get("task","")!="Available": return ""
	return str(worker.get("duty",{}).get("kind",""))

## True while the worker is at the duty's spot doing it (not walking there).
static func working(worker: Dictionary) -> bool:
	return not label(worker).is_empty() and not walking(worker) and str(worker.duty.kind)!="Informal break"

## Save check for a worker's duty record; `coordinate` is the save validator's cell check.
static func valid(worker: Dictionary, state: Dictionary, coordinate: Callable) -> bool:
	if not worker.has("duty"): return true
	var duty=worker.duty
	if not duty is Dictionary or str(duty.get("kind","?")) not in KINDS+[""]: return false
	if not Units.whole(duty.get("until"),0,2147483647) or not Units.whole(duty.get("count"),0,2147483647): return false
	if duty.has("station") and not Units.whole(duty.station,0,state.stations.size()-1): return false
	for key in ["at","from"]:
		if duty.has(key) and not coordinate.call(duty[key]): return false
	var route=duty.get("route",[])
	if duty.has("route") and (not route is Array or route.is_empty()): return false
	return route is Array and route.size()<=BREAK_REACH*2 and route.all(func(point): return coordinate.call(point))

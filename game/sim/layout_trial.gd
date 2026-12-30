extends RefCounted
## The site designer's "Test this layout": one shift of the drawn plan on a copy, with what a designer wants to know
## about it, and the plan that is kept between two visits. Nothing here touches the shift on the floor.
const Scenario=preload("res://game/sim/scenario_io.gd")
const Traffic=preload("res://game/sim/planner_traffic.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const L=preload("res://game/ui/localization.gd")
const KEPT="user://site_designer_plan.json"
## No test runs longer than this, however long the plan's shift is.
const LONGEST=480
## From this share of the test on, one machine sets the pace of the whole shop.
const PACE_SHARE=0.6
## What two versions are compared on: key, caption, whether more is better.
const MEASURES=[["on_time","Orders on time",true],["minutes","Last order out after",false],["steps","Steps walked",false],["cost","Price of the machines",false]]

static func run(plan: String) -> Dictionary:
	var parsed: Dictionary=Scenario.parse(plan)
	if parsed.has("error"): return {"error":parsed.error}
	var film: Dictionary={}
	var study: Dictionary=Traffic.analyze(parsed.model,LONGEST,film)
	var end=film.end
	# The test is over when the last order is out; what the crew does until closing time says nothing about the layout.
	var over: int=film.frames.find_custom(func(frame): return frame.out>=end.s.jobs.size())
	if over>=0: film.frames=film.frames.slice(0,over+1)
	var result={"plan":plan,"orders":end.s.jobs.size(),"out":int(film.frames.back().out),"on_time":int(study.on_time),"minutes":film.frames.size()-1,
		"steps":0,"cost":0,"crew":end.s.workers.size(),"frames":film.frames,"walked":{},"stations":[],
		"people":end.s.workers.map(func(worker): return str(worker.name)),"worth":0}
	for job in end.s.jobs:
		if job.status=="Delivered" and int(job.finished)<=int(job.due): result.worth+=int(job.price)
	for station in end.s.stations: result.cost+=price(station)
	for index in range(1,film.frames.size()):
		for person in result.crew:
			var cell=Vector2i(film.frames[index].crew[person][0])
			if cell==Vector2i(film.frames[index-1].crew[person][0]): continue
			result.steps+=1
			result.walked[cell]=int(result.walked.get(cell,0))+1
	for index in end.s.stations.size():
		result.stations.append({"name":end.station_name(end.s.stations[index]),"cell":end.service_cell(index),
			"busy":film.frames.filter(func(frame): return index in frame.busy).size()})
	result.finding=finding(result,end)
	return result

## A machine's name in the player's language; a name the player made up stays as it is.
static func shown_name(name: String) -> String:
	for machine in Catalogue.machines():
		if str(machine.name)==name: return L.machine_name(machine)
	return L.t(name)

## What a machine costs: its own catalogue price, or the usual price for its step.
static func price(station: Dictionary) -> int:
	for machine in Catalogue.machines():
		if str(machine.name)==str(station.get("name","")): return int(machine.cost)
	return int(Catalogue.stage_column("price")[int(station.get("kind",0))])

## The one thing most worth looking at: what kept an order in, the machine that set the pace, or the walking.
static func finding(result: Dictionary, end) -> Dictionary:
	if result.out<result.orders:
		for job in end.s.jobs:
			if job.status!="Delivered": return {"text":L.f("%s was not delivered before closing time. %s",[L.t(str(job.name)),L.dynamic(end.reason(job))]),"layer":"machines"}
	var slowest: int=0
	for index in result.stations.size():
		if result.stations[index].busy>result.stations[slowest].busy: slowest=index
	var station: Dictionary=result.stations[slowest]
	if station.busy>=result.minutes*PACE_SHARE:
		return {"text":L.f("%s was at work for %d of the %d minutes. Orders cannot leave faster than it works.",[shown_name(station.name),station.busy,result.minutes]),
			"layer":"machines","cell":station.cell}
	var busiest: Vector2i=busiest_tile(result.walked)
	return {"text":L.f("No machine was busy all the time. The crew spent %d minutes walking between them.",result.steps),"layer":"walking","cell":busiest}

static func busiest_tile(walked: Dictionary) -> Vector2i:
	var found=Vector2i(-1,-1)
	for cell in walked:
		if found.x<0 or walked[cell]>walked[found]: found=cell
	return found

## This version against an earlier one: a row per measure with its value, the change, and whether that is better (1), worse (-1) or the same.
static func compare(now: Dictionary, before: Dictionary) -> Array:
	return MEASURES.map(func(measure):
		var change: int=int(now[measure[0]])-int(before[measure[0]]) if not before.is_empty() else 0
		return {"key":measure[0],"caption":measure[1],"value":int(now[measure[0]]),"change":change,"better":signi(change)*(1 if measure[2] else -1)})

static func keep(plan: String, path: String=KEPT) -> void:
	if not Scenario.draft_problem(plan).is_empty(): return
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file!=null: file.store_string(plan)

## The plan as the designer left it, or "" when there is none that can still be opened.
static func kept(path: String=KEPT) -> String:
	if not FileAccess.file_exists(path): return ""
	var plan: String=FileAccess.get_file_as_string(path)
	return plan if Scenario.draft_problem(plan).is_empty() else ""

## Whether the shift on the floor is the kept plan being tried.
static func on_floor(model, path: String=KEPT) -> bool:
	if model==null or not model.s.has("workplace"): return false
	var plan: String=kept(path)
	return not plan.is_empty() and str(JSON.parse_string(plan).get("name",""))==str(model.s.workplace.get("name",""))

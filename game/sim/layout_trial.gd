extends RefCounted
## The site designer's "Test this layout": one shift of the drawn plan on a copy, with what a designer wants to know
## about it, and the plan that is kept between two visits. Nothing here touches the shift on the floor.
const Scenario=preload("res://game/sim/scenario_io.gd")
const Traffic=preload("res://game/sim/planner_traffic.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const L=preload("res://game/ui/localization.gd")
const KEPT="user://site_designer_plan.json"
const TYPED=".typed.txt"  ## Beside the kept plan: a text that is no plan yet, as it was typed.
const ASIDE="user://earlier_plans"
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

## A guess at the walking, quick enough to follow the mouse (#1904): the steps of one order from the entry through the
## three stages to the exit by the shortest ways, -1 when it cannot get there, and the machines nobody can walk to.
## shortcut: every order is taken through all three stages, use the routes of the orders when plans skip stages.
## `model` is the plan as it was last read, and `plan` that plan with something placed or moved.
static func outlook(model, plan: Dictionary) -> Dictionary:
	var kept: Dictionary=model.s
	model.s=kept.duplicate()
	model.s.links=plan.get("links",[])
	model.s.stations=plan.stations.map(func(item): return item.merged({"cell":[int(item.x),int(item.y)],"kind":int(item.kind),"rotation":int(item.get("rotation",0))},true))
	var ways: Dictionary=model.path_context()
	var entry: Vector2i=model.receiving_cell()
	var walked: Dictionary=steps_from(ways,{entry:0})
	var result: Dictionary={"cut":{}}
	var stages: Array=range(model.CORE_STAGES).map(func(_stage): return [])
	for index in model.s.stations.size():
		var work: Vector2i=model.service_cell(index)
		if not walked.has(work): result.cut[index]=shown_name(model.station_name(model.s.stations[index]))
		if int(model.s.stations[index].kind)<stages.size(): stages[int(model.s.stations[index].kind)].append(work)
	for places in stages:
		var next: Dictionary={}
		for work in places: if walked.has(work): next[work]=walked[work]
		walked=steps_from(ways,next)
	result.steps=walked.get(model.dispatch_cell(),-1)
	model.s=kept
	return result

## The fewest steps to every tile from these places, each with the steps already walked: {tile: steps}. It walks by the
## rules of simulation.gd search_from(), but once for all places instead of once for each.
static func steps_from(ways: Dictionary, places: Dictionary) -> Dictionary:
	var found: Dictionary={}
	var front: Array=[]
	var steps: int=places.values().min() if not places.is_empty() else 0
	var last: int=places.values().max() if not places.is_empty() else 0
	while not front.is_empty() or steps<=last:
		for place in places:
			if places[place]==steps and not found.has(place) and not ways.blocked.has(place):
				found[place]=steps
				front.append(place)
		steps+=1
		var next: Array=[]
		for here in front:
			for way in Scenario.Model.STEPS:
				var to: Vector2i=here+way
				if found.has(to) or ways.blocked.has(to) or to.x<0 or to.y<0 or to.x>=ways.width or to.y>=ways.height: continue
				if not ways.mask.is_empty() and ways.mask[to.y][to.x]!=".": continue
				if not ways.boundaries.get(here+to,true) or not Scenario.Model.Zones.allows_step(ways.directions,here,to): continue
				found[to]=steps
				next.append(to)
		front=next
	return found

## What changes between two outlooks, good or bad, in one sentence.
static func outlook_text(before: Dictionary, after: Dictionary) -> String:
	for index in after.cut:
		if not before.cut.has(index): return L.f("Route blocked: nobody can walk to %s.",after.cut[index])
	if before.steps<0: return ""
	if after.steps<0: return L.t("Route blocked: the work cannot get from the entry to the exit.")
	var change: int=after.steps-before.steps
	if change==0: return L.t("Estimate: the walk of an order stays the same.")
	return L.f("Estimate: %d steps less for each order." if change<0 else "Estimate: %d steps more for each order.",absi(change))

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
	if not Scenario.draft_problem(plan).is_empty():
		var typed=FileAccess.open(path+TYPED,FileAccess.WRITE)
		if typed!=null: typed.store_string(plan)
		return
	DirAccess.remove_absolute(path+TYPED)
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file!=null: file.store_string(plan)

## The plan as the designer left it, or "" when there is none that can still be opened.
static func kept(path: String=KEPT) -> String:
	if not FileAccess.file_exists(path): return ""
	var plan: String=FileAccess.get_file_as_string(path)
	return plan if Scenario.draft_problem(plan).is_empty() else ""

## The text as it was last typed while it is no plan that can be opened, or "".
static func typed_text(path: String=KEPT) -> String:
	return FileAccess.get_file_as_string(path+TYPED) if FileAccess.file_exists(path+TYPED) else ""

## A plan that gives way to another one, in a file of its own: its path, or "" when it could not be written.
## shortcut: no limit and no clean-up, the player deletes them in the list; give it a limit when lists get long.
static func set_aside(plan: String, folder: String=ASIDE) -> String:
	for entry in earlier(folder): if entry.plan==plan: return entry.path
	DirAccess.make_dir_recursive_absolute(folder)
	var stem: String=folder.path_join("plan_"+Time.get_datetime_string_from_system().left(19).replace(":","-"))
	var number: int=1
	while FileAccess.file_exists("%s_%03d.json" % [stem,number]): number+=1
	var path: String="%s_%03d.json" % [stem,number]
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file!=null:
		file.store_string(plan)
		file.close()
		if FileAccess.get_file_as_string(path)==plan: return path
		DirAccess.remove_absolute(path)
	return ""

## The plans that gave way, the last one first: {"path","name","date","machines","plan"}. Only what the designer can open.
static func earlier(folder: String=ASIDE) -> Array:
	var found: Array=[]
	if not DirAccess.dir_exists_absolute(folder): return found
	var files: Array=Array(DirAccess.get_files_at(folder))
	files.sort()
	files.reverse()
	for file in files:
		var plan: String=plan_in(folder.path_join(file))
		if plan.is_empty(): continue
		var data: Dictionary=JSON.parse_string(plan)
		var date: String=file.trim_prefix("plan_").get_slice("_",0)
		found.append({"path":folder.path_join(file),"name":str(data.get("name","")),"date":date.left(10)+" "+date.substr(11).replace("-",":"),"machines":data.get("stations",[]).size(),"plan":plan})
	return found

## The text of a file when it is a plan, else "". Its size is asked first.
static func plan_in(path: String) -> String:
	var file=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>Scenario.MAX_TEXT*4: return ""
	var plan: String=file.get_buffer(file.get_length()).get_string_from_utf8()
	return plan if Scenario.draft_problem(plan).is_empty() else ""

## The names of the files beside them that are no plans. Nothing touches these.
static func no_plans(folder: String=ASIDE) -> Array:
	if not DirAccess.dir_exists_absolute(folder): return []
	return Array(DirAccess.get_files_at(folder)).filter(func(file): return plan_in(folder.path_join(file)).is_empty())

## Whether the shift on the floor is the kept plan being tried.
static func on_floor(model, path: String=KEPT) -> bool:
	if model==null or not model.s.has("workplace"): return false
	var plan: String=kept(path)
	return not plan.is_empty() and str(JSON.parse_string(plan).get("name",""))==str(model.s.workplace.get("name",""))

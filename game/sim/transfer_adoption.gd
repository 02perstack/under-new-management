extends RefCounted
## #1298 (ACC-3583): buying an automated transfer link against a stated result, and reviewing it.
## A bought link is an ordinary s.links entry with link.adoption; over the first REVIEW_MINUTES it is measured with
## the same per-minute count as PlannerTraffic.link_diagnosis. The crew start slow on it until retrained.

const Traffic=preload("res://game/sim/planner_traffic.gd")
const Units=preload("res://game/sim/units.gd")
const COST=500
const RETRAIN_COST=80
const LEARNING_MINUTES=3
const CAPACITY=2
const REVIEW_MINUTES=60
const METRICS={"output":[1,2,4,6],"queue":[0,1,2]}
const COUNTERS=["left","queue_minutes","peak_queue","throughput","peak_in_transit","blocked_minutes","outage_minutes","terminal_people_minutes","minutes"]

## Links worth buying: a machine's output point to the next stage's machine, not linked yet and walkable.
static func options(model) -> Array:
	var rows: Array=[]
	for i in model.s.stations.size():
		for j in model.s.stations.size():
			if model.s.stations[j].kind==model.s.stations[i].kind+1 and problem(model,i,j).is_empty(): rows.append([i,j])
	return rows

static func problem(model, from: int, to: int) -> String:
	var count: int=model.s.stations.size()
	if from<0 or to<0 or from>=count or to>=count or from==to: return "Choose two machines."
	var start: Vector2i=model.service_cell(from)
	var finish: Vector2i=model.service_cell(to)
	if start==finish or model.path_between(start,finish).is_empty(): return "Those machines have no walkable route between them."
	var links: Array=model.s.get("links",[])
	if links.size()>=32: return "This site already has 32 links."
	if links.any(func(link): return model.cell_vec(link.from)==start and model.cell_vec(link.to)==finish): return "Those machines are already linked."
	return ""

static func buy(model, from: int, to: int, metric: String, target: int) -> String:
	var issue: String=problem(model,from,to)
	if not issue.is_empty(): return issue
	if not METRICS.has(metric) or target not in METRICS[metric]: return "Name the result the link should produce."
	if model.s.cash<COST: return "Not enough cash for a transfer link."
	var start: Vector2i=model.service_cell(from)
	var finish: Vector2i=model.service_cell(to)
	model.spend(COST,"site_items")
	if not model.s.has("links"): model.s.links=[]
	var minutes: int=clampi(model.path_between(start,finish).size()/2,1,200)+LEARNING_MINUTES
	var link: Dictionary={"from":[start.x,start.y],"to":[finish.x,finish.y],"minutes":minutes,"capacity":CAPACITY,"outages":[],
		"adoption":{"metric":metric,"target":target,"trained":false,"decision":"","on_link":[]}}
	restart(link.adoption)
	model.s.links.append(link)
	return ""

static func restart(record: Dictionary) -> void:
	for name in COUNTERS: record[name]=0
	record.left=REVIEW_MINUTES
	record.decision=""

## Live tick, after transfers move.
static func advance(model) -> void:
	var links: Array=model.s.get("links",[])
	for index in links.size():
		var link: Dictionary=links[index]
		var record: Dictionary=link.get("adoption",{})
		if record.is_empty() or int(record.left)<=0: continue
		var on_link: Dictionary={}
		for id in record.on_link: on_link[int(id)]=true
		var seen: Dictionary=Traffic.count_minute(model,index,link,on_link,record,{})
		record.on_link=seen.keys()
		record.minutes=int(record.minutes)+1
		record.left=int(record.left)-1
		if model.link_outage_active(link): record.outage_minutes=int(record.outage_minutes)+1

static func met(record: Dictionary) -> bool:
	return int(record.throughput)>=int(record.target) if record.metric=="output" else int(record.peak_queue)<=int(record.target)

static func due(record: Dictionary) -> bool:
	return int(record.left)==0 and record.decision==""

## The manager's decision once the window has run: "keep", "retrain" (faster, measured again) or "remove".
static func decide(model, index: int, choice: String) -> String:
	var links: Array=model.s.get("links",[])
	if index<0 or index>=links.size() or not links[index].has("adoption"): return "Choose a bought transfer link."
	var link: Dictionary=links[index]
	var record: Dictionary=link.adoption
	if choice!="remove" and not due(record): return "Review the link after its measuring window."
	match choice:
		"keep":
			record.decision="keep"
		"retrain":
			if record.trained: return "The crew are already retrained on this link."
			if model.s.cash<RETRAIN_COST: return "Not enough cash for retraining."
			model.spend(RETRAIN_COST,"site_items")
			record.trained=true
			link.minutes=maxi(1,int(link.minutes)-LEARNING_MINUTES)
			restart(record)
		"remove":
			if model.s.jobs.any(func(job): return job.status=="Automated transfer" and int(job.transfer_link)==index): return "A batch is still on the link. Remove it once the link is empty."
			links.remove_at(index)
			for job in model.s.jobs:
				if job.status=="Automated transfer" and int(job.transfer_link)>index: job.transfer_link=int(job.transfer_link)-1
		_:
			return "Keep, retrain or remove the link."
	return ""

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.get("links",[]) is Array: return true
	for link in state.get("links",[]):
		if not link is Dictionary or not link.has("adoption"): continue
		var record=link.adoption
		if not record is Dictionary or not METRICS.has(record.get("metric")) or not Units.whole(record.get("target"),0,100) or not record.get("trained") is bool \
			or record.get("decision") not in ["","keep"] or not record.get("on_link") is Array or record.on_link.size()>CAPACITY \
			or not record.on_link.all(func(id): return Units.whole(id,0,state.jobs.size()-1)) \
			or not COUNTERS.all(func(name): return Units.whole(record.get(name),0,2147483647)) or int(record.left)>REVIEW_MINUTES: return false
	return true

extends RefCounted
## #1706: one small factory in which a curious person changes one number. Every rule is a number of the scenario file, so the
## changed factory passes the same checks as any other case and nothing in the game itself changes.
const Scenario=preload("res://game/sim/scenario_io.gd")
const WaitCauses=preload("res://game/sim/wait_causes.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="changed_rule"
const MINUTES=220
## id -> what the number is, the value the factory comes with, and the values that may be tried.
const RULES={
	"cap":{"name":"Orders on the floor at the same time","usual":4,"values":[1,2,3,4,6,8]},
	"cutting":{"name":"Minutes to cut one order","usual":8,"values":[2,4,8,16,30,60]},
	"assembly":{"name":"Minutes to assemble one order","usual":14,"values":[4,8,14,20,30,60]},
	"inspection":{"name":"Minutes to inspect one order","usual":6,"values":[1,3,6,12,24,48]},
	"people":{"name":"People at work","usual":4,"values":[2,3,4]},
	"sheets":{"name":"Metal sheets on the shelf in the morning","usual":12,"values":[0,4,8,12,16,24]},
	"size":{"name":"Parts in every order","usual":2,"values":[1,2,3,4,6]},
	"promise":{"name":"Minutes added to every promise","usual":0,"values":[-60,-40,-20,0,20]},
	"distance":{"name":"Steps between cutting and assembly","usual":6,"values":[1,2,4,6,8]},
	"stop":{"name":"Minutes the assembly bench stands still","usual":0,"values":[0,20,40,80,120,180]},
}
const WAITS={"stopped":"stands still","people":"waits for a person","empty":"has no order"}

## The factory with one rule changed, or as it comes when `id` is "".
static func factory(id: String="", value: int=0) -> Dictionary:
	var scenario: Dictionary=JSON.parse_string(Scenario.template())
	scenario.erase("input_sources")
	scenario.name="The example factory" if id.is_empty() else "The example factory, one rule changed" # the name stands on the floor, in the report and beside a save
	scenario.stock=[12,0,0]
	# The two people who can do two jobs come first, so a factory with two people can still finish an order.
	scenario.workers=[1,2,0,3].map(func(index): return scenario.workers[index])
	scenario.orders=range(6).map(func(index): return {"name":["Panels","Brackets","Guards","Covers","Frames","Doors"][index],"material":0,"units":2,"due":100+20*index,"price":800,"setup":0})
	match id:
		"cap": scenario.wip_cap=value
		"cutting": scenario.process_minutes[0]=value
		"assembly": scenario.process_minutes[1]=value
		"inspection": scenario.process_minutes[2]=value
		"people": scenario.workers=scenario.workers.slice(0,value)
		"sheets": scenario.stock[0]=value
		"size": for order in scenario.orders: order.units=value
		"promise": for order in scenario.orders: order.due+=value
		"distance": scenario.stations[1].x=2+value
		"stop": if value>0: scenario.stations[1].outages=[[30,30+value]]
	return scenario

static func allowed(id, value) -> bool:
	return id is String and RULES.has(id) and (value is int or value is float) and value in RULES[id].values

## One shift from the first minute to the last: the results, and what each machine did in every one of its minutes.
static func run(id: String="", value: int=0) -> Dictionary:
	var model=Scenario.parse(JSON.stringify(factory(id,value))).model
	var machines: Array=model.s.stations.map(func(_station): return {"work":0,"fetch":0,"stopped":0,"people":0,"empty":0,"orders":0})
	for minute in MINUTES:
		model.tick()
		for index in machines.size(): machines[index][doing(model,index)]+=1
	for job in model.s.jobs:
		for index in machines.size(): machines[index].orders+=int(passed(job,index))
	return {"on_time":int(model.on_time()),"delivered":int(model.s.completed),"orders":model.s.jobs.size(),"cash":int(model.s.cash),"steps":int(model.s.travel),
		"last":model.s.jobs.reduce(func(late,job): return maxi(late,int(job.finished)),0),"machines":machines}

static func passed(job: Dictionary, kind: int) -> bool:
	return job.finished>=0 or int(job.stage)>kind

static func doing(model, index: int) -> String:
	var station: Dictionary=model.s.stations[index]
	if model.station_outage_active(station): return "stopped"
	if int(station.busy)>=0: return "work" if model.s.workers[int(station.busy)].task=="Processing" else "fetch"
	return "people" if model.s.jobs.any(func(job): return job.status=="Waiting" and int(job.stage)==int(station.kind)) else "empty"

static func valid(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var record=state[KEY]
	return record is Dictionary and record.size()==2 and allowed(record.get("id"),record.get("value")) and state.get("workplace") is Dictionary

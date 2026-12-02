extends RefCounted

const MAX_EVENTS=16
const SUPPLY_DELAY="supply_delay"
const RUSH_ORDER="rush_order"

static func advance(model) -> void:
	var timeline: Array=model.s.get("timeline",[])
	for event in timeline:
		if event.minute>model.s.minute: break
		if event.minute!=model.s.minute: continue
		if event.kind==SUPPLY_DELAY:
			delay_supply(model,event)
		elif event.kind==RUSH_ORDER:
			var job: Dictionary=model.s.jobs[event.job_id]
			job.status="Backlog"
			model.trace_order(job,"Scheduled rush order received. Due at minute %d." % job.due)
			model.log_event("Rush order received: %s. Due at %dm." % [job.name,job.due])

static func delay_supply(model, event: Dictionary) -> void:
	var incoming: Array=model.s.supply.incoming
	var affected: int=0
	for delivery in incoming:
		if delivery.kind!=event.material: continue
		delivery.arrival+=event.delay_minutes
		affected+=1
	if affected>0:
		incoming.sort_custom(func(a,b): return a.arrival<b.arrival)
		model.log_event("Supplier delay: %d %s delivery(s) moved back %dm." % [
			affected,model.MATERIALS[event.material],event.delay_minutes])
	else:
		model.log_event("Supplier delay: no open %s deliveries to delay." % model.MATERIALS[event.material])

static func valid_state(state: Dictionary, shift_length: int) -> bool:
	var timeline=state.get("timeline",[])
	if not timeline is Array or timeline.size()>MAX_EVENTS: return false
	if not timeline.is_empty() and (not state.has("workplace") or not state.has("supply")): return false
	var horizon=state.get("workplace",{}).get("run_minutes",shift_length)
	if not bounded(horizon,shift_length,10080): return false
	var previous_minute: int=1
	var releases: Dictionary={}
	for event in timeline:
		if not event is Dictionary or not bounded(event.get("minute"),previous_minute,int(horizon)-1): return false
		previous_minute=int(event.minute)
		match event.get("kind"):
			SUPPLY_DELAY:
				if not bounded(event.get("material"),0,state.supply.stock.size()-1) or not bounded(event.get("delay_minutes"),1,shift_length): return false
			RUSH_ORDER:
				if not bounded(event.get("job_id"),0,state.jobs.size()-1): return false
				var id: int=int(event.job_id)
				var job: Dictionary=state.jobs[id]
				if releases.has(id) or job.get("scenario_arrival")!=event.minute: return false
				if not bounded(job.get("due"),int(event.minute)+1,int(horizon)): return false
				if (job.status=="Scheduled")!=(event.minute>state.minute): return false
				releases[id]=true
			_:
				return false
	for job in state.jobs:
		if job.has("scenario_arrival") and not releases.has(int(job.id)): return false
	return true

static func bounded(value, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and value>=minimum and value<=maximum and floor(value)==value

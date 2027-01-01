extends RefCounted

const Receipt=preload("res://game/sim/receiving.gd")
const Units=preload("res://game/sim/units.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const Ledger=preload("res://game/sim/ledger.gd")

static func valid_size(value) -> bool:
	return value is Dictionary and Units.whole(value.get("kg"),1,10000) and Units.whole(value.get("cm"),1,2000)

static func compatible(station: Dictionary, job: Dictionary) -> bool:
	var limit: Dictionary=station.get("max_workpiece",{})
	var workpiece: Dictionary=job.get("workpiece",{})
	return limit.is_empty() or workpiece.is_empty() or (workpiece.kg<=limit.kg and workpiece.cm<=limit.cm)

static func ready(model, job: Dictionary) -> bool:
	for id in job.get("components",[]):
		var component: Dictionary=model.s.jobs[id]
		if component.status!="Component ready" or not model.held_material_lots(component).is_empty(): return false
	return true

static func consume(model, job: Dictionary) -> void:
	for id in job.get("components",[]):
		var component: Dictionary=model.s.jobs[id]
		component.status="Consumed"
		# The component's cost, with the labour paid so far, stays in work in progress and joins the parent order's cost.
		model.release_direct_labor(component)
		pass_labour(model.s.jobs,component)
		job.cost_cents=int(job.get("cost_cents",0))+int(component.get("cost_cents",0))
		model.trace_order(component,"Issued to order %02d · %s." % [job.id+1,job.name])
		model.trace_order(job,"Joined component %02d · %s." % [id+1,component.name])

## #1538: labour of a joined component that is not in its cost yet belongs to the order it joined: a part of a cent, its last
## minute (paid after it joined), or all of it in a save from before this rule.
static func pass_labour(jobs: Array, component: Dictionary) -> void:
	var parent: Dictionary=jobs[int(component.component_for)]
	parent.labor_micro=int(parent.get("labor_micro",0))+int(component.get("labor_micro",0))
	component.labor_micro=0

## Runs before validation, so a damaged record is left for the validator to refuse.
static func migrate(state: Dictionary) -> void:
	var jobs=state.get("jobs")
	if not jobs is Array: return
	for job in jobs:
		if not job is Dictionary or not job.get("status") is String or job.status!="Consumed" or not Units.whole(job.get("labor_micro"),1,Ledger.MAX_MICRO) or not Units.whole(job.get("component_for"),0,jobs.size()-1): continue
		var parent=jobs[int(job.component_for)]
		if parent is Dictionary and Units.whole(parent.get("labor_micro",0),0,Ledger.MAX_MICRO): pass_labour(jobs,job)

static func valid_state(state: Dictionary) -> bool:
	var jobs: Array=state.jobs
	var checked: Dictionary={}
	for station in state.stations:
		if station.has("max_workpiece") and not valid_size(station.max_workpiece): return false
	for job in jobs:
		if job.has("workpiece") and not valid_size(job.workpiece): return false
		if job.status in ["Component ready","Consumed"] and not job.has("component_for"): return false
		if job.has("component_for"):
			if not Units.whole(job.component_for,0,job.id-1) or job.has("components") or job.has("package"):
				return false
			if job.status in ["Scheduled","Ready to dispatch","In transit","Delivered"]: return false
		if not job.has("components"): continue
		if not job.components is Array or job.components.is_empty() or job.components.size()>4: return false
		for id in job.components:
			if not Units.whole(id,job.id+1,jobs.size()-1) or checked.has(int(id)): return false
			var child: Dictionary=jobs[int(id)]
			if child.get("component_for",-1)!=job.id or child.due!=job.due: return false
			if (child.status=="Consumed")!=(not OrderStatus.is_unreleased(job)): return false
			checked[int(id)]=true
	for job in jobs:
		if job.has("component_for") and not checked.has(int(job.id)): return false
	for worker in state.workers:
		if worker.job>=0 and (worker.station<0 or not compatible(state.stations[int(worker.station)],jobs[int(worker.job)])):
			return false
	return true

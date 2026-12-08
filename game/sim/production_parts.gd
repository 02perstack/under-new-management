extends RefCounted

const Receipt=preload("res://game/sim/receiving.gd")
const Units=preload("res://game/sim/units.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")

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
		# The component's cost stays in work in progress and joins the parent order's cost.
		job.cost_cents=int(job.get("cost_cents",0))+int(component.get("cost_cents",0))
		model.trace_order(component,"Issued to order %02d · %s." % [job.id+1,job.name])
		model.trace_order(job,"Joined component %02d · %s." % [id+1,component.name])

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

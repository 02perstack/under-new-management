extends RefCounted
## HF-32: from Sandbox, the assumptions a trade-off rests on, and a replay of the same opening twice with
## exactly one decision changed (dispatch rule or WIP limit), so the difference is that decision alone.

const Model=preload("res://game/sim/simulation.gd")
const MIN_MINUTES=60

## The model assumptions every comparison in this game shares (also written into comparison exports).
static func assumptions(model) -> Array[String]:
	return ["One batch per order","Fixed processing times for the same order and equipment state",
		"Workers can share tiles. Marked aisles can constrain travel direction and entries per lane per simulated minute.",
		"Delivery and payment have separate events" if model.s.has("finance") else "Inspection completion counts as shipment and payment"]

## The settings this Sandbox run started from, which the trade-off depends on.
static func settings(opening: Dictionary) -> Array[String]:
	if opening.is_empty(): return []
	return ["Dispatch rule: %s" % opening.get("policy",""),"WIP limit: %d" % int(opening.get("cap",0)),
		"Opening cash: $%d" % int(opening.get("cash",0)),"%d machines · %d crew · %d orders" % [opening.get("stations",[]).size(),opening.get("workers",[]).size(),opening.get("jobs",[]).size()],
		"Supply lead time: %dm" % Model.SUPPLY_LEAD]

## One-decision alternatives to the opening: the other dispatch rule, and one WIP slot more or fewer.
static func decisions(opening: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	if opening.is_empty(): return result
	for policy in Model.POLICIES:
		if policy!=opening.get("policy",""): result.append({"kind":"policy","value":policy,"label":"Dispatch rule %s instead of %s" % [policy,opening.get("policy","")]})
	var cap: int=int(opening.get("cap",4))
	for other in [cap-1,cap+1]:
		if other>=Model.MIN_WIP_CAP and other<=Model.MAX_WIP_CAP: result.append({"kind":"cap","value":other,"label":"WIP limit %d instead of %d" % [other,cap]})
	return result

static func run(opening: Dictionary, decision: Dictionary, minutes: int) -> Dictionary:
	var model=Model.new()
	model.s=opening.duplicate(true)
	if decision.get("kind")=="policy": model.set_dispatch_policy(str(decision.value))
	elif decision.get("kind")=="cap": model.set_wip_cap(int(decision.value))
	var wip: int=0
	var ticks: int=0
	while ticks<minutes and not model.shift_ended():
		model.tick()
		wip+=model.active_count()
		ticks+=1
	return {"minutes":ticks,"on_time":model.on_time(),"delivered":model.s.jobs.filter(func(j): return j.status=="Delivered").size(),
		"cash":int(model.s.cash),"average_wip":float(wip)/maxf(1.0,ticks),"travel":int(model.s.travel),"valid":model.validate_state()}

## Replays the opening unchanged and with the decision, over the same minutes.
static func compare(opening: Dictionary, decision: Dictionary, minutes: int) -> Dictionary:
	minutes=maxi(MIN_MINUTES,minutes)
	return {"decision":decision,"minutes":minutes,"unchanged":run(opening,{},minutes),"changed":run(opening,decision,minutes)}

static func lines(result: Dictionary) -> Array[String]:
	var a: Dictionary=result.unchanged
	var b: Dictionary=result.changed
	var row=func(label: String, r: Dictionary) -> String:
		return "%s: %d on time · %d delivered · $%d cash · average WIP %.1f · %d tiles walked" % [label,r.on_time,r.delivered,r.cash,r.average_wip,r.travel]
	return ["REPLAY · %s" % result.decision.label,"The same opening, replayed twice for %dm under the automatic dispatcher; only this decision differs. Your own mid-shift changes are not replayed." % result.minutes,
		row.call("Unchanged",a),row.call("Changed",b),
		"Difference: %+d on time · %+d delivered · %+d cash · %+.1f average WIP" % [b.on_time-a.on_time,b.delivered-a.delivered,b.cash-a.cash,b.average_wip-a.average_wip]]

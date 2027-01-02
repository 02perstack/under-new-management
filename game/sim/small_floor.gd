extends RefCounted
## #1702: the order and the empty room of the small floor. game/ui/small_floor_ui.gd opens it and shows the result.
const Scenario=preload("res://game/sim/scenario_io.gd")
const SitePlacement=preload("res://game/sim/site_placement.gd")
const NAME="Design a small floor"
const ROUTE=[0,3,1,2] # Cutting, Forming, Assembly, Inspection
## Set by trying layouts (tests/small_floor_tests.gd): machines in the far corners miss it, a short path makes it.
const DUE=80

## The mark is only ever true; an imported save may hold anything else there, or no order.
static func on(model) -> bool: return model!=null and model.s.get("workplace",{}).get("small_floor") is bool and not model.s.jobs.is_empty()

static func source() -> Dictionary:
	var plan: Dictionary=JSON.parse_string(Scenario.template())
	plan.merge({"name":NAME,"cash":10000,"stock":[2,0,0],
		"site":{"width":12,"height":8,"receiving":[0,4],"dispatch":[11,4],"mask":range(8).map(func(_row): return "............")},
		"stations":[{"kind":0,"x":3,"y":3},{"kind":1,"x":6,"y":3},{"kind":2,"x":9,"y":3}], # a scenario file needs three; empty() clears the room
		"workers":[{"name":"Mara","skills":[0,3],"x":1,"y":6,"hourly_wage":30},{"name":"Ren","skills":[1,2],"x":2,"y":6,"hourly_wage":30}],
		"orders":[{"name":"Panel batch","material":0,"units":2,"due":DUE,"price":820,"setup":0,"route":ROUTE}]},true)
	return plan

## Marks the room as the small floor and takes out the machines that a scenario file must have.
static func empty(model) -> void:
	model.s.workplace.small_floor=true
	model.s.stations.clear()

## The steps of the order that no machine on the floor can do.
static func missing(model) -> Array:
	return ROUTE.filter(func(kind): return not model.s.stations.any(func(station): return int(station.kind)==kind))

## Whether Undo would give money back now: not after the clock ran, not in a loaded save, and not after a removal, whose
## credit it takes away. Rooms and items have a history of their own, and the newest edit of the two goes first.
static func can_undo(model) -> bool:
	var site: Array=SitePlacement.history(model)
	if not site.is_empty() and SitePlacement.tail_matches(site.back().tail,model.layout_history):
		return int(site.back().cost)>0 and int(site.back().minute)==int(model.s.minute) and SitePlacement.snapshot(model.s)==site.back().after
	if model.layout_history.is_empty(): return false
	var edit: Dictionary=model.layout_history.back()
	return edit.cost>0 and not edit.has("closed") and int(edit.minute)==int(model.s.minute) and edit.after==model.s.stations and (not edit.has("context_after") or edit.context_after==model.layout_context())

static func over(model) -> bool:
	return on(model) and (model.s.jobs[0].status=="Delivered" or model.shift_ended())

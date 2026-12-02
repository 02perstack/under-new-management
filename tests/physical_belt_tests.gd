extends SceneTree

const Scenario=preload("res://game/sim/scenario_io.gd")
var failures: int=0

func check(condition: bool, detail: String) -> void:
	if not condition:
		failures+=1
		printerr(detail)

func _initialize() -> void:
	var data=JSON.parse_string(Scenario.template())
	var route: Array=[]
	for x in range(2,9): route.append([x,3])
	data.links=[{"from":[2,3],"to":[8,3],"route":route,"capacity":2,"minutes":3,"buffer":1}]
	var result=Scenario.parse(JSON.stringify(data))
	check(result.has("model"),"Valid straight belt imports.")
	if result.has("model"):
		var model=result.model
		check(model.blocked(Vector2i(5,3)) and not model.blocked(Vector2i(2,3)),"Only belt interior blocks walking.")
		check(Vector2i(5,3) not in model.path_between(Vector2i(5,2),Vector2i(5,4)),"Worker routes detour around belt.")
		check(model.clearance_summary().contains("5 tiles"),"Clearance reports belt tile count.")
		var incoming: Dictionary=model.s.jobs[0]
		var queued: Dictionary=model.s.jobs[1]
		incoming.merge({"status":"Automated transfer","transfer_link":0,"transfer_remaining":1,"stage":1,"cell":[2,3]},true)
		queued.merge({"status":"Waiting","cell":[8,3],"stage":1},true)
		model.advance_automated_transfers()
		check(incoming.status=="Automated transfer" and incoming.transfer_remaining==0,"Full buffer retains completed transfer.")
		queued.status="Backlog"
		model.advance_automated_transfers()
		check(incoming.status=="Waiting" and incoming.cell==[8,3],"Transfer unloads after buffer space opens.")
	data.links[0].route[2]=[4,4]
	check(Scenario.parse(JSON.stringify(data)).has("error"),"Non-adjacent belt route is rejected.")
	data.links[0].erase("route")
	check(Scenario.parse(JSON.stringify(data)).has("model"),"Existing abstract handoffs still import.")
	print("Physical belts: %d failures." % failures)
	if failures==0: print("PASS: physical belts — straight belts import, only the belt interior blocks walking and routes detour, clearance reports belt tiles, automated transfers keep a full buffer and unload when space opens, non-adjacent belts are rejected and abstract handoffs still import.")
	quit(1 if failures else 0)

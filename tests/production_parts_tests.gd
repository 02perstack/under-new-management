extends SceneTree

const Scenario=preload("res://game/sim/scenario_io.gd")
const Restore=preload("res://game/sim/ghost_variants.gd")
const Experiment=preload("res://game/sim/experiment.gd")

func _initialize() -> void:
	var text=FileAccess.get_file_as_string("res://Training/parts-at-the-bench.json")
	var parsed=Scenario.parse(text)
	assert(parsed.has("model"),str(parsed))
	var model=parsed.model
	var parent: Dictionary=model.s.jobs[0]
	var enclosure: Dictionary=model.s.jobs[2]
	var harness: Dictionary=model.s.jobs[3]
	assert(model.open_orders()==2 and parent.components==[2,3])
	assert(model.reason(parent).contains("Waiting for components"))
	var simultaneous=false
	var staged=false
	while not model.shift_ended():
		model.tick()
		if model.s.minute==22:
			assert(model.SafetyIncidents.restricted_tiles(model.s).size()==2)
			var route: Array=model.operational_path(Vector2i(2,5),Vector2i(5,5))
			assert(not route.is_empty() and [3,5] not in route and [4,5] not in route)
		if model.s.minute==28:
			assert(model.close_safety_incident(0,"Spill cleared and walkway checked.").contains("verified controls"))
			assert(model.SafetyIncidents.restricted_tiles(model.s).is_empty())
		assert(model.validate_state())
		if enclosure.status=="Assigned" and harness.status=="Assigned":
			simultaneous=true
			var operators: Array=model.s.workers.filter(func(worker): return worker.job==enclosure.id)
			if enclosure.stage==0: assert(operators[0].station==1)
		if enclosure.status=="Component ready" or harness.status=="Component ready":
			staged=true
			assert(parent.status=="Backlog")
	assert(simultaneous and staged and parent.status=="Delivered")
	assert(enclosure.status=="Consumed" and harness.status=="Consumed" and model.open_orders()==0 and model.s.completed==2)
	assert(model.orders_for_material_lot(harness.material_lots[0].id).has(parent.id))
	assert(parent.trace.any(func(line): return "Joined component" in line))
	assert(model.Shipping.next_pickup(model.s.shipping,56)==125)
	assert(model.s.event_history.any(func(event): return "Carrier pickup cancelled" in event.text))
	assert(model.s.event_history.any(func(event): return event.get("order",-1)==parent.id and "Joined component" in event.text))
	var restored=Restore.restore_models(JSON.parse_string(JSON.stringify({"plan":model.s,"baseline":model.s})))
	assert(restored.has("plan"))
	var draft: Dictionary=JSON.parse_string(text)
	draft.stations[1].max_workpiece.cm=120
	var limited=Scenario.parse(JSON.stringify(draft)).model
	while not limited.shift_ended(): limited.tick()
	assert(limited.s.jobs[2].status=="Waiting" and limited.reason(limited.s.jobs[2]).contains("No Cutting machine"))
	assert(limited.s.jobs[0].status=="Backlog" and limited.open_orders()==1)
	var design=Scenario.parse(text).model
	var trial=Experiment.prepare_pair(design,design,{"outage_minutes":0,"supplier_delay":0,"staffing_minutes":0,"rush_orders":1})
	assert(not trial.plan.s.jobs.back().has("component_for") and trial.plan.validate_state())
	print("PASS: independent component jobs, parallel staging and assembly, machine limits, traceability, customer totals and Ghost restore.")
	quit()

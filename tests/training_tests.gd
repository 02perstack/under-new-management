extends SceneTree
const Scenario=preload("res://game/sim/scenario_io.gd")
func _initialize() -> void:
	var failed=false
	for name in ["rush-order","belt-clearance","late-kit","wrong-bottleneck","fit-check","cash-commitment","first-shift-away"]:
		var result=Scenario.parse(FileAccess.get_file_as_string("res://Training/"+name+".json"))
		if result.has("error"):
			printerr(name,": ",result.error)
			failed=true
			continue
		var model=result.model
		if name=="first-shift-away":
			var baseline=model.copy_model()
			model.s.business.lead=2
			model.change_purchase_limit()
			model.change_purchase_limit()
			model.toggle_lead_authority()
			while not baseline.shift_ended(): baseline.tick()
			failed=failed or not baseline.validate_state() or not baseline.s.supply.incoming.is_empty()
		if name=="rush-order":
			var plan=model.copy_model()
			plan.buy_material(1,1)
			plan.train(1)
			while not plan.shift_ended(): plan.tick()
			var rush: Dictionary=plan.s.jobs[0]
			failed=failed or not plan.validate_state() or rush.finished<0 or rush.finished>rush.due
			failed=failed or plan.s.jobs[4].status=="Delivered"
			failed=failed or model.s.minute!=0 or not model.s.supply.incoming.is_empty()
		while not model.shift_ended():
			model.tick()
		if name=="first-shift-away": failed=failed or model.s.business.get("lead_spend",0)<=0
		if name=="rush-order":
			failed=failed or model.s.jobs[0].status!="Backlog" or model.s.jobs[4].status!="Delivered"
		print(name,": ",model.s.completed," complete; ",model.on_time()," on time")
		failed=failed or not model.validate_state()
	quit(1 if failed else 0)




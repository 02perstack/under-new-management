extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const Report=preload("res://game/sim/experiment_report.gd")

func _initialize() -> void:
	var plan=Model.new()
	plan.start_business(1)
	var baseline=plan.copy_model()
	var before: Dictionary=plan.s.duplicate(true)
	var limits={"supplier_delay":13,"staffing_minutes":21,"outage_minutes":7,"rush_orders":2}
	var result=Experiment.run_configured(plan,baseline,"Mixed stress","",8,limits)
	assert(result.trials.size()==6)
	var control: Dictionary=result.trials[0]
	assert(control.case_name=="Control" and control.supplier_delay==0 and control.rush_orders==0)
	for index in range(1,5):
		var count=0
		for factor in limits:
			if result.trials[index][factor]>0: count+=1
		assert(count==1,"Each intermediate case isolates one factor.")
	for factor in limits: assert(result.trials[5][factor]==limits[factor])
	assert(result.trials[4].plan.open==control.plan.open+2,"Rush adds the requested workload.")
	assert(plan.s==before and baseline.s==before,"Trials leave live state unchanged.")
	assert(result==Experiment.run_configured(plan,baseline,"Mixed stress","",8,limits),"Trial results reproduce.")
	var rendered=Report.html(Report.capture(plan,baseline,result))
	assert(rendered.contains("13m / 21m / 7m") and rendered.contains("Across these 6 cases"))
	print("PASS: independent Ghost severity, combined case, immutable inputs, reproducibility and report.")
	quit()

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
	matched_horizons()
	matched_targets()
	print("PASS: independent Ghost severity, combined case, immutable inputs, reproducibility and report.")
	quit()

## ACC-1000: an ordinary trial records what each branch actually ran and compares only matched pairs.
func matched_horizons() -> void:
	var plan=Model.new()
	plan.start_business(1)
	plan.s.minute=plan.shift_limit()-10
	var cut: Dictionary=Experiment.run_configured(plan,plan.copy_model(),"Cut","",30,{"supplier_delay":8})
	assert(cut.requested_minutes==30 and cut.minutes==10 and cut.comparable_trials==2)
	assert(cut.trials.all(func(t): return t.plan_minutes==10 and t.baseline_minutes==10 and not t.unmatched))
	var short=plan.copy_model()
	short.s.minute+=5
	var uneven: Dictionary=Experiment.run_configured(plan,short,"Uneven","",30,{"supplier_delay":8})
	assert(uneven.comparable_trials==0 and uneven.trials.all(func(t): return t.unmatched))
	assert(uneven.preference_changes.is_empty() and uneven.sensitivity.on_time=={"min":0,"max":0} and uneven.minutes==30)

## ACC-1000: both branches lose the same machine and person, whatever their position in the arrays.
func matched_targets() -> void:
	var baseline=Model.new()
	baseline.start_business(1)
	var plan=baseline.copy_model()
	var first: int=Experiment.first_assembly(baseline)
	var machine: Dictionary=baseline.s.stations[first]
	var second: Dictionary=machine.duplicate(true)
	second.cell=[int(machine.cell[0])+3,int(machine.cell[1])]
	plan.s.stations.push_front(second)
	plan.s.workers.reverse()
	var name: String=baseline.s.workers[0].name
	var before: Array=[plan.s.duplicate(true),baseline.s.duplicate(true)]
	var case: Dictionary={"supplier_delay":0,"staffing_minutes":20,"outage_minutes":20,"rush_orders":0}
	var pair: Dictionary=Experiment.prepare_pair(plan,baseline,case)
	for branch in [pair.plan,pair.baseline]:
		var out: Array=branch.s.stations.filter(func(st): return st.has("trial_outage_until"))
		assert(out.size()==1 and branch.cell_vec(out[0].cell)==baseline.cell_vec(machine.cell))
		var absent: Array=branch.s.workers.filter(func(w): return w.has("trial_absence_until"))
		assert(absent.size()==1 and absent[0].name==name)
	assert(pair.targets.size()==2 and pair.targets[0].plan==pair.targets[0].baseline and pair.targets[1].plan==name)
	assert(plan.s==before[0] and baseline.s==before[1],"Preparing a pair leaves both inputs unchanged.")
	var gone=baseline.copy_model()
	gone.s.workers=gone.s.workers.filter(func(w): return w.name!=name)
	gone.s.stations=gone.s.stations.filter(func(st): return st.kind!=1)
	pair=Experiment.prepare_pair(gone,baseline,case)
	assert(pair.targets[0].plan=="" and pair.targets[1].plan=="" and pair.targets[1].baseline==name,"A missing target is labelled, not replaced.")
	assert(not pair.plan.s.workers.any(func(w): return w.has("trial_absence_until")))

extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
const Variants=preload("res://game/sim/ghost_variants.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const PlanCompare=preload("res://game/ui/ghost_plan_compare.gd")

func _initialize() -> void:
	if not preload("res://tests/test_case.gd").isolated_profile(self): return
	var name="Test variant %s" % Time.get_ticks_usec()
	var plan=Model.new()
	plan.start_business(1)
	var baseline=plan.copy_model()
	plan.s.cap=2
	assert(Variants.save_variant(name,plan,baseline).is_empty())
	assert(name in Variants.list_variants())
	var restored=Variants.load_variant(name)
	assert(restored.plan.s==SaveValidation.normalize(JSON.parse_string(JSON.stringify(plan.s))))
	assert(restored.baseline.s==SaveValidation.normalize(JSON.parse_string(JSON.stringify(baseline.s))))
	restored.plan.s.cap=3
	assert(Variants.load_variant(name).plan.s.cap==2)
	assert(Variants.save_variant(name,restored.plan,restored.baseline).is_empty(),"Overwrite preserves backup")
	var roundtrip=Variants.load_variant(name)
	var original_result=Experiment.run_configured(restored.plan,restored.baseline,name,"",12,{"rush_orders":1})
	assert(original_result==Experiment.run_configured(roundtrip.plan,roundtrip.baseline,name,"",12,{"rush_orders":1}))
	var exported={"format_version":1,"current":roundtrip.plan.s,"baseline":roundtrip.baseline.s,"experiment":original_result}
	var imported=Variants.read_comparison(JSON.stringify(exported))
	assert(not imported.has("error"))
	assert(original_result==Experiment.run_cases(imported.plan,imported.baseline,name,"",12,imported.cases))
	exported.experiment.trials[0].rush_orders=99
	assert(Variants.read_comparison(JSON.stringify(exported)).has("error"))
	var closed=roundtrip.plan.copy_model()
	while not closed.shift_ended(): closed.tick()
	var closed_report={"format_version":1,"current":closed.s,"baseline":closed.s,"experiment":{}}
	assert(Variants.read_comparison(JSON.stringify(closed_report)).error.contains("completed shift"))
	var reference=roundtrip.baseline.copy_model()
	var one=roundtrip.plan.copy_model()
	var two=roundtrip.plan.copy_model()
	two.s.cap=6
	var compared=PlanCompare.compare(reference,[{"name":"Release 3","model":one},{"name":"Release 6","model":two}],36)
	assert(compared.plans.size()==2 and reference.s.minute==0 and one.s.minute==0 and two.s.minute==0)
	var comparison_file=SaveValidation.normalize(JSON.parse_string(JSON.stringify(compared)))
	var replayed=PlanCompare.replay(comparison_file)
	assert(replayed.plans[0].metrics==compared.plans[0].metrics and replayed.plans[1].orders==compared.plans[1].orders)
	var adopted=PlanCompare.apply_adoption(reference,compared.plans[0],compared.baseline_state)
	assert(adopted.plan.s.cap==one.s.cap and adopted.baseline.s.cap==reference.s.cap)
	assert(adopted.plan.s.minute==0)
	var advanced=reference.copy_model()
	advanced.tick()
	assert(PlanCompare.apply_adoption(advanced,compared.plans[0],compared.baseline_state).has("error"))
	var unrelated=reference.copy_model()
	unrelated.s.cash+=200
	assert(PlanCompare.apply_adoption(unrelated,compared.plans[0],compared.baseline_state).has("error"))
	assert(not PlanCompare.apply_adoption(two,compared.plans[0],compared.baseline_state,compared.plans).has("error"))
	comparison_file.plans[0].start_state.minute=1
	assert(PlanCompare.replay(comparison_file).has("error"))
	var rush=Model.new()
	rush.start_friday()
	while rush.s.minute<rush.RUSH_CLOSE-5: rush.tick()
	var rush_plans=[{"name":"Current release","model":rush},{"name":"Second release","model":rush.copy_model()}]
	assert(PlanCompare.compare(rush,rush_plans,6).has("error"),"Rush comparisons cannot extend past the scenario close")
	var final_rush=PlanCompare.compare(rush,rush_plans,5)
	assert(not final_rush.has("error") and final_rush.minutes==5)
	assert(rush.s.minute==rush.RUSH_CLOSE-5,"A comparison leaves the live factory at its opening minute")
	baseline.tick()
	assert(not Variants.save_variant(name,plan,baseline).is_empty())
	var path=Variants.variant_path(name)
	var damaged=FileAccess.open(path,FileAccess.WRITE)
	damaged.store_string("{broken")
	damaged.close()
	assert(Variants.load_variant(name).plan.s.cap==2,"Backup recovers previous version")
	assert(name in Variants.list_variants())
	for suffix in ["",".backup",".pending"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	print("PASS: named Ghost snapshots round-trip, replay and recover from a damaged primary.")
	quit()




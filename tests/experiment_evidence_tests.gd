extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")

func _initialize() -> void:
	if not preload("res://tests/test_case.gd").isolated_profile(self): return
	var plan=Model.new()
	plan.start_business(1)
	var baseline=plan.copy_model()
	assert(Experiment.compare_orders(plan,baseline).is_empty())
	plan.set_crew_plan([0,-1,-1])
	assert(Experiment.compare_inputs(plan,baseline).has("Cutting coverage: Any qualified worker → Mara"))
	plan.toggle_release_pause()
	var study: Dictionary=Experiment.run(plan,baseline,"Release policy","Try a hold",65)
	assert(study.trials[0].order_changes.size()>0)
	assert(study.trials[0].order_changes[0].plan.status=="Backlog")
	assert(not study.trials[0].order_changes[0].baseline.trace.is_empty())
	assert(plan.s.minute==0 and baseline.s.minute==0)
	study.decision="Refine"
	study.follow_up="Compare <two> WIP limits"
	var report: Dictionary=Report.capture(plan,baseline,study)
	var html: String=Report.html(report)
	assert(html.contains("Order outcomes") and html.contains("changed orders"))
	assert(html.contains("Decision and follow-up") and html.contains("Refine") and html.contains("&lt;two&gt;"))
	var fabrication=ScenarioIo.parse(FileAccess.get_file_as_string("res://Training/fabrication-shop.json")).model
	var fabrication_html: String=Report.html(Report.capture(fabrication,fabrication.copy_model(),{}))
	assert(fabrication_html.contains("150 cm per tile"))
	assert(fabrication_html.contains("Cutting (14 min) → Assembly (21 min) → Cutting (7 min) → Inspection (9 min)"))
	# an imported case name must not run as a spreadsheet formula
	report.trials[0].case_name="=1+1"
	assert(Report.write_csv("user://formula_check.csv",report))
	assert(FileAccess.get_file_as_string("user://formula_check.csv").contains("'=1+1"))
	DirAccess.remove_absolute("user://formula_check.csv")
	print("PASS: order evidence, crew plan comparison and decision reporting.")
	quit()

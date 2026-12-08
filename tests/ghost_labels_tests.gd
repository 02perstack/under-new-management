extends "res://tests/test_case.gd"
## Ghost outputs carry an origin label, stored results bind to the engine version, old results still load.
const Model=preload("res://game/sim/simulation.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const Variants=preload("res://game/sim/ghost_variants.gd")

func run() -> void:
	var planned=Model.new()
	planned.start_business(1)
	for i in 30: planned.tick()
	var reference=planned.copy_model()
	planned.buy_material(0)
	var result: Dictionary=Experiment.run(planned,reference,"Labels","Buy ahead",65)
	var sweep: Dictionary=Experiment.threshold_sweep(planned,reference,"supplier_delay",[0,16],40)
	for record in [result,sweep]:
		check(record.engine_version==Experiment.ENGINE_VERSION and not Experiment.is_stale(record),"a fresh result carries the current engine version")
		for key in Experiment.metrics(planned):
			if key=="finance": continue
			var origin: Dictionary=record.origins.get(key,{})
			check(origin.get("plan")=="measured" and origin.get("baseline")=="counterfactual" and origin.get("difference")=="counterfactual","metric %s is labelled" % key)
	check(Experiment.is_stale({}) and Experiment.is_stale({"engine_version":"old"}),"missing or different version is stale")
	var old: Dictionary=result.duplicate(true)
	old.erase("engine_version")
	old.erase("origins")
	check(Experiment.is_stale(old) and Report.html(Report.capture(planned,reference,old)).contains("counterfactual"),"an old result without labels still reports")
	var legacy: Dictionary={"plan_state":sweep.plan_state,"baseline_state":sweep.baseline_state,"factor":"supplier_delay","values":[0],"minutes":10}
	var rerun: Dictionary=Experiment.rerun_sweep(legacy)
	check(not rerun.has("error") and rerun.was_stale and not Experiment.is_stale(rerun),"rerunning a legacy sweep flags it stale and stamps the new version")
	var html: String=Report.html(Report.capture(planned,reference,result))
	check(html.contains("Ghost (counterfactual)") and html.contains("not events that occurred") and html.contains(Experiment.ENGINE_VERSION),"the report labels Ghost figures")
	check(not html.contains("happened"),"the report never says a simulated event happened")
	var payload={"version":1,"title":"T","plan":planned.s,"baseline":reference.s}
	check(Variants.read_comparison(JSON.stringify({"format_version":1,"current":planned.s,"baseline":reference.s})).stale,"a comparison export without a version is stale")
	check(Variants.restore_models(payload.duplicate(true)).has("plan"),"an unversioned payload still restores")
	check(Variants.save_variant("labels-test",planned,reference)=="","a variant saves")
	var loaded: Dictionary=Variants.load_variant("labels-test")
	check(loaded.has("plan") and not loaded.stale,"a freshly saved variant is not stale")
	check(Experiment.run(planned,reference,"Labels","Buy ahead",65)==result,"the same run repeats exactly")
	if failures.is_empty(): print("PASS: Ghost labels: origins, engine version, stale detection and legacy loading.")
	quit(1 if not failures.is_empty() else 0)

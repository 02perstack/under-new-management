extends "res://tests/test_case.gd"
## ACC-298 SPC practice (#244): subgroup p-chart series with per-subgroup limits, two WECO rules (point beyond 3 sigma,
## run of 8 on one side), a baseline guard, tampering counted, an assessment that scores decisions apart from outcome,
## and the learner-visible chart on the quality desk. Reference numbers were computed independently in Python
## (limits = pbar +- 3*sqrt(pbar*(1-pbar)/n), lower clipped at 0; P(X>=20 | n=200, p=0.05) = 0.0026646 = 1 in 375).

const Model=preload("res://game/sim/simulation.gd")
const Gates=preload("res://game/sim/quality_gates.gd")
const Save=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

func tests_from(baseline_fails: int, subgroup_fails: Array, size: int=10) -> Array:
	var out: Array=[]
	for i in 20: out.append({"passed":i>=baseline_fails})
	for d in subgroup_fails:
		for i in size: out.append({"passed":i>=d})
	return out

func model_with(tests_spec: Array, model=null):
	if model==null:
		model=Model.new()
		model.start_business(1)
	model.s.workers[3].role="quality"
	check(Gates.configure(model,{"gauges":[{"name":"Caliper A","interval":10}],"gates":[{"id":"G1","name":"Assembly gate","stage":1,"every":2,"gauge":"Caliper A"}]}).is_empty(),"gate configures")
	var book: Dictionary=model.s.quality_gates
	for spec in tests_spec:
		book.tests.append({"id":book.next_test,"order":0,"gate":"G1","gauge":"Caliper A","minute":0,"by":3,"passed":spec.passed,"evidence":"m"})
		book.next_test+=1
	return model

## #114 WIM-SPC-REF-001: the issue's cases, limits to 1e-9, clipped to [0,1], strict signals, bad counts refused.
func fixture() -> void:
	var cases: Array=[[200,10,0.05,0.0037668949777326793,0.09623310502226733,"none"],[200,0,0.0,0.0037668949777326793,0.09623310502226733,"below"],
		[200,24,0.12,0.0037668949777326793,0.09623310502226733,"above"],[100,0,0.0,0.0,0.1153834841531101,"none"],[100,12,0.12,0.0,0.1153834841531101,"above"],
		[400,34,0.085,0.017308257923444953,0.08269174207655505,"above"]]
	for k in cases:
		var r: Dictionary=Gates.p_chart(k[0],k[1],0.05)
		check(r.valid and absf(r.proportion-k[2])<1e-9 and absf(r.lower-k[3])<1e-9 and absf(r.upper-k[4])<1e-9 and r.signal==k[5],"fixture n=%d d=%d" % [k[0],k[1]])
	for bad in [[0,0],[200,201],[200,2.5],[200,-1]]: check(not Gates.p_chart(bad[0],bad[1],0.05).valid,"invalid %s refused" % str(bad))
	check(Gates.p_chart(200,10,0.05).signal=="none" and Gates.p_chart(200,0,0.05).signal=="below","a point exactly at the centre is in control; zero defects below the lower limit signals")

func run() -> void:
	var c: Dictionary=Gates.p_chart(200,20,0.05)
	check(c.signal=="above" and absf(c.upper-0.09623310502226733)<1e-12 and Gates.p_chart(200,19,0.05).signal=="none","NIST-sized fixture: 20 of 200 signals, 19 does not")
	fixture()
	series_and_rules()
	guards()
	tampering_and_assessment()
	chosen_chart()
	await desk()
	if failures.is_empty(): print("PASS: SPC practice %d checks: ACC-298 subgroup p-chart limits, beyond-3-sigma and run-of-8 rules, baseline guard, tampering count, decision-versus-outcome assessment, quality desk chart." % checks)
	quit(1 if not failures.is_empty() else 0)

func series_and_rules() -> void:
	var s: Dictionary=Gates.series(tests_from(4,[2,1,3,2,9]),20,10)
	check(s.valid and s.points.size()==5 and is_equal_approx(s.center,0.2),"five subgroups, centre 4/20")
	check(absf(s.points[0].upper-0.5794733192202055)<1e-12 and s.points[0].lower==0.0,"per-subgroup limits for n=10, pbar=0.2")
	check(s.points[4].rules==["beyond_3_sigma"] and s.points[3].rules.is_empty(),"a point of 9/10 is beyond the upper limit; 2/10 is not")
	# Run of 8: eight subgroups of 3/10 (above 0.2) and no point beyond the limit.
	var run8: Dictionary=Gates.series(tests_from(4,[3,3,3,3,3,3,3,3]),20,10)
	check(run8.points[6].rules.is_empty() and run8.points[7].rules==["run_of_8"],"the eighth consecutive point above the centre signals; the seventh does not")
	# A point on the centre line (2/10 = 0.2... p equals centre) resets the run.
	var broken: Dictionary=Gates.series(tests_from(4,[3,3,3,3,2,3,3,3,3]),20,10)
	check(broken.points.all(func(p): return p.rules.is_empty()),"a point on the centre line breaks the run")
	var below: Dictionary=Gates.series(tests_from(4,[1,1,1,1,1,1,1,1]),20,10)
	check(below.points[7].rules==["run_of_8"] and below.points[7].side==-1,"a run of 8 below the centre is also flagged")
	check(Gates.series(tests_from(4,[2,2,2,2])+[{"passed":true}],20,10).pending==1,"a partial subgroup waits")

func guards() -> void:
	check(not Gates.series(tests_from(0,[5,5]),20,10).valid and Gates.series(tests_from(0,[5,5]),20,10).why.contains("no spread"),"a zero-defect baseline gives no chart, not a sigma=0 alarm storm")
	check(not Gates.series(tests_from(4,[2,2]),19,10).valid,"a baseline under the minimum is refused")
	check(not Gates.series(tests_from(4,[2,2]),20,4).valid and not Gates.series(tests_from(4,[2,2]),20,101).valid,"subgroup size is bounded")
	var model=model_with(tests_from(0,[1]))
	check(Gates.review_chart(model,"G1",20,3).contains("no chart") and not model.s.quality_gates.has("spc"),"reviewing a zero-defect baseline opens no alarm")

func tampering_and_assessment() -> void:
	# In control, then a learner who keeps adjusting: decisions fail even though the outcome is lucky (latest p below centre).
	var model=model_with(tests_from(4,[2,3,1]))
	check(Gates.review_chart(model,"G1",20,3).contains("In control"),"stable chart reviews as in control")
	check(Gates.adjust_process(model,"G1",0,"tweak").contains("authority"),"adjusting needs quality authority")
	Gates.adjust_process(model,"G1",3,"Nudged the fixture offset")
	Gates.adjust_process(model,"G1",3,"Nudged it again")
	var review: String=Gates.review_chart(model,"G1",20,3)
	check(review.contains("Adjustments: 2, of which 2 made while the chart was in control"),"tampering is counted in the review: "+review)
	var a: Dictionary=Gates.assess(model,"G1")
	check(a.assessable and not a.decision_pass and a.tampering==2 and a.outcome=="better","lucky outcome with tampering earns no pass")
	# Left alone and stable: decisions pass. A bad latest outcome that is still in control does not fail the decisions.
	var calm=model_with(tests_from(4,[2,3,4]))
	var b: Dictionary=Gates.assess(calm,"G1")
	check(b.decision_pass and b.outcome=="worse","leaving an in-control process alone passes even when the latest subgroup is worse")
	# A real signal: ignoring it fails; adjusting then clearing passes.
	var sig=model_with(tests_from(4,[2,9]))
	Gates.review_chart(sig,"G1",20,3)
	check(sig.s.quality_gates.spc.G1.rule=="beyond_3_sigma" and not Gates.assess(sig,"G1").decision_pass,"an open signal with no corrective adjustment fails the decisions")
	check(not Gates.assess(model_with(tests_from(4,[2,9])),"G1").decision_pass,"a signal never reviewed or answered also fails the decisions")
	check(Gates.clear_alarm(sig,"G1",3,"Looked fine").contains("corrective adjustment"),"a text note alone cannot clear an alarm")
	Gates.adjust_process(sig,"G1",3,"Replaced the worn locating pin")
	check(sig.s.quality_gates.adjustments[0].basis=="signal" and Gates.assess(sig,"G1").decision_pass,"a response to a signal is not tampering")
	check(Gates.clear_alarm(sig,"G1",3,"Next 10 parts in tolerance").contains("cleared"),"adjust then clear")
	var runner=model_with(tests_from(4,[3,3,3,3,3,3,3,3]))
	Gates.review_chart(runner,"G1",20,3)
	check(runner.s.quality_gates.spc.G1.rule=="run_of_8","a run of 8 above the centre opens the alarm")
	check(Gates.assess(model_with(tests_from(4,[])),"G1").assessable==false,"no subgroup, nothing to assess")
	# Save validation: adjustments and the rule round-trip; crafted ones are rejected.
	check(Save.check_state(Save.normalize(JSON.parse_string(JSON.stringify(runner.s)))) and runner.validate_state(),"alarm with a rule is valid saved state")
	check(Save.check_state(Save.normalize(JSON.parse_string(JSON.stringify(model.s)))) and model.validate_state(),"adjustments are valid saved state")
	var bad: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	bad.quality_gates.adjustments[0].basis="whim"
	check(not Gates.valid_state(bad),"a crafted adjustment basis is rejected")
	bad=JSON.parse_string(JSON.stringify(runner.s))
	bad.quality_gates.spc.G1.rule="vibes"
	check(not Gates.valid_state(bad),"a crafted alarm rule is rejected")

## ACC-3059 (#1278): the manager's baseline and subgroup are kept per gate and the adjustment is judged
## against that chart. 40 observations from the epic: the default 20/10 chart signals, the 30/5 chart does not.
func chosen_chart() -> void:
	var observed: Array=[]
	for group in [[20,1],[10,2],[5,1],[5,2]]:
		for i in group[0]: observed.append({"passed":i>=group[1]})
	var usual=model_with(observed)
	var first: Dictionary=Gates.series(Gates.gate_tests(usual,"G1"),20,10)
	check(is_equal_approx(first.center,0.05) and absf(first.points[-1].upper-0.25676073128135335)<1e-12 and first.points[-1].rules==["beyond_3_sigma"],"20/10 signals on the latest subgroup")
	var model=model_with(observed)
	check(Gates.set_chart(model,"G1",30,5,0).contains("authority") and not model.s.quality_gates.has("charts"),"changing the chart needs quality authority")
	Gates.set_chart(model,"G1",30,5,3)
	var chosen: Dictionary=Gates.series(Gates.gate_tests(model,"G1"),30,5)
	check(is_equal_approx(chosen.center,0.1) and absf(chosen.points[-1].upper-0.5024922359499622)<1e-12 and chosen.points[-1].rules.is_empty(),"30/5 is within limits")
	check(Gates.process_state(usual,"G1")=="signal" and Gates.process_state(model,"G1")=="in_control","the same record is judged on the chosen chart")
	var said: String=Gates.adjust_process(model,"G1",3,"Changed the clamp")
	check(said.contains("baseline 30, subgroups of 5"),"the adjustment names its chart: "+said)
	var entry: Dictionary=model.s.quality_gates.adjustments[0]
	check(entry.basis=="in_control" and entry.baseline==30 and entry.size==5,"judged and recorded on that chart")
	var verdict: Dictionary=Gates.assess(model,"G1")
	check(not verdict.decision_pass and verdict.tampering==1 and not verdict.ignored_signal,"scored as tampering on the chosen chart")
	var lines: String="\n".join(Gates.chart_lines(model,"G1"))
	check(lines.contains("centre 0.100 from the first 30 tests · subgroups of 5") and lines.contains("Last adjustment: in control on baseline 30, subgroups of 5"),lines)
	var loaded: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(loaded),"the chart survives save and load")
	model.s=loaded
	check(Gates.process_state(model,"G1")=="in_control" and Gates.chart_settings(model,"G1")=={"baseline":30,"size":5},"and still judges after it")
	for bad in [{"G9":{"baseline":30,"size":5}},{"G1":{"baseline":19,"size":5}},{"G1":{"baseline":30,"size":4}},{"G1":{"baseline":30}},[]]:
		var damaged: Dictionary=model.s.duplicate(true)
		damaged.quality_gates.charts=bad
		check(not Gates.valid_state(damaged),"rejects chart settings %s" % str(bad))
	var forged: Dictionary=model.s.duplicate(true)
	forged.quality_gates.adjustments[0].size=1
	check(not Gates.valid_state(forged),"rejects a forged adjustment chart")
	# An open alarm stays open whatever chart is chosen afterwards.
	Gates.review_chart(usual,"G1",20,3)
	Gates.set_chart(usual,"G1",30,5,3)
	check(Gates.process_state(usual,"G1")=="signal","changing the chart does not clear an alarm")
	Gates.set_chart(usual,"G1",40,5,3)
	usual.s.quality_gates.spc.clear()
	check(Gates.process_state(usual,"G1")=="uncharted" and Gates.chart_lines(usual,"G1")[0].begins_with("No p-chart yet"),"an impossible chart is not called in control")
	L.install()
	L.select_locale("es")
	for message in [said,Gates.set_chart(model,"G1",30,5,3),Gates.review_chart(model,"G1",30,3,5),Gates.review_chart(usual,"G1",40,3,5),Gates.set_chart(model,"G1",30,5,0)]+Gates.chart_lines(model,"G1").filter(func(line): return not line.contains("p=") and not line.begins_with("Decisions")):
		check(L.untranslated_parts(message).filter(func(part): return part!="Changed the clamp").is_empty(),"no Spanish for: %s %s" % [message,str(L.untranslated_parts(message))])
	check(L.dynamic("Chart for G1 set: baseline 30, subgroups of 5.").begins_with("Gráfico de G1"),L.dynamic("Chart for G1 set: baseline 30, subgroups of 5."))
	L.select_locale("en")

func desk() -> void:
	L.install()
	L.select_locale("en")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.model=Model.new()
	game.model.start_business(1)
	game.ghost=game.model.copy_model()
	game.model.tick()
	model_with(tests_from(4,[2,1,9]),game.model)
	game.model.s.workers[1].role="quality"
	game.refresh()
	game.operations_desk.show_quality()
	var text: String=game.report_text.text
	check(text.contains("p-chart · centre 0.200") and text.contains("9/10  p=0.900") and text.contains("beyond_3_sigma"),"the quality desk draws the subgroup chart with the signal")
	var buttons: Array=game.report_links.get_children().filter(func(node): return node is Button)
	var adjust: Array=buttons.filter(func(node): return node.text.begins_with("Adjust the process at"))
	check(not adjust.is_empty(),"the desk offers an adjustment")
	if adjust.is_empty(): return
	var pick: Array=buttons.filter(func(node): return node.text.begins_with("Subgroup size for"))
	check(not pick.is_empty(),"the desk offers the chart settings")
	if pick.is_empty(): return
	pick[0].pressed.emit()
	check(Gates.chart_settings(game.model,"G1").size==20 and game.report_text.text.contains("subgroups of 20"),"choosing a subgroup redraws the chart")
	game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion() and node.text.begins_with("Subgroup size for"))[0].pressed.emit()
	game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion() and node.text.begins_with("Subgroup size for"))[0].pressed.emit()
	adjust=game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion() and node.text.begins_with("Adjust the process at"))
	adjust[0].pressed.emit()
	check(game.report_text.text.contains("Adjustments: 1, of which 0 made while the chart was in control") and game.model.s.quality_gates.adjustments.size()==1,"pressing it records the adjustment and the desk shows the count")

extends SceneTree
## Training case pairs and facilitator rubrics (PX-071, PX-072, PX-074 to PX-079; ACC-150 to ACC-156).

const Balance=preload("res://game/sim/economy_balance.gd")
const CorrectiveAction=preload("res://game/sim/lot_corrective_action.gd")
const GuideState=preload("res://game/sim/workshop_guide_state.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const WorkshopUpgradeTrial=preload("res://game/sim/workshop_upgrade_trial.gd")
const Guide=preload("res://game/ui/workshop_guide.gd")
const CORE=["rush-order.json","belt-clearance.json","late-kit.json","wrong-bottleneck.json","fit-check.json","cash-commitment.json","first-shift-away.json"]
const MAX_TICKS=2000
var failed=false

func check(ok: bool, message: String) -> void:
	if not ok:
		failed=true
		printerr("FAIL: ",message)

func _initialize() -> void:
	core_cases_have_two_authored_responses()
	prediction_is_compared_with_result()
	setup_reduction_compares_lot_sizes()
	rework_leaves_recurring_cause_visible()
	early_review_cannot_close_corrective_action()
	design_verification_is_separate_from_diagnosis()
	local_incentive_backfires()
	roles_get_evidence_and_rubric()
	tempting_upgrade_is_measured()
	smed_preparer_is_assessed_from_the_model()
	obvious_move_is_wrong()
	if not failed: print("PASS: core case pairs, prediction review, setup reduction, rework repeat, design verification, incentive backfire and role rubrics.")
	quit(1 if failed else 0)

## Runs a scenario dictionary under the authored policy with per-minute flow tracking.
func measure(source: Dictionary, steps: Dictionary={}, cap: int=0) -> Dictionary:
	var parsed=Scenario.parse(JSON.stringify(source))
	if parsed.has("error"):
		check(false,"scenario parses: "+str(parsed.error))
		return {}
	var model=parsed.model
	for action in steps.get("opening",[]): action[1].call(model)
	if cap>0: model.s.cap=cap
	Balance.staff_gaps(model)
	var event_log: Array=[]
	var queue: int=0
	var wip: int=0
	var ticks: int=0
	var lowest: int=int(model.s.cash)
	while not model.shift_ended() and ticks<MAX_TICKS:
		lowest=mini(lowest,int(model.s.cash))
		Balance.buy_shortfall(model,int(steps.get("supplier",0)),event_log)
		Balance.attend(model,event_log)
		model.tick()
		ticks+=1
		queue+=model.s.jobs.filter(func(j): return j.status=="Waiting").size()
		wip+=model.s.jobs.filter(func(j): return j.status in ["Waiting","Assigned","In progress","Blocked output","Working"]).size()
	var customer: Array=model.s.jobs.filter(func(j): return not j.has("component_for"))
	return {
		"model":model,"orders":customer.size(),"delivered":int(model.s.completed),"on_time":model.on_time(),
		"average_queue":float(queue)/maxf(1.0,ticks),"average_wip":float(wip)/maxf(1.0,ticks),
		"end_cash":int(model.s.cash),"min_cash":lowest,"released":customer.filter(func(j): return int(j.started)>=0).size(),
		"rework_minutes":int(model.s.get("quality",{}).get("rework_minutes",0)),
		"reworked":customer.filter(func(j): return j.get("reworked",false)),
		"causes":customer.filter(func(j): return j.has("fit_failure_cause")).map(func(j): return j.fit_failure_cause)
	}

func scenario_data(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://Training/"+file))

## PX-071 / ACC-150: documented start and two feasible, different, authored responses per core case.
func core_cases_have_two_authored_responses() -> void:
	var cases: Dictionary=GuideState.load_cases()
	for file in CORE:
		check(cases.has(file),file+" is documented")
		if not cases.has(file): continue
		var entry: Dictionary=cases[file]
		check(str(entry.get("start","")).length()>20,file+" documents its starting information")
		check(entry.options.size()>=2,file+" has at least two responses")
		var seen: Dictionary={}
		for option in entry.options:
			for key in ["label","advantage","cost","risk"]:
				check(str(option.get(key,"")).length()>3,"%s option '%s' states its %s" % [file,option.get("label",""),key])
			var run: Dictionary=Balance.run_authored("res://Training/"+file,GuideState.option_steps(option))
			check(not run.has("error"),file+" option runs")
			if run.has("error"): continue
			print("PAIR ",file," | ",option.label," | ",run.delivered,"/",run.orders," on time ",run.on_time," cash ",run.end_cash," low ",run.min_cash)
			check(run.valid and run.delivered==run.orders,"%s '%s' is completed by its authored policy (%d/%d)" % [file,option.label,run.delivered,run.orders])
			for step in run.opening: check(step.ok,"%s '%s' step '%s': %s" % [file,option.label,step.step,step.result])
			seen[JSON.stringify([run.on_time,run.end_cash,run.min_cash])]=true
		check(seen.size()>=2,file+": the two responses differ in service, closing cash or lowest cash")

## PX-072 / ACC-151: a prediction recorded before intervention is shown beside the result with a prompt.
func prediction_is_compared_with_result() -> void:
	var learning: Dictionary=GuideState.load_learning()
	check(GuideState.prediction_open(0,0) and not GuideState.prediction_open(0,1) and not GuideState.prediction_open(30,0),"predictions close at the first intervention")
	var notes: Dictionary={"prediction":"Delegating purchases protects the electrical orders."}
	var run: Dictionary=Balance.run_authored("res://Training/"+learning.prediction.case,GuideState.option_steps(GuideState.load_cases()[learning.prediction.case].options[0]))
	var measured: String="%d of %d on time, closing cash $%d" % [run.on_time,run.orders,run.end_cash]
	var review: String=GuideState.prediction_review(notes,measured,learning.prediction.prompt)
	check(review.contains(notes.prediction) and review.contains(measured) and review.contains("Explain the difference"),"debrief shows prediction, measured result and prompt")
	check(GuideState.prediction_review({},measured,learning.prediction.prompt).contains("No prediction was recorded"),"a missing prediction is called out")

## PX-074 / ACC-152: two lot sizes with and without setup improvement; queue, service, cash, productive time.
func setup_reduction_compares_lot_sizes() -> void:
	var spec: Dictionary=GuideState.load_learning().setup_reduction
	var base: Dictionary=scenario_data(spec.scenario)
	var cells: Dictionary={}
	for lot in spec.lot_sizes:
		for improvement in spec.improvements:
			var steps: Dictionary={}
			if improvement.fixture: steps.opening=[["fit fixture on Assembly",func(m): return m.install_fixture(1)]]
			var result: Dictionary=measure(GuideState.split_orders(base,int(lot.split)),steps)
			cells[lot.label+"/"+improvement.label]=result
			print("SETUP ",lot.label," | ",improvement.label," | queue %.2f on_time %d/%d cash %d rework_min %d" % [result.average_queue,result.on_time,result.orders,result.end_cash,result.rework_minutes])
	check(cells.size()==4 and spec.measures.size()==4,"four lot-size and improvement cells are compared")
	for lot in spec.lot_sizes:
		var without: Dictionary=cells[lot.label+"/"+spec.improvements[0].label]
		var improved: Dictionary=cells[lot.label+"/"+spec.improvements[1].label]
		check(improved.rework_minutes<without.rework_minutes,lot.label+": setup improvement cuts rework (lost productive time)")
		check(improved.on_time>without.on_time,lot.label+": setup improvement raises on-time service")
		check(improved.average_queue<=without.average_queue,lot.label+": setup improvement does not lengthen the queue")
		check(improved.end_cash>without.end_cash,lot.label+": setup improvement raises closing cash")

## PX-075 / ACC-153: rework saves a promise, the repeat cause stays visible, a preventive change is tested.
func rework_leaves_recurring_cause_visible() -> void:
	var spec: Dictionary=GuideState.load_learning().rework_repeat
	var base: Dictionary=scenario_data(spec.scenario)
	for order in base.orders:
		if spec.promise_overrides.has(order.name): order.due=int(spec.promise_overrides[order.name])
	var without: Dictionary=measure(base)
	var rescued: Array=without.reworked.filter(func(j): return j.status=="Delivered" and int(j.finished)<=int(j.due))
	check(without.reworked.size()>=2,"two orders are reworked (%d)" % without.reworked.size())
	check(rescued.size()==1,"rework saves exactly one promise (%d)" % rescued.size())
	check(without.reworked.any(func(j): return int(j.finished)>int(j.due)),"another reworked order still misses its promise")
	var repeats: int=without.causes.filter(func(c): return c==spec.recurring_cause).size()
	check(repeats>=2,"the recurring cause stays visible on %d orders" % repeats)
	var prevented: Dictionary=measure(base,{"opening":[["fit fixture on Assembly",func(m): return m.install_fixture(1)]]})
	check(prevented.reworked.is_empty() and prevented.rework_minutes==0,"the preventive fixture removes the repeat under comparable conditions")
	check(prevented.on_time>without.on_time,"the preventive response beats rework on service")

## PX-076 (existing mechanic only): an early review cannot close a corrective action.
func early_review_cannot_close_corrective_action() -> void:
	var lot: Dictionary={"simulated_sample_failed":true}
	check(CorrectiveAction.start(lot,"Re-gauge incoming parts",100,500).is_empty(),"a corrective action opens after a failed check")
	check(not CorrectiveAction.review(lot,"Looks fine",true,120).is_empty() and lot.corrective_action.reviews.is_empty(),"an early review cannot close it")
	check(CorrectiveAction.review(lot,"Second sample failed",false,520).is_empty() and not lot.corrective_action.reviews[-1].effective,"a later ineffective review leaves it open")
	check(CorrectiveAction.review(lot,"Three samples passed",true,1040).is_empty() and lot.corrective_action.reviews[-1].effective,"later evidence closes it")

## PX-077 / ACC-154: design verification checks declared requirements; diagnosis tests causes from observed events.
func design_verification_is_separate_from_diagnosis() -> void:
	var learning: Dictionary=GuideState.load_learning()
	var design: Dictionary=learning.design_verification
	var diagnosis: Dictionary=learning.diagnosis
	check(design.scenario!=diagnosis.scenario and not design.has("expected_stage") and design.requirements.size()>=3,"the two cases use different scenarios and methods")
	var option: Dictionary=GuideState.load_cases()[design.scenario].options[int(design.option)]
	var run: Dictionary=Balance.run_authored("res://Training/"+design.scenario,GuideState.option_steps(option))
	var results: Array=GuideState.requirement_results(design.requirements,run)
	check(results.all(func(r): return r.pass),"the new design meets every declared requirement: "+str(results))
	var failing: Array=GuideState.requirement_results(design.requirements,{"delivered":3,"on_time":1,"min_cash":100})
	check(failing.all(func(r): return not r.pass),"requirements fail when the design misses them")
	var model=Scenario.parse(FileAccess.get_file_as_string("res://Training/"+diagnosis.scenario)).model
	var waiting: Array=[0,0,0]
	var event_log: Array=[]
	Balance.staff_gaps(model)
	for minute in 120:
		Balance.buy_shortfall(model,0,event_log)
		Balance.attend(model,event_log)
		model.tick()
		for job in model.s.jobs:
			if job.status=="Waiting" and int(job.stage)<3: waiting[int(job.stage)]+=1
	var worst: int=waiting.find(waiting.max())
	check(worst==int(diagnosis.expected_stage),"observed waiting jobs point at %s: %s" % [diagnosis.stage_names[int(diagnosis.expected_stage)],str(waiting)])

## PX-078 / ACC-155: a rewarded local count rises while service, work in process and queues worsen.
func local_incentive_backfires() -> void:
	var spec: Dictionary=GuideState.load_learning().incentive_backfire
	var base: Dictionary=scenario_data(spec.scenario)
	var rewarded: Dictionary=measure(base,{},int(spec.rewarded_setting.cap))
	var balanced: Dictionary=measure(base,{"opening":[["second Assembly",func(m): return m.place(1,Vector2i(5,3))],["second Inspection",func(m): return m.place(2,Vector2i(6,4))]]},int(spec.balanced_setting.cap))
	print("INCENTIVE rewarded: released %d wip %.2f queue %.2f on_time %d delivered %d cash %d | balanced: released %d wip %.2f queue %.2f on_time %d delivered %d cash %d" % [
		rewarded.released,rewarded.average_wip,rewarded.average_queue,rewarded.on_time,rewarded.delivered,rewarded.end_cash,
		balanced.released,balanced.average_wip,balanced.average_queue,balanced.on_time,balanced.delivered,balanced.end_cash])
	check(rewarded.average_wip>balanced.average_wip and rewarded.average_queue>balanced.average_queue,"work in process and queues are worse under the reward")
	check(rewarded.on_time<balanced.on_time and rewarded.delivered<balanced.delivered,"service is worse under the reward")
	check(spec.causal_chain.size()>=4 and str(spec.balanced_setting.label).length()>10,"the debrief traces the chain and offers a balanced alternative")

## PX-079 / ACC-156: five roles receive evidence and a rubric; one reconciliation closes the debrief.
func roles_get_evidence_and_rubric() -> void:
	var learning: Dictionary=GuideState.load_learning()
	var roles: Dictionary=learning.roles
	var run: Dictionary=measure(scenario_data("fit-check.json"))
	var evidence: Dictionary=GuideState.role_evidence(run.model,run.average_wip,run.min_cash)
	for role in ["operations","quality","logistics","people","finance"]:
		check(roles.has(role) and evidence.has(role),role+" has a rubric and evidence")
		if not roles.has(role): continue
		check(roles[role].rubric.size()==4 and str(roles[role].question).length()>10,role+" has a four-criterion rubric and a question")
		for key in roles[role].evidence: check(evidence[role].has(key) and (evidence[role][key] is int or evidence[role][key] is float),"%s evidence '%s' is measured" % [role,key])
		check(learning.review_notes.managers.has(role),role+" manager has review notes")
	check(str(roles.reconcile).contains("one debrief") and learning.review_notes.workers.size()>=3 and str(learning.review_notes.catalogue_choices).contains("Deferred"),"one debrief reconciles the roles and worker types are reviewed")

func tempting_upgrade_is_measured() -> void:
	var parsed=Scenario.parse(FileAccess.get_file_as_string("res://Training/wrong-bottleneck.json"))
	var opening: Dictionary=parsed.model.s.duplicate(true)
	var result: Dictionary=WorkshopUpgradeTrial.compare(opening)
	check(not result.has("error"),"equipment comparison runs from an authored opening")
	if result.has("error"): return
	print("UPGRADE ",JSON.stringify(result))
	check(opening==parsed.model.s,"trial does not mutate opening or live model")
	check(result.rows.size()==4 and result.minutes==240,"baseline, upgrades and capacity plan share a fixed observation window")
	check(result.rows.all(func(r): return r.valid),"every trial ends in a valid save state")
	check(result.rows[1].cost==result.rows[2].cost and result.rows[1].cost>0,"both choices spend the same upgrade budget")
	check(result.rows[1].cutting_minutes<result.rows[0].cutting_minutes,"tempting upgrade measurably reduces Cutting processing time")
	check(result.rows[3].on_time>result.rows[1].on_time and result.rows[3].delivered>result.rows[1].delivered,"constraint relief improves customer outcomes more than the local upgrade")
	check(result.rows[3].cost>result.rows[1].cost,"comparison discloses the higher capacity-plan investment")
	var again: Dictionary=WorkshopUpgradeTrial.compare(opening)
	check(result==again,"repeated comparison uses identical assumptions and measured results")

## Issue #32 SMED (WIM-SMED-REF-001): the learner decides whether a preparer moves setup external; the
## assessment comes from the route model's measured sequence against the stopped-setup baseline.
func smed_preparer_is_assessed_from_the_model() -> void:
	var spec: Dictionary=GuideState.load_learning().smed_preparer
	var unassessed: Dictionary=GuideState.smed_assessment(spec,-1)
	check(unassessed.status=="unassessed" and not unassessed.has("evidence"),"no decision is unassessed, not a zero: "+str(unassessed))
	var kept: Dictionary=GuideState.smed_assessment(spec,0)
	check(kept.status=="not met" and kept.evidence.urgent_finish==70 and kept.evidence.urgent_late and kept.evidence.machine_minutes==115,"stopped setups: urgent late at 70, machine 115: "+str(kept))
	var prepared: Dictionary=GuideState.smed_assessment(spec,1)
	var e: Dictionary=prepared.evidence
	check(prepared.status=="met" and e.urgent_finish==61 and not e.urgent_late and e.urgent_due==65,"preparer: urgent on time at 61: "+str(prepared))
	check(e.machine_minutes==97 and e.baseline_machine_minutes==115 and e.person_minutes==e.baseline_person_minutes,"machine time saved, person time moved not removed")
	check(e.baseline_urgent_finish==70 and e.setup_minutes==27 and e.external_person_minutes==18,"assessment exposes consistent setup and labour evidence")
	check(e.rows.size()==3 and e.rows[1].external_preparation=={"start":36,"finish":45} and e.rows[2].external_preparation=={"start":52,"finish":61},"assessment exposes exact modeled preparation intervals")
	check(not prepared.has("question") and GuideState.smed_assessment(spec,1,true).question==spec.question,"learning question only when the trainer turns it on")
	check(GuideState.smed_assessment(spec,7).status=="unassessed","an unknown choice is not scored")

## ACC-1002: in two cases the obvious move measurably fails and the waiting evidence says why.
func obvious_move_is_wrong() -> void:
	var late: Dictionary=Guide.misconception_results("The late kit")
	var wrong: Dictionary=Guide.misconception_results("The wrong bottleneck")
	check(not late.is_empty() and not wrong.is_empty() and Guide.misconception_results("Other").is_empty(),"two misconception cases are authored")
	if late.is_empty() or wrong.is_empty(): return
	for row in late.rows+wrong.rows: check(row.valid,row.label+" ends in a valid state")
	var release: Dictionary=late.rows[0]
	var kits: Dictionary=late.rows[1]
	var paced: Dictionary=late.rows[2]
	check(release.delivered<kits.delivered and release.waits.slot==0 and release.waits.material>kits.waits.material,"releasing more cannot replace missing kits: "+str(release.waits))
	check(paced.waits.slot>0 and paced.on_time>kits.on_time,"with kits in stock the release limit is a separate decision")
	var upgrade: Dictionary=wrong.rows[0]
	var capacity: Dictionary=wrong.rows[2]
	check(capacity.on_time>upgrade.on_time and capacity.delivered>upgrade.delivered,"capacity at the queue beats a faster Cutting")
	check(upgrade.waits.stage[1]>upgrade.waits.stage[0],"the queue is at Assembly: "+str(upgrade.waits))

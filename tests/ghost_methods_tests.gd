extends "res://tests/test_case.gd"
## Ghost methods (HC-33, HC-36): one journey in the real game (main.tscn) through the Ghost's method.
##  1. Paired plans: three named plans built from the live business are compared against the Ghost in the
##     Compare saved plans window, all from the same minute over one horizon, without moving the live factory.
##  2. Varied disturbances: the game's paired-trial runner runs the chosen plan against the Ghost under a
##     control case, supplier delay, staffing delay, Assembly outage and rush orders, one at a time and
##     combined. Each pair starts from its own copies (the control pair equals running the two copies by
##     hand), the disturbances change the outcome, and the trials reproduce exactly.
##  3. Adoption with dated evidence: the plan is adopted through the confirm dialog; the live factory takes
##     it, the Ghost keeps the baseline, and the record keeps the adoption minute, the review minute and the
##     trial's forecast next to the baseline.
##  4. Follow-up: the live game runs to the review minute, records what happened, the shift report shows the
##     dated forecast and follow-up, and a save and reload keep the record.
## Transfer to a second case and its score are proved in workshop_guide_tests.gd.

const PlanCompare=preload("res://game/ui/ghost_plan_compare.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const HORIZON=60
const LIMITS={"supplier_delay":24,"staffing_minutes":30,"outage_minutes":40,"rush_orders":2}

var proved: Array[String]=[]

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	if game.shell.is_open(): game.shell.enter_session()
	game.launch_business(1)
	for minute in 6:
		game.model.tick()
		game.ghost.tick()
	await settle()
	var compare=await paired_plans(game)
	if compare!=null:
		await disturbances(game,compare)
		await adoption(game,compare)
		await follow_up(game)
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: ghost methods %d checks: %s." % [checks,"; ".join(proved)])
		quit(0)
	else:
		print("FAIL: %d of %d ghost methods checks failed." % [failures.size(),checks])
		quit(1)

func plans(reference) -> Array:
	var out: Array=[]
	for entry in [["Wide release",6,"Due date"],["Tight release",2,"Due date"],["Value first",4,"High value"]]:
		var copy=reference.copy_model()
		copy.s.cap=entry[1]
		copy.s.policy=entry[2]
		out.append({"name":entry[0],"model":copy})
	return out

func paired_plans(game):
	var live_before: String=JSON.stringify(game.model.s)
	var compare=PlanCompare.new()
	compare.setup(game)
	game.add_child(compare)
	compare.popup_centered(Vector2i(780,520))
	await compare.run_comparison(game.model,plans(game.model),HORIZON)
	var result: Dictionary=compare.result
	check(not result.has("error") and result.get("plans",[]).size()==3,"three named plans are compared against the Ghost: "+str(result.get("error","")))
	if result.has("error") or result.get("plans",[]).size()!=3: return null
	check(result.minutes==HORIZON and result.plans.all(func(row): return int(row.start_state.minute)==int(game.model.s.minute)),"every plan starts at the live minute and runs the same %d minutes" % HORIZON)
	var outcomes: Dictionary={}
	for row in result.plans: outcomes[JSON.stringify(row.metrics)]=true
	check(outcomes.size()>=2,"the plans lead to different results")
	check(JSON.stringify(game.model.s)==live_before,"comparing does not move the live factory")
	check(compare.adopt_picker.visible and compare.adopt_picker.item_count==3,"the window offers each plan for adoption")
	proved.append("three plans compared against the Ghost from one minute over one horizon without touching the live factory")
	return compare

func disturbances(game, compare) -> void:
	var entry: Dictionary=compare.result.plans[1]
	var plan=game.model.copy_model()
	plan.s=entry.start_state.duplicate(true)
	for key in LIMITS: game.experiment_limits[key].value=LIMITS[key]
	game.experiment_minutes.value=HORIZON
	game.experiment_name.text="Tight release under stress"
	game.experiment_hypothesis.text="A tight release keeps more orders on time when supply, crew or Assembly slip."
	game.experiment_followup.text="Check on-time deliveries at the review."
	compare.hide() # the trial runner opens its own dialog; the compare window is modal
	await game.run_experiment(plan,game.ghost)
	compare.popup_centered(Vector2i(780,520))
	compare.show_result(compare.result)
	var result: Dictionary=game.experiment_result
	var names: Array=result.get("trials",[]).map(func(trial): return trial.get("case_name",""))
	check(names==["Control","Supplier delay","Staffing delay","Assembly delay","Rush orders","Combined"],"control, each disturbance alone and all combined are trialled: %s" % [names])
	if names.size()!=6: return
	var control: Dictionary=result.trials[0]
	var by_hand_plan=plan.copy_model()
	var by_hand_ghost=game.ghost.copy_model()
	for minute in HORIZON:
		by_hand_plan.tick()
		by_hand_ghost.tick()
	check(control.plan==Experiment.metrics(by_hand_plan) and control.baseline==Experiment.metrics(by_hand_ghost),"each pair runs from its own copies: the control pair equals running the plan and Ghost by hand")
	check(result.trials.slice(1).any(func(trial): return trial.plan!=control.plan or trial.baseline!=control.baseline),"the disturbances change the outcome")
	var cases: Array[Dictionary]=[]
	for trial in result.trials:
		var case: Dictionary={}
		for key in ["case_name","supplier_delay","staffing_minutes","outage_minutes","rush_orders"]: case[key]=trial[key]
		cases.append(case)
	var again: Dictionary=Experiment.run_cases(plan,game.ghost,"repeat","",HORIZON,cases)
	check(JSON.stringify(again.trials.map(func(trial): return [trial.plan,trial.baseline]))==JSON.stringify(result.trials.map(func(trial): return [trial.plan,trial.baseline])),"the trials reproduce exactly")
	check(result.get("follow_up","")=="Check on-time deliveries at the review." and game.session_panels.report_header.text.contains("GHOST TRIAL REPORT"),"the trial report opens with the follow-up kept")
	proved.append("the chosen plan and the Ghost trialled under a control case, four disturbances alone and combined, independent and reproducible")

func adoption(game, compare) -> void:
	var cap_before: int=int(game.model.s.cap)
	var minute: int=int(game.model.s.minute)
	var entry: Dictionary=compare.result.plans[1]
	game.speed_picker.select(game.speed_picker.get_item_index(60))
	game.set_speed(60)
	game.decision_seen=false
	compare.adopt_picker.select(1)
	compare.confirm_adoption()
	var dialogs: Array=compare.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Adopt factory plan")
	check(dialogs.size()==1,"adopting asks for confirmation")
	if dialogs.is_empty(): return
	dialogs[0].confirmed.emit()
	await settle()
	check(game.speed==1 and game.speed_picker.get_selected_id()==1 and not game.running,"an adopted plan starts paused at 1x")
	check(not game.decision_seen,"adopting a plan does not use up the first-decision pause")
	var record: Dictionary=game.model.s.get("plan_adoption",{})
	check(int(game.model.s.cap)==2 and int(game.ghost.s.cap)==cap_before,"the live factory takes the plan and the Ghost keeps the baseline")
	check(record.get("name","")=="Tight release" and int(record.get("minute",-1))==minute and int(record.get("review_at",-1))==minute+HORIZON,"the adoption is dated: minute %d, review at minute %d" % [minute,minute+HORIZON])
	check(int(record.get("expected_on_time",-1))==int(entry.metrics.on_time) and record.has("baseline_on_time") and record.has("disclosed_cost"),"the record keeps the trial forecast, the baseline and the disclosed cost")
	check(SaveValidation.check_state(game.model.s),"the adopted state is a valid save")
	proved.append("adopted through the confirm dialog with its minute, review minute, forecast and baseline recorded")

func follow_up(game) -> void:
	var record: Dictionary=game.model.s.get("plan_adoption",{})
	if record.is_empty(): return
	game.speed=60
	for frame in 4000:
		if game.model.s.minute>=int(record.review_at): break
		game.running=true
		game._process(0.3)
	game.running=false
	record=game.model.s.plan_adoption
	check(record.has("observed_on_time") and record.has("observed_cash"),"the review minute records what actually happened")
	check(game.model.s.events.any(func(line): return str(line).contains("Adopted plan reached its scheduled review")),"the floor log announces the review")
	game.show_report()
	await settle()
	var text: String=game.report_text.text
	check(text.contains("Adopted plan Tight release at minute %d · review at minute %d" % [int(record.minute),int(record.review_at)]) and text.contains("Follow-up: "),"the shift report shows the dated forecast and follow-up")
	game.save_game(3)
	var saved: Dictionary=game.read_slot(3)
	check(not saved.is_empty() and saved.current.get("plan_adoption",{})==record,"a save keeps the adoption and its follow-up")
	game.restore_save_data(saved)
	check(game.model.s.get("plan_adoption",{})==record,"a reload keeps the adoption and its follow-up")
	proved.append("the review minute records the result, the report shows it against the forecast, and save and reload keep it")

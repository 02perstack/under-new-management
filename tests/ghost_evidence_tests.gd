extends "res://tests/test_case.gd"
## Ghost evidence proofs. The real game (main.tscn) loads an authored workplace case, forks a Ghost
## baseline and changes the plan; the GHOST EVIDENCE clipboard (ghost_evidence_ui.gd, game menu) then shows
## the evidence behind the comparison.
##
## ACC-234 PX-062 HF-31  before and after a run: the inputs that differ, the inputs held fixed, the shared
##                       horizon and each input's provenance (observed, estimated, assumed); a familiar-looking
##                       site is told apart from a calibrated one; which conclusions survive changes in demand,
##                       time studies and staffing.
## ACC-235 PX-063        the linked event timeline filters deliveries, hand-offs and shortages on the plan or
##                       Ghost branch, and a row jumps to its order, resource and floor location.
## ACC-236 PX-068 AUD-10 one input varied around a threshold: tested values, outcomes, the preferred branch and
##                       the untested interval where the recommendation reverses, labelled as tested
##                       sensitivity; a cancelled sweep keeps the live factory unchanged; an exported sweep
##                       reruns to the same result.
## ACC-237 AUD-07        an authored case with a supplier delay and a rush order is saved and reopened, its
##                       events replay on both branches, and the report labels observed, estimated and assumed
##                       inputs.

const Scenario=preload("res://game/sim/scenario_io.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const L=preload("res://game/ui/localization.gd")
const ShiftEvents=preload("res://game/sim/shift_events.gd")

var proved: Array[String]=[]

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	authored_case(game)
	await ledger(game)
	timeline(game)
	await sweep(game)
	invalid_sweep(game)
	spanish(game)
	sweep_horizons(game)
	game.queue_free()
	await settle()
	finish()

func finish() -> void:
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: ghost evidence %d checks: %s." % [checks,"; ".join(proved)])
		quit(0)
	else:
		print("FAIL: %d of %d ghost evidence checks failed." % [failures.size(),checks])
		quit(1)

func authored() -> Dictionary:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.name="Authored incidents"
	data.timeline=[
		{"kind":"supply_delay","minute":28,"material":0,"delay_minutes":10},
		{"kind":"rush_order","minute":35,"order":{"name":"Priority replacement","material":1,"units":2,"due":112,"price":1200,"route":[1,2]}}]
	data.input_sources={"orders":"measured","workers":"measured","process_minutes":"estimate","timeline":"assumption"}
	return data

func page(game) -> String:
	return game.report_text.text

func press(game, text: String) -> bool:
	for node in game.report_links.get_children():
		if node is Button and node.text==text and not node.disabled:
			node.pressed.emit()
			return true
	return false

## A study that takes a while continues over several frames, so its result is read once it has finished.
func study_done(game) -> void:
	while game.experiment_running: await process_frame

func links(game) -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button).map(func(node): return node.text)

func run_both(game, minutes: int) -> void:
	for step in minutes:
		game.model.tick()
		game.ghost.tick()

# ---------------------------------------------------------------- AUD-07

func authored_case(game) -> void:
	var error: String=game.start_workplace_case(JSON.stringify(authored()))
	check(error.is_empty(),"the authored case loads: "+error)
	if game.shell.is_open(): game.shell.enter_session()
	game.model.buy_material(0)
	game.fork_baseline()
	game.model.s.cap=6
	game.save_game(1)
	game.model=null
	game.ghost=null
	game.load_game(1)
	check(game.model!=null and game.ghost!=null and game.model.s.cap==6 and game.ghost.s.cap==4 and game.model.s.timeline.size()==2,"the authored case, its Ghost and the changed plan save and reopen")
	check(game.model.s.workplace.input_sources.timeline=="assumption","the authored provenance survives the reopen")
	run_both(game,60)
	var rows: Array=Report.authored_replay(game.model,game.ghost)
	check(rows.size()==2 and rows.all(func(row): return row.plan==row.ghost and row.plan!="not replayed" and row.plan!="pending"),"both authored events replay on both branches: "+str(rows))
	check(rows[0].plan.begins_with("Supplier delay:") and rows[1].plan.begins_with("Rush order received: Priority replacement"),"the replayed events are the authored supplier delay and rush order")
	game.handle_game_menu(13)
	check(page(game).contains("AUTHORED EVENTS ON BOTH BRANCHES") and page(game).contains("08:35 · rush_order · plan: Rush order received: Priority replacement"),"the evidence page lists the authored events per branch")
	var report: Dictionary=Report.capture(game.model,game.ghost,{"minutes":60})
	var html: String=Report.html(report)
	check(html.contains("<th scope=\"row\">Orders (demand)</th><td>observed</td>") and html.contains("<th scope=\"row\">Process times</th><td>estimated</td>")
		and html.contains("<th scope=\"row\">Scheduled supply and demand events</th><td>assumed</td>") and html.contains("<th scope=\"row\">Starting cash</th><td>assumed (game default)</td>"),
		"the report labels observed, estimated and assumed inputs")
	check(html.contains("Authored events replayed on both branches"),"the report lists the replayed authored events")
	proved.append("ACC-237 authored case saved, reopened, replayed on both branches; report provenance")

# ---------------------------------------------------------------- PX-062 HF-31

func ledger(game) -> void:
	var before: Dictionary=Experiment.input_ledger(game.model,game.ghost,60)
	check(before.differing==["WIP cap"] and before.details.has("WIP cap: 4 → 6"),"the inputs that differ: "+str(before.differing)+" "+str(before.details))
	check(before.held_fixed.has("Orders (demand)") and before.held_fixed.has("Crew and qualifications") and before.held_fixed.size()==Experiment.INPUT_GROUPS.size()-1,"every other input is held fixed")
	check(before.horizon=={"start":60,"minutes":60,"end":120,"kind":"fixed horizon"},"the horizon is shared and fixed: "+str(before.horizon))
	check(before.calibration=="partly calibrated: 2 of 3 key inputs observed","an estimated time study keeps the site partly calibrated")
	run_both(game,30)
	var after: Dictionary=Experiment.input_ledger(game.model,game.ghost,30)
	check(after.differing.has("WIP cap") and after.horizon.start==90,"after a run the ledger still names the changed input and its new horizon")
	var familiar=Scenario.parse(Scenario.template()).model
	check(Experiment.calibration(familiar)=="familiar-looking site: no key input is observed, so results are illustrative","the stock workshop is a familiar-looking site, not a calibrated model")
	var measured: Dictionary=JSON.parse_string(Scenario.template())
	measured.input_sources={"orders":"measured","workers":"measured","process_minutes":"measured"}
	check(Experiment.calibration(Scenario.parse(JSON.stringify(measured)).model)=="calibrated model: demand, crew and process times are observed","measured demand, crew and time study make a calibrated model")
	# G-185: a player reads what differs; where each input comes from is on the page of a trainer.
	game.ghost_evidence.show_evidence()
	check(page(game).contains("Differs: WIP cap") and not page(game).contains("PROVENANCE") and not page(game).contains("calibrated"),"a player's page leaves the provenance out")
	game.shell.settings.set_value("gameplay","trainer_controls",true)
	game.ghost_evidence.show_evidence()
	var text: String=page(game)
	game.shell.settings.set_value("gameplay","trainer_controls",false)
	check(text.contains("Differs: WIP cap") and text.contains("  WIP cap: 4 → 6") and text.contains("Held fixed: Site boundary and dock points") and text.contains("Horizon: fixed horizon, 09:30 to"),"the evidence page shows differing, held-fixed inputs and the horizon")
	check(text.contains("  Orders (demand): observed") and text.contains("  Process times: estimated") and text.contains("  Scheduled supply and demand events: assumed"),"the evidence page labels each input's provenance")
	check(press(game,"Check which conclusions survive"),"check robustness from the evidence page")
	await study_done(game)
	var survival: Dictionary=game.ghost_evidence.survival
	check(survival.rows.size()==3 and survival.rows.map(func(row): return row.factor)==["rush_orders","time_study_percent","staffing_minutes"],"conclusions are checked against demand, time studies and staffing")
	check(survival.rows.all(func(row): return row.preferences.size()==row.values.size()),"each tested value has a preferred branch")
	check(page(game).contains("Extra rush orders (demand) 0, 2:") and (page(game).contains("survives") or page(game).contains("does not survive")),"the page says which conclusions survive")
	proved.append("ACC-234 differing, held fixed, horizon and provenance before and after; calibration; surviving conclusions")

# ---------------------------------------------------------------- PX-063

func timeline(game) -> void:
	check(Report.event_kind("Assembly failed after completing its batch.")=="outage","machine failure is classified as an outage")
	var snapshot=game.model.copy_model()
	var recorded_cell: Array=snapshot.s.stations[0].cell.duplicate()
	snapshot.log_event("Assembly failed after completing its batch.",{"order":0,"resource":"Recorded machine","cell":recorded_cell})
	snapshot.s.stations[0].cell=[0,0]
	var recorded: Dictionary=Report.event_timeline(snapshot).back()
	check(recorded.order==0 and recorded.resource=="Recorded machine" and recorded.cell==recorded_cell,"historical outage links keep their recorded order, resource and location after the floor changes")
	check(ShiftEvents.valid_state(snapshot.s),"recorded event context validates")
	snapshot.s.event_history.back().cell=["bad",0]
	check(not ShiftEvents.valid_state(snapshot.s),"malformed event coordinates are rejected")
	var rows: Array=Report.event_timeline(game.model)
	check(rows.size()>10,"the plan has a linked timeline")
	var handoffs: Array=Report.filter_timeline(rows,["handoff"])
	var deliveries: Array=Report.filter_timeline(rows,["delivery"])
	var shortages: Array=Report.filter_timeline(rows,["shortage"])
	check(not handoffs.is_empty() and handoffs.all(func(row): return row.kind=="handoff"),"hand-offs filter")
	check(shortages.any(func(row): return row.text.begins_with("Supplier delay:")) and not shortages.any(func(row): return row.text.ends_with("issued from inventory.")),"the supplier delay is a shortage event: "+str(shortages.map(func(r): return r.text)))
	check(deliveries.all(func(row): return row.kind=="delivery"),"deliveries filter")
	var handoff: Dictionary=handoffs.back()
	check(handoff.order>=0 and handoff.worker>=0 and handoff.cell.size()==2,"a hand-off names its order, worker and cell: "+str(handoff))
	game.ghost_evidence.show_evidence()
	check(press(game,"Show hand-offs"),"filter from the evidence page")
	check(page(game).contains("TIMELINE · Plan · Hand-offs · %d events" % handoffs.size()),"the page shows the filtered timeline")
	var jump_link: String="Jump to %s: %s" % [L.clock(int(handoff.minute)),handoff.order_name]
	check(links(game).has(jump_link),"each timeline row offers a jump: "+jump_link)
	game.tracked_order=-1
	check(press(game,jump_link),"jump from the timeline row")
	check(game.tracked_order==handoff.order and game.selected_worker==handoff.worker,"the jump tracks the order and selects the resource")
	check(game.from_screen(game.size*0.5)==Vector2i(int(handoff.cell[0]),int(handoff.cell[1])),"the jump centres the camera on the floor location")
	check(not game.report_panel.visible,"the jump returns to the floor")
	var began: Array=rows.filter(func(row): return row.text.contains(" began ") and row.station>=0)
	check(not began.is_empty(),"processing events name their station")
	var result: Dictionary=game.jump_to_event(began.back())
	check(result.station==began.back().station and result.centre==Vector2i(int(began.back().cell[0]),int(began.back().cell[1])),"a station event jumps to its machine: "+str(result))
	game.ghost_evidence.show_evidence()
	check(press(game,"Show the Ghost timeline") and page(game).contains("TIMELINE · Ghost · Hand-offs"),"the Ghost branch has its own timeline")
	game.ghost_evidence.set_branch("plan")
	game.ghost_evidence.set_filter("")
	# PX-063: a supplier-delay shortage and a machine outage name no order, yet each row links to the order it
	# holds up and the resource behind it, and jumps there.
	var delay: Dictionary=shortages.filter(func(row): return row.text.begins_with("Supplier delay:"))[0]
	check(delay.order>=0 and not str(delay.resource).is_empty() and delay.cell.size()==2,"the supplier delay links an order, a resource and the dock: "+str(delay))
	var jumped: Dictionary=game.jump_to_event(delay)
	check(jumped.order==delay.order and jumped.centre==Vector2i(int(delay.cell[0]),int(delay.cell[1])),"the shortage row jumps to its order and the dock")
	var broken=game.model.copy_model()
	var open: Array=broken.s.jobs.filter(func(job): return not broken.OrderStatus.is_finished(job) and not job.has("component_for"))
	check(not open.is_empty(),"an order is still open to be held up")
	if open.is_empty(): return
	var needed: Array=broken.s.stations.filter(func(s): return int(s.kind)==int(open[0].get("stage",0)))
	var station: Dictionary=needed[0] if not needed.is_empty() else broken.s.stations[0]
	var index: int=broken.s.stations.find(station)
	broken.log_event("%s broke down." % broken.station_name(station))
	var outage: Dictionary=Report.event_timeline(broken).back()
	check(outage.kind=="outage" and outage.station==index and outage.order>=0 and outage.resource==broken.station_name(station),"the outage row links its machine and the order it holds up: "+str(outage))
	game.selected_station=-1
	jumped=game.jump_to_event(outage)
	check(jumped.station==index and jumped.order==outage.order and jumped.centre==Vector2i(int(station.cell[0]),int(station.cell[1])),"the outage row jumps to its machine and order")
	proved.append("ACC-235 PX-063 filtered linked timeline on both branches; jump to order, resource and floor, including shortage and outage rows")

# ---------------------------------------------------------------- PX-068 AUD-10

func sweep(game) -> void:
	var error: String=game.start_workplace_case(Scenario.template())
	check(error.is_empty(),"the comparison workshop loads")
	game.fork_baseline()
	game.model.s.cap=6
	var live: Dictionary=game.model.s.duplicate(true)
	var ghost_live: Dictionary=game.ghost.s.duplicate(true)
	var calls: Array=[0]
	var cancelled: Dictionary=game.ghost_evidence.run_sweep("rush_orders",func():
		calls[0]+=1
		return calls[0]>2)
	check(cancelled.cancelled and cancelled.trials.size()==2,"a sweep cancels between tested values and keeps the finished ones")
	check(game.model.s==live and game.ghost.s==ghost_live,"cancelling leaves the live plan and Ghost unchanged")
	game.ghost_evidence.show_evidence()
	check(page(game).contains("Cancelled: only the values above were tested."),"the page says the sweep was cancelled")
	check(press(game,"Vary extra rush orders (demand)"),"vary one input from the evidence page")
	await study_done(game)
	var result: Dictionary=game.ghost_evidence.sweep
	check(result.values==[0,1,2,3] and result.trials.size()==4 and not result.cancelled,"every tested value ran")
	check(result.reversals.size()==1 and result.reversals[0].between==[0,1] and result.reversals[0].from=="tie" and result.reversals[0].to=="Ghost preferred","the recommendation reverses between 0 and 1 extra rush orders: "+str(result.reversals))
	var text: String=page(game)
	check(text.contains("Extra rush orders (demand) · 2h 0m · tested sensitivity, not a probability"),"the sweep is labelled as a tested sensitivity, not a probability")
	check(text.contains("  0: on time plan ") and text.contains("  3: on time plan "),"the page lists each tested value's outcome")
	check(text.contains("Reverses between 0 and 1: tie, then Ghost preferred.") and text.contains("the reversal lies between 0 and 1; values inside that interval were not tested"),"the page shows where the recommendation reverses and its uncertainty")
	var exported: Dictionary=JSON.parse_string(JSON.stringify(result))
	var rerun: Dictionary=Experiment.rerun_sweep(exported)
	check(not rerun.has("error") and rerun.trials.map(func(t): return [t.value,t.preferred,t.on_time_difference,t.cash_difference])==result.trials.map(func(t): return [t.value,t.preferred,t.on_time_difference,t.cash_difference]),
		"an exported sweep reruns to the same result: "+str(rerun.get("error","")))
	var one: Dictionary=Experiment.threshold_sweep(game.model,game.ghost,"supplier_delay",[0,16],60)
	check(one.trials.all(func(t): return t.plan.has("on_time")) and one.reversals.is_empty(),"another factor varied alone leaves the recommendation unchanged")
	proved.append("ACC-236 one-factor threshold sweep with reversal interval, cancel and reproducible rerun")

func spanish(game) -> void:
	L.select_locale("es")
	game.ghost_evidence.show_evidence()
	var text: String=page(game)
	check(text.begins_with("PRUEBAS DE GHOST · "+L.clock(int(game.model.s.minute))) and text.contains("Difiere: Límite de WIP") and text.contains("DÓNDE SE INVIERTE LA RECOMENDACIÓN") and text.contains("Se invierte entre 0 y 1: empate, después Ghost preferido."),"the evidence page is in Spanish: "+text.left(300))
	var literal=RegEx.create_from_string("L\\.(?:t|f)\\(\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
	var missing: Array=[]
	for path in ["game/ui/ghost_evidence_ui.gd","game/ui/floor_hud.gd"]:
		for found in literal.search_all(FileAccess.get_file_as_string("res://"+path)):
			var literal_text: String=found.get_string(1).replace("\\n","\n").replace("\\\"","\"")
			if not L.has_spanish(literal_text): missing.append(literal_text)
	for group in Experiment.INPUT_GROUPS: if not L.has_spanish(group[0]): missing.append(group[0])
	for label in Experiment.SWEEP_FACTORS.values(): if not L.has_spanish(label): missing.append(label)
	check(missing.is_empty(),"every evidence string has Spanish: "+str(missing))
	L.select_locale("en")
	proved.append("Spanish evidence page")

## WIM-GHOST-REF-002: out-of-range or non-integer sweep values are refused and leave both branches untouched.
func invalid_sweep(game) -> void:
	var live_before: Dictionary=game.model.s.duplicate(true)
	var baseline_before: Dictionary=game.ghost.s.duplicate(true)
	for value in [-1,221,1.5,"invalid"]:
		var result: Dictionary=Experiment.begin_sweep(game.model,game.ghost,"supplier_delay",[value],30)
		check(result.has("error"),"Ghost: reject invalid supplier-delay sample "+str(value))
	var valid: Dictionary=Experiment.begin_sweep(game.model,game.ghost,"supplier_delay",[0,220],30)
	check(not valid.has("error"),"Ghost: valid boundary samples still accepted")
	check(game.model.s==live_before and game.ghost.s==baseline_before,"Ghost: input validation does not mutate either live state")

## WIM-GHOST-REF-002: a horizon cut short by the shift reports the minutes actually run, tested values are
## ordered, and branches that ran unequal horizons are not compared.
func sweep_horizons(game) -> void:
	var error: String=game.start_workplace_case(Scenario.template())
	check(error.is_empty(),"the comparison workshop loads for horizon checks")
	game.fork_baseline()
	game.model.s.minute=game.model.shift_limit()-10
	game.ghost.s.minute=game.ghost.shift_limit()-10
	var cut: Dictionary=Experiment.threshold_sweep(game.model,game.ghost,"supplier_delay",[32,0,16],30)
	check(not cut.has("error") and cut.trials.all(func(t): return t.plan_minutes==10 and t.baseline_minutes==10),"Ghost: a truncated sweep reports the 10 minutes actually run, not the 30 requested: "+str(cut.trials.map(func(t): return [t.get("plan_minutes"),t.get("baseline_minutes")])))
	check(cut.values==[0,16,32] and cut.trials.map(func(t): return t.value)==[0,16,32],"Ghost: unordered tested values run in ascending order: "+str(cut.trials.map(func(t): return t.value)))
	game.ghost.s.minute=game.ghost.shift_limit()-5
	var uneven: Dictionary=Experiment.threshold_sweep(game.model,game.ghost,"supplier_delay",[0,16],30)
	check(uneven.trials.all(func(t): return t.unmatched and t.preferred==0) and uneven.reversals.is_empty(),"Ghost: unequal horizons prefer neither branch: "+str(uneven.trials.map(func(t): return [t.get("plan_minutes"),t.get("baseline_minutes"),t.preferred])))
	game.ghost_evidence.sweep=uneven
	var uneven_text: String="\n".join(game.ghost_evidence.sweep_lines())
	check(uneven_text.contains("Not comparable: plan ran 10 min, baseline 5 min") and not uneven_text.contains("tie"),"Ghost: the page says an unmatched trial is not comparable instead of a tie: "+uneven_text)
	check(uneven_text.contains("No tested value could be compared: the branches ran for different lengths.") and not uneven_text.contains("holds across every tested value"),"Ghost: an all-unmatched sweep does not claim the preferred plan holds: "+uneven_text)
	var mixed: Dictionary=cut.duplicate(true)
	mixed.trials[0].unmatched=true
	mixed.reversals=[]
	game.ghost_evidence.sweep=mixed
	var mixed_text: String="\n".join(game.ghost_evidence.sweep_lines())
	check(mixed_text.contains("The preferred plan holds across every comparable tested value; 1 not comparable."),"Ghost: a partly unmatched sweep qualifies the claim: "+mixed_text)
	proved.append("WIM-GHOST-REF-002 truncated horizon, ordered values and unmatched horizons")

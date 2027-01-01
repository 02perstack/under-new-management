extends RefCounted

## Experiments panel: trial setups, factory variants, comparison import/export, tooling trials,
## experiment runs, decisions and the experiment archive.
## Split from main.gd (pure refactor): `main` is the floor scene (main.gd); every
## main.gd member is reached through it. Callers outside keep using main.gd, which forwards.

const Model = preload("res://game/sim/simulation.gd")
const SandboxReplay=preload("res://game/sim/sandbox_replay.gd")
const Exchange = preload("res://game/ui/document_exchange.gd")
const GhostVariants = preload("res://game/sim/ghost_variants.gd")
const Experiment = preload("res://game/sim/experiment.gd")
const ExperimentReport = preload("res://game/sim/experiment_report.gd")
const UiTheme = preload("res://game/ui/ui_theme.gd")
const TEAL = UiTheme.TEAL_DARK
const L = preload("res://game/ui/localization.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const GhostPlanCompare=preload("res://game/ui/ghost_plan_compare.gd")
const OwnTest=preload("res://game/ui/own_experiment.gd")

var main
var expect_break: CheckBox
var teaches: LineEdit
var own_line: Label
var draft: Dictionary={} ## #1560: what the learner typed on the page for a test of their own
var own: Dictionary={} ## and the finished test that the next run answers, {} for a run without one
var earlier_pick: OptionButton
var earlier: Array[Dictionary]=[] ## #1831: the trials of this visit, newest last, that a later one can build on


func _init(host) -> void:
	main=host


func make_experiment_panel() -> void:
	main.experiment_panel=PanelContainer.new()
	main.experiment_panel.position=Vector2(365,255)
	main.experiment_panel.custom_minimum_size=Vector2(710,235)
	main.experiment_panel.add_theme_stylebox_override("panel",main.box_style(UiTheme.PANEL_DARK,TEAL))
	main.ui.add_child(main.experiment_panel)
	main.experiment_panel.position=Vector2(365,160)
	var scroll=ScrollContainer.new()
	# #62: ends above the status line of a small window, like the other desks.
	scroll.custom_minimum_size=Vector2(710,545)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	main.experiment_panel.add_child(scroll)
	var content=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	var title=Label.new()
	title.text="GHOST EXPERIMENT\nEnable one stress to isolate it or combine stresses.\nChoose how many minutes to run each pair."
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(title)
	own_line=Label.new()
	own_line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(own_line)
	main.experiment_name=LineEdit.new()
	main.experiment_name.placeholder_text="Experiment name"
	main.experiment_name.max_length=60
	content.add_child(main.experiment_name)
	main.experiment_hypothesis=LineEdit.new()
	main.experiment_hypothesis.placeholder_text="Prediction: what will the change improve?"
	main.experiment_hypothesis.max_length=160
	content.add_child(main.experiment_hypothesis)
	expect_break=CheckBox.new()
	expect_break.text="I expect this trial to break (a planned failure)"
	content.add_child(expect_break)
	teaches=LineEdit.new()
	teaches.placeholder_text="What should the break teach?"
	teaches.max_length=160
	teaches.hide()
	content.add_child(teaches)
	expect_break.toggled.connect(func(on: bool): teaches.visible=on)
	earlier_pick=OptionButton.new()
	content.add_child(earlier_pick)
	main.experiment_minutes=SpinBox.new()
	main.experiment_minutes.min_value=1
	main.experiment_minutes.max_value=220
	main.experiment_minutes.value=60
	content.add_child(main.experiment_minutes)
	for factor in [
		["supplier_delay","Delay outstanding deliveries",120],
		["staffing_minutes","Delay first worker's next assignment",120],
		["outage_minutes","Block new assignments at first Assembly",120],
		["rush_orders","Add rush orders",8]
	]:
		var row=HBoxContainer.new()
		var label=Label.new()
		label.text=factor[1]
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		row.add_child(label)
		var field=SpinBox.new()
		field.max_value=factor[2]
		row.add_child(field)
		content.add_child(row)
		main.experiment_limits[factor[0]]=field
	main.experiment_followup=LineEdit.new()
	main.experiment_followup.placeholder_text="Follow-up measure to check after this trial (optional)"
	main.experiment_followup.max_length=160
	content.add_child(main.experiment_followup)
	var run_button=Button.new()
	run_button.text="Run paired trials"
	run_button.pressed.connect(run_experiment)
	content.add_child(run_button)
	var presets=HBoxContainer.new()
	content.add_child(presets)
	for choice in [["Save trial setup",true],["Load trial setup",false]]:
		var button=Button.new()
		button.text=choice[0]
		var save_setup: bool=choice[1]
		button.pressed.connect(func(): open_trial_setups(save_setup))
		presets.add_child(button)
	var variants=HBoxContainer.new()
	content.add_child(variants)
	for choice in [["Save factory comparison",true],["Run saved comparison",false]]:
		var button=Button.new()
		button.text=choice[0]
		var save_variant: bool=choice[1]
		button.pressed.connect(func(): open_factory_variants(save_variant))
		variants.add_child(button)
	var import_button=Button.new()
	import_button.text="Replay exported comparison"
	import_button.pressed.connect(open_comparison_import)
	variants.add_child(import_button)
	var compare_plans=Button.new()
	compare_plans.text="Compare multiple saved plans"
	compare_plans.pressed.connect(func(): GhostPlanCompare.open(main))
	content.add_child(compare_plans)
	var back=Button.new()
	back.name="ExperimentBack"
	back.text="Back to report"
	back.pressed.connect(func(): main.experiment_panel.hide(); main.report_dialogs.show_report())
	content.add_child(back)
	main.experiment_panel.hide()


func open_comparison_import() -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title="Replay exported comparison"
	dialog.ok_button_text="Replay"
	dialog.dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var source=TextEdit.new()
	source.tab_input_mode=false # Tab goes on to the next control, so the keyboard is never stuck here
	source.custom_minimum_size=Vector2(560,170)
	source.placeholder_text="Open or paste JSON from a Ghost experiment to replay its trial."
	body.add_child(source)
	var feedback=Label.new()
	feedback.custom_minimum_size.x=560
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	feedback.text="A shift-close export records outcomes. Export a trial from Ghost to replay it."
	body.add_child(feedback)
	var browse=Button.new()
	browse.text="Open JSON file…"
	browse.pressed.connect(func(): Exchange.open_json(dialog,GhostVariants.MAX_BYTES,func(result: Dictionary):
		if result.has("error"): feedback.text=result.error
		else: source.text=result.text
	))
	body.add_child(browse)
	dialog.confirmed.connect(func():
		var saved=GhostVariants.read_comparison(source.text)
		if saved.has("error"):
			feedback.text=saved.error
			return
		dialog.queue_free()
		await main.get_tree().process_frame
		run_experiment(saved.plan,saved.baseline,saved)
	)
	Dialogs.present(main,dialog)


func open_factory_variants(write: bool) -> void:
	if write:
		var title=main.experiment_name.text.strip_edges()
		if title.is_empty():
			main.refuse("Name the comparison first.")
			return
		var error=GhostVariants.save_variant(title,main.model,main.ghost)
		main.answer(error,L.f("Factory comparison saved: %s",[title]))
		return
	var names=GhostVariants.list_variants()
	if names.is_empty():
		main.refuse("Save a named factory comparison first.")
		return
	var dialog=ConfirmationDialog.new()
	dialog.title="Run saved factory comparison"
	dialog.ok_button_text="Run comparison"
	var picker=OptionButton.new()
	for title in names: picker.add_item(title)
	dialog.add_child(picker)
	dialog.confirmed.connect(func():
		var title=picker.get_item_text(picker.selected)
		var saved=GhostVariants.load_variant(title)
		dialog.queue_free()
		if saved.has("error"):
			main.set_status(saved.error)
			return
		await main.get_tree().process_frame
		main.experiment_name.text=title
		run_experiment(saved.plan,saved.baseline)
	)
	Dialogs.present(main,dialog,Vector2i(440,120))


func open_trial_setups(write: bool) -> void:
	var file=ConfigFile.new()
	var path="user://ghost_trial_setups.cfg"
	var load_result=file.load(path)
	if load_result!=OK and load_result!=ERR_FILE_NOT_FOUND:
		main.refuse("The trial setup file could not be read.")
		return
	if write:
		var title=main.experiment_name.text.strip_edges()
		if title.is_empty():
			main.set_status("Name the trial before saving its setup.")
			return
		file.set_value(title,"hypothesis",main.experiment_hypothesis.text)
		file.set_value(title,"follow_up",main.experiment_followup.text)
		file.set_value(title,"teaches",teaches.text if expect_break.button_pressed else "")
		file.set_value(title,"minutes",int(main.experiment_minutes.value))
		for key in main.experiment_limits:
			file.set_value(title,key,int(main.experiment_limits[key].value))
		main.set_status(L.f("Trial setup saved: %s",[title]) if file.save(path)==OK else "Could not save the trial setup.")
		return
	if file.get_sections().is_empty():
		main.refuse("Save a named trial setup first.")
		return
	var dialog=ConfirmationDialog.new()
	dialog.title="Load trial setup"
	dialog.ok_button_text="Apply setup"
	var picker=OptionButton.new()
	for title in file.get_sections(): picker.add_item(title)
	dialog.add_child(picker)
	dialog.confirmed.connect(func():
		var title=picker.get_item_text(picker.selected)
		main.experiment_name.text=title
		main.experiment_hypothesis.text=str(file.get_value(title,"hypothesis",""))
		main.experiment_followup.text=str(file.get_value(title,"follow_up",""))
		teaches.text=str(file.get_value(title,"teaches",""))
		expect_break.button_pressed=not teaches.text.is_empty()
		main.experiment_minutes.value=float(file.get_value(title,"minutes",60))
		for key in main.experiment_limits:
			main.experiment_limits[key].value=float(file.get_value(title,key,0))
		dialog.queue_free()
	)
	Dialogs.present(main,dialog,Vector2i(420,120))


## Why no trial can start now, "" when one can.
func trial_refusal() -> String:
	if main.ghost==null or not main.model.s.has("supply") or not main.ghost.s.has("supply"): return "Start a new business campaign with a Ghost to run trials."
	if GhostPlanCompare.remaining_minutes(main.model)<=0 or main.model.s.minute!=main.ghost.s.minute or main.model.shift_start()!=main.ghost.shift_start(): return "Trials require two aligned timelines before shift close."
	return ""


func open_experiment() -> void:
	var refusal: String=trial_refusal()
	if not refusal.is_empty():
		main.set_status(refusal)
		return
	main.experiment_minutes.max_value=mini(GhostPlanCompare.remaining_minutes(main.model),Model.SHIFT_LENGTH)
	own_line.visible=not own.is_empty()
	own_line.text="" if own.is_empty() else L.f("Your question: %s",[own.question])
	main.experiment_hypothesis.visible=own.is_empty() # what the learner expected was written before the choices, and stays
	main.report_panel.hide()
	# #231: these fields have no caption a screen reader ties to them, so each gets a name in the shown language.
	earlier_pick.clear()
	earlier_pick.add_item(L.t("Builds on no earlier trial"))
	for trial in earlier: earlier_pick.add_item(L.f("Builds on: %s, minute %d",[trial.title,trial.start]))
	earlier_pick.visible=not earlier.is_empty()
	for field in [main.experiment_name,main.experiment_hypothesis,main.experiment_followup,teaches]: field.accessibility_name=L.t(field.placeholder_text)
	main.experiment_minutes.accessibility_name=L.t("Minutes per run")
	main.experiment_minutes.suffix="min"
	for key in main.experiment_limits:
		main.experiment_limits[key].accessibility_name=L.t(main.experiment_limits[key].get_parent().get_child(0).text)
		main.experiment_limits[key].suffix=L.t("orders") if key=="rush_orders" else "min"
	main.experiment_panel.show()


func open_tooling_project() -> void:
	var index: int=main.selected_station
	if index<0 or index>=main.model.s.stations.size():
		main.refuse("Select a Cutting or Assembly machine first.")
		return
	var station: Dictionary=main.model.s.stations[index]
	if station.kind==Model.INSPECTION:
		main.set_status("Select a Cutting or Assembly machine that uses changeovers.")
		return
	var measured: Dictionary=station.get("changeover_observation",{})
	var trial: Dictionary=station.get("tooling_trial",{})
	var dialog=ConfirmationDialog.new()
	dialog.title=L.f("Quick-change tooling · %s",[L.dynamic(main.model.station_name(station))])
	dialog.dialog_text=L.dynamic("Observed baseline: %d changes, %dm total.\nInstallation costs $360 and takes the machine offline for 12m.\nFollow-up measures changeovers from the next shift." % [measured.get("count",0),measured.get("minutes",0)])
	if not trial.is_empty():
		dialog.dialog_text+=L.f("\nGhost tested %dm from minute %d: %+d on-time deliveries, %s closing cash.",[trial.minutes,trial.start,trial.on_time_delta,L.signed_money(int(trial.cash_delta))])
	var compare_action=dialog.add_button("Trial against Ghost",true,"trial")
	compare_action.disabled=measured.get("count",0)==0 or main.model.shift_ended() or station.get("quick_setup",false)
	dialog.ok_button_text="Adopt tooling"
	dialog.get_ok_button().theme_type_variation="AccentButton"
	dialog.get_ok_button().disabled=trial.is_empty() or station.get("quick_setup",false)
	dialog.custom_action.connect(func(_action):
		dialog.queue_free()
		await main.get_tree().process_frame
		run_tooling_trial(index)
	)
	dialog.confirmed.connect(func():
		main.set_status(main.model.improve_changeover(index))
		dialog.queue_free()
		main.refresh()
	)
	Dialogs.present(main,dialog)


func run_tooling_trial(index: int) -> void:
	if index<0 or index>=main.model.s.stations.size(): return
	var plan=main.model.copy_model()
	var result: String=plan.improve_changeover(index)
	if not plan.s.stations[index].get("quick_setup",false) or main.model.s.stations[index].get("quick_setup",false):
		main.refuse(result)
		return
	var minutes: int=mini(90,GhostPlanCompare.remaining_minutes(main.model))
	if minutes<=12:
		main.set_status("Leave more than 12 minutes in this shift to trial the installation.")
		return
	var live_model=main.model
	var station: Dictionary=main.model.s.stations[index]
	var setup={"cases":Experiment.configured_cases({}),"trial":{"minutes":minutes,
		"title":L.f("Quick-change tooling · %s",[L.dynamic(main.model.station_name(station))]),"hypothesis":"Shorter setups can recover the installation time and cost."}}
	main.business_panel.hide()
	run_experiment(plan,main.model,setup,func(outcome: Dictionary):
		if main.model!=live_model or index>=main.model.s.stations.size() or not is_same(station,main.model.s.stations[index]): return
		var comparison: Dictionary=outcome.trials[0]
		main.model.record_tooling_trial(index,{"minutes":outcome.minutes,"start":outcome.start,
			"on_time_delta":comparison.plan.on_time-comparison.baseline.on_time,
			"cash_delta":comparison.plan.cash-comparison.baseline.cash})
		main.set_status("Tooling trial saved. Reopen the project in Business to adopt it.")
	)


func run_experiment(source_plan=null, source_baseline=null, replay: Dictionary={}, finished: Callable=Callable()) -> void:
	if main.experiment_running: return
	var own_floor: bool=source_plan==null # a saved comparison does not answer the learner's question about this floor
	if own_floor: source_plan=main.model
	if source_baseline==null: source_baseline=main.ghost
	if source_baseline==null or source_plan.s.minute!=source_baseline.s.minute or source_plan.shift_ended():
		main.set_status("Trials require aligned timelines before shift close.")
		return
	main.running=false
	var title=main.experiment_name.text.strip_edges()
	if title.is_empty(): title="Paired operating experiment"
	var limits: Dictionary={}
	for key in main.experiment_limits: limits[key]=int(main.experiment_limits[key].value)
	var cases=Experiment.configured_cases(limits)
	var minutes=mini(int(main.experiment_minutes.value),GhostPlanCompare.remaining_minutes(source_plan))
	if minutes<=0:
		main.set_status("The saved comparison has no time left in its trial window.")
		return
	var follow_up=main.experiment_followup.text.strip_edges()
	var hypothesis=main.experiment_hypothesis.text
	var planned: Dictionary={}
	if not replay.has("cases"):
		if expect_break.button_pressed:
			var refusal: String=Experiment.planned_refusal(source_plan,teaches.text)
			if not refusal.is_empty():
				main.refuse(refusal)
				return
			planned.teaches=teaches.text
		if own_floor and not own.is_empty():
			planned.test=own
			hypothesis=own.expects
		if earlier_pick.selected>0: planned.builds_on=earlier[earlier_pick.selected-1]
	if replay.has("cases"):
		cases=replay.cases
		minutes=replay.trial.minutes
		title=str(replay.trial.get("title",title))
		hypothesis=str(replay.trial.get("hypothesis",""))
		follow_up=str(replay.trial.get("follow_up",""))
		planned=replay.trial
	var plan=source_plan.copy_model()
	var baseline=source_baseline.copy_model()
	var result=Experiment.begin_run(plan,baseline,title,hypothesis,minutes,cases,planned)
	main.experiment_running=true
	var dialog=AcceptDialog.new()
	dialog.title="Running paired trials"
	dialog.ok_button_text="Cancel"
	var cancelled=[false]
	dialog.confirmed.connect(func(): cancelled[0]=true)
	dialog.canceled.connect(func(): cancelled[0]=true)
	main.add_child(dialog)
	dialog.dialog_text=L.f("Preparing %d paired trials…",[cases.size()])
	dialog.popup_centered(Vector2i(400,110))
	await main.get_tree().process_frame
	var slice_started=Time.get_ticks_usec()
	for index in cases.size():
		var pair=Experiment.prepare_pair(plan,baseline,cases[index])
		for step in minutes:
			if cancelled[0]: break
			pair.plan.tick()
			pair.baseline.tick()
			if Time.get_ticks_usec()-slice_started>=6000 or (index==0 and step==0):
				dialog.dialog_text=L.f("Trial %d of %d · minute %d of %d",[index+1,cases.size(),step+1,minutes])
				await main.get_tree().process_frame
				slice_started=Time.get_ticks_usec()
		if cancelled[0]: break
		Experiment.append_trial(result,cases[index],pair)
	dialog.hide()
	dialog.queue_free()
	main.experiment_running=false
	if cancelled[0]:
		main.set_status("Trial cancelled.")
		return
	main.experiment_plan=plan
	main.experiment_baseline=baseline
	main.experiment_result=Experiment.finish_run(result)
	earlier.append({"title":title.left(60),"start":int(result.start)})
	if earlier.size()>20: earlier.pop_front()
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("GHOST TRIAL REPORT")
	main.experiment_result["follow_up"]=follow_up
	if finished.is_valid(): finished.call(main.experiment_result)
	if planned.has("test") and not replay.has("cases"):
		var unsaved: String=OwnTest.Log.add(Experiment.own_outcome(main.experiment_result))
		if not unsaved.is_empty(): main.set_status(unsaved)
		own={}
		draft={}
		main.experiment_name.clear() # it was the question
	if main.experiment_result.has("test"): main.report_dialogs.report_link(L.t("My earlier tests"),func(): OwnTest.show_log(self))
	var lines: Array[String]=[title,L.f("From minute %d · %dm per trial",[main.experiment_result.start,main.experiment_result.minutes]),"Supply / Crew / Assembly delay   ·   Rush   ·   On time   ·   Open   ·   Cash delta"]
	for trial in main.experiment_result.trials:
		lines.append("%2dm / %2dm / %2dm       ·       %d       ·       %d / %d       ·       %d / %d       ·       %s" % [
			trial.supplier_delay,trial.staffing_minutes,trial.outage_minutes,trial.rush_orders,trial.plan.on_time,trial.baseline.on_time,trial.plan.open,trial.baseline.open,L.signed_money(int(trial.plan.cash-trial.baseline.cash))])
	var sensitivity: Dictionary=main.experiment_result.sensitivity
	if main.experiment_result.equipment_stress: lines.append("Assembly delay blocks new assignments. Active batches continue.")
	var shown: Array[String]=[]
	for trial in main.experiment_result.trials:
		for target in trial.targets:
			var line: String=L.f("Absent worker · plan %s · Ghost %s" if target.stress=="absence" else "Delayed machine · plan %s · Ghost %s",[
				L.dynamic(target.plan) if not target.plan.is_empty() else L.t("no matching target"),L.dynamic(target.baseline) if not target.baseline.is_empty() else L.t("no matching target")])
			if line not in shown: shown.append(line)
	lines.append_array(shown)
	if main.experiment_result.requested_minutes!=main.experiment_result.minutes:
		lines.append(L.f("Asked for %dm; both timelines ran %dm before the shift closed.",[main.experiment_result.requested_minutes,main.experiment_result.minutes]))
	var unmatched: int=main.experiment_result.trials.size()-main.experiment_result.comparable_trials
	if unmatched>0: lines.append(L.f("%d trial(s) not comparable: the two timelines ran for different lengths.",[unmatched]))
	if main.experiment_result.comparable_trials>0:
		lines.append(L.f("%d differences · On-time range %+d to %+d · Cash range %s to %s",[
			main.experiment_result.changes.size(),sensitivity.on_time.min,sensitivity.on_time.max,L.signed_money(int(sensitivity.cash.min)),L.signed_money(int(sensitivity.cash.max))]))
	if not main.experiment_result.preference_changes.is_empty():
		lines.append("Preference changes · compare on-time deliveries first, then closing cash")
		lines.append_array(main.experiment_result.preference_changes)
	lines.append_array(Experiment.verdict(main.experiment_result,L.f,L.t,L.signed_money))
	var report=ExperimentReport.capture(plan,baseline,main.experiment_result)
	if ExperimentReport.archive(report).is_empty():
		lines.append("Could not archive the report. Use Export readable comparison to retry.")
	else:
		lines.append("Report saved in the experiment library.")
	main.report_text.text="\n".join(lines)
	main.experiment_panel.hide()
	main.session_panels.open_report()


func record_experiment_decision() -> void:
	if main.experiment_result.is_empty() or main.ghost==null:
		main.set_status("Run a Ghost experiment before recording a decision.")
		return
	var dialog=ConfirmationDialog.new()
	dialog.title="Experiment decision"
	dialog.ok_button_text="Save decision"
	var fields=VBoxContainer.new()
	dialog.add_child(fields)
	var choice=OptionButton.new()
	var decisions=["Adopt","Refine","Repeat","Reject"]
	for decision in decisions: choice.add_item(decision)
	choice.select(maxi(0,decisions.find(main.experiment_result.get("decision",""))))
	fields.add_child(choice)
	var action=LineEdit.new()
	action.placeholder_text="Next action, owner, and review date"
	action.text=main.experiment_result.get("follow_up","")
	action.max_length=180
	fields.add_child(action)
	dialog.confirmed.connect(func():
		main.experiment_result["decision"]=choice.get_item_text(choice.selected)
		main.experiment_result["follow_up"]=action.text.strip_edges()
		var saved: String=ExperimentReport.archive(capture_experiment_report())
		main.set_status("Decision archived with trial results." if not saved.is_empty() else "Decision recorded. Export to keep a copy.")
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	main.add_child(dialog)
	dialog.popup_centered(Vector2i(520,150))


func capture_experiment_report() -> Dictionary:
	if not main.experiment_result.is_empty():
		return ExperimentReport.capture(main.experiment_plan,main.experiment_baseline,main.experiment_result)
	return ExperimentReport.capture(main.model,main.ghost,main.experiment_result)


func export_comparison() -> void:
	if main.ghost==null and main.experiment_result.is_empty():
		main.set_status("Save a Ghost before exporting a comparison.")
		return
	var path="user://factory_comparison.json"
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null:
		main.refuse("Could not write the comparison export.")
		return
	var source_plan=main.model if main.experiment_result.is_empty() else main.experiment_plan
	var source_baseline=main.ghost if main.experiment_result.is_empty() else main.experiment_baseline
	file.store_string(JSON.stringify({
		"format_version":1,
		"record_type":"trial" if not main.experiment_result.is_empty() else "shift_snapshot",
		"time_unit":"simulated minute",
		"distance_unit":"tile",
		"assumptions":SandboxReplay.assumptions(source_plan),
		"experiment":main.experiment_result,
		"current":source_plan.s,
		"baseline":source_baseline.s
	},"\t"))
	file.flush()
	var write_error=file.get_error()
	file.close()
	if write_error!=OK:
		main.refuse("Comparison export could not be completed.")
		return
	if OS.has_feature("web"):
		download_web_report(path,"application/json")
		main.set_status("Shift snapshot downloaded." if main.experiment_result.is_empty() else "Replayable Ghost trial downloaded.")
		return
	main.set_status("Comparison exported to the Under New Management user data folder.")
	OS.shell_open(ProjectSettings.globalize_path("user://"))


func export_readable_comparison() -> void:
	if main.ghost==null:
		main.set_status("Save a Ghost before exporting a comparison.")
		return
	var report=capture_experiment_report()
	var path="user://factory_comparison.html"
	if not ExperimentReport.write(path,report):
		main.refuse("Could not write the readable comparison.")
		return
	if OS.has_feature("web"):
		download_web_report(path,"text/html")
		main.set_status("HTML comparison downloaded. Use Download comparison CSV for the spreadsheet.")
		return
	var csv_saved=ExperimentReport.write_csv("user://factory_comparison.csv",report)
	main.set_status("HTML and CSV comparison exported." if csv_saved else "HTML comparison exported. Could not write CSV.")
	OS.shell_open(ProjectSettings.globalize_path(path))


func download_web_report(path: String, mime: String) -> void:
	JavaScriptBridge.download_buffer(FileAccess.get_file_as_bytes(path),path.get_file(),mime)


func export_web_csv() -> void:
	if main.ghost==null:
		main.set_status("Save a Ghost before exporting a comparison.")
		return
	var report=capture_experiment_report()
	var path="user://factory_comparison.csv"
	if not ExperimentReport.write_csv(path,report):
		main.refuse("Could not write the comparison CSV.")
		return
	download_web_report(path,"text/csv")
	main.set_status("Comparison CSV downloaded.")


func open_experiment_archive() -> void:
	var folder=ProjectSettings.globalize_path(ExperimentReport.ARCHIVE)
	if not DirAccess.dir_exists_absolute(folder):
		main.refuse("Run an experiment to add the first report to the library.")
		return
	if OS.has_feature("web"):
		var files=DirAccess.get_files_at(ExperimentReport.ARCHIVE)
		var reports: Array[String]=[]
		for file in files:
			if file.get_extension()=="html": reports.append(file)
		if reports.is_empty():
			main.refuse("Run an experiment to add the first report to the library.")
			return
		reports.sort()
		download_web_report(ExperimentReport.ARCHIVE.path_join(reports.back()),"text/html")
		main.set_status("Downloaded the latest archived experiment.")
		return
	OS.shell_open(folder)

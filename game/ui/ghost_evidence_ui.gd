extends RefCounted
## The GHOST EVIDENCE clipboard, Ghost as the signature tool with its evidence in view.
##   PX-062 HF-31  before and after a run: inputs that differ, inputs held fixed, the shared horizon, each
##                 input labelled observed, estimated or assumed, and whether the site is calibrated.
##   AUD-07        the scenario's authored incidents and the event each branch logged when it replayed them.
##   PX-063        a linked event timeline for the plan or Ghost, filtered by deliveries, outages, hand-offs
##                 and shortages; each row jumps to its order, resource and floor location.
##   PX-068 AUD-10 vary one input around a threshold: tested values, outcomes, the preferred branch and the
##                 untested interval where the recommendation reverses, labelled as tested sensitivity.

const Experiment=preload("res://game/sim/experiment.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const Compare=preload("res://game/ui/ghost_plan_compare.gd")
const L=preload("res://game/ui/localization.gd")
const SWEEP_VALUES={"supplier_delay":[0,8,16,24,32],"staffing_minutes":[0,30,60,90],"outage_minutes":[0,30,60,90],
	"rush_orders":[0,1,2,3],"time_study_percent":[80,90,100,110,120]}
const KIND_NAMES={"delivery":"Deliveries","outage":"Outages","handoff":"Hand-offs","shortage":"Shortages","other":"Other events"}
const SHOWN_ROWS=12
## A study this short finishes without a dialog; a longer one works in slices and can be cancelled.
## Tests set these to 0 to make every study take the slow path.
static var study_quiet_ms: int=400
static var study_slice_usec: int=12000

var main
var branch: String="plan"
var kinds: Array=[]
var sweep: Dictionary={}
var survival: Dictionary={}

func _init(host) -> void:
	main=host

func horizon() -> int:
	return clampi(Compare.remaining_minutes(main.model),1,120)

func branch_model():
	return main.ghost if branch=="ghost" and main.ghost!=null else main.model

func open_evidence() -> void:
	main.report_dialogs.clear_report_links()
	show_evidence()
	main.report_dialogs.open_detail_report()

func timeline_rows() -> Array:
	return Report.filter_timeline(Report.event_timeline(branch_model()),kinds)

## Runs a one-factor sweep around the threshold on copies of the plan and Ghost. ghost_evidence_ui.gd:run_sweep
func run_sweep(factor: String, cancelled: Callable=Callable()) -> Dictionary:
	if main.ghost==null: return {}
	sweep=Experiment.threshold_sweep(main.model,main.ghost,factor,SWEEP_VALUES[factor],horizon(),cancelled)
	return sweep

## The page's own runs, on copies, so a large site never freezes the screen. ghost_evidence_ui.gd:vary
func vary(factor: String) -> void:
	if main.ghost==null or main.experiment_running: return
	var job: Dictionary=begin_study()
	var result: Dictionary=await study(job,factor,SWEEP_VALUES[factor],horizon())
	end_study(job)
	sweep=result
	show_evidence()

func check_survival_in_steps() -> void:
	if main.ghost==null or main.experiment_running: return
	var job: Dictionary=begin_study()
	var minutes: int=mini(horizon(),60)
	var control: Dictionary=await study(job,"supplier_delay",[0],minutes)
	var sweeps: Array=[]
	for factor in Experiment.ROBUSTNESS_GRID:
		if not job.cancelled: sweeps.append(await study(job,factor,Experiment.ROBUSTNESS_GRID[factor],minutes))
	end_study(job)
	if not job.cancelled: survival=Experiment.robustness_result(control,sweeps)
	show_evidence()

func begin_study() -> Dictionary:
	main.running=false
	main.experiment_running=true
	return {"cancelled":false,"dialog":null,"since":Time.get_ticks_msec(),"slice":Time.get_ticks_usec(),"plan":main.model.copy_model(),"ghost":main.ghost.copy_model()}

func end_study(job: Dictionary) -> void:
	main.experiment_running=false
	# Hide first: a dialog waiting to be freed still holds the screen, and the next study may open its own now.
	if is_instance_valid(job.dialog):
		job.dialog.hide()
		job.dialog.queue_free()

func study(job: Dictionary, factor: String, values: Array, minutes: int) -> Dictionary:
	var result: Dictionary=Experiment.begin_sweep(job.plan,job.ghost,factor,values,minutes)
	for index in values.size():
		var pair: Dictionary=Experiment.sweep_pair(job.plan,job.ghost,factor,int(values[index]))
		for step in minutes:
			pair.plan.tick()
			pair.baseline.tick()
			if Time.get_ticks_msec()-int(job.since)>=study_quiet_ms and Time.get_ticks_usec()-int(job.slice)>=study_slice_usec:
				show_progress(job,L.f("%s · test %d of %d · minute %d of %d",[L.t(result.label),index+1,values.size(),step+1,minutes]))
				await main.get_tree().process_frame
				job.slice=Time.get_ticks_usec()
			if job.cancelled: break
		if job.cancelled:
			result.cancelled=true
			break
		Experiment.append_sweep_trial(result,int(values[index]),pair)
	return Experiment.finish_sweep(result)

func show_progress(job: Dictionary, text: String) -> void:
	if not is_instance_valid(job.dialog):
		var dialog=AcceptDialog.new()
		dialog.title=L.t("Running sensitivity tests")
		dialog.ok_button_text=L.t("Cancel")
		dialog.confirmed.connect(func(): job.cancelled=true)
		dialog.canceled.connect(func(): job.cancelled=true)
		main.add_child(dialog)
		job.dialog=dialog
		dialog.dialog_text=text
		dialog.popup_centered(Vector2i(460,110))
	job.dialog.dialog_text=text

func set_filter(kind: String) -> void:
	kinds=[] if kind.is_empty() else [kind]
	show_evidence()

func set_branch(name: String) -> void:
	branch=name
	show_evidence()

func jump(row: Dictionary) -> Dictionary:
	main.report_panel.hide()
	return main.jump_to_event(row)

## The GHOST EVIDENCE clipboard. ghost_evidence_ui.gd:show_evidence
func show_evidence() -> void:
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("GHOST EVIDENCE")
	if main.ghost==null:
		main.report_text.text=L.t("Save a Ghost first. Ghost evidence compares your plan with the unchanged Ghost over the same time.")
		return
	var ledger: Dictionary=Experiment.input_ledger(main.model,main.ghost,horizon())
	var lines: Array[String]=[L.f("GHOST EVIDENCE · minute %d",int(main.model.s.minute))]
	# G-185: where each input comes from is for the trainer who chose it.
	var trainer: bool=main.shell.settings.get_value("gameplay","trainer_controls",false) or main.has_node("WorkshopSession")
	if trainer: lines.append(L.dynamic(ledger.calibration))
	lines.append(L.f("Horizon: %s, minute %d to %d (%d min)",[L.t(ledger.horizon.kind),int(ledger.horizon.start),int(ledger.horizon.end),int(ledger.horizon.minutes)]))
	lines.append(L.f("Differs: %s",", ".join(ledger.differing.map(func(name): return L.t(name))) if not ledger.differing.is_empty() else L.t("nothing")))
	for detail in ledger.details: lines.append("  "+L.dynamic(detail))
	if trainer:
		lines.append(L.f("Held fixed: %s",", ".join(ledger.held_fixed.map(func(name): return L.t(name)))))
		lines.append(L.t("PROVENANCE"))
		for row in ledger.provenance: lines.append("  "+L.f("%s: %s",[L.t(row.input),L.t(row.source)]))
	var authored: Array=Report.authored_replay(main.model,main.ghost)
	if not authored.is_empty():
		lines.append("")
		lines.append(L.t("AUTHORED EVENTS ON BOTH BRANCHES"))
		for row in authored: lines.append("  "+L.f("minute %d · %s · plan: %s · Ghost: %s",[int(row.minute),L.t(row.kind),L.dynamic(row.plan),L.dynamic(row.ghost)]))
	lines.append("")
	var rows: Array=timeline_rows()
	lines.append(L.f("TIMELINE · %s · %s · %d events",[L.t("Plan") if branch=="plan" else L.t("Ghost"),L.t("all") if kinds.is_empty() else L.t(KIND_NAMES[kinds[0]]),rows.size()]))
	main.report_dialogs.report_link(L.t("Show all events"),func(): set_filter(""))
	for kind in KIND_NAMES:
		var name: String=kind
		main.report_dialogs.report_link(L.f("Show %s",L.t(KIND_NAMES[name]).to_lower()),func(): set_filter(name))
	main.report_dialogs.report_link(L.t("Show the Ghost timeline") if branch=="plan" else L.t("Show the plan timeline"),func(): set_branch("ghost" if branch=="plan" else "plan"))
	for row in rows.slice(maxi(0,rows.size()-SHOWN_ROWS)):
		var where: String=L.f("(%d, %d)",[int(row.cell[0]),int(row.cell[1])]) if not row.cell.is_empty() else "-"
		lines.append("  "+L.f("minute %d · %s · %s · %s · %s · %s",[int(row.minute),L.t(KIND_NAMES[row.kind]),L.dynamic(row.text),row.order_name if not row.order_name.is_empty() else "-",row.resource if not row.resource.is_empty() else "-",where]))
		var target: Dictionary=row
		main.report_dialogs.report_link(L.f("Jump to minute %d: %s",[int(row.minute),row.order_name if not row.order_name.is_empty() else row.resource]),func(): jump(target))
	lines.append("")
	lines.append(L.t("WHERE THE RECOMMENDATION REVERSES"))
	for factor in Experiment.SWEEP_FACTORS:
		var name: String=factor
		main.report_dialogs.report_link(L.f("Vary %s",L.t(Experiment.SWEEP_FACTORS[name]).to_lower()),func(): vary(name))
	lines.append_array(sweep_lines())
	lines.append("")
	lines.append(L.t("CONCLUSIONS UNDER CHANGED DEMAND, TIME STUDIES AND STAFFING"))
	main.report_dialogs.report_link(L.t("Check which conclusions survive"),func(): check_survival_in_steps())
	if survival.is_empty(): lines.append("  "+L.t("Not checked yet."))
	else:
		lines.append("  "+L.f("Control: %s",L.t(survival.control)))
		for row in survival.rows:
			lines.append("  "+L.f("%s %s: %s · %s",[L.t(row.label),", ".join(row.values.map(func(v): return str(v))),", ".join(row.preferences.map(func(p): return L.t(p))),L.t("survives") if row.survives else L.t("does not survive")]))
	main.report_text.text="\n".join(lines)

func sweep_lines() -> Array[String]:
	var lines: Array[String]=[]
	if sweep.is_empty(): return [L.t("Choose an input to vary. Every other input stays fixed.")]
	lines.append(L.f("%s · %d min · %s",[L.t(sweep.label),int(sweep.minutes),L.t(sweep.kind)]))
	for trial in sweep.trials:
		lines.append("  "+L.f("%d: on time plan %d / Ghost %d · cash %s · %s",[int(trial.value),int(trial.plan.on_time),int(trial.baseline.on_time),L.signed_money(int(trial.cash_difference)),L.f("Not comparable: plan ran %d min, baseline %d min",[int(trial.plan_minutes),int(trial.baseline_minutes)]) if trial.get("unmatched",false) else L.t(Experiment.preference_name(trial.preferred))]))
	var unmatched: int=sweep.trials.filter(func(t): return t.get("unmatched",false)).size()
	if unmatched>0 and unmatched==sweep.trials.size(): lines.append("  "+L.t("No tested value could be compared: the branches ran for different lengths."))
	elif unmatched>0 and sweep.reversals.is_empty(): lines.append("  "+L.f("The preferred plan holds across every comparable tested value; %d not comparable.",[unmatched]))
	elif sweep.reversals.is_empty(): lines.append("  "+L.t("The preferred plan holds across every tested value."))
	for reversal in sweep.reversals:
		lines.append("  "+L.f("Reverses between %d and %d: %s, then %s.",[int(reversal.between[0]),int(reversal.between[1]),L.t(reversal.from),L.t(reversal.to)]))
		lines.append("  "+L.dynamic(reversal.uncertainty))
	if sweep.cancelled: lines.append("  "+L.t("Cancelled: only the values above were tested."))
	return lines

extends "res://game/planner/scenario_editor_dialog.gd"
## #149: a provider types the client's measured output, the case runs once and the fit is shown. The comparison is
## kept in user://calibration.json, which the shift report's "Calibration fit report" reads. It edits no case.

const Fit=preload("res://game/sim/calibration_fit.gd")
const L=preload("res://game/ui/localization.gd")

var metric: OptionButton
var rows: TextEdit
var tolerance: LineEdit

static func open(host, button: Control) -> void:
	var dialog=new()
	host.add_child(dialog)
	dialog.setup(host,button)
	dialog.popup_centered(Vector2i(560,460))
	dialog.rows.grab_focus()

func setup(host, button: Control) -> void:
	editor=host
	opener=button
	title="Calibrate to measured data"
	ok_button_text="Run calibration"
	dialog_hide_on_ok=false
	cancel_button_text="Close"
	var body=VBoxContainer.new()
	add_child(body)
	metric=OptionButton.new()
	metric.name="CalibrationMetric"
	metric.accessibility_name="Measured quantity"
	for key in Fit.METRICS:
		metric.add_item(Fit.METRICS[key])
		metric.set_item_metadata(metric.item_count-1,key)
	body.add_child(metric)
	var note=label(body,"One line each: fit or holdout, window name, window minutes, measured value. Leave the value blank when it is missing. Do not tune the case on holdout lines.")
	rows=TextEdit.new()
	rows.tab_input_mode=false # Tab goes on to the next control, so the keyboard is never stuck here
	rows.name="CalibrationRows"
	rows.accessibility_name=note.text
	rows.placeholder_text="fit, Monday, 220, 4"
	rows.custom_minimum_size=Vector2(500,130)
	body.add_child(rows)
	tolerance=LineEdit.new()
	tolerance.name="CalibrationTolerance"
	tolerance.accessibility_name="Agreed holdout error limit"
	tolerance.placeholder_text="Agreed holdout error limit (optional)"
	body.add_child(tolerance)
	feedback=label(body,saved_note())
	feedback.name="CalibrationFeedback"
	confirmed.connect(apply)
	canceled.connect(close)
	close_requested.connect(close)

func label(parent: Control, text: String) -> Label:
	var out=Label.new()
	out.text=text
	out.custom_minimum_size.x=500
	out.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(out)
	return out

## A saved comparison belongs to the case version it ran; an edited case is unassessed again.
func saved_note() -> String:
	var saved=JSON.parse_string(FileAccess.get_file_as_string(Fit.FILE)) if FileAccess.file_exists(Fit.FILE) else null
	if saved is Dictionary and saved.get("case_sha256")==Fit.source_hash(editor.source.text): return "This case version has a saved comparison."
	return "Output fit not assessed for this case version."

func apply() -> void:
	var limit: String=tolerance.text.strip_edges()
	var most: Variant=L.typed_number(limit)
	if not limit.is_empty() and (most==null or most<0):
		feedback.text=Sound.refused(self,"The error limit is a number of zero or more.")
		return
	var result: Dictionary=Fit.calibrate(editor.source.text,rows.text,metric.get_item_metadata(metric.selected),most if most!=null else -1.0)
	if result.has("error"):
		feedback.text=Sound.refused(self,result.error)
		return
	var saved=preload("res://game/ui/document_exchange.gd").write_text(Fit.FILE,JSON.stringify(result.data,"\t"))
	feedback.text=summary(result)+("" if saved.has("saved") else "\n"+L.t("Could not save the comparison."))

static func summary(result: Dictionary) -> String:
	var data: Dictionary=result.data
	var report: Dictionary=result.report
	var lines: Array[String]=[L.f("Simulated: %s over %d minutes.",[L.num(result.simulated),data.window_minutes])]
	var measured: Array=data.input_sources.keys().filter(func(key): return data.input_sources[key]=="measured")
	lines.append(L.f("Inputs marked measured: %s. A measured input is not a validated output.",", ".join(measured) if not measured.is_empty() else L.t("none")))
	for split in Fit.SPLITS:
		var stats=report[split]
		lines.append(L.f("%s: no observations",split) if stats==null else L.f("%s: n %d, mean absolute error %.2f, bias %.2f, RMSE %.2f, missing %d",[split,stats.n,stats.mae,stats.bias,stats.rmse,stats.missing]))
	if not report.independent: lines.append(L.t("Fit and holdout share an observation window: the holdout is not independent."))
	if report.has("holdout_within_tolerance"): lines.append(L.t("Holdout is within the agreed limit." if report.holdout_within_tolerance else "Holdout is outside the agreed limit."))
	else: lines.append(L.t("Zero bias does not establish accuracy. Tolerance is a client decision, so none is applied."))
	return "\n".join(lines)

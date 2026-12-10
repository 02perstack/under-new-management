extends "res://tests/test_case.gd"
## ACC-1231 (#149): the case runs, and the fit report shows differences that are known in advance.

const Scenario=preload("res://game/sim/scenario_io.gd")
const Fit=preload("res://game/sim/calibration_fit.gd")
const Editor=preload("res://game/planner/scenario_calibration_editor.gd")

func run() -> void:
	var source: String=Scenario.template()
	var first: Dictionary=Fit.run_case(source)
	check(not first.has("error") and first.window_minutes==220 and first.simulated.orders>0,"the template case runs: "+str(first))
	check(Fit.run_case(source).simulated==first.simulated,"the same case gives the same result")
	var got: int=first.simulated.orders
	# known differences: fit measured is simulated+1 and simulated-1 (bias 0), holdout is simulated+2 twice (bias -2)
	var rows: String="fit, mon, 220, %d\nfit, tue, 220, %d\nholdout, wed, 220, %d\nholdout, thu, 220, %d\nholdout, fri, 220, " % [got+1,got-1,got+2,got+2]
	var result: Dictionary=Fit.calibrate(source,rows,"orders")
	check(not result.has("error"),str(result.get("error","")))
	var report: Dictionary=result.report
	check(report.fit.mae==1.0 and report.fit.bias==0.0 and report.holdout.mae==2.0 and report.holdout.bias==-2.0,"known differences are reported: "+str(report))
	check(report.holdout.missing==1 and report.holdout.n==2 and report.independent and not report.has("holdout_within_tolerance"),"a blank value is missing, not zero")
	check(Fit.calibrate(source,rows,"orders",1.0).report.holdout_within_tolerance==false,"only an agreed limit gives a verdict")
	check(Fit.calibrate(source,"fit, mon, 220, 1\nholdout, mon, 220, 1","orders").report.independent==false,"a reused window is flagged")
	for bad in ["fit, mon, 480, 4","train, mon, 220, 4","fit, mon, 220, nan","fit, mon, 220, -1","fit, mon, 220","","x".repeat(Fit.MAX_ROWS_TEXT+1)]:
		check(Fit.calibrate(source,bad,"orders").has("error"),"refused: "+bad.left(30))
	check(Fit.calibrate("{","fit, mon, 220, 4","orders").has("error"),"a broken case is refused")

	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.open_site_setup()
	await process_frame
	var panel: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Sandbox site setup")[0]
	var opener: Button=panel.find_child("ScenarioCalibration",true,false)
	var editor=opener.get_parent().get_parent()
	opener.pressed.emit()
	await process_frame
	var dialog=editor.get_children().filter(func(node): return node is Editor)[0]
	var before: String=editor.source.text
	dialog.rows.text="fit, mon, 220, 3\nholdout, tue, 220, 5"
	dialog.apply()
	check(dialog.feedback.text.contains("mean absolute error") and editor.source.text==before,"the page shows the fit and leaves the case alone: "+dialog.feedback.text)
	var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fit.FILE))
	check(saved.case_sha256==Fit.source_hash(before) and Fit.report(saved).fit.n==1,"the saved file feeds the shift report and names the case version")
	check(dialog.saved_note()=="This case version has a saved comparison.","the same version is assessed")
	editor.source.text=before.replace("12000","13000")
	check(dialog.saved_note()=="Output fit not assessed for this case version.","an edited case is unassessed again")
	if failures.is_empty(): print("PASS: a calibration run reports known fit and holdout differences and is bound to its case version.")
	quit(0 if failures.is_empty() else 1)

extends "res://tests/test_case.gd"

const Record=preload("res://game/sim/learner_record.gd")
const Model=preload("res://game/sim/simulation.gd")
const Dialogs=preload("res://game/ui/report_dialogs.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

func attempt(id: String, process=null) -> Dictionary:
	return {"attempt_id":id,"scenario":"rush-order.json","scenario_version":1,"started":"2026-12-08T09:00:00","finished":"2026-12-08T09:30:00","status":"completed","outcome_score":40.0,"process_score":process,"rubric_version":1,"hints_used":1,"reflection":"I would check stock first.","achievements":["first-shift"]}

## #77: two completed attempts of one case and one incomplete one.
func completion_record() -> void:
	var done: Dictionary=attempt("p1",80.0)
	done.scenario="The Rush Order"
	var second: Dictionary=done.duplicate()
	second.attempt_id="p2"
	second.process_score=null
	var left: Dictionary=attempt("p3")
	left.status="abandoned"
	left.scenario="Unfinished case"
	var page: Dictionary=Record.completion_record({"learner_id":"abc","display_name":"Sam <b>","attempts":[done,second,left]})
	assert(page.text.contains("2 completed attempts of 1 different cases. 1 incomplete"),page.text)
	assert(page.text.contains("completed 2026-12-08: game result 40/100, assessed score 80/100") and page.text.contains("assessed score not assessed"))
	assert(not page.text.contains("Unfinished case") and page.text.contains("not proof of accreditation or competence"))
	assert(not Record.concepts("The Rush Order").is_empty() and page.text.contains(Record.concepts("The Rush Order")[0]))
	assert(Record.concepts("No such case").is_empty())
	assert(page.html.contains("Sam &lt;b&gt;") and not page.html.contains("Sam <b>") and page.html.contains("80/100"))

func run() -> void:
	completion_record()
	var path="user://learner_record_test.json"
	for f in DirAccess.get_files_at("user://"): if f.begins_with("learner_record_test"): DirAccess.remove_absolute("user://"+f)
	var r=Record.new(path)
	assert(r.load_record()=="" and r.data.attempts.is_empty(),"missing file starts empty")
	r.set_display_name("  Sam  ")
	assert(r.add_attempt(attempt("a1",80.0))=="" and r.add_attempt(attempt("a2"))=="")
	assert(r.add_attempt(attempt("a1"))=="duplicate attempt")
	assert(r.add_attempt(attempt("bad",150.0))!="" and r.add_attempt({"attempt_id":"x"})!="")
	assert(r.save_record())
	# new session: a fresh object reads the same record, not-assessed stays null and zero stays zero
	var again=Record.new(path)
	assert(again.load_record()=="" and again.data.learner_id==r.data.learner_id and again.data.display_name=="Sam")
	assert(again.data.attempts[1].process_score==null and again.data.attempts[0].process_score==80.0)
	assert(again.add_attempt(attempt("zero",0.0))=="" and again.data.attempts[2].process_score==0.0)
	assert(again.data.attempts[0].competency.verified==false,"competency is never inferred")
	var forged=attempt("f1"); forged["competency"]={"verified":true,"verified_by":null}
	assert(again.add_attempt(forged)!="")
	# same display name, other learner: separate record, never merged
	var other=Record.new("user://learner_record_test_b.json")
	other.set_display_name("Sam")
	assert(other.data.learner_id!=again.data.learner_id)
	# import is duplicate-safe
	var export=again.export_text()
	assert(other.import_text(export)==3 and other.import_text(export)==0 and other.data.attempts.size()==3)
	assert(other.import_text("{not json")==-1 and other.import_text('{"version":9}')==-1)
	# corrupt file is quarantined, not a crash
	var file=FileAccess.open(path,FileAccess.WRITE); file.store_string('{"version":1,"attempts":'); file.close()
	var broken=Record.new(path)
	assert(broken.load_record().contains("kept as") and not FileAccess.file_exists(path) and broken.data.attempts.is_empty())
	var quarantined=0
	for f in DirAccess.get_files_at("user://"): if f.begins_with("learner_record_test.json.corrupt-"): quarantined+=1
	assert(quarantined==1)
	for f in DirAccess.get_files_at("user://"): if f.begins_with("learner_record_test"): DirAccess.remove_absolute("user://"+f)
	# one attempt per shift: reopening and reloading add nothing, the next shift on the same model does
	DirAccess.remove_absolute("user://learner_record.json")
	var model=Model.new()
	model.start_business(1)
	var dialogs=Dialogs.new({})
	dialogs.main={"model":model,"run_started":"2026-12-09T09:00:00"}
	dialogs.record_finished_run()
	var first: String=dialogs.recorded_attempt
	dialogs.record_finished_run()
	var reloaded=Model.new()
	reloaded.s=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s))) # as a real load does
	dialogs.main.model=reloaded
	dialogs.record_finished_run()
	assert(not first.is_empty() and dialogs.recorded_attempt==first)
	reloaded.s.business.shift+=1
	dialogs.record_finished_run()
	var saved=Record.new()
	saved.load_record()
	assert(saved.data.attempts.size()==2 and dialogs.recorded_attempt!=first)
	DirAccess.remove_absolute("user://learner_record.json")
	# an exported record reaches the cohort folder once per learner; the id never becomes a path
	var folder="user://cohort_test"
	var sent=Record.new()
	sent.data.learner_id="../../escape"
	assert(Record.add_to_cohort(sent.export_text(),folder) and Record.add_to_cohort(sent.export_text(),folder))
	assert(not Record.add_to_cohort("{not json",folder) and DirAccess.get_files_at(folder).size()==1)
	for f in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder+"/"+f)
	DirAccess.remove_absolute(folder)
	# the screens: name the learner, then reach the cohort view and its import button
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var press=func(label: String):
		for link in game.report_links.get_children():
			if link.text==label and not link.is_queued_for_deletion():
				link.pressed.emit()
				return true
		return false
	# one exclusive window at a time: close each file dialog before the next step
	var close_files=func():
		for child in game.get_children():
			if child.get_script()==Exchange: child.free()
	game.report_dialogs.show_learner_record()
	assert(press.call("Export learner record")) # headless file dialog: opens, nothing is chosen
	close_files.call()
	assert(press.call("Set learner name"))
	var dialog=game.get_node("LearnerName")
	dialog.find_child("Name",true,false).text="Sam"
	dialog.confirmed.emit()
	dialog.hide()
	await process_frame
	var named=Record.new()
	named.load_record()
	assert(named.data.display_name=="Sam")
	assert(press.call("Cohort and course view (instructor)") and press.call("Import a learner record"))
	close_files.call()
	for label in ["Curriculum tracks","Calibration fit report"]:
		game.report_dialogs.show_learner_record()
		assert(press.call(label),label)
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute("user://learner_record.json")
	print("PASS: learner record persists, separates, imports once and quarantines corrupt files")
	quit(0)

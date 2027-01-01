extends "res://tests/test_case.gd"

const Record=preload("res://game/sim/learner_record.gd")
const L=preload("res://game/ui/localization.gd")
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
	assert(page.text.contains("certifies nobody") and page.html.contains("combat training or proof of calm in danger"),"#1542: the limit on every completion record")
	var award: Dictionary=Record.certificate({"learner_id":"abc","display_name":"Sam"},"basic",80.0,{"min_score":60,"mandatory_cases":["The Rush Order"]})
	assert(award.text.contains("proof of calm in danger") and award.html.contains("proof of calm in danger"),"#1542")
	assert(not Record.concepts("The Rush Order").is_empty() and page.text.contains(Record.concepts("The Rush Order")[0]))
	assert(Record.concepts("No such case").is_empty())
	assert(page.html.contains("Sam &lt;b&gt;") and not page.html.contains("Sam <b>") and page.html.contains("80/100"))
	var lesson: Dictionary=done.duplicate()
	lesson.attempt_id="p4"
	lesson.scenario="lin"
	lesson.lesson={"kind":"role_day","id":"lin","title":"Lin","result":"3 of 4"}
	L.install()
	L.select_locale("es")
	page=Record.completion_record({"learner_id":"abc","display_name":"Sam <b>","attempts":[done,second,left,lesson]})
	assert(page.html.contains('lang="es"') and page.html.contains("Sam &lt;b&gt;") and page.html.contains("El pedido urgente") and page.html.contains("Lin (Día de un puesto)"),page.html)
	for english in ["Completion record","Case version","Game result","Assessed score","completed attempts","Lessons finished","Role day","not assessed","Concepts practised","3 of 4","Protect a premium promise","certifies nobody","calm in danger"]:
		assert(not page.html.contains(english),"#1004: no English on the printed record: "+english)
	assert(page.html.contains("Protege una promesa") and page.html.contains("3 de 4") and page.html.contains("Casos distintos: 1."),page.html)
	var premio: Dictionary=Record.certificate({"learner_id":"abc","display_name":"Sam"},"Frontline",80.0,{"min_score":60,"mandatory_cases":["The Rush Order"]})
	assert(premio.html.contains("Certificado provisional") and premio.html.contains("El pedido urgente") and premio.html.contains("El juego no certifica a nadie") and premio.html.contains("mantengas la calma ante un peligro"),"#1542: "+premio.html)
	for english in ["Provisional certificate","passed the","Cases:","pass mark","certifies nobody","calm in danger","Frontline","The Rush Order"]:
		assert(not premio.html.contains(english),"#1004: no English on the printed certificate: "+english)
	L.select_locale("en")

## #33: transfer is marked by a person, listed apart from practice, with hints and interruptions shown; never inferred.
func transfer_evidence() -> void:
	var practice: Dictionary=attempt("t0",90.0)
	var none: Dictionary=Record.completion_record({"learner_id":"abc","display_name":"","attempts":[practice]})
	assert(none.text.contains("No transfer attempt is recorded") and not none.text.contains("A transfer score is evidence"),none.text)
	var r=Record.new("user://learner_record_test_transfer.json")
	assert(r.add_attempt(practice)=="")
	var hinted: Dictionary=attempt("t1",75.0); hinted.scenario="Repair depot"
	var clean: Dictionary=attempt("t2"); clean.hints_used=0; clean.scenario="Repair depot"
	var cut: Dictionary=attempt("t3"); cut.status="abandoned"; cut.scenario="Repair depot"
	for a in [hinted,clean,cut]: assert(r.add_attempt(a)=="")
	for id in ["t1","t2","t3"]: assert(r.update_attempt(id,{"evidence":"transfer"})=="")
	assert(r.update_attempt("t0",{"evidence":"exam"})=="bad evidence" and not r.data.attempts[0].has("evidence"),"a bad change changes nothing")
	assert(r.update_attempt("nope",{"evidence":"transfer"})=="no such attempt")
	var bad: Dictionary=attempt("t4"); bad["evidence"]="certified"
	assert(r.add_attempt(bad)=="bad evidence")
	var page: Dictionary=Record.completion_record(r.data)
	assert(page.text.contains("Repair depot (version 1), 2026-12-08: assessed score 75/100; hints recorded by the game: 1 · help given, so not independent"),page.text)
	assert(page.text.contains("Repair depot (version 1), 2026-12-08: not assessed; hints recorded by the game: 0\n"),page.text)
	assert(page.text.contains("interrupted, not assessed") and page.text.contains("not proof of learning") and not page.text.contains("rush-order.json (version 1), 2026-12-08: assessed"))
	assert(page.html.contains("<h2>Transfer evidence</h2>"))
	var again=Record.new(r.path)
	assert(again.load_record()=="" and again.data.attempts[1].evidence=="transfer","the mark is saved")
	DirAccess.remove_absolute(r.path)

## #1787: a dated follow-up. Records from before it stay valid and mean the same, and the mark survives export and import.
func follow_up() -> void:
	var r=Record.new("user://learner_record_test_follow.json")
	var plain: Dictionary=attempt("w0",60.0)
	assert(r.add_attempt(plain)=="" and Record.validate(r.data)=="" and not Record.completion_record(r.data).text.contains("Follow-up"),"a record without the field")
	assert(r.add_attempt(attempt("w1",75.0))=="")
	assert(r.update_attempt("w1",{"follow_up":{"date":"2028-02-29","purpose":"Find the limit in a new shop <b>"}})=="")
	for bad in [{"date":"2027-02-29","purpose":"x"},{"date":"2027-13-01","purpose":"x"},{"date":"soon","purpose":"x"},{"date":"2027-01-01","purpose":" "},{"date":"2027-01-01"},{"purpose":"x"},"yes",{"date":"2027-01-01","purpose":"x".repeat(201)}]:
		assert(r.update_attempt("w0",{"follow_up":bad}).begins_with("A follow-up needs") and not r.data.attempts[0].has("follow_up"),str(bad))
	var other=Record.new("user://learner_record_test_follow_b.json")
	assert(other.import_text(r.export_text())==2 and other.data.attempts[1].follow_up.date=="2028-02-29" and not other.data.attempts[0].has("follow_up"))
	var page: Dictionary=Record.completion_record(r.data)
	assert(page.text.contains("2028-02-29, rush-order.json: assessed score 75/100. Purpose: Find the limit") and page.html.contains("new shop &lt;b&gt;") and not page.html.contains("shop <b>"),page.text)
	assert(r.update_attempt("w1",{"follow_up":null})=="" and Record.validate(JSON.parse_string(r.export_text()))=="" and not Record.completion_record(r.data).text.contains("Follow-up"),"the mark can be taken away")
	DirAccess.remove_absolute(r.path)

## #1782: the first day a case was opened is kept, also when it is never finished, so a follow-up can use one the learner has not met.
func opened() -> void:
	var path:="user://learner_record_test_opened.json"
	assert(Record.note_opened("The late kit","2026-12-05",path)=="" and Record.note_opened("The late kit","2026-12-09",path)=="")
	var r=Record.new(path)
	assert(r.load_record()=="" and r.data.opened=={"The late kit":"2026-12-05"},"the first day stays: "+str(r.data.get("opened")))
	assert(r.data.reopened=={"The late kit":"2026-12-09"},"the last day is kept too: "+str(r.data.get("reopened")))
	assert(Record.note_opened("The late kit","2026-12-07",path)=="" and r.load_record()=="" and r.data.reopened=={"The late kit":"2026-12-09"},"an earlier day is not the last")
	var page: Dictionary=Record.completion_record(r.data)
	assert(page.text.contains("Cases opened and not finished\nThe late kit, 2026-12-05") and page.html.contains("<li>The late kit, 2026-12-05</li>"),page.text)
	var done: Dictionary=attempt("k1")
	done.scenario="The late kit"
	r.add_attempt(done)
	assert(not Record.completion_record(r.data).text.contains("Cases opened"),"a finished case is listed once")
	r.data.opened["A & B <x>"]="2026-12-06"
	assert(Record.completion_record(r.data).html.contains("<li>A &amp; B &lt;x&gt;, 2026-12-06</li>"),"the name of a case is text on the page, never code")
	r.data.opened.erase("A & B <x>")
	var again: Dictionary=attempt("k2").merged({"scenario":"The late kit","started":"2027-01-20T09:00:00","finished":"2027-01-20T09:30:00"},true)
	assert(Record.met_before([],{"The late kit":"2026-12-05"},again) and not Record.met_before([],{"The late kit":"2027-01-20"},again),"a case opened on an earlier day is not new")
	again.scenario="campaign"
	assert(not Record.met_before([],{"campaign":"2026-12-05"},again),"a game mode has new problems each time")
	var other=Record.new("user://learner_record_test_opened_b.json")
	other.data.opened={"The late kit":"2026-12-07","Repair depot":"2026-12-08"}
	assert(other.import_text(r.export_text())==1 and other.data.opened=={"The late kit":"2026-12-05","Repair depot":"2026-12-08"},"an import keeps the earlier day")
	assert(other.data.reopened=={"The late kit":"2026-12-09"},"and the last day")
	assert(other.import_text(JSON.stringify({"version":1,"learner_id":"b","display_name":"","attempts":[],"opened":{"Repair depot":"2027-01-20"}}))==0 and other.data.opened["Repair depot"]=="2026-12-08" and other.data.reopened["Repair depot"]=="2027-01-20","a first day on another computer can be the last day of the learner")
	assert(other.import_text(JSON.stringify({"version":1,"learner_id":"old","display_name":"","attempts":[]}))==0,"a record from before it is still read")
	for bad in ["x",{"":"2026-12-05"},{"The late kit":"soon"},{"The late kit":5}]:
		var data: Dictionary=r.data.duplicate(true)
		data.opened=bad
		assert(Record.validate(data)=="bad list of opened cases",str(bad))
		data.opened={}
		data.reopened=bad
		assert(Record.validate(data)=="bad list of opened cases","reopened "+str(bad))
	DirAccess.remove_absolute(path)

## #1783: two optional answers; empty ones leave no trace, and no printed page repeats them.
func about() -> void:
	var r=Record.new("user://learner_record_test_about.json")
	r.set_about("  Euskara ","1 to 5 years")
	assert(r.data.about=={"first_language":"Euskara","years_in_job":"1 to 5 years"} and Record.validate(r.data)=="")
	var page: Dictionary=Record.completion_record(r.data)
	assert(not page.text.contains("Euskara") and not page.html.contains("Euskara") and not page.html.contains("1 to 5"),"the printed record keeps them out")
	r.set_about("","made up")
	assert(not r.data.has("about"))
	for bad in ["x",{"first_language":5},{"years_in_job":"ten"},{"first_language":"x".repeat(41)}]:
		var data: Dictionary=r.data.duplicate(true)
		data.about=bad
		assert(Record.validate(data)=="bad answers about the learner",str(bad))

func run() -> void:
	follow_up()
	about()
	older_export()
	opened()
	completion_record()
	transfer_evidence()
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
	await next_learner(game,press)
	assert(press.call("Cohort and course view (instructor)") and press.call("Import a learner record"))
	close_files.call()
	# #33: the assessor marks the scored run as a transfer attempt and back
	assert(named.add_attempt(attempt("s1"))=="" and named.save_record())
	game.report_dialogs.recorded_attempt="s1"
	game.report_dialogs.show_run_scoring()
	assert(press.call("Attempt type: practice"))
	assert(press.call("Attempt type: independent transfer (unfamiliar case, no help)"))
	named.load_record()
	assert(named.data.attempts[0].evidence=="practice")
	# T-100: each criterion says what 0, 1 and 2 look like, and blanks are asked about before saving.
	game.report_dialogs.show_run_scoring()
	assert(game.report_text.text.contains("Names a symptom, such as late orders.") and press.call("Problem identification: not scored"))
	assert(press.call("Problem identification: 0 of 2\nActs without naming a problem."))
	assert(press.call("Save this assessment to the learner record\n8 not scored"))
	named.load_record()
	assert(not named.data.attempts[0].has("assessments"),"nothing is saved before the question is answered")
	var question=game.shell.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Save this assessment?")[0]
	assert(question.dialog_text.contains("8 of 9 criteria are not scored"))
	question.confirmed.emit()
	named.load_record()
	assert(named.data.attempts[0].assessments.back().assessed==1)
	await process_frame
	for label in ["Curriculum tracks","Calibration fit report"]:
		game.report_dialogs.show_learner_record()
		assert(press.call(label),label)
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute("user://learner_record.json")
	print("PASS: learner record persists, separates, imports once and quarantines corrupt files")
	quit(0)

## ACC-6408: an older export, or one from before files carried a time, never takes a result out of the cohort.
func older_export() -> void:
	var folder="user://cohort_older"
	var kept=func() -> Dictionary: return Record.quiet_parse(FileAccess.get_file_as_string(folder+"/"+DirAccess.get_files_at(folder)[0]))
	for stamped in [true,false]:
		var sam=Record.new()
		sam.set_display_name("Sam")
		sam.add_attempt(attempt("one"))
		if stamped: sam.data.saved="2026-12-08T10:00:00"
		sam.data.opened={"only in the older file":"2026-12-07"}
		var old: String=sam.export_text()
		sam.data.erase("opened")
		sam.data.attempts[0].merge({"process_score":70.0,"assessments":[{"at":"2026-12-09T10:00:00"}]},true)
		sam.set_display_name("Sam B")
		sam.add_attempt(attempt("two"))
		if stamped: sam.data.saved="2026-12-09T10:00:00"
		for text in [sam.export_text(),old]: assert(Record.add_to_cohort(text,folder))
		assert(DirAccess.get_files_at(folder).size()==1 and kept.call().attempts.size()==2,"the newer attempt stays")
		assert(kept.call().attempts[0].process_score==70.0 and kept.call().display_name=="Sam B","and so do the newer assessment and name")
		assert(kept.call().get("opened",{}).has("only in the older file"),"a case opened on another computer stays known")
		sam.data.attempts.remove_at(0)
		sam.add_attempt(attempt("three"))
		sam.data.attempts[-1].finished="2026-12-10T10:00:00"
		if stamped: sam.data.saved="2026-12-10T10:00:00"
		assert(Record.add_to_cohort(sam.export_text(),folder) and kept.call().attempts.size()==3,"a newer export adds and removes nothing")
		for f in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder+"/"+f)
	DirAccess.remove_absolute(folder)
	assert(Record.validate({"version":1,"learner_id":"x","display_name":"","attempts":[],"saved":5})=="bad saved time")

## ACC-6406: two learners on one computer. Each has an id and runs of their own, and both exports stay apart in a cohort.
func next_learner(game, press: Callable) -> void:
	var first=Record.new()
	first.load_record()
	assert(first.add_attempt(attempt("first-run"))=="" and first.save_record())
	var ask=func(answer: String):
		game.report_dialogs.show_learner_record()
		assert(press.call("New learner on this computer"))
		var question=game.shell.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Start a record for a new learner?" and not node.is_queued_for_deletion())[0]
		question.hide()
		question.emit_signal(answer)
		return question.dialog_text
	assert(not ask.call("canceled").contains("not saved"),"nothing is rated, so nothing can be lost")
	# ACC-6418: ratings that are not saved would be lost, so the question says it first.
	game.report_dialogs.recorded_attempt="first-run"
	game.report_dialogs.rubric_levels={"problem_identification":2}
	assert(ask.call("canceled").begins_with("The scores on the scoring page are not saved and would be lost."))
	assert(game.report_dialogs.rubric_levels.size()==1,"without a yes they are kept")
	await process_frame
	var second=Record.new()
	second.load_record()
	assert(second.data.learner_id==first.data.learner_id and second.data.attempts.size()==first.data.attempts.size(),"nothing changes without a yes")
	# The place where the first learner stopped is theirs: the Learn page does not open it for the next one.
	var Place=preload("res://game/sim/lesson_place.gd")
	var case: String=preload("res://game/sim/method_cases.gd").cases().keys()[0]
	for time in 2: assert(Place.keep("case/"+case,preload("res://game/sim/method_cases.gd").cases()[case],{"book":{}})=="") # the second time writes the backup too
	game.shell.open_door("Learn")
	assert(game.shell.menu_box.find_child("GoOn",false,false)!=null,"the learner who stopped can go on")
	ask.call("confirmed")
	assert(Place.read().is_empty() and FileAccess.file_exists(Place.aside(first.data.learner_id)),"a place stays with the learner who left it")
	game.shell.open_door("Learn")
	assert(game.shell.menu_box.find_child("GoOn",false,false)==null,"the next learner is not sent into it")
	game.shell.close_menu()
	await process_frame
	var naming=game.get_node("LearnerName")
	assert(naming.find_child("Name",true,false).text=="","the name of the learner before is not offered")
	naming.find_child("Name",true,false).text="Alex"
	naming.confirmed.emit()
	naming.hide()
	await process_frame
	second=Record.new()
	second.load_record()
	assert(second.data.display_name=="Alex" and second.data.attempts.is_empty() and second.data.learner_id!=first.data.learner_id)
	assert(game.report_dialogs.recorded_attempt=="")
	var here: Array=game.report_dialogs.cohort_records().map(func(record): return record.display_name)
	assert(here.has("Alex") and here.has("Sam"),"the first record is kept on this computer")
	# ACC-6409: the run of the learner before can still be scored, and the scores reach that learner's record only.
	game.report_dialogs.recorded_attempt="first-run"
	game.report_dialogs.show_run_scoring()
	assert(game.report_text.text.contains("earlier learner on this computer: Sam"))
	assert(press.call("Problem identification: not scored"))
	assert(press.call("Save this assessment to the learner record\n8 not scored"))
	var sure=game.shell.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Save this assessment?" and not node.is_queued_for_deletion())[0]
	sure.hide()
	sure.confirmed.emit()
	await process_frame
	var before=Record.holding("first-run")
	assert(before.data.learner_id==first.data.learner_id and before.data.attempts[0].assessments.size()==1)
	assert(not game.report_dialogs.unsaved_scores(),"what is saved is not lost")
	game.report_dialogs.rubric_levels["problem_identification"]=1
	assert(game.report_dialogs.unsaved_scores(),"a later change is")
	game.report_dialogs.rubric_levels["problem_identification"]=0
	second.load_record()
	assert(second.data.attempts.is_empty() and second.data.display_name=="Alex","the new learner's record is untouched")
	game.report_dialogs.recorded_attempt="nowhere"
	game.report_dialogs.show_run_scoring()
	assert(game.status.text.contains("not on this computer"),"without a record nobody is asked to score")
	game.report_dialogs.recorded_attempt=""
	game.report_dialogs.rubric_levels={}
	game.report_dialogs.show_learner_record()
	var folder="user://cohort_two_learners"
	assert(Record.add_to_cohort(first.export_text(),folder) and Record.add_to_cohort(second.export_text(),folder))
	assert(DirAccess.get_files_at(folder).size()==2,"the second export does not replace the first")
	for f in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder+"/"+f)
	DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute("user://cohort/"+first.data.learner_id.sha256_text()+".json")

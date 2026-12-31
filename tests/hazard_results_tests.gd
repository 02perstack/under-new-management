extends "res://tests/test_case.gd"
## ACC-5700 to ACC-5703: hazard lesson answers in the learner record, the client report, the facilitator guides and the
## lesson a learning package opens.
const L=preload("res://game/ui/localization.gd")
const Results=preload("res://game/sim/hazard_results.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Cohort=preload("res://game/sim/cohort_view.gd")
const Ui=preload("res://game/ui/plant_hazard_ui.gd")
const ReportUi=preload("res://game/ui/hazard_report_ui.gd")
const Scorm=preload("res://game/ui/scorm.gd")

func link(game, text: String) -> Button:
	for part in game.report_links.get_children():
		if part is Button and part.text==text and not part.is_queued_for_deletion(): return part
	return null

func learner(id: String, name: String, entry: Dictionary, picks: Array) -> Dictionary:
	var record: Dictionary={"version":1,"learner_id":id,"display_name":name,"attempts":[]}
	for index in picks.size():
		var a: Dictionary=Results.attempt(entry,entry.responses[picks[index]])
		a.finished="2026-12-0%dT09:00:00" % (index+1)
		record.attempts.append(a)
	return record

func the_record(game, entry: Dictionary, good: int, bad: int) -> void:
	if FileAccess.file_exists("user://learner_record.json"): DirAccess.remove_absolute("user://learner_record.json")
	Ui.show_case(game,str(entry.id))
	check(Record.new().load_record().is_empty() and not FileAccess.file_exists("user://learner_record.json"),"reading a lesson saves nothing")
	link(game,str(entry.responses[bad].label)).pressed.emit()
	check(not FileAccess.file_exists("user://learner_record.json"),"the choice is kept only with the cost the learner names")
	link(game,str(entry.responses[bad].cost)).pressed.emit()
	var record=Record.new()
	check(record.load_record().is_empty() and record.data.attempts.size()==1,"one press saves one answer")
	var a: Dictionary=record.data.attempts[0]
	check(a.hazard.response==str(entry.responses[bad].id) and a.hazard.defensible==false and a.outcome_score==null and a.process_score==null and a.competency.verified==false,"the answer is kept without a score or a claim of competence")
	link(game,L.t("Skip this and show the result")).pressed.emit()
	check(game.report_text.text.contains("Your answer is in your learner record on this device. It has no score."),"the player is told it was saved")
	Ui.show_case(game,str(entry.id),bad)
	record.load_record()
	check(record.data.attempts.size()==1,"showing the result again saves nothing more")
	link(game,L.t("Try another response")).pressed.emit()
	link(game,str(entry.responses[good].label)).pressed.emit()
	link(game,str(entry.responses[bad].cost)).pressed.emit()
	check(game.report_text.text.contains("You expected another cost. It is this one: %s" % entry.responses[good].cost),"a wrong cost is put right")
	record.load_record()
	check(record.data.attempts.size()==2 and record.data.attempts[1].hazard.defensible and record.data.attempts[1].hazard.cost_named==false,"another answer is kept beside the first")
	check(Cohort.cohort([record.data]).rows.is_empty(),"the scored cohort view does not list hazard answers as unassessed cases")
	var page: Dictionary=Record.completion_record(record.data)
	check(page.text.contains("0 completed attempts") and page.text.contains("%s: first answer not defensible, 2 answers in all" % entry.title) and page.html.contains("Hazard lessons answered"),"the completion record lists hazard lessons apart from finished cases")
	game.report_dialogs.show_learner_record()
	check(game.report_text.text.contains("%s: %s. Not defensible" % [entry.title,entry.responses[bad].label]),"the learner record page shows the answer")
	for broken in [{},{"lesson":"x","title":"x","response":"x","label":"x"},{"lesson":"x","title":"x","response":"x","label":"x","defensible":"yes"},{"lesson":"x","title":"x","response":"x","label":"x","defensible":true,"cost_named":"no"},{"lesson":"x","title":"","response":"x","label":"x","defensible":true},{"lesson":"x","title":"x".repeat(401),"response":"x","label":"x","defensible":true}]:
		var bad_file: Dictionary=record.data.duplicate(true)
		bad_file.attempts[0].hazard=broken
		check(Record.validate(bad_file)=="bad hazard answer","an imported record with a broken answer is refused: %s" % str(broken).left(60))
	check(Record.validate(JSON.parse_string(record.export_text())).is_empty(),"an exported record can be imported")

func the_report(game, entry: Dictionary, good: int, bad: int, cases: Array) -> void:
	var records: Array=[learner("a1","Ana",entry,[bad,good]),learner("b2","=1+1",entry,[good]),learner("c3","<b>Cy</b>",entry,[bad])]
	records.append(records[0]) # the trainer's own file read a second time from the cohort folder
	var found: Array=Results.rows(records)
	check(found.size()==3 and Results.by_lesson(found,cases)[0].hash()=={"title":str(entry.title),"learners":3,"first":1,"any":2,"wrong":{str(entry.responses[bad].label):2},"talk":str(entry.responses[bad].label)}.hash(),"three learners, one defensible at first, two in the end, and the answer to talk about: %s" % [Results.by_lesson(found,cases)])
	var page: Dictionary=Results.report(records,cases,"North & Sons",{"name":"Safe <Co>","logo":"QUJD"})
	check(page.html.contains("North &amp; Sons") and page.html.contains("Safe &lt;Co&gt;") and page.html.contains("base64,QUJD") and page.html.contains("&lt;b&gt;Cy&lt;/b&gt;") and not page.html.contains("<b>Cy"),"the page names the client and provider, and typed names cannot add markup")
	for shown in [page.text,page.html.xml_unescape()]: check(shown.contains(Results.LIMITS) and shown.contains("not reviewed by a qualified person"),"the report says what it does not prove and that the lessons are unreviewed")
	# T-082: two of three responses are defensible, so a guess is not counted unless its cost was named too.
	var guessed: Dictionary=learner("d4","Dee",entry,[])
	guessed.attempts=[Results.attempt(entry,entry.responses[good],false)]
	var blind: Dictionary=Results.by_lesson(Results.rows([guessed]),cases)[0]
	check(blind.first==0 and blind.any==0 and blind.wrong.is_empty() and Results.csv([guessed],cases).contains("Defensible, but its cost was not named"),"a defensible pick whose cost was not named is reported as that: %s" % blind)
	var old: Dictionary=learner("e5","Eli",entry,[good])
	old.attempts[0].hazard.erase("cost_named")
	check(Record.validate(old)!="bad hazard answer" and Results.by_lesson(Results.rows([old]),cases)[0].first==1,"an answer kept before that question still counts")
	var csv: String=Results.csv(records,cases,"North")
	check(csv.split("\n",false).size()==5 and csv.contains("North,'=1+1,b2,"),"the spreadsheet has every answer once, and a name cannot run as a formula")
	check(Results.report([],cases).text.contains("No hazard lesson answers are recorded yet.") and Results.report([],cases).empty,"an empty group says so")
	var gone: Dictionary=Results.report(records,[])
	check(gone.text.contains(str(entry.title)) and gone.text.contains(str(entry.responses[bad].label)),"an answer to a lesson that no longer exists still reads the same")
	ReportUi.client="North"
	ReportUi.show(game,records,func(): pass)
	check(game.report_text.text.contains("Hazard training report · North") and link(game,"Save printable page")!=null and link(game,"Save every answer as a spreadsheet (CSV)")!=null,"the trainer can read and save the report")
	ReportUi.show(game,[],func(): pass)
	check(link(game,"Save printable page")==null and link(game,"Save all facilitator guides (contain the answers)")!=null,"an empty report cannot be saved, the guides can")
	ReportUi.client=""
	game.report_dialogs.show_cohort_view()
	check(link(game,"Hazard training report")!=null,"the cohort view links to the report")
	L.select_locale("es")
	var spanish: Dictionary=Results.report(records,cases)
	check(spanish.text.contains("Informe de formación sobre peligros") and spanish.text.contains(str(entry.es.title)) and spanish.html.contains('lang="es"'),"the report reads in Spanish")
	L.select_locale("en")

func the_guides(game, cases: Array) -> void:
	for lang in ["en","es"]:
		L.select_locale(lang)
		for entry in cases:
			var guide: String=Results.guide(entry)
			var read: Dictionary=preload("res://game/sim/figure_labels.gd").marked(entry) # each figure stands with its label (#1527)
			check(read.responses.all(func(r): return guide.contains(str(Results.text(r,"label"))) and guide.contains(str(Results.text(r,"debrief")))) and entry.sources.all(func(s): return guide.contains(str(s.url)))
				and guide.contains(str(Results.text(read.follow_up,"principle"))) and guide.contains(L.t(Ui.Module.label_for(entry).en)) and guide.contains(L.t("Session plan")),"%s %s: the guide has every answer, the follow-up, the sources and the review status" % [lang,entry.id])
	L.select_locale("en")
	game.shell.settings.set_value("gameplay","trainer_controls",false)
	Ui.show_case(game,str(cases[0].id))
	check(link(game,"Save the facilitator guide (contains the answers)")==null,"a learner is not offered the answers")
	game.shell.settings.set_value("gameplay","trainer_controls",true)
	Ui.show_case(game,str(cases[0].id))
	check(link(game,"Save the facilitator guide (contains the answers)")!=null,"a trainer is offered the guide")

func the_package(game, entry: Dictionary, other: Dictionary) -> void:
	var calls: Array=[]
	var text: Array=[JSON.stringify({"hazard_lesson":entry.id})]
	Scorm.fake=func(code: String):
		calls.append(code)
		return text[0] if code.begins_with("window.unmCase") else "true"
	Scorm.launch(game.start_workplace_case,func(): return game.model,game.set_status,game.open_hazard_lesson)
	check(Scorm.lesson==str(entry.id) and Scorm.case_name.is_empty() and game.report_text.text.contains(str(entry.situation)),"the package opens its lesson")
	calls.clear()
	Ui.ask_guess(game,str(other.id),0,Ui.player_cases())
	check(calls.is_empty(),"another lesson answered inside the package sends nothing")
	Ui.ask_guess(game,str(entry.id),0,Ui.player_cases())
	check(calls==["String(!!window.unmScorm && window.unmScorm.finish(null))"],"the first answer completes the lesson, without a score: %s" % [calls])
	text[0]=JSON.stringify({"hazard_lesson":"no-such-lesson"})
	Scorm.launch(game.start_workplace_case,func(): return game.model,game.set_status,game.open_hazard_lesson)
	check(Scorm.lesson.is_empty() and game.status.text.contains("does not have that lesson"),"an unknown lesson says so and reports nothing")
	Scorm.fake=Callable() # a lambda left in a static variable crashes the engine on exit

func run() -> void:
	L.install()
	L.select_locale("en")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	var cases: Array=Ui.player_cases()
	var entry: Dictionary=cases[0]
	var bad: int=entry.responses.find(entry.responses.filter(func(r): return not r.defensible)[0])
	var good: int=entry.responses.find(entry.responses.filter(func(r): return r.defensible)[0])
	the_record(game,entry,good,bad)
	the_report(game,entry,good,bad,cases)
	the_guides(game,cases)
	the_package(game,entry,cases[1])
	game.queue_free()
	await process_frame
	if failures.is_empty(): print("PASS: hazard results %d checks: ACC-5700 ACC-5701 ACC-5702 ACC-5703 " % checks)
	quit(0 if failures.is_empty() else 1)

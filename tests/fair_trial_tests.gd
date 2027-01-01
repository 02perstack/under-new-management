extends "res://tests/test_case.gd"
## Epic #1491 on screen: a follow-up is marked and reported, small groups stay hidden, and a study file is shown before it is saved.
const L=preload("res://game/ui/localization.gd")
const Record=preload("res://game/sim/learner_record.gd")
const StudyFile=preload("res://game/sim/study_file.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const TrialUi=preload("res://game/ui/trial_ui.gd")
const Rubric=preload("res://game/sim/run_rubric.gd")
const Chart=preload("res://game/ui/page_chart.gd")
var game

func attempt(id: String, score, day: String="2026-12-01") -> Dictionary:
	return {"attempt_id":id,"scenario":"The Rush Order","scenario_version":1,"started":day+"T09:00:00","finished":day+"T09:30:00","status":"completed","outcome_score":40.0,
		"process_score":score,"rubric_version":1,"hints_used":0,"reflection":"","achievements":[],"competency":{"verified":false,"verified_by":null}}

func text() -> String:
	return game.report_text.text

func press(label: String) -> void:
	for link in game.report_links.get_children():
		if link is Button and link.text.begins_with(label) and not link.is_queued_for_deletion():
			link.pressed.emit()
			return
	check(false,"no button "+label+" in "+str(game.report_links.get_children().map(func(link): return link.get("text"))))

func dialog(name: String) -> ConfirmationDialog:
	return game.get_node(name)

func answer(name: String, fields: Dictionary) -> void:
	var open: ConfirmationDialog=dialog(name)
	for key in fields:
		var field=open.find_child(key,true,false)
		if field is OptionButton: field.select(fields[key])
		else: field.text=fields[key]
	open.confirmed.emit()
	open.hide()
	await process_frame

func kept() -> Dictionary:
	var record=Record.new()
	record.load_record()
	return record.data

func speak(locale: String) -> void:
	game.shell.settings.set_value("accessibility","locale",locale)
	game.shell.apply_settings()

func marking() -> void:
	var record=Record.new()
	record.add_attempt(attempt("s1",70.0,"2027-01-20"))
	record.add_attempt(attempt("s0",50.0))
	record.save_record()
	game.report_dialogs.recorded_attempt="s1"
	game.report_dialogs.show_run_scoring()
	press("Follow-up attempt: no")
	check(dialog("FollowUp").find_child("Day",true,false).text=="2027-01-20","the day of the run is filled in")
	await answer("FollowUp",{"Day":"2027-02-30","Purpose":"The limit in a new shop"})
	check(kept().attempts.all(func(a): return a.get("follow_up")==null) and game.status.text.contains("YYYY-MM-DD"),"a day that does not exist is refused: "+game.status.text)
	press("Follow-up attempt: no")
	await answer("FollowUp",{"Purpose":"The limit in a new shop"})
	check(kept().attempts[0].follow_up=={"date":"2027-01-20","purpose":"The limit in a new shop"},str(kept().attempts[0]))
	game.report_dialogs.show_cohort_view()
	press("Follow-up some weeks later")
	check(text().contains("Invited: 1. Came back: 1. Stopped before the end: 0. Did not come back: 0.") and text().contains("Learners with an assessed follow-up: 1. Those who also have an earlier score: 1.") and text().contains("Stopped means that somebody opened a follow-up case"),text())
	check(text().contains("Scores from fewer than 10 learners are never shown here") and text().contains("Beside another page") and not text().contains("nobody can be picked out"),"#1531: the page promises only what it can keep: "+text())
	for hidden in ["70","50","Mean score","Measurement"]: check(not text().contains(hidden),"one learner can be picked out by "+hidden+": "+text())
	check(text().contains("1 of them had met the case before"),"the same case twice is not a new one: "+text())
	game.report_dialogs.show_run_scoring()
	press("Follow-up attempt: 2027-01-20")
	check(dialog("FollowUp").find_children("*","Label",true,false).any(func(label): return label.text.begins_with("This learner had met this case before")),"the trainer is told while marking")
	dialog("FollowUp").hide()
	dialog("FollowUp").free()
	speak("es")
	TrialUi.mark_follow_up(game,record,record.data.attempts[0],func(): pass)
	check(dialog("FollowUp").find_children("*","Label",true,false).any(func(label): return label.text.begins_with("Este alumno ya conocía este caso")),"and in Spanish")
	dialog("FollowUp").hide()
	dialog("FollowUp").free()
	speak("en")
	press("Follow-up attempt: 2027-01-20")
	await answer("FollowUp",{"Purpose":""})
	check(kept().attempts[0].follow_up==null,"an empty purpose takes the mark away")

## #1782: opening a case is enough to have met it.
func opening() -> void:
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/short-delivery.json")).is_empty(),"the case starts")
	check(kept().get("opened",{}).keys()==["The short delivery"] and Record.is_day(kept().opened["The short delivery"]),"an opened case is in the record: "+str(kept().get("opened")))

## #1531: a follow-up that is saved and finished on the next day began on its first day, so the learner had not met the case before.
func resuming() -> void:
	var first_day:="2027-01-20T09:00:00"
	var later: Dictionary=attempt("r1",70.0,"2027-01-21").merged({"scenario":"The short delivery"},true)
	game.run_started=first_day
	for text in [game.portable_save_text(),JSON.stringify(game.snapshot_envelope("",{}))]:
		game.run_started="2027-01-21T09:00:00"
		game.restore_save_data(game.parse_save_text(text))
		later.started=game.run_started
		check(game.run_started==first_day and not Record.met_before([],{"The short delivery":"2027-01-20"},later),"the run keeps its first day: "+game.run_started)
		check(Record.met_before([],{"The short delivery":"2027-01-19"},later),"opened on an earlier day is still not new")
	var old: Dictionary=game.parse_save_text(game.portable_save_text())
	for bad in [null,5,"soon",{}]:
		old.run_started=bad
		game.restore_save_data(old)
		check(Record.is_day(game.run_started.left(10)) and game.run_started!=first_day,"a save without a proper start begins now: "+str(bad))

## Ten learners for each record, all with the same results, because a smaller group is never shown.
func tens(records: Array) -> Array:
	var out: Array=[]
	for i in 10: out.append_array(records.map(func(r): return r.merged({"learner_id":"%s-%d" % [r.learner_id,i]},true)))
	return out

## #1531: what lasted and what faded, in words, for the people who have both scores.
func fading() -> void:
	var marked:=func(id: String, level: float, extra: Dictionary) -> Dictionary:
		var levels:={}
		for c in Rubric.CRITERIA: levels[c]=level
		levels.merge(extra,true)
		return {"assessments":[{"levels":levels,"total":50.0,"assessed":9.0}]}
	var records: Array=[{"version":1,"learner_id":"a","display_name":"","attempts":[attempt("a1",60.0).merged(marked.call("a1",1.0,{})),
		attempt("a2",50.0,"2027-01-20").merged(marked.call("a2",1.0,{"measurement":0.0})).merged({"scenario":"Repair depot","follow_up":{"date":"2027-01-20","purpose":"x"}},true)]},
		{"version":1,"learner_id":"b","display_name":"","attempts":[attempt("b1",30.0,"2027-01-20").merged({"scenario":"Repair depot","follow_up":{"date":"2027-01-20","purpose":"x"}},true)]}]
	records=tens(records)
	records.append({"version":1,"learner_id":"c","display_name":"","attempts":[attempt("c1",null,"2027-01-21").merged({"scenario":"Repair depot"},true)]})
	TrialUi.show_follow_up(game,records,func(): pass)
	check(text().contains("10 of them also have an earlier score: 60 before and 50 at the follow-up.") and not text().contains("The same learners before"),text())
	check(text().contains("Came back: 21.") and text().contains("1 of those who came back finished a follow-up case, but the run is not marked"),text())
	check(text().contains("What faded most comes first.") and not text().contains("No criterion fell"),text())
	check(text().find("Measurement: 1 before, 0 at the follow-up")>0 and text().find("Measurement: 1 before")<text().find("Execution: 1 before, 1 at the follow-up"),"what faded most comes first: "+text())
	speak("es")
	TrialUi.show_follow_up(game,records,func(): pass)
	for english in ["earlier score","Scores from","came back","faded","before","follow-up","Measurement"]: check(not text().contains(english),"no English: "+english)
	speak("en")

## #1531: when nothing faded, the page does not say that something did.
func rising() -> void:
	for gain in [0.0,1.0]:
		var learner: Dictionary={"version":1,"learner_id":"a","display_name":"","attempts":[attempt("a1",50.0),attempt("a2",60.0,"2027-01-20").merged({"scenario":"Repair depot","follow_up":{"date":"2027-01-20","purpose":"x"}},true)]}
		for i in 2:
			var levels:={}
			for c in Rubric.CRITERIA: levels[c]=1.0+i*gain
			learner.attempts[i].assessments=[{"levels":levels,"total":50.0,"assessed":9.0}]
		TrialUi.show_follow_up(game,tens([learner]),func(): pass)
		check(text().contains("No criterion fell, and the one that rose least comes first.") and not text().contains("faded most"),text())
	speak("es")
	check(L.t("No criterion fell, and the one that rose least comes first.").begins_with("Ningún criterio bajó"),"and in Spanish")
	speak("en")

func questions() -> void:
	game.report_dialogs.show_learner_record()
	press("Questions about you")
	check(dialog("AboutYou").find_child("Years",true,false).selected==0,"nothing is chosen in advance")
	await answer("AboutYou",{"Language":"Euskara","Years":2})
	check(kept().about=={"first_language":"Euskara","years_in_job":"1 to 5 years"},str(kept().get("about")))
	game.report_dialogs.show_learner_record()
	check(not text().contains("Euskara"),"the record page does not show it to somebody looking over a shoulder")
	press("Questions about you")
	await answer("AboutYou",{"Language":"","Years":0})
	check(not kept().has("about"),"empty answers are taken out")

func records(sizes: Dictionary, scores: Dictionary) -> Array:
	var out: Array=[]
	for years in sizes:
		for i in sizes[years]:
			out.append({"version":1,"learner_id":years+str(i),"display_name":"","about":{"years_in_job":years},"attempts":[attempt(years+str(i),scores.get(years,50.0)+(4.0 if i%2==0 else -4.0))]})
	return out

func grouped() -> void:
	var back:=func(): pass
	var small: Array=records({"Less than 1 year":12,"More than 5 years":3},{})
	TrialUi.show_groups(game,small,"latest","years_in_job",back)
	check(text().contains("A group of fewer than 10 learners is never shown here. Beside another page") and not text().contains("nobody can be picked out"),"#1531: two pages together can still give a person away, and the page says so: "+text())
	check(text().contains("No group is large enough to show. Learners with an assessed case: 15.") and not text().contains("More than 5 years") and not text().contains("Less than 1 year"),text())
	check(game.session_panels.briefing.find_children("PageChart*","",true,false).is_empty(),"no chart either")
	var clear: Array=records({"Less than 1 year":12,"More than 5 years":10},{"Less than 1 year":70.0})
	TrialUi.show_groups(game,clear,"latest","years_in_job",back)
	check(text().contains("Less than 1 year: mean 70 from 12 learners") and text().contains("difference in the mean score is 20 points, and anything from 15.9 to 24.1 fits") and text().contains("Less than 1 year scored higher in this class"),text())
	var drawn: Array=game.session_panels.briefing.find_children("*","Control",true,false).filter(func(node): return node.get_script()==Chart)
	check(drawn.size()==1 and drawn[0].kind=="ranges" and drawn[0].legend.size()==2,"a chart with a shape and a word for each mark")
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless": check(drawn[0].hits.size()==2,"both groups are drawn")
	TrialUi.show_groups(game,records({"Less than 1 year":12,"More than 5 years":10},{}),"latest","years_in_job",back)
	check(text().contains("too uncertain to say which group did better") and not text().contains("scored higher"),text())
	speak("es")
	TrialUi.show_groups(game,clear,"latest","years_in_job",back)
	check(text().contains("Menos de 1 año: media 70 con 12 alumnos") and text().contains("sacó mejor puntuación") and not text().contains("learners"),text())
	TrialUi.show_follow_up(game,clear,back)
	check(text().contains("Personas invitadas: 22") and not text().contains("Invited"),text())
	speak("en")

## #1784, #1786, #1788: what is shown is what is written, nothing exists before the button, and nothing in it names a person.
func study() -> void:
	var record: Dictionary={"version":1,"learner_id":"secret-id","display_name":"Pat Example","about":{"first_language":"Euskara"},"attempts":[
		attempt("k1",70.0,"2026-12-01"),attempt("k2",70.0,"2026-12-01"),attempt("k3",70.0,"2026-12-23"),
		attempt("k4",null,"2026-12-10").merged({"reflection":"my private words","lesson":{"kind":"module","id":"m","title":"Private title","result":"passed"}},true),
		attempt("k5",null,"2026-12-11").merged({"hazard":{"defensible":true,"lesson":"l","title":"t","response":"r","label":"b"}},true)]}
	var file: String=StudyFile.text(record)
	var data: Dictionary=JSON.parse_string(file)
	check(data.days==4 and data.weeks==3 and data.cases==3 and data.lessons==1 and data.hazard_answers==1,file)
	check(data.keys()==["format","version"]+StudyFile.MEASURES.map(func(measure): return measure[0]),"the measures of the list and nothing else: "+str(data.keys()))
	for private in ["secret-id","Pat","Euskara","2026-12","private","Private","70"]: check(not file.contains(private),"left out: "+private)
	var shown: String=StudyFile.preview(file)
	for measure in StudyFile.MEASURES:
		var value: String=str(data[measure[0]]) if data[measure[0]] is String else str(int(data[measure[0]]))
		check(shown.contains("%s: %s\n" % [measure[1],value]),"the preview shows %s as it is in the file" % measure[0])
	data=JSON.parse_string(StudyFile.text({"attempts":[]}))
	check(data.days==0 and data.weeks==0,"an empty record")
	for measure in StudyFile.MEASURES: check(FileAccess.get_file_as_string("res://docs/PRIVACY.md").contains(measure[1]),"docs/PRIVACY.md lists "+measure[1])
	var before: Array=Array(DirAccess.get_files_at("user://"))
	game.report_dialogs.show_learner_record()
	press("Take part in a study")
	var asked: ConfirmationDialog=dialog("StudyFile")
	check(asked.find_child("Preview",true,false).text==StudyFile.preview(StudyFile.text(kept())),"everything is shown first")
	check(Array(DirAccess.get_files_at("user://"))==before,"no file before the button")
	asked.canceled.emit()
	await process_frame
	check(Array(DirAccess.get_files_at("user://"))==before and game.get_children().all(func(child): return child.get_script()!=Exchange),"cancel writes nothing and asks nothing")
	press("Take part in a study")
	dialog("StudyFile").hide() # as the OK button does before it reports
	dialog("StudyFile").confirmed.emit()
	var picker: Array=game.get_children().filter(func(child): return child.get_script()==Exchange)
	check(picker.size()==1 and Array(DirAccess.get_files_at("user://"))==before,"the button asks for a place; the file is not written yet")
	for child in picker: child.free()

func key(code: Key, shift: bool=false) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.shift_pressed=shift
		event.pressed=down
		root.push_input(event)
	await process_frame

## Tab goes through each dialog and comes round again, and Escape closes it. The problem report has the same kind of text box.
func keyboard() -> void:
	var record=Record.new()
	record.add_attempt(attempt("k1",50.0))
	for row in [["FollowUp",func(): TrialUi.mark_follow_up(game,record,record.data.attempts[0],func(): pass),4],["AboutYou",func(): TrialUi.edit_about(game,func(): pass),4],["StudyFile",func(): TrialUi.open_study(game),3],["ProblemReport",game.shell.open_problem_report,3]]:
		row[1].call()
		await process_frame
		await process_frame
		var open: ConfirmationDialog=game.shell.get_node_or_null(row[0]) if game.shell.has_node(row[0]) else dialog(row[0])
		for shift in [false,true]:
			var seen: Array=[]
			for i in row[2]:
				seen.append(open.gui_get_focus_owner())
				await key(KEY_TAB,shift)
			check(not null in seen and seen.all(func(control): return seen.count(control)==1) and open.gui_get_focus_owner()==seen[0],"Tab goes round in %s, shift %s: %s" % [row[0],shift,seen])
		await key(KEY_ESCAPE)
		await process_frame
		check(not is_instance_valid(open) or not open.visible,"Escape closes "+row[0])

func run() -> void:
	root.gui_embed_subwindows=true
	DirAccess.remove_absolute("user://learner_record.json")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.enter_session()
	await marking()
	opening()
	resuming()
	fading()
	rising()
	await questions()
	await grouped()
	await study()
	await keyboard()
	DirAccess.remove_absolute("user://learner_record.json")
	game.queue_free()
	await process_frame
	if failures.is_empty(): print("PASS: fair trial %d checks: follow-ups, groups, uncertainty and a study file that is shown first." % checks)
	else: print("FAIL: %d of %d fair trial checks failed." % [failures.size(),checks])
	quit(int(not failures.is_empty()))

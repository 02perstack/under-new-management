extends "res://tests/test_case.gd"
## ACC-6105 (#1575): three questions for each kind of decision, printed beside the learner's own decisions, and a judgement kept with its reason.

const ScenarioIo=preload("res://game/sim/scenario_io.gd")
const Exam=preload("res://game/sim/oral_exam.gd")
const Ui=preload("res://game/ui/oral_exam_ui.gd")
const Record=preload("res://game/sim/learner_record.gd")
const RoleDayUi=preload("res://game/ui/role_day_ui.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	for kind in Exam.KINDS:
		check(Exam.QUESTIONS[kind].size()==3 and Exam.QUESTIONS[kind].all(func(question): return question.ends_with("?") or question.ends_with(".")),"three questions for: "+kind)
		for question in Exam.QUESTIONS[kind]: check(L.has_spanish(question),"in Spanish: "+question)
	headings()
	decisions()
	judgement()
	await screen()
	if failures.is_empty(): print("PASS: a finished case prints its decisions with three questions each, and the judgement is kept with its reason.")
	quit(0 if failures.is_empty() else 1)

## ACC-6516 (#62): each heading of the list begins with a capital, also where the same words stand inside a sentence elsewhere.
func headings() -> void:
	for locale in ["en","es"]:
		L.select_locale(locale)
		for kind in Exam.KINDS:
			for detail in ["","Ren"]:
				var head: String=Ui.words({"kind":kind,"detail":detail})
				check(head[0]==head[0].to_upper() and head.to_lower().begins_with(L.t(kind).to_lower()),"%s: the heading begins with a capital: %s" % [locale,head])
	L.select_locale("en")

func decisions() -> void:
	var model=ScenarioIo.parse(FileAccess.get_file_as_string("res://Training/rush-order.json")).model
	var opening: Dictionary=model.s.duplicate(true)
	check(Exam.of_shift(model,opening)==[{"kind":"Changed nothing","detail":""}],"a shift without a change is a decision too")
	model.buy_material(1)
	model.s.workers[0].skills.append(99)
	var rows: Array=Exam.of_shift(model,opening)
	check(rows.map(func(row): return row.kind)==["Trained someone","Bought material"] and rows[0].detail==str(model.s.workers[0].name) and rows[1].detail.begins_with("$"),"each decision with whom or how much: %s" % [rows])
	model.s.stations[0].equipment_level=2
	var taken: Dictionary=model.s.duplicate(true) # another learner's floor, taken over as it stands
	taken.workers[0].training=30
	model.s.workers[0].training=20
	check(Exam.of_shift(model,taken)==[{"kind":"Changed nothing","detail":""}],"what the one before had decided is not this learner's: %s" % [Exam.of_shift(model,taken)])
	model.s.workers[0].merge({"training":0,"skills":model.s.workers[0].skills+[98]},true) # that course ends in this learner's shift
	taken.workers[0].train_kind=98
	check(Exam.of_shift(model,taken)==[{"kind":"Changed nothing","detail":""}],"nor is a course that was already running: %s" % [Exam.of_shift(model,taken)])
	model.s.workers[0].merge({"training":5,"train_kind":97},true)
	check(Exam.of_shift(model,taken)[0]=={"kind":"Trained someone","detail":str(model.s.workers[0].name)},"the next course for the same person is")
	model.s.workers[0].merge({"training":0,"train_kind":98},true)
	model.s.stations[0].cell=[0,0]
	check(Exam.of_shift(model,taken)[0].kind=="Changed nothing","nor is it after the machine was moved")
	model.s.stations[1].equipment_level=2
	rows=Exam.of_shift(model,taken)
	check(rows.size()==1 and rows[0].kind=="Upgraded a machine" and rows[0].detail==model.station_name(model.s.stations[1]),"only the new upgrade is: %s" % [rows])
	var open_day: Array=Exam.of_case("pile_at_the_bench",[0,0,2,4],false) # its first answer brings a moment that no other answer has
	check(open_day.size()==4 and open_day[1].detail.begins_with("Send Mara on the course") and open_day.all(func(row): return not row.detail.is_empty()),"every decision of a day without a question: %s" % [open_day])

func judgement() -> void:
	var record=Record.new("user://oral_test.json")
	var id: String=record.record_run("A case",80,"2026-01-01T08:00:00")
	var decision: Dictionary={"kind":"Bought material","detail":"$500"}
	check(Exam.judge(record,id,decision,"sound","  ","Kim")!="" and Exam.judge(record,id,decision,"sound","Named the order","")!="","a judgement needs a reason and a name")
	check(Exam.judge(record,"nobody",decision,"sound","x","Kim")!="","and an attempt")
	check(Exam.judge(record,id,decision,"brilliant","x","Kim")!="" and not record.data.attempts[0].has("oral"),"and one of the three levels")
	check(Exam.judge(record,id,decision,"not_yet","Could not say which order","Kim")=="" and Exam.judge(record,id,decision,"sound","Asked again, named order 3","Kim")=="","it is kept")
	var again=Record.new("user://oral_test.json")
	again.load_record()
	check(again.data.attempts[0].oral.size()==2 and Exam.latest(again.data.attempts[0],decision).reason=="Asked again, named order 3","both stay, the latest counts")
	check(again.data.attempts[0].outcome_score==80 and again.data.attempts[0].process_score==null,"it changes no score")
	check(Record.validate(JSON.parse_string(again.export_text())).is_empty(),"the instructor can import it")
	var forged: Dictionary=JSON.parse_string(again.export_text())
	forged.attempts[0].oral[0].reason=""
	check(not Record.validate(forged).is_empty(),"a judgement without its reason is refused")
	DirAccess.remove_absolute("user://oral_test.json")

func screen() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.settings.set_value("gameplay","trainer_controls",true)
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/rush-order.json"))
	game.model.buy_material(1)
	var record=Record.new()
	record.load_record()
	var id: String=record.record_run("The Rush Order",50,"2026-01-01T08:00:00")
	Ui.of_shift(game,"")
	check(texts(game).contains("Save the decisions") and not texts(game).contains("Judge the answers"),"without a finished case there is nothing to judge")
	Ui.of_shift(game,id)
	check(game.report_text.text.contains("Bought material: $") and game.report_text.text.contains("1. Which order needed it"),"the decision stands with its questions: "+game.report_text.text)
	link(game,"Judge the answers: Bought material")
	game.report_links.find_child("Judge",true,false).text="Kim"
	link(game,"Not yet")
	check(texts(game).contains("Who judges"),"without a reason nothing is kept")
	game.report_links.find_child("Reason",true,false).text="Could not say which order"
	link(game,"Not yet")
	check(game.report_text.text.contains("Not yet, says Kim: Could not say which order"),"the page shows the judgement: "+game.report_text.text)
	game.report_dialogs.show_learner_record()
	check(game.report_text.text.contains("Asked aloud. Bought material") and game.report_text.text.contains("Could not say which order"),"so does the learner record")
	var page: String=Ui.page({"title":"A case","decisions":[{"kind":"Hired someone","detail":"<b>Ana</b>"}],"expected":"More people"})
	check(page.contains("&lt;b&gt;Ana") and page.count("<li>")==3 and page.contains("More people"),"the printed page has the decision, its questions and what the learner expected")
	var case_id: String="change-the-record"
	var picks: Array=preload("res://game/sim/role_day.gd").entry_for(case_id).moments.map(func(_moment): return 0)
	RoleDayUi.keep(game,case_id,picks,true)
	Ui.of_case(game,case_id,"Change the record",picks,true)
	check(texts(game).contains("Judge the answers: Chose in a case: Write down what you measured"),"a dilemma can be questioned too: "+texts(game).left(400))
	L.select_locale("es")
	Ui.of_shift(game,id)
	for word in ["Which order","Bought","The learner","Judge"]: check(not (game.report_text.text+texts(game)).contains(word),"in Spanish: "+word)
	L.select_locale("en")
	game.free()

func texts(game) -> String:
	return "\n".join(game.report_links.get_children().filter(func(child): return (child is Button or child is Label) and not child.is_queued_for_deletion()).map(func(child): return child.text))

func link(game, words: String) -> void:
	var found: Array=game.report_links.get_children().filter(func(child): return child is Button and not child.is_queued_for_deletion() and child.text.contains(words))
	check(found.size()>0,"there is a link \"%s\" in: %s" % [words,texts(game)])
	if found.size()>0: found[0].pressed.emit()

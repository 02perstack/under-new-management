extends "res://tests/test_case.gd"
## #1560: the learner writes a question, a measure and what would change their mind before any choice is shown; the Ghost experiment
## answers it, and the log keeps what each test ruled out.

const Model=preload("res://game/sim/simulation.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const GhostVariants=preload("res://game/sim/ghost_variants.gd")
const Log=preload("res://game/sim/experiment_log.gd")
const L=preload("res://game/ui/localization.gd")
const TEST={"question":"Does buying early pay?","expects":"I keep more cash.","measure":"cash","than":"less","limit":0}

var game

func _initialize() -> void:
	if isolated_profile(self): call_deferred("run")

func told(test: Dictionary, differences: Array, same: bool=false) -> String:
	var cases: Array=range(differences.size()).map(func(index): return {"stress":{} if index==0 else {"supplier_delay":index*10},"difference":differences[index]})
	return "\n".join(Experiment.own_answer({"test":test,"minutes":60,"cases":cases,"same":same},func(sentence,values): return sentence % values,func(word): return word,func(amount): return "$%+d" % amount))

func rules() -> void:
	check(told(TEST,[-5,-1]).contains("Ruled out by your own rule: “I keep more cash.”"),"a result past the limit in every case rules out what was expected")
	check(told(TEST,[0,5]).contains("Ruled out for these cases: a difference of less than $+0."),"the limit itself is not past the limit, and the rest rules out the other result")
	var some: String=told(TEST,[5,-20])
	check(some.contains("same in every case") and some.contains("These change your mind: Supplier delay 10 min: $-20."),"a mixed result names the cases that change the mind: "+some)
	check(told(TEST.merged({"than":"more","measure":"on_time","limit":1},true),[2,3]).contains("Ruled out by your own rule"),"more than the limit works the other way round")
	check(told(TEST,[0,0],true).contains("rules nothing out") and not told(TEST,[0,0],true).contains("Ruled out") and told(TEST,[]).contains("could not be compared"),"two equal floors, or none to compare, rule nothing out")
	check(Experiment.own_test(TEST)==TEST,"a complete test is taken as it is")
	for broken in [{"question":" "},{"expects":7},{"measure":"luck"},{"measure":null},{"than":[]},{"limit":"1"},{"limit":NAN},{"limit":INF}]:
		check(Experiment.own_test(TEST.merged(broken,true)).is_empty(),"an incomplete or damaged test is refused: %s" % [broken])
	check(Experiment.own_test("x").is_empty() and Experiment.statement({"test":TEST.merged({"extra":1})}).test==TEST,"a file can add nothing to it")

func files() -> void:
	var plan=Model.new()
	plan.start_business(1)
	var ghost=plan.copy_model()
	var same: Dictionary=Experiment.run_configured(plan,ghost,"Mine","",30,{},{"test":TEST})
	var saved: Dictionary=GhostVariants.read_comparison(JSON.stringify({"format_version":1,"record_type":"trial","experiment":same,"current":plan.s,"baseline":ghost.s}))
	check(not saved.has("error") and Experiment.statement(saved.trial).test==TEST,"an exported trial keeps the test: %s" % saved.get("error",""))
	check(Experiment.own_outcome(same).same,"two equal floors are found to be equal")
	ghost.s.cash-=500
	plan.s.cap=int(plan.s.cap)+1
	var before: Dictionary=plan.s.duplicate(true)
	var record: Dictionary=Experiment.run_configured(plan,ghost,"Mine","",30,{"supplier_delay":10},{"test":TEST})
	var outcome: Dictionary=Experiment.own_outcome(record)
	check(outcome.cases.size()==2 and outcome.cases.all(func(row): return row.difference==500) and not outcome.same and plan.s==before,"the experiment measures the difference on copies: %s" % [outcome])
	var html: String=Report.html(Report.capture(plan,ghost,record))
	check(html.contains("<h2>A test of my own</h2>") and html.contains(TEST.question) and html.contains("a difference of less than $+0"),"the exported report has the question and its answer")
	DirAccess.remove_absolute(Log.PATH) # a run before this one may have left its log
	check(Log.read().is_empty() and Log.add(outcome).is_empty() and Log.read().size()==1,"the log builds itself")
	check(Log.valid(JSON.parse_string(FileAccess.get_file_as_string(Log.PATH))) and not Log.valid({"version":1,"tests":[{"day":"2027-01-03","test":TEST}]}),"a damaged log is noticed")
	Log.add(outcome.merged({"minutes":1},true))
	check(Log.delete(Log.read()[0]).is_empty() and Log.read().size()==1 and int(Log.read()[0].minutes)==1,"one test can be deleted, and only that one")
	for i in Log.MOST: Log.add(outcome.merged({"minutes":i},true))
	check(Log.read().size()==Log.MOST and int(Log.read()[-1].minutes)==Log.MOST-1,"the oldest tests go first")
	var file:=FileAccess.open(Log.PATH,FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	check(Log.read().is_empty() and not FileAccess.file_exists(Log.PATH) and Array(DirAccess.get_files_at("user://")).any(func(name): return name.begins_with("test_log.json.corrupt-")),"a log that cannot be read is kept aside")

func links() -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and not node is OptionButton and not node.is_queued_for_deletion())

func link(caption: String) -> Button:
	for node in links(): if node.text.begins_with(L.t(caption).get_slice("%",0).get_slice(" (",0)): return node
	check(false,"no button %s in %s" % [caption,links().map(func(node): return node.text)])
	return null

func field(key: String) -> Control:
	return game.report_links.get_children().filter(func(node): return not node.is_queued_for_deletion() and str(node.name).begins_with(key))[0]

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func tap(code: Key) -> void:
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=code
		key.pressed=down
		root.push_input(key)
		await process_frame

func screen(locale: String) -> void:
	game.shell.settings.set_value("accessibility","locale",locale)
	game.shell.store_settings()
	game.shell.apply_settings()
	game.launch_business(1)
	await settle()
	DirAccess.remove_absolute(Log.PATH)
	var ui=game.experiment_ui
	game.report_dialogs.show_report()
	game.report_panel.find_child("RunExperiment",true,false).pressed.emit()
	await settle()
	check(not game.experiment_panel.visible and game.report_panel.visible and field("OwnQuestion") is LineEdit,"the question comes before the choices")
	link("Go on: choose how to test it").pressed.emit()
	check(not game.experiment_panel.visible and game.status.text.contains(L.t("Fill in your question, the measure, what you expect and what would change your mind.")),"an unfinished test does not go on: "+game.status.text)
	field("OwnQuestion").text=TEST.question
	link("My earlier tests (%d)").pressed.emit()
	check(game.report_text.text.contains(L.t("You have not run a test of your own yet.")),"an empty log says so")
	link("Design a new test").pressed.emit()
	check(field("OwnQuestion").text==TEST.question,"what was typed is still there")
	field("OwnExpects").text=TEST.expects
	field("OwnMeasure").select(3)
	field("OwnThan").select(1)
	field("OwnLimit").value=-7
	await settle()
	link("Go on: choose how to test it").grab_focus()
	await tap(KEY_ENTER)
	check(game.experiment_panel.visible and ui.own.measure=="cash" and ui.own.limit==-7 and ui.own_line.visible and ui.own_line.text.contains(TEST.question) and not game.experiment_hypothesis.visible,"the keys alone lead to the choices, under the question")
	game.model.s.cap=int(game.model.s.cap)+1
	game.experiment_minutes.value=20
	game.experiment_limits.supplier_delay.value=5
	await ui.run_experiment(game.model.copy_model(),game.ghost.copy_model())
	check(not game.experiment_result.has("test") and Log.read().is_empty() and not ui.own.is_empty(),"a saved comparison is another floor: it neither answers the question nor enters the log")
	await ui.run_experiment()
	check(game.experiment_result.get("test",{}).get("question","")==TEST.question and game.experiment_result.hypothesis==TEST.expects,"the factory runs the learner's test")
	check(game.report_text.text.contains(L.f("Your question: %s",[TEST.question])) and game.report_text.text.contains(L.f("Ruled out for these cases: a difference of less than %s.",[L.signed_money(-7)])),"the report answers the question: "+game.report_text.text)
	link("My earlier tests").pressed.emit()
	check(game.report_text.text.contains(TEST.question) and game.report_text.text.contains(L.f("Ruled out for these cases: a difference of less than %s.",[L.signed_money(-7)])),"the log lists the test with what it ruled out: "+game.report_text.text)
	link("Design a new test").pressed.emit()
	check(field("OwnQuestion").text.is_empty(),"the next test starts with an empty page")
	link("Go on without a question").pressed.emit()
	check(game.experiment_name.text.is_empty(),"the old question is not the name of the next run: "+game.experiment_name.text)
	check(game.experiment_panel.visible and not ui.own_line.visible and game.experiment_hypothesis.visible,"the choices can still be reached without a question")
	await ui.run_experiment()
	check(not game.experiment_result.has("test") and Log.read().size()==1,"a run without a question is not in the log")
	ui.OwnTest.open(ui)
	field("OwnQuestion").text=TEST.question
	field("OwnExpects").text=TEST.expects
	link("Go on: choose how to test it").pressed.emit()
	ui.OwnTest.open(ui)
	link("Go on without a question").pressed.emit()
	check(game.experiment_name.text.is_empty(),"nor when the question was taken back before a run")
	ui.OwnTest.show_log(ui)
	var remove: Button=links().filter(func(node): return str(node.name).begins_with("DeleteTest"))[0]
	remove.grab_focus()
	await tap(KEY_ENTER)
	check(Log.read().size()==1 and remove.text==L.t("Press again to delete for good"),"deleting asks once more: "+remove.text)
	await tap(KEY_ENTER)
	check(Log.read().is_empty() and game.report_text.text.contains(L.t("You have not run a test of your own yet.")) and game.status.text.contains(L.t("Test deleted.")),"the second press deletes the test: "+game.status.text)
	game.model.s.minute+=1
	ui.OwnTest.open(ui)
	check(link("Go on: choose how to test it").disabled and game.report_text.text.contains(L.t("Trials require two aligned timelines before shift close.")) and not link("My earlier tests (%d)").disabled,"when no trial can run the page says why, and the log stays open")
	check(game.report_back.is_visible_in_tree(),"the way out stays")

func run() -> void:
	L.install()
	L.select_locale("en")
	rules()
	files()
	root.size=Vector2i(960,600)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	if game.shell.is_open(): game.shell.enter_session()
	for locale in ["en","es"]: await screen(locale)
	game.queue_free()
	await settle()
	print(("PASS: own test %d checks" % checks) if failures.is_empty() else ("FAIL: %d of %d own test checks" % [failures.size(),checks]))
	quit(int(not failures.is_empty()))

extends "res://tests/test_case.gd"
## ACC-6104 (#1580): a shift goes to a second learner with only the first one's note; what it leaves out turns up as news, and the end
## compares what was written with what was needed.

const ScenarioIo=preload("res://game/sim/scenario_io.gd")
const Passed=preload("res://game/sim/passed_on.gd")
const Ui=preload("res://game/ui/passed_on_ui.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	record()
	await hand_on()
	if failures.is_empty(): print("PASS: a second learner takes over a real shift with only its note, and the end compares note and need.")
	quit(0 if failures.is_empty() else 1)

func shop():
	return ScenarioIo.parse(FileAccess.get_file_as_string("res://Training/rush-order.json")).model

func fact(model, kind: String) -> Dictionary:
	return model.s[Passed.KEY].facts.filter(func(row): return row.kind==kind)[0]

func record() -> void:
	var model=shop()
	model.fail_station(0)
	model.fail_station(1)
	check(model.buy_material(1).contains("Arrival"),"a delivery is on the road")
	check(Passed.write(model," ",[])!="" and not model.s.has(Passed.KEY),"a note needs a name")
	check(Passed.write(model,"Ana",[{"about":"station:0","text":"The saw is broken, order a part"},{"about":"material:2","text":"Plenty left"},{"about":"job:0","text":"  "},{"about":"moon","text":"x"}])=="","a note is written")
	var note: Dictionary=model.s[Passed.KEY]
	check(note.lines.size()==2,"empty lines and unknown subjects are left out")
	var kinds: Array=note.facts.map(func(row): return row.kind)
	check(kinds.count("breakdown")==2 and "custody" in kinds,"what is needed comes from the floor: %s" % [kinds])
	check(model.state_problem().is_empty() and Passed.valid_state(JSON.parse_string(JSON.stringify(model.s))),"it is saved with the shift")
	var start: int=int(model.s.minute)
	model.tick()
	check(int(fact(model,"breakdown").found)<0,"nothing runs before somebody takes over")
	Passed.open(model)
	var both: Array=note.facts.filter(func(row): return row.kind=="breakdown")
	check(int(both[0].found)==start+1 and int(both[1].found)<0,"what the note names is known at once, the rest is not")
	for minute in Passed.FOUND_AFTER: model.tick()
	check(int(both[1].found)==start+1+Passed.FOUND_AFTER,"the other machine is found on the first round")
	var news: Array=model.s.event_history.filter(func(event): return str(event.text).begins_with("Not in the handover note: "))
	check(news.any(func(event): return str(event.text).contains("is broken")) and not news.any(func(event): return str(event.text).contains(both[0].text)),"what was missing is the news of the day: %s" % [news.map(func(event): return event.text)])
	model.s.stations[1].broken=false
	for minute in 5: model.tick()
	check(int(both[1].over)>0 and int(both[0].over)<0,"the record knows when a trouble was over")
	for minute in 400: model.tick()
	check(int(fact(model,"custody").over)>0,"a delivery is over when it is due")
	check(model.state_problem().is_empty(),"the game can still be saved: "+model.state_problem())
	var result: Dictionary=Passed.compare(model.s)
	check(result.facts.filter(func(row): return row.lines==["The saw is broken, order a part"]).size()==1 and result.extra==["Plenty left"],"written and needed stand side by side: %s" % result)
	for bad in [{"from":3},{"lines":[{}]},{"facts":[{"kind":"weather"}]},{"opened":-2},{"more":1}]:
		var state: Dictionary=model.s.duplicate(true)
		state[Passed.KEY].merge(bad,true)
		check(not Passed.valid_state(state),"a damaged note is refused: %s" % bad)

func hand_on() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/rush-order.json"))
	game.model.fail_station(0)
	Ui.open_writer(game)
	var dialog=game.get_node("HandShiftOn")
	var words: String="\n".join(dialog.find_children("*","Label",true,false).map(func(label): return label.text))
	check(not words.contains("broken"),"the writer is not told what is wrong")
	for size in [Vector2i(960,600),Vector2i(1440,900)]:
		root.size=size
		for frame in 4: await process_frame
		check(Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(Rect2(dialog.position,dialog.size)),"%s: the form is on the screen: %s" % [size,dialog.size])
	dialog.free()
	var before: String=JSON.stringify(game.model.s)
	var made: Dictionary=Ui.file_text(game,"Ana",[{"about":"floor:0","text":"All fine"}])
	check(not JSON.parse_string(made.text).has("run_started"),"the next learner's run begins when they take over")
	check(made.has("text") and JSON.stringify(game.model.s)==before,"the file is made and this game stays as it is: "+str(made.get("error","")))
	check(Ui.file_text(game,"",[]).has("error"),"a file needs a name")
	check(Ui.check_file(game,"{}")!="" and Ui.check_file(game,game.portable_save_text()).contains("no handover note"),"another file is refused")
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/late-kit.json"))
	check(Ui.take_over(game,made.text)=="","the second learner opens it")
	check(game.model.s.stations[0].broken and game.report_text.text.contains("Ana left you this floor") and game.report_text.text.contains("The shop as a whole: All fine") and not game.report_text.text.contains("broken"),
		"the real floor and only the note: "+game.report_text.text)
	check(Ui.check_file(game,game.portable_save_text()).contains("already"),"a shift is taken over once")
	for minute in Passed.FOUND_AFTER: game.model.tick()
	Ui.show_comparison(game)
	check(game.report_text.text.contains("In the note: NOT WRITTEN") and game.report_text.text.contains("is broken") and game.report_text.text.contains("All fine"),"the comparison names what was missing: "+game.report_text.text)
	check(Ui.page(game.model.s).contains("NOT WRITTEN") and Ui.page(game.model.s).contains("<table>"),"and prints")
	preload("res://game/ui/live_exercise_page.gd").show(game)
	var doors: Array=game.report_links.find_children("*","Button",true,false).map(func(button): return button.text.split("\n")[0])
	for door in ["Weekly review","Hand this shift on","Open a shift that somebody left you","The note I was left"]: check(door in doors,"the instructor's page leads to %s: %s" % [door,doors])
	L.select_locale("es")
	Ui.show_comparison(game)
	check(game.report_text.text.contains("NO ESCRITO") and not game.report_text.text.contains("is broken"),"in Spanish too: "+game.report_text.text)
	L.select_locale("en")
	game.free()

extends "res://tests/test_case.gd"
## ACC-6317 (#1581): the learner's decisions with their reasons, a pattern after three cases, and a rule of their own with what became of it.
const Rules=preload("res://game/sim/own_rules.gd")
const Ui=preload("res://game/ui/own_rules_ui.gd")
const FilmUi=preload("res://game/ui/decision_film_ui.gd")
const Film=preload("res://game/sim/decision_film.gd")
const Habit=preload("res://game/sim/daily_habit.gd")
const Kinds=preload("res://game/sim/mistake_kinds.gd")
const Log=preload("res://game/sim/decision_log.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const Record=preload("res://game/sim/learner_record.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle() -> void:
	for frame in 3: await process_frame

func link(node_name: String) -> Control:
	for b in game.report_links.get_children(): if b.name==node_name and not b.is_queued_for_deletion(): return b
	return null

func stop(minute: int, at: String="2026-12-01T10:00:00") -> Dictionary:
	return {"minute":minute,"at":at,"did":[["cap",minute]],"seen":{"cash":100,"open":3,"active":2,"cap":4,"due":{},"alerts":[{"category":"Safety","entity":"machine","index":1,"issue":"Safety stop","name":"Saw"},{"category":"Safety","entity":"machine","index":2,"issue":"Safety stop","name":"Press"}]}}

## A decision at which the learner missed one alert that no other decision shows.
func other_alert(minute: int) -> Dictionary:
	var made: Dictionary=stop(minute)
	made.seen.alerts=[{"category":"Safety","entity":"machine","index":minute,"issue":"Safety stop","name":"Saw"}]
	return made

func miss(run_name: String, minute: int, clue: int=0) -> void:
	check(Log.mark(run_name,"sandbox",stop(minute),Film.clues(stop(minute))[clue],true)=="","a mark is kept")

func run() -> void:
	L.install()
	L.select_locale("en")
	for path in [Journal.PATH,"user://learner_record.json"]: DirAccess.remove_absolute(path)
	logic()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await screen()
	for path in [Journal.PATH,"user://learner_record.json"]: DirAccess.remove_absolute(path)
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d own rules checks: a mistake that came back three times becomes a rule, and the rule is followed up." % checks)
	quit(0 if failures.is_empty() else 1)

func logic() -> void:
	miss("a",10)
	miss("a",10,1)
	for minute in [11,12,13]: miss("a",minute)
	check(Rules.patterns(Log.rows(),[],[]).is_empty(),"one alert that stays open is one case, however often it was missed: "+str(Rules.patterns(Log.rows(),[],[])))
	for minute in [11,12,13]: Log.mark("a","sandbox",stop(minute),Film.clues(stop(minute))[0],false)
	Log.mark("a","sandbox",other_alert(20),Film.clues(other_alert(20))[0],true)
	check(Rules.patterns(Log.rows(),[],[]).is_empty(),"two decisions are no pattern, and two clues of one decision count once")
	miss("b",10)
	check(Rules.patterns(Log.rows(),[],[])==[{"kind":"clue/Safety","count":3}],"the third case makes one: "+str(Rules.patterns(Log.rows(),[],[])))
	check(Rules.write("clue/Safety","  ")=="Write something first." and Rules.write("clue/Safety","x".repeat(281))!="" and Rules.rules().is_empty(),"a rule needs words, and not too many")
	check(Rules.write("clue/Safety","I read the alerts first.")=="" and Rules.patterns(Log.rows(),[],Rules.rules()).is_empty(),"a pattern with a rule is closed")
	check(Rules.tested(stop(30),Film.clues(stop(30))).is_empty() and Rules.tested(stop(30,"2099-01-01T10:00:00"),Film.clues(stop(30))).size()==1,"only a decision after the rule tests it")
	check(Rules.tested(stop(30,"2099-01-01T10:00:00"),[{"category":"Cash"}]).is_empty(),"and only one where such a clue could be seen")
	Rules.answer("clue/Safety","c",stop(5),false)
	Rules.answer("clue/Safety","c",stop(5),true)
	Rules.answer("clue/Safety","c",stop(9),false)
	check(Rules.tally(Rules.rules()[0],[])=={"kept":1,"times":2},"the last answer on a decision counts: "+str(Rules.rules()))
	# Lessons: the same lesson twice on one day is one case, and later answers decide whether the rule held.
	var lesson=func(key: String, at: String, missed: bool) -> Dictionary: return {"key":key,"at":at,"missed":["output_first"] if missed else [],"handled":[] if missed else ["output_first"]}
	var events: Array=[lesson.call("case/x","2026-12-01T09:00:00",true),lesson.call("case/x","2026-12-01T10:00:00",true),lesson.call("case/y","2026-12-02T09:00:00",true)]
	check(Rules.patterns([],events,[]).is_empty(),"one lesson twice on a day is one case")
	check(Rules.patterns([],range(3).map(func(i): return lesson.call("case/x","2026-12-%02dT09:00:00" % (i+1),true)),[]).is_empty(),"and one lesson on three days is one case too")
	var look: Dictionary=Habit.habit("look")
	var daily: Dictionary={}
	for one in look.situations: for pick in 3: if one.options[pick].get("mistake","")=="taken_on_trust" and not daily.has(one.id): daily[one.id]={"day":"2026-12-%02d" % (daily.size()+1),"pick":pick}
	check(daily.size()<3 or Rules.patterns([],Kinds.met({"attempts":[]},daily),[]).any(func(row): return row.count==daily.size()),"different daily situations are different cases: "+str(daily.keys()))
	check(Rules.tally({"kind":"mistake/taken_on_trust","text":"t","at":"2026-11-01T09:00:00","kept":[]},Kinds.met({"attempts":[]},daily)).times==0,"but they do not test a rule, because a good answer there names no kind")
	events.append(lesson.call("case/z","2026-12-03T09:00:00",true))
	check(Rules.patterns([],events,[])==[{"kind":"mistake/output_first","count":3}],"three lessons show a pattern")
	var rule: Dictionary={"kind":"mistake/output_first","text":"t","at":"2026-12-04T09:00:00","kept":[]}
	check(Rules.tally(rule,events).times==0 and Rules.tally(rule,events+[lesson.call("case/w","2026-12-05T09:00:00",false),lesson.call("case/v","2026-12-06T09:00:00",true)])=={"kept":1,"times":2},"later cases say whether the mistake returned")
	check(Rules.tally(rule,events+[lesson.call("case/y","2026-12-06T09:00:00",true),lesson.call("case/x","2026-12-07T09:00:00",true)]).times==0,"the same case again tests no rule, in neither direction")
	check(Rules.tally(rule,events+[lesson.call("case/x","2026-12-05T09:00:00",false),lesson.call("case/w","2026-12-05T10:00:00",false),lesson.call("case/w","2026-12-06T09:00:00",false)])=={"kept":1,"times":1},"a case that is known already shows nothing about the rule")
	var unpassed: Dictionary={"attempts":[{"scenario":"case/where_the_week_goes","finished":"2026-12-05T09:00:00","lesson":{"result":"not passed yet, 4 of 8","mistakes":["too_soon"]}}]}
	check(Rules.tally(rule,Kinds.met(unpassed)).times==0,"and a case file that was not passed is no case in which the rule held")
	for bad in [{},[{"kind":"clue/Safety"}],[{"kind":"a","text":"x".repeat(300),"at":"","kept":[]}],[{"kind":"a","text":"t","at":"","kept":[{"run":"r","minute":1,"kept":1}]}]]: check(not Journal.valid({"version":1,"notes":[],"practised":{},"rules":bad}),"a wrong rule is refused: "+str(bad))
	Rules.delete(Rules.rules()[0])

func screen() -> void:
	game.shell.open_door("Learn")
	await settle()
	game.shell.menu_box.find_child("OwnRules",false,false).pressed.emit()
	await settle()
	var page: String=game.report_text.text
	check(page.contains("This came back in 3 cases on this computer: a missed clue about: Safety") and not page.contains("sandbox") and page.contains("Sandbox practice") and page.contains("No reason written") and page.contains("Work limit: 20 orders at once"),"the page shows the decisions and the pattern: "+page)
	var field: LineEdit=link("Rule_clue_Safety")
	field.grab_focus()
	check(field.has_focus(),"the keys reach the line")
	field.text="Half a thought"
	game.inspector_history.leave(game,game.report_panel)
	await settle()
	check(Rules.rules().map(func(rule): return rule.text)==["Half a thought"],"a rule that was typed is kept when the page is closed: "+str(Rules.rules()))
	Rules.delete(Rules.rules()[0])
	Ui.show(game)
	await settle()
	field=link("Rule_clue_Safety")
	field.text="Safety before the limit"
	field.text_submitted.emit(field.text)
	await settle()
	check(game.report_text.text.contains("Safety before the limit") and game.report_text.text.contains("It has not been tested yet.") and link("Rule_clue_Safety")==null,"Enter keeps the rule")
	# A later decision of a shift: reason, and whether the rule was kept.
	game.launch_business(0,true)
	await settle()
	game.decision_film.stops=[stop(20),stop(40,"2099-01-01T10:00:00")]
	FilmUi.show(game,0)
	await settle()
	check(link("Kept_clue_Safety")==null,"a decision from before the rule is not asked about")
	link("Reason").text="The queue was long"
	link("SaveReason").pressed.emit()
	check(Log.find(game.run_started,stop(20)).reason=="The queue was long","the reason is kept with the decision")
	FilmUi.show(game,1)
	await settle()
	link("Broken_clue_Safety").button_pressed=true
	link("Broken_clue_Safety").pressed.emit()
	link("Kept_clue_Safety").button_pressed=true
	link("Kept_clue_Safety").pressed.emit()
	check(not link("Broken_clue_Safety").button_pressed,"one answer at a time")
	FilmUi.show(game,1)
	await settle()
	check(link("Kept_clue_Safety").button_pressed,"the answer is there when the learner comes back")
	FilmUi.show(game,2)
	await settle()
	link("OwnRules").pressed.emit()
	await settle()
	check(game.report_text.text.contains("Kept in 1 of 1 later decisions, by the learner's own word.") and game.report_text.text.contains("Reason: The queue was long"),"the page follows the rule and shows the reason: "+game.report_text.text)
	L.select_locale("es")
	Ui.show(game)
	await settle()
	check(game.report_text.text.contains("Cumplida en 1 de 1") and game.report_text.text.contains("Motivo: The queue was long") and game.report_text.text.contains("sobre: Seguridad") and game.report_text.text.contains("Práctica libre") and not game.report_text.text.contains("sandbox"),"in Spanish too: "+game.report_text.text)
	L.select_locale("en")
	Ui.show(game)
	await settle()
	link("Delete_clue_Safety").pressed.emit()
	check(Rules.rules().size()==1,"one press does not delete a rule")
	link("Delete_clue_Safety").pressed.emit()
	await settle()
	check(Rules.rules().is_empty() and link("Rule_clue_Safety")!=null,"a deleted rule opens the pattern again")
	check(not game.report_text.text.contains("\n\n\n"),"no empty lines on the page: "+game.report_text.text.c_escape())
	await next_learner()

## New learner on this computer: the journal is shared, so the words say whose it is, and the lessons of B say nothing about a rule of A.
func next_learner() -> void:
	DirAccess.remove_absolute("user://learner_record.json")
	check(Rules.write("mistake/output_first","Rule of A")=="" and Rules.write("clue/Safety","Clue rule of A")=="","two rules of the first learner")
	check(Rules.rules().all(Rules.mine),"a rule without a learner record yet still belongs to its learner")
	var record=Record.new()
	record.load_record()
	check(record.start_next_learner("user://cohort_b"),"the next learner takes over")
	check(record.add_attempt({"attempt_id":"b1","scenario":"case/where_the_week_goes","status":"completed","finished":"2099-01-01T09:00:00","lesson":{"kind":"case","id":"where_the_week_goes","title":"t","result":"passed, 8 of 8","mistakes":[]}})=="" and record.save_record(),"and passes a case")
	Ui.show(game)
	await settle()
	var page: String=game.report_text.text
	check(page.contains("Rule of A") and not page.contains("stayed away in 1") and page.contains("another learner record"),"the rule of A is not counted from the record of B: "+page)
	check(not page.contains("Your ") and page.contains("Rules on this computer") and page.contains("everybody who uses the game here"),"and the page calls nothing yours that may be somebody else's: "+page)
	check(link("Rule_clue_Safety")!=null and Rules.tested(stop(30,"2099-01-01T10:00:00"),Film.clues(stop(30))).is_empty(),"B can write a rule of their own, and is not asked about the one of A")
	check(Rules.write("mistake/output_first","Rule of B")=="" and Rules.rules().filter(func(rule): return rule.kind=="mistake/output_first").size()==2,"which does not replace the one of A")
	for name in DirAccess.get_files_at("user://cohort_b"): DirAccess.remove_absolute("user://cohort_b/"+name)

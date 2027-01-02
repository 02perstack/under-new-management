extends "res://tests/test_case.gd"
## ACC-6314 (#1572): each wrong choice has a kind, the next three cases test the same kinds in another form, and each says why.
const Kinds=preload("res://game/sim/mistake_kinds.gd")
const Ui=preload("res://game/ui/next_cases_ui.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Results=preload("res://game/sim/hazard_results.gd")
const Hazards=preload("res://game/ui/plant_hazard_ui.gd")
const Cases=preload("res://game/sim/method_cases.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const Place=preload("res://game/sim/lesson_place.gd")
const Habit=preload("res://game/sim/daily_habit.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const Text=preload("res://game/sim/module_text.gd")
const L=preload("res://game/ui/localization.gd")

## A game in which no case file was answered.
class NewGame:
	var s:={}

var game

func settle() -> void:
	for frame in 3: await process_frame

func hazard(lesson: String, good: bool, day: int, cost_named: bool=true, time: String="09:00:00") -> Dictionary:
	var entry: Dictionary=Hazards.find_case(lesson,Hazards.cases())
	var made: Dictionary=Results.attempt(entry,entry.responses.filter(func(r): return r.defensible==good)[0],cost_named)
	made.finished="2026-12-%02dT%s" % [day,time]
	return made

func case_file(id: String, result: String, day: int, mistakes: Array=[]) -> Dictionary:
	return {"attempt_id":"%s-%d" % [id,day],"scenario":"case/"+id,"status":"completed","finished":"2026-12-%02dT09:00:00" % day,"competency":{"verified":false,"verified_by":null},
		"lesson":{"kind":"case","id":id,"title":"t","result":result}.merged({} if mistakes.is_empty() else {"mistakes":mistakes})}

## How often the kind is still open.
func open(attempts: Array, kind: String, daily: Dictionary={}) -> int:
	return Kinds.weak(Kinds.met(record(attempts),daily)).filter(func(row): return row.kind==kind).reduce(func(sum,row): return sum+row.open,0)

func record(attempts: Array) -> Dictionary:
	return {"attempts":attempts}

func next(attempts: Array, daily: Dictionary={}) -> Array:
	return Kinds.suggestions(Kinds.met(record(attempts),daily),Ui.available(NewGame.new()))

func run() -> void:
	L.install()
	L.select_locale("en")
	for path in [Journal.PATH,"user://learner_record.json"]: DirAccess.remove_absolute(path)
	every_choice()
	choosing()
	successes()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.launch_business(1)
	await settle()
	await screen()
	for path in [Journal.PATH,"user://learner_record.json"]: DirAccess.remove_absolute(path)
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d mistake kind checks: every wrong choice has a kind, and the next three cases say why." % checks)
	quit(0 if failures.is_empty() else 1)

func every_choice() -> void:
	var kinds: Dictionary=Kinds.kinds()
	check(kinds.size()==9 and kinds.values().all(func(kind): return Text.has_both(kind.title) and Text.has_both(kind.explain)),"nine kinds, each in both languages")
	for entry in Hazards.cases(): check(Kinds.tested().get("hazard/"+str(entry.id),[]).size()==1,"the wrong answer has a kind: "+str(entry.id))
	var wrong: Array=[]
	for id in Cases.cases(): for q in Cases.QUESTIONS:
		var options: Array=Cases.cases()[id].questions[q].options
		for i in options.size(): if int(options[i].score)==0: wrong.append("%s:%d:%d" % [id,q,i])
	var named: Dictionary=Kinds.file().cases
	wrong.sort()
	var keys: Array=named.keys()
	keys.sort()
	check(wrong==keys and keys.all(func(choice): return kinds.has(named[choice])!=(choice in ["seventy_to_ninety:3:0","the_trial_that_proved_nothing:3:1"])),"every case answer without a point has a kind but the two that fit none, and no other answer")
	check(Kinds.of_answers("seventy_to_ninety",[0,2,2,0])==["too_soon","other"] and not "other" in Kinds.tested()["case/seventy_to_ninety"],"the record keeps a wrong answer of no kind")
	# What a second reader found under a kind whose explanation does not fit the answer.
	var daily:={}
	for habit in Habit.habits(): for one in habit.situations: for option in one.options: daily[option.text.en]=option.get("mistake","")
	var right: Dictionary={"Ask the most careful person to do it":"care_is_enough","Let the most experienced person make the cuts":"taken_on_trust","Assume that it works, because nobody complained":"people_will_say","Be content, because no week is missing":"too_soon",
		"Wait, because the forecast is often wrong":"after_the_work","Move both to other work and keep the target":"the_person","Order the same barrier for every crossing":"too_soon"}
	for text in right: check(daily.get(text)==right[text],"this answer has the kind that explains it: "+text)
	for habit in Habit.habits(): for one in habit.situations: for option in one.options:
		check(option.get("good",false)!=kinds.has(option.get("mistake","")),"every wrong answer of a daily situation has a kind: "+one.id)
	check(kinds.keys().all(func(kind): return Ui.available(NewGame.new()).filter(func(key): return kind in Kinds.tested()[key]).size()>=2),"each kind can be met in at least two cases")

func choosing() -> void:
	check(next([]).is_empty(),"without a mistake nothing is suggested")
	var rows: Array=next([hazard("hot-work",false,1)])
	check(rows.size()==3 and rows.all(func(row): return row.kind=="somebody_stands_ready" and row.from=="hazard/hot-work" and row.day=="2026-12-01"),"one mistake leads to three cases of its kind: "+str(rows))
	check(not rows.any(func(row): return row.key=="hazard/hot-work"),"the same case is not its own test")
	rows=next([hazard("hot-work",false,1),hazard(rows[0].key.get_slice("/",1),true,2)])
	check(rows.is_empty(),"a case of this kind that went well later closes it: "+str(rows))
	rows=next([hazard("heavy-lift",true,1),hazard("hot-work",false,2)])
	check(rows.size()==3,"one that went well before the mistake does not")
	rows=next([hazard("hot-work",false,1),hazard("noise-exposure",false,2),hazard("slip-hazard-source",false,3)])
	check(rows[0].kind=="care_is_enough" and rows[1].kind=="somebody_stands_ready" and rows[2].kind=="care_is_enough","the kinds take turns, the most frequent first: "+str(rows))
	check(rows[0].from=="hazard/slip-hazard-source","the reason names the last place")
	rows=next([],{"cause-puddle":{"day":"2026-12-05","pick":1}})
	check(rows.size()==3 and rows[0].kind=="care_is_enough" and rows[0].from=="daily/cause","a wrong answer to a daily situation counts too")
	var case: Dictionary={"attempt_id":"c1","scenario":"case/the_faster_machine","status":"completed","finished":"2026-12-07T09:00:00","competency":{"verified":false,"verified_by":null},"lesson":{"kind":"case","id":"the_faster_machine","title":"t","result":"not passed yet, 2 of 8","mistakes":["output_first"]}}
	check(Record._attempt_problem(case).is_empty() and next([case])[0].kind=="output_first" and next([case]).all(func(row): return row.key.begins_with("case/")),"a case file counts with the kinds of its answers")
	var passed: Dictionary=case.duplicate(true)
	passed.lesson.erase("mistakes")
	passed.scenario="case/where_the_week_goes"
	passed.finished="2026-12-08T09:00:00"
	passed.lesson.result="passed, 8 of 8"
	check(next([case,passed]).is_empty(),"a passed case of the kind takes the mistake away")
	passed.lesson.result="not passed yet, 2 of 8"
	check(next([case,passed]).size()==3,"a case from before the kinds were kept says nothing")
	case.lesson.mistakes=["x".repeat(99)]
	check(Record._attempt_problem(case)=="bad lesson","a wrong list of kinds is refused")
	check(Kinds.of_answers("the_faster_machine",[2,0,2,0])==["output_first","known_cause"],"each kind is kept once")
	var all: Array=Ui.available(NewGame.new()).filter(func(key): return key.begins_with("hazard/") and "the_person" in Kinds.tested()[key])
	rows=next([hazard("near-miss-learning",false,1),hazard("bullying-report",false,2)])
	check(all.size()==2 and not rows.is_empty() and rows.all(func(row): return row.key.begins_with("case/")),"another form can be another type of case: "+str(rows))

## What takes a mistake off the list: a case that went well, another one than the mistake's, once.
func successes() -> void:
	var kind: String="somebody_stands_ready"
	var miss: Dictionary=hazard("hot-work",false,1)
	check(open([miss,hazard("hot-work",true,2)],kind)==1,"the same case again tests memory and takes nothing off")
	check(open([miss,hazard("heavy-lift",true,2)],kind)==0,"another case of the kind does")
	check(open([miss,hazard("confined-space",false,2),hazard("hot-work",true,3),hazard("confined-space",true,4)],kind)==2,"nor do two missed cases that are both tried again")
	check(open([miss,hazard("confined-space",false,2),hazard("heavy-lift",true,3),hazard("heavy-lift",true,4)],kind)==1,"one good answer given twice takes one mistake off")
	check(open([miss,hazard("heavy-lift",true,2,false)],kind)==1,"a defensible answer whose cost was not named is no success")
	var rows: Array=next([miss,hazard("confined-space",false,2),hazard("heavy-lift",true,3)])
	check(rows.size()==3 and not rows.any(func(row): return row.key in ["hazard/hot-work","hazard/confined-space","hazard/heavy-lift"]),"only cases that can take a mistake off are suggested: "+str(rows))
	# A case file that was not passed is no success for the kinds that were not missed in it.
	var output: Dictionary=case_file("the_faster_machine","not passed yet, 2 of 8",1,["output_first"])
	check(open([output,case_file("where_the_week_goes","not passed yet, 4 of 8",2,["too_soon"])],"output_first")==1,"a case file that was not passed takes nothing off")
	check(open([output,case_file("where_the_week_goes","passed, 6 of 8",2)],"output_first")==0,"a passed one does")
	# Daily answers and lessons of one day, by the clock.
	var right_at_nine: Array=[hazard("noise-exposure",true,5)]
	check(open(right_at_nine,"care_is_enough",{"cause-puddle":{"day":"2026-12-05","pick":1,"at":"2026-12-05T18:00:00"}})==1,"a mistake at six in the evening stands after a success at nine")
	check(open(right_at_nine,"care_is_enough",{"cause-puddle":{"day":"2026-12-05","pick":1,"at":"2026-12-05T08:00:00"}})==0,"and one at eight is taken off by it")
	check(open(right_at_nine,"care_is_enough",{"cause-puddle":{"day":"2026-12-05","pick":1}})==1,"an answer without a time counts as the end of its day")
	check(open([],"care_is_enough",{"cause-puddle":{"day":"2026-12-20","pick":0,"at":"2026-12-20T09:00:00","first":{"day":"2026-12-05","pick":1}}})==1,"the same situation answered well when it comes again hides no mistake")
	Habit.choose("cause")
	Habit.answer("cause-puddle",1)
	check(str(Habit.kept().seen["cause-puddle"].get("at","")).begins_with(Journal.today()+"T"),"the time of a daily answer is kept")
	check(not Journal.valid({"version":1,"notes":[],"practised":{},"habit":{"id":"cause","seen":{"cause-puddle":{"day":"2026-12-05","pick":1,"at":"2026-12-06T09:00:00"}}}}),"a time on another day is refused")
	DirAccess.remove_absolute(Journal.PATH)
	# A record from another version of the game.
	var strange: Dictionary=case_file("the_faster_machine","not passed yet, 2 of 8",1,["a_later_kind","output_first"])
	check(Record._attempt_problem(strange).is_empty() and open([strange],"output_first")==1 and open([strange],"a_later_kind")==0,"a kind this version does not know is skipped")
	strange.erase("lesson")
	check(Record._attempt_problem(strange).is_empty() and Kinds.met(record([strange])).is_empty(),"an attempt without an answer is skipped too")

func links() -> Array:
	return game.report_links.get_children().filter(func(b): return b is Button and not b.is_queued_for_deletion())

func link(text: String) -> Button:
	return links().filter(func(b): return b.text.begins_with(text))[0]

func screen() -> void:
	game.shell.open_door("Learn")
	await settle()
	game.shell.menu_box.find_child("NextCases",false,false).pressed.emit()
	await settle()
	check(game.report_text.text.contains("Nothing is known yet"),"before any answer the page says so")
	# A case file answered wrongly on the screen reaches the page.
	var id: String="the_faster_machine"
	CasesUi.show_case(game,id)
	for question in Cases.cases()[id].questions:
		link(question.options.filter(func(option): return int(option.score)==0)[0].text).pressed.emit()
		await settle()
		if Cases.answers(game.model,id).size()<Cases.QUESTIONS: link("Next question").pressed.emit()
		await settle()
	var kept=Record.new()
	kept.load_record()
	check(kept.data.attempts.size()==1 and kept.data.attempts[0].lesson.mistakes==["output_first","known_cause"],"the record keeps the kinds of the wrong answers")
	Ui.show(game)
	await settle()
	var offered: Array=links().filter(func(b): return b.name.begins_with("Next_"))
	check(offered.size()==3,"three cases are offered")
	for b in offered: check(b.text.count("\n")==1 and b.text.get_slice("\n",1).begins_with("Why: “") and b.text.get_slice("\n",1).length()<=70 and b.alignment==HORIZONTAL_ALIGNMENT_LEFT,"the name first and one short line that says why, from the left: "+b.text)
	check(game.report_text.text.contains("On %s you thought so in: %s." % [Journal.today(),L.dynamic(Cases.cases()[id].title)]),"where and when it happened stands once on the page: "+game.report_text.text)
	check(game.report_text.text.contains("choose any other case") and link("All case files")!=null and link("All hazard lessons")!=null,"another case can be chosen")
	L.select_locale("es")
	Ui.show(game)
	await settle()
	check(links()[0].text.contains("Por qué: «") and game.report_text.text.contains("La solución es más velocidad"),"the page speaks Spanish: "+links()[0].text)
	L.select_locale("en")
	Ui.show(game)
	await settle()
	var title: String=links()[0].text.get_slice("\n",0)
	links()[0].grab_focus()
	links()[0].pressed.emit()
	await settle()
	check(game.report_text.text.contains(title),"the case opens")
	game.report_back.pressed.emit()
	await settle()
	check(links()[0].text.begins_with(title),"and Back returns to the suggestions")
	await nothing_left()

func write_record(attempts: Array) -> void:
	var kept=Record.new()
	for attempt in attempts: check(kept.add_attempt(attempt)=="","the record takes the attempt")
	check(kept.save_record(),"the record is kept")

func offered() -> Array:
	return links().filter(func(b): return b.name.begins_with("Next_")).map(func(b): return str(b.name).trim_prefix("Next_"))

func pass_case(id: String) -> void:
	game.model.s.get_or_add(Cases.KEY,{})[id]={"answers":Cases.cases()[id].questions.map(func(q): return range(q.options.size()).filter(func(i): return int(q.options[i].score)==2)[0]),"tries":0}

## What can still be answered is suggested; else the page says why there is nothing.
func nothing_left() -> void:
	for path in [Journal.PATH,"user://learner_record.json"]: DirAccess.remove_absolute(path)
	game.model.s.erase(Cases.KEY)
	write_record([case_file("the_faster_machine","not passed yet, 4 of 8",1,["known_cause","a_later_kind"])])
	Ui.show(game)
	await settle()
	check(offered()==["case_the_machine_that_keeps_stopping","case_the_late_kit_meeting"] and not game.report_text.text.contains("Nothing is left"),"the two other cases of the kind: "+str(offered()))
	pass_case("the_machine_that_keeps_stopping")
	Ui.show(game)
	await settle()
	check(offered()==["case_the_late_kit_meeting"],"a case file that was passed cannot be answered again and is not suggested: "+str(offered()))
	pass_case("the_late_kit_meeting")
	Ui.show(game)
	await settle()
	check(offered().is_empty() and game.report_text.text.contains("Nothing is left that can test this") and not game.report_text.text.contains("held back"),"and the page says that nothing is left: "+game.report_text.text)
	# With only reviewed lessons, the hazard lessons were never open.
	DirAccess.remove_absolute("user://learner_record.json")
	write_record([hazard("hot-work",false,1)])
	Hazards.Reviews.only=true
	Ui.show(game)
	await settle()
	var text: String=game.report_text.text
	Hazards.Reviews.only=false
	check(offered().is_empty() and text.contains("5 lessons that test this are held back") and not text.contains("Nothing is left"),"held back is another reason than answered: "+text)
	# The journal belongs to the computer, the record to the learner.
	DirAccess.remove_absolute("user://learner_record.json")
	game.model.s.erase(Cases.KEY)
	Habit.choose("cause")
	Habit.answer("cause-puddle",1)
	for lang in ["en","es"]:
		L.select_locale(lang)
		Ui.show(game)
		await settle()
		var words: String=game.report_text.text+" ".join(links().map(func(b): return b.text))
		check(words.contains("somebody at this computer thought" if lang=="en" else "alguien en este equipo pensó") and not words.contains("you thought") and not words.contains("pensaste"),"a daily answer may be somebody else's: "+words)
	L.select_locale("en")

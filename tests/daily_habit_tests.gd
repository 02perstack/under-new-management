extends "res://tests/test_case.gd"
## ACC-6313 (#1567): one habit, one short situation a day. Five habits with ten situations each, every one from a lesson of the
## game; the day decides which one is open; the Learn page opens it in one press, with the mouse or the keys.
const Habit=preload("res://game/sim/daily_habit.gd")
const Ui=preload("res://game/ui/daily_habit_ui.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const JournalUi=preload("res://game/ui/practice_journal_ui.gd")
const Text=preload("res://game/sim/module_text.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle() -> void:
	for frame in 3: await process_frame

func window() -> AcceptDialog:
	for found in root.find_children("DailyHabit*","AcceptDialog",true,false): if not found.is_queued_for_deletion(): return found
	return null

func find(node_name: String) -> Node:
	return window().find_child(node_name,true,false)

func words() -> String:
	return " ".join(window().find_children("*","Label",true,false).map(func(l): return l.text)+window().find_children("*","Button",true,false).map(func(b): return b.text))

func key(code: Key) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.pressed=down
		window().push_input(event)
	await settle()

func run() -> void:
	L.install()
	L.select_locale("en")
	DirAccess.remove_absolute(Journal.PATH)
	content()
	days()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await screen()
	DirAccess.remove_absolute(Journal.PATH)
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d daily habit checks: five habits, one situation a day, no count of days in a row." % checks)
	quit(0 if failures.is_empty() else 1)

func content() -> void:
	var habits: Array=Habit.habits()
	check(habits.size()==5,"there are five habits")
	var ids: Array=[]
	for lang in ["en","es"]:
		for habit in habits:
			var longest: int=0
			var shortest: int=0
			for one in habit.situations:
				var sizes: Array=one.options.map(func(option): return option.text[lang].length())
				var good: int=sizes[range(3).filter(func(i): return one.options[i].get("good",false))[0]]
				longest+=int(good==sizes.max())
				shortest+=int(good==sizes.min())
			check(longest<=5 and shortest<=5,"the length of an answer does not give it away (%s, %s: %d longest, %d shortest of 10)" % [habit.id,lang,longest,shortest])
	for habit in habits:
		check(Text.has_both(habit.title) and Text.has_both(habit.line) and habit.situations.size()==10,habit.id+" has both languages and ten situations")
		for one in habit.situations:
			ids.append(one.id)
			check(not JournalUi.subject(one.from).is_empty(),"%s comes from a lesson of the game: %s" % [one.id,one.from])
			check(Text.has_both(one.text) and one.options.size()==3 and one.options.all(func(option): return Text.has_both(option.text) and Text.has_both(option.why)),one.id+" has both languages and a reason for each answer")
			check(one.options.filter(func(option): return option.get("good",false)).size()==1,one.id+" has one answer that fits the habit")
			check(one.text.en.length()<170 and one.text.es.length()<190,one.id+" is short")
	check(ids.size()==50 and ids.all(func(id): return ids.count(id)==1),"no situation stands twice")

func days() -> void:
	check(Habit.chosen().is_empty() and not FileAccess.file_exists(Journal.PATH),"nothing is chosen or written before the learner picks")
	check(Journal.add("case/x","a note")=="" and Habit.choose("look")=="" and Habit.chosen().id=="look" and Journal.notes().size()==1,"the choice is kept beside the notes")
	var look: Dictionary=Habit.chosen()
	var met: Array=[]
	for day in range(1,11):
		var today: String="2026-03-%02d" % day
		var now: Dictionary=Habit.situation(look,Habit.kept().seen,today)
		met.append(now.id)
		Habit.answer(now.id,0,today)
		Habit.answer(now.id,2,today)
		check(Habit.kept().seen[now.id].day==today and Habit.kept().seen[now.id].pick==0.0 and Habit.situation(look,Habit.kept().seen,today).id==now.id,"the first answer of a day stays, and so does the situation")
	check(met==look.situations.map(func(one): return one.id),"ten days bring ten new situations")
	check(Habit.situation(look,Habit.kept().seen,"2026-06-01").id==met[0],"after the last one the oldest comes back, also after a long break")
	Habit.choose("cause")
	check(Habit.situation(Habit.chosen(),Habit.kept().seen,"2026-03-10").id==Habit.chosen().situations[0].id,"another habit begins at once")
	Habit.choose("look")
	check(Habit.kept().seen.size()==10,"and the first habit keeps its days")
	for bad in [{"id":1,"seen":{}},{"id":"look","seen":{"a":{"day":"soon","pick":0}}},{"id":"look","seen":{"a":{"day":"2026-01-01","pick":3}}},[]]:
		check(not Journal.valid({"version":1,"notes":[],"practised":{},"habit":bad}),"a wrong entry is refused: "+str(bad))
	DirAccess.remove_absolute(Journal.PATH)

func screen() -> void:
	var clock: Dictionary=Time.get_time_dict_from_system()
	if clock.hour==23 and clock.minute==59: await create_timer(61.0-clock.second,true,false,true).timeout # one answer a day: midnight must not fall between two presses
	game.shell.open_door("Learn")
	await settle()
	game.shell.menu_box.find_child("DailySituation",false,false).pressed.emit()
	await settle()
	check(window()!=null and find("Habit_look").has_focus() and words().contains("Not reviewed"),"the first press asks for a habit, ready for the keys")
	await key(KEY_TAB)
	check(find("Habit_cause").has_focus(),"Tab goes to the next habit")
	await key(KEY_ENTER)
	check(Habit.chosen().id=="cause" and find("Situation")!=null,"Enter picks it and opens the situation")
	window().get_ok_button().pressed.emit()
	await settle()
	game.shell.open_door("Learn")
	await settle()
	check(game.shell.menu_box.get_child(0).name=="DailySituation" and game.shell.menu_box.get_child(0).text.contains("Fix the cause"),"from then on it is the first card, with the habit's name")
	game.shell.menu_box.get_child(0).pressed.emit()
	await settle()
	var one: Dictionary=Habit.chosen().situations[0]
	check(find("Situation").text==one.text.en,"one press opens today's situation")
	check(find("Answer1").text==one.options[1].text.en,"each answer stands on a button")
	find("Answer1").pressed.emit()
	await settle()
	check(words().contains(one.options[1].why.en) and find("Better").text.contains(one.options[0].text.en) and words().contains("1 of the 10"),"it says what the choice leads to, what fits better and how many were met")
	check(not words().to_lower().contains("in a row") and find("Answer0")==null,"no days in a row, and one answer a day")
	L.select_locale("es")
	Ui.render({"game":game,"dialog":window(),"body":find("Situation").get_parent()})
	await settle()
	check(words().contains(one.options[1].why.es) and words().contains("Elegir otro hábito"),"the window speaks Spanish")
	L.select_locale("en")
	find("OtherHabit").pressed.emit()
	await settle()
	check(find("Habit_speak")!=null,"another habit can be chosen on any day")
	find("Habit_cause").pressed.emit()
	await settle()
	find("OpenLesson").pressed.emit()
	await settle()
	check(window()==null and game.report_panel.visible and game.report_text.text.contains(JournalUi.subject(one.from)),"the lesson it comes from opens: "+game.report_text.text.left(60))
	var lessons:={}
	for habit in Habit.habits(): for situation in habit.situations: lessons[situation.from]=true
	for from in lessons:
		preload("res://game/ui/method_cases_ui.gd").opener(from).call(game)
		await settle()
		for link in game.report_links.get_children(): if link is Button and not link.is_queued_for_deletion() and link.text==L.t("Go on to the scene"): link.pressed.emit() # a painful lesson warns first (#1641)
		await settle()
		check(shown().contains(JournalUi.subject(from)),"the lesson opens: "+from)
		for open in root.find_children("ModulePlayer*","AcceptDialog",true,false): open.queue_free()
		await settle()

## The words of the page and of every open window.
func shown() -> String:
	return game.report_text.text+" ".join(root.find_children("*","AcceptDialog",true,false).filter(func(w): return w.visible and not w.is_queued_for_deletion()).map(func(w): return w.title+" "+" ".join(w.find_children("*","Label",true,false).map(func(l): return l.text))))

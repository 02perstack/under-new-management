extends "res://tests/test_case.gd"
## ACC-4280 to ACC-4283 (#542): the private practice journal, the check before a lesson, and how long ago a skill was last
## practised. The journal keeps notes exactly as typed, in one file on this device, and no export carries them.
const Journal=preload("res://game/sim/practice_journal.gd")
const JournalUi=preload("res://game/ui/practice_journal_ui.gd")
const Player=preload("res://game/ui/module_player.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const Hazards=preload("res://game/ui/plant_hazard_ui.gd")
const Module=preload("res://game/sim/method_module.gd")
const Modules=preload("res://game/sim/method_modules.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const CohortView=preload("res://game/sim/cohort_view.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const DebriefBoard=preload("res://game/ui/debrief_board.gd")
const SessionDebrief=preload("res://game/ui/session_debrief.gd")
const Scorm=preload("res://game/ui/scorm.gd")
const L=preload("res://game/ui/localization.gd")
const EXAMPLE="framework-example"
const MARK="ZEBRA-7731"

var game

func find(node: Node, node_name: String) -> Node:
	return node.find_child(node_name,true,false)

func settle() -> void:
	for frame in 3: await process_frame

func texts(node: Node) -> String:
	return " ".join(node.find_children("*","Label",true,false).map(func(l): return l.text))

func link(text: String) -> Button:
	for b in game.report_links.get_children():
		if b is Button and b.text==text and not b.is_queued_for_deletion(): return b
	return null

func journal_window() -> AcceptDialog:
	for w in root.find_children("PracticeJournal*","AcceptDialog",true,false):
		if not w.is_queued_for_deletion(): return w
	return null

func press(node: Node, code: Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	node.get_window().push_input(event)
	var up: InputEventKey=event.duplicate()
	up.pressed=false
	node.get_window().push_input(up)
	await settle()

func day(ago: int) -> String:
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(Journal.today()))-ago*86400)

func set_practised(days: Dictionary) -> void:
	var data: Dictionary=Journal.read()
	data.practised=days
	Journal.store(data)

func run() -> void:
	L.install()
	L.select_locale("en")
	DirAccess.remove_absolute(Journal.PATH)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	await settle()
	store_checks()
	await window_checks()
	await export_checks()
	await check_first()
	await gap_checks()
	if failures.is_empty():
		print("PASS: practice journal %d checks: ACC-4280 ACC-4281 ACC-4282 ACC-4283 ACC-4724" % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		print("FAIL: %d practice journal checks failed." % failures.size())
		quit(1)

func store_checks() -> void:
	check(Journal.notes().is_empty() and not FileAccess.file_exists(Journal.PATH),"looking at an empty journal writes nothing")
	check(Journal.add("case/x","  ")!="" and Journal.add("case/x","x".repeat(Journal.LIMIT+1))!="" and Journal.notes().is_empty(),"an empty or over-long note is refused")
	var odd: String="  Añadir [b]50%[/b] %s \"kits\"\\n <i>¿sí?</i> "
	check(Journal.add("case/x",odd)=="" and Journal.notes("case/x")[0].text==odd and Journal.notes("case/x")[0].written==Journal.today(),"ACC-4280: a note is kept exactly as typed, with its day")
	check(Journal.add("module/y","second")=="" and Journal.notes()[0].text=="second" and Journal.notes("case/x").size()==1,"notes are listed newest first, and by lesson")
	check(Journal.change(Journal.notes("case/x")[0],"better")=="" and Journal.notes("case/x")[0].changed==Journal.today() and Journal.notes("module/y")[0].text=="second","one note is changed, the other is not")
	check(Journal.change({"about":"case/x","text":"gone","written":"2026-01-01"},"z")!="","a note that is gone is not changed")
	check(Journal.delete(Journal.notes("case/x")[0])=="" and Journal.notes().size()==1,"one note is deleted")
	FileAccess.open(Journal.PATH,FileAccess.WRITE).store_string("{broken "+MARK)
	check(Journal.notes().is_empty() and Journal.kept_aside!="" and FileAccess.get_file_as_string("user://"+Journal.kept_aside)=="{broken "+MARK,"an unreadable journal is kept aside, not overwritten")
	DirAccess.remove_absolute("user://"+Journal.kept_aside)
	# One bad entry costs that entry, not the journal (#1578).
	var good: Dictionary={"about":"case/x","text":"mine "+MARK,"written":"2026-12-01"}
	var row: Dictionary={"run":"r","minute":5,"day":"2026-12-01","case":"sandbox","did":["a"],"missed":[],"reason":"because"}
	var mixed: Dictionary={"version":1,"notes":[good,{"about":5}],"practised":{"a/b":"2026-12-01","c/d":5},"tries":{"a/b":[]},"later":"kept","bench":{"done":5},
		"habit":{"id":"look","seen":{"one":{"day":"2026-12-01","pick":1},"two":{"day":"soon","pick":1}}},
		"decisions":[row,row.merged({"minute":"x"},true),row.merged({"minute":6,"did":range(700).map(func(i): return str(i))},true)],"rules":[{"kind":"clue/Cash","text":"t","at":"2026-12-01T09:00:00","kept":[]},7]}
	var text: String=JSON.stringify(mixed)
	Journal.kept_aside=""
	FileAccess.open(Journal.PATH,FileAccess.WRITE).store_string(text)
	var read: Dictionary=Journal.read()
	check(read.notes==[good] and read.practised=={"a/b":"2026-12-01"} and read.decisions.size()==2 and read.decisions[1].reason=="because" and read.rules.size()==1 and read.habit.seen.keys()==["one"] and read.get("later")=="kept" and not read.has("bench"),"a bad entry costs only itself: "+str(read.keys()))
	check(Journal.valid(read) and Journal.kept_aside!="" and FileAccess.get_file_as_string("user://"+Journal.kept_aside)==text and Journal.valid(JSON.parse_string(FileAccess.get_file_as_string(Journal.PATH))),"the file as it was is kept beside the repaired one")
	var window: AcceptDialog=JournalUi.open(game)
	check(texts(window).contains("Part of the journal could not be read"),"and the window says so: "+texts(window))
	window.free()
	if Journal.kept_aside!="": DirAccess.remove_absolute("user://"+Journal.kept_aside)
	Journal.kept_aside=""
	# What could not be read again is not written.
	var before: String=FileAccess.get_file_as_string(Journal.PATH)
	check(Journal.store({"version":1,"notes":[{"about":5}],"practised":{}})!="" and FileAccess.get_file_as_string(Journal.PATH)==before,"an entry that could not be read back is refused, and the file stays")
	Journal.store({"version":1,"notes":[],"practised":{}})
	for bad in [{"version":2,"notes":[],"practised":{}},{"version":1,"notes":[{"about":"a","text":"b","written":"soon"}],"practised":{}},{"version":1,"notes":[],"practised":{"a/b":5}},{"version":1,"notes":{}},[]]:
		check(not Journal.valid(bad),"a wrong journal is refused: "+JSON.stringify(bad))

func window_checks() -> void:
	Journal.kept_aside=""
	# Beside a lesson.
	var dialog: AcceptDialog=Player.open(game,EXAMPLE)
	await settle()
	find(dialog,"MyNotes").pressed.emit()
	await settle()
	var window: AcceptDialog=journal_window()
	check(window!=null and find(window,"NoteText").has_focus() and texts(window).contains("stay in a file on this device"),"ACC-4280: a lesson opens its notes, ready to type, and says where they are kept")
	find(window,"NoteText").text="Skip"
	await press(window,KEY_ENTER)
	check(Journal.notes("module/"+EXAMPLE).size()==1 and find(window,"Note0").text=="Skip" and find(window,"NoteWhen0").text=="Written "+Journal.today(),"Enter saves the note and shows it with its day")
	L.select_locale("es")
	await settle()
	check(find(window,"Note0").atr(find(window,"Note0").text)=="Skip" or not find(window,"Note0").can_auto_translate(),"a note that is also a game word is not translated")
	L.select_locale("en")
	# Change and delete, by keyboard.
	find(window,"ChangeNote0").grab_focus()
	await press(window,KEY_ENTER)
	check(find(window,"NoteText").has_focus() and find(window,"NoteText").text=="Skip" and find(window,"KeepNote")!=null,"Change puts the old text in the box")
	find(window,"NoteText").text="Count the survivors "+MARK
	await press(window,KEY_ENTER)
	check(find(window,"Note0").text=="Count the survivors "+MARK and find(window,"NoteWhen0").text.contains("changed"),"the changed note shows both days")
	find(window,"DeleteNote0").grab_focus()
	await press(window,KEY_ENTER)
	check(Journal.notes().size()==1 and find(window,"DeleteNote0").text=="Press again to delete for good","the first press only asks")
	find(window,"NoteText").grab_focus()
	await settle()
	check(find(window,"DeleteNote0").text=="Delete","moving on puts the question away")
	find(window,"DeleteNote0").grab_focus()
	await press(window,KEY_ENTER)
	await press(window,KEY_ENTER)
	check(Journal.notes().is_empty() and texts(window).contains("Note deleted."),"the second press deletes")
	window.queue_free()
	dialog.queue_free()
	await settle()
	# Beside a case and a hazard lesson, and all together.
	var case_id: String=CasesUi.Cases.cases().keys()[0]
	CasesUi.show_case(game,case_id)
	link("My notes").pressed.emit()
	await settle()
	window=journal_window()
	check(texts(window).contains(L.dynamic(CasesUi.Cases.cases()[case_id].title)),"a case file opens its own notes")
	find(window,"NoteText").text="Case note "+MARK
	find(window,"SaveNote").pressed.emit()
	window.queue_free()
	await settle()
	var hazard: Dictionary=Hazards.cases()[0]
	Hazards.show_case(game,str(hazard.id),-1,Hazards.cases())
	link("My notes").pressed.emit()
	await settle()
	check(texts(journal_window()).contains(str(hazard.title)),"a hazard lesson opens its own notes")
	journal_window().queue_free()
	await settle()
	Journal.add("module/"+EXAMPLE,"Lesson note "+MARK)
	for show in [func(): CasesUi.show_list(game),func(): Player.show_list(game),game.report_dialogs.show_learner_record]:
		show.call()
		check(link("My practice journal")!=null and not game.report_text.text.contains(MARK),"the journal is reached from here and the page itself shows no note")
	link("My practice journal").pressed.emit()
	await settle()
	window=journal_window()
	check(find(window,"Note1")!=null and find(window,"NoteText")==null and find(window,"NoteWhen0").text.contains(JournalUi.subject("module/"+EXAMPLE)),"the whole journal names the lesson each note is about")
	window.queue_free()
	await settle()

## ACC-4281: everything the game writes for somebody else, made with two marked notes in the journal.
func export_checks() -> void:
	check(Journal.notes().size()==2,"two notes are in the journal")
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/first-shift-away.json"))=="","a training case is open")
	for i in 30: game.model.tick()
	Modules.attempt(game.model,Module.load_file(Module.DIR+EXAMPLE+".json").module,"s1",{"values":{"mtbf":900}})
	var record=LearnerRecord.new()
	record.load_record()
	record.record_run("First shift",80,Time.get_datetime_string_from_system())
	check(LearnerRecord.add_to_cohort(record.export_text()),"a cohort copy is made")
	var m: Dictionary=Module.load_file(Module.DIR+"ma1-asset-criticality.json").module
	var save: Dictionary=game.shell.report_save()
	game.save_game(3)
	var sent: Array=[] # what a learning platform would be told
	Scorm.fake=func(code):
		sent.append(code)
		return "true"
	Scorm.case_name=str(game.model.s.workplace.name)
	Scorm.report(game.model,80)
	Scorm.fake=Callable()
	Scorm.case_name=""
	var out: Dictionary={
		"portable save":game.portable_save_text(),"learner record":record.export_text(),
		"completion record":JSON.stringify(LearnerRecord.completion_record(record.data)),
		"cohort view":JSON.stringify(CohortView.cohort([record.data])),
		"course result":CohortView.team_export(game.model,game.model),
		"problem report":Exchange.problem_report("test",save.text,save.status,Exchange.recent_log()),
		"instructor pack":Module.export_markdown(m),
		"saved plan":Player.work_text(m,"s1",{"cells":{},"order":[]}),
		"debrief page":DebriefBoard.page(game.model,game.model,""),
		"learning platform":str(sent),"copied debrief":SessionDebrief.text(game),
		"saved state":JSON.stringify(game.model.s)}
	for name in out: check(str(out[name]).length()>20 and not str(out[name]).contains(MARK),"ACC-4281: no note in the "+name)
	# Whatever file any of that wrote: only the journal holds the text.
	var holding: Array=files_with(MARK,"user://")
	check(holding==[Journal.PATH],"ACC-4281: only the journal file holds a note: "+str(holding))
	# And no exporter can start to read it unseen: these are the only files that know the journal.
	var users: Array=[]
	for path in scripts("res://game"):
		if FileAccess.get_file_as_string(path).contains("practice_journal"): users.append(path.get_file())
	users.sort()
	check(users==["daily_habit.gd","daily_habit_ui.gd","decision_log.gd","employer_page_ui.gd","follow_up_ui.gd","intent_log.gd","lesson_list.gd","liked_work_ui.gd","method_cases_ui.gd","module_player.gd","next_cases_ui.gd","own_method.gd","own_rules.gd","plant_hazard_ui.gd","practice_journal.gd","practice_journal_ui.gd","report_dialogs.gd","role_day_end.gd","role_day_own.gd","same_bench.gd","skill_curve_ui.gd"],"ACC-4281: only the screens that open it know the journal: "+str(users))

func files_with(text: String, folder: String) -> Array:
	var found: Array=[]
	for f in DirAccess.get_files_at(folder):
		if FileAccess.get_file_as_bytes(folder.path_join(f)).get_string_from_ascii().contains(text): found.append(folder.path_join(f))
	for d in DirAccess.get_directories_at(folder): found.append_array(files_with(text,folder.path_join(d)))
	return found

func scripts(folder: String) -> Array:
	var found: Array=[]
	for f in DirAccess.get_files_at(folder):
		if f.ends_with(".gd"): found.append(folder.path_join(f))
	for d in DirAccess.get_directories_at(folder): found.append_array(scripts(folder.path_join(d)))
	return found

func check_first() -> void:
	game.model.s.erase(Modules.KEY)
	var state: String=JSON.stringify(game.model.s)
	var kept: String=FileAccess.get_file_as_string(Journal.PATH)
	var dialog: AcceptDialog=Player.open(game,EXAMPLE)
	await settle()
	find(dialog,"CheckFirst").pressed.emit()
	await settle()
	check(texts(dialog).contains("question 1 of 3") and find(dialog,"TaskRibbon").has_focus() and find(dialog,"InstructorPack")==null and find(dialog,"scenario_s2")==null and find(dialog,"Summary")==null,"ACC-4282: the check shows the lesson's own question alone, from its title")
	find(dialog,"item_mtbf").text="300"
	find(dialog,"CheckButton").pressed.emit()
	await settle()
	check(texts(dialog).contains("question 2 of 3") and not texts(dialog).contains("Needs another look") and not texts(dialog).contains("failed lives only"),"a wrong answer moves on without a mark or an explanation")
	find(dialog,"CheckButton").pressed.emit()
	await settle()
	var table: Node=find(dialog,"Register")
	check(table!=null and find(table,"CheckButton")==null and find(dialog,"CheckButton").text=="See what I can already do","a register is asked without its own marks")
	find(dialog,"CheckButton").pressed.emit()
	await settle()
	check(find(dialog,"Known_calc").text.begins_with("Look at this part: ") and find(dialog,"LookAt_calc")!=null,"ACC-4282: a wrong answer names the part to look at")
	check(dialog.find_children("Known_*","Label",true,false).any(func(l): return l.text.begins_with("Not checked: ")),"a skipped question is not called a weakness")
	check(JSON.stringify(game.model.s)==state and FileAccess.get_file_as_string(Journal.PATH)==kept,"ACC-4282: the check saves no attempt, score or practice day")
	find(dialog,"LookAt_calc").pressed.emit()
	await settle()
	check(find(dialog,"scenario_s1").has_focus() and find(dialog,"item_mtbf").text=="" and find(dialog,"Compare_calc")==null,"the part to look at opens as an ordinary lesson")
	# Every shipped module: a full set of right answers is not needed to know that nothing is invented for an empty check.
	dialog.queue_free()
	await settle()
	for id in Module.list():
		var m: Dictionary=Module.load_file(Module.DIR+id+".json").module
		var empty: Dictionary=Rubric.evaluate(m,Rubric.new_book())
		for i in empty.outcomes.size(): check(empty.outcomes[i].level<empty.outcomes[i].max and Rubric.held_back(m.rubric.outcomes[i],empty.outcomes[i].level,Rubric.new_book()).is_empty(),"nothing answered is neither known nor weak: %s %s" % [id,empty.outcomes[i].id])

## ACC-4724: after a gap, in a factory that knows nothing of the earlier one, the page sets the first try now beside the first try then.
func held_checks() -> void:
	var data: Dictionary=Journal.read()
	data.practised[EXAMPLE+"/s1"]=day(21)
	data.tries[EXAMPLE+"/s1"][0].day=day(21) # the right answer of a moment ago, three weeks old
	Journal.store(data)
	game.model.s.erase("method_modules")
	var dialog: AcceptDialog=Player.open(game,EXAMPLE)
	await settle()
	check(find(dialog,"Held_calc")==null and find(dialog,"Gap_calc")!=null,"ACC-4724: nothing is compared before the skill is tried again")
	for answer in ["300","900"]: # wrong at first, then put right on the same day
		find(dialog,"item_mtbf").text=answer
		find(dialog,"CheckButton").pressed.emit()
		await settle()
		var told: String=find(dialog,"Held_calc").text
		check(told.contains("First try on %s: Partly" % day(21)) and told.contains("after the gap: Not yet. That is weaker than before."),"ACC-4724: the first try after the gap counts, not the retry: "+told)
	check(find(dialog,"Held_rank")==null and Journal.read().tries[EXAMPLE+"/s1"].size()==2,"ACC-4724: a skill tried on one day is not compared")
	dialog.queue_free()
	await settle()
	L.select_locale("es")
	dialog=Player.open(game,EXAMPLE)
	await settle()
	check(find(dialog,"Held_calc").text.contains("Primer intento después de la pausa") and not find(dialog,"Held_calc").text.contains("First"),"ACC-4724: in Spanish")
	L.select_locale("en")
	dialog.queue_free()
	await settle()
	data=Journal.read()
	for bad in [{"a/b":[]},{"a/b":[{"day":"soon","metrics":{}}]},{"a/b":[{"day":day(1),"metrics":[]}]},[]]:
		var broken: Dictionary=data.duplicate(true)
		broken.tries=bad
		check(not Journal.valid(broken),"ACC-4724: a damaged comparison is not read: "+str(bad))
	data.erase("tries")
	check(Journal.valid(data),"ACC-4724: a journal from before this still opens")

func gap_checks() -> void:
	for row in [[0,"Last practised today"],[1,"Last practised yesterday (%s)"],[2,"Last practised 2 days ago (%s)"],[14,"Last practised 2 weeks ago (%s)"],[59,"Last practised 8 weeks ago (%s)"],[60,"Last practised 2 months ago (%s)"],[400,"Last practised more than a year ago (%s)"],[-3,"Last practised on %s"]]:
		var told: String=JournalUi.ago(day(row[0]))
		check(told==(row[1] % day(row[0]) if row[1].contains("%s") else row[1]),"ACC-4283: %d days in plain words: %s" % [row[0],told])
	set_practised({EXAMPLE+"/s1":day(21),"ma1-asset-criticality/s1":day(40),"ma1-asset-criticality/s2":day(21)}) # the list leaves the authors' example out
	Player.show_list(game)
	check(game.report_links.get_node("Lesson_ma1-asset-criticality").text.contains("Last practised 3 weeks ago"),"ACC-4283: the lesson list says how long ago")
	var dialog: AcceptDialog=Player.open(game,EXAMPLE)
	await settle()
	check(find(dialog,"Gap_calc").text.contains("Last practised 3 weeks ago") and find(dialog,"Again_calc").custom_minimum_size.y>=44,"a new factory still knows the day, and offers the skill again")
	find(dialog,"Again_calc").pressed.emit()
	await settle()
	check(find(dialog,"scenario_s1").has_focus(),"doing it again opens its scenario")
	find(dialog,"CheckButton").pressed.emit()
	await settle()
	check(Journal.read().practised[EXAMPLE+"/s1"]==day(21),"pressing Check with nothing entered is not practice")
	find(dialog,"item_mtbf").text="900"
	find(dialog,"CheckButton").pressed.emit()
	await settle()
	check(Journal.read().practised[EXAMPLE+"/s1"]==Journal.today() and find(dialog,"Gap_calc")==null and Journal.notes().size()==2,"a real try is dated today, the question goes away and the notes stay")
	dialog.queue_free()
	await settle()
	await held_checks()
	# Spanish, with the note untouched.
	set_practised({EXAMPLE+"/s1":day(3)})
	L.select_locale("es")
	dialog=Player.open(game,EXAMPLE)
	await settle()
	check(find(dialog,"CheckFirst").text=="Comprueba lo que ya sabes" and find(dialog,"MyNotes").text=="Mis notas" and find(dialog,"Gap_calc").text.contains("Última práctica: hace 3 días"),"the lesson page is in Spanish")
	var window: AcceptDialog=JournalUi.open(dialog)
	await settle()
	check(window.title=="Mi diario de práctica" and texts(window).contains("Lesson note "+MARK) and texts(window).contains("Escrita el") and not texts(window).contains("Your notes"),"the journal is in Spanish and the note stays as typed")
	L.select_locale("en")

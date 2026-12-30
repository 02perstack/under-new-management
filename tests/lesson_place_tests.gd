extends "res://tests/test_case.gd"
## ACC-6050 (#1689): a lesson that is cut off opens again at the same place. A second copy of the game answers in a case file, a
## lesson, a role day, a dilemma and a career, and is killed without a chance to save; then this one goes on from what it left.
const Place=preload("res://game/sim/lesson_place.gd")
const Cases=preload("res://game/sim/method_cases.gd")
const Modules=preload("res://game/sim/method_modules.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const Player=preload("res://game/ui/module_player.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const CareerUi=preload("res://game/ui/career_ui.gd")
const L=preload("res://game/ui/localization.gd")
const CUT="--cut-off"
const READY="user://ready_to_be_cut"
const CASE="where_the_week_goes"
const LESSON="framework-example"
const DAY="team_leader"

func new_game() -> Node:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	return game

func links(game) -> Array:
	return ([game.session_panels.primary_action]+game.report_links.get_children()).filter(func(link): return link is Button and link.visible and not link.is_queued_for_deletion())

func press(game, words: String) -> void:
	var found: Array=links(game).filter(func(link): return link.text==words)
	check(found.size()==1,"the page offers: "+words)
	if found.size()==1: found[0].pressed.emit()

func learn(game) -> Button:
	game.shell.open_door("Learn")
	return game.shell.menu_box.find_child("GoOn",false,false)

func option(id: String, question: int, choice: int) -> String:
	return Cases.cases()[id].questions[question].options[choice].text

func type(dialog: Node, item: String, words: String) -> void:
	var box: LineEdit=dialog.find_child("item_"+item,true,false)
	box.grab_focus()
	box.text=words
	box.text_changed.emit(words)
	box.release_focus()

## What the learner does before the power goes.
func work(game) -> void:
	CasesUi.show_case(game,CASE)
	press(game,option(CASE,0,1))
	press(game,L.t("Next question"))
	press(game,option(CASE,1,0))
	var dilemma: String=RoleDay.dilemmas().keys()[0]
	CasesUi.open_dilemma(game,dilemma)
	press(game,RoleDay.play(dilemma,[],false).options[1])
	CareerUi.store(game,CareerUi.Career.begin())
	CareerUi.show_job(game)
	press(game,L.t("Start the day"))
	press(game,RoleDay.play(CareerUi.read(game).now,[],false).options[0])
	Days.show_day(game,DAY,[])
	press(game,RoleDay.play(DAY,[],false).options[1])
	press(game,RoleDay.play(DAY,[1],false).options[0])
	var dialog: AcceptDialog=Player.open(game,LESSON)
	await process_frame
	type(dialog,"mtbf","900")
	dialog.find_child("CheckButton",true,false).pressed.emit()
	dialog.find_child("scenario_s2",true,false).pressed.emit()
	await process_frame
	type(dialog,"availability","0.5")

func cut_off() -> void:
	DirAccess.remove_absolute(READY)
	var pid: int=OS.create_process(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","res://tests/lesson_place_tests.gd","--",CUT])
	check(pid>0,"a second copy of the game starts")
	var until: int=Time.get_ticks_msec()+120000
	while not FileAccess.file_exists(READY) and Time.get_ticks_msec()<until and OS.is_process_running(pid): OS.delay_msec(100)
	check(FileAccess.file_exists(READY) and OS.is_process_running(pid),"the second copy is in the middle of its lessons")
	OS.kill(pid)
	if OS.get_name()=="Windows": # elsewhere OS.kill has already waited, and asking about the process again is an error
		while OS.is_process_running(pid): OS.delay_msec(50)

func after_the_cut() -> void:
	var game=await new_game()
	check(game.model.s.get(Cases.KEY,{}).is_empty() and game.model.s.get(Modules.KEY,{}).is_empty(),"the new start has no answers of its own")
	check(not range(4).any(func(slot): return FileAccess.file_exists(game.slot_paths(slot)[0])),"no factory was saved for the sake of a lesson")
	# The lesson was last: the Learn page offers it, and it opens on the same part with the number that was typed.
	var on: Button=learn(game)
	var cards: Array=game.shell.menu_box.get_children().filter(func(card): return card is Button and not card.is_queued_for_deletion())
	check(on!=null and on.text.contains("FRAMEWORK EXAMPLE") and cards[0]==on,"the Learn page begins with the lesson that was cut off: "+(on.text if on!=null else "nothing"))
	on.pressed.emit()
	for frame in 3: await process_frame
	var dialog: Node=game.find_child("ModulePlayer",true,false)
	var tab: Button=dialog.find_child("scenario_s2",true,false)
	check(tab.button_pressed and dialog.find_child("item_availability",true,false).text=="0.5","the lesson is on the same part, with the typed answer")
	check(Modules.book(game.model,LESSON).attempts.size()==1 and Modules.valid_state(game.model.s),"the answer that was checked still counts")
	check(dialog.find_children("*","Label",true,false).any(func(label): return label.text=="You are back where you stopped, with your answers."),"the lesson says why it does not begin at the start")
	dialog.find_child("scenario_s1",true,false).pressed.emit()
	check(dialog.find_child("item_mtbf",true,false).text=="900","the first part keeps its answer too")
	dialog.queue_free()
	await process_frame
	Place.drop("module/"+LESSON)
	# The role day: two decisions, then the third is asked.
	on=learn(game)
	check(on.text.contains(RoleDay.text(RoleDay.roles()[DAY].title,false)),"then the day that was open before it")
	on.pressed.emit()
	check(game.report_text.text.contains(RoleDay.play(DAY,[1,0],false).prompt),"the day goes on with its third decision")
	Days.show_start(game,DAY)
	check(links(game).any(func(link): return link.text=="Start the day"),"the day can also be started again")
	press(game,"Go on with decision 3 of %d" % RoleDay.roles()[DAY].moments.size())
	check(game.report_text.text.contains(RoleDay.play(DAY,[1,0],false).prompt),"the first page of the day leads to the same decision")
	Place.drop("role_day/"+DAY)
	# The career, the dilemma and the case.
	var job: String=CareerUi.read(game).now
	on=learn(game)
	check(on.text.contains("Your career") and on.text.contains(CareerUi.title(job)),"then the day of the career")
	on.pressed.emit()
	press(game,"Go on with decision 2 of %d" % RoleDay.roles()[job].moments.size())
	check(game.report_text.text.contains(RoleDay.play(job,[0],false).prompt),"the job goes on with its second decision")
	Place.drop("career/"+job)
	var dilemma: String=RoleDay.dilemmas().keys()[0]
	learn(game).pressed.emit()
	check(game.report_text.text.contains(RoleDay.play(dilemma,[1],false).prompt),"the dilemma goes on with its second decision")
	Place.drop("dilemma/"+dilemma)
	learn(game).pressed.emit()
	check(Cases.answers(game.model,CASE)==[1,0] and game.report_text.text.contains(Cases.cases()[CASE].questions[2].prompt),"the case goes on with its third question")
	# A finished lesson is not offered again, and a day played to its end leaves nothing behind.
	press(game,option(CASE,2,0))
	press(game,"Next question")
	press(game,option(CASE,3,0))
	check(Cases.finished(game.model,CASE) and Place.read().is_empty() and learn(game)==null,"a finished case leaves no place, and the Learn page offers nothing")
	var picks: Array=[]
	for moment in RoleDay.roles()[DAY].moments:
		Days.show_day(game,DAY,picks)
		check(Place.read().has("role_day/"+DAY)==(not picks.is_empty()),"every decision of the day is kept: %d" % picks.size())
		picks=picks+[0]
	Days.show_day(game,DAY,picks)
	check(Place.read().is_empty(),"a day at its end leaves no place")
	# The check before a lesson promises that nothing is saved.
	dialog=Player.open(game,LESSON)
	await process_frame
	dialog.find_child("CheckFirst",true,false).pressed.emit()
	await process_frame
	type(dialog,"mtbf","900")
	check(Place.read().is_empty(),"the check before a lesson keeps nothing")
	dialog.queue_free()
	L.select_locale("es")
	Days.show_day(game,DAY,[1])
	check(learn(game).text.begins_with("Sigue donde lo dejaste"),"the offer is in Spanish")
	L.select_locale("en")
	game.queue_free()
	await process_frame

## The file itself: cut in the middle of a write, another version of the lesson, more lessons than it holds.
func file() -> void:
	var path: String=Place.FOLDER+Place.NAME
	for name in [path,path+".backup"]: DirAccess.remove_absolute(name)
	var lesson: Dictionary={"text":"one"}
	check(Place.keep("case/a",lesson,{"n":1})=="" and Place.keep("case/a",lesson,{"n":2})=="" and Place.at("case/a",lesson).n==2,"the latest decision is kept")
	var whole: PackedByteArray=FileAccess.get_file_as_bytes(path)
	for part in [0,3,whole.size()/2,whole.size()-1]:
		var torn:=FileAccess.open(path,FileAccess.WRITE)
		torn.store_buffer(whole.slice(0,part))
		torn.close()
		check(Place.at("case/a",lesson).get("n",0)==1,"a file cut at byte %d costs one decision, not the lesson" % part)
	check(Place.keep("case/a",lesson,{"n":2})=="" and Place.at("case/a",lesson).n==2,"the next decision is kept again")
	check(Place.at("case/a",{"text":"two"}).is_empty(),"a lesson that changed since starts from its beginning")
	for index in Place.KEPT: Place.keep("case/%d" % index,lesson,{"n":index})
	check(Place.read().size()==Place.KEPT and not Place.read().has("case/a"),"the file keeps the last lessons only")

func run() -> void:
	L.install()
	L.select_locale("en")
	if CUT in OS.get_cmdline_user_args():
		var game=await new_game()
		await work(game)
		if not failures.is_empty(): return quit(1)
		FileAccess.open(READY,FileAccess.WRITE).close()
		while true: await process_frame
	cut_off()
	await after_the_cut()
	file()
	if not failures.is_empty():
		printerr("Lesson place tests: %d failure(s)" % failures.size())
		return quit(1)
	print("PASS: lesson place %d checks: a lesson cut off by a killed game opens at the same decision" % checks)
	quit()

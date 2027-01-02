extends "res://tests/test_case.gd"
## ACC-6900 to ACC-6902 (#1658): one number gives two crews the same start and the same faults at the same minute, a finished day
## goes to the other crew as a file, and one board shows both days beside each other, decision by decision.
const Race=preload("res://game/sim/crew_race.gd")
const Challenge=preload("res://game/sim/seeded_challenge.gd")
const Live=preload("res://game/sim/live_exercise.gd")
const Cohort=preload("res://game/sim/cohort_view.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Model=preload("res://game/sim/simulation.gd")
const Moments=preload("res://game/sim/debrief_moments.gd")
const Ui=preload("res://game/ui/crew_race_ui.gd")
const L=preload("res://game/ui/localization.gd")
var game
var board

func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

func clean() -> void:
	if DirAccess.dir_exists_absolute(Race.DIR): for file in DirAccess.get_files_at(Race.DIR): DirAccess.remove_absolute(Race.DIR.path_join(file))

## A day on which the crew decides something, or nothing at all.
func decide(model, minute: int) -> void:
	if minute==5: model.set_wip_cap(2)
	if minute==10: model.train(0)

func day(number: int, crew: String, busy: bool) -> Dictionary:
	var model=Race.opening(number,crew).model
	var ghost=model.copy_model()
	for minute in 300:
		if busy: decide(model,minute)
		model.tick()
		ghost.tick()
	return {"model":model,"text":Cohort.team_export(model,ghost)}

func words(node: Node) -> String:
	return "\n".join(node.find_children("*","",true,false).filter(func(part): return (part is Label or part is Button) and part.is_visible_in_tree()).map(func(part): return part.text))

func run() -> void:
	L.install()
	L.select_locale("en")
	clean()
	same_day()
	files()
	scoring()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	board=game.debrief_board
	clean()
	await played()
	await small_windows()
	clean()
	if failures.is_empty(): print("PASS: %d crew race checks: one number, the same faults at the same minute, both days on one board." % checks)
	quit(0 if failures.is_empty() else 1)

func same_day() -> void:
	var a: Dictionary=Race.opening(42,"A").model.s
	var b: Dictionary=Race.opening(42,"B").model.s
	b.workplace.crew_race.crew="A"
	check(a==b,"one number gives one start")
	check(Race.faults(42)!=Race.faults(43),"another number gives another bad day")
	check(Race.start(1,"  ").has("error") and Race.start(-1,"A").has("error") and Race.start(1.5,"A").has("error"),"a crew needs a name and a number")
	for number in [0,1,2,3,42,20270102,Challenge.MAX_SEED]:
		for busy in [false,true]:
			var model=day(number,"A",busy).model
			check(Live.data(model.s).faults.size()==3 and Live.data(model.s).faults.all(func(row): return int(row.fired)==int(row.at)),"race %d, busy %s: every fault at its minute: %s" % [number,busy,Live.data(model.s).faults])
			check(model.validate_state() and Save.check_state(model.s),"the day is a valid save")
	# A save in the middle goes on to the same end, and a shift from before this change has no race.
	var whole=Race.start(7,"A").model
	for minute in 130: whole.tick()
	var loaded=Model.new()
	loaded.s=Save.normalize(JSON.parse_string(JSON.stringify(whole.s)))
	for minute in 170:
		whole.tick()
		loaded.tick()
	check(Save.normalize(whole.s.duplicate(true))==Save.normalize(loaded.s.duplicate(true)),"a save in the middle of a race ends the same way")
	check(Race.mark(Challenge.start(7).model.s).is_empty() and Race.mark({}).is_empty(),"another shift is no race")
	check(Challenge.record(whole).has("error"),"a race is not a result of the seeded challenge")

func files() -> void:
	var first: String=day(42,"Alpha",false).text
	var second: String=day(42,"Bravo",true).text
	check(not Race.keep(first,true).has("error") and Race.results(42).size()==1 and Race.results(43).is_empty() and Race.results(4).is_empty(),"the first day is kept under its number")
	check(Race.keep(first,true).team=="Alpha" and Race.keep(day(42,"Bravo",false).text,false).has("team"),"the report can open twice")
	check(Race.results(42).map(func(row): return row.team)==["Alpha","Bravo"] and Race.start(42,"Charlie").has("error"),"two crews and no more")
	Race.forget(42)
	check(Race.results(42).is_empty(),"the results can be deleted")
	Race.keep(first,true)
	check(Race.start(42,"Alpha").has("error") and not Race.start(42,"Bravo").has("error"),"a crew races a number once")
	check(Race.keep(day(42,"Alpha",true).text,true).on_time==Race.results(42)[0].on_time and Race.results(42).size()==1,"the first finished day of a crew counts")
	var twin: Dictionary=Race.keep(day(42,"Alpha",true).text,false)
	check(twin.get("team")=="Alpha (2)" and Race.results(42).map(func(row): return row.team)==["Alpha","Alpha (2)"] and Race.results(42)[1].mine==false,"the other crew may have the same name: %s" % [twin.get("error",twin.get("team"))])
	check(Race.keep(second,false).has("error"),"a third day is refused")
	check(Race.keep(second,false,41).get("detail")==42,"a file of another race says so")
	# Wrong files: no race, unfinished, other faults, other orders, other rules.
	var file: Dictionary=JSON.parse_string(second)
	var changed:=func(change: Callable) -> bool:
		var copy: Dictionary=file.duplicate(true)
		change.call(copy.current)
		return Race.entry(JSON.stringify(copy)).has("error")
	check(not Race.entry(second).has("error") and Race.entry("{oops").has("error"),"a good file is read and a broken one refused")
	check(changed.call(func(s): s.workplace.erase("crew_race")) and changed.call(func(s): s.workplace.crew_race=7) and changed.call(func(s): s.workplace.crew_race.crew=3) and changed.call(func(s): s.workplace.crew_race.rules="other"),"a file without a race is refused")
	check(changed.call(func(s): s.live_exercise.faults.pop_back()) and changed.call(func(s): s.live_exercise.faults[0].at-=5) and changed.call(func(s): s.jobs[0].price+=100) and changed.call(func(s): s.workplace.crew_race.seed=41),"another day under this number is refused")
	var early=Race.opening(42,"Early").model
	check(Race.entry(Cohort.team_export(early,early)).has("error"),"an unfinished day is refused")
	clean()

func scoring() -> void:
	check(Race.minutes_late({"minute":300,"jobs":[{"due":100,"finished":90},{"due":100,"finished":130},{"due":100,"finished":-1},{"due":400,"finished":-1}]})==230,"late minutes count late orders and orders that never left")
	var quiet: Dictionary=day(7794,"Early",false)
	check(Race.entry(quiet.text).late==Race.minutes_late(quiet.model.s),"the board shows minutes, not the number of late orders")
	var begun: Array=quiet.model.s.jobs.filter(func(job): return int(job.started)>=0).map(func(job): return int(job.started))
	check(Moments.choices(quiet.model,quiet.model).orders.minute==begun.min(),"the time beside the first order is its start, not its delivery")
	var a: Dictionary={"team":"A","on_time":2,"delivered":3,"late":10,"cash":100,"travel":50}
	for row in [["on_time",3,1],["on_time",1,0],["delivered",2,0],["late",9,1],["late",11,0],["cash",99,0],["travel",40,1]]:
		check(Race.decide(a,a.merged({row[0]:row[1]},true)).get("winner")==row[2],"the winner by %s" % row[0])
	check(Race.decide(a,a.duplicate()).is_empty() and Ui.verdict([a,a]).begins_with("Nobody wins"),"the same figures are a tie")
	check(Ui.verdict([a,a.merged({"team":"B","on_time":1},true)])=="A wins. What decided it: Orders on time, 2 against 1. Another number gives B another chance.","the verdict names the deciding figure: "+Ui.verdict([a,a.merged({"team":"B","on_time":1},true)]))

func played() -> void:
	game.shell.open_casual_start()
	var card: Array=game.shell.menu_box.get_children().filter(func(child): return child is Button and child.text.begins_with("Race another crew"))
	check(card.size()==1,"Casual Factory has the race")
	card[0].pressed.emit()
	await settle()
	var field:=func(name: String, text: String):
		var box: LineEdit=game.shell.menu_box.find_child(name,true,false)
		box.text=text
		box.text_changed.emit(text)
	field.call("RaceNumber","-5")
	check(game.shell.menu_box.find_child("StartRace",true,false).disabled,"a number is needed")
	field.call("RaceNumber","42")
	game.shell.menu_box.find_child("StartRace",true,false).pressed.emit()
	check(game.shell.visible and game.shell.message.text=="Type a name for your crew.","a name is needed: "+game.shell.message.text)
	for crew in ["Alpha","Bravo"]:
		if crew=="Bravo": Ui.show_page(game.shell)
		field.call("CrewName",crew)
		game.shell.menu_box.find_child("StartRace",true,false).pressed.emit()
		await settle()
		check(not game.shell.visible and game.model.s.workplace.crew_race.crew==crew and game.model.s.minute==0 and game.ghost.s==game.model.s,"the race of %s is on" % crew)
		var save: String=game.portable_save_text()
		game.restore_save_data(game.parse_save_text(save))
		for minute in 300:
			if crew=="Bravo": decide(game.model,minute)
			game.model.tick()
			game.ghost.tick()
		game.show_report()
		await settle()
		check(game.report_text.text.contains("Race 42: the day of %s is kept." % crew),"the report says that the day is kept")
		game.show_report()
		await settle()
		check(Race.results(42).size()==["Alpha","Bravo"].find(crew)+1,"each day is kept once")
		check(game.session_panels.primary_action.text=="Race board: both days" and not game.report_links.get_children().any(func(link): return link is Button and link.text==L.t("Play it again with a different question")),"the board stands beside Back")
		game.session_panels.primary_action.pressed.emit()
		await settle()
		check(board.visible and not game.report_panel.visible,"the board opens")
		if crew=="Alpha":
			check(words(board).contains("One day is in.") and board.find_child("BringResult",true,false)!=null and board.grid.columns==3,"one day waits for the other: "+words(board))
			board.find_child("BoardBack",true,false).pressed.emit()
			await settle()
			check(game.report_panel.visible,"Back leads to the report")
	var said: String=words(board)
	var rows: Array=Race.results(42)
	check(said.contains(Ui.verdict(rows)) and said.contains("Alpha") and said.contains("Bravo") and board.find_child("BringResult",true,false)==null,"both days and who won: "+said)
	var cells: Array=board.grid.get_children().map(func(cell): return cell.text)
	for topic in Ui.Moments.TOPICS:
		var at: int=cells.find(L.t(topic.label))
		check(at>=0 and at%3==0 and cells[at+1].begins_with(rows[0].choices[topic.id].text) and cells[at+2].begins_with(rows[1].choices[topic.id].text),"the decision stands beside the other: %s" % topic.id)
	var limit: int=cells.find("How much work was on the floor at once")
	check(cells[limit+1]!=cells[limit+2],"a decision that differed is seen to differ")
	check(cells[cells.find("Cash")+2]==L.money(int(game.model.s.cash)) and cells[cells.find("Orders delivered")+2]==str(game.model.s.completed),"the figures are those of the day")
	for index in 3: check(cells.any(func(text): return text.begins_with(L.clock(int(rows[0].faults[index].at))+": ")),"each fault with its minute")
	# Another board afterwards shows nothing of the race.
	board.open()
	await settle()
	check(board.race.is_empty() and not board.verdict.visible and board.grid.columns==4 and board.find_child("SaveResult_0",true,false)==null,"the ordinary debrief board is as before")
	board.hide()
	# From the menu: the same board, and Back leads to the page.
	game.shell.open_title()
	Ui.show_page(game.shell)
	check(game.shell.menu_box.find_child("RaceState",true,false).text=="Finished here: Alpha, Bravo","the page names the crews without their figures")
	game.shell.menu_box.find_child("RaceBoard",true,false).pressed.emit()
	await settle()
	check(board.visible and not game.shell.visible and board.data.is_empty()==false,"the board opens from the menu")
	board.find_child("BoardBack",true,false).pressed.emit()
	await settle()
	check(game.shell.visible and game.shell.screen==Ui.SCREEN and not board.visible and not game.shell.session_open,"Back leads to the race page")

func small_windows() -> void:
	var rows: Array=Race.results(42)
	game.shell.settings.set_value("accessibility","locale","es")
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	L.select_locale("es")
	for window in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=window
		Ui.show_page(game.shell)
		await settle(6)
		for name in ["RaceNumber","CrewName","StartRace","RaceBoard","ForgetRace"]:
			var control: Control=game.shell.menu_box.find_child(name,true,false)
			control.grab_focus()
			await settle()
			check(control.has_focus() and game.shell.menu_scroll.get_global_rect().grow(1).encloses(control.get_global_rect()),"the keys reach %s in %s" % [name,window])
		check(["crew","race","number"].all(func(word): return not words(game.shell.menu_box).to_lower().contains(word)),"the page is in Spanish: "+words(game.shell.menu_box))
		Ui.from_menu(game.shell,42)
		await settle(8)
		check(game.get_viewport_rect().grow(1).encloses(board.get_global_rect()) and board.grid.size.x<=board.scroll.size.x+1,"the board fits %s: %s" % [window,board.get_global_rect()])
		for name in ["BoardBack","FullScreen","SaveResult_0","SaveResult_1"]:
			var control: Control=board.find_child(name,true,false)
			check(control!=null and board.get_global_rect().grow(1).encloses(control.get_global_rect()) and control.focus_mode==Control.FOCUS_ALL,"%s is in sight in %s" % [name,window])
		check(board.scroll.size.y>=60,"the days can be read beside the buttons in %s: %s" % [window,board.scroll.size])
		check(["orders","wins","which","minute ","nobody"].all(func(word): return not words(board).to_lower().contains(word)),"the board is in Spanish: "+words(board))
		board.hide()
	check(rows.size()==2,"nothing was lost on the way")

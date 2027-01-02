extends "res://tests/test_case.gd"
## ACC-7130 to ACC-7133 (#1665): the ISO week gives one situation for everybody, one attempt is scored and survives a closed game,
## practice never counts, and the solutions open when the week is over. Every date here is fixed.
const Weekly=preload("res://game/sim/weekly_challenge.gd")
const Race=preload("res://game/sim/crew_race.gd")
const Cohort=preload("res://game/sim/cohort_view.gd")
const Ui=preload("res://game/ui/weekly_challenge_ui.gd")
const L=preload("res://game/ui/localization.gd")
const SATURDAY={"year":2027,"month":1,"day":2} # in week 2026-W53
const NEXT_WEEK={"year":2027,"month":1,"day":6} # in week 2027-W01
const CHRISTMAS={"year":2026,"month":12,"day":26} # in week 2026-W52
var game
var board

func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

func clean() -> void:
	if DirAccess.dir_exists_absolute(Weekly.DIR): for file in DirAccess.get_files_at(Weekly.DIR): DirAccess.remove_absolute(Weekly.DIR.path_join(file))

func words(node: Node) -> String:
	return "\n".join(node.find_children("*","",true,false).filter(func(part): return (part is Label or part is Button) and part.is_visible_in_tree()).map(func(part): return part.text))

func button(id: String) -> Button: return game.shell.menu_box.find_child(id,true,false)

## A finished day of a week as a result file.
func day(week: int, limit: int=0) -> String:
	var model=Weekly.opening(week).model
	var ghost=model.copy_model()
	if limit>0: model.set_wip_cap(limit)
	for minute in 300:
		model.tick()
		ghost.tick()
	return Cohort.team_export(model,ghost)

func run() -> void:
	L.install()
	L.select_locale("en")
	clean()
	weeks()
	situation()
	attempt()
	solutions()
	clean()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	board=game.debrief_board
	await played()
	await studied()
	await small_windows()
	clean()
	if failures.is_empty(): print("PASS: %d weekly challenge checks: one week, one scored attempt, solutions afterwards." % checks)
	quit(0 if failures.is_empty() else 1)

func weeks() -> void:
	for row in [[2026,12,27,202652],[2026,12,28,202653],[2026,12,31,202653],[2027,1,1,202653],[2027,1,3,202653],[2027,1,4,202701],[2027,1,10,202701],[2027,1,11,202702],
		[2024,12,29,202452],[2024,12,30,202501],[2021,1,3,202053],[2021,1,4,202101],[2022,1,1,202152],[2024,2,29,202409],[2018,1,1,201801]]:
		check(Weekly.of_day({"year":row[0],"month":row[1],"day":row[2]})==row[3],"%d-%02d-%02d is in week %d, not %d" % [row[0],row[1],row[2],row[3],Weekly.of_day({"year":row[0],"month":row[1],"day":row[2]})])
	check(Weekly.of_day(NEXT_WEEK,1)==202653 and Weekly.of_day(SATURDAY,1)==202652,"the week before, over the turn of the year")
	check(Weekly.title(202701)=="2027-W01","the name of a week")
	check(Weekly.over(202653,NEXT_WEEK) and not Weekly.over(202653,SATURDAY) and not Weekly.over(202653,CHRISTMAS),"a week is over on the next Monday, and not when the clock is set back")

func situation() -> void:
	var first: Dictionary=Weekly.opening(202653)
	check(not first.has("error") and first.model.s==Weekly.opening(202653).model.s,"one week gives one situation")
	check(Weekly.of_state(first.model.s)==202653 and Weekly.of_state(Race.opening(42,"A").model.s)==0 and Weekly.of_state({})==0,"only a day of the week belongs to the week")
	var orders:=func(week: int) -> Array: return Weekly.opening(week).model.s.jobs.map(func(job): return [job.name,job.units,job.due,job.price])
	for week in [202652,202653,202701]: check(orders.call(week)!=orders.call(week+1 if week!=202653 else 202701),"the week after %d brings other orders" % week)
	check(str(Weekly.BASE+202653).length()>9,"the number does not fit in the fields for a seed or a race")

func attempt() -> void:
	var text: String=day(202653)
	check(Weekly.status(202653)=="new" and Weekly.own(202653).is_empty(),"a week begins without an attempt")
	check(Weekly.keep(text).has("error") and Weekly.status(202653)=="new","a day that was not begun as the attempt is not scored")
	check(Weekly.write(202653,{"place":""}).is_empty() and Weekly.status(202653)=="open","the attempt is used when it starts")
	check(Weekly.keep("{oops").has("error") and Weekly.keep(Cohort.team_export(Weekly.opening(202653).model,Weekly.opening(202653).model)).has("error") and Weekly.status(202653)=="open","a broken or unfinished day is not kept")
	check(not Weekly.keep(text).has("error") and Weekly.status(202653)=="done","the finished day is kept")
	check(Weekly.keep(day(202653,2)).has("error") and Weekly.own(202653).export==text,"a second day changes nothing")
	# A write that was broken off leaves the version before it.
	Weekly.write(202653,{"place":""})
	var file:=FileAccess.open(Weekly.path_of(202653),FileAccess.WRITE)
	file.store_string("{oops")
	file.close()
	check(Weekly.status(202653)=="done","a damaged file does not give the attempt back")
	Weekly.write(202640,{"seen":true})
	check(Weekly.status(202640)=="closed","who saw the solutions has no attempt left")
	check(Weekly.past(NEXT_WEEK)==[202653,202640] and Weekly.past(SATURDAY)==[202652,202640],"last week and the weeks begun here, the newest first: %s" % [Weekly.past(NEXT_WEEK)])
	clean()

func solutions() -> void:
	for plan in Weekly.PLANS:
		var model=Weekly.opening(202653).model
		var before: Dictionary=model.s.duplicate(true)
		var answer: String=Weekly.change(model,plan)
		check((model.s==before)==(plan[0]=="nothing") and model.validate_state(),"the plan %s changes the morning: %s" % [plan,answer])
	for week in [202653,202701]:
		var found: Dictionary=Weekly.solve(week)
		check(not found.has("error") and int(found.seed)==Weekly.BASE+week,"week %d has a solution: %s" % [week,found.get("error","")])
		for plan in Weekly.PLANS:
			var model=Weekly.opening(week).model
			Weekly.change(model,plan)
			for minute in 300: model.tick()
			check(Race.decide(found,Weekly.figures(model)).get("winner",0)==0,"no plan that the game tried is better than the one it shows: week %d, %s" % [week,plan])
	var a: Dictionary={"on_time":2,"delivered":3,"late":10,"cash":100,"travel":50}
	check(Ui.verdict(a,a.merged({"on_time":3},true)).begins_with("Your day was better than the game's best plan. What decided it: Orders on time, 3 against 2."),"a better day is said: "+Ui.verdict(a,a.merged({"on_time":3},true)))
	check(Ui.verdict(a,a.merged({"late":30},true)).begins_with("The game's best plan did better than your day. What decided it: Minutes late, 10 against 30."),"a weaker day is said without blame")
	check(Ui.verdict(a,a.duplicate()).begins_with("Your day has the same figures") and Ui.verdict(a,{}).begins_with("This device has no finished day"),"the same figures, and no day")
	for text in Ui.STATES.values()+Ui.STARTS.values(): check(L.has_spanish(text),"Spanish for: %s" % text)

func to_minute(minute: int) -> void:
	while int(game.model.s.minute)<minute:
		game.model.tick()
		game.ghost.tick()

func played() -> void:
	game.shell.open_casual_start()
	check(game.shell.menu_box.get_children().filter(func(child): return child is Button and child.text.begins_with("Challenge of the week")).size()==1,"Casual Factory has the weekly challenge")
	Ui.show_page(game.shell,SATURDAY)
	await settle()
	var page: String=words(game.shell.menu_box)
	check(button("StartWeek").text=="Start my scored attempt" and page.contains("Starting uses it.") and page.contains("a promise to yourself") and button("Solutions_202653")==null and button("Solutions_202652")!=null,"the rules stand before the start, and this week has no solutions yet: "+page)
	button("StartWeek").pressed.emit()
	await settle()
	check(not game.shell.visible and Weekly.of_state(game.model.s)==202653 and int(game.model.s.minute)==0 and Weekly.status(202653)=="open","the attempt is on, and used")
	# Closed after the automatic save of minute 70: the page goes on from there.
	to_minute(70)
	check(game.save_game(3),"the automatic save")
	game.start_seeded_challenge(1)
	Ui.show_page(game.shell,SATURDAY)
	await settle()
	check(button("StartWeek").text=="Go on with my scored attempt","an open attempt goes on")
	button("StartWeek").pressed.emit()
	await settle()
	check(not game.shell.visible and Weekly.of_state(game.model.s)==202653 and int(game.model.s.minute)==70 and int(game.ghost.s.minute)==70,"the attempt goes on from the last save: minute %d" % int(game.model.s.minute))
	# Left for the menu: nothing is lost, and nothing starts over.
	to_minute(85)
	Ui.show_page(game.shell,SATURDAY)
	button("StartWeek").pressed.emit()
	await settle()
	check(int(game.model.s.minute)==85,"the menu keeps the place: minute %d" % int(game.model.s.minute))
	game.restart()
	check(int(game.model.s.minute)==85 and game.status.text.contains("cannot start over"),"the scored attempt cannot be restarted: "+game.status.text)
	# The week ends on the way: the day still counts while the solutions are closed.
	Ui.show_page(game.shell,NEXT_WEEK)
	check(button("Finish_202653")!=null and button("Solutions_202653").text.contains("This ends your open attempt") and button("StartWeek").text=="Start my scored attempt","an attempt of last week can be finished, and the new week is open")
	button("Finish_202653").pressed.emit()
	await settle()
	to_minute(300)
	game.show_report()
	await settle()
	check(game.report_text.text.contains("Week 2026-W53: your scored day is kept.") and Weekly.status(202653)=="done","the report says that the day is kept")
	check(Weekly.own(202653).on_time==game.model.on_time() and Weekly.own(202653).cash==int(game.model.s.cash),"the kept figures are those of the day")
	var kept: String=Weekly.own(202653).export
	game.show_report()
	await settle()
	check(Weekly.own(202653).export==kept and not Ui.scored(game),"the report can open twice")
	# Practice comes afterwards and is never scored.
	Ui.show_page(game.shell,SATURDAY)
	check(button("StartWeek").text=="Play this week for practice (not scored)","practice opens after the scored day")
	button("StartWeek").pressed.emit()
	await settle()
	check(int(game.model.s.minute)==0 and Weekly.of_state(game.model.s)==202653,"the same morning again")
	game.model.set_wip_cap(2)
	to_minute(300)
	game.show_report()
	await settle()
	check(Weekly.own(202653).export==kept and game.report_text.text.contains("Other runs of this week are practice."),"practice changes nothing")

func studied() -> void:
	game.shell.open_title()
	Ui.show_page(game.shell,NEXT_WEEK)
	button("Solutions_202653").pressed.emit()
	await settle()
	var said: String=words(board)
	check(board.visible and not game.shell.visible and board.grid.columns==3 and said.contains("The game's best plan") and said.contains("Your day") and said.contains("There may be better ones."),"the board shows the solution beside the own day: "+said)
	var cells: Array=board.grid.get_children().map(func(cell): return cell.text)
	check(cells[cells.find("Cash")+2]==L.money(int(Weekly.own(202653).cash)) and cells[cells.find("Orders delivered")+1]==str(int(Weekly.solve(202653).delivered)),"the figures are those of the two days")
	check(cells.has("What was changed on the floor") and cells.has("Who was trained or hired"),"each decision is there")
	check(board.find_child("SaveDay",true,false)!=null and board.find_child("BringDay",true,false)!=null,"days can go from player to player")
	board.find_child("BoardBack",true,false).pressed.emit()
	await settle()
	check(game.shell.visible and game.shell.screen==Ui.SCREEN and not board.visible and not game.shell.session_open,"Back leads to the page")
	# The file of another player stands beside both, and nothing of it is stored.
	Ui.open_board(game,202653,Weekly.solve(202653),Race.entry(day(202653,2)),func(): pass)
	await settle()
	check(board.grid.columns==4 and words(board).contains("The other player") and board.find_child("BringDay",true,false)==null,"three days beside each other")
	board.hide()
	# A week without an attempt can be studied. That closes it, also when the clock is set back.
	Ui.show_page(game.shell,SATURDAY)
	button("Solutions_202652").pressed.emit()
	await settle()
	check(words(board).contains("This device has no finished day of yours in this week.") and Weekly.status(202652)=="closed","the solution without an own day")
	board.find_child("BoardBack",true,false).pressed.emit()
	await settle()
	Ui.show_page(game.shell,CHRISTMAS)
	check(button("StartWeek").text=="Play this week for practice (not scored)" and words(game.shell.menu_box).contains("You opened the solutions of this week"),"a clock that is set back gives no scored attempt")
	button("StartWeek").pressed.emit()
	await settle()
	to_minute(300)
	game.show_report()
	await settle()
	check(Weekly.status(202652)=="closed" and game.report_text.text.contains("This run is practice. It is not scored."),"a run after the solutions is practice")
	game.shell.open_title()
	Ui.show_page(game.shell,SATURDAY)
	game.shell.close_menu()
	check(game.shell.screen=="casual_start","Escape leads back to Casual Factory")

func small_windows() -> void:
	game.shell.settings.set_value("accessibility","locale","es")
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	L.select_locale("es")
	for window in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=window
		Ui.show_page(game.shell,NEXT_WEEK)
		await settle(6)
		for name in ["StartWeek","Solutions_202653","Solutions_202652"]:
			var control: Control=button(name)
			control.grab_focus()
			await settle()
			check(control.has_focus() and game.shell.menu_scroll.get_global_rect().grow(1).encloses(control.get_global_rect()),"the keys reach %s in %s" % [name,window])
		check(["week","attempt","solutions","scored"].all(func(word): return not words(game.shell.menu_box).to_lower().contains(word)),"the page is in Spanish: "+words(game.shell.menu_box))
		Ui.from_menu(game.shell,202653,NEXT_WEEK)
		await settle(8)
		check(game.get_viewport_rect().grow(1).encloses(board.get_global_rect()) and board.grid.size.x<=board.scroll.size.x+1,"the board fits %s: %s" % [window,board.get_global_rect()])
		for name in ["BoardBack","FullScreen","BringDay","SaveDay"]:
			var control: Control=board.find_child(name,true,false)
			check(control!=null and board.get_global_rect().grow(1).encloses(control.get_global_rect()) and control.focus_mode==Control.FOCUS_ALL,"%s is in sight in %s" % [name,window])
		check(["orders","your day","best plan","week"].all(func(word): return not words(board).to_lower().contains(word)),"the board is in Spanish: "+words(board))
		board.hide()

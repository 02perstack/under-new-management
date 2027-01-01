extends "res://tests/test_case.gd"
## ACC-6163 (#1750) and ACC-6164 (#1753): the board suggests three moments with a reason and opens one in one press, and it
## collects one line from everybody, shows the lines without names and gives a follow-up question.
const L=preload("res://game/ui/localization.gd")
const Moments=preload("res://game/sim/debrief_moments.gd")
const Cohort=preload("res://game/sim/cohort_view.gd")
const Talk=preload("res://game/ui/debrief_talk.gd")
const Session=preload("res://game/sim/workshop_session.gd")
const SessionUi=preload("res://game/ui/workshop_session_ui.gd")
var game
var board
var trained: String=""

func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

func shown() -> String:
	return "\n".join(board.talk.find_children("*","",true,false).filter(func(node): return node is Label or node is Button).map(func(node): return node.text))

func press(name: String) -> void:
	var button=board.talk.get_node_or_null(name)
	check(button!=null,"there is a control "+name+" in "+shown())
	if button!=null: button.pressed.emit()
	await settle()

func escape() -> void:
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=KEY_ESCAPE
		key.physical_keycode=KEY_ESCAPE
		key.pressed=down
		root.push_input(key)
	await settle()

func link(label: String) -> void:
	for made in game.report_links.find_children("*","Button",true,false):
		if made.text.begins_with(label) and not made.is_queued_for_deletion():
			made.pressed.emit()
			await settle()
			return
	check(false,"no link "+label)

func run() -> void:
	L.install()
	L.select_locale("en")
	rules()
	questions()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	board=game.debrief_board
	var exports: Array=[await played("train"),await played("machine"),await played("nothing")]
	await alone()
	await lines()
	await sizes()
	await in_class(exports)
	await after_lesson()
	if failures.is_empty(): print("PASS: %d debrief talk checks: three moments with a reason, one press to open one, and lines without names." % checks)
	quit(0 if failures.is_empty() else 1)

func team(name: String, on_time: int, texts: Dictionary) -> Dictionary:
	var choices:={}
	for topic in Moments.TOPICS: choices[topic.id]={"text":texts.get(topic.id,"same"),"minute":int(texts.get("minute",-1)),"event":{}}
	return {"team":name,"on_time":on_time,"choices":choices}

func rules() -> void:
	var teams: Array=[team("A",5,{"limit":"3","buying":"x","quality":"held"}),team("B",3,{"limit":"4","buying":"x"}),team("C",1,{"limit":"5","buying":"y"}),team("D",2,{"limit":"6","buying":"y"})]
	var found: Array=Moments.suggest(teams)
	check(found.map(func(m): return m.topic)==["limit","buying","quality"],"the moments with the most different choices come first: "+str(found.map(func(m): return m.topic)))
	check(found[0].reason=="Here 4 plans went 4 different ways. A had the most orders on time (5) and C the fewest (1), and they chose differently here.","the reason names the choice and the results: "+found[0].reason)
	teams[2].choices.buying.text="x"
	check(Moments.suggest(teams).filter(func(m): return m.topic=="buying")[0].reason.contains("came from the same choice"),"a choice that the best and the weakest share is not called the cause: "+str(Moments.suggest(teams).map(func(m): return m.reason)))
	var agreed: Array=Moments.suggest([team("A",3,{}),team("B",3,{})])
	check(agreed.size()==3 and agreed.all(func(m): return m.reason.begins_with("All plans are the same here.")),"when everybody agreed, the silence is the subject")
	check(Moments.suggest([team("A",3,{})]).is_empty(),"one plan alone has nothing to compare")
	var even: Array=Moments.suggest([team("A",3,{"limit":"3"}),team("B",3,{})])
	check(even[0].reason.contains("the same number of orders on time"),"equal results are said to be equal")

func questions() -> void:
	check(Talk.follow_up("We lost 40 minutes",0)=="Where does that figure come from, and who could check it?","a figure is asked for its source")
	check(Talk.follow_up("Siempre falta material",0).begins_with("When was it different?") and Talk.follow_up("Nobody listens",0).begins_with("When was it different?"),"a sweeping line is asked for an exception, in both languages")
	check(Talk.follow_up("Tenemos que formar a Jules",0).begins_with("Who decides that"),"a wish is asked for its first step")
	check(Talk.follow_up("Assembly",0)==Talk.ANY_LINE[0] and Talk.follow_up("Assembly",1)!=Talk.follow_up("Assembly",0),"every line has a question, and another one after it")
	for text in Talk.PROMPTS+Talk.ANY_LINE+Talk.FOLLOW_UPS.map(func(row): return row[1]): check(L.has_spanish(text),"Spanish for "+text)
	for topic in Moments.TOPICS: check(L.has_spanish(topic.label) and L.has_spanish(topic.ask),"Spanish for "+topic.id)

## One team's shift: one decision at the start, an hour of work, and its result file.
func played(decision: String) -> String:
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/rush-order.json")).is_empty(),"the case starts")
	for minute in 5:
		game.model.tick()
		game.ghost.tick()
	if decision=="train":
		for index in game.model.s.workers.size(): # the first person who is free
			game.model.train(index)
			if int(game.model.s.workers[index].training)>0:
				trained=game.model.s.workers[index].name
				break
		check(not trained.is_empty(),"a team trains somebody")
		game.model.s.cap+=2
	if decision=="machine": check(game.model.place(1,Vector2i(5,4)).begins_with("Layout updated"),"a team buys a bench")
	for minute in 60:
		game.model.tick()
		game.ghost.tick()
	await settle(1)
	return Cohort.team_export(game.model,game.ghost)

## The shift that is open, beside its unchanged plan.
func alone() -> void:
	await played("machine")
	game.show_report()
	await settle()
	board.open()
	await settle()
	check(board.moments.size()==3 and shown().contains("Three moments to talk about") and shown().contains("Here 2 plans went 2 different ways."),"three moments with a reason stand on the board: "+shown())
	check(board.moments[0].topic=="machines" and board.moments[0].minute==5,"the bench is the moment, at the minute it was bought: "+str(board.moments[0]))
	check(board.grid.visible and board.find_child("Moment_cash",true,false)!=null,"the comparison is still below")
	await press("Talk_0")
	check(shown().contains("What did you see on the floor that made you change it, or leave it?") and shown().contains("Your shift") and shown().contains("+1 Assembly") and shown().contains("The floor stayed as it was.") and not board.grid.visible,"one press opens the moment with both choices and a question: "+shown())
	check(board.is_ancestor_of(root.gui_get_focus_owner()),"the keyboard stays on the board")
	await press("MomentFloor")
	check(not board.visible,"the place on the floor is one press away")
	board.open()
	await settle()
	check(board.mode=="" and board.moments.size()==3,"the board opens on its first page again")

func lines() -> void:
	var before: String=JSON.stringify(game.model.s)
	await press("Lines")
	for text in ["zebra crossing","  Assembly was the limit  ","","We should train Jules"]:
		var field: LineEdit=board.talk.get_node("LineField")
		check(field.has_focus(),"the field waits for the next person")
		field.text=text
		field.text_submitted.emit(text)
		await settle()
	check(board.lines.size()==3 and shown().contains("Lines collected: 3") and not shown().contains("zebra"),"lines are counted, and nobody sees them yet: "+shown())
	board.talk.get_node("LineField").text="Bruno's cutter ran 90 minutes"
	await press("AddLine")
	await press("ShowLines")
	var seen: Array=range(4).map(func(i): return board.talk.get_node("Line_%d" % i).text)
	check(seen==["“Assembly was the limit”","“Bruno's cutter ran 90 minutes”","“We should train Jules”","“zebra crossing”"],"the lines have no names, and their order does not say who wrote first: "+str(seen))
	await press("Line_1")
	check(board.talk.get_node("Line_1").text.contains("Where does that figure come from") and board.talk.get_node("Line_1").has_focus(),"a line gives the trainer a question: "+shown())
	await press("Line_1")
	check(not board.talk.get_node("Line_1").text.contains("Where does that figure") and board.talk.get_node("Line_1").text.contains("→"),"and another one")
	check(JSON.stringify(game.model.s)==before,"nothing goes into the factory or its save")
	for file in DirAccess.get_files_at("user://"): check(not FileAccess.get_file_as_string("user://"+file).contains("zebra crossing"),"no file keeps a line: "+file)
	await press("TalkBack")
	check(board.grid.visible and board.lines.size()==4,"the lines stay while the board is in use")
	await press("Lines")
	await press("ClearLines")
	check(board.lines.is_empty() and board.talk.get_node_or_null("LineField")!=null,"the lines can be deleted")
	await press("TalkBack")

func sizes() -> void:
	for size in [Vector2i(1440,900),Vector2i(960,600),Vector2i(1920,1080)]:
		for locale in ["en","es"]:
			root.size=size
			L.select_locale(locale)
			board.open()
			await settle(6)
			for page in ["","moment","lines"]:
				if page!="": board.turn_to(page)
				await settle(6)
				var screen: Rect2=game.get_viewport_rect()
				check(screen.encloses(board.get_global_rect()),"%s fits %s %s: %s" % [page,size,locale,board.get_global_rect()])
				check(board.talk.size.x<=board.scroll.size.x+1.0 and board.talk.get_children().all(func(child): return child.size.y>=child.get_combined_minimum_size().y-1.0),"%s is not cut at %s %s" % [page,size,locale])
				check(board.get_global_rect().encloses(board.find_child("BoardBack",true,false).get_global_rect()),"Back stays in view")
				if locale=="es": check(["the "," your "," and "].all(func(word): return not shown().contains(word)),"%s is in Spanish: %s" % [page,shown()])
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	board.open()
	board.toggle_fullscreen()
	board.turn_to("moment")
	await settle()
	check(board.words()==26 and board.fullscreen and board.find_children("*","Label",true,false).any(func(label): return label.text==board.moments[0].ask and label.get_theme_font_size("font_size")==26),"a moment can be read across a room")
	board.toggle_fullscreen()
	board.hide()

func in_class(exports: Array) -> void:
	var dialogs=game.report_dialogs
	for row in dialogs.team_results(): DirAccess.remove_absolute(dialogs.TEAM_DIR+"/"+row.file)
	for index in 3: check(dialogs.add_team_result(["Alpha","Bravo","Charlie"][index],exports[index])=="","a team's result is added")
	dialogs.show_team_results()
	await settle()
	await link("Three moments to talk about")
	check(board.visible and board.class_only and not board.grid.visible,"the class debrief opens from the team results")
	check(board.moments.size()==3 and board.moments.any(func(m): return m.topic=="people") and board.moments.any(func(m): return m.topic=="machines") and board.moments.all(func(m): return m.reason.begins_with("Here 3 plans went 2 different ways.")),"the three moments are where the teams chose differently: "+str(board.moments.map(func(m): return [m.topic,m.reason])))
	await press("Talk_%d" % board.moments.find(board.moments.filter(func(m): return m.topic=="people")[0]))
	check(shown().contains("Alpha") and shown().contains(trained+": ") and shown().contains("Bravo") and shown().contains("Nobody was trained or hired.") and board.talk.get_node_or_null("MomentFloor")==null,"every team stands with its choice: "+shown())
	board.find_child("BoardBack",true,false).pressed.emit()
	await settle()
	check(not board.visible and game.report_text.text.contains("Alpha"),"Back leads to the team results again")
	await escape_in_class()
	board.open()
	await settle()
	check(board.moments[0].rows.size()==3 and not board.own_shift and board.grid.visible,"the trainer's own board of the same case uses the teams too")
	board.hide()
	for row in dialogs.team_results(): DirAccess.remove_absolute(dialogs.TEAM_DIR+"/"+row.file)

## ACC-6511 (#62): Escape goes up one page at a time, as the button of each page does: moment or lines, board, team results, Train others.
func escape_in_class() -> void:
	game.shell.open_title()
	game.shell.open_learning(func(_game): game.report_dialogs.show_team_results(),"Train others")
	await settle()
	await link("Three moments to talk about")
	for page in ["Talk_0","Lines"]:
		await press(page)
		check(not board.mode.is_empty(),page+" is a page of the board")
		for times in 2:
			if not board.mode.is_empty(): await escape() # a text field may take the first one
		check(board.visible and board.mode.is_empty() and not game.shell.is_open(),"Escape on %s goes back to the board" % page)
		if not board.visible: return
	await escape()
	check(not board.visible and game.report_panel.visible and game.report_text.text.contains("Alpha") and not game.shell.is_open(),"Escape on the board goes back to the team results")
	await escape()
	check(game.shell.is_open() and not board.visible and not game.report_panel.visible,"and from there to the menu Train others")
	game.shell.enter_session()

func after_lesson() -> void:
	board.lines.append({"text":"from the last group","turn":-1})
	SessionUi.start(game,Session.of_module(load("res://game/ui/lesson_list.gd").lessons()[0],"A lesson","en"))
	await settle()
	var node=game.get_node(SessionUi.NODE)
	node.set_process(false)
	for step in 4: node.move_on()
	await settle()
	check(board.visible and board.mode=="lines" and board.class_only,"a lesson ends with one line from everybody")
	check(board.lines.is_empty(),"a new workshop starts without the lines of the last group")
	node.free()

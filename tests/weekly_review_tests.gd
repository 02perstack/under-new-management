extends "res://tests/test_case.gd"
## ACC-6102 (#1590): one owner per measure, the whole review on one screen, and every action back in the next review.

const ScenarioIo=preload("res://game/sim/scenario_io.gd")
const Review=preload("res://game/sim/weekly_review.gd")
const Ui=preload("res://game/ui/weekly_review_ui.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	rules()
	await screen()
	if failures.is_empty(): print("PASS: a weekly review has one owner per measure, fits one screen and brings every action back.")
	quit(0 if failures.is_empty() else 1)

func shop():
	return ScenarioIo.parse(FileAccess.get_file_as_string("res://Training/rush-order.json")).model

func rules() -> void:
	var model=shop()
	check(Review.begin(model)!="","a review without an owner does not open")
	Review.assign(model,"machines"," Ana ")
	Review.assign(model,"cash","Ben")
	Review.assign(model,"machines","Ana")
	Review.assign(model,"weather","Carl")
	check(model.s[Review.KEY].owners=={"machines":"Ana","cash":"Ben"},"every measure has one owner: %s" % model.s[Review.KEY].owners)
	model.fail_station(0)
	check(Review.begin(model)=="" and Review.begin(model)!="","one review is open at a time")
	check(Review.line(model,"machines").bad and not Review.line(model,"cash").bad,"the figures come from the shop")
	Review.say(model,"machines","red")
	check(Review.line(model,"machines").first,"red before the chair asks earns credit")
	Review.ask(model)
	Review.say(model,"cash","red")
	check(not Review.line(model,"cash").first,"red after the question is an answer")
	Review.say(model,"machines","green")
	check(not Review.line(model,"machines").first,"the credit goes with the red line")
	Review.say(model,"machines","red")
	check(not Review.line(model,"machines").first,"and does not come back after the question")
	check(Review.finish(model)=="Every owner leaves with one agreed action.","nobody leaves without an action")
	Review.write(model,"machines","action","Order a spare part")
	Review.write(model,"cash","action","Call the customer")
	Review.send_lesson(model,"Keep one spare","")
	check(Review.finish(model)!="","a lesson needs a team")
	Review.send_lesson(model,"Keep one spare","Team B")
	check(Review.finish(model)=="","the review closes")
	check(model.state_problem().is_empty() and Review.valid_state(JSON.parse_string(JSON.stringify(model.s))),"it is saved with the game")
	check(Review.begin(model)!="","the next review needs something to have happened")
	model.tick()
	Review.assign(model,"cash","")
	check(Review.begin(model).contains("no owner"),"an action cannot be lost with its owner")
	Review.assign(model,"cash","Dora")
	check(Review.begin(model)=="" and Review.line(model,"cash").last=="Call the customer" and Review.line(model,"machines").last=="Order a spare part","every action comes back, to the new owner too")
	for measure in ["machines","cash"]: Review.say(model,measure,"green")
	check(Review.finish(model).begins_with("Say for every action"),"each action gets an answer")
	Review.answer(model,"machines",false)
	Review.answer(model,"cash",true)
	check(Review.line(model,"machines").action=="Order a spare part" and Review.line(model,"cash").action=="","an action that is not done stays the action")
	Review.write(model,"cash","action","Send the bill")
	check(Review.finish(model)=="Say whether the other team used the last lesson.","the lesson gets an answer too")
	model.s[Review.KEY].open.used=1
	check(Review.finish(model)=="" and Review.totals(model.s)=={"credit":{},"sent":1,"used":1},"the lessons are counted: %s" % Review.totals(model.s))
	model.tick()
	Review.begin(model)
	check(int(Review.line(model,"machines").carried)==2 and int(Review.line(model,"cash").carried)==1,"the page knows how old an action is")
	for bad in [{"owners":{"weather":"Ana"}},{"open":{"minute":0}},{"past":[1]},{"more":1}]:
		var state: Dictionary=model.s.duplicate(true)
		state[Review.KEY].merge(bad,true)
		check(not Review.valid_state(state),"a damaged record is refused: %s" % bad)

func screen() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/rush-order.json"))
	game.people_surface.open_desk()
	var link: Array=game.find_children("*","Button",true,false).filter(func(button): return button.text=="Weekly review")
	check(link.size()==1,"the People desk has the page")
	link[0].pressed.emit()
	var dialog=game.get_node("WeeklyReview")
	var names: Dictionary={"delivery":"Ana","quality":"Ben","safety":"Carl","machines":"Dora","material":"Eva","cash":"Finn"}
	for measure in names:
		var box: LineEdit=dialog.find_child("Owner_"+measure,true,false)
		box.text=names[measure]
		box.text_changed.emit(box.text)
	press(dialog,"OpenReview")
	check(dialog.find_child("Say_cash_red",true,false).get_parent().get_parent().get_children().any(func(child): return child is Label and child.text=="Cash: Finn\nafter you speak"),"the owner speaks before the figure shows")
	press(dialog,"Say_cash_red")
	press(dialog,"AskLines")
	for measure in names:
		if measure!="cash": press(dialog,"Say_%s_green" % measure)
		var box: LineEdit=dialog.find_child("Action_"+measure,true,false)
		box.text="Action of %s" % names[measure]
		box.text_changed.emit(box.text)
	press(dialog,"CloseReview")
	check(game.model.s[Review.KEY].past.size()==1 and words(dialog).contains("Action of Ana"),"the next page shows every action: "+words(dialog).left(400))
	check(words(dialog).contains("Said it was red before anybody asked: Finn 1"),"the credit is on the page")
	game.model.tick()
	press(dialog,"OpenReview")
	for size in [Vector2i(1440,900),Vector2i(960,600),Vector2i(1920,1080)]:
		root.size=size
		dialog.queue_free()
		await steps(2)
		Ui.open(game) # the text size belongs to the window in which a dialog opens
		dialog=game.get_node("WeeklyReview")
		await steps(6)
		var screen_rect: Rect2=Rect2(Vector2.ZERO,root.get_visible_rect().size)
		check(screen_rect.encloses(Rect2(dialog.position,dialog.size)),"%s: the page is on the screen: %s in %s" % [size,Rect2(dialog.position,dialog.size),screen_rect])
		var scroll: ScrollContainer=dialog.find_children("*","ScrollContainer",true,false)[0]
		var grid: Control=dialog.find_child("Lines",true,false)
		check(grid.size.y<=scroll.size.y and grid.size.x<=scroll.size.x+1,"%s: all six lines are on it at once: %s in %s" % [size,grid.size,scroll.size])
	check(dialog.gui_get_focus_owner()!=null,"the keyboard starts on the page")
	L.select_locale("es")
	Ui.fill(game,dialog.find_child("Lines",true,false).get_parent())
	for word in ["Deliveries","after you","Green","The chair","Help I","Not done"]: check(not words(dialog).contains(word),"the page is in Spanish: %s in %s" % [word,words(dialog)])
	L.select_locale("en")
	game.free()

func steps(frames: int) -> void:
	for frame in frames: await process_frame

func press(dialog, node_name: String) -> void:
	var button=dialog.find_child(node_name,true,false)
	check(button!=null,"there is a button "+node_name)
	if button!=null: button.pressed.emit()

func words(dialog) -> String:
	return "\n".join((dialog.find_children("*","Label",true,false)+dialog.find_children("*","Button",true,false)).map(func(node): return node.text))

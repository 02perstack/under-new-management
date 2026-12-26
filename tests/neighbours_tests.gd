extends "res://tests/test_case.gd"
## #544 criterion 4: what the people next door notice is read from the records, the player can do something about it, and
## it changes what a hire costs.
const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Neighbours=preload("res://game/sim/neighbours.gd")
const Crisis=preload("res://game/sim/public_crisis.gd")
const People=preload("res://game/sim/people.gd")
const L=preload("res://game/ui/localization.gd")

func shop():
	var model=Model.new()
	model.start_business(1)
	for minute in 30: model.tick()
	return model

## A finished order that left at `minute`.
func load_left(model, id: int, minute: int) -> void: model.s.jobs[id].dispatched_at=minute

func run() -> void:
	var model=shop()
	check(Neighbours.noticed(model).is_empty() and Neighbours.opinion(model)=="watchful" and People.hire_cost(model)==People.HIRE_COST,"a new workshop has no name yet, good or bad")
	# Two loads in the night nobody was warned about.
	var night=model.copy_model()
	night.s.minute=1500
	load_left(night,0,900)
	load_left(night,1,950)
	check(Neighbours.opinion(night)=="upset" and People.hire_cost(night)==People.HIRE_COST+Neighbours.HIRE_SHARE,"two surprise loads upset them, and hiring costs more: "+str(Neighbours.noticed(night)))
	load_left(night,2,960)
	check(Neighbours.points(night)==-2,"more loads in one bad week do not make it bottomless")
	var warned=night.copy_model()
	warned.s.neighbours={"warned":[800],"visits":[]}
	check(Neighbours.surprise_loads(warned)==0 and Neighbours.opinion(warned)=="watchful" and Neighbours.surprise_loads(night)==3,"loads of a night they were warned about do not count")
	load_left(warned,3,900+1440)
	warned.s.minute=2500
	check(Neighbours.surprise_loads(warned)==1,"the warning covers one night only")
	night.s.minute=950+Neighbours.WINDOW+20
	check(Neighbours.noticed(night).is_empty(),"after five days they have forgotten it")
	# The player's two moves.
	var said: String=Neighbours.warn(model)
	check(said.contains("tonight") and not Neighbours.warn_issue(model).is_empty() and Neighbours.points(model)==0,"one warning in five days, and it is no merit by itself: "+Neighbours.warn_issue(model))
	var cash: float=model.s.cash
	var guide: int=Crisis.clerk(model)
	Neighbours.visit(model,guide)
	check(is_equal_approx(cash-model.s.cash,Neighbours.VISIT_COST) and model.s.workers[guide].incident_absences.back()==[int(model.s.minute),int(model.s.minute)+Neighbours.VISIT_MINUTES],"an open afternoon costs money and somebody's time")
	check(Neighbours.opinion(model)=="friendly" and People.hire_cost(model)==People.HIRE_COST-Neighbours.HIRE_SHARE,"they liked it, and hiring costs less")
	check(Neighbours.visit(model,guide).contains("not long ago"),"a second afternoon right after does nothing")
	cash=model.s.cash
	var joined: String=People.hire(model)
	check(joined.contains("joined for $%d " % (People.HIRE_COST-Neighbours.HIRE_SHARE)) and is_equal_approx(cash-model.s.cash,People.HIRE_COST-Neighbours.HIRE_SHARE),"the lower price is the one paid: "+joined)
	# Words and records.
	Crisis.set_quiet_hours(model,true)
	check(Neighbours.points(model)==3 and Neighbours.warn_issue(model).contains("already stay in"),"quiet nights count for you, and need no warning")
	model.s.public_crisis.statements.append({"kind":"night","ref":0,"answer":"claim","minute":int(model.s.minute),"check_at":int(model.s.minute),"state":"contradicted","facts":{"loads":1}})
	check(Neighbours.points(model)==1 and Neighbours.opinion(model)=="watchful","a broken word takes the good name away until it is corrected")
	# Saves.
	var again=Model.new()
	again.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(again.validate_state() and Save.check_state(again.s) and Neighbours.noticed(again)==Neighbours.noticed(model),"it survives a save: "+again.state_problem())
	for damage in [func(s): s.neighbours.erase("visits"),func(s): s.neighbours.warned=[int(s.minute)+1],func(s): s.neighbours.visits=[5,3],func(s): s.neighbours.other=[]]:
		var bad=model.copy_model()
		damage.call(bad.s)
		check(not bad.validate_state(),"a damaged record is refused")
	await pages()
	if failures.is_empty(): print("PASS: neighbours %d checks: what they notice, what the player can do, what a hire costs, saves and the page." % checks)
	quit(1 if not failures.is_empty() else 0)

func press(game, prefix: String) -> void:
	for button in game.report_links.get_children():
		if button is Button and not button.is_queued_for_deletion() and button.text.begins_with(prefix):
			button.pressed.emit()
			return
	check(false,"link '%s' is offered" % prefix)

func pages() -> void:
	L.install()
	L.select_locale("en")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 3: await process_frame
	game.shell.close_menu()
	game.model=shop()
	game.ghost=game.model.copy_model()
	game.refresh()
	game.operations_desk.open_desk()
	var crisis=game.operations_desk.crisis
	crisis.open()
	press(game,"The neighbours")
	check(game.report_text.text.contains("Nothing special") and game.report_text.text.contains("A new hire costs $480 here"),"the page opens from the crisis page: "+game.report_text.text)
	press(game,"Warn them about tonight")
	press(game,"Open afternoon with ")
	check(game.report_text.text.contains("· friendly") and game.report_text.text.contains("$360"),"both moves are one press, and the page shows what changed: "+game.report_text.text)
	game.people_surface.show_hiring()
	check(game.report_text.text.contains("one hire costs $360") and game.report_text.text.contains("The neighbours are friendly"),"the hiring page says why the price is lower")
	press(game,"The neighbours")
	L.select_locale("es")
	crisis.show_neighbours()
	for word in ["neighbour","NEIGHBOUR","friendly","hire","noticed","afternoon","Draft","days"]: check(not game.report_text.text.contains(word),"%s in Spanish: %s" % [word,game.report_text.text])
	for text in ["The neighbours know that loads may leave tonight.","Avery shows the neighbours round for 45 minutes.","An open afternoon costs $150."]: check(L.dynamic(text)!=text and not L.dynamic(text).contains("neighbours"),"log line in Spanish: "+L.dynamic(text))
	L.select_locale("en")
	game.queue_free()
	for i in 3: await process_frame

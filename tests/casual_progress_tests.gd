extends "res://tests/test_case.gd"

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var progress=ConfigFile.new()
	progress.set_value("best_minutes","Casual Factory",135)
	assert(progress.save(game.shell.CASUAL_PROGRESS_PATH)==OK)
	game.shell.open_casual_start()
	var cards=game.shell.menu_box.find_children("*","Button",true,false)
	assert(cards.any(func(card): return card.text.begins_with("First Workshop") and card.text.contains("Best finish: 2h 15m.")))
	game.shell.record_casual_result("First Workshop",160)
	assert(progress.load(game.shell.CASUAL_PROGRESS_PATH)==OK)
	assert(progress.get_value("best_minutes","First Workshop")==135)
	game.shell.record_casual_result("First Workshop",120)
	assert(progress.load(game.shell.CASUAL_PROGRESS_PATH)==OK)
	assert(progress.get_value("best_minutes","First Workshop")==120)
	assert(game.shell.casual_best_minutes(progress,"First Workshop")==120)
	assert(progress.get_value("best_minutes","Casual Factory")==135)
	await goals_and_offers(game)
	await titles(game)
	print("PASS: First Workshop displays the legacy best and retains the faster time after writing the canonical key.")
	quit()

## #1464: the order window says which challenge is played, in both languages.
func titles(game) -> void:
	for row in [["First Workshop","en","Casual Factory: First Workshop"],["Lean Start","en","Casual Factory: Lean Start"],["Lean Start","es","Fábrica casual: Comienzo austero"]]:
		L.install()
		L.select_locale(row[1])
		game.start_casual_factory(row[0])
		await process_frame
		var shown: Array=game.get_children().filter(func(child): return child is ConfirmationDialog and not child.is_queued_for_deletion()).map(func(child): return child.title)
		assert(row[2] in shown,"%s expected, shown: %s" % [row[2],shown])
		for child in game.get_children(): # only one order window can be open at a time
			if child is ConfirmationDialog: child.free()
	L.select_locale("en")

const L=preload("res://game/ui/localization.gd")
const Stars=preload("res://game/sim/scenario_stars.gd")
const JobTicket=preload("res://game/ui/job_ticket.gd")

func dialog_of(game) -> ConfirmationDialog:
	for child in game.get_children():
		if child is ConfirmationDialog and child.title.begins_with("Casual Factory: ") and not child.is_queued_for_deletion(): return child
	return null

func deliver(model, name: String, late: int) -> void:
	var job: Dictionary=model.new_order(model.s.jobs.size(),0)
	job.merge({"name":name,"due":36,"finished":36+late,"status":"Delivered"},true)
	model.s.jobs.append(job)
	model.s.completed+=1
	if late>0: model.s.late+=1
	model.s.quality={"first_checks":3,"first_passes":3,"rework_minutes":0}

func ticket(game) -> Dictionary:
	return JobTicket.objectives(game.model,-1,game.casual_goal,game.casual_goal_met).filter(func(entry): return entry.id=="casual")[0]

func goals_and_offers(game) -> void:
	# G-154: late orders do not count, and earn no stars.
	game.start_casual_factory("Express Orders")
	dialog_of(game).free()
	for index in 3: deliver(game.model,"Mounting brackets",6)
	assert(ticket(game).progress==0 and ticket(game).target==3 and ticket(game).state=="active",str(ticket(game)))
	assert(Stars.stars(game.model)==0,"Three late orders earn no stars.")
	game.open_casual_orders()
	await process_frame
	var dialog=dialog_of(game)
	# G-156: the late order says where its time went: accepted 36 minutes before it was due, 10 on machines.
	var late: Label=dialog.find_child("LateSplit",true,false)
	assert(late.visible and late.text.contains("6 min late") and late.text.contains("Of its 42 min, the machines worked about 10. The other 32"),late.text)
	assert(not dialog.find_child("NextChallenge",true,false).visible)
	# G-150: the offers are cards, and a card sets the order that Accept takes.
	var cards: Array=dialog.find_child("OfferCards",true,false).get_children()
	assert(cards.size()>=3 and cards[1].text.contains("$1,200") and cards[1].is_visible_in_tree())
	cards[1].pressed.emit()
	assert(dialog.find_child("OrderHeadline",true,false).text.contains("Guard panel"))
	# G-159: More details never makes the page taller than its limit.
	dialog.find_child("MoreDetails",true,false).button_pressed=true
	for frame in 4: await process_frame
	assert(dialog.size.y<=880,"The dialog fits a 900 pixel window: %s" % dialog.size)
	dialog.free()
	# G-155: three on time, but not three products, is not the packaging goal.
	game.start_casual_factory("Packaging Changeover")
	dialog_of(game).free()
	for index in 3: deliver(game.model,"Family pouch batch",0)
	assert(ticket(game).progress==1 and Stars.stars(game.model)==0 and not game.casual_goal_met("Packaging Changeover"))
	# G-151, G-152: a win names itself, the way on and the next step of the workshop.
	game.start_casual_factory("First Workshop")
	dialog_of(game).free()
	for index in 3: deliver(game.model,"Mounting brackets",0)
	game.open_casual_orders()
	await process_frame
	dialog=dialog_of(game)
	assert(dialog.find_child("UpgradeMachine",true,false).is_visible_in_tree(),"G-150: the upgrade the goal asks for is in sight.")
	assert(ticket(game).progress==3 and ticket(game).target==4)
	dialog.free()
	game.model.s.stations[0].equipment_level=2
	game.open_casual_orders()
	await process_frame
	dialog=dialog_of(game)
	assert(game.casual_goal_met("First Workshop") and ticket(game).state=="met")
	assert(dialog.find_child("Stars",true,false).text.begins_with("Goal met") and dialog.find_child("Stars",true,false).text.contains("My workshop, step 3 of 6"),dialog.find_child("Stars",true,false).text)
	# ACC-6252 (#1633): the same run with somebody worn out names them first, has no stars and is no win; the way on stays.
	dialog.free()
	assert(Stars.stars(game.model)>0)
	# Harm after the minute in which the goal was met takes no clean win back, also when the goal slips away again.
	var won=game.model.copy_model()
	won.tick()
	assert(won.HarmCheck.paid(won).is_empty() and won.state_problem()=="",won.state_problem())
	won.s.stations[0].equipment_level=1
	won.HarmCheck.note(won,0,"worn",-1,"",1)
	won.tick()
	won.s.stations[0].equipment_level=2
	assert(won.HarmCheck.paid(won).is_empty() and Stars.stars(won)>0,"a clean win stays clean")
	won.s.goal_met_at=-1
	assert(won.state_problem()!="","a damaged minute is refused")
	game.model.HarmCheck.note(game.model,0,"worn",-1,"",1)
	game.model.s.business.shift+=1 # a shop without an end: an earlier shift still counts
	game.open_casual_orders()
	await process_frame
	dialog=dialog_of(game)
	var harm: Label=dialog.find_child("Harm",true,false)
	assert(harm.is_visible_in_tree() and harm.text.contains(str(game.model.s.workers[0].name)) and harm.get_index()==0,harm.text)
	assert(Stars.stars(game.model)==0 and dialog.find_child("Stars",true,false).text.begins_with("Targets met, but not a win") and dialog.find_child("Stars",true,false).text.contains("No stars: somebody paid"),dialog.find_child("Stars",true,false).text)
	assert(dialog.size.y<=880,"The dialog fits a 900 pixel window: %s" % dialog.size)
	var onward: Button=dialog.find_child("NextChallenge",true,false)
	assert(onward.visible and onward.text=="Next challenge: Lean Start")
	onward.pressed.emit()
	for frame in 3: await process_frame
	assert(game.model.s.workplace.name.ends_with("Lean Start") and game.model.s.completed==0)
	await lean_start(game)

## G-153: the best paid offer of Lean Start takes the cash, so pressing Enter three times no longer wins it.
func lean_start(game) -> void:
	for press in 3:
		var dialog=dialog_of(game)
		var chosen: OptionButton=dialog.find_child("ContractPicker",true,false)
		var ready: bool=not dialog.get_ok_button().disabled
		if press==0:
			var cards: Array=dialog.find_child("OfferCards",true,false).get_children()
			assert(cards[0].is_visible_in_tree() and cards[0].text.contains("Material now: $0") and cards[2].disabled,"every offer says what it does to the cash")
			assert(ready and chosen.text.begins_with("Conveyor guard set") and cards.back().text.contains("Material now: $1,040. Cash left: $360."),cards.back().text)
		if press==2:
			assert(not ready,"the cash is gone: the third order needs material")
			dialog.free()
			break
		assert(ready)
		dialog.confirmed.emit()
		game.running=false
		if press==0: assert(game.model.s.jobs[0].payment_term==300 and game.model.s.cash==360 and game.model.validate_state())
		while game.model.s.completed<=press and game.model.s.minute<400: game.model.tick()
		await process_frame
		game.open_casual_orders()
		await process_frame
	assert(game.model.s.completed==2 and not game.casual_goal_met("Lean Start"))
	assert(not game.casual_mode.opportunity_board("Lean Start").any(func(offer): return offer.name=="Conveyor guard set"),"the big order is offered once")


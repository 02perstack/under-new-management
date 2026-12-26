extends "res://tests/test_case.gd"
const ScenarioIo=preload("res://game/sim/scenario_io.gd")

func run() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var source=FileAccess.get_file_as_string("res://Training/fabrication-shop.json")
	var data=JSON.parse_string(source)
	var invalid=data.duplicate(true)
	invalid.orders[0].operation_minutes=[6]
	assert(not game.start_workplace_case(JSON.stringify(invalid)).is_empty())
	var result: String=game.start_workplace_case(source)
	assert(result.is_empty(),result)
	assert(game.model.station_processing_time(game.model.s.stations[0],game.model.s.jobs[0])==6)
	assert(game.model.station_processing_time(game.model.s.stations[0],game.model.s.jobs[1])==12)
	for minute in range(game.Model.SHIFT_LENGTH):
		game.model.tick()
		assert(game.model.validate_state())
	assert(game.model.s.completed==3,str(game.model.s.jobs))
	print("PASS: three fabrication jobs shipped, per-operation times and route validation.")
	game.shell.open_title()
	var casual: Button=null
	game.shell.open_door("Play")
	for item in game.shell.menu_box.get_children():
		if item is Button and item.text.begins_with("Casual Factory"): casual=item
	assert(casual!=null)
	casual.pressed.emit()
	for item in game.shell.menu_box.get_children():
		if item is Button and item.text.begins_with("First Workshop"): item.pressed.emit()
	await process_frame
	var dialog=find_order_dialog(game)
	assert(dialog!=null)
	assert(game.read_slot(3).current.jobs.is_empty(),"A fresh shop can resume before its first order.")
	assert(dialog.find_child("ContractPicker",true,false).is_item_disabled(2),"Pump frame unlocks after a delivery.")
	var headline: Label=dialog.find_child("OrderHeadline",true,false)
	assert(headline.text.begins_with("Accept ") and headline.text.ends_with("?"),"The order dialog opens on its headline: "+headline.text)
	assert(dialog.find_child("OrderFacts",true,false).get_child_count()==3,"Three facts sit under the headline.")
	var more_body: Control=dialog.find_child("MoreDetailsBody",true,false)
	assert(not more_body.visible,"Picker and details stay behind More details until asked for.")
	for frame in 4: await process_frame
	assert(dialog.size.y<430,"The first order opens in a window as tall as its question: "+str(dialog.size))
	dialog.size.x=650 # headless opens it narrower than a window does
	dialog.find_child("MoreDetails",true,false).button_pressed=true
	for frame in 4: await process_frame
	assert(root.get_visible_rect().encloses(Rect2(dialog.position,dialog.size)),"#1346 the dialog stays on the screen with More details open: "+str(Rect2(dialog.position,dialog.size)))
	assert(more_body.visible,"More details shows the picker and details.")
	assert(shown_buttons(dialog)==["Accept order","More details","My workshop","Not now"] and dialog.find_child("NextJob",true,false).is_visible_in_tree(),"#1346 the owner book and the next unlock are under More details: "+str(shown_buttons(dialog)))
	dialog.find_child("MoreDetails",true,false).button_pressed=false
	assert(shown_buttons(dialog)==["Accept order","More details","Not now"] and not dialog.find_child("NextJob",true,false).is_visible_in_tree(),"#1346 the first order asks one question with two answers: "+str(shown_buttons(dialog)))
	assert(dialog.get_cancel_button().text=="Not now","The cancel button says Not now, not: "+dialog.get_cancel_button().text)
	assert("$" in headline.text and dialog.find_child("ContractPicker",true,false).get_item_text(0).get_slice("   /   ",0) in headline.text,"#1346 the headline names the order and its reward: "+headline.text)
	for down in [true,false]:
		var escape=InputEventKey.new()
		escape.keycode=KEY_ESCAPE
		escape.pressed=down
		Input.parse_input_event(escape)
		Input.flush_buffered_events()
		await process_frame
	await process_frame
	assert(find_order_dialog(game)==null,"#1346 Escape closes the order dialog.")
	assert(root.gui_get_focus_owner()==game.order_button and game.order_button.text=="Choose order","#1346 Escape returns focus to Choose order.")
	assert(game.order_button.is_visible_in_tree() and not game.order_button.disabled and game.play_button.text.begins_with("Run"),"#1346 Choose order is its own button beside Run: "+game.play_button.text)
	var order_place: Rect2=game.order_button.get_global_rect()
	var run_place: Rect2=game.play_button.get_global_rect()
	assert(not order_place.intersects(run_place) and not run_place.intersects(game.hud.speed_box.get_global_rect()),"#1346 the three controls do not overlap.")
	game.order_button.pressed.emit()
	await process_frame
	for down in [true,false]:
		var enter=InputEventKey.new()
		enter.keycode=KEY_ENTER
		enter.pressed=down
		Input.parse_input_event(enter)
		Input.flush_buffered_events()
		await process_frame
	await process_frame
	assert(game.running and game.model.s.jobs.size()==1,"#1346 Enter accepts the order.")
	assert(game.order_button.disabled and game.order_button.text=="Choose order" and game.order_button.get_global_rect()==order_place and game.play_button.get_global_rect()==run_place,"#1346 during the shift the button keeps its label and place, and waits for the open order.")
	assert(game.play_button.text=="Pause","Run says Pause during the shift: "+game.play_button.text)
	game.pause_for_minimised()
	assert(not game.running and game.status.text=="The shift paused because the window was minimised.","#1354 a minimised window pauses the shift and says why: "+game.status.text)
	var held_minute: int=game.model.s.minute
	for frame in 5: await process_frame
	assert(game.model.s.minute==held_minute,"#1354 no time passes while it is paused.")
	game.play_button.pressed.emit()
	assert(game.running,"#1354 Resume starts the clock again.")
	game.set_speed(8)
	var deadline=Time.get_ticks_msec()+20000
	while game.model.s.completed==0 and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(game.model.s.completed==1)
	assert(game.read_slot(3).current.casual_factory)
	dialog=find_order_dialog(game)
	assert(dialog!=null)
	assert("My workshop" in shown_buttons(dialog) and dialog.find_child("NextJob",true,false).is_visible_in_tree(),"#1346 later order dialogs keep the owner book and the unlock in view.")
	var picker: OptionButton=dialog.find_child("ContractPicker",true,false)
	assert(not picker.is_item_disabled(2),"Delivery unlocks the pump frame.")
	var upgrade=dialog.find_child("UpgradeMachine",true,false)
	upgrade.pressed.emit()
	assert(game.model.station_level(game.model.s.stations[0])==2)
	dialog.confirmed.emit()
	assert(game.model.s.jobs.size()==2)
	assert(game.tracked_order==1)
	await process_frame
	print("PASS: Casual entry, order, shipment, autosave, Mk 2 upgrade and next order.")
	game.running=false
	var model=game.model
	while model.s.minute<game.Model.SHIFT_LENGTH-1:
		model.tick()
	model.s.jobs.append(model.new_order(model.s.jobs.size(),0))
	var order_id: int=model.s.jobs.size()-1
	model.s.jobs[order_id].due=model.s.minute+100
	model.tick()
	assert(model.s.business.shift==2 and not model.shift_ended())
	game.save_game(0,"Casual shift boundary")
	game.load_game(0)
	assert(game.model.s.minute==game.Model.SHIFT_LENGTH and game.model.s.jobs[order_id].id==order_id)
	while game.model.s.jobs[order_id].finished<0 and game.model.s.minute<game.Model.SHIFT_LENGTH+150:
		game.model.tick()
	assert(game.model.s.jobs[order_id].finished>=game.Model.SHIFT_LENGTH)
	print("PASS: Casual shift rollover, open order save and resume, and delivery after the boundary.")
	var levels: Array=game.model.s.stations.map(func(station): return game.model.station_level(station))
	var delivered: int=game.model.s.completed
	game.model.s.completed=3
	for level in [1,2]:
		for station in game.model.s.stations: station.equipment_level=level
		game.open_casual_orders()
		dialog=find_order_dialog(game)
		assert(dialog.find_child("NextJob",true,false).text.contains("Goal left:")==(level==1),"Three deliveries say what is left of the goal until a machine is Mk 2.")
		dialog.free()
	game.model.s.completed=delivered
	for station in game.model.s.stations: station.equipment_level=levels[0]
	game.start_casual_factory("Lean Start")
	assert(game.model.s.cash==1400 and game.model.s.supply.stock[0]==2)
	assert(game.read_slot(3).current.workplace.name.ends_with("Lean Start"))
	find_order_dialog(game).queue_free()
	await process_frame
	game.start_casual_factory("Express Orders")
	assert(game.model.s.workplace.name.ends_with("Express Orders"))
	find_order_dialog(game).confirmed.emit()
	game.running=false
	assert(game.model.s.jobs[0].due==36)
	game.model.s.stations[0].broken=true
	game.model.s.supply.spares=0
	game.advance_casual_maintenance()
	assert(game.model.s.supply.spare_due>0)
	var repair_due: int=game.model.s.supply.spare_due
	while game.model.s.minute<=repair_due+game.Model.REPAIR_TIME:
		game.model.tick()
		game.advance_casual_maintenance()
	assert(not game.model.s.stations[0].broken)
	while game.model.s.completed==0 and game.model.s.minute<180:
		game.model.tick()
	assert(game.model.s.completed==1 and game.model.s.late==1)
	print("PASS: Lean Start autosave, Express promise, spare ordering, repair and recovery after a late delivery.")
	await process_frame
	game.start_casual_factory("Lean Start")
	find_order_dialog(game).queue_free()
	var scenario=ScenarioIo
	for index in range(12):
		var offer: Dictionary=data.orders[index%3].duplicate(true)
		offer.erase("package")
		offer.due=game.model.s.minute+100
		assert(scenario.add_order(game.model,offer,0,-1,offer.due).is_empty())
		if game.model.s.supply.stock[offer.material]<offer.units:
			game.model.buy_material(offer.material)
		var horizon: int=game.model.s.minute+200
		while game.model.s.completed<=index and game.model.s.minute<horizon:
			game.model.tick()
			game.advance_casual_maintenance()
		assert(game.model.s.completed==index+1 and game.model.validate_state())
	assert(game.model.s.cash>1400 and game.model.s.business.shift>1)
	assert(game.casual_mode.opportunity_board("Lean Start").size()>=5)
	assert(game.casual_mode.opportunity_board("Packaging Changeover").size()==3)
	var streak_model=game.model
	var sandbox=game.model.copy_model()
	game.model=sandbox
	for job in sandbox.s.jobs.slice(-3): job.due=job.finished
	assert(game.casual_mode.reliable_run())
	assert(game.casual_mode.opportunity_board("First Workshop").back().name=="Priority brackets")
	sandbox.s.jobs.back().due-=1
	assert(not game.casual_mode.reliable_run())
	assert(game.casual_mode.opportunity_board("First Workshop").size()==5)
	game.model=streak_model
	print("PASS: 12 mixed orders from Lean Start with stock purchasing and maintenance over %d shifts." % game.model.s.business.shift)
	await process_frame
	game.open_casual_orders()
	assert(game.casual_goal_met("Lean Start"))
	var standings=ConfigFile.new()
	assert(standings.load(game.shell.CASUAL_PROGRESS_PATH)==OK)
	assert(standings.get_value("best_minutes","Lean Start",0)==game.model.s.minute)
	game.shell.record_casual_result("Lean Start",game.model.s.minute+40)
	assert(standings.load(game.shell.CASUAL_PROGRESS_PATH)==OK)
	assert(standings.get_value("best_minutes","Lean Start",0)==game.model.s.minute)
	var replay: Button=find_order_dialog(game).find_child("ReplayChallenge",true,false)
	assert(replay.visible)
	replay.pressed.emit()
	await process_frame
	await process_frame
	assert(game.model.s.minute==0 and game.model.s.cash==1400 and game.model.s.jobs.is_empty())
	print("PASS: goal completion persists the fastest result and replay resets the same challenge.")
	find_order_dialog(game).queue_free()
	await process_frame
	game.start_casual_factory("Packaging Changeover")
	assert(game.model.s.workplace.name.ends_with("Packaging Changeover"))
	assert(game.model.s.stations[1].outages==[[34,59]])
	var packaging: Dictionary=game.casual_source("Packaging Changeover")
	for index in packaging.orders.size():
		var offer: Dictionary=packaging.orders[index].duplicate(true)
		offer.erase("package")
		offer.due=game.model.s.minute+game.casual_contract_minutes(offer)
		assert(scenario.add_order(game.model,offer,0,-1,offer.due).is_empty())
		while game.model.s.completed<=index and game.model.s.minute<offer.due+50:
			game.model.tick()
			game.advance_casual_maintenance()
		assert(game.model.s.completed==index+1)
	assert(game.casual_goal_met("Packaging Changeover"))
	print("PASS: packaging challenge delivered three distinct products on time through the scheduled outage.")
	quit()

## The captions of the buttons a player can see on the dialog, sorted; dropdowns are not counted.
func shown_buttons(dialog: ConfirmationDialog) -> Array:
	var texts: Array=[]
	for button in dialog.find_children("*","Button",true,false)+[dialog.get_ok_button(),dialog.get_cancel_button()]:
		if not button is OptionButton and button.name!="UpgradeMachine" and button.is_visible_in_tree() and button.text not in texts: texts.append(button.text)
	texts.sort()
	return texts

func find_order_dialog(game) -> ConfirmationDialog:
	for child in game.get_children():
		if child is ConfirmationDialog and child.title.begins_with("Casual Factory: ") and not child.is_queued_for_deletion(): return child
	return null

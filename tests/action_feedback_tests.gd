extends "res://tests/test_case.gd"
## ACC-2705 (#69): cancelling says so, a save names its scenario, an unsupported workspace offers a way on and alert toasts lead with the most urgent.

const L=preload("res://game/ui/localization.gd")
const Advice=preload("res://game/ui/refusal_advice.gd")

func press(game, code: Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=true
	game.floor_camera._unhandled_key_input(event)

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.enter_session()
	game.reset_shift(false)
	await process_frame
	var model=game.model
	var before: String=JSON.stringify(model.s)

	game.selected_station=0
	game.placement_tool.begin_move()
	assert(game.moving)
	game.set_status("Click to place")
	press(game,KEY_ESCAPE)
	assert(not game.moving)
	assert(game.status.text=="Move cancelled. The machine stays where it was.","Escape out of a move: "+game.status.text)
	game.selected_station=0
	game.placement_tool.begin_move()
	game.set_status("Click to place")
	game.cancel_tool()
	assert(game.status.text=="Move cancelled. The machine stays where it was.","Cancel move button: "+game.status.text)
	game.placement_tool.begin_build(0)
	game.set_status("Click to place")
	press(game,KEY_ESCAPE)
	assert(game.build_kind<0)
	assert(game.status.text=="Placement cancelled. Nothing more will be placed or charged.","Escape out of a placement: "+game.status.text)
	assert(JSON.stringify(game.model.s)==before,"cancelling changed the factory")
	# Shift keeps the machine in hand after a paid placement, so Escape must not say nothing was charged.
	game.placement_tool.begin_build(0)
	var cash: float=model.s.cash
	var placed: bool=false
	for y in range(model.site_height()):
		for x in range(model.site_width()):
			if not placed and model.place(0,Vector2i(x,y),-1,0,true).is_empty():
				placed=model.place(0,Vector2i(x,y)).begins_with("Layout updated")
	assert(placed and model.s.cash<cash and game.build_kind==0)
	press(game,KEY_ESCAPE)
	assert(game.status.text=="Placement cancelled. Nothing more will be placed or charged.","Escape after a paid placement: "+game.status.text)
	if game.build_mode: game.placement_tool.set_build_mode(false,false)
	game.set_status("untouched")
	game.cancel_tool()
	assert(game.status.text=="untouched","nothing in hand, nothing to announce")

	game.hud_panels.open_inventory()
	assert(game.status.text.contains("Purchasing is available in new business campaigns.") and game.status.text.contains("Main menu"),game.status.text)
	game.hud_panels.open_customer_bids()
	assert(game.status.text.contains("Customer bids are available in campaign businesses.") and game.status.text.contains("Main menu"),game.status.text)

	assert(game.save_game(0))
	assert(game.status.text.contains("Slot 1") and game.status.text.contains("First Shift"),"a save names its slot and scenario: "+game.status.text)

	# #69: each desk answers a refusal the same way: the blocker and a remedy in words that stay in sight,
	# with the sound off and motion reduced. A desk action that worked is no refusal.
	AudioServer.set_bus_mute(0,true)
	game.reduced_motion=true
	for form in Advice.NEXT:
		var filled: String=form.replace("%s","Bay").replace("%d","7")
		assert(Advice.add(filled)=="%s %s" % [filled,L.t(Advice.NEXT[form])],"its own remedy: "+Advice.add(filled))
	game.inventory_surface.shown_state=game.model.s.hash()
	game.inventory_surface.act("Only 2 of 5 BRKT@1 are free to reserve for Job 3.",func(): pass)
	assert(game.status.text=="Only 2 of 5 BRKT rev 1 are free to reserve for Order 03. Reorder it, or reserve a smaller quantity.",game.status.text)
	assert(game.workshop_audio.interface_log.back()=="refuse","a refusal on the stock desk sounds like one: "+str(game.workshop_audio.interface_log))
	for window in [Vector2i(1440,900),Vector2i(960,600),Vector2i(800,600)]:
		root.size=window
		game.show_report()
		for frame in range(6): await process_frame
		game.refuse("Load L-1 is not in staging.")
		for frame in range(2): await process_frame
		assert(game.report_panel.visible and game.session_panels.answering(),"the answer shows under an open desk at %s" % window)
	root.size=Vector2i(1440,900)
	game.report_panel.hide()
	game.freight_surface.shown_state=game.model.s.hash()
	game.freight_surface.act("Load L-1 is not in staging.",func(): pass)
	assert(game.status.text.ends_with("Move it to staging first."),game.status.text)
	game.model.s.cash+=1
	game.freight_surface.act("Load L-1 moved to staging.",func(): pass)
	assert(game.status.text=="Load L-1 moved to staging.",game.status.text)

	# #69: the previewed price is the charge, for a new machine and a move; a refusal charges nothing.
	const Site=preload("res://game/sim/site_placement.gd")
	game.reset_shift(false)
	model=game.model
	model.s.cash=20000
	for moved in [-1,0]:
		var cell:=Vector2i(-1,-1)
		for y in range(model.site_height()):
			for x in range(model.site_width()):
				if cell.x<0 and model.place(0,Vector2i(x,y),moved,0,true).is_empty() and (moved<0 or model.s.stations[0].cell!=[x,y]): cell=Vector2i(x,y)
		var shown: Dictionary=Site.machine_preview(model,0,cell,0,Vector2i.ONE,moved)
		var held: float=model.s.cash
		assert(model.place(0,cell,moved).begins_with("Layout updated"),"placed at %s" % cell)
		assert(is_equal_approx(held-model.s.cash,shown.cost),"preview %s, charged %s" % [shown.cost,held-model.s.cash])
		held=model.s.cash
		assert(not model.place(0,cell).begins_with("Layout updated") and model.s.cash==held,"a refused placement charges nothing")

	for refusal in ["Service is already scheduled for minute 40.","Load L-1 is still being packed until minute 40."]:
		assert(Advice.add(L.dynamic(refusal)).ends_with(" 08:40. Run the shift until then."),"a refusal that names a clock time keeps its remedy: "+Advice.add(L.dynamic(refusal)))
	L.select_locale("es")
	assert(Advice.add(L.dynamic("Load L-1 is still being packed until minute 40.")).ends_with(L.t("Run the shift until then.")) and Advice.add(L.dynamic("Load L-1 is not in staging.")).ends_with(L.t("Move it to staging first.")),"the remedy follows the Spanish reason")
	L.select_locale("en")
	AudioServer.set_bus_mute(0,false)

	# ACC-3250: an action the player cannot use says why, beside it, with a next step.
	game.reset_shift(false)
	game.model.s.cash=0
	game.focus_station(0)
	await process_frame
	game.refresh()
	var hint: Label=game.hud.card_hint
	assert(hint.visible and hint.text.contains("Upgrade: costs") and hint.text.contains("Wait for customer payments"),"short of cash: "+hint.text)
	assert(hint.text.contains("Maintain: this scenario has no maintenance.") and hint.text.contains("campaign"),"unsupported workspace: "+hint.text)
	game.model.s.cash=100000
	game.model.s.stations[0].broken=true
	game.refresh()
	assert(hint.text.contains("Upgrade: the machine is broken down. Repair it first."),"broken: "+hint.text)
	game.model.s.stations[0].broken=false
	game.refresh()
	assert(not hint.text.contains("Upgrade:"),"an upgrade on offer needs no reason: "+hint.text)
	game.hud_panels.open_people(0)
	for worker in game.model.s.workers: worker.skills=game.model.workplace_stages()
	game.hud_panels.refresh_people()
	var sheet: Label=game.session_panels.skills_line
	assert(sheet.is_visible_in_tree() and sheet.text.contains("Practice and cross-training: this person already has every skill this floor uses."),"the reason is on the sheet, not folded away: "+sheet.text)
	game.model.s.workers[0].departed=true
	game.hud_panels.refresh_people()
	assert(sheet.text.contains("this person has left") and not sheet.text.contains("Wait until"),"a departed worker never comes back: "+sheet.text)
	game.model.s.workers[0].erase("departed")
	var station: Dictionary=game.model.s.stations[0]
	station.busy=0
	game.focus_station(0)
	game.refresh()
	assert(hint.text.contains("Upgrade: the machine has a batch on it."),"reserved or interrupted work is not called working: "+hint.text)
	station.busy=-1
	station.fixture_ready=game.model.s.minute+12
	game.refresh()
	assert(hint.text.contains("Upgrade: new equipment is being commissioned until %s." % L.clock(int(station.fixture_ready))),"commissioning: "+hint.text)
	station.erase("fixture_ready")
	L.install()
	L.select_locale("es")
	game.focus_station(0)
	game.refresh()
	assert(hint.text.contains("Mantenimiento:") and not hint.text.contains("Maintain:"),"Spanish reason: "+hint.text)
	L.select_locale("en")
	var inbox=game.alert_inbox
	inbox.inbox.clear()
	for row in [["Delivery",1],["Stock",2],["Safety",3],["Delivery",4],["Equipment",5]]:
		inbox.inbox.append({"category":row[0],"index":row[1],"open":true,"toast":true})
	assert(inbox.toasts().map(func(entry): return entry.index)==[3,5,2,1,4],str(inbox.toasts()))

	for key in ["Placement cancelled. Nothing more will be placed or charged.","Move cancelled. The machine stays where it was.","√ Saved both timelines to %s at %s.","Open Menu, choose Main menu, then Play to start a campaign."]:
		assert(L.spanish_entry(key)!="","no Spanish for: "+key)
	print("PASS: action feedback")
	quit()

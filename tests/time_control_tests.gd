extends "res://tests/test_case.gd"
## #429: a new session never inherits a speed, the clock stops at the first important moment, later stops
## follow the player's choice, and the advance control names where it stops.
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	new_sessions_start_at_1x(game)
	first_moment_pauses_then_follows_choice(game)
	the_clock_stops_in_play(game)
	first_shift_waits_for_minute_71(game)
	an_advance_never_skips_a_hazard_or_deadline(game)
	a_new_shift_keeps_the_speed(game)
	an_overdue_order_stops_the_clock_only_by_choice(game)
	await the_first_breakdown_asks(game)
	game.queue_free()
	await process_frame
	check(checks>10,"every section ran")
	if failures.is_empty(): print("PASS: time controls (%d checks)" % checks)
	quit(0 if failures.is_empty() else 1)

func fast(game) -> void:
	game.speed_picker.select(game.speed_picker.get_item_index(60))
	game.set_speed(60)

## ACC-5013: the first breakdown of a campaign stops the clock even late in play, opens the machine and asks once whether
## later ones should stop it too.
func the_first_breakdown_asks(game) -> void:
	for answer in [false,true]:
		for key in ["breakdown_asked","critical"]: game.shell.settings.set_value("time",key,null) # erases it: nothing chosen yet
		game.shell.launch(1,false)
		await process_frame
		game.decision_seen=true
		break_down(game,1)
		check(not game.running and game.selected_station==1 and "Press Repair… on its card to order the spare part" in game.status.text,"the clock stops on the broken machine: "+game.status.text)
		check(not "Cause ·" in game.inspector.text and not "CONSTRAINT ·" in game.inspector.text,"its card names no other cause: "+game.inspector.text)
		var asks: Array=game.find_children("BreakdownQuestion","ConfirmationDialog",true,false)
		check(asks.size()==1 and asks[0].visible,"the first breakdown asks")
		if asks.size()!=1: return
		game.hud_panels.open_inventory()
		check(game.inventory_panel.find_child("SparePartButton",true,false).theme_type_variation=="AccentButton","the spare part is the orange button")
		game.model.buy_spare()
		game.hud_panels.refresh_inventory()
		check(game.inventory_panel.find_child("SparePartButton",true,false).theme_type_variation=="","until it is on order")
		game.inventory_panel.hide()
		if answer: asks[0].get_ok_button().pressed.emit()
		else: asks[0].get_cancel_button().pressed.emit()
		await process_frame
		await process_frame
		check(bool(game.shell.settings.get_value("time","critical",false))==answer,"the answer is the setting")
		game.running=true
		break_down(game,0)
		check(game.running!=answer and game.find_children("BreakdownQuestion","ConfirmationDialog",true,false).is_empty(),"the second breakdown follows the answer without asking")
	for key in ["breakdown_asked","critical"]: game.shell.settings.set_value("time",key,null) # erases it: nothing chosen yet
	for key in ["Your first breakdown","Yes, stop the clock","No, let it run","%s has broken down. Press Repair… on its card to order the spare part."]:
		check(L.spanish_entry(key)!="","no Spanish for: "+key)

## The machine fails in the next minute, as it does at the end of a batch.
func break_down(game, index: int) -> void:
	game.running=true
	var station: Dictionary=game.model.s.stations[index]
	station.service_left=0
	station.broken=false
	var before: Dictionary=game.alert_snapshot()
	station.wear=game.model.FAILURE_WEAR
	for frame in 400:
		if not game.running or game.alert_snapshot().faults>before.faults: return
		game._process(0.31)

func new_sessions_start_at_1x(game) -> void:
	for friday in [true,false]:
		fast(game)
		game.reset_shift(friday)
		check(game.speed==1 and game.speed_picker.get_selected_id()==1 and not game.running,"a new scenario starts paused at 1x")
	fast(game)
	game.restart()
	check(game.speed==1,"a restart starts at 1x")
	fast(game)
	game.restore_save_data({"current":game.model.s.duplicate(true)})
	check(game.speed==1 and not game.running,"a loaded save starts paused at 1x")

func first_moment_pauses_then_follows_choice(game) -> void:
	game.reset_shift(false)
	var before: Dictionary=game.alert_snapshot()
	check(game.pause_reason(before).is_empty(),"a quiet minute never pauses")
	for kind in [["late","deadlines"],["faults","critical"],["incidents","critical"],["orders","commitments"]]:
		var earlier: Dictionary=before.duplicate()
		earlier[kind[0]]-=1
		game.decision_seen=false
		if game.shell.settings.has_section_key("time",kind[1]): game.shell.settings.erase_section_key("time",kind[1])
		check(game.pause_reason(earlier)==game.PAUSE_MESSAGES[kind[1]],"the first %s pauses" % kind[0])
		check(game.pause_reason(earlier).is_empty(),"a later %s does not pause unless chosen" % kind[0])
		game.shell.settings.set_value("time",kind[1],true)
		check(game.pause_reason(earlier)==game.PAUSE_MESSAGES[kind[1]],"a chosen %s pauses every time" % kind[0])
		game.shell.settings.set_value("time",kind[1],false)
		game.decision_seen=false
		check(game.pause_reason(earlier).is_empty(),"a %s the player switched off never pauses, not even the first" % kind[0])
		game.shell.settings.erase_section_key("time",kind[1])

func the_clock_stops_in_play(game) -> void:
	game.reset_shift(true)
	fast(game)
	game.toggle_run()
	var frames: int=0
	while game.running and frames<2000:
		frames+=1
		game._process(0.1)
	var minute: int=game.model.s.minute
	check(not game.running and game.decision_seen and not game.session_ended(),"Friday Rush at 60x stops before the shift ends (minute %d)" % minute)
	var next_order: int=game.next_scheduled_order()
	if next_order>=0:
		game.refresh()
		check("(" in game.game_menu.get_popup().get_item_text(game.game_menu.get_popup().get_item_index(7)),"the advance control names its destination")

## #429 criterion 5 (owner map, 11 December 2026): an untouched First Shift holds all 8 orders and no decision until the
## first promise goes late at minute 71, where the clock stops; the waiting before it needs no skip control.
func first_shift_waits_for_minute_71(game) -> void:
	game.reset_shift(false)
	check(game.model.s.jobs.size()==8 and game.model.s.minute==0,"the First Shift opens with its 8 orders at minute 0")
	fast(game)
	game.toggle_run()
	var frames: int=0
	while game.running and frames<4000:
		frames+=1
		game._process(0.1)
	check(game.model.s.minute==71 and not game.running and int(game.model.s.late)==1,"the untouched First Shift first stops at minute 71, when its first promise goes late (minute %d)" % game.model.s.minute)
	# ACC-4983: it also names the order that came late.
	var why: String=game.status.text
	check(why==game.PAUSE_MESSAGES["deadlines"]+" Order 01 arrived 6m late.","the stop says why: "+why)

	var hud=game.hud
	hud.sync_notice(0)
	hud.sync_notice(hud.NOTICE_MS+1)
	check(game.status.modulate.a==1.0 and hud.status_box.modulate.a==1.0,"the pause explanation lasts beyond an ordinary notice")
	game.people_panel.show()
	hud.sync_notice(10000)
	check(game.status.modulate.a==(0.0 if game.session_panels.answering() or hud.status_box.get_global_rect().intersects(game.people_panel.get_global_rect()) else 1.0),"the notice stays clear of the crew panel, and in sight beside it")
	game.people_panel.hide()
	game.reduced_motion=true
	hud.sync_notice(20000)
	check(game.status.modulate.a==1.0,"the reason returns after closing a panel, even with reduced motion")
	game.set_speed(12)
	hud.sync_notice(21000)
	check("12" in game.status.text and game.status.modulate.a==1.0,"a temporary notice still shows during a pause: "+game.status.text)
	hud.sync_notice(30000)
	check(game.status.text==why and game.status.modulate.a==1.0,"the reason returns after the temporary notice")
	game.toggle_run()
	hud.sync_notice(30001)
	check(game.running and game.status.text!=why,"resuming clears the pause explanation")
	game.reduced_motion=false

## ACC-2800: a skip is for waiting that holds no decision, so a hold or a late delivery ends it whatever the settings say.
func advance_with_outage_at(game, minute: int) -> void:
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/revised-eta.json")).is_empty(),"the case with a rush order at minute 32 opens")
	game.decision_seen=true
	for kind in ["commitments","deadlines","critical"]: game.shell.settings.set_value("time",kind,false)
	game.model.s.stations[2].outages=[[minute,minute+30]]
	game.toggle_run()
	game.advance_until=32 # what advance_to_scheduled_order sets once no released work is open
	var frames: int=0
	while game.running and frames<2000:
		frames+=1
		game._process(0.1)

func an_advance_never_skips_a_hazard_or_deadline(game) -> void:
	advance_with_outage_at(game,10)
	check(game.model.s.minute==10 and not game.running and game.advance_until<0,"an advance stops at the minute a machine stops (minute %d)" % game.model.s.minute)
	check("machine" in game.status.text,"the stop names the machine stop: "+game.status.text)
	advance_with_outage_at(game,32)
	check(game.model.s.minute==32 and "Scheduled order received" in game.status.text and "machine" in game.status.text,"an order and a machine stop in the same minute are both named: "+game.status.text)
	# One stop ends in the minute another begins, so the number of stopped machines never changes.
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/revised-eta.json")).is_empty(),"the case opens again")
	game.decision_seen=true
	game.model.s.stations[2].outages=[[0,10]]
	game.model.s.stations[1].outages=[[10,40]]
	game.toggle_run()
	game.advance_until=32
	var frames: int=0
	while game.running and frames<2000:
		frames+=1
		game._process(0.1)
	check(game.model.s.minute==10 and "machine" in game.status.text,"a stop that begins as another ends still ends the advance (minute %d)" % game.model.s.minute)
	game.reset_shift(true)
	game.decision_seen=true
	var before: Dictionary=game.alert_snapshot()
	before.late-=1
	check(game.pause_reason(before).is_empty(),"in ordinary running a later late delivery follows the setting")
	game.advance_until=999
	check(game.pause_reason(before)==game.PAUSE_MESSAGES["deadlines"],"during an advance a late delivery always stops the clock")
	game.advance_until=-1
	before=game.alert_snapshot()
	game.model.s.quality_hold=true
	game.decision_seen=false
	game.shell.settings.erase_section_key("time","critical")
	check("quality hold" in game.pause_reason(before),"a quality hold is a critical event")

## ACC-2801, G-039: the next business shift waits for Run, at the speed the player chose.
func a_new_shift_keeps_the_speed(game) -> void:
	game.reset_shift(false)
	game.model.start_business(0)
	while not game.model.shift_ended(): game.model.tick()
	set_cash(game.model,5000)
	fast(game)
	game.business_action("next_business_shift")
	check(int(game.model.s.business.shift)==2 and game.speed==60 and game.speed_picker.get_selected_id()==60 and not game.running,"the next shift starts paused, at the speed of the last one")

## ACC-2805 (owner decision C, 17 December 2026): an overdue, undelivered order stops the clock only if the player turns it on.
func run_until_it_stops(game) -> void:
	game.toggle_run()
	var frames: int=0
	while game.running and frames<4000:
		frames+=1
		game._process(0.1)

func setting_button(game) -> Button:
	game.shell.open_display_settings()
	for button in game.shell.find_children("*","Button",true,false):
		if not button.is_queued_for_deletion() and button.text.begins_with("An order is overdue and not delivered"): return button
	return null

func an_overdue_order_stops_the_clock_only_by_choice(game) -> void:
	for kind in ["commitments","deadlines","critical"]: game.shell.settings.set_value("time",kind,false)
	check(not game.shell.settings.has_section_key("time","overdue"),"nobody has chosen the overdue stop yet")
	var button: Button=setting_button(game)
	check(button!=null and button.text.ends_with("First one in a challenge"),"Settings offers the overdue stop, and says what happens until the player chooses")
	if button==null: return
	game.shell.visible=false
	game.reset_shift(false)
	game.decision_seen=true
	game.model.set_due_dates([20])
	game.model.s.minute=20
	var before: Dictionary=game.alert_snapshot()
	game.model.s.minute=21
	check(game.pause_reason(before).is_empty(),"while it is off, an order passing its promise does not stop the clock")
	game.model.start_business(0)
	game.model.s.minute=int(game.model.s.jobs[0].due)
	before=game.alert_snapshot()
	game.model.s.minute+=1
	check(game.pause_reason(before).is_empty(),"while it is off, a campaign run is unaffected")
	setting_button(game).pressed.emit()
	var saved:=ConfigFile.new()
	check(saved.load(game.shell.SETTINGS_PATH)==OK and saved.get_value("time","overdue",false)==true,"turning it on is saved")
	check(setting_button(game).text.ends_with("On"),"the screen shows it is on")
	game.shell.visible=false
	game.reset_shift(false)
	game.decision_seen=true
	game.model.set_due_dates([20,40])
	run_until_it_stops(game)
	check(game.model.s.minute==21 and not game.running,"with it on, the clock stops the minute after the promise (minute %d)" % game.model.s.minute)
	check(game.status.text=="Paused: order 01 is past its promised time and has not been delivered.","the stop names the order: "+game.status.text)
	run_until_it_stops(game)
	check(game.model.s.minute==41 and "02" in game.status.text,"Run goes on, and the next overdue order stops it once more (minute %d)" % game.model.s.minute)
	game.reset_shift(false)
	game.model.set_due_dates([20])
	before=game.alert_snapshot()
	game.model.s.minute=21
	game.model.s.jobs[0].status="Delivered"
	check(game.pause_reason(before).is_empty(),"a delivered order is not overdue")
	game.model.s.jobs[0].status="Scheduled"
	check(game.pause_reason(before).is_empty(),"nor is one no customer has placed yet")
	# A shift goal changes in the same minute as order 03 goes overdue, and its message must not replace the reason.
	game.reset_shift(false)
	game.decision_seen=true
	for stop in 8:
		if game.model.s.minute>=110: break
		run_until_it_stops(game)
	check(game.model.s.minute==110 and "Paused: order 03 is past its promised time" in game.status.text,"a shift-goal message does not replace the overdue reason (minute %d): %s" % [game.model.s.minute,game.status.text])
	game.reset_shift(false)
	game.decision_seen=true
	game.model.set_due_dates([20,20])
	before=game.alert_snapshot()
	game.model.s.minute=21
	check(game.pause_reason(before)=="Paused: orders 01, 02 are past their promised time and have not been delivered.","orders promised for the same minute are all named: "+game.pause_reason(before))
	game.model.set_due_dates([20,90])
	game.shell.settings.erase_section_key("time","deadlines")
	game.model.s.minute=20
	before=game.alert_snapshot()
	game.model.s.minute=21
	game.model.s.late=int(game.model.s.late)+1
	game.decision_seen=false
	check(game.pause_reason(before)==game.PAUSE_MESSAGES["deadlines"]+" Paused: order 01 is past its promised time and has not been delivered.","another stop in the same minute does not hide the overdue order: "+game.pause_reason(before))
	game.shell.settings.erase_section_key("time","overdue")
	game.shell.store_settings()

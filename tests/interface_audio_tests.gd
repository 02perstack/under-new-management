extends "res://tests/test_case.gd"
## Interface sounds and the scripted score journey in the real game (main.tscn), headless.
##
## ACC-970 #226  buttons, panels, confirmations and refusals each ask for their own cue, one per action.
## ACC-971 #226  every interface cue plays on the UI bus, which the UI volume setting controls.
## ACC-972 #74   the score has planning and success states.
## ACC-973 #74   a scripted session records the transitions menu, planning, running, risk, success.
## ACC-990 #60   each dispatch, delivery, collection and at-risk order starts its effect and cue once; a loaded shift replays none.
## ACC-991 #60   an on-time delivery is stamped ON TIME, also in Casual Factory; reduced motion holds then hides.
## ACC-992 #69   a save shows a tick and its time only after the write succeeds.
## Limitation: headless runs prove which cue and score state are asked for, not how they sound.

const WorkshopAudio=preload("res://game/audio/workshop_audio.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")

var game

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

## Clears the log and lets the per-cue spacing and the click quiet time pass.
func fresh() -> void:
	await settle()
	OS.delay_msec(220)
	game.workshop_audio.interface_log.clear()

func heard(expected: Array, label: String) -> void:
	await settle()
	check(game.workshop_audio.interface_log==expected,"%s sounds %s, heard %s" % [label,str(expected),str(game.workshop_audio.interface_log)])

func button_named(parent: Node, text: String) -> Button:
	for button in parent.find_children("*","Button",true,false):
		if button.text==text: return button
	return null

func run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	if game.shell.is_open(): game.shell.enter_session()
	await interface_sounds()
	await score_journey()
	await order_events()
	await save_tick()
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: interface sounds and score journey, %d checks." % checks)
		quit(0)
	else:
		quit(1)

func interface_sounds() -> void:
	await fresh()
	game.floor_cursor_button.pressed.emit()
	await heard(["ui"],"a floor button")
	game.floor_camera.set_keyboard_floor(false,false)
	game.shell.open_pause()
	await fresh()
	button_named(game.shell.menu_box,"Resume").pressed.emit()
	await heard(["ui"],"a menu button")
	await fresh()
	game.crew_toggle.pressed.emit()
	await heard(["panel"],"a button that opens a panel")
	game.people_panel.hide()
	await fresh()
	var done: Array=[false]
	game.shell.show()
	game.shell.confirm_discard("Restart?",func(): done[0]=true)
	await heard(["panel"],"a confirmation dialog opening")
	await fresh()
	var dialog: ConfirmationDialog=game.shell.find_children("*","ConfirmationDialog",true,false).back()
	dialog.get_ok_button().pressed.emit()
	await heard(["confirm"],"confirming")
	check(done[0],"the confirmed action ran")
	game.shell.hide()
	await fresh()
	var off=Button.new()
	off.disabled=true
	game.ui.add_child(off)
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	off.gui_input.emit(click)
	await heard(["refuse"],"a disabled button")
	off.queue_free()
	await fresh()
	game.report_action(game.model.buy_spare) # the sample shift has no supply desk
	await heard(["refuse"],"a refused purchase")
	await fresh()
	game.load_game(2)
	await heard(["refuse"],"loading an empty slot")
	for cue in ["ui","panel","confirm","refuse"]:
		check(WorkshopAudio.cue_bus(cue)=="UI","%s plays on the UI bus" % cue)
	game.shell.settings.set_value("audio","ui",0)
	game.shell.apply_audio_settings()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("UI")),"UI volume zero silences the interface cues")
	game.shell.settings.set_value("audio","ui",45)
	game.shell.apply_audio_settings()

func kinds(found: Array) -> Array:
	return found.map(func(event): return event.kind)

func order_events() -> void:
	game.start_casual_factory()
	await settle()
	for dialog in game.find_children("*","ConfirmationDialog",true,false): dialog.queue_free()
	await settle()
	game.running=false
	var model=game.model
	var signals=game.floor_signals
	var offer: Dictionary=game.casual_source("First Workshop").orders[0].duplicate(true)
	offer.erase("package")
	offer.due=model.s.minute+100
	offer.price=900
	offer.payment_term=30
	check(ScenarioIo.add_order(model,offer,0,-1,offer.due)=="","the casual order is accepted")
	var job: Dictionary=model.s.jobs.back()
	job.payment_term=30
	signals.now_ms=1000
	signals.watch()
	job.merge({"status":"In transit","delivery_due":int(model.s.minute)+int(model.TRANSIT_TIME)},true)
	check(signals.watch().is_empty() and game.floor_painter.yard_trucks(model,float(model.s.minute)).all(func(truck): return truck.at.x>=model.site_width()-1),"no lorry is drawn over the floor; the yard keeps its own outside (G-047)")
	game.workshop_audio.cue_times.erase("cash")
	var alerts: Dictionary=game.alert_snapshot()
	model.s.minute+=5
	model.deliver_order(job)
	check(kinds(signals.watch())==["delivered"],"delivery is told, and no cash yet")
	check(game.voice_alerts(alerts).has("delivery"),"delivery has its cue")
	check(signals.notice==null or not signals.notice.visible,"an on-time delivery on credit has its caption and door stamp, not a third line")
	check(game.hud.caption_rows.any(func(row): return row.cue=="delivery"),"the delivery is captioned")
	check(signals.floor_news().any(func(item): return item.text=="ON TIME · #%02d" % (int(job.id)+1)),"the door stamp names the order: "+str(signals.floor_news()))
	check(signals.effects.back().on_time,"the delivery is on time")
	check(signals.watch().is_empty(),"a second look repeats nothing")
	game.casual_mode.open_casual_orders()
	await settle()
	var stamp: Label=game.find_children("OnTimeStamp","Label",true,false).back()
	check(stamp.visible,"Casual Factory stamps the delivery ON TIME")
	game.refresh_orders()
	check(game.find_children("*","Button",true,false).any(func(b): return b.text.contains("ON TIME")),"the order book stamps it too")
	for dialog in game.find_children("*","ConfirmationDialog",true,false): dialog.queue_free()
	model.s.minute=job.payment_due
	model.advance_logistics()
	signals.orders_dirty=true
	check(kinds(signals.watch_frame())==["paid"],"collection is told once")
	check(signals.floor_news().any(func(item): return item.text=="+$900 · #%02d" % (int(job.id)+1)) and (signals.notice==null or not signals.notice.visible),"the payment is told at the door, not across the people on the floor (G-034): "+str(signals.floor_news()))
	check(game.workshop_audio.cue_times.has("cash") and WorkshopAudio.cue_bus("cash")=="Alerts","collection has its cue on the Alerts volume")
	check(signals.watch_frame().is_empty() and not signals.orders_dirty,"cash is not repeated on idle frames")
	var late: Dictionary=offer.duplicate(true)
	late.due=model.s.minute+1
	check(ScenarioIo.add_order(model,late,0,-1,late.due)=="","a tight order is accepted")
	model.s.jobs.back().status="Backlog"
	model.s.minute+=1
	check(kinds(signals.watch())==["risk"],"an order that cannot make its promise is flagged")
	model.s.minute+=1
	check(signals.watch().is_empty(),"the risk is flagged once")
	# Without credit too: two places, and the stamp names the cash the third line used to name.
	signals.effects=[]
	signals.told={}
	var terms: Dictionary=model.s.finance
	model.s.erase("finance")
	signals.watch()
	model.s.finance=terms
	var stamped: Array=signals.floor_news().filter(func(item): return item.kind=="delivered")
	check(stamped.size()==1 and stamped[0].text.begins_with("ON TIME") and stamped[0].text.contains(" · +$"),"the door stamp names order and cash: "+str(stamped))
	signals.effects=signals.effects.filter(func(item): return item.kind=="delivered")
	signals.update_notice()
	check(signals.effects.size()>0 and (signals.notice==null or not signals.notice.visible),"no third line says it again")
	signals.effects=[]
	signals.told={}
	signals.watch()
	game.reduced_motion=true
	var event: Dictionary=signals.effects.back()
	signals.now_ms=int(event.since)+2900
	check(signals.news_alpha(event)==1.0,"reduced motion holds without fading")
	signals.now_ms=int(event.since)+3000
	check(signals.news_alpha(event)==0.0,"then hides")
	signals.watch()
	check(signals.effects.is_empty() and (signals.notice==null or not signals.notice.visible),"the effects clear")
	game.reduced_motion=false
	model.s=model.s.duplicate(true)
	check(signals.watch().is_empty(),"a reloaded shift replays nothing")
	signals.now_ms=-1
	await fresh()
	game.set_floor_drawer("orders")
	await heard(["panel"],"opening a drawer")
	game.set_floor_drawer("")

func save_tick() -> void:
	game.save_game(1)
	var text: String=game.status.text
	check(text.begins_with("√") and RegEx.create_from_string(" at \\d\\d:\\d\\d\\.$").search(text)!=null,"a good save shows a tick and the time: "+text)
	check(game.status.get_theme_font("font").has_char(0x221A),"the status font draws the tick")
	var pending: String=game.slot_paths(1)[2]
	DirAccess.make_dir_absolute(pending)
	game.save_game(1)
	check(game.status.text.begins_with("Save failed") and not game.status.text.contains("√"),"a failed save shows no tick: "+game.status.text)
	DirAccess.remove_absolute(pending)

func score_journey() -> void:
	var audio=game.workshop_audio
	game.reset_shift(false)
	audio.music_log.clear()
	audio.music_context=""
	game.shell.open_title()
	await settle()
	game.shell.enter_session()
	await settle()
	game.toggle_run()
	await settle()
	game.model.s.quality_hold=true
	await settle()
	game.running=false
	game.model.s.quality_hold=false
	for job in game.model.s.jobs:
		job.status="Delivered"
		job.finished=job.due
	game.model.s.completed=game.model.s.jobs.size()
	game.ghost=null
	check(game.session_ended() and game.shift_succeeded(),"the scripted shift ends with every order on time")
	await settle()
	var journey: Array=audio.music_log.map(func(entry): return entry.context)
	print("SCORE JOURNEY ",journey)
	check(journey==["menu","planning","busy","pressure","success"],"menu, planning, running, risk, success: "+str(journey))
	game.model.s.jobs[0].finished=game.model.s.jobs[0].due+1
	await settle()
	check(audio.music_context=="results","a shift with a late order ends on the results music")
	for context in ["planning","success"]:
		var layer: Dictionary=WorkshopAudio.LAYERS[context]
		check(WorkshopAudio.LAYERS.keys().filter(func(other): return WorkshopAudio.LAYERS[other]==layer).size()==1,"%s is its own score state" % context)

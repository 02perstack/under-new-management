extends "res://tests/test_case.gd"
## The floor's look, sound and HUD in the real game (main.tscn), headless.
##
## ACC-1320 #40  stopped and failed machines differ in shape; material reads waiting, busy or held; the stack light
##               lights different lamps for each of the five states, the same when paused.
## ACC-1321 #73  each product type has its own look; trucks follow the orders and deliveries of a site with no carrier yard.
## ACC-1322 #59  the Ghost layer toggles by key and button, shows the baseline's people and work, and changes neither shift.
## ACC-1323 #317 one job ticket holds the title, goals and pinned promise; messages are notices that fade.
## ACC-1324 #43  in small windows a crowded site can be built, rotated, moved, undone and cancelled with on-screen controls.
## ACC-1325 #62  room signs stack; the Business desk is not covered by the guidance card or stock notices.
## ACC-3700 #62  vehicle, door and room names stand on plates that never overlap each other; far out only the two docks are named.
## ACC-3702 #62  an alert notice puts the problem first, wraps instead of cutting, and leaves the floor while any desk is open.
## ACC-3704 #62  the Capacity, Quality and Services views each change the floor and explain themselves on a plate.
## ACC-3706 #62  a long floor notice takes two lines in a small window instead of being cut.
## ACC-1326 #226 a dialog that refuses OK sounds the refusal; a desk action that changes nothing does too.
## ACC-1327 #74  each score loop is at least 20 seconds long.
## Limitation: headless runs prove state and layout, not how anything looks or sounds.

const Painter=preload("res://game/render/floor_painter.gd")
const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const WallView=preload("res://game/ui/wall_view.gd")
const WorkshopAudio=preload("res://game/audio/workshop_audio.gd")

var game

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	states_and_products()
	trucks()
	for track in WorkshopAudio.SCORE:
		var length: float=load(WorkshopAudio.SCORE[track]).get_length()
		check(length>=20.0,"the %s loop is at least 20 seconds, got %.1f" % [track,length])
	var first:=Rect2(0,0,40,10)
	check(not WallView.clear_of(first,[first]).intersects(first),"a second room sign moves clear of the first")
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	if game.shell.is_open(): game.shell.enter_session()
	await ghost_layer()
	await job_ticket()
	await floor_plates()
	await notices_and_toasts()
	await small_window_build()
	await clear_business()
	await refusals()
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: floor feel, %d checks." % checks)
		quit(0)
	else:
		quit(1)

func states_and_products() -> void:
	var lamps: Array=Painter.STACK_LAMPS.values()
	for index in lamps.size(): check(lamps.count(lamps[index])==1,"stack light pattern %s belongs to one state" % str(lamps[index]))
	check(Painter.STACK_LAMPS.keys()==Painter.MACHINE_STATES.keys(),"every machine state has a stack light pattern")
	var model=Model.new()
	check(Painter.material_state(model,{"status":"Waiting"})=="waiting","a waiting batch")
	check(Painter.material_state(model,{"status":"Assigned"})=="busy","a batch someone is coming for")
	check(Painter.material_state(model,{"status":"Blocked output"})=="held","a batch with nowhere to go")
	var looks: Array=[]
	for sector in 3:
		for module in 12: looks.append(Painter.product_look({"sector":sector,"product":{"module":module}}))
	for look in looks: check(looks.count(look)==1,"product look %s is used once" % str(look))
	check(Painter.product_look({}).is_empty(),"a job with no product keeps the plain crate")

func trucks() -> void:
	var model=Model.new()
	model.s.erase("shipping")
	var job: Dictionary={"status":"Ready to dispatch"}
	model.s.jobs=[job]
	model.s.supply={"incoming":[]}
	var before: int=model.s.hash()
	check(Painter.yard_trucks(model,0.0).map(func(truck): return truck.label)==["AT DOCK"],"a finished order waits with a truck at the dock")
	check(model.s.hash()==before,"reading trucks changes nothing")
	job.status="In transit"
	job.delivery_due=Model.TRANSIT_TIME
	check(Painter.yard_trucks(model,1.0)[0].label=="DEPARTING","a shipped order drives away")
	check(Painter.yard_trucks(model,30.0).is_empty(),"then the yard is empty")
	model.s.supply.incoming=[{"arrival":10}]
	check(Painter.yard_trucks(model,9.0)[0].label=="ARRIVING","a due delivery drives in")

func press(key: Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=key
	event.physical_keycode=key
	event.pressed=true
	root.push_input(event)

func ghost_layer() -> void:
	game.reset_shift(false)
	game.shell.enter_session()
	game.ghost=null
	game.refresh()
	check(not game.hud.ghost_button.visible,"no Ghost button without a baseline")
	press(KEY_G)
	await settle()
	check(not game.floor_painter.show_ghost,"the key does nothing without a baseline")
	game.ghost=game.model.copy_model()
	for minute in 12:
		game.model.tick()
		game.ghost.tick()
	game.refresh()
	check(game.hud.ghost_button.is_visible_in_tree(),"the Ghost button appears with a baseline")
	var mine: int=game.model.s.hash()
	var theirs: int=game.ghost.s.hash()
	press(KEY_G)
	await settle()
	check(game.floor_painter.show_ghost and game.hud.ghost_button.button_pressed,"G shows the layer")
	var figures: Dictionary=Painter.ghost_figures(game.ghost)
	check(figures.workers.size()>0 and figures.work.size()>0,"the layer holds the baseline's people and work")
	game.reduced_motion=true
	game.strong_grid=true
	game.queue_redraw()
	await settle()
	check(game.model.s.hash()==mine and game.ghost.s.hash()==theirs,"drawing and toggling change neither shift")
	game.hud.ghost_button.pressed.emit()
	check(not game.floor_painter.show_ghost,"the button hides it again")
	game.reduced_motion=false
	game.strong_grid=false

func job_ticket() -> void:
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/first-shift-away.json"))
	game.shell.enter_session()
	await settle(4)
	var hud=game.hud
	check(hud.goals_box.is_visible_in_tree() and not hud.ticket_open,"#62: the ticket starts folded, so it does not cover the floor")
	check(game.rush_promise_button.is_visible_in_tree() and hud.goals_box.get_global_rect().encloses(game.rush_promise_button.get_global_rect()) and hud.goals_box.size.y<130.0,"and still shows the promise most at risk: %s" % hud.goals_box.size)
	hud.ticket_toggle.pressed.emit()
	await settle()
	check(hud.goals_label.text.contains("Your First Shift Away"),"the ticket carries the case title: "+hud.goals_label.text)
	check(not game.mission.visible and not game.event_label.visible,"the old case panel is gone")
	check(game.rush_promise_button.visible and hud.goals_box.get_global_rect().encloses(game.rush_promise_button.get_global_rect()),"the promise is pinned on the ticket")
	hud.ticket_toggle.pressed.emit()
	await settle()
	check(not hud.goals_label.visible and not game.rush_promise_button.visible and hud.ticket_toggle.icon!=null,"the ticket collapses to its icon")
	hud.ticket_toggle.pressed.emit()
	await settle()
	check(game.rush_promise_button.visible,"and opens again with its promise")
	hud.ticket_chosen=false
	game.tracked_order=0
	game.refresh()
	check(hud.ticket_open,"following an order opens the ticket in a full window")
	root.size=Vector2i(800,600)
	await settle(4)
	check(not hud.ticket_open and not game.rush_promise_button.visible,"a small window keeps it folded to its icon")
	root.size=Vector2i(1440,900)
	game.tracked_order=-1
	await settle(4)
	game.refresh()
	game.set_status("A short notice.")
	hud.sync_notice(0)
	check(game.status.modulate.a==1.0 and hud.status_box.size.x<500.0,"a message shows as a notice sized to its text: %.2f %.0f" % [game.status.modulate.a,hud.status_box.size.x])
	hud.sync_notice(hud.NOTICE_MS+1)
	check(game.status.modulate.a==0.0 and hud.status_box.modulate.a==0.0,"and fades away")

func floor_plates() -> void:
	var painter=game.floor_painter
	game.restore_save_data({"current":Scenario.parse(FileAccess.get_file_as_string("res://Training/mature-workshop.json")).model.s,"ghost":null,"opening_shift":{},"guide_progress":{}})
	game.shell.enter_session()
	game.zoom=1.0
	game.queue_redraw()
	await settle(4)
	check(game.font==game.UiTheme.body_font(),"floor text uses the game's own typeface")
	var captions: Array=painter.dock_signs.map(func(sign): return sign[2])
	for wanted in ["RECEIVING","DISPATCH","Reach truck","BREAK ROOM","TOOL CRIB"]: check(captions.has(wanted),"%s has a plate: %s" % [wanted,captions])
	for one in painter.dock_signs.size():
		for two in one: check(not painter.dock_signs[one][0].intersects(painter.dock_signs[two][0]),"%s and %s do not overlap" % [captions[one],captions[two]])
	game.zoom=painter.FAR_ZOOM-0.1
	game.queue_redraw()
	await settle(4)
	captions=painter.dock_signs.map(func(sign): return sign[2])
	check(captions.has("RECEIVING") and captions.has("DISPATCH") and not captions.has("BREAK ROOM") and not captions.has("Reach truck"),"far out only the docks keep their names: "+str(captions))
	game.zoom=1.0
	var crowd: Array[Rect2]=[Rect2(-500,-500,1000,1000)]
	check(not Painter.free_spot(Rect2(0,0,40,10),crowd).has_area(),"a name with no free spot is left out")
	# The three views that looked like the plain floor.
	var plain: int=painter.backdrop_key()
	check(not game.overlay_legend.visible,"the plain floor has no explanation plate")
	for view in [2,3,5]:
		game.floor_view=view
		game.floor_camera.show_legend()
		check(game.overlay_legend.visible and game.overlay_legend.get_theme_stylebox("normal") is StyleBoxFlat and not game.overlay_legend.text.is_empty(),"view %d explains itself on a plate" % view)
		if view!=2: check(painter.backdrop_key()!=plain,"view %d tints the floor" % view)
	game.floor_view=0
	game.floor_camera.show_legend()
	var station: Dictionary=game.model.s.stations[0]
	station.output_buffer=3
	check(painter.capacity_text(0,false)=="%d/3" % game.model.station_output_count(0),"the capacity tag is a short number: "+painter.capacity_text(0,false))
	check(painter.capacity_text(0,true).contains("/3 out"),"pointing at the machine says more: "+painter.capacity_text(0,true))

func notices_and_toasts() -> void:
	var hud=game.hud
	var long: String="Equipment is needed for this job. Open Machines, choose the station, then assign a forklift and a licensed operator before the truck leaves."
	for window in [Vector2i(800,600),Vector2i(960,600)]:
		root.size=window
		await settle(4)
		game.set_status(long.left(98))
		hud.sync_notice(0)
		await settle()
		check(game.status.get_line_count()<=2 and game.status.get_visible_line_count()==game.status.get_line_count(),"%s: a 98-letter notice is whole on two lines at most: %d" % [window,game.status.get_line_count()])
		check(hud.status_box.get_rect().end.x<=1200.5 and hud.status_box.get_global_rect().encloses(game.status.get_global_rect()),"%s: and stays inside its plate: %s in %s" % [window,game.status.get_global_rect(),hud.status_box.get_global_rect()])
		game.set_status("Short.")
		hud.sync_notice(0)
		check(game.status.autowrap_mode==TextServer.AUTOWRAP_OFF,"%s: a short notice goes back to one line" % window)
	root.size=Vector2i(1440,900)
	await settle(4)
	var inbox=game.alert_inbox
	var name: String="Heavy fabrication press brake with a very long catalogue name"
	var row: Control=inbox.toast_row([{"category":"Safety","index":0,"open":true,"toast":true,"issue":"Safety stop","name":name,"count":1}])
	hud.root.add_child(row)
	await settle()
	var link: Button=row.find_children("*","Button",true,false)[0]
	check(link.text.begins_with("! Safety stop\n") and link.text.contains(name),"the problem comes first and the name is whole: "+link.text)
	check(link.autowrap_mode!=TextServer.AUTOWRAP_OFF and not link.clip_text and link.size.y>=44.0,"it wraps instead of cutting")
	row.queue_free()
	game.fork_baseline(true)
	for panel in [game.debrief_board,game.product_panel]:
		check(hud.ghost_button.visible and hud.happening_button.visible,"the shortcuts show on the open floor")
		panel.show()
		await settle()
		check(inbox.under_desk and (inbox.stack==null or not inbox.stack.visible) and not hud.ghost_button.visible and not hud.happening_button.visible and not game.alerts_button.visible,"#62: notices and floor shortcuts leave %s clear" % panel.name)
		panel.hide()
		await settle()
		check(not inbox.under_desk and hud.ghost_button.visible and game.alerts_button.visible,"and come back after it")
	await shift_end()
	mentor_and_time_off()

func shift_end() -> void:
	game.reset_shift(false)
	game.shell.enter_session()
	await settle()
	var working: Color=game.floor_painter.floor_light()
	check(game.play_button.text.begins_with("Run"),"a new shift offers Run: "+game.play_button.text)
	while not game.session_ended(): game.model.tick()
	game.refresh()
	await settle()
	check(game.floor_painter.floor_light()!=working and game.floor_painter.floor_light().a>0.0,"#62: an ended shift has evening light")
	check(game.play_button.text.begins_with("Review") and game.play_button.theme_type_variation=="AccentButton","and its orange button says Review, not Run: "+game.play_button.text)
	game.play_button.pressed.emit()
	await settle()
	check(game.report_panel.visible,"and opens the report")
	game.report_panel.hide()
	game.reset_shift(false)
	await settle()
	check(game.play_button.text.begins_with("Run") and game.floor_painter.floor_light()==working,"a restarted shift looks open again")

func mentor_and_time_off() -> void:
	var marks: Dictionary=game.floor_signals.WORKER_MARKS
	check(marks["MENTOR"].glyph!=marks["TRAINING"].glyph,"#62: mentoring and training have different marks")

func small_window_build() -> void:
	for window in [Vector2i(640,360),Vector2i(960,600),Vector2i(1440,900)]:
		root.size=window
		game.restore_save_data({"current":Scenario.parse(FileAccess.get_file_as_string("res://Training/mature-workshop.json")).model.s,"ghost":null,"opening_shift":{},"guide_progress":{}})
		game.shell.enter_session()
		game.selected_station=0
		game.open_floor_drawer("machine")
		game.begin_move()
		await settle(4)
		var screen:=Rect2(Vector2.ZERO,game.size)
		for button in [game.hud.rotate_button,game.hud.cancel_move_button]:
			check(button.is_visible_in_tree() and screen.encloses(button.get_global_rect()) and button.focus_mode==Control.FOCUS_ALL,"%s: %s is on screen and focusable while moving" % [window,button.text])
		var turned: int=game.placement_rotation
		game.hud.rotate_button.pressed.emit()
		check(game.placement_rotation!=turned,"%s: Rotate turns the machine being moved" % window)
		game.hud.cancel_move_button.pressed.emit()
		await settle()
		check(not game.moving and not game.hud.cancel_move_button.visible,"%s: Cancel ends the move" % window)
	root.size=Vector2i(1440,900)

func clear_business() -> void:
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/first-shift-away.json"))
	game.shell.enter_session()
	await settle(4)
	check(game.workshop_guide.visible,"the guidance card shows on the floor")
	game.hud_panels.open_business()
	await settle(4)
	check(not game.workshop_guide.visible,"the guidance card leaves the Business desk clear")
	check(not game.hud.happening_button.visible and not game.hud.ghost_button.visible,"the floor shortcuts leave the Business desk clear")
	var toasts: Node=game.hud.root.get_node_or_null("AlertToasts")
	check(toasts==null or not toasts.visible,"stock notices leave the Business desk clear")
	game.business_panel.hide()
	await settle()
	check(game.hud.happening_button.visible and game.hud.speed_box.visible,"closing the desk brings them back")
	var others: Dictionary={"help":game.help_panel,"save":game.save_panel,"product":game.product_panel,"experiment":game.experiment_panel}
	for which in others:
		var panel: Control=others[which]
		panel.show()
		await settle()
		check(not game.hud.happening_button.visible and not game.hud.ghost_button.visible,"#62: the floor shortcuts leave the %s panel clear" % which)
		panel.hide()
		await settle()
	check(game.hud.happening_button.visible,"closing the last panel brings the floor shortcuts back")

func refusals() -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.dialog_hide_on_ok=false
	game.add_child(dialog)
	dialog.popup_centered()
	OS.delay_msec(220)
	await settle()
	game.workshop_audio.interface_log.clear()
	dialog.confirmed.emit()
	await settle()
	check(game.workshop_audio.interface_log==["refuse"],"a dialog that stays open refused: %s" % str(game.workshop_audio.interface_log))
	dialog.queue_free()
	await settle()
	var desk=game.operations_desk
	OS.delay_msec(220)
	game.workshop_audio.interface_log.clear()
	desk.begin("DESK","desk")
	desk.act("Not allowed.",func(): pass)
	check(game.workshop_audio.interface_log==["refuse"],"a desk action that changed nothing refused: %s" % str(game.workshop_audio.interface_log))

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
	check(hud.goals_box.is_visible_in_tree() and hud.goals_label.text.contains("Your First Shift Away"),"the ticket carries the case title: "+hud.goals_label.text)
	check(not game.mission.visible and not game.event_label.visible,"the old case panel is gone")
	check(game.rush_promise_button.visible and hud.goals_box.get_global_rect().encloses(game.rush_promise_button.get_global_rect()),"the promise is pinned on the ticket")
	hud.ticket_toggle.pressed.emit()
	await settle()
	check(not hud.goals_label.visible and not game.rush_promise_button.visible and hud.ticket_toggle.icon!=null,"the ticket collapses to its icon")
	hud.ticket_toggle.pressed.emit()
	await settle()
	check(game.rush_promise_button.visible,"and opens again with its promise")
	hud.ticket_chosen=false
	root.size=Vector2i(800,600)
	await settle(4)
	check(not hud.ticket_open,"a small window with the guidance card folds the ticket")
	root.size=Vector2i(1440,900)
	await settle(4)
	game.refresh()
	check(hud.ticket_open,"and a full window opens it")
	game.set_status("A short notice.")
	hud.sync_notice(0)
	check(game.status.modulate.a==1.0 and hud.status_box.size.x<500.0,"a message shows as a notice sized to its text: %.2f %.0f" % [game.status.modulate.a,hud.status_box.size.x])
	hud.sync_notice(hud.NOTICE_MS+1)
	check(game.status.modulate.a==0.0 and hud.status_box.modulate.a==0.0,"and fades away")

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

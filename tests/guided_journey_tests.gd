extends "res://tests/test_case.gd"
## ACC-1340 (#57): a fresh player reaches the guided shift's goal using only pushed mouse and key events.
## Only the clock is sped up. Limitation: injected events in a headless window, not a person at a real display.

const L=preload("res://game/ui/localization.gd")
const Investigation=preload("res://game/ui/investigation.gd")

var game

func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

func click(point: Vector2) -> void:
	var move=InputEventMouseMotion.new()
	move.position=point
	move.global_position=point
	root.push_input(move)
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=point
		event.global_position=point
		event.pressed=pressed
		root.push_input(event)
	await settle()

func press(control: Control, label: String) -> bool:
	var ok: bool=control!=null and control.is_visible_in_tree() and not (control is Button and control.disabled)
	check(ok,"the player can see and use "+label)
	if ok:
		var parent: Node=control.get_parent()
		while parent!=null and not parent is ScrollContainer: parent=parent.get_parent()
		if parent!=null:
			# A player would scroll to it.
			parent.ensure_control_visible(control)
			await settle()
		await click(control.get_global_rect().get_center())
	return ok

func key(code: Key) -> void:
	for pressed in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=pressed
		root.push_input(event)
	await settle()

func button(parent: Node, text: String) -> Button:
	for child in parent.find_children("*","Button",true,false):
		if child.is_visible_in_tree() and child.text.split("\n")[0].begins_with(text): return child
	return null

## #1218: the job ticket ticks exactly the steps the guide has passed, with no refresh from another action.
func ticket_agrees(when: String) -> void:
	var goals: Dictionary=preload("res://game/ui/job_ticket.gd").GUIDE_GOALS
	var ticked: Array=goals.keys().filter(func(at): return game.hud.goals_label.text.contains("[x] DONE · "+goals[at]))
	check(ticked==goals.keys().filter(func(at): return at<game.shell.guide_step),"the ticket agrees with the guide %s (%s ticked, step %d)" % [when,ticked,game.shell.guide_step])

func machine(name: String) -> Vector2:
	var foreman=game.foreman
	var index: int=foreman.station_index(name)
	return game.floor_camera.iso(Vector2(game.model.cell_vec(game.model.s.stations[index].cell)))+Vector2(0,-14)*game.zoom

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var shell=game.shell
	shell.open_title()
	await settle()
	await press(button(shell,"Learn"),"the Learn door")
	await press(button(shell,"Guided First Shift"),"Guided First Shift")
	check(shell.guide_step==0 and shell.guide_goal.text.contains("8 orders on time"),"the guide states its goal: "+shell.guide_goal.text)

	for control in [game.crew_toggle,game.orders_toggle,game.hud.happening_button,game.hud.ghost_button,game.optional_toolbar[0]]:
		check(not control.is_visible_in_tree(),"#432: later trade-offs wait for their step: "+str(control.name))
	check(not game.hud.goals_label.is_visible_in_tree() and not game.hud.next_goal.visible and game.hud.ticket_toggle.is_visible_in_tree(),"#432: the guide gives the step; the job ticket waits folded, one click away")
	check(shell.guide_text.text.begins_with("1 / 4") and shell.guide_goal.text.contains("\n"),"the card counts four steps and gives the score a line of its own: "+shell.guide_goal.text)
	# The lesson compares two layouts, so nothing runs until Assembly has moved (a busy Assembly could not move at all).
	await press(game.play_button,"Run before the move")
	check(not game.running and game.status.text.contains("Move Assembly first"),"Run waits for the move and says why: "+game.status.text)
	await click(machine("Cutting"))
	check(shell.guide_step==2 and game.ghost!=null and game.ghost.s.minute==0,"clicking Cutting leads straight to the move; the Ghost is already saved (step %d)" % shell.guide_step)
	ticket_agrees("after clicking Cutting")
	check(not game.hud.card_hint.is_visible_in_tree(),"#69/#432: the guide hides those actions, so the card does not explain them: "+game.hud.card_hint.text)
	await click(machine("Assembly"))
	var move: Button=null
	for found in game.find_children("*","Button",true,false):
		if found.is_visible_in_tree() and (found==game.station_relocate_button or found.accessibility_name.begins_with("Relocate") or found.get_meta("tool","")=="Move"): move=found
	await press(move,"Move")
	var tile: Vector2i=game.foreman.move_tile()
	await click(game.floor_camera.iso(Vector2(tile)))
	check(shell.guide_step==3,"moving Assembly completes step 3 (step %d)" % shell.guide_step)
	check(game.status.text.contains("Moved. Shorter walks should help.") and not game.status.text.contains("Ghost"),"G-021: the status line does not name the Ghost before the lesson explains it: "+game.status.text)

	ticket_agrees("after Move")
	game.speed_picker.select(game.speed_picker.get_item_index(12))
	game.speed_picker.item_selected.emit(game.speed_picker.selected)
	Engine.time_scale=20.0
	await press(game.play_button,"Run")
	check(game.running,"Run starts the shift")
	# #1216: the watch step holds 12x at 4x, and the run stops when the comparison is ready.
	var started: int=Time.get_ticks_msec()
	while game.running and shell.guide_step==3 and game.speed>4 and Time.get_ticks_msec()-started<5000: await process_frame
	check(game.speed==4,"the watch step runs at 4x (%dx)" % game.speed)
	while game.running and Time.get_ticks_msec()-started<60000: await process_frame
	check(shell.guide_step==4 and not game.running and not game.session_ended(),"the run stops for the compare step (step %d at minute %d)" % [shell.guide_step,game.model.s.minute])
	check(shell.guide_text.text.contains("That copy is called the Ghost."),"#432: the word Ghost is explained once the player has watched it run: "+shell.guide_text.text)
	var gain: int=shell.assembly_minute(game.ghost)-shell.assembly_minute(game.model)
	check(gain>0 and shell.guide_text.text.contains("left Assembly at %s. Without your move it would have left at %s. Your move saved %d minutes." % [game.model.clock_at(shell.assembly_minute(game.model)),game.model.clock_at(shell.assembly_minute(game.ghost)),gain]),"the card gives both times on the shift clock and the gain: "+shell.guide_text.text)
	shell.guide_step=5
	shell.update_guide()
	check(shell.extra_order_open() and shell.guide_take.is_visible_in_tree() and shell.guide_text.text.contains("one more Field enclosure by 12:25"),"G-024: the finished lesson offers one order to take or refuse: "+shell.guide_text.text)
	# The choice is real: the extra order can be kept, and it costs another promise; without it all eight are kept.
	for take in [true,false]:
		var plan=game.model.copy_model()
		if take: plan.WorkshopGuideState.answer_extra_order(plan,shell.EXTRA_ORDER,true)
		var called: Array=[]
		while not plan.shift_ended() and int(plan.s.minute)<480:
			if not take and plan.s.jobs[0].finished<0 and Investigation.at_risk(plan,plan.s.jobs[0],{}): called.append(int(plan.s.minute))
			plan.tick()
		check(plan.on_time()==8 and plan.s.late==int(take) and plan.s.jobs.back().finished<=plan.s.jobs.back().due,"G-024: extra order %s: %d kept, %d late" % [take,plan.on_time(),plan.s.late])
		check(called.is_empty(),"G-029: an order in good hands that arrives on time is never called at risk: "+str(called))
	shell.guide_step=4
	shell.update_guide()
	var opening_due: int=int(game.model.s.jobs[0].due)
	game.model.s.jobs[0].due=int(game.model.s.minute) # G-029: only an order that cannot make it is at risk, and here all of them can
	game.refresh()
	var late: Array=game.alert_inbox.inbox.filter(func(entry): return entry.open and entry.category=="Delivery")
	check(not late.is_empty(),"an order is at risk at the compare step")
	check(game.alert_inbox.toasts().all(func(entry): return entry.category!="Delivery") and (game.alert_inbox.stack==null or not game.alert_inbox.stack.is_visible_in_tree()),"#432: only the guide speaks; the risk waits in Alerts: "+str(game.alert_inbox.toasts()))
	game.model.s.jobs[0].due=opening_due
	# The comparison by keyboard: focus the button, then Enter.
	shell.guide_compare.grab_focus()
	await key(KEY_ENTER)
	check(game.report_panel.visible and shell.guide_step==5,"Compare the two results opens the report and completes the lesson (step %d)" % shell.guide_step)
	var told: String=game.session_panels.comparison.find_children("*","Label",true,false).filter(func(label): return label.is_visible_in_tree()).map(func(label): return label.text).reduce(func(a,b): return a+"\n"+b,"")
	check((told+game.report_text.text).contains("Your move saved %d minutes." % gain),"T-003: the report gives the gain first")
	await key(KEY_ESCAPE)
	ticket_agrees("after Compare")
	await press(shell.guide_refuse,"Say no")
	check(shell.lamp_open(),"#1714: then the box for the hut")
	await press(shell.guide_refuse,"Send it as it is")
	check(not shell.guide_take.visible and shell.guide_text.text.contains("Press Run to see how many orders"),"after the answer the card says what to press: "+shell.guide_text.text)
	game.speed_picker.select(game.speed_picker.get_item_index(60))
	game.speed_picker.item_selected.emit(game.speed_picker.selected)
	await press(game.play_button,"Run again")
	started=Time.get_ticks_msec()
	while game.running and game.model.s.completed<8 and Time.get_ticks_msec()-started<60000: await process_frame
	Engine.time_scale=1.0
	check(game.model.s.completed==8 and game.model.s.late==0,"the goal is reached: %d delivered, %d late at minute %d" % [game.model.s.completed,game.model.s.late,game.model.s.minute])
	await settle()
	check(shell.guide_text.text.contains("Did shorter travel improve delivery?"),"the ended shift asks for the conclusion: "+shell.guide_text.text)
	check(game.report_panel.visible,"the report opens by itself at the end")
	await key(KEY_ESCAPE)
	check(game.hud.goals_box.is_visible_in_tree() and not game.hud.ticket_open,"#432 #62: the job ticket is there once the guide is done, folded off the floor: box %s, open %s, desk %s, drawer %s" % [game.hud.goals_box.visible,game.hud.ticket_open,str(game.hud.dock_panels().filter(func(panel): return panel!=null and panel.visible).map(func(panel): return "%s %s" % [panel.name,game.report_text.text.left(120)])),game.active_drawer])
	# #1218: retry, then Continue on a shift that ended before the guide did.
	shell.start_guide()
	await settle()
	ticket_agrees("after Try another layout")
	game.speed_picker.select(game.speed_picker.get_item_index(60))
	game.speed_picker.item_selected.emit(game.speed_picker.selected)
	Engine.time_scale=20.0
	started=Time.get_ticks_msec()
	while not game.session_ended() and Time.get_ticks_msec()-started<120000:
		game.running=true
		await process_frame
	Engine.time_scale=1.0
	game.report_panel.hide()
	game.save_game(3)
	game.load_game(3)
	game.report_panel.hide()
	await settle()
	ticket_agrees("after Continue")
	check(shell.guide_text.text.begins_with("Shift over") and shell.guide_replay.visible,"a finished shift is not asked for step 1: "+shell.guide_text.text)
	check(not game.foreman.active(),"the foreman stops asking on a finished shift")
	# #432: closing the tutorial on a paused floor brings the held risk straight back.
	shell.start_guide()
	await settle()
	Engine.time_scale=20.0
	started=Time.get_ticks_msec()
	while not game.alert_inbox.inbox.any(func(entry): return entry.open and entry.category=="Delivery") and Time.get_ticks_msec()-started<60000:
		game.running=true
		await process_frame
	Engine.time_scale=1.0
	game.running=false
	await settle()
	var held: Callable=func(): return game.alert_inbox.stack!=null and game.alert_inbox.stack.is_visible_in_tree() and game.alert_inbox.stack.find_children("*","Button",true,false).any(func(found): return found.text.begins_with("! At risk\n#"))
	check(not held.call(),"#432: the risk is held while the guide runs")
	await press(button(shell.guide_card,"Close tutorial"),"Close tutorial")
	check(held.call(),"#432: the held risk pops up when the tutorial is closed")
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: guided journey %d checks: title to eight on-time orders by mouse and keyboard." % checks)
		quit(0)
	else:
		print("FAIL: %d of %d guided journey checks failed." % [failures.size(),checks])
		quit(1)

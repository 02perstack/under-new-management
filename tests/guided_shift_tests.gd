extends "res://tests/test_case.gd"

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.start_guide()
	game.selected_station=1
	await process_frame
	assert(game.shell.guide_step==2 and game.ghost!=null,"G-021: the Ghost is saved without a step of its own")
	game.toggle_run()
	assert(not game.running,"the clock waits for the move")

	game.model.s.stations[1].worked+=1
	await process_frame
	assert(game.shell.guide_step==2,"Machine activity is not a layout edit")
	assert(game.model.place(1,Vector2i(4,3),1).begins_with("Layout updated"))
	await process_frame
	assert(game.shell.guide_step==3)

	assert(game.model.undo_layout()=="Layout change undone.")
	await process_frame
	assert(game.shell.guide_step==2,"Undo invalidates the layout comparison")
	for minute in range(30):
		game.model.tick()
		game.ghost.tick()
	var installed: String=game.model.place(1,Vector2i(10,4))
	assert(installed.begins_with("Layout updated"),installed)
	await process_frame
	assert(game.shell.guide_step==3,"Elapsed time before the change cannot count")
	for minute in range(5):
		game.model.tick()
		game.ghost.tick()
	await process_frame
	assert(game.shell.guide_step==3,"An edit alone cannot complete the comparison")
	while game.model.s.minute<120 and game.shell.guide_step==3:
		game.model.tick()
		game.ghost.tick()
		await process_frame
	assert(game.shell.guide_step==4)
	assert(game.model.s.jobs[0].stage>=2 and game.ghost.s.jobs[0].stage>=2)

	game.inspect_order(0)
	await process_frame
	assert(game.shell.guide_step==4,"Order history is not a Ghost comparison")
	game.show_report()
	assert(game.shell.guide_step==5,"the report completes the guided comparison")
	assert(game.hud.shift_complete_message().contains("Press Replay this shift"),"#1211: a replay is offered once the guide is done")
	print("PASS: committed edit and matched Assembly milestone at %dm. Tiles walked: %d vs %d." % [game.model.s.minute,game.model.s.travel,game.ghost.s.travel])
	game.report_panel.hide()
	game.shell.start_guide()
	await process_frame
	var menu: PopupMenu=game.game_menu.get_popup()
	assert(menu.is_item_disabled(menu.get_item_index(2)),"Restart is disabled while guiding")
	var message: String=game.hud.shift_complete_message()
	assert(message.contains("press Close tutorial") and not message.contains("Restart"),"#1211: "+message)
	var close: Array=game.shell.guide_card.find_children("*","Button",true,false).filter(func(b): return b.text=="Close tutorial")
	assert(close.size()==1 and close[0].visible and not close[0].disabled,"#1211: the named button is enabled")
	quit()

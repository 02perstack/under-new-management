extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.start_guide()
	game.selected_station=1
	await process_frame
	game.fork_baseline()
	await process_frame
	assert(game.shell.guide_step==2)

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
	assert(game.shell.guide_step==5,"Review completes the guided comparison")
	print("PASS: committed edit and matched Assembly milestone at %dm. Tiles walked: %d vs %d." % [game.model.s.minute,game.model.s.travel,game.ghost.s.travel])
	quit()

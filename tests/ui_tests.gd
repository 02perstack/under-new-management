extends SceneTree
func _initialize() -> void:
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("run_tests")
func run_tests() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.open_title()
	assert(game.shell.is_open() and not game.running,"Title prevents simulation advance")
	game.shell.open_pause()
	game.shell.close_menu()
	assert(not game.shell.is_open(),"Resume closes pause without advancing time")
	game.shell.start_guide()
	game.selected_station=1
	await process_frame
	game.fork_baseline()
	await process_frame
	game.model.place(1,Vector2i(4,3),1)
	while game.model.s.minute<120 and (game.model.s.jobs[0].stage<2 or game.ghost.s.jobs[0].stage<2):
		game.model.tick()
		game.ghost.tick()
	await process_frame
	game.show_report()
	await process_frame
	assert(game.shell.guide_step==5,"Guided First Shift reaches the comparison")
	game.restart()
	assert(not game.build_tools[0].visible,"Live keeps the build catalogue out of view")
	var saved_pan: Vector2=game.pan
	game.set_build_mode(true)
	assert(game.build_tools[0].visible and not game.running,"Build opens the catalogue and pauses")
	game.set_build_mode(false)
	assert(not game.build_tools[0].visible and game.pan==saved_pan,"Returning to Live preserves the camera")
	game.overlay_picker.item_selected.emit(4)
	assert(game.floor_view==4 and game.overlay_legend.text.contains("internal dispatch"))
	game.toggle_routes()
	assert(game.floor_view==1 and game.overlay_picker.selected==1)
	game.toggle_routes()
	assert(game.floor_view==0 and game.overlay_legend.text.is_empty())
	game.fork_baseline()
	game.model.place(1,Vector2i(4,3),1)
	for i in range(90):
		game.model.tick()
		game.ghost.tick()
	var before=game.model.s.duplicate(true)
	var ghost_before=game.ghost.s.duplicate(true)
	game.save_game()
	game.restart()
	game.load_game()
	assert(game.model.s.size()==before.size())
	for key in before:
		assert(game.model.s[key]==before[key],"Save/load preserves current field: "+key)
	assert(game.ghost.s.size()==ghost_before.size())
	for key in ghost_before:
		assert(game.ghost.s[key]==ghost_before[key],"Save/load preserves baseline field: "+key)
	assert(not game.running,"Loading starts paused")
	game.refresh()
	assert(game.compare.text.contains("SAME 90m"),"Comparison reflects aligned timelines")
	game.begin_build(0)
	assert(not game.running and game.build_kind==0,"Building pauses simulation")
	game.cancel_tool()
	assert(game.build_kind==-1,"Cancel releases placement tool")
	game.running=true
	game.toggle_field_guide()
	assert(game.help_panel.visible and not game.running,"Opening the guide pauses the factory")
	var navigation=game.help_panel.get_node("BackFrame").get_child(0).get_child(0).get_children().filter(func(c): return c.get_child_count()>=2 and c.get_child(1) is Button)[0]
	navigation.get_child(1).pressed.emit()
	assert(game.help_panel.get_node("BackFrame").get_child(0).get_child(0).get_child(0).text.contains("Try a layout change"),"The guide advances to its next page")
	var guide: Control=game.help_panel.get_node("BackFrame").get_child(0).get_child(0)
	guide.get_node("GlossarySearch").text_changed.emit("  CHANGEOVER ")
	assert(guide.get_node("GlossaryResults").text.contains("shorter setup"),"Glossary searches operating terms case-insensitively")
	game.toggle_field_guide()
	assert(not game.help_panel.visible,"Guide closes from the toolbar")
	game.set_floor_drawer("orders",false)
	game.order_filter.text="workshop"
	game.refresh()
	var matches=0
	for row in game.order_box.get_children():
		if row.visible:
			assert(row.text.contains("Workshop"),"Search excludes unrelated orders")
			matches+=1
	assert(matches>0,"Search retains matching orders")
	var original_grid: bool=game.strong_grid
	game.toggle_grid_contrast()
	game.show_report()
	assert(game.report_scroll.is_ancestor_of(game.report_text),"Long shift reports have a bounded scroll area")
	assert(game.report_scroll.custom_minimum_size.y<500,"Report viewport leaves room for actions")
	var settings=ConfigFile.new()
	assert(settings.load(game.VIEW_SETTINGS_PATH)==OK,"View preferences are saved")
	assert(settings.get_value("view","strong_grid")==not original_grid,"Grid preference survives reload")
	game.toggle_grid_contrast()
	assert(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/late-kit.json")).is_empty())
	assert(game.model.s.has("workplace") and game.ghost.s==game.model.s)
	var queued: Dictionary=game.model.s.jobs[0]
	queued.status="Waiting"
	game.inspect_queue(queued.stage)
	assert(game.report_links.get_child_count()>0,"Queue links to affected orders")
	game.report_links.get_child(0).pressed.emit()
	assert(game.report_text.text.contains("ORDER 01"),"Queue link opens matching history")
	game.report_links.get_child(0).pressed.emit()
	assert(game.report_text.text.contains("queue"),"Order history links back to its queue")
	queued.status="Backlog"
	game.save_game(2,"Workshop resume check")
	var saved_workshop=game.model
	game.shell.open_title()
	game.shell.open_saved(2)
	assert(not game.shell.is_open() and game.model!=saved_workshop and game.model.s.has("workplace"),"Title can resume a small workshop save")
	var first_job: Dictionary=game.model.s.jobs[0]
	first_job.due=-1
	game.refresh()
	var alert: Label=game.alert_badge(game.orders_toggle)
	assert(alert!=null and alert.is_visible_in_tree() and alert.text.begins_with("!") and game.orders_toggle.get_global_rect().encloses(alert.get_global_rect()),"Overdue orders show a visible alert")
	game.set_floor_drawer("orders")
	assert(game.orders_drawer[0].visible and not game.station_drawer[0].visible)
	game.set_floor_drawer("orders")
	assert(not game.orders_drawer[0].visible,"The same button closes its drawer")
	var priorities: Array=game.shift_priorities()
	assert(not priorities.is_empty() and priorities[0].id==first_job.id and priorities[0].flag=="Overdue")
	game.open_shift_priorities()
	await process_frame
	var priorities_dialog=game.get_children().filter(func(node): return node is AcceptDialog and node.title=="Shift priorities")[0]
	var first_row=priorities_dialog.get_child(0).get_child(1).get_child(0).get_child(0)
	first_row.pressed.emit()
	assert(game.report_panel.visible and game.report_text.text.contains("ORDER 01"))
	await process_frame
	var saved_state: Dictionary=game.model.s.duplicate(true)
	game.open_experiment()
	game.run_experiment()
	assert(game.experiment_running,"Trial yields to the interface")
	for child in game.get_children():
		if child is AcceptDialog and child.title=="Running paired trials":
			child.confirmed.emit()
	await process_frame
	await process_frame
	assert(not game.experiment_running and game.experiment_result.is_empty(),"Cancelling leaves no completed experiment")
	assert(game.model.s==saved_state,"Cancelling leaves the live shift unchanged")
	var tooling: Dictionary=game.model.s.stations[0]
	tooling.setup="test setup"
	tooling.changeover_observation={"count":2,"minutes":12}
	var tooling_cash: float=game.model.s.cash
	game.run_tooling_trial(0)
	for frame in 150:
		if not game.experiment_running: break
		await process_frame
	assert(tooling.has("tooling_trial") and not tooling.get("quick_setup",false),"Trial records results without installing")
	assert(game.model.s.cash==tooling_cash,"Trial preserves the live cash ledger")
	assert(game.model.improve_changeover(0).contains("$360 spent"),"Tooling can be adopted after the trial")
	assert(tooling.quick_setup_review.baseline_count==2 and game.model.s.cash==tooling_cash-360)

	game.experiment_name.text="UI test · saved trial"
	game.experiment_minutes.value=15
	game.experiment_limits.supplier_delay.value=12
	game.open_trial_setups(true)
	game.experiment_minutes.value=4
	game.experiment_limits.supplier_delay.value=0
	game.open_trial_setups(false)
	var setups=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Load trial setup")
	assert(not setups.is_empty(),"Trial setup opens a saved preset picker")
	var preset: OptionButton=setups[0].get_child(0)
	for row in preset.item_count:
		if preset.get_item_text(row)=="UI test · saved trial": preset.select(row)
	setups[0].confirmed.emit()
	assert(game.experiment_minutes.value==15 and game.experiment_limits.supplier_delay.value==12)
	var trial_file=ConfigFile.new()
	if trial_file.load("user://ghost_trial_setups.cfg")==OK:
		trial_file.erase_section("UI test · saved trial")
		trial_file.save("user://ghost_trial_setups.cfg")

	# The business mission names the minute the simulation really closes.
	game.model=load("res://game/sim/simulation.gd").new()
	game.model.start_business(0)
	game.model.s.business.shift=2
	game.model.s.business.shift_start=220
	game.refresh()
	assert(game.mission.text.contains("Close at %dm" % game.model.shift_limit()) and game.model.shift_limit()==440,"mission close minute follows shift_limit: "+game.mission.text)

	print("PASS: save/load, layout controls, and workshop case launch with matching Ghost.")
	quit()




extends "res://tests/test_case.gd"
## #1223: six first-30-minutes fixes. ACC-2860 trainer switch and debug menu are opt-in, ACC-2861 the floor is clear while
## placing, ACC-2862 alert notifications stay off the speed buttons after a resize, ACC-2863 one marked first-shift entry,
## ACC-2864 the guide names the machine it points at, ACC-2865 the move price shows before the move.
const L=preload("res://game/ui/localization.gd")

func settle(frames: int=6) -> void:
	for frame in frames: await process_frame

func link(game, text: String) -> Button:
	for node in game.report_links.get_children():
		if node is Button and node.text==text: return node
	return null

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var shell=game.shell
	for slot in range(4):
		for path in game.slot_paths(slot): DirAccess.remove_absolute(path)
	shell.settings.set_value("gameplay","trainer_controls",false)

	# ACC-2863
	shell.open_title()
	await settle()
	var marks: Array=shell.menu_box.find_children("StartHere","Label",true,false)
	check(marks.size()==1 and marks[0].get_parent().name=="FirstShift","Start here sits on Start your first shift")
	check(not shell.menu_box.get_children().any(func(c): return c is Button and c.text.to_lower().contains("first shift guide")),"the Learn door does not offer the first shift as a second start")

	# ACC-2860
	var menu: PopupMenu=game.game_menu.get_popup()
	check(menu.get_node_or_null("DebugMenu")==null,"a debug build without --debug-menu shows no Debug menu")
	shell.start_guide()
	await settle()
	var off: String="Trainer: reflection prompt is off (turn on)"
	game.show_report()
	check(link(game,off)==null,"a player's shift report has no trainer switch")
	check(link(game,"Teaching notes by case")==null,"a player's shift report has no teaching notes")
	shell.settings.set_value("gameplay","trainer_controls",true)
	game.show_report()
	check(link(game,off)!=null,"Trainer controls on in Settings brings the trainer switch back")
	check(link(game,"Teaching notes by case")!=null,"Trainer controls on brings the teaching notes back")
	shell.settings.set_value("gameplay","trainer_controls",false)
	game.report_panel.hide()
	shell.open_settings()
	await settle()
	var setting: Array=shell.menu_box.find_children("*","Button",true,false).filter(func(b): return b.text=="Trainer controls: Off")
	check(setting.size()==1,"Settings offers Trainer controls")
	if not setting.is_empty():
		setting[0].pressed.emit()
		check(shell.settings.get_value("gameplay","trainer_controls",false),"the Settings button turns trainer controls on")
	shell.settings.set_value("gameplay","trainer_controls",false)
	shell.store_settings()

	# ACC-2864
	shell.start_guide()
	await settle()
	shell.guide_step=2
	check(game.foreman.target().get("name","")=="Assembly","guide step 3 labels its target Assembly")

	# ACC-2865
	game.selected_station=game.foreman.station_index("Assembly")
	game.begin_move()
	await settle()
	check(game.status.text.contains("Moving costs $100"),"starting a move says what it costs: "+game.status.text)
	game.cancel_tool()
	shell.stop_guide()

	# ACC-2861
	shell.launch(1,true)
	await settle()
	var hud=game.hud
	game.set_build_mode(true)
	game.build_kind=1
	game.refresh()
	await settle()
	check(hud.shelf.visible and game.build_tools[0].visible,"choosing a machine keeps the shelf and families")
	var spec: Array=load("res://game/sim/planner_equipment_templates.gd").all_process()[hud.shelf.cards.get_child(0).get_meta("template")]
	game.begin_catalogue_build(spec)
	game.refresh()
	await settle()
	check(not hud.shelf.visible and not game.build_tools.any(func(tool): return tool.visible),"placing a machine clears the shelf and the family buttons off the floor")
	check(hud.cancel_move_button.visible and hud.cancel_move_button.text=="Cancel placement" and hud.rotate_button.visible,"Rotate and Cancel placement stay on screen")
	hud.cancel_move_button.pressed.emit()
	game.refresh()
	await settle()
	check(game.pending_template.is_empty() and game.build_tools.all(func(tool): return tool.visible) and not hud.cancel_move_button.visible,"Cancel placement brings the build tools back")
	game.begin_catalogue_build(spec)
	game.model.s.cash=1000000
	var before: int=game.model.s.stations.size()
	for index in 400:
		game.hover=Vector2i(index%20,index/20)
		game.placement_tool.update_placement()
		if game.placement_error.is_empty(): break
	game.floor_camera.activate_floor_tile(game.hover)
	game.refresh()
	await settle()
	check(game.model.s.stations.size()==before+1 and game.pending_template.is_empty(),"the picked machine is placed")
	check(game.build_tools.all(func(tool): return tool.visible) and not hud.cancel_move_button.visible,"placing the machine brings the build tools back")
	game.begin_catalogue_build(spec)
	game.set_build_mode(false)
	await settle()
	check(not hud.cancel_move_button.visible,"leaving Build hides Cancel placement")

	# ACC-2862
	game.cancel_tool()
	for index in 3: game.model.s.jobs[index].due=-1
	game.alert_inbox.inbox.clear()
	game.alert_inbox.signature=""
	game.refresh()
	await settle()
	check(game.alert_inbox.stack.is_visible_in_tree(),"an alert notification shows")
	for window in [Vector2i(960,600),Vector2i(1440,900),Vector2i(960,600)]:
		root.size=window
		game.layout_floor_toolbar()
		await settle()
		var area: Rect2=game.alert_inbox.stack.get_global_rect()
		check(area.position.y>=hud.speed_box.get_global_rect().end.y,"%s: notifications %s start below the speed buttons %s" % [window,area,hud.speed_box.get_global_rect()])

	root.size=Vector2i(1440,900)

	# An Empty site shop with only a cutter could run a whole shift without finishing an order.
	game.launch_business(0)
	await settle()
	check(game.model.place(0,Vector2i(3,3)).is_empty() or game.model.s.stations.size()==1,"a cutter is on the floor")
	game.toggle_run()
	check(not game.running and game.build_mode and game.status.text.contains("Assembly") and game.status.text.contains("Inspection") and not game.status.text.contains("Cutting"),"Run names the machines the orders still need: "+game.status.text)
	game.toggle_run()
	check(game.running,"a second Run goes ahead without them")
	game.running=false

	game.queue_free()
	if failures.is_empty():
		print("PASS: first 30 minutes polish %d checks (#1223)." % checks)
		quit(0)
	else:
		print("FAIL: %d of %d first 30 minutes checks failed." % [failures.size(),checks])
		quit(1)

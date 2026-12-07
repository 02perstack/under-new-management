extends "res://tests/test_case.gd"
## Player-reported faults #304–#315: each check below fails on the code before its fix.

var game

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func title_buttons() -> Array:
	return game.shell.find_children("*","Button",true,false).filter(func(button): return button.is_visible_in_tree()).map(func(button): return button.text)

func run() -> void:
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	# #308: with no save, the title offers no Continue.
	game.shell.open_title()
	await settle()
	if game.shell.latest_slot()<0: check(not title_buttons().has("Continue"),"a fresh profile's title shows no disabled Continue")
	# #305 and #304: step 3 names Assembly first, and an unrelated history entry cannot drop the guide back.
	game.shell.start_guide()
	await settle()
	game.selected_station=0
	game.fork_baseline()
	await settle()
	check(game.shell.guide_text.text.contains("Click Assembly"),"step 3 tells the player to click Assembly first")
	check(game.model.place(1,Vector2i(4,3),1).begins_with("Layout updated"),"Assembly moves for the guide check")
	await settle()
	check(game.shell.guide_step==3,"a committed edit reaches step 4 of 5")
	game.model.layout_history.append({"minute":game.model.s.minute,"before":[],"after":[],"cost":0,"removed":-1})
	await settle()
	check(game.shell.guide_step==3,"a later history entry that did not make this layout keeps the guide on step 4 of 5")
	game.model.layout_history.pop_back()
	# #306: a click on a machine's drawn body, above its tile, finds that machine.
	var station: Dictionary=game.model.s.stations[1]
	var body: Vector2=game.iso(Vector2(station.cell[0],station.cell[1]))-Vector2(0,40)*game.zoom
	check(game.floor_camera.station_at_point(body)==1,"the point 40 units above Assembly's tile hits Assembly")
	check(game.floor_camera.station_at_point(Vector2(5,5))==-1,"a point far from every machine hits none")
	game.shell.stop_guide()
	# #310: no new-campaign starts on the Operations Desk.
	game.shell.close_menu()
	game.launch_business(1)
	await settle()
	var desk: Array=game.business_panel.find_children("*","Button",true,false).map(func(button): return button.text)
	for label in ["Open empty site","Take over functioning shop","Take on turnaround","Open practice sandbox"]:
		check(not desk.has(label),"the Operations Desk does not offer %s" % label)
	# #314: each top strip button is wide enough for its caption and its face's margins.
	for button in game.hud.top_buttons:
		var font_size: int=button.get_theme_font_size("font_size")
		var needed: float=button.get_theme_font("font").get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x+button.get_theme_stylebox("normal").get_minimum_size().x
		check(button.size.x>=needed,"%s fits its caption (%.0f of %.0f)" % [button.name,button.size.x,needed])
	# #313: a stage tab's swatch is its icon, and its count cannot wrap alone.
	game.build_catalogue.open()
	await settle()
	for id in game.build_catalogue.tab_buttons:
		var tab: Button=game.build_catalogue.tab_buttons[id]
		check(tab.text.contains(" · "),"%s keeps its count with its name" % tab.name)
		if tab.has_meta("marker"): check(tab.icon!=null and not tab.text.begins_with(" "),"%s draws its swatch as an icon" % tab.name)
	game.build_catalogue.close()
	# #311 and #309: a workshop case names its own workplace, and its card sits beside the tool rail.
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/first-shift-away.json")).is_empty(),"the workshop case starts")
	await settle(4)
	game.refresh()
	check(game.business_text.text.begins_with(str(game.model.s.workplace.name)) and not game.business_text.text.contains("Trust "),"the desk names the case and shows no campaign trust")
	var rail_right: float=0.0
	for button in game.hud.rail: rail_right=maxf(rail_right,button.get_global_rect().end.x)
	check(game.workshop_guide.get_global_rect().position.x>=rail_right,"the case card starts right of the tool rail")
	# Launch media review: two people sharing a tile were drawn on one spot, one figure hiding the other.
	var pair: Array=game.model.s.workers.slice(0,2)
	pair[1].cell=pair[0].cell.duplicate()
	pair[1].previous=pair[0].cell.duplicate()
	pair[0].previous=pair[0].cell.duplicate()
	var left: Vector2=game.floor_camera.worker_screen_position(pair[0])
	var right: Vector2=game.floor_camera.worker_screen_position(pair[1])
	check(absf(left.x-right.x)>=20.0*game.zoom and is_equal_approx(left.y,right.y),"two people on one tile stand side by side")
	check(game.from_screen(left)==game.model.cell_vec(pair[0].cell) and game.from_screen(right)==game.model.cell_vec(pair[0].cell),"both stay inside their shared tile")
	if failures.is_empty(): print("PASS: the reported title, guide, floor click, desk, strip, catalogue, case card and shared-tile faults stay fixed.")
	quit(1 if not failures.is_empty() else 0)

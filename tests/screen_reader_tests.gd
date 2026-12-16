extends "res://tests/test_case.gd"
## ACC-2265..2267 (#231): what Godot's accessibility tree (AccessKit) is given for a screen reader.
##  - ACC-2265: on the title, new game, settings and pause menus, the floor HUD and the report, business,
##    materials, crew and experiment panels, every visible control a player can focus has a name (its
##    text or an accessible name), in English and in Spanish.
##  - ACC-2266: the status line is a polite live region, and the keyboard floor cursor puts what is under
##    it there: the tile, then the machine with its state, or the people, or "Empty floor".
##  - ACC-2267: the floor reader node lists every machine with its tile and state, in Spanish too.
## Limitation: this checks the names and text handed to the engine headless. It is not a check with a real
## screen reader or a person who uses one; no platform support is claimed.

const L=preload("res://game/ui/localization.gd")

var named: int=0

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.launch_business(1)
	await settle()
	for locale in ["en","es"]:
		await names_on_screens(game,locale)
	await cursor_and_reader(game)
	L.select_locale("en")
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: screen reader text: %d focusable controls named on menus, floor HUD and five panels in English and Spanish; live status line, floor cursor tile description and machine list (%d checks). Not a real screen-reader check." % [named,checks])
		quit(0)
	else:
		for failure in failures: printerr(failure)
		print("FAIL: %d screen reader checks failed." % failures.size())
		quit(1)

## A control a player can reach with Tab or a controller and that a screen reader would announce.
func focusable(control: Control) -> bool:
	# A SpinBox takes focus through its inner text field, so it is counted itself.
	return control.is_visible_in_tree() and (control.focus_mode!=Control.FOCUS_NONE or control is SpinBox) and (control is BaseButton or control is LineEdit or control is TextEdit or control is Range or control is ItemList or control is Tree or control is TabBar)

func spoken_name(control: Control) -> String:
	var name: String=str(control.get("accessibility_name")).strip_edges()
	if name.is_empty() and "text" in control and not control is LineEdit and not control is TextEdit: name=str(control.get("text")).strip_edges()
	return name

func unnamed(node: Node, where: String) -> void:
	for child in node.get_children():
		if not child is Control: continue
		if focusable(child):
			named+=1
			check(not spoken_name(child).is_empty(),"ACC-2265: %s: %s %s has no text or accessible name (%s)" % [where,child.get_class(),child.name,TranslationServer.get_locale()])
		unnamed(child,where)

func names_on_screens(game, locale: String) -> void:
	L.select_locale(locale)
	game.refresh()
	await settle()
	unnamed(game.ui,"floor HUD")
	for entry in [["report","show_report",game.report_panel],["business","open_business",game.business_panel],["materials","open_inventory",game.inventory_panel],
			["crew","open_people",game.people_panel],["experiment","open_experiment",game.experiment_panel]]:
		game.call(entry[1])
		await settle()
		check(entry[2].is_visible_in_tree(),"the %s panel opens" % entry[0])
		unnamed(entry[2],entry[0]+" panel")
		entry[2].hide()
	var shell=game.shell
	shell.settings.set_value("accessibility","locale",locale)
	for screen in ["title","door_Play","settings","pause"]:
		match screen:
			"title": shell.open_title()
			"door_Play": shell.open_door("Play")
			"settings": shell.open_settings()
			"pause": shell.open_pause()
		await settle()
		unnamed(shell.menu_box,screen+" menu")
	shell.settings.set_value("accessibility","locale","en")
	shell.close_menu()
	await settle()

func press(game, key: int) -> void:
	var event:=InputEventKey.new()
	event.keycode=key
	event.pressed=true
	game.floor_camera.handle_floor_cursor(event)

func cursor_and_reader(game) -> void:
	check(game.status.accessibility_live==AccessibilityServer.LIVE_POLITE,"ACC-2266: the status line is a polite live region")
	var model=game.model
	var station: Dictionary=model.s.stations[0]
	var cell: Vector2i=model.cell_vec(station.cell)
	for locale in ["en","es"]:
		L.select_locale(locale)
		game.floor_camera.set_keyboard_floor(true)
		# Step onto the machine from the tile to its left, the way a player would.
		game.hover=cell+Vector2i.LEFT
		var before: Vector2i=game.hover
		press(game,KEY_RIGHT)
		var spoken: String=game.status.text
		var expected: String=game.floor_signals.cell_text(game.hover)
		check(game.hover!=before and spoken==expected,"ACC-2266: the cursor move puts the tile description on the status line: %s" % spoken)
		check(game.hover==cell,"the cursor reached the machine tile (camera not turned)")
		var machine: String=L.f("%s · tile %d,%d · %s",[L.t(model.station_name(station)),cell.x,cell.y,L.t(model.station_activity(0))])
		check(spoken.begins_with(machine),"ACC-2266: on a machine the cursor names it, its tile and state (%s): %s" % [locale,spoken])
		var empty: Vector2i=Vector2i(-1,-1)
		for y in model.site_height():
			for x in model.site_width():
				var probe:=Vector2i(x,y)
				if empty.x<0 and model.floor_has(probe) and game.floor_signals.cell_text(probe).ends_with(L.t("Empty floor")): empty=probe
		check(empty.x>=0,"ACC-2266: an empty floor tile reads as empty (%s)" % locale)
		check(game.floor_signals.cell_text(Vector2i(-3,-3)).ends_with(L.t("Outside the floor")),"ACC-2266: a tile off the floor says so (%s)" % locale)
		if locale=="es":
			check(spoken.contains("casilla") or spoken.contains("Casilla"),"ACC-2266: the Spanish cursor text is Spanish: "+spoken)
		game.floor_camera.set_keyboard_floor(false,false)
		# ACC-2267: the reader node's description lists every machine with its tile and state.
		game.floor_signals.update_reader()
		var description: String=str(game.floor_signals.reader.get("accessibility_description"))
		for index in model.s.stations.size():
			check(description.contains(game.floor_signals.machine_text(index)),"ACC-2267: the floor reader lists machine %d (%s): %s" % [index,locale,game.floor_signals.machine_text(index)])
	for word in ["Blocked output","Interrupted","Working","Reserved","Offline","Available","Waiting for shared tool","Safety stop","Repair needed","Output blocked","Stopped by lead","Assignment interrupted","Empty floor","Outside the floor","Tile %d,%d","%s · tile %d,%d · %s"]:
		check(L.has_spanish(word),"ACC-2267: machine state or cursor word has Spanish: "+word)
	L.select_locale("en")

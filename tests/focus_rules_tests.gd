extends "res://tests/screen_reader_tests.gd"
## #1511 (ACC-6063, ACC-6064): three rules of WCAG 2.2 that nobody had checked, for every control that the keyboard reaches on
## the menus, the top bar, the catalogue and five panels, in the standard window and in the smallest one.
##  - 2.4.11: a control with the focus is on screen, and not everything of it is under something else.
##  - 3.2.1: moving the focus starts nothing: no other screen, no other factory.
##  - 2.5.3: a control with a text of its own has that text in the name that a screen reader is given, in both languages.
##  - 2.5.7 (ACC-6064): a room can be drawn with single clicks, without dragging.
## Limitation: headless, with a pointer sent to the window. Dialogs of their own and the planner are covered by the source rule only.

const SitePlacement=preload("res://game/sim/site_placement.gd")

var walked: int=0

func run() -> void:
	L.install()
	L.select_locale("en")
	every_scroll_area_follows("res://game")
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.launch_business(1)
	await settle()
	for size in [Vector2i(1440,900),Vector2i(960,600)]:
		root.size=size
		await settle()
		game.shell.update_menu_layout()
		game.layout_floor_toolbar()
		await screens(game," at %d × %d" % [size.x,size.y])
	root.size=Vector2i(1440,900)
	await settle()
	await draw_by_clicks(game)
	for locale in ["en","es"]:
		await names_on_screens(game,locale)
	L.select_locale("en")
	game.queue_free()
	await settle()
	check(walked>300,"many controls were reached: %d" % walked)
	if failures.is_empty(): print("PASS: focus rules %d checks, %d controls: ACC-6063 ACC-6064" % [checks,walked])
	quit(0 if failures.is_empty() else 1)

## The names are compared with the words on the control; whether there is a name at all is checked by screen_reader_tests.gd.
func unnamed(node: Node, where: String) -> void:
	for child in node.get_children():
		if not child is Control: continue
		if focusable(child) and child is Button and not child is OptionButton: # the text of a list of choices is its value; its label stands beside it
			var name: String=words(L.t(str(child.accessibility_name)))
			var shown: String=words(L.t(child.text))
			if not name.is_empty() and not shown.is_empty(): check(name.contains(shown),"ACC-6063: %s: \"%s\" is called \"%s\"" % [where,shown,name])
		unnamed(child,where)

## Letters and figures only: an arrow or a dot is not read as a word.
func words(text: String) -> String:
	return RegEx.create_from_string("[^\\p{L}\\p{N}]+").sub(text," ",true).strip_edges().to_lower()

## A card of the catalogue turns to its own page, so its scroll area must not move by itself.
func every_scroll_area_follows(folder: String) -> void:
	for sub in DirAccess.get_directories_at(folder): every_scroll_area_follows(folder.path_join(sub))
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".gd"): continue
		var source: String=FileAccess.get_file_as_string(folder.path_join(file))
		var own: int=1 if file=="build_catalogue_ui.gd" else 0
		var made: int=source.count("ScrollContainer.new()")
		if source.begins_with("extends ScrollContainer"): made+=1
		if made>0: check(source.count("follow_focus=true")>=made-own,"ACC-6063: %s: %d scroll areas, and %d follow the focus" % [file,made,source.count("follow_focus=true")])

func screens(game, suffix: String) -> void:
	await walk(game,game.ui,"top bar"+suffix)
	for entry in [["report","show_report",game.report_panel],["business","open_business",game.business_panel],["materials","open_inventory",game.inventory_panel],
			["crew","open_people",game.people_panel],["experiment","open_experiment",game.experiment_panel]]:
		game.call(entry[1])
		await settle()
		await walk(game,entry[2],entry[0]+suffix)
		entry[2].hide()
	game.set_build_mode(true)
	await settle()
	await walk(game,game.ui,"Build"+suffix)
	game.set_build_mode(false)
	var shell=game.shell
	for screen in ["title","Play","settings","display","pause"]:
		match screen:
			"title": shell.open_title()
			"Play": shell.open_door("Play")
			"settings": shell.open_settings()
			"display": shell.open_display_settings()
			"pause": shell.open_pause()
		await settle()
		await walk(game,shell.menu_box,screen+suffix)
	shell.close_menu()
	await settle()

func reached(node: Node) -> Array:
	return node.find_children("*","Control",true,false).filter(func(control): return control.focus_mode==Control.FOCUS_ALL and control.is_visible_in_tree() and not (control is BaseButton and control.disabled))

## A hint that appears under the pointer of seen() is no other screen, so only dialogs and menus count.
func state(game) -> Array:
	return [JSON.stringify(game.model.s).hash(),game.running,game.build_mode,game.active_drawer,game.shell.visible,game.shell.screen,
		game.get_tree().root.find_children("*","Window",true,false).filter(func(window): return window.visible and (window is AcceptDialog or window is PopupMenu)).size(),
		[game.report_panel,game.business_panel,game.inventory_panel,game.people_panel,game.experiment_panel].map(func(panel): return panel.visible)]

func walk(game, node: Node, where: String) -> void:
	var before: Array=state(game)
	for control in reached(node):
		if not is_instance_valid(control) or not control.is_visible_in_tree(): continue
		control.grab_focus()
		await settle(2)
		walked+=1
		var called: String="%s: %s \"%s\"" % [where,control.name,str(control.get("text")).left(40).replace("\n"," ")]
		check(root.gui_get_focus_owner()==control,"ACC-6063: %s keeps the focus" % called)
		check(state(game)==before,"ACC-6063: 3.2.1: %s starts nothing: %s, then %s" % [called,before,state(game)])
		before=state(game)
		check(seen(control),"ACC-6063: 2.4.11: %s can be seen, at %s" % [called,control.get_global_rect()])

## Some point of the control answers to the pointer. The point is inside the window and inside every scroll area around the control.
func seen(control: Control) -> bool:
	var part: Rect2=control.get_global_rect().intersection(root.get_visible_rect())
	var above: Node=control.get_parent()
	while above!=null:
		if above is ScrollContainer: part=part.intersection(above.get_global_rect())
		above=above.get_parent()
	if part.size.x<2.0 or part.size.y<2.0: return false
	for at in [Vector2(0.5,0.5),Vector2(0.1,0.5),Vector2(0.9,0.5),Vector2(0.5,0.15),Vector2(0.5,0.85)]:
		var move:=InputEventMouseMotion.new()
		move.position=part.position+part.size*at
		move.global_position=move.position
		root.push_input(move,true)
		var over: Control=root.gui_get_hovered_control()
		if over!=null and (over==control or control.is_ancestor_of(over)): return true
	return false

func draw_by_clicks(game) -> void:
	game.set_build_mode(true)
	game.begin_site_build("r01")
	var tool=game.placement_tool
	var free: Array=[]
	for y in range(1,game.model.site_height()-1):
		for x in range(1,game.model.site_width()-2):
			if free.is_empty() and SitePlacement.check(game.model,"r01",Vector2i(x,y),0,Vector2i(2,1)).is_empty(): free=[Vector2i(x,y),Vector2i(x+1,y)]
	check(not free.is_empty(),"there is room for two tiles")
	for cell in free: click(game,cell,MOUSE_BUTTON_LEFT)
	check(tool.painted.keys()==free,"ACC-6064: two clicks paint two tiles: %s" % [tool.painted.keys()])
	click(game,free[1],MOUSE_BUTTON_RIGHT)
	check(tool.painted.keys()==[free[0]],"ACC-6064: a click with the other button takes one away")
	click(game,free[1],MOUSE_BUTTON_LEFT)
	check(game.build_hint.text.contains(L.t("Click or drag to add")),"ACC-6064: and the hint says so: "+game.build_hint.text)
	var rooms: int=game.model.s.get("site",{}).get("rooms",[]).size()
	tool.build_painted()
	check(game.model.s.has("site") and game.model.s.site.rooms.size()==rooms+1 and SitePlacement.item_cells(game.model.s.site_items.back()).size()==2,"ACC-6064: Build makes a room of them: "+game.build_hint.text)
	game.cancel_tool()
	game.set_build_mode(false)
	await settle()

## Down and up on the same spot, with no movement between.
func click(game, cell: Vector2i, button: MouseButton) -> void:
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=button
		event.pressed=down
		event.position=game.iso(Vector2(cell))
		game.floor_camera._gui_input(event)

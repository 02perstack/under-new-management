extends "res://tests/test_case.gd"

const Panels=preload("res://game/ui/session_panels.gd")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	check(game.production_surface_module==null and game.freight_surface_module==null,"desks are not constructed with the scene")
	root.add_child(game)
	if DisplayServer.get_name()=="headless": root.size=Vector2i(640,360)
	await settle()
	# #1093: the constructor check above runs before _ready; startup itself must not load the desks either.
	check(game.production_surface_module==null and game.freight_surface_module==null,"desks are still unloaded after startup")
	var manager=game.get_node_or_null("SessionPanels")
	if manager==null: manager=Panels.install(game)
	game.shell.enter_session()
	game.shell.settings.set_value("accessibility","floor_text",true)
	manager.layout_all()
	game.launch_business(1)
	var production=game.production_surface
	var freight=game.freight_surface
	check(production.main==game and game.production_surface==production,"routing keeps its host and state")
	check(freight.main==game and game.freight_surface==freight,"freight keeps its host and state")
	game.open_business()
	await settle()
	assert(fits(game.business_panel,game.ui),"Business fits the usable canvas.")
	var materials: Button=game.business_scroll.get_child(0).find_child("MaterialsAndPurchasing",true,false)
	materials.grab_focus()
	await settle()
	# #68: the floor reports row comes first, then Purchasing.
	# #327: the actions now sit in the layout's list column, so Purchasing must be that list's first Button.
	var before: Array=materials.get_parent().get_children().slice(0,materials.get_index())
	assert(before.all(func(node): return not node is Button) and materials.get_parent().get_child(0)==game.hud.floor_reports and root.gui_get_focus_owner()==materials,
		"Purchasing is the first Business action after the floor reports and reachable by keyboard.")
	tap(KEY_ENTER)
	await settle()
	assert(game.inventory_panel.visible and fits(game.inventory_panel,game.ui))
	assert(manager.inventory_scroll.is_ancestor_of(game.inventory_text))
	var focus: Control=root.gui_get_focus_owner()
	assert(game.inventory_panel.is_ancestor_of(focus))
	game.inventory_panel.hide()
	game.show_report()
	await settle()
	assert(fits(game.report_panel,game.ui),"Report and its actions fit the usable canvas.")
	# V04: 640 x 360 is a phone held sideways, where the report is wide enough for three actions in a row.
	assert(game.report_scroll.size.y>90 and manager.report_actions.columns==3)
	assert(manager.report_actions.get_combined_minimum_size().x<=game.report_scroll.size.x,"The report actions fit beside each other.")
	assert(game.report_scroll.is_ancestor_of(game.report_text))
	var original_size: int=game.report_text.get_theme_font_size("font_size")
	assert(original_size>=32,"Small windows retain enlarged readable report text.")
	game.inspect_order(0)
	await settle()
	var first_link: Button=game.report_links.get_child(0)
	assert(first_link.get_theme_font_size("font_size")>=28)
	assert(fits(game.report_panel,game.ui))
	game.report_panel.hide()
	game.crew_toggle.grab_focus()
	tap(KEY_ENTER)
	await settle()
	assert(fits(game.people_panel,game.ui) and manager.crew_scroll.is_ancestor_of(game.people_text))
	assert(root.gui_get_focus_owner()==game.people_roster,"Crew opens with focus on its roster.")
	tap(KEY_TAB)
	await settle()
	assert(root.gui_get_focus_owner()==game.practice_button,"Crew Tab reaches the practice action.")
	tap(KEY_ESCAPE)
	await settle()
	assert(not game.people_panel.visible and root.gui_get_focus_owner()==game.crew_toggle,"Escape returns focus to Crew.")
	if not failures.is_empty():
		quit(1)
		return
	print("PASS: %s Business, Inventory, Report and Crew remain in view with large floor text and keyboard focus." % root.size)
	quit()

func settle() -> void:
	await process_frame
	await process_frame
	await process_frame

func fits(panel: Control, canvas: Control) -> bool:
	return canvas.get_global_rect().grow(1).encloses(panel.get_global_rect())

func tap(key: Key) -> void:
	var event=InputEventKey.new()
	event.keycode=key
	event.pressed=true
	Input.parse_input_event(event)
	event=event.duplicate()
	event.pressed=false
	Input.parse_input_event(event)

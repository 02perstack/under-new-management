extends "res://tests/test_case.gd"
## #327: the business desk, shift report, crew panel and order book open with their key numbers as large figures
## with a label under each, panel text uses the HUD's type size, the Ghost comparison lives in the report, and
## developer exports sit in Menu > Debug menu (debug builds only).

const L=preload("res://game/ui/localization.gd")

var game

func settle(frames: int=2) -> void:
	for frame in frames: await process_frame

func figures(row: Control, label: String, count: int) -> void:
	check(row!=null and row.is_visible_in_tree() and row.get_child_count()==count,"%s shows %d key figures (%s, %d)" % [label,count,row.is_visible_in_tree() if row else false,row.get_child_count() if row else -1])
	if row==null: return
	for tile in row.get_children():
		var value: Label=tile.get_child(0).get_child(0)
		var caption: Label=tile.get_child(0).get_child(1)
		check(not value.text.is_empty() and not caption.text.is_empty(),"%s figure %s has a value and a label" % [label,caption.text])
		check(value.get_theme_font_size("font_size")>caption.get_theme_font_size("font_size")+8 or (label=="the order book" and value.get_theme_font_size("font_size")>caption.get_theme_font_size("font_size")+5),"%s figure %s is large over a small label" % [label,caption.text])

func all_buttons(node: Node, out: Array) -> Array:
	if node is Button: out.append(node)
	for child in node.get_children(): all_buttons(child,out)
	return out

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.close_menu()
	game.launch_business(1)
	await settle()
	var hud=game.hud
	var body: int=hud.figure_body
	# Business desk.
	game.hud_panels.open_business()
	game.refresh()
	await settle()
	await figures(hud.figure_rows.get("business"),"the business desk",4)
	check(game.business_text.get_theme_font_size("font_size")==body,"the business desk text uses the HUD's body size")
	game.business_panel.hide()
	# Crew panel.
	game.hud_panels.open_people()
	game.refresh()
	await settle()
	await figures(hud.figure_rows.get("crew"),"the crew panel",4)
	check(game.people_text.get_theme_font_size("font_size")==body,"the crew panel text uses the HUD's body size")
	game.people_panel.hide()
	# Order book.
	game.set_floor_drawer("orders",false)
	game.refresh()
	await settle()
	await figures(hud.figure_rows.get("orders"),"the order book",3)
	check(hud.figure_rows.orders.get_global_rect().end.y<=game.order_scroll.get_global_rect().position.y+1,"the order book's figures sit above its list (%s / %s)" % [hud.figure_rows.orders.get_global_rect(),game.order_scroll.get_global_rect()])
	game.set_floor_drawer("",false)
	await settle()
	check(not hud.figure_rows.orders.is_visible_in_tree(),"the order book's figures close with it")
	# Shift report, then with a Ghost baseline.
	game.show_report()
	await settle()
	await figures(game.session_panels.report_totals,"the shift report",3)
	check(game.report_text.get_theme_font_size("font_size")==body,"the report text uses the HUD's body size")
	game.report_panel.hide()
	game.fork_baseline()
	for minute in 30: game.model.tick()
	game.model.s.cash+=500
	game.refresh()
	await settle()
	check(not game.compare.visible,"the Ghost comparison no longer shows on the floor")
	game.show_report()
	await settle()
	await figures(game.session_panels.report_totals,"unmatched clocks keep actuals only",3)
	check(game.session_panels.comparison.get_child(1).text.contains("No matching baseline"),"explain the clock mismatch")
	for minute in 30: game.ghost.tick()
	game.model.s.completed+=1
	game.show_report()
	await settle()
	await figures(game.session_panels.report_totals,"the shift report with a Ghost",5)
	var captions: String=" ".join(game.session_panels.report_totals.get_children().map(func(tile): return tile.get_child(0).get_child(1).text))
	check(captions.contains("Ghost"),"the report's figures carry the Ghost comparison: "+captions)
	# Developer exports.
	var exports: Array=all_buttons(game.report_panel,[]).filter(func(button): return button.text.begins_with("Export") or button.text=="Open experiment library")
	check(exports.is_empty(),"the shift report has no developer export buttons")
	var menu: PopupMenu=game.game_menu.get_popup()
	var developer: PopupMenu=menu.get_node_or_null("DebugMenu")
	var names: Array=[]
	if developer!=null:
		for index in developer.item_count: names.append(developer.get_item_text(index))
	check((developer!=null)==(OS.is_debug_build() and "--debug-menu" in OS.get_cmdline_user_args()),"the debug menu exists only when a debug build asks for it")
	var wanted: bool=OS.is_debug_build() and "--debug-menu" in OS.get_cmdline_user_args()
	if wanted: check(developer!=null and "Export comparison JSON" in names and "Export readable comparison" in names,"Menu > Debug menu holds the exports: %s" % [names])
	var listed: bool=false
	for index in menu.item_count: listed=listed or menu.get_item_text(index)=="Debug menu"
	check(listed==wanted,"the game menu lists the Debug menu only in debug builds started with --debug-menu")
	game.report_panel.hide()
	if failures.is_empty():
		print("PASS: each management panel opens with large key figures over small labels in the HUD's type size, the report carries the Ghost comparison, and exports sit in the Debug menu.")
	quit(1 if not failures.is_empty() else 0)

extends "res://tests/test_case.gd"
## #327: the business desk, crew panel and shift report use the build catalogue's list / cards / detail arrangement:
## actions in a "Categories" list on the left, key figures as "Cards" in the middle, the panel's text in a
## "SelectedItem" detail on the right, and the order book keeps its figures above its list with the order's inspector as detail.

const L=preload("res://game/ui/localization.gd")

func settle(frames: int=2) -> void:
	for frame in frames: await process_frame

func columns(panel: Control, text: Label, label: String) -> void:
	var layout: Control=panel.find_child("PanelLayout",true,false)
	check(layout!=null and layout.is_visible_in_tree(),"%s has the three-column layout" % label)
	if layout==null: return
	var list: Control=layout.find_child("Categories",true,false)
	var cards: Control=layout.find_child("Cards",true,false)
	var detail: Control=layout.find_child("SelectedItem",true,false)
	check(list!=null and cards!=null and detail!=null,"%s uses the catalogue's part names" % label)
	if list==null or cards==null or detail==null: return
	check(list.get_global_rect().end.x<=cards.get_global_rect().position.x+1 and cards.get_global_rect().end.x<=detail.get_global_rect().position.x+1,"%s shows list, cards and detail left to right (%s %s %s)" % [label,list.get_global_rect(),cards.get_global_rect(),detail.get_global_rect()])
	check(detail.is_ancestor_of(text),"%s's text is the detail" % label)
	check(cards.get_child_count()>=3,"%s shows its key figures as cards (%d)" % [label,cards.get_child_count()])
	check(list.get_child_count()>=1 and list.find_children("*","Button",true,false).size()>=1,"%s lists its actions on the left" % label)

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.close_menu()
	game.launch_business(1)
	await settle()
	var body: int=game.hud.figure_body
	game.hud_panels.open_business()
	game.refresh()
	await settle()
	columns(game.business_panel,game.business_text,"the business desk")
	check(game.business_text.get_theme_font_size("font_size")==body,"business detail text uses the HUD body size")
	game.business_panel.hide()
	game.hud_panels.open_people()
	game.refresh()
	await settle()
	columns(game.people_panel,game.people_text,"the crew panel")
	game.people_panel.hide()
	game.show_report()
	await settle()
	columns(game.report_panel,game.report_text,"the shift report")
	game.report_panel.hide()
	game.inspect_order(0)
	await settle(5)
	var row=game.session_panels.report_home
	check(not row.get_node("CardsColumn").visible,"the traveller releases unused figure space")
	check(row.get_node("SelectedItem").size.x>row.get_node("Categories").size.x,"history gets more space than actions")
	game.people_surface.open_desk()
	await settle(5)
	check(game.report_links.columns>1,"desktop desk actions use the available width")
	game.people_surface.show_roster()
	await settle(5)
	check(game.report_links.columns==1 and game.session_panels.briefing.has_node("ShiftCoverage"),"the roster restores list actions and shows coverage")
	game.report_panel.hide()
	game.show_report()
	await settle(5)
	columns(game.report_panel,game.report_text,"return from a report without figures")
	game.report_panel.hide()
	# The catalogue itself has the same part names, so the panels really are built from its parts.
	var source: String=FileAccess.get_file_as_string("res://game/ui/build_catalogue_ui.gd")
	check(source.contains('category_box.name="Categories"') and source.contains('grid.name="Cards"') and source.contains('detail_panel.name="SelectedItem"'),"the catalogue names the same three parts")
	# Order book: figures above the list, an order's detail in the inspector.
	game.set_floor_drawer("orders",false)
	game.refresh()
	await settle()
	var figures: Control=game.hud.figure_rows.orders
	check(figures.is_visible_in_tree() and figures.get_global_rect().end.y<=game.order_scroll.get_global_rect().position.y+1,"the order book's cards sit above its list")
	check(game.order_box.get_child_count()>0,"the order book lists orders")
	if game.order_box.get_child_count()>0:
		game.order_box.get_child(0).pressed.emit()
		await settle()
		check(game.report_panel.visible and game.report_text.text.contains(game.order_box.get_child(0).get_meta("order_name") if game.order_box.get_child(0).has_meta("order_name") else game.model.s.jobs[game.order_box.get_child(0).get_meta("order")].name),"an order's detail opens from the list")
	if failures.is_empty(): print("PASS: management panels use the catalogue's list, cards and detail layout.")
	else:
		for f in failures: printerr("FAIL: "+f)
	quit(1 if not failures.is_empty() else 0)

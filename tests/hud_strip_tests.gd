extends "res://tests/test_case.gd"
## #68: one top strip with five labelled icon buttons and speed buttons, the second row re-homed, the Lenses menu, corner badges and
## floor panels that dock so they never stack.

const L=preload("res://game/ui/localization.gd")

var game

func settle(frames: int=2) -> void:
	for frame in frames: await process_frame

func strip_checks(window: Vector2i) -> void:
	var hud=game.hud
	var strip: Array[Control]=[game.play_button]
	strip.append(hud.speed_chip)
	strip.append_array(hud.chips.slice(1))
	strip.append_array(hud.top_buttons)
	for control in strip:
		check(control.is_visible_in_tree(),"%s shows in the strip at %s" % [control.name,window])
		check(control.get_global_rect().position.y<80.0,"%s sits in the top strip at %s" % [control.name,window])
	for a in strip.size():
		for b in range(a+1,strip.size()):
			check(not strip[a].get_global_rect().grow(-1).intersects(strip[b].get_global_rect().grow(-1)),"%s and %s do not overlap at %s" % [strip[a].name,strip[b].name,window])
	var lefts: Array=hud.top_buttons.map(func(button): return button.get_global_rect().position.x)
	check(lefts==lefts.duplicate().map(func(x): return x) and lefts[0]<lefts[1] and lefts[3]<lefts[4],"the icon buttons run Build, Crew, Orders, Business, Menu at %s" % window)
	check(hud.top_buttons.all(func(button): return absf(button.size.x-hud.top_buttons[0].size.x)<1.0),"every strip button is the same width at %s" % window)
	for button in hud.top_buttons:
		check(button.get_theme_font("font").get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,button.get_theme_font_size("font_size")).x<=button.size.x,"%s fits its caption at %s" % [button.text,window])

## #37: Live to Build to Review and back keeps the station, camera, floor view and the unfinished edit.
func workspace_journey() -> void:
	game.selected_station=1
	game.zoom=1.3
	game.pan=Vector2(40,-20)
	game.set_floor_view(2)
	game.order_filter.text="rush"
	var context: Callable=func(): return [game.selected_station,game.zoom,game.pan,game.floor_view,game.order_filter.text]
	var left_at: Array=context.call()
	var layout: String=JSON.stringify(game.model.s.stations)
	game.set_build_mode(true)
	game.begin_move()
	game.placement_rotation=2
	game.set_build_mode(false)
	check(not game.moving,"Live holds no active placement tool")
	game.report_dialogs.show_report()
	await settle()
	check(game.report_panel.visible,"Review opens from Live")
	game.report_panel.hide()
	game.set_build_mode(true)
	check(context.call()==left_at,"station, camera, floor view and order filter survive Live, Build and Review: %s" % [context.call()])
	check(game.moving and game.placement_rotation==2,"the planned move and its rotation are back in Build")
	game.hover=game.model.cell_vec(game.model.s.stations[0].cell)
	game.update_placement()
	var refusal: String=game.placement_error
	game.set_build_mode(false)
	game.set_build_mode(true)
	check(not refusal.is_empty() and game.placement_error==refusal,"its refusal is still shown: "+game.placement_error)
	check(JSON.stringify(game.model.s.stations)==layout,"switching modes commits nothing")
	game.cancel_tool()
	game.set_build_mode(false)
	game.set_build_mode(true)
	check(not game.moving,"a cancelled edit stays cancelled")
	game.begin_build(1)
	game.set_build_mode(false)
	game.begin_site_build("y03")
	check(game.build_kind<0 and game.site_build_id=="y03","choosing another tool from Live replaces the plan")
	game.cancel_tool()
	game.begin_build(1)
	game.set_build_mode(false)
	game.reset_shift(false)
	game.set_build_mode(true)
	check(game.build_kind<0,"a plan does not follow into a new session")
	game.set_build_mode(false)
	game.set_floor_view(0)
	game.order_filter.text=""
	game.selected_station=-1

## G-222: with five figures owed and 13 orders open, both captions are read in full in Spanish.
func spanish_captions() -> void:
	L.select_locale("es")
	for window in [Vector2i(960,600),Vector2i(1024,640),Vector2i(1280,720),Vector2i(1440,900),Vector2i(1920,1080)]:
		root.size=window
		game.refresh()
		await settle(3)
		var hud=game.hud
		var cash: Label=hud.cash_value.get_parent().get_child(0)
		if not hud.compact:
			cash.text=L.f("CASH · %s OWED",L.money(12345))
			hud.ontime_caption.text=L.f("ON TIME · %d OPEN",13)
		await settle()
		for caption in [cash,hud.ontime_caption]:
			var needed: float=caption.get_theme_font("font").get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.get_theme_font_size("font_size")).x
			check(needed<=caption.size.x+1 and caption.get_parent().get_parent().get_global_rect().encloses(caption.get_global_rect()),"%s fits its box at %s (%.0f of %.0f)" % [caption.text,window,needed,caption.size.x])
		await strip_checks(window)
	L.select_locale("en")
	game.refresh()

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.close_menu()
	await settle()
	var hud=game.hud
	# Five icon buttons, each named under its icon, with its key on hover.
	var names: Array[String]=["Build","Crew","Orders","Business","Menu"]
	check(hud.top_buttons.size()==5,"the strip has five icon buttons")
	for index in hud.top_buttons.size():
		var button: Button=hud.top_buttons[index]
		check(button.icon!=null and button.text==names[index],"%s shows an icon and its name" % names[index])
		check(button.tooltip_text.begins_with(names[index]),"%s names itself on hover: %s" % [names[index],button.tooltip_text])
		if "accessibility_name" in button: check(str(button.get("accessibility_name")).begins_with(names[index]),"%s has an accessible name" % names[index])
	check(game.play_button.icon!=null and game.play_button.text.contains("[Space]"),"Run shows its icon and its key")
	check(not game.floor_tools.visible and not hud.overlay_box.visible and not hud.walls_box.visible,"Manage, the lens tabs and the walls row are gone")
	for pair in [["Build","(B)"],["Crew","(P)"],["Orders","(O)"],["Business","(U)"],["Menu","(Esc)"]]:
		check(hud.top_buttons[names.find(pair[0])].tooltip_text.contains(pair[1]),"%s shows its key %s on hover" % pair)
	check(not game.speed_picker.visible and hud.speed_chip.text=="1×","speed shows as one chip at 1×")
	hud.speed_chip.pressed.emit()
	await settle()
	check(game.speed_picker.get_selected_id()==4 and hud.speed_chip.text=="4×","the speed chip cycles to 4×")
	for expected in [12,60,1]:
		hud.speed_chip.pressed.emit()
		check(game.speed_picker.get_selected_id()==expected and hud.speed_chip.text=="%d×" % expected,"the speed chip cycles to %d×" % expected)
	check(hud.rail_button("Machines")!=null and hud.rail_button("Build")==null,"the rail has Machines in place of Build")
	await strip_checks(Vector2i(1440,900))
	# The second row lives in the business desk and the order book.
	for button in [game.receiving_button,game.warehouse_button,game.shipping_button,game.safety_button]+game.optional_toolbar.slice(1):
		check(game.business_panel.is_ancestor_of(button),"%s moved into the business desk" % button.get_meta("source_text",button.name))
	check(game.orders_drawer.has(game.release_rule_button) and game.orders_drawer.has(game.priorities_button),"Release rule and Shift priorities belong to the order book")
	game.open_floor_drawer("orders")
	await settle()
	var drawer_rect: Rect2=game.orders_drawer[0].get_global_rect()
	for button in [game.release_rule_button,game.priorities_button]:
		check(button.is_visible_in_tree() and drawer_rect.encloses(button.get_global_rect()),"%s shows inside the open order book" % button.text)
	check(not hud.goals_box.visible,"the job ticket hides at once under the open order book")
	game.set_floor_drawer("",false)
	# The Lenses rail button replaces Zones and lists the views and clearance.
	check(hud.rail_button("Lenses")!=null and hud.rail_button("Zones")==null,"the rail has Lenses in place of Zones")
	hud.rail_button("Lenses").pressed.emit()
	await settle()
	check(hud.lens_menu.visible and hud.lens_menu.item_count==game.FLOOR_VIEWS.size()+10,"Lenses lists three titles, every floor view, walls, clearance, the safety walk, the claim check, the energy walk, the 3D floor and first person")
	var titles: Array=range(hud.lens_menu.item_count).filter(func(index): return hud.lens_menu.is_item_separator(index)).map(func(index): return hud.lens_menu.get_item_text(index))
	check(titles==["Views","Lenses","Activities"] and hud.lens_menu.get_item_index(102)<0,"in three groups, without the model drafts (G-040, G-043): %s" % [titles])
	game.shell.settings.set_value("gameplay","trainer_controls",true)
	hud.open_lens_menu()
	check(hud.lens_menu.get_item_index(102)>=0,"a trainer finds the model drafts there")
	game.shell.settings.set_value("gameplay","trainer_controls",false)
	hud.lens_menu.id_pressed.emit(2)
	await settle()
	check(game.floor_view==2 and hud.rail_button("Lenses").theme_type_variation=="RailButtonOn","choosing a lens switches the view and marks the rail button")
	hud.lens_menu.hide()
	game.set_floor_view(0)
	# A badge sits on the icon's corner and the caption stays empty.
	game.update_attention(game.orders_toggle,"Orders",3,"Orders needing attention appear first.","Search and inspect active orders.")
	game.place_alert_badges()
	await settle()
	var badge: Control=game.alert_badge(game.orders_toggle)
	check(badge!=null and badge.visible,"Orders shows a badge")
	if badge!=null:
		var spot: Rect2=badge.get_global_rect()
		var face: Rect2=game.orders_toggle.get_global_rect()
		check(spot.position.y<face.position.y+4 and spot.end.x>face.end.x-4,"the badge sits on the icon's top-right corner")
	hud.sync()
	check(game.orders_toggle.text=="Orders" and game.orders_toggle.tooltip_text.contains("attention"),"Orders keeps its name and explains its badge on hover")
	game.update_attention(hud.rail_button("Machines"),"Machines",2,"Machines needing attention appear first.","Inspect machines and their queues.")
	game.place_alert_badges()
	await settle()
	check(game.alert_badge(hud.rail_button("Machines"))!=null,"the rail's Machines button carries the machine badge")
	var rail: Rect2=hud.rail_button("Machines").get_global_rect()
	var mark: Rect2=game.alert_badge(hud.rail_button("Machines")).get_global_rect()
	check(mark.position.x>=rail.end.x-10 and mark.position.y<rail.position.y+8 and is_equal_approx(rail.size.x,hud.rail_button("Select").size.x),"G-028: the machine badge hangs on the corner, off the icon and the word: %s on %s" % [mark,rail])
	game.update_attention(hud.rail_button("Machines"),"Machines",0,"","Inspect machines and their queues.")
	game.update_attention(game.orders_toggle,"Orders",0,"","Search and inspect active orders.")
	# Panels dock: one at a time, with the worker card and drawers.
	game.report_dialogs.show_report()
	await settle()
	game.hud_panels.open_business()
	await settle()
	check(game.business_panel.visible and not game.report_panel.visible,"opening the business desk closes the report")
	game.select_worker(0)
	await settle()
	check(not game.business_panel.visible and hud.worker_card.visible,"selecting a worker closes the business desk")
	game.report_dialogs.show_report()
	await settle()
	check(game.selected_worker==-1 and not hud.worker_card.visible,"opening the report closes the worker card")
	game.open_floor_drawer("orders")
	await settle()
	check(not game.report_panel.visible and game.active_drawer=="orders","opening the order book closes the report")
	game.set_floor_drawer("",false)
	game.open_floor_drawer("orders")
	await settle()
	game.hud_panels.open_business()
	await settle()
	check(game.business_panel.visible and game.active_drawer.is_empty() and not game.orders_drawer[0].is_visible_in_tree(),"opening the business desk closes the order book")
	game.business_panel.hide()
	await workspace_journey()
	# #323: a panel opens at its top.
	game.hud_panels.open_business()
	await settle(4)
	check(game.business_scroll.scroll_vertical==0 and hud.floor_reports.is_visible_in_tree(),"the business desk opens at its top with the floor reports in view")
	game.business_panel.hide()
	if DisplayServer.get_name()=="headless":
		root.size=Vector2i(1024,640)
		await settle(3)
		await strip_checks(Vector2i(1024,640))
		root.size=Vector2i(1440,900)
	await spanish_captions()
	if failures.is_empty():
		print("PASS: the top strip shows five labelled icon buttons with keys on hover and speed buttons, Machines sits on the rail, the second row lives in the business desk and order book, Lenses lists the views, badges sit on icon corners and floor panels dock one at a time.")
	quit(1 if not failures.is_empty() else 0)

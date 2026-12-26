extends "res://tests/test_case.gd"
## #289: every menu page has one Back button at the top left of its card, and it goes where Escape goes.

const L=preload("res://game/ui/localization.gd")

var game

func settle(frames: int=2) -> void:
	for frame in frames: await process_frame

## Opens a page, checks its Back sits at the card's top left, presses it and checks where it lands.
func back_from(open: Callable, page: String, expected: String) -> void:
	var shell=game.shell
	open.call()
	await settle()
	check(shell.screen==page,"%s opens (screen %s)" % [page,shell.screen])
	var back: Button=shell.back_button
	check(back.is_visible_in_tree(),"%s shows Back" % page)
	var card: Rect2=shell.shell_panel.get_global_rect()
	var spot: Rect2=back.get_global_rect()
	check(spot.position.x-card.position.x<40.0 and spot.position.y-card.position.y<40.0,"%s puts Back at the card's top left (%s in %s)" % [page,spot,card])
	check(spot.end.y<=shell.heading.get_global_rect().position.y+1.0,"%s puts Back above the heading" % page)
	check(shell.menu_box.get_children().all(func(node): return not (node is Button and node.text=="Back")),"%s has no second Back in its list" % page)
	var actions: Array[Control]=[]
	shell.page_controls(shell.menu_box,actions)
	if not actions.is_empty():
		check(root.gui_get_focus_owner()!=back,"%s opens with focus on its first action, not Back" % page)
	back.pressed.emit()
	await settle()
	check(shell.screen==expected,"Back from %s reaches %s (screen %s)" % [page,expected,shell.screen])

## Each floor panel's Back sits at its bottom left, outside any scroll container, and closes the panel.
func panel_checks(window: Vector2i) -> void:
	var panels: Dictionary={"report":game.report_panel,"business":game.business_panel,"stock":game.inventory_panel,"crew":game.people_panel,
		"experiment":game.experiment_panel,"save":game.save_panel,"product":game.product_panel,"field guide":game.help_panel}
	for label in panels:
		var panel: Control=panels[label]
		for other in panels.values(): other.hide()
		panel.show()
		await settle(3)
		var pinned: Array=panel.find_children("*","Button",true,false).filter(func(b): return b.has_meta("pinned_back"))
		var back: Button=pinned[0] if pinned.size()==1 else null
		check(back!=null and panel.has_node("BackFrame") and panel.get_node("BackFrame").is_ancestor_of(back),"%s panel has a pinned Back at %s" % [label,window])
		if back==null: continue
		check(back.is_visible_in_tree(),"%s Back is visible at %s" % [label,window])
		var node: Node=back.get_parent()
		var scrolled: bool=false
		while node!=panel:
			scrolled=scrolled or node is ScrollContainer
			node=node.get_parent()
		check(not scrolled,"%s Back is outside the scrolling content at %s" % [label,window])
		var box: Rect2=panel.get_global_rect()
		var spot: Rect2=back.get_global_rect()
		check(spot.position.x-box.position.x<40.0 and box.end.y-spot.end.y<40.0 and spot.end.y<=box.end.y+1.0,"%s Back sits at the panel's bottom left at %s (%s in %s)" % [label,window,spot,box])
		check(spot.size.x<box.size.x*0.7,"%s Back keeps to the left instead of filling the row at %s" % [label,window])
		back.pressed.emit()
		await settle()
		check(not panel.visible,"%s Back closes the panel at %s" % [label,window])
	for other in panels.values(): other.hide()

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var shell=game.shell
	shell.open_title()
	await settle()
	check(not shell.back_button.visible,"the title screen has no Back")
	await back_from(func(): shell.open_door("Play"),"door_Play","title")
	shell.open_door("Play")
	await back_from(shell.open_campaign,"campaign","door_Play")
	await back_from(shell.open_casual_start,"casual_start","door_Play")
	shell.open_casual_start()
	await back_from(shell.open_seeded_challenge,"seeded_challenge","casual_start")
	await back_from(shell.open_load,"load","title")
	await back_from(shell.open_credits,"credits","title")
	await back_from(shell.open_settings,"settings","title")
	for page in [["display",shell.open_display_settings],["audio",shell.open_audio_settings],["controls",shell.open_controls]]:
		shell.open_settings()
		await back_from(page[1],page[0],"settings")
	shell.open_seeded_challenge()
	await settle()
	shell.close_menu()
	await settle()
	check(shell.screen=="casual_start","Escape from the seeded challenge returns to Casual Factory")
	game.launch_business(1)
	await settle()
	shell.open_pause()
	await settle()
	check(shell.back_button.is_visible_in_tree(),"the pause menu shows Back")
	shell.back_button.pressed.emit()
	await settle()
	check(not shell.is_open(),"Back in the pause menu resumes the shift")
	L.select_locale("es")
	shell.open_pause()
	await settle()
	check(String(TranslationServer.translate(shell.back_button.text))=="Volver","Back reads Volver in Spanish")
	shell.close_menu()
	L.select_locale("en")
	for window in [Vector2i(1440,900),Vector2i(1024,640)]:
		if DisplayServer.get_name()=="headless": root.size=window
		await panel_checks(window)
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	if failures.is_empty():
		print("PASS: every menu page has one Back at the card's top left that goes where Escape goes, the title has none, Back resumes from pause, and every floor panel keeps Back at its bottom left outside its scrolling content.")
	quit(1 if not failures.is_empty() else 0)

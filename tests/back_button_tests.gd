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
	await back_from(shell.open_new_game,"new","title")
	shell.open_new_game()
	await back_from(shell.open_campaign,"campaign","new")
	await back_from(shell.open_casual_start,"casual_start","title")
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
	if failures.is_empty():
		print("PASS: every menu page has one Back at the card's top left that goes where Escape goes, the title has none, and Back resumes from pause.")
	quit(1 if not failures.is_empty() else 0)

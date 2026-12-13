extends "res://tests/test_case.gd"
func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 4: await process_frame
	game.shell.close_menu()
	game.launch_business(1)
	game.hud_panels.open_people(0)
	for i in 3: await process_frame
	var panels=game.session_panels
	panels.profile_switch.button_pressed=true
	panels.worker_arrows[1].pressed.emit()
	var target=game.model.s.workers[1].name
	var button=panels.profile.get_child(-1)
	check(button.text.contains(target),"selected worker owns comparison")
	var cash=game.model.s.cash
	var now=game.model.s.minute
	button.pressed.emit()
	for i in 3: await process_frame
	check(game.report_panel.visible and game.report_text.text.contains(target),"comparison opens for selected worker")
	check(game.model.s.cash==cash and game.model.s.minute==now,"forecast does not advance or charge live shift")
	game.report_panel.hide()
	game.people_panel.hide()
	game.report_dialogs.show_report()
	var action=panels.report_header.get_node("ShiftStamp")
	action.button_pressed=true
	check(panels.story.visible and panels.story.get_child_count()>2,"empty delivery view")
	action.button_pressed=false
	check(panels.report_home.visible and not panels.story.visible,"overview restored")
	if failures.is_empty(): print("PASS: profile selection, training comparison, live time and cash preserved, empty history, return to overview")
	else:
		for f in failures: printerr("FAIL: "+f)
	game.queue_free()
	for i in 4: await process_frame
	quit(0 if failures.is_empty() else 1)

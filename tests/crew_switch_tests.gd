extends "res://tests/test_case.gd"
func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 4: await process_frame
	game.shell.close_menu()
	game.launch_business(1)
	game.hud_panels.open_people(0)
	for i in 3: await process_frame
	var staff: Array=game.model.s.workers
	var panel=game.session_panels
	panel.worker_arrows[0].pressed.emit()
	check(game.people_roster.selected==staff.size()-1,"previous wraps")
	panel.worker_arrows[1].pressed.emit()
	check(game.people_roster.selected==0,"next wraps")
	panel.worker_arrows[1].pressed.emit()
	check(game.people_roster.selected==1 and game.people_roster.text.contains(staff[1].name),"selected identity")
	var now: int=game.model.s.minute
	var old: int=staff[0].get("break_until",0)
	game.people_panel.find_child("PaidBreak",true,false).pressed.emit()
	check(staff[1].get("break_until",0)==now+12 and staff[0].get("break_until",0)==old,"break went only to selected worker")
	check(game.people_roster.selected==1,"refresh retains selection")
	if failures.is_empty(): print("PASS: crew navigation wraps both ways, identity switches, paid break targets selected worker, selection survives refresh")
	else:
		for f in failures: printerr("FAIL: "+f)
	game.queue_free()
	for i in 4: await process_frame
	quit(0 if failures.is_empty() else 1)

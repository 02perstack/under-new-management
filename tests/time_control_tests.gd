extends "res://tests/test_case.gd"
## #429: a new session never inherits a speed, the clock stops at the first important moment, later stops
## follow the player's choice, and the advance control names where it stops.

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	new_sessions_start_at_1x(game)
	first_moment_pauses_then_follows_choice(game)
	the_clock_stops_in_play(game)
	first_shift_waits_for_first_overdue_promise(game)
	overdue_ids_pause(game)
	game.queue_free()
	await process_frame
	check(checks>10,"every section ran")
	if failures.is_empty(): print("PASS: time controls (%d checks)" % checks)
	quit(0 if failures.is_empty() else 1)

func fast(game) -> void:
	game.speed_picker.select(game.speed_picker.get_item_index(60))
	game.set_speed(60)

func new_sessions_start_at_1x(game) -> void:
	for friday in [true,false]:
		fast(game)
		game.reset_shift(friday)
		check(game.speed==1 and game.speed_picker.get_selected_id()==1 and not game.running,"a new scenario starts paused at 1x")
	fast(game)
	game.restart()
	check(game.speed==1,"a restart starts at 1x")
	fast(game)
	game.restore_save_data({"current":game.model.s.duplicate(true)})
	check(game.speed==1 and not game.running,"a loaded save starts paused at 1x")

func first_moment_pauses_then_follows_choice(game) -> void:
	game.reset_shift(false)
	var before: Dictionary=game.alert_snapshot()
	check(game.pause_reason(before).is_empty(),"a quiet minute never pauses")
	for kind in [["late","deadlines"],["faults","critical"],["incidents","critical"],["orders","commitments"]]:
		var earlier: Dictionary=before.duplicate()
		earlier[kind[0]]-=1
		game.decision_seen=false
		check(game.pause_reason(earlier)==game.PAUSE_MESSAGES[kind[1]],"the first %s pauses" % kind[0])
		check(game.pause_reason(earlier).is_empty(),"a later %s does not pause unless chosen" % kind[0])
		game.shell.settings.set_value("time",kind[1],true)
		check(game.pause_reason(earlier)==game.PAUSE_MESSAGES[kind[1]],"a chosen %s pauses every time" % kind[0])
		game.shell.settings.set_value("time",kind[1],false)

func the_clock_stops_in_play(game) -> void:
	game.reset_shift(true)
	fast(game)
	game.toggle_run()
	var frames: int=0
	while game.running and frames<2000:
		frames+=1
		game._process(0.1)
	var minute: int=game.model.s.minute
	check(not game.running and game.decision_seen and not game.session_ended(),"Friday Rush at 60x stops before the shift ends (minute %d)" % minute)
	var next_order: int=game.next_scheduled_order()
	if next_order>=0:
		game.refresh()
		check("(" in game.game_menu.get_popup().get_item_text(7),"the advance control names its destination")

## #429 criterion 5 and Stage 57: an untouched First Shift holds all 8 orders and no decision until its first promise
## passes due undelivered. Order 01 is due at 65, so the clock stops at minute 66 from the overdue order ids, before the
## delivered-late counter moves (order 01 ships late at 71). The waiting before it needs no skip control.
func first_shift_waits_for_first_overdue_promise(game) -> void:
	game.reset_shift(false)
	check(game.model.s.jobs.size()==8 and game.model.s.minute==0,"the First Shift opens with its 8 orders at minute 0")
	fast(game)
	game.toggle_run()
	var frames: int=0
	while game.running and frames<4000:
		frames+=1
		game._process(0.1)
	check(game.model.s.minute==66 and not game.running and int(game.model.s.late)==0 and game.alert_snapshot().overdue==[0],
		"the untouched First Shift first stops at minute 66, when order 01 passes due undelivered (minute %d)" % game.model.s.minute)
	check(game.status.text==game.PAUSE_MESSAGES["deadlines"],"the stop says why: "+game.status.text)

## Stage 57: a newly overdue order id pauses; one already overdue does not count again.
func overdue_ids_pause(game) -> void:
	game.reset_shift(false)
	var earlier: Dictionary=game.alert_snapshot()
	game.decision_seen=false
	game.shell.settings.set_value("time","deadlines",true)
	var job: Dictionary=game.model.s.jobs[3]
	var due: int=job.due
	job.due=-1
	check(game.pause_reason(earlier)==game.PAUSE_MESSAGES["deadlines"],"an order passing due undelivered pauses")
	earlier.overdue=[3]
	check(game.pause_reason(earlier).is_empty(),"an order already overdue does not pause again")
	job.due=due
	game.shell.settings.set_value("time","deadlines",false)

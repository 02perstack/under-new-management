extends "res://tests/test_case.gd"
## #436: every case of the introductory session reopens in the same opening state, the session's one decision
## comparison works from the start of shift 1, and the instructor's debrief timeline stays out of ordinary play.

const Replay=preload("res://game/sim/decision_replay.gd")
const Debrief=preload("res://game/ui/session_debrief.gd")
const Moment=preload("res://game/ui/decision_moment_ui.gd")
const L=preload("res://game/ui/localization.gd")
const Record=preload("res://game/sim/learner_record.gd")

func source(file: String) -> String:
	return FileAccess.get_file_as_string("res://Training/%s.json" % file)

func opened(file: String):
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(game.start_workplace_case(source(file)).is_empty(),file+" loads")
	await process_frame
	return game

func disturb(game) -> void:
	game.model.buy_material(0,0)
	game.model.place(1,Vector2i(5,6))
	for minute in 40: game.model.tick()

func link(game, text: String) -> Button:
	for node in game.report_panel.find_children("*","Button",true,false):
		if node.text==text and not node.is_queued_for_deletion(): return node
	return null

func resets() -> void:
	for file in Debrief.SESSION:
		var game=await opened(file)
		var opening: String=Replay.identity(game.model.s)
		disturb(game)
		check(Replay.identity(game.model.s)!=opening,file+" changes when played")
		game.restart()
		check(Replay.identity(game.model.s)==opening,file+": Restart returns the opening state")
		disturb(game)
		check(game.start_workplace_case(source(file)).is_empty() and Replay.identity(game.model.s)==opening,file+": loading it again returns the opening state")
		game.queue_free()
		await process_frame
		var other=await opened(file)
		check(Replay.identity(other.model.s)==opening,file+": a new start of the game returns the opening state")
		other.queue_free()
		await process_frame

## The comparison the session asks for: mark shift 1 before acting, keep the plan, then buy a machine. The ready-made
## choice puts it beside the existing one (#1342); the session contrasts that with a machine placed in a far corner.
func comparison() -> void:
	var game=await opened(Debrief.SESSION[0])
	var moment: Dictionary=Replay.bookmark(game.model,"hold",game.model.SHIFT_LENGTH)
	var result: Dictionary=Replay.replay(moment,"machine")
	check(result.comparable and not result.identical,"both choices run the same minutes and differ")
	var held=result.recorded.model
	var bought=result.alternative.model
	check(bought.on_time()>held.on_time(),"the ready-made machine delivers more on time")
	check(game.model.place(1,Vector2i(0,0)).begins_with("Layout updated"),"the learner places a machine in the far corner")
	while not game.model.shift_ended(): game.model.tick()
	check(game.model.on_time()==held.on_time() and game.model.s.cash<held.s.cash,"a machine in the far corner costs money and delivers no more on time")
	print("  shift 1: keep the plan %d on time, ready-made machine %d, machine at (0,0) %d" % [held.on_time(),bought.on_time(),game.model.on_time()])
	game.queue_free()
	await process_frame

func debrief() -> void:
	var game=await opened(Debrief.SESSION[0])
	var caption: String=L.t("Export debrief timeline")
	game.shell.settings.set_value("gameplay","trainer_controls",false)
	game.show_report()
	await process_frame
	check(link(game,caption)==null,"ordinary play has no instructor export")
	game.shell.settings.set_value("gameplay","trainer_controls",true)
	Moment.write({"moment":Replay.bookmark(game.model,"hold",220),"choices":[],"expectation":"Assembly will keep up","ghost":null,"opening_shift":{}})
	check(game.model.place(1,Vector2i(5,6)).begins_with("Layout updated"),"a decision is made")
	# The report counts a shift as ended only when its Ghost has ended too.
	while not game.model.shift_ended(): game.model.tick()
	while not game.ghost.shift_ended(): game.ghost.tick()
	game.show_report()
	await process_frame
	check(link(game,caption)!=null,"trainer controls offer the export")
	var record=Record.new()
	record.load_record()
	var attempt: Dictionary=record.data.attempts.back() if not record.data.attempts.is_empty() else {}
	check(attempt.get("case_version")==Debrief.version_of(source(Debrief.SESSION[0])) and attempt.get("game_version")==str(ProjectSettings.get_setting("application/config/version")),"the learner record carries game and case versions")
	var text: String=Debrief.text(game)
	var version: String=Debrief.version_of(source(Debrief.SESSION[0]))
	for part in [str(ProjectSettings.get_setting("application/config/version")),version,"Assembly will keep up","## What was known at the start",
		"## Shift log, in order","minute 0, Installed Assembly","Orders on time: %d of 8" % game.model.on_time(),"Bought a machine"]:
		check(text.contains(part),"the timeline has: "+part)
	check(not text.contains("began Assembly."),"process starts are left out")
	check(not Debrief.routine("Ren began supervised Assembly practice with Mara.",game.model.TYPES),"a supervised practice decision stays in")
	check(text.find("## What was expected")<text.find("Installed Assembly"),"the expectation comes before what was done")
	check(not text.contains("picked up the batch") and text.contains("Order 01 delivered"),"routine handling is left out, order results stay")
	game.shell.settings.set_value("gameplay","trainer_controls",false)
	DirAccess.remove_absolute(Moment.PATH)
	game.queue_free()

func run() -> void:
	await resets()
	await comparison()
	await debrief()
	if failures.is_empty():
		print("PASS: session cases reset to the same opening, shift 1 comparison, instructor debrief timeline (%d checks)" % checks)
		quit(0)
	else:
		quit(1)

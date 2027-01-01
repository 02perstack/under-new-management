extends "res://tests/test_case.gd"
## ACC-317/ACC-318 (#141, #142): a finished run writes one attempt to the learner record, and the scoring screen
## stores a rubric result with it. Process score stays separate from the game outcome; not assessed stays null.

const L=preload("res://game/ui/localization.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Leadership=preload("res://game/sim/leadership_cases.gd")

func link(game, text: String) -> Button:
	for node in game.report_links.get_children():
		if node is Button and node.text.begins_with(text): return node
	return null

## ACC-6401 (#1797): the supervised route of docs/CLASSROOM.md, by the buttons it names. The assessor scores the same run again;
## the first assessment stays, the latest one counts, and the file for the instructor holds both.
func correction(game) -> void:
	var guide: String=FileAccess.get_file_as_string("res://docs/CLASSROOM.md").get_slice("## Record an assessed result in a supervised room",1).get_slice("\n## ",0)
	for button in ["Back to shift results","Score this run (process rubric)"]:
		check(guide.contains("**%s**" % button) and link(game,button)!=null,"ACC-6401: the guide and the game both name \"%s\"" % button)
		link(game,button).pressed.emit()
	for tap in 2: link(game,"Problem identification").pressed.emit() # 2, then not scored, then 0
	check(guide.contains("**Save this assessment to the learner record**"),"ACC-6401: the guide names the button that saves")
	link(game,"Save this assessment to the learner record").pressed.emit()
	check(guide.contains("**Export learner record**") and link(game,"Export learner record")!=null,"ACC-6401: the file for the instructor is one button away")
	var record=Record.new()
	record.load_record()
	var run_now: Dictionary=JSON.parse_string(record.export_text()).attempts[0]
	check(run_now.assessments.size()==2 and int(run_now.assessments[0].total)==100 and int(run_now.assessments[1].total)==85 and run_now.process_score==run_now.assessments[1].total,"ACC-6401: a correction counts and the first assessment stays: %s" % [run_now.assessments])
	check(run_now.assessments.all(func(entry): return not str(entry.at).is_empty() and entry.keys().size()==4),"ACC-6401: levels, total, count and time, and no name of the assessor, as the guide says")
	check(guide.contains("The game does not record who the assessor was"),"ACC-6401: the guide says so")

func run() -> void:
	L.install()
	L.select_locale("en")
	if FileAccess.file_exists("user://learner_record.json"): DirAccess.remove_absolute("user://learner_record.json")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.settings.set_value("gameplay","trainer_controls",true)
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/first-shift-away.json")).is_empty(),"a workshop shift starts")
	game.show_report()
	check(link(game,"Score this run")==null and Record.new().load_record()=="" and Record.new().data.attempts.is_empty(),"nothing is recorded while the run is open")
	while not game.session_ended():
		game.model.tick()
		if game.ghost!=null and not game.ghost.shift_ended(): game.ghost.tick()
	game.show_report()
	game.show_report()
	var record=Record.new()
	check(record.load_record()=="" and record.data.attempts.size()==1,"a finished run writes exactly one attempt however often the report is opened")
	var attempt: Dictionary=record.data.attempts[0]
	check(attempt.status=="completed" and attempt.process_score==null and attempt.competency.verified==false,"it starts not assessed, unverified")
	check(attempt.outcome_score==null or attempt.outcome_score is float,"the game outcome is stored on its own")
	var scoring: Button=link(game,"Score this run")
	check(scoring!=null,"the finished report offers the scoring screen")
	scoring.pressed.emit()
	check(game.report_text.text.contains("pending") and game.report_text.text.contains("never mixed"),"an unassessed run shows pending, not zero")
	for round in 3: # tap every criterion three times: not assessed -> 0 -> 1 -> 2
		for c in ["Problem identification","Evidence collection","Interpretation","Risk awareness","Decision justification","Execution","Measurement","Follow-up","Reflection"]:
			link(game,c).pressed.emit()
	check(game.report_text.text.contains("Process score: 100/100"),"all criteria at level 2 give a process score of 100")
	link(game,"Save this assessment").pressed.emit()
	record=Record.new()
	record.load_record()
	check(record.data.attempts.size()==1 and record.data.attempts[0].process_score==100.0 and record.data.attempts[0].assessments.size()==1,"the rubric result is stored with the run, not as a new attempt")
	check(game.report_text.text.contains("process score 100/100"),"the learner record screen shows it apart from the game outcome")
	correction(game)
	game.reset_shift(false)
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/first-shift-away.json")).is_empty(),"a second run starts")
	while not game.session_ended():
		game.model.tick()
		if game.ghost!=null and not game.ghost.shift_ended(): game.ghost.tick()
	game.show_report()
	record=Record.new()
	record.load_record()
	check(record.data.attempts.size()==2 and record.data.attempts[1].process_score==null,"the next finished run adds a second attempt across the same record")
	# #111: the shift-start case carries huddle, stop-work and handover, and its debrief reports what was left off
	var result: Dictionary=Leadership.run_short("shift_start_stop_handover")
	check(result.get("complete",false) and result.valid,"the shift-start case runs every decision (refused: %s)" % str(result.get("refused")))
	check(result.debrief.process.contains("1 huddle") and result.debrief.process.contains("1 machine") and result.debrief.process.contains("custody|0|"),"the debrief names the huddle, the stop and the omitted handover fact")
	if failures.is_empty(): print("PASS: run record %d checks: ACC-317 attempts written from finished runs, ACC-318 scoring screen stores rubric, ACC-6401 supervised route, ACC-310 shift-start case." % checks)
	quit(0 if failures.is_empty() else 1)

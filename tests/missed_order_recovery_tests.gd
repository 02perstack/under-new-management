extends "res://tests/test_case.gd"
## #431: a missed order is traced to its recorded wait and order record, then two responses are offered with
## what each keeps. Wording is factual: neither is the only answer, and the original due minute is not rewritten.

const Insights=preload("res://game/ui/report_insights.gd")
const L=preload("res://game/ui/localization.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	var model=game.model
	assert(Insights.recovery(model,true)=="","nothing is late at minute 0, so there is no recovery block")
	var job: Dictionary=model.s.jobs.filter(func(j): return not j.has("component_for"))[0]
	job.due=5
	for minute in range(40): model.tick()
	var late: Dictionary=Insights.worst_late(model)
	assert(not late.is_empty(),"an order due at minute 5 is late by minute 40")
	var before: Dictionary=late.duplicate(true)
	var text: String=Insights.recovery(model,true)
	# Criterion 1: the missed promise names the order, its original due minute and what the record holds.
	assert(text.contains("was due at "+L.clock(int(late.due))),text)
	var end: String="delivered at "+L.clock(int(late.finished)) if late.status=="Delivered" else "still open at "+L.clock(int(model.s.minute))
	assert(text.contains(end),text)
	assert(text.contains("Recorded wait: %s" % preload("res://game/ui/localization.gd").duration(int(late.wait))),text)
	for line in late.get("trace",[]).slice(-4): assert(text.contains(L.dynamic(str(line))),"order record line missing: "+str(line))
	if late.status!="Delivered": assert(text.contains(L.dynamic(model.reason(late))),text)
	# Criterion 2: two responses, each stating what it keeps, and neither claimed as the only answer.
	assert(text.contains("Continue with this plan:") and text.contains("original due minute"),text)
	assert(text.contains("Try another plan: Replay this shift") and text.contains("previous attempt"),text)
	assert(text.contains("not the only ones"),text)
	for word in ["fail","blame","should have","you must","mistake"]: assert(not text.to_lower().contains(word),"shaming word: "+word)
	# Without an opening snapshot the replay is not promised.
	var stuck: String=Insights.recovery(model,false)
	assert(stuck.contains("cannot be replayed") and not stuck.contains("Replay this shift starts"),stuck)
	# Reading the record never changes it.
	assert(late==before,"recovery() changed the order")
	await retry_keeps_what_it_says(game)
	await retry_without_a_business(game)
	print("PASS: missed order recovery")
	quit()

## #431 criteria 2-4: a new campaign, a missed order, a save and load, then the retry itself. Each kept and lost
## item on the screen is checked against the state after the retry.
func retry_keeps_what_it_says(game) -> void:
	game.launch_business(0,false)
	var opening: Dictionary=game.opening_shift.duplicate(true)
	assert(not opening.is_empty(),"a new campaign has a retry point")
	var model=game.model
	assert(not model.s.jobs.is_empty(),"the first shift has orders")
	var job: Dictionary=model.s.jobs.filter(func(j): return not j.has("component_for"))[0]
	job.due=int(opening.minute)+5
	model.set_factory_finish(1)
	assert(model.s!=opening,"the player changed something after the retry point")
	for minute in range(3000):
		if game.session_ended(): break
		model.tick()
		if game.ghost!=null: game.ghost.tick()
	assert(game.session_ended(),"the shift ends")
	game.report_dialogs.show_report()
	var shown: String=game.report_text.text
	var late: Dictionary=Insights.worst_late(model)
	assert(not late.is_empty(),"the order was missed")
	var result: Dictionary=Insights.attempt(model)
	# Criterion 2: each response cites the shift's record.
	assert(shown.contains("On record for this option: %d on time, %d missed, %s cash at %s." % [int(result.on_time),int(result.late),L.money(int(result.cash)),L.clock(int(result.minute))]),shown)
	assert(shown.contains("On record for this option: %s waited %s." % [L.job(late.name),L.duration(int(late.wait))]),shown)
	# Criterion 3: the retry point and its limits are stated before the player chooses.
	assert(shown.contains("RETRY POINT: the opening of this shift, %s, with %s cash." % [L.clock(int(opening.minute)),L.money(int(opening.cash))]),shown)
	assert(shown.contains("Kept: this attempt's result (%d on time, %d missed) as your previous attempt, its entry in your learner record, and your saves in slots 1 to 3. The autosave is replaced as you play the replay." % [int(result.on_time),int(result.late)]),shown)
	assert(shown.contains("Lost: everything after %s," % L.clock(int(opening.minute))),shown)
	var record=LearnerRecord.new()
	record.load_record()
	var recorded: String=JSON.stringify(record.data)
	assert(game.report_dialogs.recorded_attempt!="" and recorded.contains(game.report_dialogs.recorded_attempt),"the attempt is in the learner record")
	# Criterion 4, across save and load: the retry point and the promises survive the file.
	assert(game.save_game(1),"the finished shift saves")
	var file: String=FileAccess.get_md5(game.slot_paths(1)[0])
	game.reset_shift(false)
	game.load_game(1)
	assert(game.session_ended(),"the loaded shift is the finished one")
	game.report_dialogs.show_report()
	assert(game.report_text.text.contains("RETRY POINT: the opening of this shift, %s, with %s cash." % [L.clock(int(opening.minute)),L.money(int(opening.cash))]),"the retry point is stated after a load")
	assert(game.report_replay.visible)
	var expected: Dictionary=game.opening_shift.duplicate(true)
	game.report_replay.pressed.emit()
	await process_frame
	# Lost: minute, cash, changes made after the opening, the order records.
	assert(game.model.s==expected,"the retry is exactly the saved opening state")
	assert(int(game.model.s.minute)==int(opening.minute) and int(game.model.s.cash)==int(opening.cash))
	assert(game.model.s.get("factory_finish")==opening.get("factory_finish") and not game.session_ended())
	assert(game.model.s.jobs.size()==opening.jobs.size() and Insights.worst_late(game.model).is_empty())
	# Kept: previous attempt, learner record, saved game.
	var kept: Dictionary=game.shell.previous_attempt(game.model)
	for key in ["on_time","late","cash","minute"]: assert(int(kept[key])==int(result[key]),key)
	var after=LearnerRecord.new()
	after.load_record()
	assert(JSON.stringify(after.data)==recorded,"the retry leaves the learner record as it was")
	assert(FileAccess.get_md5(game.slot_paths(1)[0])==file,"the retry leaves the saved game as it was")
	game.load_game(1)
	assert(game.session_ended() and int(game.model.s.cash)==int(result.cash),"the saved attempt still opens")

## The first lesson has an opening but no business; Friday Rush has no opening and starts at minute 24.
func retry_without_a_business(game) -> void:
	game.shell.start_guide()
	await process_frame
	var opening: Dictionary=game.opening_shift.duplicate(true)
	assert(not opening.is_empty() and not game.model.s.has("business"))
	finish(game)
	game.report_dialogs.show_report()
	assert(game.report_text.text.contains("RETRY POINT: the opening of this shift, 08:00,"),game.report_text.text)
	game.report_replay.pressed.emit()
	await process_frame
	assert(game.model.s==opening,"replaying the first lesson returns its own due dates and lesson")
	game.reset_shift(true)
	var from: int=int(game.model.s.minute)
	assert(from>0 and game.opening_shift.is_empty())
	finish(game)
	var shown: String=Insights.recovery(game.model,true)
	assert(shown.contains("the start of this scenario, %s." % L.clock(from)) and shown.contains("Lost: everything after %s," % L.clock(from)),shown)
	game.restart()
	assert(int(game.model.s.minute)==from)

func finish(game) -> void:
	for minute in range(5000):
		if game.session_ended(): break
		game.model.tick()
		if game.ghost!=null: game.ghost.tick()
	assert(game.session_ended())

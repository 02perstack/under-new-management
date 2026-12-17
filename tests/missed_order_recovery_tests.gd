extends "res://tests/test_case.gd"
## #431: a missed order is traced to its recorded wait and order record, then two responses are offered with
## what each keeps. Wording is factual: neither is the only answer, and the original due minute is not rewritten.

const Insights=preload("res://game/ui/report_insights.gd")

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
	assert(text.contains("was due at minute %d" % int(late.due)),text)
	var end: String="delivered at minute %d" % int(late.finished) if late.status=="Delivered" else "still open at minute %d" % int(model.s.minute)
	assert(text.contains(end),text)
	assert(text.contains("Recorded wait: %s" % preload("res://game/ui/localization.gd").duration(int(late.wait))),text)
	for line in late.get("trace",[]).slice(-4): assert(text.contains(str(line)),"order record line missing: "+str(line))
	if late.status!="Delivered": assert(text.contains(model.reason(late)),text)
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
	print("PASS: missed order recovery")
	quit()

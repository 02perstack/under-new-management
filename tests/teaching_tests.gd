extends "res://tests/test_case.gd"
## ACC-308 (#107): four-step teaching on supervised practice. Gain is per step, bounded by experience and
## workload; skipped steps leave the learner measurably slower later; qualification stays the one sign-off.

const Model=preload("res://game/sim/simulation.gd")
const Teaching=preload("res://game/sim/teaching.gd")
const Practice=preload("res://game/sim/supervised_practice.gd")
const Save=preload("res://game/sim/save_validation.gd")

func fixture() -> Model:
	var model=Model.new()
	model.s.release_paused=true
	return model

func learn(model: Model, steps: Array, advance_to: int=20) -> void:
	model.s.workers[0].skills=[1,2]
	check(Teaching.begin(model,0).contains("practice"),"teaching opens supervised practice")
	var elapsed: int=0
	for name in Teaching.STEPS:
		while elapsed<int(Teaching.START[name]) and elapsed<advance_to:
			model.tick()
			elapsed+=1
		if name in steps: check(Teaching.step(model,0,name).ok,"step "+name)

func run() -> void:
	var probe=fixture()
	var learner: Dictionary=probe.s.workers[0]
	check(not Teaching.step(probe,0,"prepare").ok,"a step needs begun teaching")
	probe.s.workers[0].skills=[1]
	Teaching.begin(probe,0)
	check(not Teaching.step(probe,0,"tryout").ok,"a later step cannot start early")
	check(not Teaching.step(probe,0,"nonsense").ok and not Teaching.step(probe,9,"prepare").ok,"unknown step or learner refused")
	check(Teaching.step(probe,0,"prepare").ok and not Teaching.step(probe,0,"prepare").ok,"a step counts once")
	check(int(Teaching.active_record(probe,0).gain)==15,"prepare alone is worth 15 points")
	check(not probe.available_for_assignment(learner,1) and Practice.is_active(learner),"practice reserves learner and mentor today (lost output)")

	var full=fixture()
	learn(full,Teaching.STEPS)
	var skipped=fixture()
	learn(skipped,["prepare","present","tryout"])   # no follow-up
	for m in [full,skipped]:
		for minute in 20: m.tick()
	var rf: Dictionary=Teaching.record_for(full,0,full.s.workers[0].practice.kind)
	var rs: Dictionary=Teaching.record_for(skipped,0,skipped.s.workers[0].practice.kind)
	check(int(rf.gain)==100-0 or int(rf.gain)==Teaching.capability_cap(full,0),"all four steps reach the capability cap (%d)" % rf.gain)
	check(int(rs.gain)<int(rf.gain) and Teaching.missing(rs)==["follow_up"],"skipping follow-up lowers capability (%d vs %d)" % [rs.gain,rf.gain])
	check(Teaching.slowdown_percent(rs)>Teaching.slowdown_percent(rf),"and leaves a larger slowdown (%d%% vs %d%%)" % [Teaching.slowdown_percent(rs),Teaching.slowdown_percent(rf)])
	check(full.sign_off_worker(0,1).contains("signed off") and skipped.sign_off_worker(0,1).contains("signed off"),"qualification is still the one sign-off, for both")

	# Save and reload keeps the record and rejects a crafted one.
	check(Save.check_state(full.s),"state with a teaching record validates: "+Save.problem(full.s)+" "+str(Model.broken_system(full.s)))
	var copy=full.copy_model()
	check(Teaching.record_for(copy,0,int(rf.kind)).gain==rf.gain,"copy keeps the record")
	copy.s.leadership.teach["0:%d" % int(rf.kind)].gain=500
	check(not Save.check_state(copy.s),"a crafted gain is rejected")
	# Delayed effect: the same independent batch costs more minutes after skipped steps; it ends after RAMP_BATCHES.
	for m in [full,skipped]: m.s.workers[0].station=0
	var kind_full: int=int(rf.kind)
	for m in [full,skipped]: m.s.stations[0].kind=kind_full
	var extra_full: int=Teaching.extra_minutes(full,0,40)
	var extra_skipped: int=Teaching.extra_minutes(skipped,0,40)
	check(extra_skipped>extra_full,"independent batch is slower after skipped steps (+%dm vs +%dm)" % [extra_skipped,extra_full])
	var total: int=extra_skipped
	for batch in Teaching.RAMP_BATCHES+3: total+=Teaching.extra_minutes(skipped,0,40)
	check(total==extra_skipped*Teaching.RAMP_BATCHES,"the cost lasts exactly %d batches (%d total)" % [Teaching.RAMP_BATCHES,total])

	# No teaching at all: the lowest capability is the largest slowdown, and cap shrinks with workload and inexperience.
	var untaught: Dictionary={"gain":0}
	check(Teaching.slowdown_percent(untaught)==Teaching.MAX_SLOWDOWN,"nothing taught costs the full slowdown")
	var tired=fixture()
	tired.s.workers[0].skills=[1]
	var cap_fresh: int=0
	Teaching.begin(tired,0)
	cap_fresh=Teaching.capability_cap(tired,0)
	tired.s.workers[0].wellbeing={"fatigue":900}
	check(Teaching.capability_cap(tired,0)<cap_fresh,"a tired learner's ceiling is lower")
	for step_name in Teaching.STEPS:
		while 20-int(tired.s.workers[0].practice.remaining)<int(Teaching.START[step_name]): tired.tick()
		Teaching.step(tired,0,step_name)
	check(int(Teaching.active_record(tired,0).gain)<=Teaching.capability_cap(tired,0),"gain never exceeds the ceiling")
	var assess: Dictionary=Teaching.assessment(tired,0)
	check(assess.process.contains("4 of 4") and assess.outcome.contains("capability") and assess.competency.begins_with("Not verified"),"process, outcome and competency are reported apart; no certification claimed")

	# Crew Clipboard screen: begin, then record a step; the log and panel text follow the model.
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	game.talk_to_worker(0)
	report_button(game,"Teach a job").pressed.emit()
	check(report_button(game,"Begin supervised teaching")!=null,"teaching screen offers to begin")
	report_button(game,"Begin supervised teaching").pressed.emit()
	check(report_button(game,"Prepare the learner")!=null,"teaching screen offers the steps")
	report_button(game,"Prepare the learner").pressed.emit()
	check(game.report_text.text.contains("1 of 4 steps") and game.report_text.text.contains("Not verified"),"screen shows process apart from competency")
	if failures.is_empty(): print("PASS: teaching %d checks: ACC-308 four-step teaching with per-step gain, a ceiling from experience and workload, and a delayed slowdown for skipped steps." % checks)
	quit(0 if failures.is_empty() else 1)

func report_button(game, prefix: String) -> Button:
	for child in game.report_links.get_children():
		if child is Button and child.text.begins_with(prefix): return child
	return null

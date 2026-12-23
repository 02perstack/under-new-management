extends "res://tests/test_case.gd"
## ACC-309 (#106): a difficult conversation is a logged decision with non-monotonic effects and a bounded
## per-worker trust/voice-safety record; repeated talks do not stack gains.

const Model=preload("res://game/sim/simulation.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Save=preload("res://game/sim/save_validation.gd")

func fixture(trust: int=50) -> Model:
	var model=Model.new()
	model.s.release_paused=true
	if trust!=50: Talk.trust_map(model)["0"]={"trust":trust,"voice":50,"clarity":0,"effect":0,"batches":0,"talks":[]}
	return model

func run() -> void:
	var model=fixture()
	check(not Talk.hold(model,9,"performance","listen_first").ok and not Talk.hold(model,0,"gossip","listen_first").ok and not Talk.hold(model,0,"performance","shout").ok,"bad worker, topic or approach refused")
	var before: Dictionary=Talk.state_for(model,0)
	var made: Dictionary=Talk.hold(model,0,"performance","listen_first")
	var after: Dictionary=Talk.state_for(model,0)
	check(made.ok and after.trust>before.trust and after.voice>before.voice and model.s.events[0].contains("trust +5"),"listening first raises trust and voice and the log says why")
	check(Talk.will_raise_problem(model,0),"voice at or above 40 means a problem will be raised")

	# Non-monotonic in firmness: the same forceful talk helps at high trust and backfires at low trust.
	var high=Talk.outcome("forceful",80,0,"performance")
	var low=Talk.outcome("forceful",30,0,"performance")
	check(high[3]<0 and low[3]>0 and low[1]<high[1],"forceful feedback speeds work at high trust but slows it and silences the worker at low trust")
	check(Talk.outcome("specific_firm",60,0,"performance")[2]>Talk.outcome("specific_gentle",60,0,"performance")[2] and Talk.outcome("specific_firm",20,0,"performance")[2]<Talk.outcome("specific_gentle",20,0,"performance")[2],"firm beats gentle only where trust exists")
	# Non-monotonic in dose: a first talk helps, a second helps less, a third reverses.
	var gains: Array=[0,1,2].map(func(n): return Talk.outcome("specific_firm",60,n,"performance"))
	check(gains[0][2]>=gains[1][2] and gains[1][0]<gains[0][0] and gains[2][0]<0 and gains[2][3]>0,"repeated feedback has diminishing then negative returns")
	var again=fixture()
	for n in 4: Talk.hold(again,0,"performance","specific_firm")
	check(int(Talk.state_for(again,0).clarity)<100 and Talk.state_for(again,0).talks.size()==4,"repeats are recorded and cannot stack clarity to the cap")
	for n in 12: Talk.hold(again,0,"performance","vague_praise")
	check(Talk.state_for(again,0).talks.size()<=Talk.MAX_TALKS and int(Talk.state_for(again,0).trust)<=100,"the record is bounded")

	# Delayed performance effect lasts a bounded number of batches and is never below zero minutes for 1-minute batches.
	var slow=fixture(30)
	Talk.hold(slow,0,"performance","forceful")
	check(Talk.extra_minutes(slow,0,10)>0,"a backfiring talk adds minutes to the next batch")
	for n in 10: Talk.extra_minutes(slow,0,10)
	check(Talk.extra_minutes(slow,0,10)==0,"and stops after %d batches" % Talk.EFFECT_BATCHES)
	var fast=fixture()
	Talk.hold(fast,0,"performance","listen_first")
	check(Talk.extra_minutes(fast,0,1)==0 and Talk.extra_minutes(fast,0,10)==-1,"a good talk saves at most a minute and never from a one-minute batch")

	# Attendance commitment: kept builds trust, broken costs more, and only once.
	var att=fixture()
	check(not Talk.follow_through(att,0,true).ok,"no commitment, nothing to follow up")
	Talk.hold(att,0,"attendance","specific_gentle")
	var t0: int=Talk.state_for(att,0).trust
	check(Talk.follow_through(att,0,false).ok and Talk.state_for(att,0).trust==t0-12 and not Talk.follow_through(att,0,true).ok,"a broken commitment costs trust once")
	var kept=fixture()
	Talk.hold(kept,0,"attendance","specific_gentle")
	var k0: int=Talk.state_for(kept,0).trust
	Talk.follow_through(kept,0,true)
	check(Talk.state_for(kept,0).trust==k0+6,"a kept commitment builds trust, less than a broken one costs")

	# A second attendance talk does not wipe an open promise (#803); once it is recorded, the next talk makes a new one.
	var twice=fixture()
	twice.s.minute=5
	Talk.hold(twice,0,"attendance","specific_gentle")
	twice.s.minute=15
	Talk.hold(twice,0,"attendance","specific_gentle")
	check(int(Talk.state_for(twice,0).commitment.minute)==5 and int(Talk.state_for(twice,0).commitment.kept)==-1,"the first promise is still open after a second talk")
	Talk.follow_through(twice,0,false)
	Talk.hold(twice,0,"attendance","specific_gentle")
	check(int(Talk.state_for(twice,0).commitment.minute)==15 and int(Talk.state_for(twice,0).commitment.kept)==-1,"a promise that was recorded makes room for a new one")

	# Process is scored apart from outcome.
	var good: int=Talk.process_score("listen_first",0,"attendance",{"commitment":{}})
	var poor: int=Talk.process_score("forceful",2,"attendance",{})
	check(good==4 and poor==0,"process score reflects what was done, not what happened")
	var a: Dictionary=Talk.assessment(model,0)
	check(a.outcome.contains("trust") and a.competency.begins_with("Not verified") and a.achievement.contains("separately"),"assessment keeps outcome, achievement and competency apart")

	check(Save.check_state(again.s) and Save.check_state(model.copy_model().s),"state with trust records validates")
	var bad=again.copy_model()
	bad.s.leadership.trust["0"].trust=300
	check(not Save.check_state(bad.s),"a crafted trust value is rejected")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	game.talk_to_worker(0)
	report_button(game,"Have a difficult conversation").pressed.emit()
	report_button(game,"Ask for their view").pressed.emit()
	check(game.report_text.text.contains("trust 55") and Talk.state_for(game.model,0).talks.size()==1,"conversation screen applies and shows the choice")
	if failures.is_empty(): print("PASS: difficult conversation %d checks: ACC-309 logged conversation decisions with non-monotonic feedback, bounded trust and voice-safety state, and commitment follow-through." % checks)
	quit(0 if failures.is_empty() else 1)

func report_button(game, prefix: String) -> Button:
	for child in game.report_links.get_children():
		if child is Button and child.text.begins_with(prefix): return child
	return null

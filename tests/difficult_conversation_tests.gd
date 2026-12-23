extends "res://tests/test_case.gd"
## ACC-309 (#106): a difficult conversation is a logged decision with non-monotonic effects and a bounded
## per-worker trust/voice-safety record; repeated talks do not stack gains.

const Model=preload("res://game/sim/simulation.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const FloorTalk=preload("res://game/ui/floor_talk.gd")
const Conversation=preload("res://game/sim/conversation.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const L=preload("res://game/ui/localization.gd")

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
	every_floor_talk()
	floor_facts()
	await floor_screen()
	if failures.is_empty(): print("PASS: difficult conversation %d checks: ACC-309 logged conversation decisions with non-monotonic feedback, bounded trust and voice-safety state, commitment follow-through, and the floor talk in sentences that the crew model judges." % checks)
	quit(0 if failures.is_empty() else 1)

func report_button(game, prefix: String) -> Button:
	for child in game.report_links.get_children():
		if child is Button and child.text.begins_with(prefix): return child
	return null

## Every way to play a talk, as lists of line ids.
func every(task: Dictionary, said: Array=[]) -> Array:
	var played: Dictionary=Conversation.play(task,said)
	if played.done: return [said]
	var out: Array=[]
	for option in played.options: out.append_array(every(task,said+[option.id]))
	return out

func texts(task: Dictionary) -> Array:
	var out: Array=[task.open]
	for turn in task.turns:
		out.append(turn.ask)
		for option in turn.options: out.append_array([option.say,option.why,option.replies[0].text])
	for goal in task.goals: out.append_array([goal.text,goal.why])
	return out

func every_floor_talk() -> void:
	L.install()
	var model=Model.new()
	model.start_business(1)
	Wellbeing.ensure(model)
	model.s.minute=100
	var judged: bool=true
	var one_close: bool=true
	var whole: bool=true
	var spanish: bool=true
	var places: Dictionary={}
	var count: int=0
	for topic in Talk.TOPICS: for trust in [20,50,80]: for voice in [20,60]: for recent in 3:
		var before: Dictionary={"trust":trust,"voice":voice,"clarity":30,"effect":0,"batches":0,"talks":range(recent).map(func(n): return 90+n)}
		Talk.trust_map(model)["0"]=before.duplicate(true)
		L.select_locale("es")
		var es: Array=texts(FloorTalk.task(model,0,topic))
		L.select_locale("en")
		var task: Dictionary=FloorTalk.task(model,0,topic)
		var en: Array=texts(task)
		whole=whole and (en+es).all(func(t): return not t.is_empty() and not t.contains("{") and not t.contains("}"))
		spanish=spanish and range(en.size()).all(func(i): return en[i]!=es[i])
		places[task.turns[0].options.map(func(o): return o.id).find("ask")]=true
		var reached: Dictionary={}
		for said in every(task):
			count+=1
			Talk.trust_map(model)["0"]=before.duplicate(true)
			var played: Dictionary=Conversation.play(task,said)
			var closers: Array=played.steps.filter(func(s): return s.option.has("approach"))
			one_close=one_close and closers.size()==1 and is_same(closers[0],played.steps.back())
			reached[str(closers[0].option.approach)]=true
			var result: Dictionary=FloorTalk.hold(model,0,task,said)
			var now: Dictionary=Talk.state_for(model,0)
			judged=judged and now.talks.size()==recent+1 and ["trust","voice","clarity"].all(func(k): return int(played.now[k])==int(now[k])) and result.talk.figures[0].to==int(now.trust) and result.items.size()==3
		check(reached.size()==Talk.APPROACHES.size(),"every approach the crew model knows can be said: %s at trust %d" % [topic,trust])
	check(count>1000 and one_close,"each talk ends with the one sentence that carries an approach (%d talks)" % count)
	check(judged,"what the talk page shows is what the crew model decided, one talk each time")
	check(whole,"no sentence has an open placeholder")
	check(spanish,"every sentence has its own Spanish")
	check(places.size()>=4,"the same line is not always in the same place")
	# The answers differ with trust: the same firm words, two people.
	var answers: Array=[20,60].map(func(trust):
		Talk.trust_map(model)["0"]={"trust":trust,"voice":50,"clarity":0,"effect":0,"batches":0,"talks":[]}
		return Conversation.play(FloorTalk.task(model,0,"performance"),["firm","order"]).steps[1].reply.text)
	check(answers[0]!=answers[1],"firm words land differently with little trust")
	var quiet: Array=[20,60].map(func(voice):
		Talk.trust_map(model)["0"]={"trust":50,"voice":voice,"clarity":0,"effect":0,"batches":0,"talks":[]}
		return Conversation.play(FloorTalk.task(model,0,"performance"),["ask"]).steps[0].reply.text)
	check(quiet[0]=="Everything's fine. Really." and quiet[1]!=quiet[0],"somebody who does not tell you about problems says that everything is fine")

func floor_facts() -> void:
	var model=Model.new()
	model.start_business(1)
	Wellbeing.ensure(model)
	var worker: Dictionary=model.s.workers[0]
	var line:=func(topic: String) -> String: return Conversation.play(FloorTalk.task(model,0,topic),["gentle"]).steps[0].option.say
	for job in model.s.jobs: job.status="Delivered"
	check(line.call("performance").contains(str(worker.name)) and line.call("performance").contains("Nothing in your area is stuck"),"nothing wrong on the floor: the sentence does not invent a mistake")
	var job: Dictionary=model.s.jobs[1]
	job.status="Waiting"
	job.stage=int(worker.skills[0])
	check(line.call("performance").contains("Order 02 is waiting for "+model.TYPES[int(job.stage)]),"a waiting order is named by its number and process")
	worker.wellbeing.fatigue=Wellbeing.EXHAUSTED
	check(line.call("performance").contains("30% longer"),"tiredness is named with what it costs")
	check(line.call("attendance").contains("no absence"),"no absence on the list, none is claimed")
	worker.wellbeing.request={"shift":1,"text":"x","start":100,"end":145,"status":"pending"}
	check(line.call("attendance").contains("45 minutes") and line.call("attendance").contains("owe you an answer"),"an open request is the topic")
	model.s.crew_rapport={}
	for other in range(1,model.s.workers.size()): model.s.crew_rapport[Wellbeing.pair_key(0,other)]=5
	model.s.crew_rapport[Wellbeing.pair_key(0,2)]=2
	check(line.call("conflict").contains("%s have handed work over to each other 2 times" % model.s.workers[2].name),"the colleague is the one with the fewest handovers, and they are counted")
	for other in range(1,model.s.workers.size()): model.s.workers[other].departed={"shift":1,"cause":"x"}
	check(FloorTalk.topics(model,0)==["performance","attendance"],"nobody else on the crew: no talk about working together")

func floor_screen() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	game.talk_to_worker(0)
	report_button(game,"Have a difficult conversation").pressed.emit()
	line_button(game,"ask").pressed.emit()
	check(Talk.state_for(game.model,0).talks.is_empty() and game.find_child("TalkAgain",true,false)==null,"half a talk changes nothing yet, and what is said cannot be started again")
	check(report_button(game,"Talk about something else")==null or not report_button(game,"Talk about something else").visible,"the topic is fixed once the talk has begun")
	game.talk_to_worker(0)
	report_button(game,"Have a difficult conversation").pressed.emit()
	check(line_button(game,"together_fact")!=null and line_button(game,"judge")==null,"a talk left half way goes on where it was")
	line_button(game,"together_fact").pressed.emit()
	check(game.report_text.text.contains("trust 55") and Talk.state_for(game.model,0).talks.size()==1,"conversation screen applies and shows the choice")
	var came: Array=game.session_panels.briefing.get_node("CameOfIt").get_children().map(func(l): return l.text)
	check(came.any(func(t): return t.contains("Trust in you: 55, was 50")) and came.has("Goals of the talk met: 3 of 3"),"the page says what the words did")
	report_button(game,"Talk to ").pressed.emit()
	report_button(game,"Talk about something else: hours").pressed.emit()
	line_button(game,"gentle").pressed.emit()
	line_button(game,"agree").pressed.emit()
	check(Talk.state_for(game.model,0).talks.size()==2 and FloorTalk.promised(game.model,0)==int(game.model.s.minute),"an agreement about hours is a promise")
	check(report_button(game,"Your promise")==null,"a promise made this minute cannot be kept yet")
	game.model.s.minute+=1
	report_button(game,"Talk to ").pressed.emit()
	var trust: int=Talk.state_for(game.model,0).trust
	report_button(game,"Your promise: “I said").pressed.emit()
	check(Talk.state_for(game.model,0).trust==trust+6 and report_button(game,"Your promise")==null and FloorTalk.promised(game.model,0)==-1,"coming back keeps the promise, once")
	check(Save.check_state(game.model.s),"the state after the talks validates as a save")

func line_button(game, id: String) -> Button:
	return game.session_panels.briefing.find_child("say_"+id,true,false)

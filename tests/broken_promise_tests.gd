extends "res://tests/test_case.gd"
## ACC-6227 (#1620): in a campaign trust falls faster than it rises, a forgotten promise counts as a broken one, and the person brings it
## up many shifts later. Played over a real campaign, shift after shift.
const Model=preload("res://game/sim/simulation.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const FloorTalk=preload("res://game/ui/floor_talk.gd")
const Conversation=preload("res://game/sim/conversation.gd")
const People=preload("res://game/sim/people.gd")
const Validation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	slow()
	elsewhere()
	words()
	shifts()
	saves()
	campaign()
	if failures.is_empty(): print("PASS: %d checks of broken promises: trust rises slowly, falls quickly and remembers, across a campaign." % checks)
	quit(0 if failures.is_empty() else 1)

func shop() -> Model:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	model.tick()
	return model

func trust(model) -> int: return int(Talk.state_for(model,1).trust)

func good_talk(model, topic: String="performance") -> void:
	Talk.state_for(model,1).talks.clear() # as if the last one was hours ago
	check(Talk.hold(model,1,topic,"listen_first").ok,"the talk is held")

func slow() -> void:
	var model=shop()
	var start: int=trust(model)
	for talk in 3: good_talk(model)
	check(trust(model)>start,"good talks build trust")
	good_talk(model,"attendance")
	var before: int=trust(model)
	Talk.follow_through(model,1,false)
	check(trust(model)<=before-3*5,"one broken promise undoes three good talks: %d to %d" % [before,trust(model)])
	var talks: int=0
	while trust(model)<before and talks<20:
		good_talk(model)
		talks+=1
	check(talks>=6,"and it takes more than twice as many to win that back: %d" % talks)
	good_talk(model,"attendance")
	before=trust(model)
	Talk.follow_through(model,1,true)
	check(trust(model)==before+3 and not Talk.hurt(model,1),"the next promise that is kept gives half, and ends it")
	before=trust(model)
	good_talk(model)
	check(trust(model)==before+5,"after that a good talk counts in full again")

## Lessons, scenarios and role days keep the figures they were written and measured with.
func elsewhere() -> void:
	var lesson=Model.new()
	var day=shop()
	day.s.business.authored_day=true
	for model in [lesson,day]:
		good_talk(model,"attendance")
		var before: int=trust(model)
		Talk.follow_through(model,1,false)
		check(trust(model)==before-12 and not Talk.hurt(model,1),"no change outside a campaign")
		before=trust(model)
		good_talk(model)
		check(trust(model)==before+5,"nor in the talks that follow")

func words() -> void:
	for lang in ["en","es"]:
		L.select_locale(lang)
		var model=shop()
		var task: Dictionary=FloorTalk.task(model,1,"attendance")
		var held: Dictionary=FloorTalk.hold(model,1,task,["ask","together_fact"])
		check(held.talk.after.any(func(line): return line.contains("end of the next shift" if lang=="en" else "final del próximo turno")),"the talk says until when the promise holds: "+str(held.talk.after))
		Talk.follow_through(model,1,false)
		check(not FloorTalk.task(model,1,"performance").open.contains("1"),"in the same shift nobody speaks of old times")
		model.s.business.shift=30
		model.s.minute+=Talk.RECENT_WINDOW
		for topic in Talk.TOPICS: check(FloorTalk.task(model,1,topic).open.contains("shift 1" if lang=="en" else "turno 1"),"many shifts later the person brings it up: "+FloorTalk.task(model,1,topic).open)
		task=FloorTalk.task(model,1,"attendance")
		var played: Dictionary=Conversation.play(task,["ask","together_fact"])
		check(played.steps.back().reply.text.contains("shift 1" if lang=="en" else "turno 1"),"and answers the next promise with the old one: "+played.steps.back().reply.text)
		var page: int=int(played.now.trust)
		FloorTalk.hold(model,1,task,["ask","together_fact"])
		check(trust(model)==page,"the page shows the trust that the crew model gives: %d %d" % [page,trust(model)])
		Talk.follow_through(model,1,true)
		model.s.minute+=Talk.RECENT_WINDOW
		check(not FloorTalk.task(model,1,"performance").open.contains("1"),"once you came back, it is not held against you")
	L.select_locale("en")

## Made in shift 1, forgotten in shift 2: the words name the shift in which it was made, and the page says when it is due.
func shifts() -> void:
	var model=shop()
	FloorTalk.hold(model,1,FloorTalk.task(model,1,"attendance"),["ask","together_fact"])
	model.s.business.shift=2
	model.s.business.shift_start=int(model.s.minute)+1
	model.s.minute+=Talk.RECENT_WINDOW+1
	for lang in ["en","es"]:
		L.select_locale(lang)
		var task: Dictionary=FloorTalk.task(model,1,"attendance")
		for turn in task.turns: for option in turn.options: check(not option.say.contains(L.t(FloorTalk.PROMISE)) and not option.say.contains(L.t(FloorTalk.CHECK)),"no second promise while one is open, because only one is recorded: "+option.say)
		var copy=model.copy_model()
		var held: Dictionary=FloorTalk.hold(copy,1,task,["ask","together_fact"])
		check(held.talk.after.any(func(line): return line.contains("before this shift ends" if lang=="en" else "antes de que termine este turno")) and not held.talk.after.any(func(line): return line.contains("next shift") or line.contains("próximo turno")),"a promise of the last shift is due in this one: "+str(held.talk.after))
	L.select_locale("en")
	model.s.minute=model.shift_start()+model.SHIFT_LENGTH
	Talk.advance(model)
	check(Talk.broken_in(model,1)==2,"forgotten, it breaks as the second shift ends")
	model.s.business.shift=3
	model.s.minute+=1
	for topic in Talk.TOPICS: check(FloorTalk.task(model,1,topic).open.contains("In shift 1 you said"),"the person names the shift of the promise: "+FloorTalk.task(model,1,topic).open)
	var again: Dictionary=Conversation.play(FloorTalk.task(model,1,"attendance"),["ask","together_fact"])
	check(again.steps.back().reply.text=="You said that in shift 1 too.","and in the answer too: "+again.steps.back().reply.text)
	model.s.business.shift=12
	check(Talk.notes(model,1).any(func(note): return note.contains("In shift 2 you let me down")),"the People desk names the day it was broken")
	# A save from before the rule holds an old open promise without a shift: it gets this shift and the whole next one.
	var old=shop()
	good_talk(old,"attendance")
	for key in ["shift","until"]: Talk.state_for(old,1).commitment.erase(key)
	old.s.business.shift=9
	old.s.business.shift_start=int(old.s.minute)+1
	old.s.minute=old.shift_start()+old.SHIFT_LENGTH
	check(Talk.valid_state(old.s),"the old save loads")
	Talk.advance(old)
	check(not Talk.hurt(old,1),"nothing breaks in the shift it is loaded in")
	old.s.business.shift=10
	old.s.business.shift_start=int(old.s.minute)
	Talk.advance(old)
	check(not Talk.hurt(old,1) and Talk.due_now(old,1) and Talk.notes(old,1).any(func(note): return note.contains("Is it today?")),"the next shift is a whole one, with a reminder")
	old.s.minute=old.shift_start()+old.SHIFT_LENGTH
	Talk.advance(old)
	check(Talk.hurt(old,1),"then it is broken")
	old.s.business.shift=11
	old.s.minute+=Talk.RECENT_WINDOW
	check(FloorTalk.task(old,1,"performance").open=="You said you would come back to me. You never did. What is it today?","and no shift is made up: "+FloorTalk.task(old,1,"performance").open)

func saves() -> void:
	var model=shop()
	good_talk(model,"attendance")
	check(model.state_problem().is_empty(),"an open promise as before is sound: "+model.state_problem())
	Talk.follow_through(model,1,false)
	var state=Validation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(model.state_problem().is_empty() and Talk.valid_state(state),"and a remembered one")
	for wrong in [0,99,"x",-1,1.5]:
		var broken: Dictionary=state.duplicate(true)
		broken.leadership.trust["1"].broken=wrong
		check(not Talk.valid_state(broken),"a damaged memory is refused: "+str(wrong))
	for change in [["promised",99],["promised","x"],["shift",0],["shift",99],["until",99],["until","x"]]:
		var broken: Dictionary=state.duplicate(true)
		if change[0]=="promised": broken.leadership.trust["1"].promised=change[1]
		else: broken.leadership.trust["1"].commitment[change[0]]=change[1]
		check(not Talk.valid_state(broken),"a damaged promise is refused: %s" % [change])

## Fourteen real shifts. `keeps` comes back in the next shift; the other supervisor forgets the first promise.
func played(keeps: bool) -> Dictionary:
	var model=Model.new()
	model.start_business(1)
	model.tick()
	Talk.hold(model,1,"attendance","listen_first")
	var line: Array=[trust(model)]
	var notes: Array=[]
	for shift in range(2,15):
		while not model.shift_ended(): model.tick()
		if shift==2: check(Talk.state_for(model,1).commitment.kept==-1,"a promise is not broken on the day it was made")
		model.next_business_shift()
		model.tick()
		if int(model.s.business.shift)!=shift: break
		if shift==2:
			check(People.observations(model).any(func(note): return note.begins_with("Jules: You said you would come back")),"the day after, Jules reminds you")
			if keeps: Talk.follow_through(model,1,true)
		elif shift<=6 and not model.s.workers[1].has("departed"): Talk.hold(model,1,"performance","listen_first")
		line.append(trust(model))
		for note in People.observations(model): if note.contains("In shift 2 you let me down"): notes.append([shift,note])
	return {"model":model,"trust":line,"notes":notes}

func campaign() -> void:
	var kept: Dictionary=played(true)
	var forgot: Dictionary=played(false)
	check(kept.trust.size()==14 and forgot.trust.size()==14,"both campaigns last fourteen shifts: %s %s" % [kept.trust,forgot.trust])
	check(Talk.state_for(forgot.model,1).commitment.kept==0 and Talk.hurt(forgot.model,1) and not Talk.hurt(kept.model,1),"what was forgotten is broken at the end of the next shift")
	check(forgot.trust[2]<=forgot.trust[0]-10 and forgot.trust[6]<forgot.trust[0] and kept.trust[6]>kept.trust[0]+15,"four good talks do not make up for it: %s %s" % [forgot.trust,kept.trust])
	check(kept.notes.is_empty() and forgot.notes.size()==1 and forgot.notes[0][0]==12,"ten shifts later it comes back by itself: %s" % [forgot.notes])
	L.select_locale("es")
	if not forgot.notes.is_empty(): check(L.dynamic(forgot.notes[0][1]).contains("turno 2"),"in Spanish too: "+L.dynamic(forgot.notes[0][1]))
	L.select_locale("en")
	check(forgot.model.state_problem().is_empty(),"and the campaign can be saved: "+forgot.model.state_problem())
	check(JSON.stringify(played(false).model.s)==JSON.stringify(forgot.model.s),"a replay of the whole campaign is the same")

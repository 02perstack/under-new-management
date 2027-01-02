extends "res://tests/test_case.gd"
## ACC-6226 (#1616): tiredness shows in what somebody does before any batch takes longer, an unnoticed sign ends in a mistake, and the
## report of every shift offers the player a place to stop.
const Model=preload("res://game/sim/simulation.gd")
const Signs=preload("res://game/sim/tired_signs.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const FloorTalk=preload("res://game/ui/floor_talk.gd")
const Conversation=preload("res://game/sim/conversation.gd")
const People=preload("res://game/sim/people.gd")
const Validation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	signs()
	talks()
	mistakes()
	saves()
	await stops()
	if failures.is_empty(): print("PASS: %d checks of tired signs: behaviour before figures, a mistake when nobody notices, and a place to stop after each shift." % checks)
	quit(0 if failures.is_empty() else 1)

func shop() -> Model:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	model.tick()
	return model

func tire(model, who: int, fatigue: int) -> void:
	model.s.workers[who].wellbeing.fatigue=fatigue
	Signs.follow(model,model.s.workers[who])

func signs() -> void:
	var told: Array=[]
	for id in Signs.ORDER:
		var model=shop()
		check(Signs.seen(model.s.workers[1]).is_empty() and Signs.notes(model.s.workers[1]).is_empty(),"a rested person shows nothing")
		tire(model,1,Signs.STARTS[id])
		check(Signs.seen(model.s.workers[1]).back()==id,"%s shows at its own time: %s" % [id,Signs.seen(model.s.workers[1])])
		check(Wellbeing.fatigue_penalty_percent(Signs.STARTS[id])==0,"%s comes before any batch takes longer" % id)
		var note: String=Signs.NOTES[id] % "Jules"
		check(note in People.observations(model),"what can be seen is on the floor walk: "+note)
		check(RegEx.create_from_string("\\d|%|(?i)\\b(ill|illness|sick|doctor|burnout|should)\\b").search(note)==null,"it is what was seen, without a figure, an illness or advice: "+note)
		L.select_locale("es")
		check(L.dynamic(note)!=note and L.dynamic(note).contains("Jules"),"and in Spanish: "+L.dynamic(note))
		L.select_locale("en")
		told.append(note)
	check(told.size()==3 and told[0]!=told[1] and told[1]!=told[2],"three signs")
	var rested=shop()
	tire(rested,1,520)
	tire(rested,1,400)
	check(Signs.seen(rested.s.workers[1])==["short"],"a short rest is not enough")
	tire(rested,1,Signs.CALM-1)
	check(Signs.seen(rested.s.workers[1]).is_empty(),"a long one is")
	var lesson=shop()
	lesson.s.business.authored_day=true
	tire(lesson,1,560)
	check(Signs.seen(lesson.s.workers[1]).is_empty(),"a day that was written for a role stays as it was written")

func talks() -> void:
	var model=shop()
	for job in model.s.jobs: job.status="Delivered"
	var fresh: Dictionary=FloorTalk.task(model,1,"performance")
	for lang in ["en","es"]:
		L.select_locale(lang)
		fresh=FloorTalk.task(model,1,"performance")
		for id in Signs.ORDER:
			tire(model,1,Signs.STARTS[id])
			var task: Dictionary=FloorTalk.task(model,1,"performance")
			check(task.open!=fresh.open and task.open.length()<=(24 if id!="avoid" else 60),"%s: the greeting is short: %s" % [id,task.open])
			for line in ["gentle","firm","praise"]:
				var answers: Array=[fresh,task].map(func(t): return Conversation.play(t,[line]).steps[0].reply.text)
				check(answers[1].length()<answers[0].length() and answers[1].length()<=12,"%s %s: so are the answers: %s" % [id,line,answers])
			var named: String=Conversation.play(task,["gentle"]).steps[0].option.say
			check(named!=Conversation.play(fresh,["gentle"]).steps[0].option.say and not named.contains("%") and not named.contains("{"),"%s can be named: %s" % [id,named])
		tire(model,1,0)
	L.select_locale("en")
	tire(model,1,Signs.STARTS.avoid)
	check(FloorTalk.task(model,1,"performance").open.begins_with("Not now"),"the third sign is that the person avoids the talk")
	tire(model,1,Wellbeing.TIRED)
	check(Conversation.play(FloorTalk.task(model,1,"performance"),["gentle"]).steps[0].option.say.contains("15% longer"),"once batches take longer, that is named as before")

## The minutes a batch of Jules gets on top, `after` minutes past the first sign.
func extra(model, after: int) -> int:
	model.s.minute=int(model.s.minute)+after
	model.s.workers[1].remaining=10
	return Wellbeing.processing_adjustment(model,1,model.s.jobs[0])

func mistakes() -> void:
	var model=shop()
	tire(model,1,460)
	var soon: int=extra(model,Signs.UNNOTICED-1)
	var late: int=extra(model,1)
	check(soon==0 and late==Signs.AGAIN,"a sign that nobody notices for three quarters of an hour ends in a mistake: %d, %d" % [soon,late])
	check(model.s.events.any(func(event): return str(event).contains("Jules left out a step")) and str(model.s.jobs[0].trace.back()).contains("left out a step"),"the log and the order say what happened")
	check(Signs.notes(model.s.workers[1]).back().begins_with("Jules: I left out a step"),"and so does the person")
	check(extra(model,1)==0,"one mistake, not one in every batch")
	tire(model,2,460)
	model.s.workers[2].remaining=10
	model.s.minute+=Signs.UNNOTICED
	check(Wellbeing.processing_adjustment(model,2,model.s.jobs[1])==0,"and one a shift in the whole shop")
	tire(model,1,0)
	check(not model.s.workers[1].wellbeing.has(Signs.KEY) and Wellbeing.processing_adjustment(model,2,model.s.jobs[1])==0,"also after the first person has rested")
	model.s.business.shift_start=int(model.s.minute)
	check(extra(model,0)==0 and Signs.mistake(model,2,model.s.jobs[1])==0,"a new shift starts the time again")
	model.s.minute+=Signs.UNNOTICED
	check(Signs.mistake(model,2,model.s.jobs[1])==Signs.AGAIN,"and can have one of its own")
	var night=shop()
	night.s.business.night={"from":int(night.s.minute),"until":int(night.s.minute)+500,"crew":[1]}
	tire(night,1,460)
	check(extra(night,Signs.UNNOTICED)==0,"none in an unattended night, where nobody can see the sign")
	var heard=shop()
	tire(heard,1,460)
	Talk.hold(heard,1,"performance","listen_first")
	check(extra(heard,Signs.UNNOTICED)<=0,"somebody who was asked in time makes none")
	for approach in ["vague_praise","forceful"]:
		var missed=shop()
		tire(missed,1,460)
		Talk.hold(missed,1,"performance",approach)
		check(extra(missed,Signs.UNNOTICED)>=Signs.AGAIN,"%s is not noticing" % approach)
	var before=shop()
	Talk.hold(before,1,"performance","listen_first")
	before.s.minute+=1
	tire(before,1,460)
	check(extra(before,Signs.UNNOTICED)>=Signs.AGAIN-1,"nor is a talk from before the sign")
	var pause=shop()
	tire(pause,1,460)
	People.start_break(pause,1)
	check(extra(pause,Signs.UNNOTICED)==0,"a break is")
	# The same run twice: one long stretch on the real floor.
	var runs: Array=[0,1].map(func(_run):
		var floor=Model.new()
		floor.start_business(1)
		floor.tick()
		for worker in floor.s.workers: worker.wellbeing.fatigue=440
		while not floor.shift_ended(): floor.tick()
		return floor)
	check(runs[0].s.workers.any(func(worker): return worker.get("wellbeing",{}).get("signs",{}).has("slip")),"it happens in an ordinary shift with a worn crew: "+str(runs[0].s.workers.map(func(w): return [w.name,w.worked,w.wellbeing.fatigue,w.wellbeing.get("signs")])))
	check(JSON.stringify(runs[0].s)==JSON.stringify(runs[1].s),"and a replay is the same to the last minute")

func saves() -> void:
	var model=shop()
	check(model.state_problem().is_empty() and not model.s.workers[1].wellbeing.has(Signs.KEY),"a save without signs is sound")
	tire(model,1,460)
	extra(model,Signs.UNNOTICED)
	var state=Validation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(model.state_problem().is_empty() and Wellbeing.valid(state),"and one with a sign and a mistake: "+model.state_problem())
	for damage in [func(w): w.signs=3,func(w): w.signs.since=-1,func(w): w.signs.since="x",func(w): w.signs.slip=9999999,func(w): w.signs.erase("since"),func(w): w.slipped="x",func(w): w.slipped=9999999]:
		var broken: Dictionary=state.duplicate(true)
		damage.call(broken.workers[1].wellbeing)
		check(not Wellbeing.valid(broken),"a damaged sign is refused: "+str(broken.workers[1].wellbeing.signs))

func stops() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 4: await process_frame
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	for lang in ["en","es"]:
		L.select_locale(lang)
		root.size=Vector2i(800,600)
		game.shell.enter_session()
		var model=shop()
		game.model=model
		game.ghost=model.copy_model()
		game.show_report()
		for frame in 4: await process_frame
		check(game.report_panel.find_child("NaturalStop",true,false)==null,"nobody is told to stop in the middle of a shift")
		while not model.shift_ended(): model.tick()
		game.ghost=model.copy_model()
		game.show_report()
		for frame in 4: await process_frame
		var words: Label=game.report_panel.find_child("NaturalStop",true,false)
		var stop: Button=game.report_panel.find_child("StopForToday",true,false)
		check(words!=null and stop!=null and words.text.contains("A GOOD PLACE TO STOP" if lang=="en" else "BUEN MOMENTO PARA PARAR") and words.get_line_count()==words.get_visible_line_count(),"after the shift the report says so, whole: %s %s" % [words.text if words!=null else null,stop])
		if stop==null: continue
		var above: Array=[game.session_panels.comparison,game.session_panels.report_totals,game.report_text]+game.report_links.get_children()
		above=above.filter(func(node): return node is Control and node.is_visible_in_tree())
		check(above.size()>3 and above.all(func(part): return part.get_global_rect().end.y<=words.get_global_rect().position.y),"it is the last thing of the page, under the result, the figures and the next shift: %s %s" % [words.get_global_rect(),above.map(func(part): return [part.name,part.get_global_rect()])])
		check(stop.size.x<words.size.x*0.7 and stop.size.x>stop.size.y,"and its button is a quiet one: %s beside %s" % [stop.size,words.size])
		var cash: float=model.s.cash
		var level: int=int(model.s.business.difficulty)
		model.s.cash=-500000.0
		model.s.business.difficulty=2
		if model.campaign_cash_blocker()=="closed":
			game.show_report()
			for frame in 4: await process_frame
			check(game.report_panel.find_children("NaturalStop*","",true,false).filter(func(node): return not node.is_queued_for_deletion()).is_empty(),"a failed business has no next shift to stop before")
		else: check(false,"the business can fail: "+str(model.campaign_cash_blocker()))
		model.s.cash=cash
		model.s.business.difficulty=level
		game.show_report()
		for frame in 4: await process_frame
		stop=game.report_panel.find_child("StopForToday",true,false)
		game.report_scroll.ensure_control_visible(stop)
		for frame in 4: await process_frame
		check(stop.focus_mode==Control.FOCUS_ALL and game.report_scroll.get_global_rect().grow(1).encloses(stop.get_global_rect()),"the button is whole and takes the keyboard")
		stop.pressed.emit()
		for frame in 4: await process_frame
		check(game.shell.is_open() and not game.shell.session_open and is_same(game.model,model),"one press leaves the shop, and it stays as it is")
		check(int(game.read_slot(3).get("current",{}).get("minute",-1))==int(model.s.minute),"and it is saved: "+str(game.read_slot(3).keys()))
		check(game.read_slot(3).get("current",{}).get("minute")==model.s.minute,"and it is saved: "+str(game.read_slot(3).get("current",{}).get("minute")))
	L.select_locale("en")
	game.queue_free()
	await process_frame

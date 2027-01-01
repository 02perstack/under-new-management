extends "res://tests/test_case.gd"
## ACC-6229 (#1631): one person who reported something is followed through later shifts and chapters. Small slights add up, and the
## supervisor can step in each time, which decides whether the person is thanked, passed over or gone.
const Model=preload("res://game/sim/simulation.gd")
const Spoke=preload("res://game/sim/spoke_up.gd")
const Ui=preload("res://game/ui/spoke_up_ui.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Routine=preload("res://game/sim/economy_balance.gd")
const Validation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")
const WHO=1

func run() -> void:
	L.install()
	L.select_locale("en")
	texts()
	starts()
	adds_up()
	saves()
	campaign()
	await screens()
	if failures.is_empty(): print("PASS: %d checks of somebody who spoke up: followed for twelve shifts, small slights add up, and stepping in changes the end." % checks)
	quit(0 if failures.is_empty() else 1)

func shop() -> Model:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	model.tick()
	return model

func speak(model, who: int=WHO) -> void:
	Safety.report(model,who,0,"Noise","It is too loud here.","concern",false)
	Spoke.advance(model)

func story(model) -> Dictionary: return model.s.workers[WHO].get(Spoke.KEY,{})

## The next shift, without playing its minutes.
func turn(model) -> void:
	model.s.minute=model.shift_start()+model.SHIFT_LENGTH
	Spoke.advance(model)
	model.s.business.shift=int(model.s.business.shift)+1
	model.s.business.shift_start=int(model.s.minute)
	model.s.minute+=1
	Spoke.advance(model)

func texts() -> void:
	var data: Dictionary=Ui.texts()
	check(data.steps.size()==Spoke.STEPS.size() and Spoke.ENDS.slice(1).all(func(end): return data.ends.has(end)) and str(data.status).contains("Nobody has reviewed"),"every step and every end has its text, and the file says that nobody reviewed it")
	for step in data.steps: for text in [step.seen]+step.do.values()+step.came.values()+data.ends.values():
		for lang in ["en","es"]:
			var line: String=str(text[lang]).format({"name":"Jules","peer":"Ren","place":"the saw"})
			check(not line.is_empty() and not line.contains("{") and RegEx.create_from_string("\\b([Hh]e|[Ss]he|[Hh]is|[Hh]er|[Hh]im|él|ella)\\b").search(line)==null,"a text that fits every person: "+line)

func starts() -> void:
	var model=shop()
	Spoke.advance(model)
	check(Spoke.followed(model)==-1,"nobody is followed when nobody has spoken up")
	speak(model)
	speak(model,2)
	check(Spoke.followed(model)==WHO and not model.s.workers[2].has(Spoke.KEY),"the first who reports is followed, one at a time")
	turn(model)
	check(story(model).rows.size()==1 and story(model).rows[0].shift==2,"the first small thing comes the day after")
	check(model.s.events.any(func(event): return str(event).contains("Something small happens to Jules")),"and the log says that there is something to look at")
	var old=shop()
	Safety.report(old,WHO,0,"Noise","Long ago.","concern",false)
	old.s.business.shift=5
	old.s.business.shift_start=int(old.s.minute)+1
	old.s.minute+=2
	Spoke.advance(old)
	check(Spoke.followed(old)==-1,"a report from before this rule starts no story")
	var day=shop()
	day.s.business.authored_day=true
	speak(day)
	check(Spoke.followed(day)==-1,"a day that was written for a role stays as it was measured")

## One whole story; `answers` says what the supervisor does each time, "" for nothing.
func told(answers: Array) -> Model:
	var model=shop()
	speak(model)
	for shift in 13:
		if Spoke.followed(model)>=0 and Spoke.waiting(story(model)):
			var how: String=answers[story(model).rows.size()-1]
			if how!="": check(Spoke.step_in(model,how)=="","the supervisor can step in: "+how)
		turn(model)
	return model

func voice(model, who: int=WHO) -> int: return int(Talk.state_for(model,who).voice)

func adds_up() -> void:
	var model=shop()
	speak(model)
	var can: Array=[]
	for shift in 13:
		turn(model)
		can.append([story(model).rows.filter(func(row): return row.answer!="").size(),Talk.will_raise_problem(model,WHO)])
	check(can.all(func(row): return row[1]==(row[0]<2)),"one slight alone changes little, two together silence the person: %s" % [can])
	check(story(model).rows.map(func(row): return int(row.shift))==[2,4,7,10,13] and story(model).rows.all(func(row): return row.answer=="none"),"five small things over twelve shifts: %s" % [story(model).rows])
	check(story(model).end=="left" and model.s.workers[WHO].wellbeing.get("notice",{}).get("cause","")==Spoke.CAUSE,"none of them is big, and the person hands in notice")
	check(model.s.workers.size()>2 and not Talk.will_raise_problem(model,2),"and the others keep things to themselves as well: %d" % voice(model,2))
	check(Wellbeing.retention_talk(model,WHO,"rest").contains("Agreed"),"even then somebody can talk to them")
	var thanked=told(["open","open","open","open","open"])
	check(story(thanked).end=="thanked" and Talk.will_raise_problem(thanked,WHO) and voice(thanked,2)>50 and not thanked.s.workers[WHO].wellbeing.has("notice"),"with a supervisor who steps in each time the person is heard, and the others speak up too: %d" % voice(thanked,2))
	var late=told(["","","open","open","open"])
	check(story(late).end=="passed" and not late.s.workers[WHO].wellbeing.has("notice"),"stepping in late keeps the person, and does not undo it: %s" % [story(late)])
	var quiet=told(["alone","alone","alone","alone","alone"])
	check(story(quiet).end=="passed" and voice(quiet)<50,"kind words in private change nothing for the others: %d" % voice(quiet))
	for passed in [late,quiet]:
		check(Ui.became(passed,WHO).contains("has stopped telling you") and not Talk.will_raise_problem(passed,WHO),"who was passed over no longer tells, in the words and in the crew model: %d" % voice(passed))
	check(voice(late,2)<50 and Ui.became(late,WHO).contains("tell you less"),"the others saw that nothing was done, and tell less: %d" % voice(late,2))
	check(voice(quiet,2)==50 and not Ui.became(quiet,WHO).contains("tell you less") and Ui.became(quiet,WHO).contains("nothing has changed"),"after quiet talks nothing changes for the others, and the page says so: %d, %s" % [voice(quiet,2),Ui.became(quiet,WHO)])
	check(Ui.became(model,WHO).contains("handed in notice"),"notice is said")
	model.s.workers[WHO].wellbeing.erase("notice") # as Wellbeing does when a retention commitment was kept
	check(Ui.became(model,WHO).contains("taken the notice back"),"a notice that was withdrawn is said: "+Ui.became(model,WHO))
	var hurt=shop()
	speak(hurt)
	Talk.trust_map(hurt)[str(WHO)]=Talk.state_for(hurt,WHO).merged({"broken":1})
	turn(hurt)
	var had: int=int(Talk.state_for(hurt,WHO).trust)
	Spoke.step_in(hurt,"open")
	check(int(Talk.state_for(hurt,WHO).trust)==had+1,"after a broken promise stepping in gives half the trust")
	var once=told(["open","","open","open","alone"])
	check(story(once).end=="thanked","nobody has to be perfect")
	var busy=shop()
	speak(busy)
	check(Spoke.step_in(busy,"open")!="" and Spoke.step_in(busy,"none")!="","there is nothing to step into before something happens")
	turn(busy)
	Spoke.step_in(busy,"open")
	check(busy.s.workers.all(func(worker): return worker.get("incident_absences",[]).any(func(window): return int(window[1])-int(window[0])==Spoke.MINUTES.open)),"everybody who hears it stops working")
	check(Spoke.step_in(busy,"alone")!="","once each time")
	var gone=shop()
	speak(gone)
	Wellbeing.depart(gone,WHO)
	turn(gone)
	check(Spoke.followed(gone)==-1 and gone.state_problem().is_empty(),"a story ends when the person leaves")

func saves() -> void:
	var model=shop()
	check(Spoke.valid_state(model.s) and not model.s.workers[WHO].has(Spoke.KEY),"a save from before it loads")
	speak(model)
	turn(model)
	turn(model)
	turn(model)
	var state=Validation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(story(model).rows.size()==2 and Spoke.valid_state(state),"a story can be saved and loaded")
	for damage in [func(r): r.since=0,func(r): r.since=99,func(r): r.place=3,func(r): r.end="x",func(r): r.end="left",func(r): r.rows={},func(r): r.rows[0].shift=1,func(r): r.rows[1].shift=99,
			func(r): r.rows[0].answer="",func(r): r.rows[0].answer="x",func(r): r.rows[0].peer=null,func(r): r.rows.append(3),func(r): r.erase("rows")]:
		var broken: Dictionary=state.duplicate(true)
		damage.call(broken.workers[WHO][Spoke.KEY])
		check(not Spoke.valid_state(broken),"a damaged story is refused: %s" % [broken.workers[WHO][Spoke.KEY]])

## Fourteen real shifts of a shop that runs, with a supervisor who steps in each time or never.
func played(steps_in: bool) -> Dictionary:
	var run: Dictionary={"chapters":{}}
	Routine.run_campaign(1,1,"sensible",false,func(model):
		run.model=model
		model.tick()
		if int(model.s.business.shift)==2: speak(model)
		for worker in model.s.workers: if worker.has("wellbeing") and not worker.has("departed") and not worker.wellbeing.has("notice"): worker.wellbeing.merge({"morale":80,"fatigue":0},true)
		if Spoke.followed(model)==WHO and Spoke.waiting(story(model)):
			run.chapters[model.s.business.chapters.current.kind]=true
			if steps_in: Spoke.step_in(model,"open")
		,Callable(),15)
	return run

func campaign() -> void:
	var stood: Dictionary=played(true)
	var alone: Dictionary=played(false)
	check(story(stood.model).get("end","")=="thanked" and story(alone.model).get("end","")=="left","the same campaign ends well or badly for the person, and the supervisor decided it: %s %s" % [story(stood.model),story(alone.model)])
	check(stood.chapters.size()>=2,"followed through more than one chapter: %s" % [stood.chapters.keys()])
	check(stood.model.state_problem().is_empty() and alone.model.state_problem().is_empty(),"both campaigns can be saved: %s %s" % [stood.model.state_problem(),alone.model.state_problem()])
	check(JSON.stringify(played(false).model.s)==JSON.stringify(alone.model.s),"a replay is the same")

func screens() -> void:
	var game: Node=load("res://main.tscn").instantiate()
	root.add_child(game)
	root.size=Vector2i(800,600)
	await process_frame
	game.shell.launch(1,false)
	game.report_back.pressed.emit()
	var model=game.model
	Wellbeing.ensure(model)
	model.tick()
	speak(model)
	turn(model)
	for lang in ["en","es"]:
		L.select_locale(lang)
		game.talk_to_worker(WHO)
		await process_frame
		var link=game.report_links.get_children().filter(func(node): return node is Button and node.text.contains("spoke up" if lang=="en" else "habló"))
		check(link.size()==1,"the person's page leads to the story")
		if link.is_empty(): continue
		link[0].pressed.emit()
		await process_frame
		var page: String=game.report_text.text
		check(page.contains("is not mentioned" if lang=="en" else "No se dice quién") and page.contains(L.t(Ui.DRAFT)) and not page.contains("{") and not page.contains("%"),"the page says what happened, and that it is a draft: "+page)
		for how in Spoke.MINUTES:
			var step: Button=game.report_links.find_child("Step_"+how,true,false)
			check(step!=null and step.focus_mode==Control.FOCUS_ALL and step.text.contains(str(Spoke.MINUTES[how])),"stepping in names its minutes and takes the keyboard: "+how)
	L.select_locale("en")
	check(Ui.morning(model).contains("Who found it is not mentioned"),"the morning says it too: "+Ui.morning(model))
	game.people_surface.open_desk()
	await process_frame
	check(game.report_links.get_children().any(func(node): return node is Button and node.text.contains("spoke up: what came of it")),"and the People desk leads there")
	Ui.show(game,WHO)
	game.report_links.find_child("Step_open",true,false).pressed.emit()
	await process_frame
	check(story(model).rows[0].answer=="open" and game.report_text.text.contains("You stepped in: Say in front of everybody") and game.report_text.text.contains("I had forgotten") and game.report_links.find_child("Step_open",true,false)==null,"stepping in shows what came of it: "+game.report_text.text)
	check(Ui.morning(model)=="","and the morning has nothing open any more")
	while not model.shift_ended(): model.tick()
	model.next_business_shift()
	while not model.shift_ended(): model.tick()
	check(not Spoke.waiting(story(model)),"what nobody steps into is settled as the shift ends")
	model.next_business_shift()
	check(Ui.morning(model).contains("stop talking"),"the next small thing stands on the morning page before the first minute has run: "+Ui.morning(model))
	Ui.report(game)
	var note=game.session_panels.comparison.find_child("SpokeUp",false,false)
	check(note!=null and note.text.contains(L.t(Ui.DRAFT)),"the evening report tells it once more")
	# Somebody who leaves for another reason: no step to take, no "until the shift ends", and the page says it.
	Wellbeing.depart(model,WHO)
	for lang in ["en","es"]:
		L.select_locale(lang)
		Ui.show(game,WHO)
		await process_frame
		var gone: String=game.report_text.text
		check(gone.contains("for another reason" if lang=="en" else "por otro motivo") and not gone.contains(L.t("If you do nothing until the shift ends, it stays like this.")) and not gone.contains("%"),"who has left for another reason: "+gone)
		check(game.report_links.find_child("Step_open",true,false)==null and game.report_links.find_child("Step_alone",true,false)==null,"nothing is left to step into")
		note.free()
		Ui.report(game)
		note=game.session_panels.comparison.find_child("SpokeUp",false,false)
		check(note!=null and note.text.contains("for another reason" if lang=="en" else "por otro motivo") and not note.text.contains(L.t("If you do nothing until the shift ends, it stays like this.")),"and the evening says the same: "+(note.text if note!=null else ""))
	L.select_locale("en")
	game.queue_free()
	await process_frame

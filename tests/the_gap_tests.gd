extends "res://tests/test_case.gd"
## ACC-6228 (#1623): somebody leaves. The others speak of it over several shifts, work that nobody else had mastered takes longer for
## weeks and only doing it brings it back, and what only that person knew is named before, at the goodbye and when the crew finds it out.
const Model=preload("res://game/sim/simulation.gd")
const Lost=preload("res://game/sim/lost_experience.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Farewell=preload("res://game/ui/farewell.gd")
const People=preload("res://game/sim/people.gd")
const Practice=preload("res://game/sim/supervised_practice.gd")
const Validation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")
const Routine=preload("res://game/sim/economy_balance.gd")
const KIND=1

func run() -> void:
	L.install()
	L.select_locale("en")
	money()
	beside()
	elsewhere()
	saves()
	campaign()
	await screens()
	if failures.is_empty(): print("PASS: %d checks of the gap somebody leaves: the crew speaks of it for weeks, and experience comes back only with the work." % checks)
	quit(0 if failures.is_empty() else 1)

## Worker 1 is the only one who can do KIND; everybody else can do the rest.
func shop() -> Model:
	var model=Model.new()
	model.start_business(1)
	model.tick()
	for at in model.s.workers.size(): model.s.workers[at].skills=[0,KIND,2] if at==1 else [0,2]
	return model

func give_notice(model, leave: int=2) -> void:
	model.s.workers[1].wellbeing.notice={"given_shift":1,"leave_shift":leave,"cause":"finished exhausted"}

func gap(model) -> Dictionary: return model.s.workers[1].departed.gap[str(KIND)]

## The minutes a batch of KIND takes on top for worker 0.
func extra(model, base: int=20) -> int:
	model.s.workers[0].station=range(model.s.stations.size()).filter(func(at): return int(model.s.stations[at].kind)==KIND)[0]
	var minutes: int=Lost.extra_minutes(model,0,base)
	model.s.workers[0].station=-1
	return minutes

func money() -> void:
	var model=shop()
	give_notice(model)
	check(Lost.only(model,1)==[KIND],"only this person really knows it: %s" % [Lost.only(model,1)])
	model.s.workers[0].skills.append(KIND)
	Wellbeing.remember(model,model.s.workers[0],"qualified",KIND)
	check(Lost.only(model,1)==[KIND],"a course on the last day does not change that")
	model.s.workers[2].skills.append(KIND)
	model.s.workers[2].onboarding={"until_shift":2}
	check(Lost.only(model,1)==[KIND],"nor does a new hire")
	Wellbeing.depart(model,1)
	check(extra(model)==6 and Lost.percent(Lost.ALONE)==30,"so the work takes almost a third longer: %d of 20 minutes" % extra(model))
	check(int(model.s.workers[1].departed.gap["0"].left)==Lost.SHARED,"what others had mastered is missed for a short while")
	model.s.business.shift=2
	for shift in 20: Lost.close_shift(model)
	check(int(gap(model).left)==Lost.ALONE,"a machine that stands still teaches nobody")
	var fresh=shop()
	Wellbeing.depart(fresh,1)
	var before: int=extra(fresh)
	var figures: Array=[before]
	for shift in range(1,Lost.ALONE+1):
		fresh.s.business.shift=shift
		extra(fresh)
		Lost.close_shift(fresh)
		figures.append(extra(fresh))
	check(figures.back()==0 and figures[Lost.ALONE-1]>0,"after twelve shifts of this work it goes as before, and not sooner: %s" % [figures])
	check(range(figures.size()-1).all(func(at): return figures[at]>=figures[at+1]),"and it gets better step by step")
	var settled=shop()
	settled.s.workers[0].skills.append(KIND)
	Wellbeing.remember(settled,settled.s.workers[0],"qualified",KIND)
	settled.s.business.shift=1+Lost.SETTLED
	check(Lost.only(settled,1).is_empty(),"somebody who has done it for a week has mastered it")

## The way to keep it: practice beside the person, signed off before they go.
func beside() -> void:
	var model=shop()
	give_notice(model)
	for job in model.s.jobs: job.status="Delivered"
	for worker in model.s.workers: worker.job=-1; worker.task="Available"; worker.training=0
	Practice.start(model,0)
	check(model.s.workers[0].get("practice",{}).get("mentor",-1)==1,"the one who knows it is the one who teaches it")
	for minute in 40: if int(model.s.workers[0].get("practice",{}).get("remaining",0))>0: Practice.advance(model)
	check(Lost.only(model,1)==[KIND],"practice alone is not enough")
	Practice.sign_off(model,0,1)
	check(KIND in model.s.workers[0].skills and Lost.only(model,1).is_empty() and Farewell.only_line(model,model.s.workers[1])=="","signed off, it stays in the shop")
	Wellbeing.depart(model,1)
	check(int(gap(model).of)==Lost.SHARED and int(gap(model).peer)==0,"and the gap is short")
	check(Farewell.words_for(model,model.s.workers[1]).contains(Lost.KNACKS[KIND]) and Farewell.words_for(model,model.s.workers[1]).contains(model.s.workers[0].name+" learned it beside them"),"the goodbye says what was passed on, and to whom: "+Farewell.words_for(model,model.s.workers[1]))

func elsewhere() -> void:
	var day=shop()
	day.s.business.authored_day=true
	Wellbeing.depart(day,1)
	check(not day.s.workers[1].departed.has("gap") and extra(day)==0 and Lost.notes(day).is_empty(),"a day that was written for a role stays as it was measured")
	var helper=shop()
	helper.s.workers[1].temporary=true
	Wellbeing.depart(helper,1)
	check(not helper.s.workers[1].departed.has("gap"),"hired help whose time is over leaves no gap")

func saves() -> void:
	var model=shop()
	Wellbeing.depart(model,1)
	check(model.state_problem().is_empty(),"a gap can be saved: "+model.state_problem())
	var state=Validation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Wellbeing.valid(state),"and loaded")
	var old: Dictionary=state.duplicate(true)
	old.workers[1].departed.erase("gap")
	check(Wellbeing.valid(old),"a save from before it loads")
	for change in [["left",13],["left",-1],["of",7],["run",9],["run","x"],["peer",99],["peer",-2]]:
		var broken: Dictionary=state.duplicate(true)
		broken.workers[1].departed.gap[str(KIND)][change[0]]=change[1]
		check(not Wellbeing.valid(broken),"a damaged gap is refused: %s" % [change])
	for key in ["8","-1","x","01"]:
		var broken: Dictionary=state.duplicate(true)
		broken.workers[1].departed.gap[key]=broken.workers[1].departed.gap[str(KIND)]
		check(not Wellbeing.valid(broken),"an unknown process is refused: "+key)

## Sixteen real shifts of a shop that buys material and serves its machines. Two days after Jules, somebody else has the course.
func played() -> Dictionary:
	var run: Dictionary={"said":{},"left":[]}
	Routine.run_campaign(1,1,"sensible",false,func(model):
		var shift: int=int(model.s.business.shift)
		Wellbeing.ensure(model)
		var who: Dictionary=model.s.workers[1]
		run.model=model
		if shift==1:
			for at in model.s.workers.size(): if at!=1: model.s.workers[at].skills.erase(KIND)
			if KIND not in who.skills: who.skills.append(KIND)
			give_notice(model)
		for worker in model.s.workers: if not worker.has("departed"): worker.wellbeing.merge({"morale":80,"fatigue":0},true) # nobody else goes
		if shift==4:
			model.s.workers[2].skills.append(KIND)
			Wellbeing.remember(model,model.s.workers[2],"qualified",KIND)
		if not who.has("departed"): return
		run.said[shift]=Lost.notes(model)
		run.left.append(int(who.departed.gap[str(KIND)].left))
		,Callable(),16)
	return run

func campaign() -> void:
	var run: Dictionary=played()
	var who: String=run.model.s.workers[1].name
	check(run.said.size()==15,"sixteen shifts were played, fifteen of them without Jules: %d" % run.said.size())
	if run.said.size()<15: return
	check(run.said[2].size()==1 and run.said[2][0].contains(who+" handed in notice, and nobody agreed anything"),"on the first day they speak about how it came to this: %s" % [run.said[2]])
	check(run.said[3].any(func(line): return line.contains("Who does the work of %s now? Nobody here can do Assembly." % who)),"on the next day somebody asks who will do the work: %s" % [run.said[3]])
	check(run.said[4].any(func(line): return line.contains("I keep wondering how %s did it" % who)),"then somebody else tries: %s" % [run.said[4]])
	check(run.said[11].any(func(line): return line.contains("I still look up when the door opens")),"nine shifts later they still look up: %s" % [run.said[11]])
	check(run.said.values().filter(func(lines): return not lines.is_empty()).size()>=5,"the crew speaks of it on at least five days")
	check(run.said.values().any(func(lines): return lines.any(func(line): return line.contains(Lost.KNACKS[KIND]))),"and finds out what only that person knew: %s" % [run.said])
	check(run.left[2]==Lost.ALONE and run.left[7]>=Lost.ALONE-6 and run.left[12]>0 and run.left[14]==0,"the course was bought, and it still takes weeks: %s" % [run.left])
	check(run.model.s.jobs.any(func(job): return JSON.stringify(job).contains("Somebody who knew this work well has left")),"an order says why it took longer")
	check(run.model.state_problem().is_empty(),"the campaign can be saved: "+run.model.state_problem())
	check(JSON.stringify(played().model.s)==JSON.stringify(run.model.s),"a replay is the same")
	L.select_locale("es")
	for lines in run.said.values(): for line in lines: check(L.dynamic(line)!=line and not L.dynamic(line).contains("Assembly"),"in Spanish too: "+L.dynamic(line))
	L.select_locale("en")

func screens() -> void:
	var game: Node=load("res://main.tscn").instantiate()
	root.add_child(game)
	root.size=Vector2i(800,600)
	await process_frame
	game.shell.launch(1,false)
	game.report_back.pressed.emit()
	var model=game.model
	Wellbeing.ensure(model)
	for at in model.s.workers.size(): if at!=1: model.s.workers[at].skills.erase(KIND)
	if KIND not in model.s.workers[1].skills: model.s.workers[1].skills.append(KIND)
	give_notice(model,3)
	for lang in ["en","es"]:
		L.select_locale(lang)
		game.talk_to_worker(1)
		await process_frame
		check(game.report_text.text.contains("Nobody else here really knows this work: Assembly" if lang=="en" else "Nadie más conoce de verdad este trabajo"),"the person's page says what would be lost, while there is time: "+game.report_text.text)
	L.select_locale("en")
	Wellbeing.depart(model,1)
	Farewell.show(game,model,int(model.s.minute))
	await process_frame
	var goodbye=game.find_children("Farewell*","AcceptDialog",false,false)
	check(goodbye.size()==1 and goodbye[0].find_child("Words",true,false).text.contains("Nobody asked how they did it"),"the goodbye says that nobody asked")
	if goodbye.size()==1:
		var words: RichTextLabel=goodbye[0].find_child("Words",true,false)
		check(words.focus_mode==Control.FOCUS_ALL and words.scroll_active,"and can be read to the end with the keyboard")
		check(goodbye[0].size.x<=800 and goodbye[0].size.y<=560,"and fits a small window: %s" % goodbye[0].size)
		goodbye[0].confirmed.emit()
	Farewell.report(game)
	var note=game.session_panels.comparison.find_child("Gap",false,false)
	check(note!=null and note.text.contains("Assembly takes about 30% longer") and note.text.contains(model.s.workers[1].name),"the evening report says what is missing and how it comes back: "+("" if note==null else note.text))
	L.select_locale("en")
	game.queue_free()
	await process_frame

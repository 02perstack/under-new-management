extends "res://tests/test_case.gd"
## ACC-6250 (#1624): say what was good and why, in the way the person likes, and five shifts later they dare to ask for something new.
const Model=preload("res://game/sim/simulation.gd")
const Thanks=preload("res://game/sim/recognition.gd")
const Ui=preload("res://game/ui/recognition_ui.gd")
const Prep=preload("res://game/sim/shift_preparation.gd")
const Validation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle() -> void:
	for frame in 3: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	deeds()
	saying()
	later()
	saves()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await screen()
	await small()
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d recognition checks: a thank-you names the work and the reason, and a good one changes what somebody dares later." % checks)
	quit(0 if failures.is_empty() else 1)

## A shop in which Mara (0, likes it quiet) and Jules (1, likes it said aloud) each did the last step of an order that left in time.
func shop(campaign: bool=false) -> Model:
	var model=Model.new()
	model.start_business(1,1,campaign)
	model.s.release_paused=true
	for minute in 5: model.tick()
	for who in 2:
		var job: Dictionary=model.s.jobs[who]
		job.finished=int(model.s.minute)
		job.last_operator=who
	return model

func deed_of(model, who: int, kind: String) -> Dictionary:
	for deed in Thanks.deeds(model,who): if deed.kind==kind: return deed
	return {}

func last_seen(model, who: int) -> String: return Thanks.seen(model.s.workers[who],Thanks.said(model,who).back())

func deeds() -> void:
	var model=shop()
	check(Thanks.PREFERENCES.slice(0,2)==["private","public"],"the two people of this test like different things")
	check(deed_of(model,0,"order").get("ref")==0 and deed_of(model,1,"order").get("ref")==1,"each is thanked for their own order: "+str(Thanks.deeds(model,0)))
	check(Thanks.deeds(model,2).is_empty(),"nothing is made up for somebody who finished nothing")
	model.s.jobs[0].finished=int(model.s.jobs[0].due)+1
	check(deed_of(model,0,"order").is_empty(),"a late order is not praised")
	model.Wellbeing.remember(model,model.s.workers[2],"coached",1,0)
	check(deed_of(model,2,"help").get("name")==model.s.workers[0].name,"helping a colleague counts as good work: "+str(Thanks.deeds(model,2)))
	model.SafetyIncidents.report(model,3,0,model.SafetyIncidents.REPORT_HAZARDS[0],"The guard is loose")
	check(deed_of(model,3,"spoke").get("ref")==1,"so does speaking up: "+str(Thanks.deeds(model,3)))
	var played=Model.new() # a real shift, nothing set by hand
	played.start_business(1)
	while not played.shift_ended() and not played.s.jobs.any(func(job): return int(job.finished)>=0): played.tick()
	check(range(played.s.workers.size()).any(func(who): return not deed_of(played,who,"order").is_empty()),"ordinary work gives something to name: minute %d" % int(played.s.minute))
	model.s.business.shift+=2
	model.s.business.shift_start=int(model.s.minute)+2*model.SHIFT_LENGTH
	check(range(4).all(func(who): return Thanks.deeds(model,who).is_empty()),"thanks come while people still remember")

func saying() -> void:
	var model=shop()
	var before: String=JSON.stringify(model.s)
	for bad in [[-1,"order","helped","private"],[0,"order","loudest","private"],[0,"help","helped","private"],[0,"order","helped","poster"]]:
		check(Thanks.say(model,bad[0],{"kind":bad[1],"ref":0,"name":""},bad[2],bad[3])!="" and JSON.stringify(model.s)==before,"refused without a change: "+str(bad))
	check(not Thanks.knows(model,0) and Thanks.ask(model,0)=="" and Thanks.knows(model,0) and not Thanks.knows(model,1),"you learn what somebody likes by asking")
	check(Thanks.say(model,0,deed_of(model,0,"order"),"helped","private")=="","quietly, with the reason")
	check(not model.within_worker_calendar(model.s.workers[0]) and model.within_worker_calendar(model.s.workers[2]),"only the two of you stop for it")
	check(last_seen(model,0)=="private_right","it lands")
	check(Thanks.say(model,0,Thanks.VAGUE,"none","private")!="","once a shift, not as a habit")
	check(Thanks.say(model,1,deed_of(model,1,"order"),"helped","private")=="" and last_seen(model,1)=="private_wrong" and Thanks.knows(model,1),"somebody who likes an audience misses one, and now you know")
	var loud=shop()
	check(Thanks.say(loud,0,deed_of(loud,0,"order"),"helped","public")=="" and last_seen(loud,0)=="public_wrong","the right words in the wrong place do not land")
	check(Prep.crew(loud).all(func(at): return not loud.within_worker_calendar(loud.s.workers[at])),"in front of everybody means that everybody stops")
	for case in [[Thanks.VAGUE,"none","vague"],[deed_of(loud,1,"order"),"better","better_public"],[deed_of(loud,1,"order"),"none","no_reason"],[deed_of(loud,1,"order"),"helped","public_right"]]:
		var fresh=shop()
		check(Thanks.say(fresh,1,case[0],case[1],"public")=="" and last_seen(fresh,1)==case[2],"what you say decides what you see: %s" % case[2])
	var alone=shop()
	for at in range(1,alone.s.workers.size()): alone.s.workers[at].departed={"minute":0,"shift":1,"cause":"test"}
	check(Thanks.say(alone,0,deed_of(alone,0,"order"),"helped","public")!="","without a crew there is no front of the crew")

## The same run twice: with a good thank-you Jules asks for something new a week later, without one Jules does not.
func later() -> void:
	var offers: Array=[]
	for how in [["helped","public"],["helped","private"],["better","public"],[]]:
		var model=shop()
		if not how.is_empty(): check(Thanks.say(model,1,deed_of(model,1,"order"),how[0],how[1])=="","said: "+str(how))
		model.s.business.shift+=Thanks.LATER-1
		check(Thanks.offers(model).is_empty(),"not the day after")
		model.s.business.shift+=1
		offers.append(Thanks.offers(model).size())
	check(offers==[1,0,0,0],"only the thank-you that landed changes what Jules dares: "+str(offers))
	var model=shop()
	Thanks.say(model,1,deed_of(model,1,"order"),"helped","public")
	for minute in 5: model.tick()
	model.s.business.shift+=Thanks.LATER
	var plain=model.copy_model()
	plain.mentor_worker(1)
	check(Thanks.answer(model,1,true)=="","you say yes: "+str(model.s.workers[1]))
	check(model.s.workers[1].has("practice") and int(model.s.workers[1].practice.remaining)==int(plain.s.workers[1].practice.remaining)-Thanks.WATCHED,"the practice starts, and it is shorter, because Jules has watched: "+str(model.s.workers[1].get("practice")))
	check(Thanks.offers(model).is_empty() and Thanks.answer(model,1,true)!="","asked and answered once")
	check(model.state_problem().is_empty(),"the state is sound: "+model.state_problem())
	for minute in 25: model.tick()
	check(int(model.s.workers[1].practice.remaining)==0 and model.state_problem().is_empty(),"and the practice comes to its end: "+str(model.s.workers[1].practice))
	var no=shop()
	Thanks.say(no,1,deed_of(no,1,"order"),"helped","public")
	no.s.business.shift+=Thanks.LATER
	check(Thanks.answer(no,1,false)=="" and Thanks.offers(no).is_empty() and not no.s.workers[1].has("practice"),"no is an answer too")
	var busy=shop()
	Thanks.say(busy,1,deed_of(busy,1,"order"),"helped","public")
	busy.s.business.shift+=Thanks.LATER
	check(Thanks.answer(busy,1,true)!="" and Thanks.offers(busy).size()==1,"while nobody is free the wish stays open")

func saves() -> void:
	var model=shop()
	check(not model.s.workers.any(func(worker): return worker.has(Thanks.KEY)) and Thanks.valid_state(model.s),"a save from before this page is sound")
	Thanks.ask(model,2)
	Thanks.say(model,0,deed_of(model,0,"order"),"helped","private")
	var state=Validation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Model.broken_system(state).is_empty() and model.state_problem().is_empty(),"and one with thanks can be saved: %s %s" % [Model.broken_system(state),model.state_problem()])
	for damage in [func(r): r.deed.name=7,func(r): r.why="x",func(r): r.place=3,func(r): r.minute=-1,func(r): r.answer="maybe",func(r): r.deed={"kind":"order"},func(r): r.erase("heard"),func(r): r.shift=99]:
		var broken: Dictionary=state.duplicate(true)
		damage.call(broken.workers[0][Thanks.KEY].said[0])
		check(not Thanks.valid_state(broken),"a damaged record is refused: "+str(broken.workers[0][Thanks.KEY].said[0]))
	# Who moves to a second site takes along what was said to them, and what they like.
	var moved: Dictionary=preload("res://game/sim/site_market.gd").take_last_worker(model.copy_model().s)
	check(moved.name==model.s.workers[3].name,"the last one moves")
	Thanks.ask(model,3)
	moved=preload("res://game/sim/site_market.gd").take_last_worker(model.copy_model().s)
	check(moved[Thanks.KEY].likes==Thanks.PREFERENCES[3],"and is still the same person there: "+str(moved.get(Thanks.KEY)))

func control(key: String) -> Control:
	for b in game.report_links.get_children(): if b.name==key and not b.is_queued_for_deletion(): return b
	return null

func choose(key: String, value: String) -> void:
	var pick: OptionButton=control(key)
	check(pick!=null,"the page has "+key)
	if pick==null: return
	for index in pick.item_count:
		if str(pick.get_item_metadata(index))==value:
			pick.select(index)
			pick.item_selected.emit(index)
			return
	check(false,"%s offers %s" % [key,value])

func links() -> Array:
	return game.report_links.get_children().filter(func(b): return b is Button and not b.is_queued_for_deletion()).map(func(b): return b.text)

func text() -> String: return game.report_text.text

func screen() -> void:
	var model=shop(true)
	game.model=model
	game.ghost=model.copy_model()
	game.refresh()
	game.people_surface.open_desk()
	check("Say thank you" in links(),"the People desk leads to it")
	game.shift_rituals.show_huddle()
	check("Say thank you" in links(),"and so does the huddle")
	game.talk_to_worker(1)
	check("Say thank you" in links(),"and the person's own page")
	game.report_links.get_children().filter(func(b): return b is Button and b.text=="Say thank you")[0].pressed.emit()
	await settle()
	game.report_back.pressed.emit()
	await settle()
	check("Teach a job (four steps)" in links(),"Back returns to where you came from: "+str(links()))
	Ui.open(game,1)
	await settle()
	check(text().contains("You have not asked Jules how they like to be thanked."),"what you do not know is said: "+text())
	control("AskHow").pressed.emit()
	await settle()
	check(text().contains("In front of everybody"),"Jules answers: "+text())
	choose("Deed","order:1")
	choose("Why","helped")
	choose("Place","public")
	control("SayThanks").pressed.emit()
	await settle()
	check(text().contains("Order 02 was finished in time, and you did the last step.") and text().contains("somebody claps"),"the page shows what you said and what you saw: "+text())
	check(not RegEx.create_from_string("[+-]\\d|/100|%|score|points").search(text()),"no score anywhere: "+text())
	check(control("SayThanks")==null,"nobody is thanked twice in a shift")
	model.s.business.shift+=Thanks.LATER
	for minute in 5: model.tick()
	game.CampaignProgressUI.show_morning(game)
	await settle()
	check(text().contains("Jules has a wish"),"a week later the morning says so: "+text())
	Ui.open(game,1)
	await settle()
	check(text().contains("On shift 1 you said") and text().contains("I would like to learn a step that I cannot do yet."),"the wish names the words that led to it: "+text())
	control("WishYes").pressed.emit()
	await settle()
	check(model.s.workers[1].has("practice"),"yes starts the practice")
	L.select_locale("es")
	Ui.open(game,1)
	await settle()
	for english in ["Order 02","you did","somebody","shift","Thank"]: check(not text().contains(english),"in Spanish too, without '%s': %s" % [english,text()])
	for event in model.s.event_history.filter(func(row): return str(row.text).contains("thank")): check(not L.dynamic(str(event.text)).contains("thank"),"and in the log: "+L.dynamic(str(event.text)))
	L.select_locale("en")

## The smallest window, the largest text, Spanish: every control is whole once it is scrolled to, and works without a mouse.
func small() -> void:
	game.model=shop()
	game.ghost=game.model.copy_model()
	L.select_locale("es")
	root.size=Vector2i(800,600)
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	game.layout_floor_toolbar()
	Ui.open(game,0)
	await settle()
	for part in game.report_links.get_children():
		if not part.visible: continue
		game.report_scroll.ensure_control_visible(part)
		await process_frame
		var room: Rect2=game.report_scroll.get_global_rect()
		check(room.grow(1).encloses(part.get_global_rect()),"%s is reached and whole at 800x600: %s in %s" % [part.name,part.get_global_rect(),room])
		if part is BaseButton: check(part.focus_mode==Control.FOCUS_ALL,"%s takes the keyboard" % part.name)
	L.select_locale("en")

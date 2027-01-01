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
	supported()
	long_shift()
	edges()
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

## The edges of what can be thanked, and for how long everybody stands still.
func edges() -> void:
	var model=shop()
	var order: Dictionary=deed_of(model,0,"order")
	check(Thanks.say(model,0,order,"helped","private")=="","thanked")
	for minute in Thanks.TALK_MINUTES-1: model.tick()
	check(Thanks.TALK_MINUTES==2 and not model.within_worker_calendar(model.s.workers[0]),"one minute later they still talk")
	model.tick()
	check(model.within_worker_calendar(model.s.workers[0]),"after two minutes the work goes on")
	model.s.business.shift+=1
	check(Thanks.deeds(model,0).is_empty() and Thanks.say(model,0,order,"helped","private")=="Choose something that this person really did.","the same work is not thanked twice")
	var late=shop()
	while not late.shift_ended(): late.tick()
	var worked: int=int(late.s.jobs[0].finished)
	late.next_business_shift()
	check(int(late.s.minute)>worked and not deed_of(late,0,"order").is_empty(),"the work of the last shift can be thanked")
	while not late.shift_ended(): late.tick()
	late.next_business_shift()
	check(not Thanks.deeds(late,0).any(func(deed): return deed.kind=="order" and deed.ref==0),"the one before that not")
	L.select_locale("es")
	var said: Dictionary={"help":{"kind":"help","ref":1,"name":"Jules"},"spoke":{"kind":"spoke","ref":1,"name":model.station_name(model.s.stations[0])}}
	for kind in said:
		for why in ["none","helped"]:
			var words: String=Ui.words(model,said[kind],why)
			check(RegEx.create_from_string("(?i)\\b(you|this|step|what|here|now|work|could)\\b").search(words)==null and not words.contains(model.TYPES[1]),"%s %s is Spanish: %s" % [kind,why,words])
	check(Ui.words(model,said.help,"none").contains(L.t(model.TYPES[1])) and L.t(model.TYPES[1])!=model.TYPES[1],"with the step by its Spanish name: "+Ui.words(model,said.help,"none"))
	L.select_locale("en")

## After a night run the last shift began long before; what was done on its day still counts.
func long_shift() -> void:
	var model=shop(true)
	model.SafetyIncidents.report(model,1,0,model.SafetyIncidents.REPORT_HAZARDS[0],"The guard is loose","concern",false)
	while not model.shift_ended(): model.tick()
	for index in 2: model.s.workers[index].skills=[0,1]
	check(model.Delegation.appoint(model,"floor",0,1,500).contains("Mara") and model.start_night()=="","the crew works through the night")
	while not model.shift_ended(): model.tick()
	model.next_business_shift()
	check(int(model.s.minute)-model.SHIFT_LENGTH>5 and int(model.s.business.shift)==2,"the day before is more than one shift length ago")
	check(not deed_of(model,0,"order").is_empty() and not deed_of(model,1,"spoke").is_empty(),"and is not forgotten: %s %s" % [Thanks.deeds(model,0),Thanks.deeds(model,1)])
	var state=Validation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Validation.check_state(state),"the save is sound")
	state.business.last_start=int(state.business.shift_start)+1
	check(not Validation.check_state(state),"a last shift that began after this one is refused")
	while not model.shift_ended(): model.tick()
	model.next_business_shift()
	check(deed_of(model,1,"spoke").is_empty() and not model.s.business.has("last_start"),"after an ordinary day it is over")

## Praise only for what happened, and "what it did for somebody" only where the records show it.
func supported() -> void:
	var model=shop()
	var order: Dictionary=deed_of(model,1,"order")
	check(Thanks.supports(model,1,order),"an order in time did something for the customer")
	for key in ["returned_at","replaced_by"]:
		model.s.jobs[1][key]=int(model.s.minute)
		check(deed_of(model,1,"order").is_empty(),"but not when it came back (%s)" % key)
		model.s.jobs[1].erase(key)
	model.SafetyIncidents.report(model,1,0,model.SafetyIncidents.REPORT_HAZARDS[0],"The guard is loose")
	var spoke: Dictionary=deed_of(model,1,"spoke")
	check(not spoke.is_empty() and not Thanks.supports(model,1,spoke),"speaking up is good work, but nobody has looked yet")
	var before: String=JSON.stringify(model.s)
	check(Thanks.say(model,1,spoke,"helped","public")=="The records do not show yet what this did for somebody." and JSON.stringify(model.s)==before,"so it cannot be said")
	model.SafetyIncidents.investigate(model,int(spoke.ref),0,"Pull at the guard")
	check(Thanks.supports(model,1,spoke) and Thanks.say(model,1,spoke,"helped","public")=="","once somebody looks at it, it can")
	model.Wellbeing.remember(model,model.s.workers[2],"coached",1,0)
	model.s.workers[0].skills.erase(1)
	check(not Thanks.supports(model,2,deed_of(model,2,"help")),"a learner who may not do the step yet stands in for nobody")
	model.s.workers[0].skills.append(1)
	check(Thanks.supports(model,2,deed_of(model,2,"help")),"afterwards it is true")
	check(not Thanks.supports(model,1,Thanks.VAGUE),"and empty words did nothing for anybody")
	for gain in [false,true]: idea(gain)

## An idea of Mara, asked for by a button: it is hers to be thanked for once it was tried and measured.
func idea(gain: bool) -> void:
	var made=shop()
	made.Wellbeing.ensure(made)
	made.log_event("Mara waited 12m at the press for a pallet")
	made.Wellbeing.raise_idea(made,int(made.Wellbeing.idea_sources(made)[0].event),"Remove the cause of this delay")
	check(made.s.improvements.size()==1 and deed_of(made,0,"idea").is_empty(),"an idea that was only asked for is no deed")
	var declined=made.copy_model()
	declined.Wellbeing.respond_idea(declined,0,"decline","Not a priority this shift")
	check(declined.s.improvements[0].status=="declined" and deed_of(declined,0,"idea").is_empty(),"nor is one that was declined")
	made.s.completed=2
	made.s.jobs[3].status="Waiting"
	made.Wellbeing.respond_idea(made,0,"fund")
	check(made.s.improvements[0].status=="trial" and deed_of(made,0,"idea").is_empty(),"a trial shows nothing yet")
	made.s.minute+=1
	made.Wellbeing.measure_idea(made,0)
	if gain: made.s.jobs[3].status="Delivered"
	made.s.business.shift+=1
	made.Wellbeing.measure_idea(made,0)
	check(made.s.improvements[0].status=="measured" and not deed_of(made,0,"idea").is_empty(),"a measured one is good work: "+str(made.s.improvements))
	check(Thanks.supports(made,0,deed_of(made,0,"idea"))==gain,"and it helped only when something got better (gain: %s)" % gain)
	L.select_locale("es")
	check(Ui.words(made,deed_of(made,0,"idea"),"none")=="Viniste con una idea: %s." % L.t("Remove the cause of this delay") and L.t("Remove the cause of this delay")!="Remove the cause of this delay","the idea is shown in Spanish: "+Ui.words(made,deed_of(made,0,"idea"),"none"))
	L.select_locale("en")
	made.s.business.shift+=3
	made.s.business.shift_start=int(made.s.minute)+2*made.SHIFT_LENGTH
	check(deed_of(made,0,"idea").is_empty(),"not for ever")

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
	for yes in [false,true]: # several thank-yous are one wish, and one answer
		var often=shop()
		for day in 3:
			often.s.jobs[1].finished=int(often.s.minute)
			often.s.jobs[1].id=day
			check(Thanks.say(often,1,deed_of(often,1,"order"),"helped","public")=="","thanked on day %d" % day)
			often.s.business.shift+=1
		for index in 3: often.s.jobs[index].id=index
		for minute in 10: often.tick()
		often.s.business.shift+=Thanks.LATER
		check(Thanks.offers(often).size()==1 and Thanks.answer(often,1,yes)=="","one wish after three thank-yous")
		often.s.workers[1].erase("practice")
		check(Thanks.offers(often).is_empty() and Thanks.answer(often,1,yes)!="","and the answer (yes: %s) closes it: %s" % [yes,Thanks.offers(often)])
		often.s.jobs[1].finished=int(often.s.minute)
		often.s.jobs[1].due=int(often.s.minute)
		often.s.jobs[1].last_operator=1
		for rec in Thanks.said(often,1): rec.deed.ref=90
		check(Thanks.say(often,1,deed_of(often,1,"order"),"helped","public")=="","a new one after the answer")
		check(Thanks.offers(often).is_empty(),"is not a wish at once")
		often.s.business.shift+=Thanks.LATER
		check(Thanks.offers(often).size()==1,"but it is a week later: "+str(Thanks.said(often,1)))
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
	choose("Deed","vague:0")
	var why: OptionButton=control("Why")
	check(why.is_item_disabled(1) and control("NoProof").visible,"what the records do not show cannot be picked, and the page says why")
	choose("Deed","order:1")
	check(not why.is_item_disabled(1) and not control("NoProof").visible,"an order that left in time can be")
	choose("Why","helped")
	choose("Deed","vague:0")
	check(why.get_selected_metadata()=="none","and a choice that is not true any more goes back")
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

	# Only two people: nobody has "two of the others" to look at.
	var two=shop()
	for at in range(2,two.s.workers.size()): two.s.workers[at].departed={"minute":0,"shift":1,"cause":"test"}
	check(Thanks.say(two,1,deed_of(two,1,"order"),"better","public")=="","said in front of one other person")
	for lang in ["en","es"]:
		L.select_locale(lang)
		var seen: String="\n".join(Ui.earlier(two,1))
		check(not seen.contains("Two of the others") and not seen.contains("Dos del equipo") and seen.contains(L.t(Ui.BETTER_ONE).format({"name":"Jules"})) and (lang=="en" or L.t(Ui.BETTER_ONE)!=Ui.BETTER_ONE),"one other person is one: "+seen)
		check(L.t("The records of this shift and the last one name nothing that %s did alone. Wait until there is something to name.").contains("alone" if lang=="en" else "sin ayuda"),"and the page says that only work done alone counts")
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

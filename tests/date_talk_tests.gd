extends "res://tests/finance_surface_tests.gd"
## #1671: a talk with a customer's planner about a later date. The planner has a limit and fears, drawn from the run's seed;
## what the player hears are signs with a stated uncertainty; a cornered planner accepts less; the best deal is the one that
## both can defend; and it all goes through the order's own date, price and credit. By mouse, keyboard, in English and Spanish.
const Talk=preload("res://game/sim/date_talk.gd")
const TalkPage=preload("res://game/ui/date_talk_ui.gd")
const Agreement=preload("res://game/sim/service_agreement.gd")
const Save=preload("res://game/sim/save_validation.gd")
const DELAY=30 ## minutes between the first date and the one the order needs
const SIGNS=2000

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	drawn()
	signs()
	defended()
	corner()
	threat_accepted()
	books()
	six_turns()
	left_open()
	saves()
	elsewhere()
	wording()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.launch(1,false)
	await settle()
	await page_deal(game)
	await page_broken(game)
	await small_windows(game)
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: date talk %d checks: signs, corner, both sides, books, saves, mouse, keyboard, Spanish and small windows." % checks)
	quit(1 if not failures.is_empty() else 0)

## A new order of a named customer that will be DELAY minutes later than promised, counted to the date with time to spare.
func late_order(model) -> Dictionary:
	for other in model.s.jobs: other.due=model.shift_limit()+5000 # it goes first, so its own date does not move the estimate
	model.s.business.booked_bid=Model.BID_CUSTOMERS[0].duplicate()
	model.release_booked_bid()
	var job: Dictionary=model.s.jobs.back()
	job.due=int(model.s.minute)+1
	job.due=int(model.later_date(int(job.id)).get("due",0))-DELAY
	check(int(job.due)>int(model.s.minute) and int(model.later_date(int(job.id)).get("due",0))==int(job.due)+DELAY,"the order will be late: %s" % [model.later_date(int(job.id))])
	return job

func shop():
	var model=Model.new()
	model.start_business(1,1,true)
	late_order(model)
	return model

## Looks for a run in which the planner is as wanted.
func seek(model, wanted: Callable) -> void:
	for run_seed in 5000:
		model.s.class_seed=run_seed
		if wanted.call(): return
	check(false,"a run with such a planner exists")

## A planner who fears only blame and can sign the date needed, but not under much pressure.
func nervous(model, job: Dictionary) -> void:
	seek(model,func(): return Talk.fears(model,job)==["blame"] and Talk.limit(model,job)>=DELAY+20 and Talk.limit(model,job)<DELAY+45)

func drawn() -> void:
	var model=shop()
	var job: Dictionary=model.s.jobs.back()
	var limits: Dictionary={}
	var sizes: Dictionary={}
	var feared: Dictionary={}
	for run_seed in SIGNS:
		model.s.class_seed=run_seed
		limits[Talk.limit(model,job)]=true
		var fears: Array=Talk.fears(model,job)
		sizes[fears.size()]=true
		for fear in fears: feared[fear]=true
		if fears.size()==2 and fears[0]==fears[1]: check(false,"two fears are two different ones")
	check(limits.keys().min()==Talk.LIMIT_FROM and limits.keys().max()==Talk.LIMIT_TO and limits.keys().all(func(each): return int(each)%5==0),"the limits lie where the page says: %s" % [limits.keys()])
	check(sizes.size()==2 and sizes.has(1) and sizes.has(2) and feared.size()==Talk.FEARS.size(),"one or two fears, and every fear occurs")
	check(Talk.fears(model,job)==Talk.fears(model.copy_model(),job) and Talk.limit(model,job)==Talk.limit(model.copy_model(),job),"a copy meets the same person")
	check(not Talk.contact(job).is_empty() and Talk.contact(job)==Talk.contact({"customer":job.customer}),"a customer always sends the same person")

## The uncertainty on the page is the uncertainty of the draws.
func signs() -> void:
	var model=shop()
	var job: Dictionary=model.s.jobs.back()
	var id: int=int(job.id)
	var right: int=0
	var reproached: int=0
	var far: int=0
	for run_seed in SIGNS:
		model.s.class_seed=run_seed
		job.erase("date_talk")
		if Talk.say(model,id,"ask")!="" or Talk.say(model,id,"door")!="":
			check(false,"a question and an open door can be said")
			return
		var asked: Dictionary=job.date_talk.steps[0]
		if Talk.FEARS[asked.heard] in Talk.fears(model,job): right+=1
		if int(asked.mood)==Talk.START+1: reproached+=1
		far=maxi(far,absi(int(job.date_talk.steps[1].heard)-int(job.due)-Talk.limit(model,job)))
	check(absf(float(right)/SIGNS-0.75)<0.05,"3 in 4 signs of a fear are right: %d of %d" % [right,SIGNS])
	check(absf(float(reproached)/SIGNS-0.25)<0.05,"1 in 4 questions is heard as a reproach: %d of %d" % [reproached,SIGNS])
	check(far==Talk.GIVE_OR_TAKE,"the time they name is up to 20 minutes off: %d" % far)

func defended() -> void:
	var model=shop()
	var job: Dictionary=model.s.jobs.back()
	var id: int=int(job.id)
	nervous(model,job)
	var terms: Dictionary=model.later_date(id)
	var price: int=int(job.price)
	var was: int=int(job.due)
	check(Talk.say(model,id,"letter")=="" and job.date_talk.end=="deal","an offer that answers the fear is accepted: %s" % [job.date_talk])
	check(int(job.due)==int(terms.due) and int(job.price)==price and job.renegotiated,"the order has the new date and its full price")
	check(Talk.theirs(model,job) and Talk.yours(job.date_talk) and int(job.date_talk.goodwill)==1 and model.LatePayers.goodwill(model,job.customer)==1,"both can defend it, and it earns goodwill")
	check(int(job.date_talk.due)==was and int(terms.discount)>0,"the contract way would have cost money")
	var kept: int=model.s.hash()
	check(Talk.say(model,id,"letter").contains("once") and Talk.leave(model,id)!="" and model.ask_later_date(id).contains("once") and model.s.hash()==kept,"nothing happens twice")
	check(model.state_problem().is_empty(),"the books agree: "+model.state_problem())
	# The same planner with a date that has no time to spare, and with an offer that answers nothing.
	var other=shop()
	var second: Dictionary=other.s.jobs.back()
	nervous(other,second)
	check(Talk.say(other,int(second.id),"letter",false)=="" and second.date_talk.end=="deal" and not Talk.yours(second.date_talk) and int(second.date_talk.goodwill)==0 and int(second.due)==int(terms.due)-Talk.MARGIN,"a date without time to spare can be agreed and not defended: %s" % [second.date_talk])

## Pressing the same planner ends worse for both than asking did.
func corner() -> void:
	var model=shop()
	var job: Dictionary=model.s.jobs.back()
	var id: int=int(job.id)
	nervous(model,job)
	var date: int=int(job.due)
	var price: int=int(job.price)
	for move in Talk.ANSWERS: for mood in Talk.BREAKS: check(Talk.allowance(model,job,move,mood+1)<Talk.allowance(model,job,move,mood),"%s: more cornered, less accepted" % move)
	check(Talk.allowance(model,job,"cut",1)==Talk.allowance(model,job,"letter",1)-Talk.UNCOVERED,"with nothing to show they accept less")
	check(Talk.say(model,id,"ultimatum")=="" and job.date_talk.end=="" and int(job.date_talk.cornered)==3,"the threat is refused and corners them: %s" % [job.date_talk])
	check(Talk.say(model,id,"promise")=="" and int(job.date_talk.cornered)==3,"after a last word that was not the last, a promise calms nobody")
	check(Talk.say(model,id,"letter")=="" and job.date_talk.end=="broken","the offer they would have taken at first now ends the talk")
	check(int(job.due)==date and int(job.price)==price and not job.has("renegotiated") and int(job.date_talk.goodwill)==-1 and model.LatePayers.goodwill(model,job.customer)==-1,"no new date for them, a late order and less goodwill for you")
	check(model.later_date(id).has("error") and model.ask_later_date(id).contains("broke off") and int(job.due)==date,"and the contract way is closed")
	check(model.state_problem().is_empty(),"the books agree: "+model.state_problem())

## A threat can work, and costs goodwill: that is the temptation.
func threat_accepted() -> void:
	var model=shop()
	var job: Dictionary=model.s.jobs.back()
	seek(model,func(): return Talk.limit(model,job)>=DELAY+45)
	check(Talk.say(model,int(job.id),"ultimatum")=="" and job.date_talk.end=="deal" and int(job.date_talk.discount)==0,"a planner with room gives in to a threat")
	check(not Talk.theirs(model,job) and int(job.date_talk.goodwill)==-1,"and cannot defend it, which costs goodwill")

func books() -> void:
	var model=shop()
	var job: Dictionary=model.s.jobs.back()
	var price: int=int(job.price)
	seek(model,func(): return "gift" in Talk.fears(model,job))
	check(Talk.say(model,int(job.id),"cut")=="" and job.date_talk.end=="deal" and int(job.price)==price-Talk.discount(price) and Talk.discount(price)>0,"a lower price is on the order: %s" % [job.date_talk])
	check(str(model.s.events[0]).contains("agrees after a talk") and str(job.trace.back()).contains(model.dollars(Talk.discount(price))),"the log and the order say so")
	model=shop()
	job=model.s.jobs.back()
	seek(model,func(): return "again" in Talk.fears(model,job))
	check(Talk.say(model,int(job.id),"credit")=="" and int(job.get("breach_credit",0))==Talk.credit(price) and int(job.price)==price,"money back is on the order")
	var cash: float=float(model.s.cash)
	model.s.minute=int(job.due)+1
	Agreement.pay_breaches(model)
	Agreement.pay_breaches(model)
	check(roundi(cash-float(model.s.cash))==Talk.credit(price),"and is paid once when the new date is missed too")

func six_turns() -> void:
	var model=shop()
	var job: Dictionary=model.s.jobs.back()
	var id: int=int(job.id)
	seek(model,func(): return [3,4].all(func(turn): return Talk.draw(model,job,"reproach",turn)>=Talk.REPROACH))
	for move in ["promise","door","door"]: check(Talk.say(model,id,move)=="" and int(job.date_talk.cornered)==0,"%s calms them" % move)
	var kept: int=model.s.hash()
	check(Talk.say(model,id,"promise")=="You have said that already." and Talk.say(model,id,"door")!="" and Talk.say(model,id,"nonsense")!="" and model.s.hash()==kept,"what was said often enough is refused and costs nothing")
	for move in ["ask","ask"]: check(Talk.say(model,id,move)=="" and job.date_talk.end=="","a question leaves it open")
	check(Talk.say(model,id,"blame")=="" and int(job.date_talk.cornered)==2 and job.date_talk.end=="time","after six turns they have to go: %s" % [job.date_talk])
	check(Talk.say(model,id,"letter")=="This talk is over." and model.ask_later_date(id).contains("accepts a later date"),"the contract way is still there")

func left_open() -> void:
	var model=shop()
	var job: Dictionary=model.s.jobs.back()
	var id: int=int(job.id)
	var kept: int=model.s.hash()
	check(Talk.leave(model,id)!="" and Talk.leave(model,-1)!="" and Talk.say(model,-1,"ask")!="" and model.s.hash()==kept,"there is no talk to leave before the first sentence")
	Talk.say(model,id,"door")
	check(Talk.leave(model,id)=="" and job.date_talk.end=="left" and int(job.date_talk.goodwill)==0 and not model.later_date(id).has("error"),"leaving costs nothing and keeps the contract way")
	# The order is delivered, or its date passes, in the middle of a talk.
	model=shop()
	job=model.s.jobs.back()
	Talk.say(model,int(job.id),"door")
	model.s.minute=int(job.due)
	kept=model.s.hash()
	check(Talk.say(model,int(job.id),"letter").contains("has passed") and model.s.hash()==kept,"after the promised time there is nothing left to agree")

func saves() -> void:
	var model=shop()
	var job: Dictionary=model.s.jobs.back()
	var id: int=int(job.id)
	nervous(model,job)
	Talk.say(model,id,"ask")
	Talk.say(model,id,"door")
	check(Save.check_state(JSON.parse_string(JSON.stringify(model.s))),"a talk can be saved in the middle")
	var loaded=Model.new()
	loaded.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	for each in [model,loaded]: for move in ["ask","letter"]: Talk.say(each,id,move)
	check(JSON.stringify(Save.normalize(JSON.parse_string(JSON.stringify(model.s.jobs[id].date_talk))))==JSON.stringify(Save.normalize(JSON.parse_string(JSON.stringify(loaded.s.jobs[id].date_talk)))) and model.s.jobs[id].date_talk.steps.size()>2,"after loading, the same words meet the same answers")
	check(Save.check_state(JSON.parse_string(JSON.stringify(model.s))),"and a finished talk is saved as well")
	for change in [["end","won"],["cornered",5],["goodwill",2],["steps",[]],["steps",[{"say":"sing","heard":0,"mood":1}]],["steps",[{"say":"ask","heard":3,"mood":1}]],["due",-1],["more",1]]:
		var broken: Dictionary=model.s.duplicate(true)
		broken.jobs[id].date_talk[change[0]]=change[1]
		check(not Talk.valid_state(broken),"a changed file is refused: %s" % [change])
	var older: Dictionary=model.s.duplicate(true)
	older.jobs[id].erase("date_talk")
	check(Talk.valid_state(older),"a save from before the talks loads")

func elsewhere() -> void:
	for mark in ["market_firm","authored_day"]:
		var model=shop()
		var job: Dictionary=model.s.jobs.back()
		model.s.business[mark]=true
		check(not Talk.possible(model,job) and Talk.say(model,int(job.id),"ask")=="This talk is over." and not job.has("date_talk"),"%s: only the contract way" % mark)

func wording() -> void:
	for texts in [TalkPage.SAY,TalkPage.SIGNS,TalkPage.FEARS,TalkPage.THEIR_WORDS]: for key in texts: check(L.has_spanish(texts[key]),"Spanish for: "+texts[key])
	for mood in TalkPage.MOODS: check(L.has_spanish(mood),"Spanish for: "+mood)
	check(TalkPage.MOODS.size()==Talk.BREAKS+1 and TalkPage.FEARS.size()==Talk.FEARS.size() and TalkPage.THEIR_WORDS.size()==Talk.ANSWERS.size(),"every step, fear and offer has words")
	for line in ["Cedar Works agrees after a talk: order 05 is now due at 12:40.","Cedar Works agrees after a talk: order 05 is now due at 12:40, for $62 less.","Cedar Works breaks off the talk about order 05. The date stays."]:
		check(L.untranslated_parts(line).is_empty(),"the log has Spanish: "+line)

func named(game, name: String) -> Button:
	return game.report_links.get_node_or_null(name)

func page_deal(game) -> void:
	var model=game.model
	var job: Dictionary=late_order(model)
	var id: int=int(job.id)
	nervous(model,job)
	game.finance_surface.show_daily()
	await settle()
	check(links(game).has("Order %02d: talk about the date first" % (id+1)),"Daily management offers the talk: %s" % [links(game)])
	game.report_dialogs.inspect_order(id)
	await settle()
	var kept: int=model.s.hash()
	check(await keyboard_link(game,"Order %02d: talk about the date first" % (id+1)) and header(game)=="A TALK ABOUT A DATE","the order opens the talk by keyboard: "+header(game))
	check(model.s.hash()==kept and page(game).contains(Talk.contact(job)) and page(game).contains("3 in 4 signs") and page(game).contains("careful"),"looking changes nothing and says how sure the signs are: "+page(game))
	check(await click(game,named(game,"Say_ask")) and job.date_talk.steps.size()==1 and page(game).contains("Perhaps they fear "),"a question by mouse: "+page(game))
	check(root.gui_get_focus_owner()==named(game,"Say_ask"),"the focus stays on the button")
	check(await click(game,named(game,"Say_door")) and page(game).contains("perhaps around "+model.clock_at(int(job.date_talk.steps[1].heard))),"the time they name is the one of the simulation: "+page(game))
	check(not page(game).contains("WHAT YOU COULD NOT SEE") and not page(game).contains("Their own limit"),"the limit stays hidden while the talk runs")
	check(await click_link(game,"Back") and header(game)=="ORDER TRAVELER","Back leads to the order: "+header(game))
	check(await click_link(game,"Order %02d: go on with the talk about the date" % (id+1)) and page(game).contains("perhaps around "),"and the talk goes on")
	named(game,"Spare_letter").grab_focus()
	await settle(1)
	key(KEY_ENTER)
	await settle()
	var talk: Dictionary=job.date_talk
	check(talk.end=="deal" and page(game).contains("AGREED: %s instead of %s" % [model.clock_at(int(job.due)),model.clock_at(int(talk.due))]),"an offer by keyboard ends it: "+page(game))
	check(page(game).contains("Their own limit was "+model.clock_at(int(talk.due)+Talk.limit(model,job))) and page(game).contains("They feared "+TalkPage.FEARS.blame),"the end says what nobody could see: "+page(game))
	var left: int=Talk.allowance(model,job,"letter",int(talk.cornered))-int(job.due)+int(talk.due)
	check(page(game).contains("exactly at the edge" if left==0 else "The deal was %d minute" % left),"and how near the limit it was: "+page(game))
	check(page(game).contains("Both sides can defend this") and page(game).contains("Goodwill +1"),"and why it is good: "+page(game))
	check(named(game,"Spare_letter")==null and named(game,"Leave")==null,"nothing can be said after the end")
	game.report_dialogs.inspect_order(id)
	await settle()
	check(await click_link(game,"Order %02d: look back at the talk about the date" % (id+1)) and page(game).contains("AGREED: "),"it can be read again later")

func page_broken(game) -> void:
	var model=game.model
	var job: Dictionary=late_order(model)
	nervous(model,job)
	game.report_dialogs.inspect_order(int(job.id))
	await settle()
	await click_link(game,"Order %02d: talk about the date first" % (int(job.id)+1))
	check(await click(game,named(game,"Say_ultimatum")) and page(game).contains("cornered"),"a threat corners them: "+page(game))
	check(await click(game,named(game,"Spare_letter")) and job.date_talk.end=="broken" and page(game).contains("NO DEAL: they broke off."),"the page says that it is over: "+page(game))
	check(page(game).contains("You lose: ") and page(game).contains("They lose: ") and page(game).contains("The corner made it worse for both") and page(game).contains("Goodwill -1"),"and what both lose: "+page(game))

func small_windows(game) -> void:
	var before: int=int(game.shell.settings.get_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES[0]))
	game.shell.settings.set_value("accessibility","locale","es")
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	L.select_locale("es")
	for window in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=window
		await settle(6)
		var job: Dictionary=late_order(game.model)
		nervous(game.model,job)
		Talk.say(game.model,int(job.id),"ask")
		for over in [false,true]:
			if over: for move in ["door","letter"]: Talk.say(game.model,int(job.id),move) # calm first, so that the offer is accepted
			game.finance_surface.date_talks().open(int(job.id))
			await settle(6)
			var area: Rect2=game.report_scroll.get_global_rect().grow(1)
			var shown: Array=game.report_links.get_children().filter(func(node): return node is Button and node.is_visible_in_tree())
			check(shown.size()==(1 if over else 13),"%s: %d buttons" % [window,shown.size()])
			for button in shown:
				root.gui_release_focus() # the page opens at its top with the first button focused, and focusing it again would not scroll
				button.grab_focus()
				await settle()
				var place: Rect2=button.get_global_rect()
				check(button.has_focus() and place.position.y>=area.position.y and place.end.y<=area.end.y and place.position.x>=area.position.x and place.end.x<=area.end.x,"%s: the keys reach %s at %s in %s" % [window,button.text,place,area])
			var words: String=(page(game)+" "+" ".join(links(game))).to_lower()
			check(["they ","offer ","talk","fear","goodwill","limit "].all(func(word): return not words.contains(word)),"%s: the page is in Spanish: %s" % [window,words])
	game.shell.settings.set_value("accessibility","locale","en")
	game.shell.settings.set_value("accessibility","menu_text_size",before)
	game.shell.apply_settings()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	await settle()

extends "res://tests/test_case.gd"
## Epic #1516: what a manager prepares before a shift. Fixture: Business 1 (4 people, one machine per step). The pages are
## driven only by their link buttons, the results by the running simulation.

const Model=preload("res://game/sim/simulation.gd")
const Prep=preload("res://game/sim/shift_preparation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Rules=preload("res://game/sim/operating_rules.gd")
const L=preload("res://game/ui/localization.gd")

var game

func fixture() -> Model:
	var model=Model.new()
	model.start_business(1)
	return model

func play(model, minutes: int=1000) -> void:
	for minute in minutes:
		if model.shift_ended(): return
		model.tick()

## The state as a save holds it and the game loads it.
func saved(model) -> Model:
	var copy=Model.new()
	copy.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.problem(copy.s).is_empty(),"the save is accepted: "+Save.problem(copy.s))
	return copy

func reason(record: Dictionary, kind: String) -> int:
	return record.reasons.find_custom(func(each): return each.kind==kind)

func run() -> void:
	L.install()
	L.select_locale("en")
	failure_named_first()
	stop_signal()
	plan_said_back()
	second_plan()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	failure_page()
	await signal_page()
	repeat_page()
	spare_page()
	if failures.is_empty(): print("PASS: shift preparation %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

# ---------------------------------------------------------------- #1717

func failure_named_first() -> void:
	var model=fixture()
	model.s.stations[1].wear=model.FAILURE_WEAR-10
	var before: String=JSON.stringify(model.s)
	Prep.reasons(model)
	check(JSON.stringify(model.s)==before,"reading the reasons changes nothing")
	check(Prep.choose(model,0).contains("Ask the crew") and JSON.stringify(model.s)==before,"no precaution without a reason")
	Prep.ask(model)
	var record: Dictionary=Prep.today(model,"failures")
	var speakers: Array=record.reasons.map(func(each): return each.who)
	check(record.reasons.size()>=3 and speakers.all(func(at): return speakers.count(at)==1),"several people name one reason each: %s" % [record.reasons])
	var worn: Dictionary=record.reasons[reason(record,"machine")]
	check(int(worn.ref)==1 and worn.sure=="guessed" and 1 in model.s.workers[worn.who].skills,"the worn machine is a guess with a number, named by somebody who runs it")
	check(not model.within_worker_calendar(model.s.workers[worn.who]) and model.within_worker_calendar(model.s.workers[worn.who],Prep.ASK_MINUTES),"the talk takes them off the floor for its minutes")
	before=JSON.stringify(model.s)
	Prep.ask(model)
	check(JSON.stringify(model.s)==before,"the crew is asked once a shift")
	var careless=model.copy_model()
	var cash: float=float(model.s.cash)
	Prep.choose(model,reason(record,"machine"))
	check(record.action=="service" and cash-float(model.s.cash)==model.SERVICE_COST and int(model.s.stations[1].service_left)>0,"the precaution is a real service at its real price: "+str(record))
	before=JSON.stringify(model.s)
	for at in record.reasons.size(): Prep.choose(model,at)
	check(JSON.stringify(model.s)==before,"one precaution a shift")
	check(model.validate_state() and saved(model).validate_state(),"the record is valid, also in a save: "+saved(model).state_problem())
	play(model)
	play(careless)
	var calm: Dictionary=Prep.today(careless,"failures")
	check(record.judged and not record.reasons[reason(record,"machine")].happened,"after the service the machine did not fail")
	check(calm.judged and calm.reasons[reason(calm,"machine")].happened,"without the service it did, and the evening says so")
	check(careless.s.event_history.any(func(event): return event.text.contains("reasons the crew named came true")),"the evening reports the count")
	var late=fixture()
	play(late,Prep.OPENING_MINUTES+1)
	check(Prep.ask(late).contains("The work has started") and not late.s.has(Prep.KEY),"it is too late once the work runs")
	play(late)
	check(Prep.ask(late).contains("Open the next shift first"),"and after the shift")
	# Every kind of reason is judged by what happened, not by what was said.
	var other=fixture()
	Prep.ask(other)
	var named: Dictionary=Prep.today(other,"failures")
	var away: Dictionary=named.reasons[reason(named,"away")]
	check(not Prep.came_true(other,named,away),"nobody is missing yet; a talk is no absence")
	other.s.workers[int(away.ref)].personal_leave=[[20,60]]
	play(other,40)
	check(Prep.came_true(other,named,away),"somebody who is away for twenty minutes is missing")
	var short: int=reason(named,"material")
	if short>=0:
		var stock: Dictionary=named.reasons[short]
		check(Prep.precaution(other,stock).action=="buy","material is bought by the lot")
	for broken in [{"failures":[{}]},{"failures":7},{"other":[]},{"failures":[named.merged({"choice":9},true)]}]:
		var bad=fixture()
		bad.s[Prep.KEY]=broken
		check(not bad.validate_state(),"a damaged record is refused: %s" % [broken.keys()])

# ---------------------------------------------------------------- #1720

func trust(model, at: int) -> int: return int(Talk.state_for(model,at).trust)

## A floor that is sure to deliver too little by noon: Cutting is broken and nobody repairs it.
func stuck() -> Model:
	var model=fixture()
	model.s.stations[0].broken=true
	check(Prep.set_signal(model,"floor","behind",3,2,true).contains("is agreed"),"a signal is agreed")
	play(model,Prep.TURNING_POINT-1)
	return model

func stop_signal() -> void:
	var model=fixture()
	var before: String=JSON.stringify(model.s)
	for bad in [["floor","late",9,0],["rule:0","late",1,0],["floor","mood",1,0],["floor","late",1,17]]: Prep.set_signal(model,bad[0],bad[1],bad[2],bad[3],false)
	model.s.stations[1].broken=true
	Prep.set_signal(model,"floor","broken",0,0,false)
	model.s.stations[1].erase("broken")
	check(JSON.stringify(model.s)==before,"an unknown plan, number, signal or holder, and a signal that has come already, are refused")
	model=stuck()
	var record: Dictionary=Prep.today(model,"signals")
	check(int(record.reached)<0 and not Prep.signal_now(model),"it has not come yet")
	before=JSON.stringify(model.s)
	Prep.set_signal(model,"floor","late",4,0,true)
	check(JSON.stringify(model.s)==before,"an agreed signal cannot be moved")
	model.tick()
	check(int(record.reached)==Prep.TURNING_POINT and Prep.signal_now(model),"it comes at the turning point: %s" % record)
	var stubborn=model.copy_model()
	var slow=model.copy_model()
	var trusted: int=trust(model,0)
	Prep.stop_plan(model)
	check(model.release_paused() and record.state=="kept" and trust(model,0)==trusted+Prep.KEPT_TRUST,"stopping holds the orders back and keeps the word: %s" % record)
	play(stubborn)
	check(Prep.today(stubborn,"signals").state=="broken" and trust(stubborn,0)==trusted+Prep.BROKEN_TRUST,"going on is recorded, and the crew remembers")
	play(slow,Prep.GRACE_MINUTES+5)
	slow.set_wip_cap(2)
	slow.tick()
	check(Prep.today(slow,"signals").state=="late" and trust(slow,0)==trusted,"another plan after twenty minutes is a stop, but a late one")
	for each in [model,stubborn,slow]: check(each.validate_state() and saved(each).validate_state(),"the record is valid, also in a save: "+saved(each).state_problem())
	var held=saved(stuck())
	held.tick()
	check(int(Prep.today(held,"signals").stopped)<0,"a loaded game does not take the same plan for a new one")
	var quiet=fixture()
	Prep.set_signal(quiet,"floor","cash",0,0,false)
	play(quiet)
	check(Prep.today(quiet,"signals").state=="unused","a signal that never came asks nothing")
	var rule=fixture()
	Rules.set_rule(rule,0,4,500)
	check(Prep.plans(rule)==["floor","rule:0"],"an operating rule is a plan too")
	Prep.set_signal(rule,"rule:0","behind",6,1,false)
	play(rule,Prep.TURNING_POINT)
	Prep.stop_plan(rule)
	check(not Rules.rule(rule,0).on and Prep.today(rule,"signals").state=="kept","its stop switches the rule off")

# ---------------------------------------------------------------- #1723

func row(record: Dictionary, who: int, key: String) -> Dictionary:
	for each in record.said: if int(each.who)==who and each.key==key: return each
	return {}

func plan_said_back() -> void:
	var model=fixture()
	var before: String=JSON.stringify(model.s)
	var pair: Array=Prep.speakers(model).slice(0,2)
	for bad in [[0],[0,0],[0,17],[0,1,2]]: Prep.repeat_plan(model,bad)
	Prep.correct(model,"who")
	check(JSON.stringify(model.s)==before,"two different people who are here, and nothing is corrected before they speak")
	Prep.repeat_plan(model,pair)
	var record: Dictionary=Prep.today(model,"repeats")
	check(record.people==pair and pair.all(func(at): return record.said.filter(func(each): return each.who==at).size()==Prep.POINTS.size()),"each says every point of the plan: %s" % record)
	check(pair.all(func(at): return row(record,at,"who").heard=="open" and row(record,at,"stop").heard=="open"),"what the plan leaves open is a gap in the plan, not in the person")
	check(int(row(record,pair[0],"limit").value)==int(model.s.cap),"the plan is what the floor will do")
	check(pair.all(func(at): return not model.within_worker_calendar(model.s.workers[at]) and model.within_worker_calendar(model.s.workers[at],Prep.REPEAT_MINUTES)),"it costs each of them three minutes")
	check(Prep.correct(model,"stop").contains("no stop signal yet"),"a signal that does not exist cannot be told")
	var plain=model.copy_model()
	check(Prep.correct(model,"who").contains("Corrected"),"one point is put right")
	var step: int=int(row(record,pair[0],"who").step)
	check(row(record,pair[0],"who").heard=="mended" and model.preferred_worker(step)>=0 and int(Talk.state_for(model,pair[0]).clarity)>int(Talk.state_for(plain,pair[0]).clarity),"the plan is settled and the task is clearer")
	before=JSON.stringify(model.s)
	Prep.correct(model,"limit")
	Prep.correct(model,"stop")
	Prep.repeat_plan(model,pair)
	check(JSON.stringify(model.s)==before and "stop" in Prep.gaps(record),"one point only; the other gaps stay")
	check(model.validate_state() and saved(model).validate_state(),"the record is valid, also in a save: "+saved(model).state_problem())
	# Who has a clear task hears the plan as it is more often: over many shifts, not by a promise.
	var wrong=func(clarity: int) -> int:
		var count: int=0
		for shift in range(1,41):
			var each=fixture()
			each.s.business.shift=shift
			for at in pair: Talk.trust_map(each)[str(at)]=Talk.state_for(each,at).merged({"clarity":clarity},true)
			Prep.repeat_plan(each,pair)
			count+=Prep.today(each,"repeats").said.filter(func(said): return said.heard=="wrong").size()
		return count
	check(wrong.call(0)>2*wrong.call(60) and wrong.call(60)>0,"a clear task is misheard less often: %d against %d" % [wrong.call(0),wrong.call(60)])
	# A stop signal told to these two is the point they missed.
	var agreed=fixture()
	Prep.set_signal(agreed,"floor","late",2,pair[0],false)
	Prep.repeat_plan(agreed,pair)
	var second: Dictionary=Prep.today(agreed,"repeats")
	check(row(second,pair[0],"stop").heard=="right" and row(second,pair[1],"stop").heard=="open","the holder knows the signal, the other does not")
	Prep.correct(agreed,"stop")
	check(pair[1] in Prep.today(agreed,"signals").told,"now both have heard it")

# ---------------------------------------------------------------- #1726

func point(model, kind: String, step: int=-1) -> Dictionary:
	for each in Prep.weak_points(model): if each.kind==kind and (step<0 or int(each.step)==step): return each
	return {}

func prepare(model, row: Dictionary) -> String: return Prep.prepare_spare(model,row.kind,int(row.ref),int(row.step))

func next_shift(model) -> void:
	play(model)
	set_cash(model,20000)
	model.next_business_shift()

func second_plan() -> void:
	var model=fixture()
	var points: Array=Prep.weak_points(model)
	check(int(points[0].others)==0 and range(1,points.size()).all(func(at): return int(points[at-1].others)<=int(points[at].others)),"what has no other way comes first: %s" % [points])
	check(points.any(func(each): return each.kind=="machine" and int(each.stops)==8),"it says how many orders would stop")
	var before: String=JSON.stringify(model.s)
	Prep.prepare_spare(model,"machine",99,0)
	Prep.end_spare(model)
	check(JSON.stringify(model.s)==before,"a point that is not on the list is refused")
	# The machine: the repair starts by itself. The same floor without the second plan waits for the manager.
	model.s.supply.spares=0
	var bare=model.copy_model()
	var cash: float=float(model.s.cash)
	check(prepare(model,point(model,"machine",0)).contains("is ready"),"the second plan is prepared")
	check(cash-float(model.s.cash)==Prep.FEES.machine+model.SPARE_COST and int(model.s.supply.spare_due)>0,"its price is the fee and the part that was missing")
	before=JSON.stringify(model.s)
	prepare(model,point(model,"machine",1))
	check(JSON.stringify(model.s)==before,"one second plan at a time")
	play(model,60)
	play(bare,60)
	for each in [model,bare]:
		each.s.stations[0].broken=true
		play(each,40)
	check(not model.s.stations[0].broken and bare.s.stations[0].broken,"with the plan the machine is back, without it nobody came")
	check(int(Prep.spare(model).days[0].used)==61,"the day shows when it was needed: %s" % [Prep.spare(model).days])
	next_shift(model)
	cash=float(model.s.cash)
	model.tick()
	next_shift(model)
	model.tick()
	var days: Array=Prep.spare(model).days
	check(days.size()==3 and int(days[1].shift)==2 and int(days[1].used)<0 and int(days[1].cost)==Prep.FEES.machine,"the next shift is paid too, although it was not needed: %s" % [days])
	check(model.validate_state() and saved(model).validate_state(),"the record is valid, also in a save: "+saved(model).state_problem())
	Prep.end_spare(model)
	next_shift(model)
	model.tick()
	check(Prep.spare(model).days.size()==3,"an ended plan costs nothing more")
	# The person: a stand-in runs the step while they are away, and leaves with the shift.
	var crew=fixture()
	for at in crew.s.workers.size(): if at!=3: crew.s.workers[at].skills.erase(2)
	if 2 not in crew.s.workers[3].skills: crew.s.workers[3].skills.append(2)
	var only: Dictionary=point(crew,"person",2)
	check(int(only.ref)==3 and int(only.others)==0,"only one person can inspect: %s" % only)
	prepare(crew,only)
	crew.s.workers[3].personal_leave=[[30,220]]
	play(crew,29)
	check(crew.s.workers.size()==4,"nobody comes while the person is here")
	play(crew,2)
	check(crew.s.workers.size()==5 and crew.s.workers[4].skills==[2] and crew.within_worker_calendar(crew.s.workers[4]),"the stand-in comes when they are gone")
	play(crew)
	check(int(crew.s.workers[4].worked)>0 and crew.validate_state(),"and does the work: %d minutes %s" % [int(crew.s.workers[4].worked),crew.state_problem()])
	set_cash(crew,20000)
	crew.next_business_shift()
	check(crew.s.workers[4].has("departed"),"the stand-in leaves with the shift")
	# The material: the quickest supplier, once an order waits.
	var dry=fixture()
	var stock: Dictionary=point(dry,"material")
	prepare(dry,stock)
	check(dry.s.supply.incoming.is_empty(),"nothing is bought while there is stock")
	set_stock(dry,int(stock.ref),0)
	play(dry,2)
	check(dry.s.supply.incoming.size()==1 and dry.s.supply.incoming[0].supplier=="Express" and int(Prep.spare(dry).days[0].used)>=0,"one lot from the quickest supplier: %s" % [dry.s.supply.incoming])
	var poor=fixture()
	prepare(poor,point(poor,"machine",0))
	play(poor)
	poor.next_business_shift()
	set_cash(poor,5)
	poor.tick()
	check(not Prep.spare(poor).on and Prep.spare(poor).days.size()==1,"without cash the plan ends and says so")

# ---------------------------------------------------------------- the pages

func links() -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion())

func offered(part: String) -> bool: return links().any(func(button): return button.text.contains(part))

func press(part: String) -> void:
	for button in links():
		if button.text.contains(part) and not button.disabled:
			check(button.focus_mode==Control.FOCUS_ALL,"'%s' can be reached with the keyboard" % button.text)
			button.pressed.emit()
			return
	check(false,"link '%s' is offered; have %s" % [part,str(links().map(func(button): return button.text))])

func page() -> String: return game.report_text.text

func install(model) -> void:
	game.model=model
	game.ghost=model.copy_model()
	game.refresh()

func failure_page() -> void:
	var model=fixture()
	model.s.stations[1].wear=model.FAILURE_WEAR-10
	install(model)
	game.people_surface.open_desk()
	press("Before the shift")
	check(page().contains("BEFORE THE SHIFT"),"the People desk leads to the page")
	press("Imagine that the shift has failed")
	press("Ask the crew for reasons")
	check(page().contains("broke down") and page().contains("[guessed]"),"each reason stands with how sure it is: "+page())
	press("Service Assembly now")
	check(page().contains("[x]") and not offered("Service Assembly now") and not offered("Ask the crew"),"one precaution, then the choice is closed: "+page())
	press("Back to before the shift")
	check(page().contains("One precaution is taken, against a machine that breaks down."),"the overview names it: "+page())
	play(model)
	play(game.ghost) # the evening report waits for both
	game.preparation_page.show_failure()
	check(page().contains("did not happen") and page().contains("first how it went"),"in the evening each reason has its answer: "+page())
	game.report_dialogs.show_report()
	check(page().contains("PREPARED BEFORE THE SHIFT"),"the shift report repeats it: "+page())
	L.select_locale("es")
	game.preparation_page.show_failure()
	check(page().contains("no ocurrió") and offered("Volver a la preparación del turno"),"the page is in Spanish: "+page())
	L.select_locale("en")

func signal_page() -> void:
	var model=fixture()
	model.s.stations[0].broken=true
	install(model)
	game.preparation_page.open()
	press("Agree a signal to stop")
	press("Another signal")
	press("Another signal")
	check(page().contains("fewer than 1 order(s) are delivered by 09:50"),"the turning point stands as a time on the clock: "+page())
	press("Another holder")
	press("Tell the whole crew")
	press("Agree this signal")
	check(page().contains("You will be reminded") and not offered("Another"),"the agreed signal is closed: "+page())
	game.report_panel.hide()
	play(model,Prep.TURNING_POINT-1)
	game.running=true
	for frame in 200:
		if not game.running: break
		game._process(0.1)
	await process_frame
	check(not game.running and int(model.s.minute)==Prep.TURNING_POINT and game.report_panel.visible and page().contains("This is the signal we agreed"),"the clock stops in that minute and the holder says so: %d %s" % [int(model.s.minute),page()])
	check(not page().contains("$"),"what the plan has cost is not part of the question")
	press("Stop the plan now")
	check(page().contains("You kept your word.") and model.release_paused(),"the answer stands on the page: "+page())
	L.select_locale("es")
	game.preparation_page.show_signal()
	check(page().contains("Cumpliste tu palabra.") and page().contains("Lo oyeron"),"the page is in Spanish: "+page())
	L.select_locale("en")

func repeat_page() -> void:
	var model=fixture()
	install(model)
	game.preparation_page.open()
	press("Hear the plan said back")
	press("Somebody else instead of")
	press("Let them say the plan")
	check(page().contains("[not in the plan] Nobody told me who runs") and offered("The plan has no stop signal yet: agree one"),"the gaps stand beside the plan: "+page())
	press("Settle who runs which step")
	check(page().contains("[put right] I run") and page().contains("You put one point right: who runs which step.") and not offered("Say again"),"one point is put right: "+page())
	press("Back to before the shift")
	check(page().contains("said the plan back."),"the overview keeps it: "+page())
	L.select_locale("es")
	game.preparation_page.show_repeat()
	check(page().contains("[corregido] Yo hago") and page().contains("Corregiste un punto"),"the page is in Spanish: "+page())
	L.select_locale("en")

func spare_page() -> void:
	var model=fixture()
	install(model)
	game.preparation_page.open()
	press("Prepare a second plan")
	check(page().contains("THE WEAKEST POINT FIRST") and page().contains("has no second machine. Without it 8 orders stop."),"the page helps to find it: "+page())
	press("Prepare a second way for Cutting")
	check(page().contains("Ready for Cutting, for $30 a shift.") and not offered("Prepare a second way"),"one is ready: "+page())
	play(model)
	game.preparation_page.show_spare()
	check(page().contains("Not needed: shift 1. That cost $30."),"the day without need is shown with its price: "+page())
	game.preparation_page.open()
	check(page().contains("The second plan for Cutting was not needed. It cost $30 all the same."),"and in the evening: "+page())
	L.select_locale("es")
	game.preparation_page.show_spare()
	check(page().contains("No hizo falta: turno 1."),"the page is in Spanish: "+page())
	L.select_locale("en")
	game.preparation_page.show_spare()
	press("End the second plan")
	check(not Prep.spare(model).on,"it can be ended")

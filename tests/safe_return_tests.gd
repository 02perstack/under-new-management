extends "res://tests/safety_management_tests.gd"
## #1728 (ACC-6704, ACC-6705): when it is safe to go back to work: named checks for each machine, somebody with the authority to
## say yes, a customer who rings, and what one missed check can do. Also nobody with authority at work, no open order, saving
## halfway, a machine sold meanwhile, a second press, Spanish and a phone.
const Minute=preload("res://game/sim/first_minute.gd")
const Back=preload("res://game/sim/safe_return.gd")
const Sites=preload("res://game/sim/site_market.gd")
const Series=preload("res://game/sim/drill_series.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	both(Back.texts(),"return")
	checks_and_yes()
	pressure()
	one_missed()
	not_allowed_yet()
	authority()
	saves()
	await screen()
	if failures.is_empty(): print("PASS: when it is safe to return (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

func both(value, where: String) -> void:
	if value is Dictionary and value.has("en"):
		for language in ["en","es"]: check(value.get(language) is String and not value[language].strip_edges().is_empty(),"%s is written in %s" % [where,language])
	elif value is Dictionary: for key in value: both(value[key],where+"/"+str(key))
	elif value is Array: for one in value: both(one,where)

func business():
	var m=Model.new()
	m.start_business(1)
	m.s.business.lead=0
	return m

func drill(m) -> Dictionary:
	Back.start(m)
	return m.s[Minute.KEY].back

func all_checks(m, except: Array=[]) -> void:
	var run: Dictionary=m.s[Minute.KEY].back
	for id in Back.checks(run):
		if id in except: continue
		Back.check(m,id)
		if Back.faulty(run,id): Back.mend(m,id)

func checks_and_yes() -> void:
	var m=business()
	for turn in 20: m.tick()
	var untouched: String=JSON.stringify([m.s.cash,m.s.minute,m.s.jobs,m.s.workers,m.s.stations])
	var run: Dictionary=drill(m)
	check(run.machines.size()==mini(3,m.s.stations.size()) and Back.checks(run).size()==3+4*run.machines.size(),"each machine has its own four checks, the building three")
	check(Back.checks(run).filter(func(id): return Back.faulty(run,id)).size()==1+run.machines.size(),"one thing is wrong in the building and at each machine")
	for id in Back.OUTSIDE:
		Back.check(m,id)
		Back.mend(m,id)
	var spent: int=Back.minutes(run)
	var wrong: String="0:"+run.machines[0].fault
	check(Back.mend(m,wrong).contains("nothing to put right"),"nobody mends what nobody has found")
	check(Back.check(m,wrong).contains("not in order") and not Back.done(run,wrong) and Back.check(m,wrong).contains("is done"),"a check that finds something is still open")
	check(Back.mend(m,wrong).contains("Put right") and Back.done(run,wrong) and Back.minutes(run)==spent+4,"until it is put right, and both take time")
	check(Back.check(m,"9:guard").contains("is done") and Back.check(m,"nothing").contains("is done"),"an unknown check changes nothing")
	all_checks(m)
	check(Back.open_checks(run,0).is_empty() and Back.ask(m,0).contains("may decide"),"a person decides, by name")
	for index in run.machines.size(): check(Back.start_machine(m,index)=="The machine runs.","started with every check")
	var found: Dictionary=Back.result(run)
	check(run.closed and found.missed.is_empty() and found.unasked==0 and found.next=="good" and found.minutes==found.whole,"the last start ends the drill: %s" % str(found))
	check(JSON.stringify([m.s.cash,m.s.minute,m.s.jobs,m.s.workers,m.s.stations])==untouched,"the drill moves nothing")
	check(m.s[Minute.KEY].rows.back().part=="restart" and Model.valid_systems(m.s) and Back.start_machine(m,0)=="No drill is running.","one row is kept")
	run=drill(m)
	all_checks(m)
	Back.start_machine(m,0)
	Back.finish(m)
	check(Back.result(run).next=="yes" and Back.result(run).unasked==1,"checks without a yes are named")
	run=drill(m)
	Back.finish(m)
	check(Back.result(run).next=="off" and Back.result(run).missed.is_empty(),"leaving machines off is allowed")

func pressure() -> void:
	var m=business()
	var run: Dictionary=drill(m)
	check(run.order.name!="" and m.s.jobs.any(func(job): return job.name==run.order.name and int(job.due)==run.order.due),"the customer waits for a real open order")
	check(Back.ringing(run) and Back.reply(m,"shout").contains("silent") and Back.reply(m,"honest").contains("answered") and not Back.ringing(run),"the telephone rings at once, and is silent after an answer")
	check(Back.reply(m,"honest").contains("silent"),"nobody answers a silent telephone")
	for id in Back.PLACE:
		Back.check(m,id)
		Back.mend(m,id)
	check(Back.ringing(run),"it rings again")
	Back.reply(m,"atonce")
	for id in Back.of_machine(0): Back.check(m,id)
	check(Back.ringing(run),"and a third time")
	Back.reply(m,"honest")
	all_checks(m)
	check(not Back.ringing(run),"then no more")
	Back.ask(m,0)
	for index in run.machines.size(): Back.start_machine(m,index)
	check(Back.result(run).hurried and Back.result(run).next=="promise","a promise to start at once is named afterwards")
	var open: Array=m.s.jobs.filter(func(job): return job.status not in ["Delivered","Consumed"] and not job.has("component_for") and int(job.due)>=0)
	open.sort_custom(func(a,b): return int(a.due)<int(b.due))
	check(open.size()>2 and int(open[0].due)<int(open[1].due) and int(open[1].due)<int(open[2].due),"three orders with a date each")
	for gone in ["In transit","Ready to dispatch","Consumed"]:
		open[0].status=gone
		check(drill(m).order.due==int(open[1].due),"nobody rings about an order that is made: "+gone)
	Sites.ensure(m)
	open[1].site="canal"
	check(drill(m).order.due==int(open[2].due),"nor about one of the other site")
	for job in m.s.jobs: job.status="Delivered"
	check(drill(m).order.name=="" and Back.valid_state(m.s),"without an open order somebody still rings")

func one_missed() -> void:
	var m=business()
	var run: Dictionary=drill(m)
	var wrong: String="0:"+run.machines[0].fault
	all_checks(m,[wrong])
	Back.ask(m,0)
	check(Back.open_checks(run,0)==[wrong] and Back.start_machine(m,0).contains("open check"),"one check is left out")
	check(not run.started[0].yes and Back.result(run).hurt==[wrong],"nobody said yes to that, and the page can show what it did")
	Back.finish(m)
	check(Back.result(run).next=="missed","and what to practise")
	run=drill(m)
	var fine: String=Back.of_machine(0).filter(func(id): return not Back.faulty(run,id))[0]
	all_checks(m,[fine])
	Back.start_machine(m,0)
	Back.finish(m)
	check(Back.result(run).hurt.is_empty() and Back.result(run).next=="luck","where nothing was wrong it was luck")

## A drill where `fault` is what is wrong in the building.
func with_fault(m, fault: String) -> Dictionary:
	var run: Dictionary=drill(m)
	run.fault=fault
	return run

## Everybody waits outside: no check, repair or start inside comes before the count and the word of the fire service.
func not_allowed_yet() -> void:
	var m=business()
	for fault in Back.PLACE:
		var run: Dictionary=with_fault(m,fault)
		for id in Back.checks(run).slice(2)+Back.OUTSIDE:
			Back.check(m,id)
			Back.mend(m,id)
		Back.ask(m,0)
		for index in run.machines.size(): Back.start_machine(m,index)
		check(Back.result(run).missed.is_empty() and Back.result(run).early==Back.OUTSIDE and Back.result(run).next=="clear","every check, but the permission last, is not good")
		check(not Series.good(m.s[Minute.KEY].rows.back()) and Model.valid_systems(m.s),"and no drill that holds")
		run=with_fault(m,fault)
		all_checks(m)
		Back.ask(m,0)
		for index in run.machines.size(): Back.start_machine(m,index)
		check(Back.result(run).early.is_empty() and Back.result(run).next=="good","the permission first is good")
	var waiting: Dictionary=with_fault(m,"clear")
	Back.check(m,"count")
	Back.check(m,"clear")
	check(Back.early(waiting).is_empty(),"asking goes nowhere")
	Back.check(m,"0:people")
	Back.mend(m,"clear")
	check(Back.early(waiting)==["clear"],"going in while the fire service still looks round is remembered after they allow it")
	var old: Dictionary=with_fault(m,"cause")
	old.erase("early")
	old.checked=["cause","count","clear"]
	check(Back.valid_state(m.s) and Back.early(old)==Back.OUTSIDE,"a drill from an older save is read by the order of its checks")
	old.checked=["count","clear","cause"]
	check(Back.early(old).is_empty(),"in both directions")
	for broken in [["cause"],["clear","clear"],1]:
		old.early=broken
		check(not Back.valid_state(m.s),"refused: %s" % str(broken))
	var t: Dictionary=Back.texts().checks
	check(t.count.mend.en.contains("fire service") and not t.count.mend.en.begins_with("find") and t.cause.mend.en.contains("qualified"),"the crew does not search and not everybody repairs")

func authority() -> void:
	var m=business()
	m.s.business.lead=1
	var run: Dictionary=drill(m)
	check(Back.ask(m,0).contains("may not decide") and run.yes=="" and Back.minutes(run)==1,"who has no authority cannot say yes, and asking took a minute")
	check(Back.ask_owner(m).contains("Ask them"),"the owner is not called while somebody here may decide")
	m.s.workers[1].personal_leave=[[0,600]]
	check(Back.ask(m,1).contains("at work now") and Back.ask_owner(m).contains("owner says yes") and Back.ask_owner(m).contains("already"),"with that person on leave the owner decides")
	check(Back.result(run).whole==Back.CHECK*Back.checks(run).size()+Back.REPAIR*(1+run.machines.size())+Back.OWNER,"the time for everything has the call to the owner in it")
	check(run.owner and Back.minutes(run)==6 and Back.ask(m,0).contains("already"),"once")
	for worker in m.s.workers: worker.departed=0
	Back.finish(m)
	check(Back.start(m).contains("Nobody from the crew"),"no drill with nobody")

func saves() -> void:
	var m=business()
	check(Back.valid_state(m.s),"an older save has no such drill")
	var run: Dictionary=drill(m)
	Back.check(m,"0:"+run.machines[0].fault)
	Back.reply(m,"honest")
	Back.start_machine(m,1)
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(m.s))
	check(Model.valid_systems(copy.s) and Back.start_machine(copy,1).contains("already") and Back.mend(copy,"0:"+run.machines[0].fault).contains("Put right"),"a save in the middle goes on where it stood")
	m.s.stations.clear()
	check(Back.valid_state(m.s) and Back.check(m,"cause").contains("Checked"),"machines that are sold meanwhile do not break the drill")
	for broken in [["fault","x"],["machines",[]],["checked",["0:guard","0:guard"]],["checked",["7:guard"]],["mended",["cause","count","clear"]],["replies",["shout"]],["yes",1],["order",{}],["asked",-1],["started",[{"machine":0,"open":["cause"],"yes":true}]],["started",[{"machine":0,"open":["1:guard"],"yes":false}]]]:
		var bad: Dictionary=JSON.parse_string(JSON.stringify(copy.s))
		bad[Minute.KEY].back[broken[0]]=broken[1]
		check(not Model.valid_systems(bad),"refused: %s %s" % broken)

func named(what: String) -> Button:
	return game.report_links.get_node_or_null(what)

func screen() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var m=business()
	m.s.business.lead=1
	game.model=m
	game.ghost=m.copy_model()
	game.refresh()
	open_tab("Emergency drills")
	press("Decide when it is safe to return")
	check(page().contains("This is a drill") and page().contains("Draft, not reviewed") and page().contains("1910.147") and page().contains("not a complete list"),"the page says what it is and is not: "+page())
	named("StartReturn").pressed.emit()
	await process_frame
	check(page().contains("THE TELEPHONE RINGS") and page().contains("promised for"),"the customer rings about an order: "+page())
	var run: Dictionary=m.s[Minute.KEY].back
	var wrong: String="Check_0_"+run.machines[0].fault
	named("Check_"+str(run.fault)).pressed.emit()
	await process_frame
	await process_frame
	check(page().contains("NOT IN ORDER") and named("Mend_"+str(run.fault)).text.begins_with("Put right"),"what a check finds stands on the page, and can be put right")
	check(root.gui_get_focus_owner()==game.report_text,"a second Enter does not repair what nobody has read about")
	named("AskYes").pressed.emit()
	check(game.status.text.contains("may not decide"),"the first person may not decide: "+game.status.text)
	press("Person:")
	named("AskYes").pressed.emit()
	check(run.yes==str(m.s.workers[1].name) and page().contains(run.yes+", to each machine"),"the next one may")
	check(named("Start_0").text.contains("checks open"),"the button says what is open")
	named("Start_0").pressed.emit()
	check(page().contains("Not checked:") and page().contains("Nobody knew that at the start"),"the start shows each missed check at once: "+page())
	check(named(wrong)==null and page().contains(Back.texts().checks[run.machines[0].fault].harm.en),"and the harm of the one that mattered")
	press("Emergency drills")
	press("Decide when it is safe to return")
	check(page().contains(": running"),"the drill waits for the player")
	named("LeaveOff").pressed.emit()
	check(page().contains("PRACTISE NEXT") and page().contains("stayed off") and page().contains("One check takes a minute") and not page().contains("Each answer to the customer"),"the end: "+page())
	for banned in ["blood","dead","death","kill","scream"]: check(not page().to_lower().contains(banned),"nothing frightens for show: "+banned)
	named("StartReturn").pressed.emit()
	named("Reply_honest").pressed.emit()
	named("Check_0_guard").pressed.emit()
	check(page().contains("SOMEBODY WENT IN TOO EARLY") and page().contains("declared safe yet"),"a check inside before the permission shows its harm at once: "+page())
	named("LeaveOff").pressed.emit()
	check(page().contains("SOMEBODY WENT IN TOO EARLY") and page().contains("Nobody goes in, not even for a check") and page().contains("Each answer to the customer takes 1 minute"),"and at the end")
	root.size=Vector2i(844,390)
	named("StartReturn").pressed.emit()
	for frame in 4: await process_frame
	check(links().all(func(button): return button.size.x<=game.report_scroll.size.x+1.0),"on a phone every button fits")
	L.select_locale("es")
	game.operations_desk.safety_management.open_drills()
	press("Decidir cuándo es seguro volver")
	named("AskYes").pressed.emit()
	check(game.status.text.contains("no puede decidir") or game.status.text.contains("puede decidir"),"the answer in Spanish: "+game.status.text)
	named("Start_0").pressed.emit()
	named("LeaveOff").pressed.emit()
	for leftover in ["Not checked","The machine","stayed","checks","minutes together"]: check(not page().contains(leftover),"no English left: "+leftover)
	check(page().contains("LA VUELTA"),"in Spanish: "+page())
	L.select_locale("en")
	root.size=Vector2i(1440,900)

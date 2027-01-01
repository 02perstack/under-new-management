extends "res://tests/test_case.gd"
## ACC-6316 (#1578): a shift is gone through once more, stop by stop. Each stop holds what was decided and what the floor showed just
## before; nothing later is in it. The learner marks missed clues, and the marks stay in the private journal.
const Model=preload("res://game/sim/simulation.gd")
const Film=preload("res://game/sim/decision_film.gd")
const Log=preload("res://game/sim/decision_log.gd")
const Ui=preload("res://game/ui/decision_film_ui.gd")
const Rules=preload("res://game/sim/own_rules.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle() -> void:
	for frame in 3: await process_frame

func link(node_name: String) -> Button:
	for b in game.report_links.get_children(): if b is Button and b.name==node_name and not b.is_queued_for_deletion(): return b
	return null

func reason() -> LineEdit:
	return game.report_links.get_children().filter(func(b): return b.name=="Reason" and not b.is_queued_for_deletion())[0]

func clue_links() -> Array:
	return game.report_links.get_children().filter(func(b): return b is Button and str(b.name).begins_with("Clue_") and not b.is_queued_for_deletion())

## Lets the real clock of the game run to a minute.
func run_to(minute: int) -> void:
	for frame in 2000:
		if int(game.model.s.minute)>=minute: break
		game.accumulator=game.SECONDS_PER_TICK
		game.running=true
		await process_frame
	game.running=false
	check(int(game.model.s.minute)==minute,"the clock stands at minute %d: %d" % [minute,int(game.model.s.minute)])

func run() -> void:
	L.install()
	L.select_locale("en")
	DirAccess.remove_absolute(Journal.PATH)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.enter_session()
	await record()
	await screen()
	await saved()
	await replayed()
	limits()
	DirAccess.remove_absolute(Journal.PATH)
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d decision film checks: each decision stops the replay with what could be seen then." % checks)
	quit(0 if failures.is_empty() else 1)

func record() -> void:
	game.launch_business(0,true)
	await settle()
	check(game.decision_film.stops.is_empty(),"opening a factory is no decision: "+str(game.decision_film.stops))
	await run_to(20)
	check(game.decision_film.stops.is_empty(),"what the floor does by itself is no decision: "+str(game.decision_film.stops))
	var cash: int=int(game.model.s.cash)
	var cap: int=int(game.model.s.cap)
	game.report_action(func(): return game.model.buy_material(0))
	check(int(game.model.s.cash)<cash,"the purchase costs money")
	game.model.set_wip_cap(cap-1)
	game.refresh()
	game.model.set_wip_cap(cap-2)
	game.refresh()
	var stops: Array=game.decision_film.stops
	check(stops.size()==1 and stops[0].minute==20,"decisions of one minute are one stop: "+str(stops))
	check(stops[0].seen.cash==cash and stops[0].seen.cap==cap,"the stop shows the floor before the decision")
	check(stops[0].did.size()==2 and stops[0].did[1]==["cap",cap-2],"with what was decided, a limit changed twice only once: "+str(stops[0].did))
	var early: String=JSON.stringify(stops[0].seen)
	await run_to(45)
	# A decision without a refresh is kept before the clock moves on.
	game.model.set_dispatch_policy("High value")
	await run_to(60)
	check(stops.size()==2 and stops[1].did==[["policy","High value"]] and stops[1].minute==45,"a changed queue rule is the second stop: "+str(stops))
	check(JSON.stringify(stops[0].seen)==early,"nothing that came later gets into a stop")
	check(int(stops[1].seen.due.due)>0 and stops[1].seen.active<=stops[1].seen.open,"the next promise and the load stand in it")

func screen() -> void:
	game.show_report()
	await settle()
	var open: Array=game.report_links.get_children().filter(func(b): return b is Button and b.text=="Stop at each of my decisions (2)")
	check(open.size()==1,"the shift report offers it")
	if open.is_empty(): return
	open[0].pressed.emit()
	await settle()
	var page: String=game.report_text.text
	check(page.contains("Decision 1 of 2, at 08:20") and page.contains("Work limit: ") and page.contains("What came later is not in it") and not page.contains("Below") and not page.contains("08:45"),"the replay stops at the first decision: "+page)
	var clues: Array=clue_links()
	check(clues.size()==Film.clues(game.decision_film.stops[0]).size() and clues.size()>=3,"each thing that could be seen can be marked")
	var cash: Button=clues[-1]
	check(cash.text=="Cash: "+L.money(int(game.decision_film.stops[0].seen.cash)),"the cash of that moment: "+cash.text)
	cash.grab_focus()
	check(cash.has_focus(),"the keys reach a clue")
	cash.button_pressed=true
	check(cash.text.begins_with("I missed: Cash") and Log.find(game.run_started,game.decision_film.stops[0]).missed.size()==1,"a marked clue is kept in the journal")
	link("NextStop").pressed.emit()
	await settle()
	check(game.report_text.text.contains("Decision 2 of 2, at 08:45") and game.report_text.text.contains("Queue rule: ") and not clue_links().any(func(b): return b.button_pressed),"the replay stops at the second")
	link("StopBefore").pressed.emit()
	await settle()
	check(clue_links()[-1].button_pressed,"the mark is there when the learner comes back")
	clue_links()[-1].button_pressed=false
	check(Log.rows().is_empty(),"a mark can be taken away")
	clue_links()[-1].button_pressed=true
	Ui.show(game,2)
	await settle()
	check(game.report_text.text.contains("Clues you missed: Cash: ") and game.report_text.text.contains("No clue marked") and link("Stop1")!=null,"the end lists all decisions with the marks")
	L.select_locale("es")
	Ui.show(game,0)
	await settle()
	check(game.report_text.text.contains("Decisión 1 de 2, a las 08:20") and clue_links()[-1].text.begins_with("No vi: Dinero"),"in Spanish too: "+game.report_text.text+clue_links()[-1].text)
	L.select_locale("en")
	game.inspector_history.back(game)
	await settle()
	check(game.report_links.get_children().any(func(b): return b is Button and b.text=="Stop at each of my decisions (2)"),"Back returns to the shift report")

func decide(text: String) -> void:
	game.model.log_event(text)
	game.refresh()

## Decision A, then the save from before it is opened again and decision B falls in the same minute: two decisions, each with its own words.
func replayed() -> void:
	DirAccess.remove_absolute(Journal.PATH)
	game.launch_business(0,true)
	await settle()
	await run_to(20)
	var before: String=JSON.stringify(game.snapshot_envelope("",{}))
	decide("Bought steel.")
	Ui.show(game,0)
	await settle()
	reason().text="reason A"
	clue_links()[-1].button_pressed=true
	# Left without Save my reason: by the next page, by Back and by the floor.
	link("NextStop").pressed.emit()
	await settle()
	check(Log.rows().size()==1 and Log.rows()[0].get("reason","")=="reason A","a reason that was typed is kept when the page is left: "+str(Log.rows()))
	check(Rules.write("clue/Cash","I look at the cash.")=="","a rule")
	var stop_a: Dictionary=game.decision_film.stops[0]
	Rules.answer("clue/Cash",game.run_started,stop_a,true)
	var run_name: String=game.run_started
	await create_timer(1.1).timeout # a player needs longer than a second to open a save and decide
	game.restore_save_data(game.parse_save_text(before))
	await settle()
	decide("Sold steel.")
	check(game.run_started==run_name and game.decision_film.stops.size()==1 and int(game.decision_film.stops[0].minute)==20,"the same run and the same minute: "+str(game.decision_film.stops))
	Ui.show(game,0)
	await settle()
	check(reason().text=="" and not clue_links().any(func(b): return b.button_pressed),"the decision after loading does not wear the words of the one before: "+reason().text)
	check(Rules.answer_at(Rules.rules()[0],game.run_started,game.decision_film.stops[0])<0 and Rules.answer_at(Rules.rules()[0],run_name,stop_a)==0,"nor its answer about a rule")
	reason().text="reason B"
	game.inspector_history.leave(game,game.report_panel)
	await settle()
	check(Log.rows().map(func(row): return row.get("reason",""))==["reason A","reason B"],"closing the page keeps it too, and neither overwrites the other: "+str(Log.rows()))
	# A row from before the time was kept belongs to the decision with the same lines.
	var data: Dictionary=Journal.read()
	for row in data.decisions: row.erase("at")
	check(Journal.store(data)=="" and Log.find(run_name,stop_a).get("reason","")=="reason A" and Log.find(run_name,game.decision_film.stops[0]).get("reason","")=="reason B","an old journal still finds its decisions")

## #1578: a long shift, many alerts and a minute full of decisions. What does not fit is named, and a mark never costs the journal.
func limits() -> void:
	var film=Film.new()
	film.seen=game.decision_film.seen if not game.decision_film.seen.is_empty() else {"cash":1,"open":1,"active":1,"cap":1,"due":{},"alerts":[]}
	film.keep(5,range(450).map(func(i): return "line %d" % i)+["x".repeat(1500)])
	film.keep(5,[["cap",7]])
	check(film.stops[0].did.size()<=400 and film.stops[0].did.has(["cap",7]) and int(film.stops[0].get("more",0))==52 and Film.valid(film.stops),"a minute with many decisions keeps what fits and says how many it leaves out: %d" % film.stops[0].did.size())
	Journal.add("case/x","a note of my own")
	check(Log.mark("long","sandbox",film.stops[0],Film.clues(film.stops[0])[0],true)=="" and Journal.notes("case/x").size()==1 and Log.rows().any(func(row): return row.run=="long"),"a mark at such a stop leaves the journal readable")
	for minute in range(10,80): film.keep(minute,["decision"])
	check(film.stops.size()==Film.MOST and Film.valid(film.stops),"the oldest stops go")
	game.decision_film.stops=film.stops
	Ui.show(game,0)
	check(game.report_text.text.contains("Decision 12 of 71"),"the numbers say that the first ones are gone: "+game.report_text.text)
	Ui.show(game,Film.MOST)
	check(game.report_text.text.contains("The first 11 decisions of this shift are not here"),"and the list says it in words: "+game.report_text.text)
	game.show_report()
	check(game.report_links.get_children().any(func(b): return b is Button and b.text=="Stop at each of my last 60 decisions"),"the shift report does too")
	# Thirty alerts: no kind vanishes, orders at risk come first, and the page says how many are missing.
	var many: Array=[]
	for i in 15: many.append({"category":"Safety","entity":"machine","index":i,"issue":"Safety stop","name":"n".repeat(300)})
	for i in 13: many.append({"category":"Equipment","entity":"machine","index":20+i,"issue":"Broken","name":"Saw"})
	for i in 2: many.append({"category":"Delivery","entity":"order","index":i,"issue":"At risk","name":"Pump"})
	film.look(game.model,many)
	var kinds: Array=film.seen.alerts.map(func(alert): return alert.category)
	check(kinds.size()==Film.ALERTS and kinds.slice(0,2)==["Delivery","Delivery"] and kinds.count("Safety")==5 and kinds.count("Equipment")==5,"orders at risk first and no kind is cut away: "+str(kinds))
	film.keep(90,["decision"])
	check(Film.valid(film.stops),"a long name does not spoil the save")
	game.decision_film.stops=film.stops
	Ui.show(game,film.stops.size()-1)
	check(game.report_text.text.contains("18 more alerts were open"),"what is left out is said: "+game.report_text.text)
	game.decision_film.stops=[]
	DirAccess.remove_absolute(Journal.PATH)

func saved() -> void:
	var stops: Array=game.decision_film.stops.duplicate(true)
	var text: String=JSON.stringify(game.snapshot_envelope("",{}))
	var data: Dictionary=game.parse_save_text(text)
	game.restore_save_data(data)
	await settle()
	check(game.decision_film.stops==stops,"a saved game keeps its decisions: "+str(game.decision_film.stops))
	var broken: Dictionary=JSON.parse_string(text)
	broken.decision_film[0].seen.erase("cash")
	game.restore_save_data(game.parse_save_text(JSON.stringify(broken)))
	await settle()
	check(game.decision_film.stops.is_empty() and not game.portable_save_text().contains("decision_film"),"a damaged list is left out, and the save still opens")
	for bad in [[{}],[{"day":"2027-01-01","run":"r","case":"c","minute":1,"did":[["x",1]],"missed":[]}],{}]: check(not Journal.valid({"version":1,"notes":[],"practised":{},"decisions":bad}),"a wrong row is refused: "+str(bad))

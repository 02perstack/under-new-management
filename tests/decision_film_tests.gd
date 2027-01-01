extends "res://tests/test_case.gd"
## ACC-6316 (#1578): a shift is gone through once more, stop by stop. Each stop holds what was decided and what the floor showed just
## before; nothing later is in it. The learner marks missed clues, and the marks stay in the private journal.
const Model=preload("res://game/sim/simulation.gd")
const Film=preload("res://game/sim/decision_film.gd")
const Log=preload("res://game/sim/decision_log.gd")
const Ui=preload("res://game/ui/decision_film_ui.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle() -> void:
	for frame in 3: await process_frame

func link(node_name: String) -> Button:
	for b in game.report_links.get_children(): if b is Button and b.name==node_name and not b.is_queued_for_deletion(): return b
	return null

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
	check(page.contains("Decision 1 of 2, at 08:20") and page.contains("Work limit: ") and page.contains("What came later is not here") and not page.contains("08:45"),"the replay stops at the first decision: "+page)
	var clues: Array=clue_links()
	check(clues.size()==Film.clues(game.decision_film.stops[0]).size() and clues.size()>=3,"each thing that could be seen can be marked")
	var cash: Button=clues[-1]
	check(cash.text=="Cash: "+L.money(int(game.decision_film.stops[0].seen.cash)),"the cash of that moment: "+cash.text)
	cash.grab_focus()
	check(cash.has_focus(),"the keys reach a clue")
	cash.button_pressed=true
	check(cash.text.begins_with("I missed: Cash") and Log.find(game.run_started,20).missed.size()==1,"a marked clue is kept in the journal")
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

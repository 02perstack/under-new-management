extends "res://tests/test_case.gd"
## #435 (ACC-2975..2978): the player path. A shift from a normal new game is finished, replayed toward a declared
## question from the same opening, and its report shows each gate and each trade-off separately.

const Objectives=preload("res://game/sim/replay_objectives.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
var game

func link(text: String) -> Button:
	for child in game.report_links.get_children():
		if child is Button and not child.is_queued_for_deletion() and child.text.contains(text): return child
	return null

func dialog() -> ConfirmationDialog:
	for child in game.shell.get_children():
		if child is ConfirmationDialog and not child.is_queued_for_deletion(): return child
	return null

func finish() -> void:
	for minute in 3000:
		if game.session_ended(): return
		game.model.tick()
		if game.ghost!=null: game.ghost.tick()

func run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.start_guide()
	var opening: Dictionary=game.opening_shift.duplicate(true)
	game.show_report()
	check(link("different question")==null,"ACC-2975: an unfinished shift offers no question")
	finish()
	check(game.session_ended(),"the first shift finishes")
	game.show_report()
	var on_time: int=game.model.on_time()
	var cash: int=int(game.model.s.cash)
	var offer: Button=link("different question")
	check(offer!=null,"ACC-2975: a finished shift from a normal new game offers a different question")
	if offer==null: return done()
	offer.pressed.emit()
	await process_frame
	check(game.report_text.text.contains("at least 1 new qualification"),"ACC-2975: each question states its targets before it is chosen")
	var choice: Button=link("Protect training time")
	check(choice!=null and link("more cash kept")!=null,"ACC-2975: several questions are offered")
	if choice==null: return done()
	var finished_state: Dictionary=game.model.s.duplicate(true)
	choice.pressed.emit()
	await process_frame
	check(dialog()!=null and game.model.s==finished_state,"ACC-2976: choosing asks first and changes nothing yet")
	if dialog()==null: return done()
	dialog().get_cancel_button().pressed.emit()
	await process_frame
	check(game.model.s==finished_state,"ACC-2976: declining keeps the finished shift")
	choice.pressed.emit()
	await process_frame
	dialog().get_ok_button().pressed.emit()
	await process_frame
	var question: Dictionary=game.model.s.get("replay_objective",{})
	check(question.get("variant",{}).get("id")=="training","ACC-2976: the run carries the chosen question")
	var start: Dictionary=game.model.s.duplicate(true)
	start.erase("replay_objective")
	check(start==opening and game.opening_shift==opening,"ACC-2976: the replay starts from the same opening")
	check(question.get("first",{}).get("on_time")==on_time and question.first.get("cash")==cash,"ACC-2976: the first result is kept")
	check(game.report_panel.visible and not game.running and game.report_text.text.contains("Protect training time") and game.report_text.text.contains("at least 1 new qualification"),"ACC-2977: the question and its targets are on screen before the player acts")
	check(SaveValidation.check_state(JSON.parse_string(JSON.stringify(game.model.s))),"ACC-2977: a run with a question saves and loads")
	var broken: Dictionary=game.model.s.duplicate(true)
	broken.replay_objective.variant.erase("training_min")
	broken.replay_objective.variant.erase("on_time_min")
	check(not SaveValidation.check_state(JSON.parse_string(JSON.stringify(broken))),"ACC-2977: a save whose question has no gate is refused")

	finish()
	game.show_report()
	var text: String=game.report_text.text
	check(text.contains("Not met: qualifications 0, target at least 1"),"ACC-2978: a missed gate is named with its figure and target: "+text.left(900))
	check(text.contains("On time: first run %d, this run %d" % [on_time,game.model.on_time()]) and text.contains("Cash: first run") and text.contains("Passed first check: first run") and text.contains("Qualifications: first run"),"ACC-2978: each trade-off is its own line against the first run")
	check(not text.to_lower().contains("overall score"),"ACC-2978: there is no combined score")
	var trained=game.model.copy_model()
	trained.s.training=1
	check(Objectives.gates(trained,{"training_min":1})[0].met and not Objectives.gates(game.model,{"training_min":1})[0].met,"ACC-2978: the training gate counts completed qualifications")

	# A further question is still measured against the first run, and Restart keeps the question.
	game.restart()
	check(game.model.s.get("replay_objective",{}).get("variant",{}).get("id")=="training" and game.model.s.minute==opening.minute,"ACC-2976: restarting a question run keeps its question and opening")
	finish()
	game.model.s.replay_objective.first.cash=4321
	game.show_report()
	link("different question").pressed.emit()
	await process_frame
	link("more cash kept").pressed.emit()
	await process_frame
	dialog().get_ok_button().pressed.emit()
	await process_frame
	check(game.model.s.replay_objective.first.cash==4321 and game.model.s.replay_objective.variant.cash_min==4322,"ACC-2976: a later question is still set from and compared with the first run")

	# Review: a target the first run already meets is no target, and a question run whose opening was lost still restarts.
	var rich: Dictionary=game.model.s.replay_objective.first
	rich.cash=1000000
	rich.qualifications=1
	var asked: Array=game.report_dialogs.ReplayQuestion.questions(game.model,game.opening_shift)
	check(not asked.any(func(item): return item.id=="less_money"),"ACC-2975: no cash question when the cash gate cannot exceed the first run")
	check(asked.filter(func(item): return item.id=="training")[0].training_min==2,"ACC-2975: the training gate asks for more qualifications than the first run had")
	game.opening_shift={}
	game.restart()
	check(game.model.s.has("jobs") and not game.model.s.has("replay_objective"),"ACC-2977: restart without a kept opening never loads an empty shift")

	await late_supplier()
	await no_offer()
	await maintenance_and_safety()

	var shop=game.Model.new()
	shop.start_business(1)
	shop.s.replay_objective={}
	for minute in 3000:
		if shop.shift_ended(): break
		shop.tick()
	shop.s.cash=maxf(shop.s.cash,1.0)
	var message: String=shop.next_business_shift()
	check(int(shop.s.business.shift)==2 and not shop.s.has("replay_objective"),"ACC-2977: the next campaign shift does not inherit the question: "+message)
	done()

## #435: a scenario with a material shortage offers a late supplier, says what it changes, and reports the recovery.
func late_supplier() -> void:
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/late-kit.json"))
	var opening: Dictionary=game.opening_shift.duplicate(true)
	game.model.buy_material(1,0)
	finish()
	var kept: int=game.model.on_time()
	game.show_report()
	link("different question").pressed.emit()
	await process_frame
	check(game.report_text.text.contains("Electrical kits delivery still on its way at minute 14 comes 36 minutes later. The first run did not have this delay."),"#435: the delay is declared before the question is chosen: "+game.report_text.text)
	var choice: Button=link("supplier is late")
	check(choice!=null,"#435: a shift that needs a delivery offers a late supplier")
	if choice==null: return
	choice.pressed.emit()
	await process_frame
	dialog().get_ok_button().pressed.emit()
	await process_frame
	var delay: Array=game.model.s.get("timeline",[])
	check(delay.size()==1 and game.ghost.s.timeline==delay and game.opening_shift==opening,"#435: the replay and its Ghost carry the delay; the kept opening does not")
	check(game.model.s.replay_objective.variant.on_time_min==kept,"#435: the target is the first run's orders on time")
	check(game.report_text.text.contains("36 minutes later"),"#435: the delay is on screen before the clock starts")
	game.restart()
	check(game.model.s.timeline.size()==1,"#435: restarting adds the delay once")
	game.model.buy_material(1,0)
	finish()
	game.show_report()
	var text: String=game.report_text.text
	check(text.contains("Not met: on time among the orders that need Electrical kits: 0, target at least 1"),"#435: repeating the first plan under the delay does not meet the question: "+text.left(1600))
	check(text.contains("Orders that need Electrical kits:") and text.contains("Your deliveries the delay moved: 1") and text.contains("aught up"),"#435: the result shows orders kept and recovery: "+text.left(1600))
	var loaded: Dictionary=game.parse_save_text(game.portable_save_text())
	check(not loaded.is_empty() and loaded.current.timeline.size()==1,"#435: a finished late-supplier run saves and loads")
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/revised-eta.json"))
	finish()
	game.show_report()
	link("different question").pressed.emit()
	await process_frame
	check(link("Every order on time")!=null and link("supplier is late")==null,"#435: a scenario's own questions are offered instead of made-up ones")
	game.start_workplace_case(load("res://game/sim/scenario_io.gd").template())
	finish()
	game.show_report()
	link("different question").pressed.emit()
	await process_frame
	check(link("Right first time")!=null and game.report_text.text.contains("no more than 0 failed first checks; at least 4 passed first checks") and link("supplier is late")==null,"#435: a failed first check offers a quality question; enough stock offers no late supplier: "+game.report_text.text)

## #435: a worn machine and a slow safety sign-off each offer a question, and the result shows both figures on their own.
func maintenance_and_safety() -> void:
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/parts-at-the-bench.json"))
	game.model.s.stations[2].wear=60
	finish()
	# An earlier step left the Casual Factory dialog open; a player would have closed it.
	for child in game.get_children():
		if child is ConfirmationDialog and child.visible:
			child.hide()
	game.show_report()
	link("different question").pressed.emit()
	await process_frame
	check(link("Hand over healthier machines")!=null and game.report_text.text.contains("of work past its last service"),"#435: a worn machine offers a maintenance question: "+game.report_text.text)
	var choice: Button=link("Sign off safety controls sooner")
	check(choice!=null and game.report_text.text.contains("of its checks being ready"),"#435: an event left open offers a safety question")
	if choice==null: return
	choice.pressed.emit()
	await process_frame
	dialog().get_ok_button().pressed.emit()
	await process_frame
	while int(game.model.s.minute)<27: game.model.tick()
	check(game.model.close_safety_incident(0,"Spill cleared and floor dry").contains("verified controls"),"#435: the replay's event can be signed off")
	finish()
	game.show_report()
	var text: String=game.report_text.text
	check(text.contains("Met: longest wait for a safety sign-off 0 minutes after the checks were ready") and text.contains("Longest wait for a safety sign-off: first run") and text.contains("Most worn machine: first run"),"#435: the result shows the sign-off and the wear separately: "+text.left(1800))
	check(not game.parse_save_text(game.portable_save_text()).is_empty(),"#435: a finished safety question saves and loads")

## #435: a finished shift with no kept opening says why it has no other question.
func no_offer() -> void:
	game.reset_shift(true)
	finish()
	game.show_report()
	check(game.session_ended() and link("different question")==null and game.report_text.text.contains("exact opening was not kept"),"#435: Friday Rush says why it offers no other question")
	game.start_casual_factory()
	game.show_report()
	check(link("different question")==null and game.report_text.text.contains("no last minute"),"#435: Casual Factory says why it offers no other question")

func done() -> void:
	if failures.is_empty(): print("PASS: %d replay question checks" % checks)
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)

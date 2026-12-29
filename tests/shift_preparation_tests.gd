extends "res://tests/test_case.gd"
## Epic #1516: what a manager prepares before a shift. Fixture: Business 1 (4 people, one machine per step). The pages are
## driven only by their link buttons, the results by the running simulation.

const Model=preload("res://game/sim/simulation.gd")
const Prep=preload("res://game/sim/shift_preparation.gd")
const Save=preload("res://game/sim/save_validation.gd")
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

## The state as a save holds it: every number becomes a float.
func saved(model) -> Model:
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(model.s))
	return copy

func reason(record: Dictionary, kind: String) -> int:
	return record.reasons.find_custom(func(each): return each.kind==kind)

func run() -> void:
	L.install()
	L.select_locale("en")
	failure_named_first()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	failure_page()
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

extends "res://tests/test_case.gd"

## #145 (ACC-1600): a SCORM package opens its case and sends only that case's finished result. The page is
## replaced by a fake; harness/tests/test_scorm.py checks the package and the bridge itself.
const Scorm=preload("res://game/ui/scorm.gd")
const Model=preload("res://game/sim/simulation.gd")

class Game:
	var model
	var status: String=""
	var refusal: String=""
	var opened: String=""
	func start_workplace_case(source: String) -> String:
		if not refusal.is_empty(): return refusal
		opened=source
		model=load("res://game/sim/scenario_io.gd").parse(source).model
		return ""
	func set_status(text: String) -> void: status=text

var calls: Array[String]=[]
var text: String=""
var accept: bool=true

func run() -> void:
	var source: String=FileAccess.get_file_as_string("res://Training/rush-order.json")
	Scorm.fake=func(code: String):
		calls.append(code)
		return text if code.begins_with("window.unmCase") else str(accept)
	var game=Game.new()
	Scorm.launch(game.start_workplace_case,func(): return game.model,game.set_status)
	check(game.opened.is_empty() and Scorm.case_name.is_empty(),"A page with no packaged case opens nothing.")
	text=source
	Scorm.launch(game.start_workplace_case,func(): return game.model,game.set_status)
	check(game.opened==source and Scorm.case_name=="The Rush Order","The packaged case opens.")
	calls.clear()
	check(Scorm.report(game.model,80.0).begins_with("Practice result sent to your learning platform.") and calls==["String(!!window.unmScorm && window.unmScorm.finish(80.0))"],"The case's score goes to the bridge.")
	calls.clear()
	Scorm.report(game.model,null)
	check(calls==["String(!!window.unmScorm && window.unmScorm.finish(null))"],"A case with nothing to score is sent without a score.")
	accept=false
	check(Scorm.report(game.model,80.0).begins_with("The result could not be sent"),"A refused result is reported to the learner.")
	var other=Model.new()
	other.start_business(1,1)
	calls.clear()
	check(Scorm.report(other,100.0).is_empty() and calls.is_empty(),"Another game finished inside the package sends nothing.")
	game.refusal="Bad file."
	Scorm.launch(game.start_workplace_case,func(): return game.model,game.set_status)
	check(Scorm.case_name.is_empty() and game.status.contains("Bad file."),"A case the game refuses says so and reports nothing.")
	Scorm.fake=Callable() # a lambda left in a static variable crashes the engine on exit
	if failures.is_empty(): print("PASS: scorm %d checks: ACC-1600 " % checks)
	quit(0 if failures.is_empty() else 1)

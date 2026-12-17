extends "res://tests/test_case.gd"
## #434 Stage 56: guidance fades over three shifts (evidence source, optional question, hints on request) and the
## hints taken reach the learner record. The case files themselves are authored separately.

const Ladder=preload("res://game/sim/guidance_ladder.gd")
const Record=preload("res://game/sim/learner_record.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")
const CASE="res://Training/late-kit.json"

func authored(level: int) -> Dictionary:
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(CASE))
	data.guidance={"level":level,"evidence":"Open the Assembly queue and the kit stock.","question":"Which resource waits, and why?",
		"hints":["Compare eligible stock with demand.","Quarantined parts cannot ship."]}
	return data

func pure_rules() -> void:
	check(Ladder.from_case({}).is_empty() and Ladder.from_case("x").is_empty(),"no guidance block gives no record")
	for bad in [{"level":4},{"level":0},{"level":2,"evidence":1},{"level":3,"hints":["a","b","c","d","e","f"]},{"level":3,"hints":[""]}]:
		check(Ladder.from_case({"guidance":bad}).is_empty(),"refuses "+str(bad))
	var one: Dictionary={"guidance":Ladder.from_case(authored(1))}
	check(Ladder.prompt(one).contains("Assembly queue") and Ladder.prompt(one).contains("Which resource"),"level 1 names the evidence source")
	check(Ladder.hints_left(one)==0 and Ladder.take_hint(one).is_empty() and Ladder.hints_used(one)==0,"level 1 needs no hints")
	var two: Dictionary={"guidance":Ladder.from_case(authored(2))}
	check(Ladder.prompt(two)=="Which resource waits, and why?","level 2 offers only the question")
	var three: Dictionary={"guidance":Ladder.from_case(authored(3))}
	check(Ladder.prompt(three).is_empty() and Ladder.hints_left(three)==2,"level 3 shows nothing until asked")
	check(Ladder.take_hint(three)=="Compare eligible stock with demand." and Ladder.hints_used(three)==1,"a hint is counted")
	check(Ladder.take_hint(three)!="" and Ladder.take_hint(three).is_empty() and Ladder.hints_used(three)==2,"hints stop at the authored count")
	check(Ladder.valid_state(three) and not Ladder.valid_state({"guidance":{"level":3,"evidence":"","question":"","hints":[],"used":1}}),"used cannot pass the hint count")

func floor_card() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(game.start_workplace_case(JSON.stringify(authored(3))).is_empty(),"the case loads with a guidance block")
	await process_frame
	var guide=game.workshop_guide
	check(guide.visible and guide.heading.text==L.t("Shift guidance · help on request"),"level 3 card shows")
	check(not guide.instruction.text.contains("Assembly queue") and guide.note_button.visible and not guide.evidence_button.visible,"level 3 hides the evidence source")
	guide.note_button.pressed.emit()
	await process_frame
	check(Ladder.hints_used(game.model.s)==1 and guide.instruction.text.contains("Compare eligible stock"),"asking shows and counts a hint")
	check(Ladder.hints_used(game.ghost.s)==0,"Ghost keeps the opening count")
	var stored=JSON.parse_string(JSON.stringify(game.model.s))
	check(SaveValidation.check_state(stored),"guidance survives save validation")
	stored.guidance.used=9
	check(not SaveValidation.check_state(stored),"a forged hint count is refused")
	var path:="user://guidance_ladder_record.json"
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	var record=Record.new(path)
	record.load_record()
	var id: String=record.record_run(game.model.s.workplace.name,50.0,"2026-12-15T09:00:00",Ladder.hints_used(game.model.s))
	check(not id.is_empty() and record.data.attempts[0].hints_used==1,"hints_used reaches the learner record")
	check(game.start_workplace_case(JSON.stringify(authored(1))).is_empty(),"level 1 case loads")
	await process_frame
	check(guide.instruction.text.contains("Assembly queue") and not guide.note_button.visible,"level 1 names the evidence, no hint button")
	game.queue_free()

func run() -> void:
	pure_rules()
	await floor_card()
	if failures.is_empty():
		print("PASS: guidance fades from evidence to question to hints on request, and hints reach the learner record (%d checks)" % checks)
		quit(0)
	else:
		quit(1)

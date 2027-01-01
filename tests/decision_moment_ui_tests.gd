extends "res://tests/test_case.gd"
## #433 (ACC-2950..2954): from a new Casual Factory, through the real report button and dialog: mark a moment,
## try two choices, compare them, survive a restart, carry on with one version and undo that.

const L=preload("res://game/ui/localization.gd")
const Moment=preload("res://game/ui/decision_moment_ui.gd")
const Replay=preload("res://game/sim/decision_replay.gd")
var game

func expect(condition: bool, message: String) -> void:
	check(condition,message)

func settle() -> void:
	for frame in 4: await process_frame

func press(parent: Node, text: String) -> bool:
	for node in parent.find_children("*","Button",true,false):
		if node.text==text:
			node.pressed.emit()
			await settle()
			return true
	expect(false,"button not found: "+text)
	return false

func screen() -> Node: return game.get_node_or_null("DecisionMoment")

func shown() -> String:
	if screen()==null: return ""
	var lines: Array[String]=[]
	for node in screen().find_children("*","Label",true,false): lines.append(node.text)
	for node in screen().find_children("*","Button",true,false): lines.append(node.text)
	return "\n".join(lines)

func confirm() -> void:
	var question=game.get_node_or_null("DecisionMomentQuestion")
	expect(question!=null,"a question is asked first")
	if question!=null:
		question.confirmed.emit()
		await settle()

func pick(id: String) -> void:
	var picker: OptionButton=screen().find_child("Choice",true,false)
	for index in picker.item_count:
		if picker.get_item_metadata(index)==id:
			picker.select(index)
			picker.item_selected.emit(index)

func start() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.enter_session()

## A new factory opens on its order board, which is modal: close it first, as a player must.
func casual(challenge: String) -> void:
	game.start_casual_factory(challenge)
	await settle()
	for dialog in game.find_children("*","ConfirmationDialog",true,false):
		if dialog.visible and dialog.title.begins_with("Casual Factory: "):
			game.remove_child(dialog)
			dialog.queue_free()

func run() -> void:
	DirAccess.remove_absolute(Moment.PATH)
	await start()
	await casual("First Workshop")
	game.running=false
	game.show_report()
	await settle()
	await press(game.report_panel,"Try a different decision")
	expect(screen()!=null,"ACC-2950: the report opens the screen")
	await press(screen(),"Mark this moment")
	expect(FileAccess.file_exists(Moment.PATH),"ACC-2950: the mark is a user:// file")
	var live: String=Replay.identity(game.model.s)
	var marked: int=int(game.model.s.minute)

	# Irreversibility is stated before the choice is made.
	pick("machine")
	expect(shown().contains("Cannot be undone"),"ACC-2953: an irreversible choice is marked before it happens")
	pick("hold")
	screen().find_child("Expectation",true,false).text="Nothing will finish late"
	# #42: the handler is deferred, so two presses in one frame queue two calls; only the first may act.
	for node in screen().find_children("*","Button",true,false):
		if node.text=="Make this choice and run it":
			node.pressed.emit()
			node.pressed.emit()
	await settle()
	expect(Moment.read().get("choices")==["hold"],"ACC-2951: the first choice is recorded")
	expect(shown().contains("First choice: Keep the current plan") and shown().contains("Nothing will finish late"),"ACC-2951: the first result and the expectation are shown: "+shown())
	expect(Replay.identity(game.model.s)==live,"ACC-2954: trying a choice leaves the floor unchanged")

	# Restart: a new game scene reads the same mark back.
	game.queue_free()
	await settle()
	await start()
	Moment.open(game)
	await settle()
	expect(shown().contains("First choice: Keep the current plan") and shown().contains("Nothing will finish late"),"ACC-2950: the mark, the choice and the expectation survive a restart: "+shown())
	pick("wip")
	expect(shown().contains("Can be undone"),"ACC-2953: a reversible choice says how")
	await press(screen(),"Return to the mark and run this choice")
	var words: String=shown()
	for part in ["Starting conditions for both","First choice: Keep the current plan","Second choice: Limit work in progress to 2","Orders delivered","How chance is handled","What this cannot show"]:
		expect(words.contains(part),"ACC-2951: the comparison shows "+part+": "+words)
	expect(words.contains("first differed at ") or words.contains("never differed") or words.contains("no logged event differed"),"ACC-2951: the comparison says when the runs first differed: "+words)

	var record: Dictionary=Moment.read()
	var first: String=Replay.branch(record.moment,"hold").identity
	var second: String=Replay.branch(record.moment,"wip").identity
	expect(Replay.branch(record.moment,"hold").identity==first and Replay.identity(record.moment.state)==record.moment.identity,"ACC-2954: running the second choice changes neither the first run nor the mark")
	expect(int(record.moment.minute)==marked,"ACC-2954: both start at the marked minute")

	# Keep a version: asked first, then undoable.
	var floor_before: String=Replay.identity(game.model.s)
	record.run_started="2027-01-20T09:00:00"
	Moment.write(record)
	game.run_started="2027-01-20T10:00:00"
	Moment.open(game)
	await settle()
	await press(screen(),"Carry on with: Limit work in progress to 2")
	expect(Replay.identity(game.model.s)==floor_before,"ACC-2952: nothing is replaced before the player confirms")
	await confirm()
	expect(Replay.identity(game.model.s)==second,"ACC-2952: the floor is now that version's result")
	expect(game.run_started=="2027-01-20T09:00:00","#1531: a version carried on with began when the marked run began: "+game.run_started)
	Moment.open(game)
	await settle()
	await press(screen(),"Undo carrying on: back to "+L.clock(marked))
	expect(game.get_node("DecisionMomentQuestion").dialog_text.contains("What it costs"),"ACC-2953: undo states its cost")
	await confirm()
	expect(Replay.identity(game.model.s)==floor_before,"ACC-2953: undo puts the earlier floor back")
	expect(game.run_started=="2027-01-20T10:00:00","#1531: and the earlier floor keeps its own start: "+game.run_started)

	# Trying both versions in turn must not replace the floor that undo returns to.
	for choice in ["Limit work in progress to 2","Keep the current plan"]:
		Moment.open(game)
		await settle()
		await press(screen(),"Carry on with: "+choice)
		await confirm()
	Moment.open(game)
	await settle()
	await press(screen(),"Undo carrying on: back to "+L.clock(marked))
	await confirm()
	expect(Replay.identity(game.model.s)==floor_before,"ACC-2953: undo after carrying on with both versions returns to the player's own floor")

	# Undo belongs to the factory that carried on; another game is never replaced by it.
	Moment.open(game)
	await settle()
	await press(screen(),"Carry on with: Limit work in progress to 2")
	await confirm()
	await casual("Lean Start")
	Moment.open(game)
	await settle()
	expect(not shown().contains("Undo carrying on"),"ACC-2952: undo is not offered in another factory: "+shown())
	await press(screen(),"Carry on with: Limit work in progress to 2")
	expect(game.get_node("DecisionMomentQuestion").dialog_text.contains("different factory"),"ACC-2952: a mark from another factory is named before it replaces this one")
	game.get_node("DecisionMomentQuestion").free()

	# An earlier result is not replaced without asking.
	Moment.open(game)
	await settle()
	await press(screen(),"Try another second choice")
	expect(Moment.read().choices==["hold","wip"],"ACC-2952: the result stays until the player confirms")
	await confirm()
	expect(Moment.read().choices==["hold"],"ACC-2952: after confirming, the first choice and the mark stay")
	await press(screen(),"Mark a new moment")
	expect(Moment.read().choices==["hold"],"ACC-2952: a new mark asks before replacing the old one")

	# A refused second choice is shown and not compared. Casual Factory is not a business shift, so no fixture.
	game.get_node("DecisionMomentQuestion").free()
	await casual("First Workshop")
	set_cash(game.model,10)
	Moment.mark(game,30)
	await settle()
	pick("hold")
	await press(screen(),"Make this choice and run it")
	pick("fixture")
	await press(screen(),"Return to the mark and run this choice")
	words=shown()
	expect(words.contains("Refused at this moment") and words.contains("not compared") and not words.contains("first differed"),"ACC-2951: a refused choice is shown and not compared: "+words)
	expect(not words.contains("Carry on with: Fit the Assembly fixture"),"ACC-2952: a refused choice cannot be taken up")

	# A damaged file is reported, not replayed.
	var file=FileAccess.open(Moment.PATH,FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	Moment.open(game)
	await settle()
	expect(shown().contains("The marked moment cannot be used"),"ACC-2950: a damaged mark is refused: "+shown())
	DirAccess.remove_absolute(Moment.PATH)
	if failures.is_empty(): print("PASS: %d decision moment screen checks" % checks)
	quit(0 if failures.is_empty() else 1)

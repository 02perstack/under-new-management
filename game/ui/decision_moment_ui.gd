extends RefCounted
## #433: the player's screen for DecisionReplay. Mark a moment (kept in user://), try one choice, return to the
## mark and try another, compare the two over the same minutes and pick which version to carry on with.
## Trials run on copies; only "Carry on with" touches the floor, after asking.

const Model=preload("res://game/sim/simulation.gd")
const Replay=preload("res://game/sim/decision_replay.gd")
const Strategies=preload("res://game/sim/strategy_ledger.gd")
const Objectives=preload("res://game/sim/replay_objectives.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const L=preload("res://game/ui/localization.gd")
const PATH="user://decision_moment.json"
const DEFAULT_MINUTES=120
## Said before the choice is made.
const UNDO={"hold":"Nothing to undo: this leaves the plan as it is.",
	"machine":"Cannot be undone if you carry on with it: the cash is spent and the machine is on the floor.",
	"fixture":"Cannot be undone if you carry on with it: the cash is spent and Assembly is offline while it is fitted.",
	"value":"Can be undone: change the order priority back. Work already done in that order stays done.",
	"wip":"Can be undone: raise the work-in-progress limit again. Orders held back meanwhile stay late."}

## The floor as it was before a version was taken up, so that step can be undone. Gone after a restart.
static var before: Dictionary={}
## The model the last "Carry on with" put on the floor, and its state then. Another game or a loaded save has another model.
static var carried_model: int=0
static var carried_identity: String=""

static func can_undo(main) -> bool:
	return not before.is_empty() and main.model.get_instance_id()==carried_model

## {} when nothing is marked; {"error"} when the file cannot be trusted; otherwise the saved record.
static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH): return {}
	var data=JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not data is Dictionary: return {"error":"This is not a saved decision moment."}
	var loaded: Dictionary=Replay.from_text(JSON.stringify(data.get("moment")))
	if loaded.has("error"): return loaded
	var choices=data.get("choices")
	if not choices is Array or choices.size()>2 or not choices.all(func(id): return Strategies.NAMES.has(id)): return {"error":"This decision cannot be replayed."}
	var record: Dictionary={"moment":loaded.bookmark,"choices":choices,"expectation":str(data.get("expectation","")),"ghost":null,"opening_shift":{},"run_started":data.get("run_started")}
	for key in ["ghost","opening_shift"]:
		var state=data.get(key)
		if state==null or state is Dictionary and state.is_empty(): continue
		state=Model.migrate_state(SaveValidation.normalize(state))
		if not SaveValidation.check_state(state): return {"error":"The saved factory data is invalid."}
		record[key]=state
	if not choices.is_empty(): record.moment.decision=choices[0]
	return record

## Written beside the old file first, so a crash never leaves half a moment.
static func write(record: Dictionary) -> bool:
	var file=FileAccess.open(PATH+".tmp",FileAccess.WRITE)
	if file==null: return false
	file.store_string(JSON.stringify(record))
	file.close()
	return DirAccess.rename_absolute(PATH+".tmp",PATH)==OK

static func mark(main, minutes: int) -> void:
	var moment: Dictionary=Replay.bookmark(main.model,"hold",minutes)
	if moment.has("error"):
		main.refuse(moment.error)
	elif not write({"moment":moment,"choices":[],"expectation":"","ghost":main.ghost.s if main.ghost!=null else null,"opening_shift":main.opening_shift,"run_started":main.run_started}):
		main.refuse("The moment could not be saved. Nothing changed.")
	open(main)

static func choose(main, record: Dictionary, id: String, expectation: String) -> void:
	if record.choices.is_empty():
		var first: Dictionary=Replay.branch(record.moment,id)
		# A refused first choice is not recorded: there is nothing to return from.
		if first.has("refused"):
			open(main,L.f("That choice was refused at this moment: %s",L.t(first.refused)))
			return
		record.expectation=expectation.strip_edges()
		record.choices=[id]
	else: record.choices=[record.choices[0],id]
	open(main,"" if write(record) else L.t("The choice could not be saved. Nothing changed."))

## Takes up one tried version as the factory on the floor.
static func carry_on(main, record: Dictionary, id: String) -> void:
	var run: Dictionary=Replay.branch(record.moment,id)
	if run.has("refused"): return
	var ghost=null
	if record.ghost!=null:
		var twin=Model.new()
		twin.s=record.ghost.duplicate(true)
		for minute in int(run.elapsed): twin.tick()
		ghost=twin.s
	# Trying the other version straight after keeps the player's own floor as the undo target.
	if not can_undo(main) or Replay.identity(main.model.s)!=carried_identity:
		before={"current":main.model.s.duplicate(true),"ghost":main.ghost.s.duplicate(true) if main.ghost!=null else null,"opening_shift":main.opening_shift.duplicate(true),"run_started":main.run_started}
	main.restore_save_data({"current":run.model.s,"ghost":ghost,"opening_shift":record.opening_shift.duplicate(true),"run_started":record.run_started})
	carried_model=main.model.get_instance_id()
	carried_identity=Replay.identity(main.model.s)
	main.set_status(L.f("You are carrying on with \"%s\", at minute %d. Paused.",[L.t(Strategies.NAMES[id]),int(main.model.s.minute)]))

static func undo(main) -> void:
	var previous: Dictionary=before
	before={}
	main.restore_save_data(previous)
	main.set_status(L.f("Back to the factory as it was, at minute %d. Paused.",int(main.model.s.minute)))

static func close(main) -> void:
	var old: Node=main.get_node_or_null("DecisionMoment")
	if old==null: return
	main.remove_child(old)
	old.queue_free()

static func ask(main, question: String, confirm: String, action: Callable) -> void:
	close(main)
	var dialog=ConfirmationDialog.new()
	dialog.name="DecisionMomentQuestion"
	dialog.title=L.t("Try a different decision")
	dialog.dialog_text=question
	dialog.dialog_autowrap=true
	dialog.ok_button_text=L.t(confirm)
	# Off the tree first: the screen that opens next cannot be exclusive beside this one.
	dialog.confirmed.connect(func(): main.remove_child(dialog); dialog.queue_free(); action.call())
	dialog.canceled.connect(func(): main.remove_child(dialog); open(main))
	Dialogs.present(main,dialog,Vector2i(520,160))

static func open(main, notice: String="") -> void:
	close(main)
	main.running=false
	var dialog=AcceptDialog.new()
	dialog.name="DecisionMoment"
	dialog.title=L.t("Try a different decision")
	dialog.ok_button_text=L.t("Close")
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(720,560)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	dialog.add_child(scroll)
	var body=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	if not notice.is_empty(): text(body,notice)
	var record: Dictionary=read()
	if record.has("error"):
		text(body,L.f("The marked moment cannot be used: %s Marking a new moment replaces it.",L.t(record.error)))
		marker(main,body,true)
	elif record.is_empty():
		text(body,L.t("Before a decision you are unsure about, mark this moment. You can then try one choice, come back here and try another, and see what each one caused over the same minutes. Trying a choice does not change your factory."))
		marker(main,body,false)
	else:
		var moment: Dictionary=record.moment
		text(body,L.f("Marked at minute %d. Each choice runs for up to %s from there.",[int(moment.minute),L.duration(int(moment.horizon))]))
		text(body,starting(moment))
		if not record.expectation.is_empty(): text(body,L.f("What you expected, written before the first run: %s",record.expectation))
		match record.choices.size():
			0:
				var expectation=LineEdit.new()
				expectation.name="Expectation"
				expectation.placeholder_text=L.t("Optional: what do you expect to happen?")
				expectation.accessibility_name=expectation.placeholder_text
				expectation.max_length=240
				body.add_child(expectation)
				chooser(main,body,record,"Make this choice and run it",func(): return expectation.text)
			1:
				outcome(body,L.t("First choice"),Replay.branch(moment,record.choices[0]),moment)
				text(body,L.t("Now return to the mark and make another choice. It starts from the same factory as the first."))
				chooser(main,body,record,"Return to the mark and run this choice",func(): return "")
			_:
				comparison(body,Replay.replay(moment,record.choices[1]),moment)
				for id in record.choices:
					if Replay.branch(moment,id).has("refused"): continue
					var name: String=L.t(Strategies.NAMES[id])
					var other: String="" if factory(moment.state)==factory(main.model.s) else L.t("This mark was made in a different factory from the one on your floor.")+"\n\n"
					var question: String=other+L.f("Carry on with \"%s\"? This replaces the factory on your floor, now at minute %d, with that version's result. Save first if you want to keep the floor as it is.",[name,int(main.model.s.minute)])+"\n\n"+L.t(UNDO[id])
					button(body,L.f("Carry on with: %s",name),func(): ask(main,question,"Carry on with it",func(): carry_on(main,record,id)))
				button(body,L.t("Try another second choice"),func(): ask(main,L.f("This replaces the result for \"%s\". The first choice and the mark stay.",L.t(Strategies.NAMES[record.choices[1]])),"Replace that result",func():
					record.choices=[record.choices[0]]
					write(record)
					open(main)))
		text(body,L.t("A new mark replaces this one and its results."))
		marker(main,body,true)
	if can_undo(main):
		var cost: int=int(main.model.s.minute)-int(before.current.minute)
		button(body,L.f("Undo carrying on: back to minute %d",int(before.current.minute)),func():
			ask(main,L.f("Go back to the factory as it was before you carried on, at minute %d? What it costs: the version on your floor now, %+d minutes from there, is discarded unless you save it.",[int(before.current.minute),cost]),"Go back",func(): undo(main)))
	Dialogs.present(main,dialog)

static func factory(state: Dictionary) -> String:
	return str(state.get("workplace",{}).get("name",""))

static func marker(main, body: VBoxContainer, replaces: bool) -> void:
	var row=HBoxContainer.new()
	body.add_child(row)
	var label=Label.new()
	label.text=L.t("Minutes to run each choice")
	row.add_child(label)
	var minutes=SpinBox.new()
	minutes.name="Minutes"
	minutes.min_value=10
	minutes.max_value=Model.SHIFT_LENGTH
	minutes.value=DEFAULT_MINUTES
	minutes.accessibility_name=label.text
	row.add_child(minutes)
	if replaces: button(body,L.t("Mark a new moment"),func():
		var value: int=int(minutes.value)
		ask(main,L.t("Mark the factory as it is now? The earlier mark and the results from it will be replaced."),"Replace the mark",func(): mark(main,value)))
	else: button(body,L.t("Mark this moment"),func(): mark(main,int(minutes.value)))

static func chooser(main, body: VBoxContainer, record: Dictionary, caption: String, expectation: Callable) -> void:
	var picker=OptionButton.new()
	picker.name="Choice"
	picker.accessibility_name=L.t("Choice")
	for id in Strategies.NAMES:
		if id in record.choices: continue
		picker.add_item(L.t(Strategies.NAMES[id]))
		picker.set_item_metadata(picker.item_count-1,id)
	body.add_child(picker)
	var undo_note: Label=text(body,L.t(UNDO[picker.get_item_metadata(0)]))
	undo_note.name="UndoNote"
	picker.item_selected.connect(func(index: int): undo_note.text=L.t(UNDO[picker.get_item_metadata(index)]))
	button(body,L.t(caption),func(): choose(main,record,str(picker.get_selected_metadata()),str(expectation.call())))

static func text(body: VBoxContainer, value: String) -> Label:
	var label=Label.new()
	label.text=value
	label.custom_minimum_size.x=690
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(label)
	return label

static func button(body: VBoxContainer, caption: String, action: Callable) -> void:
	var control=Button.new()
	control.text=caption
	# Deferred: these actions remove the dialog, which must first finish handling the Enter that pressed them (#42).
	# A second press queued in the same frame, or one followed by Escape, finds the dialog gone and does nothing.
	control.pressed.connect(func():
		if control.is_visible_in_tree(): action.call(),CONNECT_DEFERRED)
	body.add_child(control)

static func starting(moment: Dictionary) -> String:
	var model=Model.new()
	model.s=moment.state
	var at: Dictionary=Objectives.trade_offs(model)
	return L.f("Starting conditions for both: %s cash, %d orders open, %d already delivered, %d people.",
		[L.money(int(at.cash)),int(at.open),int(model.s.completed),model.s.workers.filter(func(worker): return not worker.has("departed")).size()])

## One branch's consequences, as changes from the marked moment.
static func outcome(body: VBoxContainer, label: String, run: Dictionary, moment: Dictionary) -> void:
	var name: String=L.t(Strategies.NAMES[run.decision])
	if run.has("refused"):
		text(body,L.f("%s: %s\nRefused at this moment, so nothing ran: %s",[label,name,L.t(run.refused)]))
		return
	var start=Model.new()
	start.s=moment.state
	var was: Dictionary=Objectives.trade_offs(start)
	var now: Dictionary=Objectives.trade_offs(run.model)
	var delivered: int=int(run.model.s.completed)-int(start.s.completed)
	text(body,L.f("%s: %s\nRan %s. Orders delivered %d (on time %d, late %d). Orders open at the end %d. Cash %s, ending at %s. Walking %d tiles.",
		[label,name,L.duration(int(run.elapsed)),delivered,int(now.on_time)-int(was.on_time),int(now.late)-int(was.late),int(now.open),
		("+" if int(now.cash)>=int(was.cash) else "-")+L.money(absi(int(now.cash)-int(was.cash))),L.money(int(now.cash)),int(now.travel)-int(was.travel)]))
	# #1342: where the bought machine went, so the walking figure can be read against it.
	if run.decision=="machine":
		var bought: Dictionary=run.model.s.stations.back()
		text(body,L.f("New %s machine on tile %d, %d.",[L.t(run.model.TYPES[bought.kind]),int(bought.cell[0]),int(bought.cell[1])]))

static func comparison(body: VBoxContainer, result: Dictionary, moment: Dictionary) -> void:
	outcome(body,L.t("First choice"),result.recorded,moment)
	outcome(body,L.t("Second choice"),result.alternative,moment)
	if result.recorded.has("refused") or result.alternative.has("refused"):
		text(body,L.t("These two are not compared, because one of them never ran."))
		return
	if not result.comparable:
		text(body,L.t("These two are not compared, because they did not run for the same number of minutes."))
		return
	if result.ended_early: text(body,L.t("The shift closed before the full time, at the same minute in both runs."))
	var split: Dictionary=result.first_divergence
	if result.identical: text(body,L.t("The two runs never differed: in these minutes this choice changed nothing."))
	elif split.is_empty(): text(body,L.t("The factories ended up different, but no logged event differed in these minutes."))
	else: text(body,L.f("The runs first differed at minute %d.\nFirst choice: %s\nSecond choice: %s",[int(split.minute),event(split.recorded),event(split.alternative)]))
	text(body,L.t("How chance is handled: both runs start from the same saved random state, so the same event gets the same draw in both. An event that happens in only one run has no twin."))
	text(body,L.t("What this cannot show: it is one run of each choice, from this moment, for these minutes, in this simulation. It does not show why the runs differed, what happens after the last minute, or how often the same choice would win in another week or a real workplace. Costs that land later are not in these figures."))

static func event(entry: Dictionary) -> String:
	if entry.is_empty(): return L.t("no event")
	return L.f("minute %d, %s",[int(entry.get("minute",0)),L.t(str(entry.get("text","")))])

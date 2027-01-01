extends RefCounted
## #1569 and #1584: the instructor's side of a workshop session. Shift+F8 opens a panel that nothing on the team's screen mentions: faults to
## plan, and a time without controls. While the controls are locked only the session's own bar answers.
## What came of both is shown at the review: on the debrief board, on its printed page and in the exported timeline.

const Live=preload("res://game/sim/live_exercise.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const L=preload("res://game/ui/localization.gd")
const PANEL="InstructorPanel"
const FAULTS={
	"machine":["A machine breaks down","Who saw it first, and how many minutes later did somebody act?"],
	"power":["The power fails","What did you check before you started the machines again, and who decided it?"],
	"count":["The stock count is wrong","Which promise rested on a number that nobody had counted?"],
	"late":["Deliveries on the road come later","Whom did you tell that it would be late, and how long after you knew?"],
	"away":["Someone falls ill","Which work stopped with one person, and who else could have done it?"],
}
const SIZES={"minutes":"For how many minutes","units":"How many units are missing"}
const INSTRUCTIONS={"repair":"Repair a machine that breaks, and order a part if there is none","service":"Service a machine when it is worn","buy":"Order material when an order waits for it"}

var session # the workshop bar this belongs to
var game
var prep_left: int=-1 # milliseconds of real time; -1 when nobody is preparing
var minutes: int=30
var watching: bool=false # the controls are gone and nobody has seen the result yet
var state: Label
var instruct: Button

func _init(bar) -> void:
	session=bar
	game=bar.game

## The team's part of the bar: hidden until a preparation begins.
func build(page: VBoxContainer, row: Control) -> void:
	state=Label.new()
	state.name="HandsOffState"
	state.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	page.add_child(state)
	instruct=Button.new()
	instruct.name="CrewInstructions"
	instruct.text="Instructions for the crew"
	instruct.pressed.connect(open_instructions)
	row.add_child(instruct)
	refresh()

func locked() -> bool:
	return watching and not session.expired and Live.locked(game.model.s)

func refresh() -> void:
	state.visible=prep_left>=0 and not session.one_line or watching
	instruct.visible=prep_left>=0
	if prep_left>=0:
		var seconds: int=ceili(prep_left/1000.0)
		state.text=L.f("Prepare: %02d:%02d left. Then nobody can touch the controls for %d minutes of the shift. The crew works on what you have told it.",[seconds/60,seconds%60,minutes])
	elif watching: state.text=L.f("Hands off: the crew works alone. The controls come back at minute %d.",[int(Live.data(game.model.s).hands_off[-1].until)])

func countdown() -> String:
	var seconds: int=ceili(prep_left/1000.0)
	return L.f("Prepare: %02d:%02d left",[seconds/60,seconds%60])

## Before the floor's frame. The clock stands still while the team prepares, and runs while the controls are gone.
func advance(msec: int) -> void:
	if prep_left>=0:
		game.running=false
		prep_left-=msec
		if prep_left<=0: take_controls()
	elif watching:
		if not Live.locked(game.model.s) or game.model.shift_ended(): give_back()
		else: game.running=session.get_node_or_null(PANEL)==null
	refresh()

func prepare(real_minutes: int, shift_minutes: int) -> void:
	minutes=shift_minutes
	prep_left=real_minutes*60000
	game.running=false
	refresh()

func take_controls() -> void:
	prep_left=-1
	var problem: String=Live.lock(game.model,minutes)
	if not problem.is_empty():
		game.set_status(L.t(problem))
		return
	for window in game.find_children("*","AcceptDialog",true,false):
		if not window.visible: continue
		window.hide()
		window.close_requested.emit()
	game.hud.close_panels()
	game.report_panel.hide()
	game.build_catalogue.hide()
	watching=true
	game.running=true

func give_back() -> void:
	watching=false
	Live.unlock(game.model)
	game.running=false
	game.refresh()
	refresh()
	var dialog=AcceptDialog.new()
	dialog.name="HandsOffResult"
	dialog.title="What the instructions did"
	dialog.ok_button_text="Close"
	add_text(dialog,"\n".join(window_lines(game.model,Live.data(game.model.s).hands_off[-1])),Vector2(620,140))
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(session,dialog)

static func add_text(dialog: AcceptDialog, words: String, size: Vector2) -> Label:
	var text=Label.new()
	text.text=words
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size=size
	dialog.add_child(text)
	return text

## Runs before every control and key of the game.
func input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.shift_pressed and (event.keycode==KEY_F8 or event.physical_keycode==KEY_F8):
		open_panel()
		session.get_viewport().set_input_as_handled()
	elif locked() and not allowed(event): session.get_viewport().set_input_as_handled()

## While the controls are gone: looking, and the session's own bar.
func allowed(event: InputEvent) -> bool:
	if event is InputEventMouseMotion: return event.button_mask==0
	if event is InputEventMouse: return session.panel.get_global_rect().has_point(event.position)
	# These arrive a second time as Enter and Tab (floor_camera.gd), and are judged then.
	if event is InputEventJoypadButton: return event.button_index in [JOY_BUTTON_A,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]
	if not event is InputEventKey: return false
	var focus: Control=session.get_viewport().gui_get_focus_owner()
	if focus==null or not session.panel.is_ancestor_of(focus):
		if event.pressed and event.is_action("ui_focus_next"): session.find_child("SessionBrief",true,false).grab_focus()
		return false
	return event.is_action("ui_accept") or event.is_action("ui_focus_next") or event.is_action("ui_focus_prev")

# ---------------------------------------------------------------- the team's instructions

func open_instructions() -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title="Instructions for the crew"
	dialog.ok_button_text="Close"
	dialog.get_cancel_button().hide()
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var words=Label.new()
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size=Vector2(620,0)
	var office: Dictionary=game.model.s.get(Delegation.KEY,{})
	var lead=func(role: String) -> String:
		var entry: Dictionary=office.get("roles",{}).get(role,{})
		return L.t("nobody") if entry.is_empty() else L.f("%s, up to %s",[Delegation.worker_name(game.model,int(entry.holder)),L.money(int(entry.limit))])
	words.text="\n".join([L.t("Choose what the crew does without asking you. It does nothing else while your hands are off."),
		L.f("Floor lead, who repairs and services: %s",[lead.call("floor")]),L.f("Dock lead, who orders material: %s",[lead.call("dock")]),
		L.f("Rules that order material below a stock level: %d",[office.get("rules",{}).values().filter(func(rule): return rule.on).size()])])
	body.add_child(words)
	for id in Live.INSTRUCTIONS:
		var tick=CheckBox.new()
		tick.name="Tell_"+id
		tick.text=INSTRUCTIONS[id]
		tick.button_pressed=id in Live.data(game.model.s).get("orders",[])
		tick.toggled.connect(func(on: bool): Live.instruct(game.model,id,on))
		body.add_child(tick)
	var leads=Button.new()
	leads.name="NameLeads"
	leads.text="Name the leads, their limits and the stock rules"
	leads.pressed.connect(func():
		dialog.queue_free()
		game.people_surface.show_delegation())
	body.add_child(leads)
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(session,dialog)

# ---------------------------------------------------------------- the instructor's panel

func open_panel() -> void:
	if session.get_node_or_null(PANEL)!=null: return
	game.running=false
	var dialog=AcceptDialog.new()
	dialog.name=PANEL
	dialog.title="Instructor's panel"
	dialog.ok_button_text="Close"
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(680,430)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	dialog.add_child(scroll)
	var body=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	fill_panel(body)
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(session,dialog)

func fill_panel(body: VBoxContainer, note: String="") -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var line=func(text: String) -> Label:
		var label=Label.new()
		label.text=text
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		body.add_child(label)
		return label
	var number=func(node_name: String, caption: String, low: int, high: int, value: int) -> SpinBox:
		var row=HBoxContainer.new()
		body.add_child(row)
		var label=Label.new()
		label.text=caption
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var box=SpinBox.new()
		box.name=node_name
		box.min_value=low
		box.max_value=high
		box.value=value
		box.get_line_edit().accessibility_name=caption
		row.add_child(box)
		return box
	var button=func(node_name: String, text: String, action: Callable) -> Button:
		var made=Button.new()
		made.name=node_name
		made.text=text
		made.pressed.connect(action)
		body.add_child(made)
		return made
	if not note.is_empty(): line.call(note)
	line.call(L.t("PLANNED FAULTS")+"\n"+L.t("The team meets a planned fault like any other trouble. It learns that you planned it at the review, on the last step."))
	var model=game.model
	var possible: Array=Live.possible(model) if session.pack.has("scenario") else [] # the review of a lesson shows no floor
	var kind=OptionButton.new()
	kind.name="FaultKind"
	kind.accessibility_name="Fault"
	for fault in possible: kind.add_item(L.t(FAULTS[fault][0]))
	body.add_child(kind)
	var target=OptionButton.new()
	target.name="FaultTarget"
	target.accessibility_name="What it hits"
	body.add_child(target)
	var after: SpinBox=number.call("FaultAfter",L.t("Minutes of the shift from now"),1,model.MINUTES_PER_DAY,20)
	var size: SpinBox=number.call("FaultSize","",1,Live.MAX_SIZE,1)
	var describe=func(index: int) -> void:
		var fault: Dictionary=Live.FAULTS[possible[index]]
		target.clear()
		for row in Live.targets(model,possible[index]): target.add_item(L.t(str(row[1])),int(row[0]))
		target.visible=target.item_count>0
		size.get_parent().visible=SIZES.has(fault.of)
		if SIZES.has(fault.of):
			size.get_parent().get_child(0).text=L.t(SIZES[fault.of])
			size.get_line_edit().accessibility_name=L.t(SIZES[fault.of])
			size.value=fault.size
	kind.item_selected.connect(describe)
	if possible.is_empty(): line.call(L.t("This floor cannot have a planned fault. Start a case first."))
	else: describe.call(0)
	button.call("PlanFault","Plan this fault",func():
		var problem: String=plan(possible[kind.selected],target.get_selected_id(),int(after.value),int(size.value))
		fill_panel(body,L.t("Planned.") if problem.is_empty() else L.t(problem))).disabled=possible.is_empty()
	for index in Live.data(model.s).get("faults",[]).size():
		var row: Dictionary=model.s[Live.KEY].faults[index]
		if int(row.fired)>=0: line.call(L.f("%s: arrived at minute %d",[fault_name(model,row),int(row.fired)]))
		else: button.call("TakeBack%d" % index,L.f("Take back: %s, planned for minute %d",[fault_name(model,row),int(row.at)]),func():
			withdraw(index)
			fill_panel(body))
	line.call("\n"+L.t("HANDS OFF")+"\n"+L.t("First the team tells its crew what to do alone, while the clock of the shift stands still. Then nobody can touch the controls. At the end the team sees which instruction worked and which was missing."))
	if locked():
		button.call("GiveBack","Give the controls back now",func():
			session.get_node(PANEL).queue_free()
			Live.unlock(game.model))
		return
	var time: SpinBox=number.call("PrepareMinutes",L.t("Minutes of real time to prepare"),1,30,5)
	var length: SpinBox=number.call("LockMinutes",L.t("Minutes of the shift without controls"),Live.LOOK,Live.MAX_SIZE,minutes)
	button.call("StartPreparation","Start the preparation",func():
		session.get_node(PANEL).queue_free()
		prepare(int(time.value),int(length.value))).disabled=prep_left>=0 or not session.pack.has("scenario")

## The unchanged Ghost gets the same fault, or the comparison would blame the team for the instructor's work.
func plan(fault: String, target: int, after: int, size: int) -> String:
	var problem: String=Live.plan(game.model,fault,target,after,size)
	if problem.is_empty() and game.ghost!=null: Live.plan(game.ghost,fault,target,after,size)
	return problem

func withdraw(index: int) -> void:
	if game.ghost!=null: Live.withdraw(game.ghost,Live.twin(game.ghost.s,Live.data(game.model.s).faults[index]))
	Live.withdraw(game.model,index)

func reveal() -> void:
	prep_left=-1
	watching=false
	Live.unlock(game.model)
	Live.show_team(game.model.s)
	refresh()

# ---------------------------------------------------------------- the review

static func fault_name(model, row: Dictionary) -> String:
	var hit: Array=Live.targets(model,row.fault).filter(func(option): return option[0]==int(row.target))
	return L.t(FAULTS[row.fault][0])+("" if hit.is_empty() else " (%s)" % L.t(str(hit[0][1])))

static func arrival(row: Dictionary) -> String:
	if int(row.fired)<0: return L.t("It never arrived: the shift gave it no chance.")
	var words: String=L.f("Minute %d: %s",[int(row.fired),L.dynamic(str(row.text))])
	if row.has("over"): words+="\n"+L.f("Over at minute %d.",[int(row.over)])
	elif row.fault in ["machine","power"]: words+="\n"+L.t("Not over when the review began.")
	return words

## The planned faults for the review: [what and when, what the team met, a question, the logged moment on the floor or {}].
static func fault_rows(model) -> Array:
	var events: Array=[] if Live.revealed(model.s).is_empty() else Report.event_timeline(model)
	return Live.revealed(model.s).map(func(row):
		var found: Array=events.filter(func(event): return event.minute==int(row.fired) and event.text==row.text)
		return [L.f("%s, planned for minute %d",[fault_name(model,row),int(row.at)]),arrival(row),L.t(FAULTS[row.fault][1]),found[0] if not found.is_empty() else {}])

static func told(model, row: Dictionary) -> String:
	return L.t(INSTRUCTIONS[row.id]) if row.kind=="order" else L.f("Order %s below a stock level",[L.t(model.MATERIALS[int(row.id)])])

static func window_lines(model, window: Dictionary) -> Array:
	var result: Dictionary=Live.review(model,window)
	var lines: Array=[L.f("Without controls from minute %d to %d.",[int(window.from),mini(int(window.until),int(model.s.minute))])]
	for row in result.rows:
		match row.result:
			"worked": lines.append(L.f("Worked, %d times: %s",[int(row.times),told(model,row)]))
			"refused" when int(row.times)>0: lines.append(L.f("Worked, %d times, but not for everything: %s. %s",[int(row.times),told(model,row),L.dynamic(str(row.note))]))
			"refused": lines.append(L.f("Did not work: %s. %s",[told(model,row),L.dynamic(str(row.note))]))
			_: lines.append(L.f("Not needed: %s",[told(model,row)]))
	for seen in result.missing: lines.append(L.f("Missing: nobody was told what to do about this from minute %d to %d: %s",[int(seen.first),int(seen.last),L.dynamic(str(seen.text))]))
	if result.missing.is_empty(): lines.append(L.t("No trouble lasted without an instruction."))
	return lines

## The extra rows of the debrief board: [caption, plan, outcome, Ghost, floor moment].
static func board_rows(model, ghost) -> Array:
	var rows: Array=[]
	var faults: Array=fault_rows(model)
	for index in faults.size():
		var twin: int=-1 if ghost==null else Live.twin(ghost.s,Live.revealed(model.s)[index])
		rows.append([L.t("Planned by the instructor"),faults[index][0],faults[index][1]+"\n"+faults[index][2],arrival(Live.data(ghost.s).faults[twin]) if twin>=0 else "—",faults[index][3]])
	for window in Live.data(model.s).get("hands_off",[]):
		if window.until<=model.s.minute or model.shift_ended(): rows.append([L.t("Hands off"),"—","\n".join(window_lines(model,window)),"—",{}])
	return rows

## The same for the printed page and the exported timeline: [heading, [lines]] each.
static func sections(model) -> Array:
	var parts: Array=[]
	var faults: Array=fault_rows(model)
	if not faults.is_empty(): parts.append([L.t("Faults that the instructor planned"),faults.map(func(row): return "%s. %s %s" % [row[0],row[1].replace("\n"," "),row[2]])])
	for window in Live.data(model.s).get("hands_off",[]): parts.append([L.t("Hands off"),window_lines(model,window)])
	return parts

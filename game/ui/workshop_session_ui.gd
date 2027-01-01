extends CanvasLayer
## "Run a workshop" (#65): pick a session, start its case and count down real time. When time ends the shift stops,
## the result is written to user data and no further simulated minute runs while the session is open.

const Session=preload("res://game/sim/workshop_session.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const LessonList=preload("res://game/ui/lesson_list.gd")
const ModulePlayer=preload("res://game/ui/module_player.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const Casual=preload("res://game/ui/casual_mode.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const LiveUi=preload("res://game/ui/live_exercise_ui.gd")
const NODE="WorkshopSession"
## Case sections that put safety into a session.
const SAFETY=["hazards","safety_incidents"]

var game
var pack: Dictionary
var left_msec: int
var last_msec: int
var paused: bool=false
var expired: bool=false
var step: int=0
var shares: Array=[] # milliseconds each step takes; the time plan changes them (#1759)
var changed_minutes: int=0
var step_left: int # what is left of this step; time saved by moving on early goes to the next one
var task: Label
var next_step: Button
var time_plan: Button
var clock: Label
var panel: PanelContainer
var one_line: bool=false # a page is open while the team prepares
var live: LiveUi # planned faults and the time without controls

static func open(host, chosen: Dictionary={}) -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title="Run a workshop"
	dialog.ok_button_text="Start session"
	dialog.set_meta("discards",host.has_unsaved_progress())
	dialog.dialog_hide_on_ok=false
	dialog.theme=UiTheme.build()
	host.add_child(dialog)
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var picker=OptionButton.new()
	picker.name="SessionPicker"
	picker.accessibility_name="Session pack"
	body.add_child(picker)
	var briefing=Label.new()
	briefing.name="SessionBriefing"
	briefing.custom_minimum_size=Vector2(620,230)
	briefing.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(briefing)
	var packs: Array=[]
	var add=func(entry: Dictionary):
		packs.append(entry)
		picker.add_item(entry.name)
	for index in Session.PREPARED.size(): add.call(Session.prepared(index))
	var describe=func(index: int):
		var entry: Dictionary=packs[index]
		var lines: Array=[L.f("Time limit: %d minutes, in five steps: %s.",[int(entry.minutes),", ".join(Session.STEPS.map(func(step): return L.t(step[0])))]),
			L.f("Session code %s. Teams with the same code have the same case, so their results can be compared.",[Session.code(entry)]),
			L.t("The timer may be paused." if entry.pause_allowed else "The timer cannot be paused."),L.t("Objectives:")]
		for objective in entry.objectives: lines.append("• "+L.t(str(objective)))
		lines.append(L.t("Starting replaces the current unsaved shift.") if entry.has("scenario") else L.t("The lesson opens over the shift you have now."))
		briefing.text="\n".join(lines)
	var use=func(entry: Dictionary, note: String=""):
		add.call(entry)
		picker.select(picker.item_count-1)
		describe.call(picker.selected)
		if not note.is_empty(): briefing.text=note+"\n"+briefing.text
	picker.item_selected.connect(describe)
	if chosen.is_empty(): describe.call(0)
	else: use.call(chosen)
	var files=HFlowContainer.new()
	body.add_child(files)
	var button=func(node_name: String, text: String, action: Callable):
		var made=Button.new()
		made.name=node_name
		made.text=text
		made.pressed.connect(action)
		files.add_child(made)
	button.call("AnyCase","Use any scenario…",func():
		dialog.queue_free()
		host.casual_mode.open_workshop_library("",func(entry: Dictionary): open(host,entry)).canceled.connect(func(): open(host)))
	button.call("AnyLesson","Use any method lesson…",func(): choose_lesson(dialog,use))
	button.call("OpenPack","Open session pack…",func(): Exchange.open_json(dialog,Session.MAX_BYTES,func(outcome: Dictionary):
		var checked: Dictionary=outcome if outcome.has("error") else Session.parse(outcome.text)
		if checked.has("error"): briefing.text=L.t(checked.error)
		else: use.call(checked.pack,L.f("Opened: %s.",[checked.pack.name]))))
	button.call("SavePack","Save this session pack…",func(): Exchange.save_json(dialog,"%s.json" % packs[picker.selected].id,JSON.stringify(packs[picker.selected],"\t"),func(outcome: Dictionary):
		describe.call(picker.selected)
		briefing.text=(L.t(outcome.error) if outcome.has("error") else L.t("Saved. Open this file on the other computers to give every team the same case."))+"\n"+briefing.text))
	dialog.confirmed.connect(func():
		var error: String=start(host,packs[picker.selected])
		if error.is_empty(): dialog.queue_free()
		else: briefing.text=L.t(error))
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

## Every method lesson, by topic, to use as a session (T-093).
static func choose_lesson(parent: Window, use: Callable) -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title="Use any method lesson"
	dialog.ok_button_text="Use this lesson"
	var list=ItemList.new()
	list.name="LessonPicker"
	list.accessibility_name="Use any method lesson"
	list.custom_minimum_size=Vector2(760,420)
	var lessons: Array=LessonList.lessons()
	for module in lessons: list.add_item("%s · %s · %s" % [L.t(LessonList.TOPICS[LessonList.topic(module.method_id)][0]),LessonList.short_title(module),L.f("%d min",[int(module.instructor.session_minutes)])])
	list.select(0)
	dialog.add_child(list)
	list.item_activated.connect(func(_row): dialog.get_ok_button().pressed.emit())
	dialog.confirmed.connect(func():
		var module: Dictionary=lessons[list.get_selected_items()[0]]
		use.call(Session.of_module(module,LessonList.short_title(module),"es" if L.spanish() else "en"))
		dialog.queue_free())
	Dialogs.present(parent,dialog)
	list.grab_focus()

static func start(host, entry: Dictionary) -> String:
	var checked: Dictionary=Session.parse(JSON.stringify(entry))
	if checked.has("error"): return checked.error
	if checked.pack.has("scenario"):
		var error: String=host.start_workplace_case(JSON.stringify(checked.pack.scenario))
		if not error.is_empty(): return error
	elif host.shell.is_open(): host.shell.enter_session()
	host.debrief_board.lines.clear() # what the last group wrote is not for this one
	host.debrief_board.lines_shown=false
	var old=host.get_node_or_null(NODE)
	if old!=null:
		host.remove_child(old)
		old.queue_free()
	var node=new()
	node.name=NODE
	node.game=host
	node.pack=checked.pack
	host.add_child(node)
	node.show_brief.call_deferred() # after the dialog that started the session is gone
	return ""

func _ready() -> void:
	layer=20
	# Runs before the floor, so an expired session stops the clock before a tick is taken.
	process_priority=-100
	left_msec=int(pack.minutes)*60000
	shares=Session.STEPS.map(func(row): return int(pack.minutes)*600*int(row[1]))
	step_left=share(0)
	last_msec=Time.get_ticks_msec()
	panel=PanelContainer.new()
	panel.theme=UiTheme.build()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal=Control.GROW_DIRECTION_BOTH
	panel.grow_vertical=Control.GROW_DIRECTION_BEGIN
	add_child(panel)
	var page=VBoxContainer.new()
	panel.add_child(page)
	var row=HFlowContainer.new() # more buttons than a small window has room for in one line
	page.add_child(row)
	var widen=func(): page.custom_minimum_size.x=minf(get_viewport().get_visible_rect().size.x-64.0,1500.0)
	get_viewport().size_changed.connect(widen)
	widen.call()
	task=Label.new()
	task.name="SessionTask"
	task.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	page.add_child(task)
	clock=Label.new()
	clock.name="SessionClock"
	row.add_child(clock)
	var button=func(node_name: String, text: String, action: Callable) -> Button:
		var made=Button.new()
		made.name=node_name
		made.text=text
		made.pressed.connect(action)
		row.add_child(made)
		return made
	button.call("SessionBrief","Brief",show_brief)
	if pack.has("module"): button.call("SessionLesson","Open the lesson",open_lesson)
	next_step=button.call("NextStep","Next step",func(): move_on())
	if pack.pause_allowed:
		var pause=Button.new()
		pause.name="PauseTimer"
		pause.text="Pause timer"
		pause.toggle_mode=true
		pause.toggled.connect(func(on: bool):
			paused=on
			pause.text="Resume timer" if on else "Pause timer"
			if on: game.running=false)
		row.add_child(pause)
	time_plan=button.call("TimePlanButton","Time plan",open_plan)
	button.call("EndSession","End session",confirm_end)
	live=LiveUi.new(self)
	live.build(page,row)
	panel.resized.connect(make_room)
	show_clock()

func share(index: int) -> int:
	return shares[index]

## #1759: what a trainer never cuts, whatever the time: the main point and the safety part.
static func core(entry: Dictionary) -> Array:
	var lines: Array=[L.f("The main point: %s",[L.t(str(entry.objectives[0]))])]
	var safe: bool=SAFETY.any(func(key): return entry.get("scenario",{}).has(key))
	if entry.has("module"): safe=LessonList.TOPICS[LessonList.topic(str(ModulePlayer.Module.load_file(ModulePlayer.Module.DIR+entry.module+".json").module.method_id))][0]=="Safety"
	return lines if not safe else lines+[L.t("The safety part. It is never cut, however late it is.")]

## What every step still takes. Time saved by moving on early is not needed, so it can be filled or given up.
func needed() -> Array:
	var need: Array=shares.duplicate()
	need[step]=clampi(step_left,0,need[step])
	return need

func adapt(chosen: Array, left: int) -> void:
	shares=Session.adapted(needed(),step,chosen,left)
	changed_minutes+=roundi((left-left_msec)/60000.0)
	left_msec=left
	step_left=left-shares.slice(step+1).reduce(func(sum,part): return sum+part,0)
	show_clock()

## The steps to come with their core, and what to cut or add once the trainer sets the minutes that are really left.
func open_plan() -> void:
	var dialog=ConfirmationDialog.new()
	dialog.name="TimePlan"
	dialog.title="Time plan"
	dialog.ok_button_text="Use this plan"
	dialog.theme=panel.theme
	var page=VBoxContainer.new()
	dialog.add_child(page)
	var say=func(parent: Control, node_name: String, text: String) -> Label:
		var label=Label.new()
		label.name=node_name
		label.text=text
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x=600
		parent.add_child(label)
		return label
	say.call(page,"Core",L.t("Keep in every case:")+"\n"+"\n".join(core(pack).map(func(line): return "• "+line)))
	var row=HBoxContainer.new()
	page.add_child(row)
	var caption=Label.new()
	caption.text="Minutes until you must stop"
	row.add_child(caption)
	var minutes=SpinBox.new()
	minutes.name="Minutes"
	minutes.min_value=1
	minutes.max_value=Session.MAX_MINUTES
	var before: int=ceili(left_msec/60000.0)
	minutes.value=before
	minutes.get_line_edit().accessibility_name="Minutes until you must stop"
	row.add_child(minutes)
	var verdict: Label=say.call(page,"Verdict","")
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(640,250)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	page.add_child(scroll)
	var list=VBoxContainer.new()
	list.name="Steps"
	scroll.add_child(list)
	var need: Array=needed()
	var total: int=need.slice(step).reduce(func(sum,part): return sum+part,0)
	var state: Dictionary={"chosen":[]}
	var judge=func():
		var over: int=total+state.chosen.reduce(func(sum,offer): return sum+offer.minutes*60000,0)-int(minutes.value)*60000
		verdict.text=L.f("The plan is %d min too long. Cut more, or every step gets shorter by the same share.",[roundi(over/60000.0)]) if over>Session.CLOSE else L.f("%d min to spare.",[roundi(-over/60000.0)]) if over<-Session.CLOSE else L.t("The plan fits the time.")
	var offer_again=func(_value=0.0):
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
		var gap: int=int(minutes.value)*60000-total
		var found: Array=[] if absi(gap)<=Session.CLOSE else Session.offers(need,step,gap<0)
		var ticked: Array=Session.suggest(found,gap)
		state.chosen=ticked.map(func(index): return found[index])
		for index in range(step,Session.STEPS.size()):
			say.call(list,"Step_%d" % index,L.f("%s · %d min · %s",[L.t(Session.STEPS[index][0]),roundi(need[index]/60000.0),L.t("Core of the session") if Session.ADAPT[index].core else L.t("May be shortened")])+"\n"+L.f("Always keep: %s",[L.t(Session.ADAPT[index].keep)]))
			for at in found.size():
				if found[at].step!=index: continue
				var offer: Dictionary=found[at]
				var box=CheckBox.new()
				box.name="Offer_%d" % index
				box.text=L.f("%+d min: %s",[offer.minutes,L.t(offer.text)])
				box.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
				box.custom_minimum_size=Vector2(600,44)
				box.button_pressed=at in ticked
				box.toggled.connect(func(on: bool):
					if on: state.chosen.append(offer)
					else: state.chosen.erase(offer)
					judge.call())
				list.add_child(box)
		judge.call()
	minutes.value_changed.connect(offer_again)
	offer_again.call()
	say.call(page,"Teams",L.t("Set fewer minutes to see what to cut, or more to see what to add. If teams compare results, use the same plan on every computer."))
	dialog.confirmed.connect(func():
		minutes.apply()
		if not expired: adapt(state.chosen,left_msec if int(minutes.value)==before else int(minutes.value)*60000)
		dialog.queue_free())
	Dialogs.present(self,dialog)
	minutes.get_line_edit().grab_focus()

## The next of the five steps, when its time comes or when the trainer moves on. The last one shows the debrief board.
func move_on() -> void:
	if step>=Session.STEPS.size()-1: return
	step+=1
	step_left+=share(step)
	if step==1 and pack.has("module"): open_lesson()
	if step==Session.STEPS.size()-1: show_board()
	show_clock()

func open_lesson() -> void:
	if game.get_node_or_null("ModulePlayer")==null: ModulePlayer.open(game,pack.module)

## Plan beside Ghost for the group to talk about; a lesson has no shift to compare.
func show_board() -> void:
	game.running=false
	live.reveal()
	if not pack.has("scenario"): # a lesson: everybody writes one line
		game.debrief_board.open_class([],game.debrief_board.hide,"lines")
		return
	if game.ghost==null: game.set_status(Insights.comparison(game.model,null)) # the group has removed it: say why no board opens
	else: game.debrief_board.open()

## What a learner needs before the first decision (T-094): the story, what is known in advance, and the objectives.
static func brief(entry: Dictionary) -> String:
	var lines: Array=[]
	var scenario: Dictionary=entry.get("scenario",{})
	if not scenario.is_empty():
		var story: String=str(scenario.get("brief",""))
		for case in Casual.built_in_cases():
			if story.is_empty() and str(case[1]).get_file()==entry.id: story=str(case[2])
		if not story.is_empty(): lines.append(L.t(story))
		lines.append(L.f("You start with %s and %d orders. The first is due at minute %d.",[L.money(int(scenario.cash)),scenario.orders.size(),int(scenario.orders.map(func(order): return order.due).min())]))
		for row in scenario.stations+scenario.get("workers",[]):
			for key in ["outages","incident_absences","absences"]:
				for span in row.get(key,[]):
					if span is Array and span.size()==2: lines.append(L.f("Known in advance: %s is not available from minute %d to %d.",[L.t(str(row.get("name",Casual.Model.TYPES[int(row.get("kind",0))]))),int(span[0]),int(span[1])]))
	lines.append(L.t("Objectives:"))
	for objective in entry.objectives: lines.append("• "+L.t(str(objective)))
	return "\n".join(lines)

func show_brief() -> void:
	game.running=false
	var dialog=AcceptDialog.new()
	dialog.name="SessionBriefPage"
	dialog.title=L.t(str(pack.name))
	dialog.ok_button_text="Close"
	dialog.exclusive=false # it may stay open beside the floor, and never stands in the way of "Time is up"
	dialog.theme=panel.theme
	var text=Label.new()
	text.text=brief(pack)
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size=Vector2(560,180)
	dialog.add_child(text)
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(self,dialog)

func _process(_delta: float) -> void:
	var now: int=Time.get_ticks_msec()
	advance(now-last_msec)
	last_msec=now
	yield_to_page()

func make_room() -> void:
	game.session_panels.place_board() # it ends where this bar begins
	game.build_catalogue.offset_bottom=-panel.size.y if one_line else 0.0 # it fills the window
	lift_floor(panel.size.y)

## #62: the bottom row of the floor stands on the bar: the alerts, the ticket, the map and the crew stay in sight.
func lift_floor(height: float) -> void:
	if game.hud.bar_height==height: return
	game.hud.bar_height=height
	game.hud.layout(game.hud.compact,game.hud.text_extra)

func _exit_tree() -> void:
	game.build_catalogue.offset_bottom=0.0
	lift_floor(0.0)

## #62: a page that reaches down to this bar owns the place, as it does over the floor's own controls. The time runs on. While nobody can touch
## the controls the bar stays, because it is all that can be pressed then.
## While the team prepares it stays too, as one line under the page: a deadline that nobody sees is no deadline.
func yield_to_page() -> void:
	var pages: Array=(game.hud.dock_panels()+[game.build_catalogue]).filter(func(page): return page.visible)
	var short: bool=live.prep_left>=0 and not pages.is_empty()
	if short!=one_line:
		one_line=short
		for part in clock.get_parent().get_children(): part.visible=not short or part==clock or part.name=="PauseTimer"
		live.refresh()
		if not expired: show_clock()
	# In a small window the floor needs the lines: while the team prepares or only looks on, that stands here instead of the step.
	task.visible=not one_line and not (low() and live.state.visible)
	panel.visible=live.locked() or live.prep_left>=0 or not pages.any(func(page): return page.get_global_rect().intersects(panel.get_global_rect()))

func _input(event: InputEvent) -> void:
	live.input(event)

func advance(msec: int) -> void:
	if expired or paused:
		game.running=false
		return
	live.advance(msec)
	left_msec=maxi(0,left_msec-msec)
	step_left-=msec
	while step_left<=0 and step<Session.STEPS.size()-1: move_on()
	show_clock()
	if left_msec==0: expire()

func low() -> bool: return UiTheme.compact_window(UiTheme.window_pixels(get_window()))

func show_clock() -> void:
	var seconds: int=ceili(left_msec/1000.0)
	clock.text=L.f("Workshop %s · %02d:%02d left",[Session.code(pack),seconds/60,seconds%60])
	if low(): clock.text=L.f("%02d:%02d left",[seconds/60,seconds%60]) # beside the buttons in one row; the code begins the line below
	if one_line: clock.text=live.countdown()+" · "+L.f("workshop %02d:%02d",[seconds/60,seconds%60])
	var here: int=ceili(maxi(0,step_left)/1000.0)
	task.text=L.f("Step %d of %d · %s · %02d:%02d",[step+1,Session.STEPS.size(),L.t(Session.STEPS[step][0]),here/60,here%60])+"\n"+L.t(Session.STEPS[step][2])
	if low(): task.text=L.f("Workshop %s",[Session.code(pack)])+" · "+task.text.replace("\n"," · ")
	next_step.disabled=step>=Session.STEPS.size()-1 or expired

func expire() -> void:
	expired=true
	live.prep_left=-1 # nobody can take the controls any more
	live.refresh()
	time_plan.disabled=true
	game.running=false
	game.refresh()
	var outcome: Dictionary=Session.result(pack,game.model)
	if changed_minutes!=0: outcome.changed_minutes=changed_minutes # teams with the same code had different times
	var text: String=JSON.stringify(outcome,"\t")
	var path: String="user://workshop-result-%s.json" % outcome.code
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file!=null: file.store_string(text)
	clock.text=L.f("Workshop %s · time is up",outcome.code)
	var dialog=AcceptDialog.new()
	dialog.name="SessionResult"
	dialog.title="Time is up"
	dialog.ok_button_text="Close"
	dialog.theme=panel.theme
	dialog.dialog_text=L.f("Tries kept in the lesson: %d.",[outcome.attempts.size()]) if pack.has("module") else L.f("Minute %d: %d delivered, %d on time, %d orders still open, cash %s.",[outcome.minute,outcome.delivered,outcome.on_time,outcome.open_orders,L.money(outcome.cash)])
	if file==null: dialog.dialog_text+="\n"+L.t("The result could not be written. Save it with the button below.")
	dialog.add_button("Save result file…",true,"save")
	dialog.custom_action.connect(func(_action): Exchange.save_json(dialog,"workshop-result.json",text,func(_saved): pass))
	add_child(dialog)
	if pack.has("scenario"): dialog.confirmed.connect(show_board)
	dialog.popup_centered()

func confirm_end() -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title="End session"
	dialog.dialog_text="End the workshop? The timer goes. The shift stays on the floor, and the debrief board opens to talk about it." if pack.has("scenario") else "End the workshop? The timer goes. What was answered in the lesson stays."
	dialog.theme=panel.theme
	add_child(dialog)
	dialog.confirmed.connect(func():
		queue_free()
		show_board()) # after it, so the board takes the place of this bar
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

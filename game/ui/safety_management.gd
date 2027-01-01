extends "res://game/ui/desk_page.gd"
## The SAFETY MANAGEMENT page of the Safety and quality desk: one tab per safety feature.
## To add a tab, write game/ui/safety_tabs/<name>.gd (extends RefCounted, `const TITLE`, and
## `func build(ui, lines: Array) -> void` that appends report lines and adds controls through `ui`)
## and add its preload to TABS. A tab keeps its own selections in member variables; it is created once.

const RefusalAdvice=preload("res://game/ui/refusal_advice.gd")
const TABS=[
	preload("res://game/ui/safety_tabs/authorised_work.gd"),
	preload("res://game/ui/safety_tabs/resource_recovery.gd"),
	preload("res://game/ui/safety_tabs/psychosocial.gd"),
	preload("res://game/ui/safety_tabs/ergonomics.gd"),
	preload("res://game/ui/safety_tabs/drills.gd"),
	preload("res://game/ui/safety_tabs/walk.gd"),
	preload("res://game/ui/safety_tabs/event_chain.gd"),
	preload("res://game/ui/safety_tabs/team_exercise.gd"),
	preload("res://game/ui/safety_tabs/control_trial.gd"),
	preload("res://game/ui/safety_tabs/worker_ideas.gd"),
]

var tabs: Array=TABS.map(func(script): return script.new())
var tab: int=0
## What the last action on this page caused, shown until the next one.
var result: Array=[]

func open_walk() -> void:
	for index in tabs.size(): if tabs[index].TITLE=="Safety walk": open(index)

func open_drills() -> void:
	for index in tabs.size(): if tabs[index].TITLE=="Emergency drills": open(index)

func open(index: int=tab) -> void:
	if index!=tab: result=[]
	tab=index
	for entry in tabs:
		if entry.has_method("prepare"): entry.prepare(self)
	begin("SAFETY MANAGEMENT","safety_management")
	var lines: Array=[L.f("SAFETY MANAGEMENT · %s",L.t(tabs[tab].TITLE)),
		L.t("Anyone can stop work for danger. Stopping needs no authorisation, no certificate and nobody's permission: stop, get clear, then report it.")]
	if not result.is_empty():
		lines.append_array(["",L.t("WHAT JUST HAPPENED")]+result.map(func(line): return "  "+line)+[""])
	# The open tab's own actions come first: below ten tab buttons they were off the screen.
	tabs[tab].build(self,lines)
	link(L.t("Stop work or report a danger"),func(): main.operations_desk.show_reports())
	for i in tabs.size():
		var button: Button=link(("● " if i==tab else "")+L.t(tabs[i].TITLE),open.bind(i))
		# Sunk like the open filter in the alert inbox: greyed out, the open tab looked unavailable.
		button.toggle_mode=true
		button.set_pressed_no_signal(i==tab)
	link(L.t("Safety and quality desk"),func(): main.operations_desk.open_desk())
	finish(lines)

## A one-line text box among the links; `placeholder` says what goes in it.
func field(placeholder: String, text: String, changed: Callable) -> LineEdit:
	var box=LineEdit.new()
	box.placeholder_text=placeholder
	box.tooltip_text=placeholder
	box.text=text
	box.max_length=40
	box.text_changed.connect(changed)
	main.report_links.add_child(box)
	return box

## Run a model action, keep its answer on the page and rebuild the tab.
func say(message: String, refused: bool, extra: Array=[]) -> void:
	result=[RefusalAdvice.add(L.dynamic(message)) if refused else L.dynamic(message)]+extra
	if refused: main.refuse(L.dynamic(message))
	else: main.set_status(L.dynamic(message))
	main.session_panels.show_result("") # this page shows its own answer at the top
	main.refresh()
	open()

extends "res://tests/test_case.gd"
## #115: pinned root-cause evidence keeps stable event identity after the 320-event log rotates.

const Model=preload("res://game/sim/simulation.gd")
const Events=preload("res://game/sim/shift_events.gd")
const Rca=preload("res://game/sim/rca_evidence.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const L=preload("res://game/ui/localization.gd")

var game

func links() -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion())

func press(prefix: String) -> void:
	for button in links():
		if button.text.begins_with(prefix):
			button.pressed.emit()
			return
	check(false,"link '%s' is offered; have %s" % [prefix,str(links().map(func(button): return button.text))])

func run() -> void:
	L.install()
	L.select_locale("en")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.model=Model.new()
	game.model.start_business(1)
	var model=game.model
	model.s.minute=10
	Events.append(model.s,"Order A waits for a missing kit.",0)
	Events.append(model.s,"Supervisor noted the kit shortage on A.",0)
	Events.append(model.s,"Machine outage on the saw.",1)
	var h: Array=model.s.event_history.slice(-3)
	var first: int=h[0].id
	check(h[1].id==first+1 and h[2].id==first+2 and h[0].minute==h[1].minute,"two events in one minute have distinct stable ids")
	check(Rca.pin(model,h[2].id,"The outage delayed A",0).contains("different order"),"a machine outage on another order is not evidence for A")
	check(Rca.pin(model,h[0].id,"A is late because its kit is missing",0)=="" and model.s[Rca.KEY].size()==1,"the shortage event pins")
	check(Rca.pin(model,h[0].id,"again",0).contains("already") and Rca.pin(model,99,"x").contains("no longer"),"duplicates and unknown ids are refused")
	check(Rca.pin(model,h[1].id,"  ",0).contains("hypothesis"),"a pin needs a stated hypothesis")
	model.s.minute=500
	for i in 321: Events.append(model.s,"Later event %d." % i)
	check(model.s.event_history.size()==Events.LIMIT and Rca.find_event(model,first).is_empty(),"the original row has rotated out of the log")
	var row: Dictionary=model.s[Rca.KEY][0]
	var st: Dictionary=Rca.status(model,row)
	check(not st.live and st.order_exists and row.text=="Order A waits for a missing kit." and row.minute==10 and row.event_id==first,"the pin still holds the exact original evidence")
	check(Rca.pin(model,first+1,"second",0).contains("no longer"),"an event that has rotated cannot be pinned late")
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(model.s))
	check(copy.state_problem().is_empty() and Rca.valid(copy.s) and copy.s[Rca.KEY][0].event_id==first,"it survives save and reload: %s" % copy.state_problem())
	model.s.jobs[0].name="Renamed"
	check(not Rca.status(model,row).order_exists,"a navigation target that changed is reported, not silently followed")
	model.s[Rca.KEY][0].event_id=0
	check(not Rca.valid(model.s),"a pin without a real event id is invalid")
	# The screen: pin from the event log, read it, change language.
	game.model=Model.new()
	game.model.start_business(1)
	game.model.s.minute=5
	Events.append(game.model.s,"Order C waits for a missing kit.",2)
	game.report_dialogs.show_shift_event_log()
	press("Pin as evidence")
	check(game.model.s.get(Rca.KEY,[]).size()==1,"the event log pins the event")
	press("Root-cause evidence")
	check(game.report_text.text.contains("not a proven cause") and game.report_text.text.contains("Order C waits for a missing kit.") and game.report_text.text.contains("still in the log"),"the evidence page shows the hypothesis and the event")
	# ACC-1122: a seeded fault (a broken machine) is traced from its own logged event, through the A3, back to the order.
	game.model=Model.new()
	game.model.start_business(1)
	var floor_model=game.model
	floor_model.s.minute=5
	floor_model.s.stations[0].wear=floor_model.FAILURE_WEAR   # the seeded cause: a worn machine
	floor_model.finish_station_batch(0,floor_model.s.jobs[2])
	var fault: Dictionary=floor_model.s.event_history.back()
	check(floor_model.s.stations[0].broken and int(fault.order)==2 and fault.text.contains("failed after completing"),"the simulation itself logs the fault against order C")
	floor_model.log_event("Unrelated: the saw was oiled.")
	game.report_dialogs.show_shift_event_log()
	press("Pin as evidence: 08:05, "+fault.text.left(20))
	press("Root-cause evidence")
	press("Start an A3")
	press("Add evidence")
	check(floor_model.s.projects.size()==1 and floor_model.s.projects[0].evidence.size()==1 and floor_model.s.projects[0].evidence[0].ref.contains(fault.text.left(30)),"the picked event is in the A3")
	check(links().all(func(button): return not button.text.begins_with("Add evidence")),"the same event is not offered twice")
	ProjectPanel.show_project(game.report_dialogs,func(): return game.model,0)
	var inputs: Array=game.report_links.get_children().filter(func(node): return node is LineEdit and not node.is_queued_for_deletion() and node.text.contains(fault.text.left(30)))
	check(inputs.size()==1,"the A3 current-condition page lists the event as evidence")
	press("Open the pinned events")
	check(game.report_text.text.contains(fault.text.left(30)),"the analysis opens the events again")
	press("Open order #03")
	check(game.model.state_problem().is_empty(),game.model.state_problem())
	L.select_locale("es")
	game.report_dialogs.show_rca_evidence()
	check(not game.report_text.text.contains("ROOT-CAUSE") and game.report_text.text.contains("causa"),"the page is in Spanish")
	L.select_locale("en")
	if failures.is_empty(): print("PASS: root-cause evidence survives log rotation with stable identity (ACC-761, %d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

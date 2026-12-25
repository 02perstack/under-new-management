extends "res://tests/test_case.gd"
## #445: the Safety management page in the real game (main.tscn), opened from the Game menu's desk and driven
## by its visible controls. Later tabs add their own block here or reuse press()/page()/open_tab().
const Model=preload("res://game/sim/simulation.gd")
const SafetyWalk=preload("res://game/sim/safety_walk.gd")
const Authority=preload("res://game/sim/safety_authority.gd")
const OperationsUI=preload("res://game/ui/operations_ui.gd")
const L=preload("res://game/ui/localization.gd")

var game

func links() -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion())

## Presses the first enabled link whose label starts with `prefix`; a missing link is a failure.
func press(prefix: String) -> bool:
	for button in links():
		if button.text.begins_with(prefix) and not button.disabled:
			button.pressed.emit()
			return true
	check(false,"link '%s' is offered; have %s" % [prefix,str(links().map(func(button): return button.text))])
	return false

## Cycles a "… (change)" link until a link reading exactly `label` is shown.
func choose(prefix: String, label: String) -> void:
	for attempt in 40:
		if links().any(func(button): return button.text==label): return
		if not press(prefix): return
	check(false,"'%s' can be chosen" % label)

func fill(placeholder: String, text: String) -> void:
	for node in game.report_links.get_children():
		if node is LineEdit and not node.is_queued_for_deletion() and node.placeholder_text==placeholder:
			node.text=text
			node.text_changed.emit(text)
			return
	check(false,"text box '%s' is offered" % placeholder)

func page() -> String:
	return game.report_text.text

## From the Game menu entry to one tab of Safety management.
func open_tab(title: String) -> void:
	game.operations_desk.open_desk()
	press(L.t("Safety management"))
	if links().any(func(button): return button.text.begins_with(title)): press(title)

func run() -> void:
	L.install()
	L.select_locale("en")
	L.select_locale("es")
	for line in ["Ola from Ola added. Not on site until signed in.", "Ola signed in.", "Ola signed out.", "Ola is authorised for Ola at Ola.", "Authorisation withdrawn by Ola."]:
		check(L.dynamic(line)!=line,"an action result shows in Spanish: "+line)
	L.select_locale("en")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.model=Model.new()
	game.model.start_business(1)
	game.ghost=game.model.copy_model()
	game.model.tick()
	game.refresh()
	authorised_work()
	maintenance_board()
	review_findings()
	if failures.is_empty():
		print("PASS: safety management page: authorised work (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

## ACC-4043 (#445): the maintenance board says why a repair may not start and leads to the page that settles it.
func maintenance_board() -> void:
	var m=Model.new()
	m.start_business(1)
	m.s.supply.spares=1
	m.s.stations[0].broken=true
	game.model=m
	game.refresh()
	OperationsUI.maintenance_report(game,0)
	check(game.report_text.text.contains("lock it off") and game.report_text.text.contains("No safety professional has checked this line."),"ACC-5732: the maintenance page says to stop, isolate and lock off first: "+game.report_text.text)
	check(links().any(func(button): return button.text=="Start repair · 1 spare part") and not links().any(func(button): return button.text=="Authorised work"),"without records the board offers the repair as before")
	m.s.stations[0].authorised_service=true
	OperationsUI.maintenance_report(game,0)
	check(page().contains("nobody is authorised for it") and not links().any(func(button): return button.text.begins_with("Start repair")),"the board gives the reason instead of the repair: "+page())
	press("Authorised work")
	check(page().contains("WHO MAY DO THIS · Stored energy at %s" % m.station_name(m.s.stations[0])),"the link opens the page on this machine and this work: "+page())
	choose("Person:","Person: %s (change)" % str(m.s.workers[0].name))
	press("Authorise %s for this work" % str(m.s.workers[0].name))
	OperationsUI.maintenance_report(game,0)
	press("Start repair · 1 spare part")
	check(int(m.s.stations[0].service_left)>0,"with an authorised person the repair starts from the board")

func authorised_work() -> void:
	var m=game.model
	var workers: Array=m.s.workers
	var kind: int=int(m.s.stations[0].kind)
	var machine: String=m.station_name(m.s.stations[0])
	workers[0].skills=[kind]
	workers[1].skills=[]
	open_tab("Authorised work")
	var text: String=page()
	check(text.contains("SAFETY MANAGEMENT · Authorised work"),"the page opens from the desk")
	check(text.contains("Anyone can stop work for danger") and text.contains("nobody's permission"),"stopping for danger needs no permission")
	check(text.contains("Draft, not reviewed by a qualified person"),"unsourced safety content is labelled draft")
	check(text.contains("a repair or service there starts only while someone here is competent and authorised") and text.contains("does not stop machines"),"the page says what the record does and does not do")
	var first: String=str(workers[0].name)
	check(text.contains("%s (employee) · attendance: yes · competence: yes · authorisation: no" % first),"the three answers are apart for a competent employee")
	check(text.contains("%s (employee) · attendance: yes · competence: no · authorisation: no" % str(workers[1].name)),"and for one without the skill")

	# Blocked, with the next step; nothing in the game changes.
	choose("Person:","Person: %s (change)" % first)
	press("Try to start work: "+first)
	check(page().contains("Work blocked") and page().contains("not authorised"),"unauthorised work is blocked with the reason")
	check(page().contains("What to do next: ask another employee"),"the refusal says what to do next")
	choose("Person:","Person: %s (change)" % str(workers[1].name))
	press("Try to start work: ")
	check(page().contains("A signature cannot replace competence"),"a competence refusal teaches that a signature is not enough")
	press("Authorise ")
	check(Authority.data(m).permits.is_empty() and page().contains("no recorded competence"),"nobody without competence can be authorised")

	# Authorise with a named signer, start, withdraw with a named signer.
	choose("Person:","Person: %s (change)" % first)
	var signer: String=str(workers[2].name)
	choose("Signer:","Signer: %s (change)" % signer)
	check(not links().any(func(b): return b.text=="Signer: %s (change)" % first),"nobody is offered as their own signer")
	press("Authorise %s for this work" % first)
	check(Authority.data(m).permits.size()==1 and int(Authority.data(m).permits[0].by)==2,"the record holds the chosen signer")
	check(page().contains("authorisation: yes, signed by %s at minute" % signer),"the signer is named on the board")
	press("Try to start work: "+first)
	check(page().contains("Work may start"),"present, competent and authorised work may start")
	press("Work: ")
	press("Try to start work: "+first)
	check(page().contains("Work blocked"),"authorisation for one kind of work does not cover another")
	for turn in Authority.WORK_KINDS.size()-1: press("Work: ")
	press("Withdraw %s's authorisation" % first)
	check(Authority.data(m).permits.is_empty() and page().contains("Authorisation withdrawn by %s." % signer),"withdrawal names who signed it")

	# A contractor: added, blocked until signed in, then blocked until authorised.
	press("Add contractor")
	check(Authority.data(m).contractors.is_empty() and page().contains("Give the contractor's name and company"),"a contractor needs a name and company")
	fill("Contractor's name","Ola")
	fill("Contractor's company","Brightline Electrical")
	choose("Company vouches for:","Company vouches for: %s (change)" % L.t(m.TYPES[kind]))
	press("Add contractor")
	check(Authority.data(m).contractors.size()==1,"the contractor is on the list")
	check(page().contains("Ola (contractor, Brightline Electrical) · attendance: no · competence: yes · authorisation: no"),"the three answers are apart for a contractor")
	choose("Person:","Person: Ola (change)")
	press("Try to start work: Ola")
	check(page().contains("sign them in when they arrive"),"an absent contractor is told to sign in")
	press("Sign Ola in")
	press("Try to start work: Ola")
	check(page().contains("Ola is competent but not authorised"),"on site and competent is still not authorised")
	press("Authorise Ola for this work")
	press("Try to start work: Ola")
	check(page().contains("Work may start"),"an authorised contractor may start")

	# Records that name a machine or a worker by position stay safe.
	check(Model.valid_systems(m.s),"the state the page made is a valid save")
	Authority.drop_worker(m.s,int(Authority.data(m).permits[0].by))
	check(Authority.data(m).permits.is_empty(),"a signer who leaves the floor takes their signatures with them")
	check("safety_authority" in preload("res://game/sim/site_market.gd").FLOOR_KEYS,"each site keeps its own authorisation record")

	L.select_locale("es")
	open_tab(L.t("Authorised work"))
	check(page().contains("Cualquiera puede parar el trabajo"),"the page is in Spanish")
	L.select_locale("en")

func business():
	var m=Model.new()
	m.start_business(1)
	m.s.cash=500000
	for worker in m.s.workers: worker.skills=m.s.stations.map(func(station): return int(station.kind))
	return m

func grant(m, station: int) -> void:
	Authority.authorise(m,{"type":"worker","index":0},station,"guarding",1)
	check(Authority.permit_index(m,{"type":"worker","index":0},station,"guarding")>=0,"setup: authorised on machine %d" % station)

## Review of PR #1256: permits name machines by position, so they must follow layout changes.
func review_findings() -> void:
	var m=business()
	var placed: bool=false
	for y in m.site_height():
		for x in m.site_width():
			if not placed: placed=m.place(int(m.s.stations[0].kind),Vector2i(x,y)).begins_with("Layout updated")
	check(placed,"setup: a machine was bought")
	grant(m,m.s.stations.size()-1)
	check(m.undo_layout()=="Layout change undone.","setup: the purchase is undone")
	check(Authority.data(m).permits.is_empty() and Model.valid_systems(m.s),"1: undoing a purchase drops its machine's permits and the save stays valid")

	m=business()
	var bought: int=m.s.stations.size()
	for spot in m.site_width()*m.site_height():
		if m.s.stations.size()==bought: m.place(int(m.s.stations[0].kind),Vector2i(spot%m.site_width(),floori(float(spot)/m.site_width())))
	grant(m,0)
	grant(m,bought)
	preload("res://game/sim/people.gd").floor_walk(m,bought)
	SafetyWalk.start(m)
	SafetyWalk.note(m,bought,"layout","Items in the aisle")
	var recorded: Dictionary=m.station_records()
	for turn in 2:
		check(m.undo_layout()=="Layout change undone." and Authority.data(m).permits.size()==1 and m.s.floor_walks.is_empty() and m.s.safety_walk.notes.is_empty(),"6: undoing a purchase takes its machine's records along")
		check(m.redo_layout()=="Layout change redone." and m.station_records()==recorded and Model.valid_systems(m.s),"6: redo brings back its permit, visit and note")
	Authority.data(m).permits.clear()
	m.undo_layout()
	check(m.redo_layout()=="Layout change redone." and Authority.data(m).permits.is_empty() and m.s.floor_walks.size()==1,"6: redo brings back what was recorded at the last undo, not an older copy")
	m.undo_layout()
	grant(m,1)
	check(m.redo_layout()=="Layout change redone." and Authority.permit_index(m,{"type":"worker","index":0},1,"guarding")>=0 and m.s.floor_walks.size()==1,"6: a permit signed in between is kept, and the untouched records still come back")
	m.undo_layout()
	m.s.workers.pop_back()
	check(m.redo_layout()=="Layout change redone." and m.s.floor_walks.is_empty(),"6: records that name people by position do not come back to another crew")

	m=business()
	grant(m,1)
	var count: int=m.s.stations.size()
	var message: String=preload("res://game/sim/site_market.gd").start_move(m,"mill",[0,2])
	check(m.s.stations.size()==count-2,"2: a move selling two machines is not stopped halfway by a permit: "+message)
	check(Authority.data(m).permits.size()==1 and int(Authority.data(m).permits[0].station)==0,"2: the kept machine's permit follows it")

	m=business()
	var dismantled: String=m.dismantle_station(0)
	check(dismantled.begins_with("Dismantled"),"setup: Cutting dismantled: "+dismantled)
	grant(m,0)
	check(m.undo_layout()=="Layout change undone.","setup: the dismantling is undone")
	check(Authority.data(m).permits.size()==1 and int(Authority.data(m).permits[0].station)==1,"4: the permit still names Assembly after undo")
	check(m.redo_layout()=="Layout change redone." and int(Authority.data(m).permits[0].station)==0,"4: and after redo")

	m=business()
	grant(m,0)
	grant(m,1)
	preload("res://game/sim/people.gd").floor_walk(m,0)
	SafetyWalk.start(m)
	SafetyWalk.note(m,0,"layout","Items in the aisle")
	var records: Dictionary=m.station_records()
	check(records.floor_walks.size()==1 and records.safety_walk.notes.size()==1,"setup: the machine has a visit and a note")
	for turn in 2:
		check(m.dismantle_station(0).begins_with("Dismantled") if turn==0 else m.redo_layout()=="Layout change redone.","setup: the machine goes")
		check(Authority.data(m).permits.size()==1 and m.s.floor_walks.is_empty(),"5: its records go with it")
		check(m.undo_layout()=="Layout change undone." and m.station_records()==records,"5: undo brings back its permit, visit and note")
	m.dismantle_station(0)
	grant(m,1)
	check(m.undo_layout()=="Layout change undone." and Authority.data(m).permits.size()==2 and Authority.permit_index(m,{"type":"worker","index":0},2,"guarding")>=0 and m.s.floor_walks.size()==1,
		"5: a permit signed after the dismantling is kept, and the untouched records still come back")
	m.dismantle_station(0)
	m.s.workers.pop_back()
	check(m.undo_layout()=="Layout change undone." and m.s.floor_walks.is_empty(),"5: records that name people by position do not come back to another crew")

	m=business()
	grant(m,0)
	var holder: Dictionary={"type":"worker","index":0}
	check(Authority.check(m,holder,0,"guarding").allowed,"setup: work may start before the stop")
	preload("res://game/sim/safety_incidents.gd").hold(m.s.stations[0],"report",1)
	var row: Dictionary=Authority.check(m,holder,0,"guarding")
	check(not row.allowed and row.reason.contains("stopped for a danger"),"3: an open danger stop blocks the start and says why")
	preload("res://game/sim/safety_incidents.gd").release(m.s.stations[0],"report")

	game.model=m
	game.ghost=m.copy_model()
	game.refresh()
	L.select_locale("es")
	preload("res://game/sim/safety_incidents.gd").hold(m.s.stations[0],"report",1)
	open_tab(L.t("Authorised work"))
	press("Intentar empezar el trabajo")
	check(page().contains("Trabajo bloqueado.") and page().contains("parada por un peligro") and not page().contains("Work blocked"),"low: the refusal is in Spanish: "+page().left(700))
	L.select_locale("en")
	preload("res://game/sim/safety_incidents.gd").release(m.s.stations[0],"report")

	m.s.workers[0].departed=0
	open_tab("Authorised work")
	press("Withdraw %s's authorisation (left the company)" % str(m.s.workers[0].name))
	check(Authority.data(m).permits.is_empty(),"5: a departed holder's authorisation can be withdrawn")

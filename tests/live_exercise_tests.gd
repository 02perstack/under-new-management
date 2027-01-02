extends "res://tests/test_case.gd"
## ACC-6100 (#1569) and ACC-6101 (#1584): faults that an instructor plans arrive as ordinary trouble and are named at the review;
## without controls the crew does what it was told, and the review says what worked and what nobody had been told.

const Model=preload("res://game/sim/simulation.gd")
const Live=preload("res://game/sim/live_exercise.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")
const Session=preload("res://game/sim/workshop_session.gd")
const Ui=preload("res://game/ui/workshop_session_ui.gd")
const LiveUi=preload("res://game/ui/live_exercise_ui.gd")
const DebriefBoard=preload("res://game/ui/debrief_board.gd")
const SessionDebrief=preload("res://game/ui/session_debrief.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	for fault in Live.FAULTS: arrives(fault)
	refused()
	instructions()
	await session()
	if failures.is_empty(): print("PASS: planned faults arrive as ordinary trouble, the crew works alone on its instructions, and the review names both.")
	quit(0 if failures.is_empty() else 1)

func shop() -> Model:
	var made: Dictionary=ScenarioIo.parse(FileAccess.get_file_as_string("res://Training/rush-order.json"))
	check(not made.has("error"),"the case opens: "+str(made.get("error","")))
	return made.model

func tick(model, minutes: int) -> void:
	for minute in minutes: model.tick()

func saved(model, when: String) -> void:
	var state=JSON.parse_string(JSON.stringify(model.s))
	check(Model.broken_system(preload("res://game/sim/save_validation.gd").normalize(state)).is_empty() and model.state_problem().is_empty(),"%s: the game can be saved: %s %s" % [when,Model.broken_system(state),model.state_problem()])

## Every fault of the list happens on a real floor, at its minute or as soon as it can, in the words of ordinary trouble.
func arrives(fault: String) -> void:
	var model=shop()
	var target: int=-1
	for option in Live.targets(model,fault):
		target=option[0]
		if fault!="count" or int(model.s.supply.stock[target])>0: break
	if fault=="late": check(model.buy_material(0).contains("Arrival"),"a delivery is on the road")
	var due: Array=model.s.supply.incoming.map(func(delivery): return int(delivery.arrival))
	check(fault in Live.possible(model),"%s is possible here" % fault)
	check(Live.plan(model,fault,target,4,Live.FAULTS[fault].size)=="","%s can be planned" % fault)
	var row: Dictionary=model.s[Live.KEY].faults[0]
	tick(model,3)
	check(int(row.fired)<0 and Live.revealed(model.s).is_empty(),"%s waits for its minute" % fault)
	var stock: int=int(model.s.supply.stock[maxi(target,0)])
	model.tick()
	if fault=="machine":
		for minute in 60: if int(row.fired)<0: model.tick()
	check(int(row.fired)>=int(row.at) and str(model.s.event_history.filter(func(event): return int(event.id)==int(row.event))[0].text)==row.text,"%s arrived and its line is in the log: %s" % [fault,row])
	for event in model.s.event_history: check(not str(event.text).to_lower().contains("planned") and not str(event.text).to_lower().contains("instructor") and not str(event.text).contains("scheduled"),"%s: the log keeps the secret: %s" % [fault,event.text])
	check(Live.revealed(model.s).is_empty(),"%s: nothing is shown before the review" % fault)
	match fault:
		"machine": check(model.s.stations.any(func(station): return int(station.kind)==target and station.get("broken",false)),"the machine is broken")
		"power": check(model.UtilityInterruption.open_outage(model.s),"the power is off")
		"count": check(int(model.s.supply.stock[target])<=stock-1,"the shelf holds less")
		"late": check(int(model.s.supply.incoming[0].arrival)==due[0]+45,"the delivery comes 45 minutes later")
		"away": check(not model.within_worker_calendar(model.s.workers[target]),"the person is away")
	saved(model,fault)
	tick(model,20)
	saved(model,fault+" after 20 minutes")
	Live.show_team(model.s)
	check(LiveUi.fault_rows(model).size()==1 and LiveUi.fault_rows(model)[0][1].contains(L.dynamic(str(row.text))),"the review tells what arrived: %s" % [LiveUi.fault_rows(model)])

func refused() -> void:
	var model=shop()
	check(Live.plan(model,"meteor",0,5,0)!="" and Live.plan(model,"machine",99,5,0)!="" and Live.plan(model,"power",-1,0,15)!="" and Live.plan(model,"power",-1,5,999)!="","a fault, a target, a time and a size that do not exist are refused")
	check(not model.s.has(Live.KEY),"a refused plan leaves no trace")
	for number in Live.MAX_FAULTS: Live.plan(model,"power",-1,9-number,15)
	check(Live.plan(model,"power",-1,5,15)!="","there is a limit")
	check(int(model.s[Live.KEY].faults[0].at)<int(model.s[Live.KEY].faults[-1].at),"the list is in order of time")
	Live.withdraw(model,0)
	check(model.s[Live.KEY].faults.size()==Live.MAX_FAULTS-1,"a fault that has not arrived can be taken back")
	for bad in [{"faults":[{"fault":"machine"}]},{"faults":[{"fault":"away","target":900,"at":5,"size":10,"fired":-1,"text":""}]},{"faults":[{"fault":"count","target":900,"at":5,"size":3,"fired":-1,"text":""}]},{"orders":["sing"]},{"hands_off":[{"from":0}]},{"shown":1},{"more":1}]:
		var state: Dictionary=model.s.duplicate(true)
		state[Live.KEY].merge(bad,true)
		check(not Live.valid_state(state),"a damaged record is refused: %s" % bad)

## Told to repair, with a lead who may: the machine is repaired. Told nothing about material: that is the missing instruction.
func instructions() -> void:
	var told=shop()
	var pair: Array=range(told.s.workers.size()).filter(func(index): return Delegation.qualified(told,"floor",index))
	if pair.size()<2:
		for worker in told.s.workers.slice(0,2): worker.skills=[0,1]
		pair=[0,1]
	check(not Delegation.appoint(told,"floor",pair[0],pair[1],500).begins_with("Choose"),"a floor lead is named")
	Live.instruct(told,"repair",true)
	told.s.supply.spares=1
	var silent=shop()
	silent.s.supply.spares=1
	var alone=shop() # told, but nobody may act
	Live.instruct(alone,"repair",true)
	alone.s.supply.spares=1
	for model in [told,silent,alone]:
		check(Live.lock(model,60)=="" and Live.locked(model.s),"the controls are gone")
		check(Live.lock(model,60)!="","they cannot go twice")
		model.fail_station(0)
		tick(model,60)
		check(not Live.locked(model.s),"they come back after 60 minutes")
		saved(model,"after a time without controls")
	var worked: Dictionary=Live.review(told,told.s[Live.KEY].hands_off[0])
	check(worked.rows.size()==1 and worked.rows[0].result=="worked" and int(worked.rows[0].times)==1 and not told.s.stations[0].broken,"the instruction worked: %s" % worked)
	check(not worked.missing.any(func(row): return row.kind=="breakdown"),"a breakdown is not listed as missing")
	var missing: Dictionary=Live.review(silent,silent.s[Live.KEY].hands_off[0])
	check(missing.rows.is_empty() and missing.missing.any(func(row): return row.kind=="breakdown") and silent.s.stations[0].broken,"without the instruction the machine stays broken and the review says so: %s" % missing)
	var no_lead: Dictionary=Live.review(alone,alone.s[Live.KEY].hands_off[0])
	check(no_lead.rows[0].result=="refused" and no_lead.rows[0].note=="No one holds this role.","an instruction that nobody may carry out did not work, and why: %s" % no_lead)
	waits(pair)
	dark()
	Live.instruct(told,"repair",false)
	check(Live.instructions(told).is_empty(),"an instruction can be taken back")

## A shop whose floor lead may spend this much, without a spare part, told one thing and left alone for 20 minutes.
func left_alone(pair: Array, limit: int, id: String, trouble: Callable) -> Model:
	var model=shop()
	for index in pair: model.s.workers[index].skills=[0,1]
	if limit>=0: Delegation.appoint(model,"floor",pair[0],pair[1],limit)
	model.s.supply.spares=0
	Live.instruct(model,id,true)
	Live.lock(model,20)
	for minute in 20:
		trouble.call(model)
		model.tick()
	saved(model,"after 20 minutes alone")
	return model

func waits(pair: Array) -> void:
	var breaks: Callable=func(model): if not model.s.stations[0].get("broken",false): model.fail_station(0)
	var ordered=left_alone(pair,500,"repair",breaks)
	var row: Dictionary=Live.review(ordered,ordered.s[Live.KEY].hands_off[0]).rows[0]
	check(ordered.s.stations[0].broken and int(ordered.s.supply.spare_due)>0 and row.result=="refused" and row.note=="A spare part is already on order.","a machine that still waits for its part was not repaired, and why: %s" % [row])
	check(int(ordered.s.delegation.roles.floor.spent)==ordered.SPARE_COST and ordered.s.delegation.audit.any(func(entry): return entry.action=="spare_part" and entry.result=="done"),"the lead paid for the part from the limit, on the record")
	# One spare, two broken machines: the first is repaired and the second is left waiting.
	var two=left_alone(pair,500,"repair",func(model):
		if int(model.s.minute)==int(model.s[Live.KEY].hands_off[0].from):
			model.s.supply.spares=1
			for index in 2: model.fail_station(index))
	row=Live.review(two,two.s[Live.KEY].hands_off[0]).rows[0]
	check(int(row.times)==1 and two.s.stations.any(func(station): return station.get("broken",false) and int(station.get("service_left",0))==0),"one of two machines was repaired: %s" % [row])
	check(row.result=="refused" and row.note=="A spare part is already on order.","the instruction did not work for the one that still waits: %s" % [row])
	check("\n".join(LiveUi.window_lines(two,two.s[Live.KEY].hands_off[0])).contains("Worked, 1 times, but not for everything: "),"the review says both: %s" % [LiveUi.window_lines(two,two.s[Live.KEY].hands_off[0])])
	var bought: Dictionary=ordered.s.delegation.audit.filter(func(entry): return entry.action=="spare_part")[0]
	for part in [bought.target,bought.before,bought.after]: check(L.untranslated_parts(str(part)).is_empty(),"the record of the part is in Spanish: %s" % part)
	L.select_locale("es")
	check(L.dynamic(str(bought.before)).begins_with("Dinero: ") and L.dynamic(str(bought.target))=="Repuesto","and the page shows it so: %s" % L.dynamic(str(bought.before)))
	L.select_locale("en")
	for limit in [-1,0]:
		var poor=left_alone(pair,limit,"repair",breaks)
		row=Live.review(poor,poor.s[Live.KEY].hands_off[0]).rows[0]
		check(int(poor.s.supply.get("spare_due",0))==0 and row.result=="refused" and row.note==("No one holds this role." if limit<0 else "$150 would exceed the floor lead limit: $0 spent of $0."),"without authority no part is bought: %s" % [row])
	var busy=left_alone(pair,500,"service",func(model):
		model.s.stations[0].wear=model.SERVICE_INTERVAL
		model.s.stations[0].control_until=int(model.s.minute)+5) # never free when somebody looks
	row=Live.review(busy,busy.s[Live.KEY].hands_off[0]).rows[0]
	check(row.result=="refused" and row.note=="Wait until the station is idle.","a machine that was never free was not serviced, and why: %s" % [row])
	L.select_locale("es")
	for model in [ordered,busy]: check(not "\n".join(LiveUi.window_lines(model,model.s[Live.KEY].hands_off[0])).contains("station") and L.untranslated_parts(Live.review(model,model.s[Live.KEY].hands_off[0]).rows[0].note).is_empty(),"the reason is in Spanish")
	check(L.has_spanish("spare_part"),"so is the new authority of the lead")
	L.select_locale("en")

func dark() -> void:
	var model=shop()
	Live.plan(model,"power",-1,3,10)
	Live.lock(model,40)
	tick(model,40)
	saved(model,"after a power failure without controls")
	var missing: Array=Live.review(model,model.s[Live.KEY].hands_off[0]).missing
	check(missing.any(func(seen): return seen.kind=="power" and seen.text=="Power loss 1: Main supply lost power."),"machines that nobody restarted are trouble that lasted: %s" % [missing])

## A save from the middle of a session, opened later without it: the shift report is the review.
func reopened(game) -> void:
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/rush-order.json"))
	Live.plan(game.model,"power",-1,1,5)
	game.model.tick()
	game.report_dialogs.show_report()
	check(Live.revealed(game.model.s).is_empty(),"in the middle of the shift the fault stays a secret")
	for model in [game.model,game.ghost]: while not model.shift_ended(): model.tick()
	game.report_dialogs.show_report()
	check(LiveUi.board_rows(game.model,game.ghost).any(func(row): return row[0]=="Planned by the instructor") and DebriefBoard.page(game.model,game.ghost,"").contains("Faults that the instructor planned"),"at its end the debrief names it")

func lesson(game) -> void:
	var Lessons=preload("res://game/ui/lesson_list.gd")
	check(Ui.start(game,Session.of_module(Lessons.lessons()[0],"A lesson","en")).is_empty(),"a lesson session starts")
	var node=game.get_node(Ui.NODE)
	node.live.open_panel()
	check(node.get_node(LiveUi.PANEL).find_child("PlanFault",true,false).disabled,"a lesson has no floor to plan a fault on, and its review shows none")

func session() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(Ui.start(game,Session.prepared(0)).is_empty(),"the session starts")
	var node=game.get_node(Ui.NODE)
	node.set_process(false) # the test moves the clock itself: a slow computer would add its own seconds
	await process_frame
	node.get_node("SessionBriefPage").confirmed.emit()
	check(not node.live.instruct.visible,"the team's bar says nothing about it")
	var key=InputEventKey.new()
	key.keycode=KEY_F8
	key.shift_pressed=true
	key.pressed=true
	node._input(key)
	var panel=node.get_node(LiveUi.PANEL)
	check(panel.visible,"Shift+F8 opens the instructor's panel")
	panel.find_child("FaultAfter",true,false).value=3
	var kind: OptionButton=panel.find_child("FaultKind",true,false)
	kind.select(1)
	kind.item_selected.emit(1)
	check(not panel.find_child("FaultTarget",true,false).visible,"a power failure hits everybody")
	panel.find_child("PlanFault",true,false).pressed.emit()
	check(game.model.s[Live.KEY].faults.size()==1 and game.ghost.s[Live.KEY].faults.size()==1,"the team and the unchanged Ghost get the same fault")
	check(panel.find_child("TakeBack0",true,false)!=null,"it can be taken back")
	game.model.s.workers.append(game.model.s.workers[0].duplicate(true)) # the team hired somebody whom the Ghost does not have
	var hired: int=game.model.s.workers.size()-1
	check(node.live.plan("away",hired,2,10)=="" and game.ghost.s[Live.KEY].faults.size()==1,"a fault for a new person stays out of the Ghost")
	node.live.withdraw(0)
	check(game.ghost.s[Live.KEY].faults.size()==1 and game.ghost.s[Live.KEY].faults[0].fault=="power","taking it back leaves the Ghost its own fault")
	check(node.live.plan("away",hired,200,10)=="" and Live.twin(game.ghost.s,game.model.s[Live.KEY].faults[1])==-1 and Live.twin(game.ghost.s,game.model.s[Live.KEY].faults[0])==0,"the review sets each fault beside the Ghost's same fault")
	node.live.withdraw(1)
	game.model.s.workers.pop_back()
	panel.find_child("LockMinutes",true,false).value=20
	panel.find_child("PrepareMinutes",true,false).value=1
	panel.find_child("StartPreparation",true,false).pressed.emit()
	await process_frame
	game.running=true
	node.advance(1000)
	check(not game.running and node.live.instruct.visible and node.live.state.text.contains("00:59"),"while the team prepares the clock of the shift stands still: "+node.live.state.text)
	node.live.instruct.pressed.emit()
	var dialog=node.get_children().filter(func(child): return child is ConfirmationDialog)[-1]
	dialog.find_child("Tell_repair",true,false).button_pressed=true
	check(game.model.s[Live.KEY].orders==["repair"],"the team tells its crew to repair")
	node.advance(59000)
	check(node.live.locked() and game.running and not dialog.visible,"after the time limit the controls go and the clock runs")
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=Vector2(20,200)
	check(not node.live.allowed(click),"a click on the floor does nothing")
	click.position=node.panel.get_global_rect().get_center()
	check(node.live.allowed(click),"the session's own bar still answers")
	node.expired=true
	check(not node.live.locked(),"when the session's time is up the controls are back")
	node.expired=false
	var space=InputEventKey.new()
	space.keycode=KEY_SPACE
	space.physical_keycode=KEY_SPACE
	space.pressed=true
	game.get_viewport().gui_release_focus()
	var before: bool=game.running
	root.push_input(space)
	check(game.running==before,"a key does nothing")
	# A controller reaches the bar and nothing else (#2181).
	var pad=func(button: JoyButton) -> void:
		for down in [true,false]:
			var event=InputEventJoypadButton.new()
			event.button_index=button
			event.pressed=down
			root.push_input(event)
			for frame in 3: await process_frame
	var aim: Vector2i=game.hover
	for button in [JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_START,JOY_BUTTON_DPAD_RIGHT]: await pad.call(button)
	check(game.running==before and not game.keyboard_floor and game.hover==aim and not game.shell.is_open() and node.get_node_or_null("SessionBriefPage")==null,"no button of a controller reaches the game")
	await pad.call(JOY_BUTTON_RIGHT_SHOULDER)
	check(root.gui_get_focus_owner()==node.find_child("SessionBrief",true,false),"the shoulder button goes to the session's bar: %s" % root.gui_get_focus_owner())
	await pad.call(JOY_BUTTON_X)
	check(game.running==before,"on the bar X still does not stop the clock")
	await pad.call(JOY_BUTTON_A)
	var brief=node.get_node_or_null("SessionBriefPage")
	check(brief!=null and brief.visible,"A presses the bar's button")
	if brief!=null: brief.queue_free()
	await process_frame
	for minute in 20:
		game.model.tick()
		game.ghost.tick()
	node.advance(1)
	var result=node.get_node("HandsOffResult")
	check(not node.live.locked() and not game.running and result.visible,"the controls come back with the result")
	check(result.get_children().any(func(child): return child is Label and child.text.contains("Repair a machine that breaks")),"it names the instruction")
	check(LiveUi.sections(game.model).size()==1,"the planned fault is still a secret")
	node.show_board()
	var shown: String="\n".join(game.debrief_board.grid.find_children("*","Label",true,false).map(func(label): return label.text))
	check(shown.contains("Planned by the instructor") and shown.contains("The power fails") and shown.contains("Hands off"),"the debrief board marks the planned fault: "+shown.right(600))
	check(game.debrief_board.grid.get_child_count()%4==0,"every row of the board has four cells")
	var page: String=DebriefBoard.page(game.model,game.ghost,"")
	check(page.contains("Faults that the instructor planned") and page.contains("What did you check before"),"the printed page marks it with a question")
	check(SessionDebrief.text(game).contains("Faults that the instructor planned"),"so does the exported timeline")
	game.debrief_board.hide()
	L.select_locale("es")
	var spanish: String=" ".join(LiveUi.board_rows(game.model,game.ghost).map(func(row): return " ".join(row.slice(0,4))))
	for word in ["shift","minute ","Order ","lost","Planned"]: check(not spanish.contains(word),"the review is in Spanish: "+spanish)
	L.select_locale("en")
	game.remove_child(node)
	node.free()
	reopened(game)
	lesson(game)
	game.free()

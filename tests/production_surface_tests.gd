extends "res://tests/test_case.gd"
## Production surface proofs. The real game (main.tscn) loads a workplace scenario whose
## production block authors items, revisions, routes and machine capability records; the PRODUCTION
## ROUTING clipboard, the machine drawer and the order timeline then surface route_model.gd results
## against the live floor. Status vocabulary, the motion-free batch list and floor callouts are
## proved on the same game.
##
## ACC-170 HF-01 MF-009  revisions side by side, default change for future orders, frozen released orders,
##                       missing hardware blocks the operation that issues it.
## ACC-171 HF-02 MF-010  routes list only their own operations; a failed check reopens its rework operation.
## ACC-172 HF-03 MF-012  why a nominally available machine cannot run the order; approved alternate with
##                       changed time, cost and ETA, including while the preferred brake is in maintenance.
## ACC-173 HF-04         one press brake, two products, two times; the profile and source used are shown.
## ACC-174 HF-05 MF-013  batch plans: split vs one long batch, grouping vs due dates, machine/labour/elapsed
##                       apart; outside processing send/return status and lead time.
## ACC-175 HF-06         order timeline: receiving, production and dispatch stepped one entry at a time;
##                       waiting for material vs qualified operator vs full downstream buffer vs working.
## ACC-176 HF-07         carton vs long skid at the same mass; a crate fits the van but not its doorway.
## ACC-177 MF-011 PX-066 frames and controls staged apart; the merge is blocked naming the component and its
##                       next operation, then consumes the staged quantities.
## ACC-178 PX-084 PX-085 greyscale status vocabulary on the machine board and inspector; stable batch list
##                       with position, work state and urgency under reduced motion.
## ACC-179 PX-028        floor callouts at the largest site (24×24, 32 machines) and zooms 0.7–1.5 never
##                       cover HUD controls, neighbouring machines or each other.

const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Routes=preload("res://game/sim/route_model.gd")
const Items=preload("res://game/sim/item_master.gd")
const Status=preload("res://game/ui/status_vocabulary.gd")
const L=preload("res://game/ui/localization.gd")

var proved: Array[String]=[]

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var error: String=game.start_workplace_case(JSON.stringify(scenario()))
	check(error.is_empty(),"the production scenario loads: "+error)
	if not error.is_empty():
		finish()
		return
	if game.shell.is_open(): game.shell.enter_session()
	await settle()
	var surface=game.production_surface
	check(surface.has_definition(),"the scenario's production block reaches the game state")
	surface.definition().staging={"tube":100}
	# #341: only a person trained on the press brakes may run them; train the second crew member.
	game.model.s.workers[1].skills.append(3)
	routed_clock_and_ownership(game,surface)
	game.model.s.release_paused=true
	await revisions(game,surface)
	await capability(game,surface)
	routes_and_checks(game,surface)
	lot_preview(surface)
	await batches_and_outside(game,surface)
	await merge_and_timeline(game,surface)
	packing(surface)
	await optional_skip(game,surface)
	spanish(game,surface)
	await status_vocabulary(game)
	game.queue_free()
	await settle()
	await motion_list()
	await vehicle_list()
	await callouts()
	finish()

func finish() -> void:
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: production surface %d checks: %s." % [checks,"; ".join(proved)])
		quit(0)
	else:
		print("FAIL: %d of %d production surface checks failed." % [failures.size(),checks])
		quit(1)

# ---------------------------------------------------------------- scenario

func op(id: String, name: String, capability_entry: String, preds: Array, cycle: int, extra: Dictionary={}) -> Dictionary:
	var record: Dictionary={"id":id,"name":name,"capability":capability_entry,"predecessors":preds,"time":{"cycle":cycle,"source":"assumed"}}
	record.merge(extra,true)
	return record

func revision(number: int, route: String, bom: Array, dims: Array, kg: int, extra: Dictionary={}) -> Dictionary:
	var record: Dictionary={"revision":number,"unit":"ea","lot_policy":"lot","yield_percent":100,"dims_cm":dims,"mass_kg":kg,"bom":bom,"stages":[],"substitutes":{},"route":route}
	record.merge(extra,true)
	return record

func bought(id: String, name: String) -> Dictionary:
	return {"id":id,"name":name,"kind":"purchased","default_revision":1,"revisions":[revision(1,"",[],[100,50,10],20)]}

func production() -> Dictionary:
	var cut_extra: Dictionary={"machine":"cutter-s","alternates":["saw-l"]}
	var bend_extra: Dictionary={"machine":"brake-1","alternates":["brake-2"],"fixture":"frame-jig","tool":"v-die-16","family":"thick",
		"overrides":{"brake-2":{"cycle":4,"source":"measured"}}}
	var frame_ops: Array=[op("cut","Cut","saw",[],5,cut_extra),
		op("bend","Bend","bend",["cut"],7,bend_extra.merged({"time":{"setup":15,"cycle":7,"source":"estimated"}},true)),
		op("check","Check frame","inspect",["bend"],3,{"check":true,"rework_to":"bend","qualification":"inspection"})]
	var frame_r2: Array=frame_ops.duplicate(true)
	frame_r2[0].time={"cycle":6,"source":"measured"}
	var routes: Array=[
		{"id":"frame-r1","revision":1,"ops":frame_ops},
		{"id":"frame-r2","revision":2,"ops":frame_r2},
		{"id":"bracket-r1","revision":1,"ops":[op("cut","Cut","saw",[],2),op("bend","Bend","bend",["cut"],3,{"machine":"brake-1","alternates":["brake-2"],"family":"thin","time":{"setup":10,"cycle":3,"source":"assumed"}})]},
		{"id":"controls-r1","revision":1,"ops":[op("wire","Wire panel","wire",[],9),{"id":"coat","name":"Zinc coat","capability":"plating","predecessors":["wire"],"outside":{"supplier":"Zinc Works","lead_minutes":480,"fee_cents":2500,"inspection_minutes":30,"in_house_cycle":20}}]},
		{"id":"unit-r1","revision":1,"ops":[op("join","Join frame and controls","assemble",[],10,{"consumes":[{"item":"frame","qty":1},{"item":"controls","qty":1}]}),
			op("final","Final check","inspect",["join"],5,{"check":true,"rework_to":"join"})]},
	]
	var skid: Dictionary={"packaging":{"container":"Long skid","inner_cm":[330,70,50],"outer_cm":[340,80,62],"tare_kg":18,"gross_kg":66}}
	var crate: Dictionary={"packaging":{"container":"Crate","inner_cm":[90,150,240],"outer_cm":[100,160,250],"tare_kg":30,"gross_kg":75}}
	var items: Array=[bought("tube","Tube"),bought("bolts","Bolts"),
		{"id":"frame","name":"Frame","kind":"manufactured","default_revision":1,"revisions":[
			revision(1,"frame-r1",[{"item":"tube","qty":4,"issue_op":"cut"}],[320,60,40],45,skid),
			revision(2,"frame-r2",[{"item":"tube","qty":3,"issue_op":"cut"}],[320,60,40],45,skid)]},
		{"id":"bracket","name":"Bracket","kind":"manufactured","default_revision":1,"revisions":[revision(1,"bracket-r1",[{"item":"tube","qty":1,"issue_op":"cut"}],[40,20,5],45)]},
		{"id":"controls","name":"Controls","kind":"manufactured","default_revision":1,"revisions":[revision(1,"controls-r1",[],[60,40,20],12,crate)]},
		{"id":"unit","name":"Unit","kind":"manufactured","default_revision":1,"revisions":[revision(1,"unit-r1",
			[{"item":"frame","qty":1,"issue_op":"join"},{"item":"controls","qty":1,"issue_op":"join"},{"item":"bolts","qty":4,"issue_op":"join"}],[330,80,120],70)]},
	]
	var machines: Array=[
		{"id":"cutter-s","name":"Small cutter","group":"saws","capabilities":["saw"],"envelope_cm":[150,60,40],"max_kg":80,"available":true,"hourly_cost":60},
		{"id":"saw-l","name":"Long bar saw","group":"saws","capabilities":["saw"],"envelope_cm":[400,100,60],"max_kg":400,"available":true,"hourly_cost":90},
		{"id":"brake-1","name":"Press brake 1","group":"brakes","capabilities":["bend"],"envelope_cm":[400,120,80],"max_kg":500,"fixtures":["frame-jig"],"tools":["v-die-16"],"tolerance_class":2,"available":true,"hourly_cost":75},
		{"id":"brake-2","name":"Press brake 2","group":"brakes","capabilities":["bend"],"envelope_cm":[400,120,80],"max_kg":500,"fixtures":["frame-jig"],"tools":["v-die-16"],"tolerance_class":1,"available":true,"hourly_cost":95},
		{"id":"bench","name":"Assembly bench","capabilities":["assemble","wire"],"envelope_cm":[500,200,200],"max_kg":2000,"available":true,"hourly_cost":40},
		{"id":"qc","name":"QC station","capabilities":["inspect"],"envelope_cm":[500,200,200],"max_kg":2000,"available":true,"hourly_cost":50},
	]
	return {"items":items,"routes":routes,"machines":machines}

func scenario() -> Dictionary:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.name="Production routing"
	data.run_minutes=2400
	data.stations=[{"kind":0,"x":2,"y":2,"name":"Small cutter"},{"kind":0,"x":5,"y":2,"name":"Long bar saw"},
		{"kind":3,"x":8,"y":2,"name":"Press brake 1"},{"kind":3,"x":5,"y":5,"name":"Press brake 2"},
		{"kind":1,"x":8,"y":5,"name":"Assembly bench"},{"kind":2,"x":8,"y":7,"name":"QC station"}]
	data.production=production()
	return data

func station(game, name: String) -> int:
	for index in game.model.s.stations.size():
		if game.model.station_name(game.model.s.stations[index])==name: return index
	return -1

## Runs one operation of a work order through the surface: reserve, start, finish (or pass/fail).
## #270: actual simulation ticks and shared ownership, independent of UI refresh.
func routed_clock_and_ownership(game, surface) -> void:
	var model=Model.new()
	model.s=game.model.s.duplicate(true)
	var definition: Dictionary=model.s[Routes.KEY]
	var pool: Dictionary=surface.resource_pool()
	var clock_order: Dictionary=Routes.release_work_order(definition,"frame",1)
	check(not clock_order.has("error"),"clock fixture releases a genuine work order")
	if clock_order.has("error"): return
	var request: Dictionary={"work_order":int(clock_order.id),"op":"cut","machine":"saw-l","qualification":"","materials":{},"destination":"saw-l out","required_minutes":2}
	var result: Dictionary=Routes.reserve_task(definition,pool,request)
	check(result.has("task"),"live clock fixture reserves a worker and machine")
	if not result.has("task"): return
	var record: Dictionary=result.task
	var worker: Dictionary={}
	for candidate in model.s.workers:
		if str(candidate.name)==record.person: worker=candidate
	var index: int=model.routed_station_index(record.machine)
	check(not worker.is_empty() and index>=0,"reservation resolves actual workforce and station")
	if worker.is_empty() or index<0: return
	var station_record: Dictionary=model.s.stations[index]
	var shared_station: Dictionary=model.s.stations[0]
	station_record.tool_pool=1
	shared_station.tool_pool=1
	check(not model.shared_tool_available(shared_station),"routed reservation holds the legacy shared tool")
	check(model.shared_tool_available(station_record,true),"active routed task can use its own tool")
	check(model.set_station_tool_pool(index,2)=="Wait until the machine is clear.","reserved station cannot change its shared tool")
	check(model.routed_worker_reserved(worker),"model sees routed worker ownership")
	check(not model.available_for_assignment(worker,int(worker.skills[0])),"legacy assignment refuses reserved worker")
	check(not model.station_available(station_record),"legacy assignment refuses reserved machine")
	check(not game.model.routed_worker_reserved(worker),"independent state does not reserve original roster")
	check(Routes.start_task(record,int(model.s.minute)).is_empty(),"routed task starts on factory clock")
	check(not Routes.finish_task(pool,record,int(model.s.minute),1).is_empty(),"immediate completion refused")
	model.tick()
	check(record.worked_minutes==1,"actual factory tick credits one minute")
	var restored_state: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	check(Save.check_state(restored_state),"active timed production survives save validation")
	check(Model.routed_state_valid(restored_state),"restored ownership passes cross-record validation")
	var restored=Model.new()
	restored.s=Model.migrate_state(Save.normalize(restored_state))
	var restored_problem: String=restored.state_problem()
	check(restored.validate_state(),"restored factory passes model validation: "+restored_problem)
	restored.tick()
	check(int(restored.s[Routes.KEY].tasks[0].worked_minutes)==2,"restored simulation continues active production")
	check(restored.validate_state(),"restored factory remains valid after ticking: "+restored.state_problem())
	check(int(record.worked_minutes)==1,"restored simulation cannot progress original task")
	check(int(restored.s.minute)==int(model.s.minute)+1,"restored clock advances independently")

	var corrupt: Dictionary=model.s.duplicate(true)
	corrupt[Routes.KEY].tasks[0].person="missing-worker"
	check(not Model.routed_state_valid(corrupt) and not Save.check_state(corrupt),"unknown active worker is rejected")

	corrupt=model.s.duplicate(true)
	corrupt[Routes.KEY].tasks[0].machine="missing-machine"
	check(not Model.routed_state_valid(corrupt) and not Save.check_state(corrupt),"unknown active machine is rejected")

	corrupt=model.s.duplicate(true)
	corrupt[Routes.KEY].tasks[0].last_progress_minute=int(model.s.minute)+1
	check(not Model.routed_state_valid(corrupt) and not Save.check_state(corrupt),"future production progress is rejected")

	corrupt=model.s.duplicate(true)
	var duplicate_task: Dictionary=corrupt[Routes.KEY].tasks[0].duplicate(true)
	duplicate_task.id=corrupt[Routes.KEY].tasks.size()
	corrupt[Routes.KEY].tasks.append(duplicate_task)
	check(not Model.routed_state_valid(corrupt) and not Save.check_state(corrupt),"duplicate active resource ownership is rejected")

	corrupt=model.s.duplicate(true)
	corrupt.stations[0].name=model.station_name(station_record)
	check(not Model.routed_state_valid(corrupt) and not Save.check_state(corrupt),"ambiguous physical machine identity is rejected")

	corrupt=model.s.duplicate(true)
	for saved_worker in corrupt.workers:
		if saved_worker.name==record.person: saved_worker.job=0
	check(not Model.routed_state_valid(corrupt),"legacy job cannot coexist with timed worker ownership")

	var reserved_minute: int=int(model.s.minute)+1
	worker.reserved_work=[{"start":reserved_minute,"end":reserved_minute+1,"reason":"Booked assessment"}]
	model.tick()
	check(int(record.worked_minutes)==1,"booked workforce commitment interrupts production")
	worker.erase("reserved_work")
	check(worker.job<0 and station_record.busy<0,"legacy scheduler does not double-book routed resources")
	station_record.stop_work=true
	model.tick()
	check(record.worked_minutes==1,"machine stop-work interrupts credited production")
	station_record.erase("stop_work")
	model.tick()
	check(record.worked_minutes==2,"available production resumes on actual clock")
	check(Routes.finish_task(pool,record,int(model.s.minute),1).is_empty(),"measured production completes after credited work")
	check(not model.routed_worker_reserved(worker),"finished task releases workforce reservation")
	check(not model.routed_station_reserved(station_record),"finished task releases machine reservation")
	check(model.shared_tool_available(shared_station),"finished task releases shared tooling")
	check(Save.check_state(model.s),"completed timed production remains save-valid")
	check(game.model.s.minute<model.s.minute,"independent simulation does not advance original clock")
	proved.append("shared routed reservations and live clock")

func run_op(surface, order_id: int, op_id: String, verb: String="finish") -> String:
	var result: Dictionary=surface.reserve(order_id,op_id)
	if not result.has("task"): return str(result.get("reason",result.get("error","")))
	var record: Dictionary=result.task
	var id: int=int(record.id)
	var model=surface.main.model
	var order: Dictionary=surface.orders()[order_id]
	var timing: Dictionary=Routes.occupancy(surface.op_record(order,op_id),surface.machine(record.machine),int(order.quantity))
	check(record.has("required_minutes"),"production reservation carries a required duration")
	if not record.has("required_minutes"): return "Production reservation has no required duration."
	check(int(record.required_minutes)==int(timing.machine_minutes),"reserved duration matches the resolved machine time profile")
	var duration: int=int(record.required_minutes)
	var prove_guards: bool=order_id==0 and op_id=="cut"
	var station_index: int=model.routed_station_index(record.machine)
	if prove_guards and station_index>=0:
		var station_record: Dictionary=model.s.stations[station_index]
		station_record.stop_work=true
		var before_start: Dictionary=surface.definition().duplicate(true)
		check(not surface.act(id,"start").is_empty(),"a stopped machine refuses task start")
		check(surface.definition()==before_start,"refused start changes no production state")
		station_record.erase("stop_work")
	var issue: String=surface.act(id,"start")
	if not issue.is_empty(): return issue
	if duration>0:
		var before_finish: Dictionary=surface.definition().duplicate(true)
		check(not surface.act(id,verb).is_empty(),"operation cannot finish before actual work")
		check(surface.definition()==before_finish,"premature finish changes no production state")
	if prove_guards:
		check(surface.act(id,"pause","Waiting for tooling").is_empty(),"live operation pauses")
		var before_paused_finish: Dictionary=surface.definition().duplicate(true)
		check(not surface.act(id,verb).is_empty(),"paused operation cannot finish")
		check(surface.definition()==before_paused_finish,"refused finish does not resume paused work")
		model.tick()
		check(int(record.worked_minutes)==0,"paused operation earns no factory-clock work")
		if station_index>=0:
			var station_record: Dictionary=model.s.stations[station_index]
			station_record.stop_work=true
			var before_resume: Dictionary=surface.definition().duplicate(true)
			check(not surface.act(id,"resume").is_empty(),"stop-work prevents task resume")
			check(surface.definition()==before_resume,"refused resume changes no production state")
			station_record.erase("stop_work")
		issue=surface.act(id,"resume")
		if not issue.is_empty(): return issue
	var opening_minute: int=int(model.s.minute)
	for step in range(duration):
		model.tick()
	check(int(model.s.minute)==opening_minute+duration,"operation uses actual simulation ticks")
	check(int(record.worked_minutes)==duration,"operation earns its full required working duration")
	issue=surface.act(id,verb)
	if issue.is_empty():
		check(record.status=="finished" and int(record.actual_finish)==int(model.s.minute),"operation records actual measured completion")
		check(not model.routed_tasks().has(record),"completed operation releases its active reservation")
	return issue

func page(game) -> String:
	return game.report_text.text

func link_texts(game) -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button).map(func(node): return node.text)

func press(game, text: String) -> bool:
	for node in game.report_links.get_children():
		if node is Button and node.text==text and not node.disabled:
			node.pressed.emit()
			return true
	return false

## The timeline is the player's way to skip an optional operation (MF-010).
## ACC-3745: the timeline page draws exactly the recorded tasks that have started, or says that nothing has.
func timeline_drawn(game, surface, id: int) -> void:
	var started: Array=surface.definition().get("tasks",[]).filter(func(task): return int(task.work_order)==id and int(task.actual_start)>=0)
	var charts: Array=game.session_panels.briefing.get_children().filter(func(part): return part.get_script()==load("res://game/ui/page_chart.gd"))
	if started.is_empty(): check(charts.is_empty() and game.session_panels.briefing.get_children().any(func(part): return part.has_meta("no_chart")),"an order nobody has started has no timeline to draw")
	else: check(charts.size()==1 and charts[0].data.rows.map(func(row): return row.from)==started.map(func(task): return int(task.actual_start)),"the timeline draws the recorded starts")

func optional_skip(game, surface) -> void:
	var order: Dictionary=surface.release("frame",1,900)
	var id: int=int(order.id)
	var op_id: String=Routes.ready_ops(surface.order_route(order),order.done)[0]
	var op: Dictionary=surface.op_record(order,op_id)
	var link: String="Skip %s (optional)" % op.name
	surface.show_timeline(id,-1)
	await settle(1)
	check(link not in link_texts(game),"a required operation offers no skip")
	timeline_drawn(game,surface,id)
	op.optional=true # only this order's frozen route
	surface.show_timeline(id,-1)
	await settle(1)
	var buttons: Array=game.report_links.get_children().filter(func(node): return node is Button and node.text==link)
	check(buttons.size()==1 and buttons[0].focus_mode!=Control.FOCUS_NONE,"the skip link is shown and keyboard focusable: "+str(link_texts(game)))
	check(press(game,link) and int(order.done.get(op_id,0))>0 and op_id not in surface.completed_ops(order),"skipping advances the route without counting as done work")
	check(page(game).contains("Skipped: "+op.name) and link not in link_texts(game),"the order shows what was skipped")
	check(Routes.definition_issue(surface.definition()).is_empty(),"a skipped operation survives validation: "+Routes.definition_issue(surface.definition()))
	order.skipped="bad"
	check(not Routes.definition_issue(surface.definition()).is_empty(),"a crafted skipped list is rejected")
	order.skipped=[op_id]

# ---------------------------------------------------------------- ACC-170 revisions (HF-01, MF-009)

func revisions(game, surface) -> void:
	var first: Dictionary=surface.release("frame",10,400)
	check(not first.has("error") and int(first.revision)==1,"WO 1 releases the default rev 1")
	var frame: Dictionary=Items.find(surface.definition().items,"frame")
	var change: String=surface.revision_difference(frame,frame.revisions[1],frame.revisions[0])
	check(change.contains("Tube ×3 (was ×4)") and change.contains("Cut cycle 6m (was 5m)"),"rev 2 shows its distinct components and timing: "+change)
	# The release dialog is the player path for a new work order.
	surface.open_release("frame",-1)
	await settle(1)
	var dialog: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title==L.t("Release work order")).back()
	check(dialog!=null,"the release dialog opens")
	surface.main.set_status(surface.set_default("frame",2))
	check(int(frame.default_revision)==2,"the default changes to rev 2 for future orders")
	var spins: Array=dialog.get_child(0).get_children()
	spins[0].value=2
	spins[1].value=90
	dialog.confirmed.emit()
	await settle(1)
	var orders: Array=surface.orders()
	check(orders.size()==2 and int(orders[1].revision)==2 and int(orders[1].due)==90,"WO 2 (from the dialog) uses rev 2 with its due minute")
	check(int(orders[0].revision)==1 and int(orders[0].definition.item.bom[0].qty)==4 and int(Routes.op_index(orders[0].definition.route).cut.time.cycle)==5,"WO 1 keeps its approved rev 1 bill and timing")
	surface.open(-1)
	await settle(1)
	check(page(game).contains("WO 1 · Frame · 10 pcs · approved rev 1; future orders use rev 2") and page(game).contains("WO 2 · Frame · 2 pcs · approved rev 2"),"the clipboard shows each order's frozen revision")
	check(page(game).contains("Rev 2 (default)") and page(game).contains("Rev 2 vs rev 1"),"the clipboard lists both revisions with the default and difference")
	check(link_texts(game).has("Make Frame rev 1 the default for future orders"),"the other revision offers a make-default action")
	check(press(game,"Make Frame rev 1 the default for future orders") and int(frame.default_revision)==1 and int(orders[1].revision)==2,"pressing it changes only future orders")
	surface.set_default("frame",2)
	# Missing hardware blocks the operation that issues it (bolts at Join, tested in ACC-177).
	proved.append("ACC-170 two frame revisions, default change for future orders, frozen released orders")

# ---------------------------------------------------------------- ACC-172/173 capability and timing (HF-03, HF-04, MF-012)

func capability(game, surface) -> void:
	var cutter: int=station(game,"Small cutter")
	check(surface.live_unavailable(cutter).is_empty(),"the small cutter is nominally available")
	game.hud_panels.focus_station(cutter)
	await settle(2)
	check(game.production_button.text.begins_with("Routing · 0 can run · 2 cannot"),"the drawer summarises the cutter's routing: "+game.production_button.text)
	check(game.production_button.tooltip_text.contains("WO 1 Cut · cannot run: Small cutter: the 320×60×40 cm workpiece does not fit its 150×60×40 cm envelope."),"the tooltip says why the available cutter cannot run the frame: "+game.production_button.tooltip_text)
	game.production_button.pressed.emit()
	await settle(1)
	check(game.report_panel.visible and page(game).begins_with("MACHINE · Small cutter"),"the drawer button opens the routing clipboard on the machine")
	var lines: String="\n".join(surface.choice_lines(surface.orders()[0],"cut"))
	check(lines.contains("Cut → Long bar saw · approved alternate"),"the long bar saw is offered as the approved alternate: "+lines)
	check(lines.contains("machine 50m") and lines.contains("$75") and lines.contains("ETA "+L.clock(int(game.model.s.minute)+50)),"with its time, cost and ETA: "+lines)
	check(lines.contains("Change against Small cutter: +0m · +$25"),"and the changed cost against the preferred cutter: "+lines)
	# Run both frame cuts on the long saw so both orders reach the press brakes.
	for order_id in [0,1]:
		var issue: String=run_op(surface,order_id,"cut")
		check(issue.is_empty(),"WO %d cut runs on the alternate: %s" % [order_id+1,issue])
	check(int(surface.definition().staging.tube)==100-40-6,"cutting issues each order's own bill (rev 1 ×4, rev 2 ×3)")
	surface.release("frame",8,400)
	check(run_op(surface,2,"cut").is_empty(),"WO 3 (8 frames) is cut")
	surface.release("bracket",4,400)
	check(run_op(surface,3,"cut").is_empty(),"the bracket is cut on the small cutter")
	# HF-04: one brake, two products, two times; the profile used is reported.
	var brake: int=station(game,"Press brake 1")
	var rows: Array=surface.station_rows(brake)
	var texts: String="\n".join(rows.map(func(row): return row.text))
	check(texts.contains("WO 1 Bend · can run · route default profile (estimated) · 1h 25m") and texts.contains("WO 4 Bend · can run · route default profile (assumed) · 22m"),"press brake 1 runs the frame and bracket at different times: "+texts)
	var on_newer: String="\n".join(surface.choice_lines(surface.orders()[1],"bend"))
	check(on_newer.contains("Bend → Press brake 1"),"brake 1 is preferred while it is available")
	game.model.s.stations[brake].service_left=40
	var during: String="\n".join(surface.choice_lines(surface.orders()[1],"bend"))
	check(during.contains("Bend → Press brake 2 · approved alternate") and during.contains("Press brake 1 cannot run it: Press brake 1 is unavailable (maintenance)."),"maintenance moves the bend to the approved alternate and says why: "+during)
	check(during.contains("Time profile used: machine brake-2 (measured)"),"the newer brake's measured machine profile is the one used: "+during)
	game.model.s.stations[brake].service_left=0
	proved.append("ACC-172 an available cutter rejected by envelope, the alternate saw with time, cost, ETA and change, the alternate brake during maintenance")
	proved.append("ACC-173 one press brake at 85m and 22m for two products and the measured brake-2 profile used")

# ---------------------------------------------------------------- ACC-171 routes and rework (HF-02, MF-010)

func routes_and_checks(_game, surface) -> void:
	var definition: Dictionary=surface.definition()
	var frame: String=surface.route_text(Routes.find_route(definition,"frame-r1"))
	var bracket: String=surface.route_text(Routes.find_route(definition,"bracket-r1"))
	var unit: String=surface.route_text(Routes.find_route(definition,"unit-r1"))
	check(frame=="Cut → Bend → Check frame (check; failure returns to Bend)","the frame route lists cut, bend and its own check: "+frame)
	check(bracket=="Cut → Bend" and not bracket.contains("Check"),"the bracket needs no inspection: "+bracket)
	check(unit.begins_with("Join frame and controls (merges Frame ×1, Controls ×1)"),"the unit visits different stations in its own order: "+unit)
	check(surface.item_lines(Items.find(definition.items,"tube"))[0]=="Tube · purchased · received, no internal operations","a purchased component has no internal operation")
	# WO 1: bend, then a failed check routes back to Bend.
	check(run_op(surface,0,"bend").is_empty(),"WO 1 bends")
	var failed: String=run_op(surface,0,"check","fail")
	check(failed.is_empty(),"the check result is recorded: "+failed)
	check(Routes.ready_ops(surface.orders()[0].definition.route,surface.orders()[0].done)==["bend"],"a failed check reopens Bend, not Cut")
	var timeline: String="\n".join(surface.timeline(0).map(func(entry): return entry.text))
	check(timeline.contains("Check frame on QC station") and timeline.contains("check failed; reopened Bend, Check frame"),"the timeline shows the failure route: "+timeline)
	check(run_op(surface,0,"bend").is_empty() and run_op(surface,0,"check","pass").is_empty() and surface.orders()[0].status=="complete","rework and a passed check complete WO 1")
	proved.append("ACC-171 frame, bracket and unit routes with their own operations and a failed check back to Bend")

# ---------------------------------------------------------------- ACC-174 batches and outside work (HF-05, MF-013)

func batches_and_outside(game, surface):
	# WO 2 (2 frames) is due soon, the bracket after it and WO 3 (8 frames) much later.
	var now: int=game.model.s.minute
	surface.orders()[1].due=now+60
	surface.orders()[3].due=now+80
	surface.orders()[2].due=now+500
	var plans: Array=surface.batch_plans("brake-1")
	var by_name: Dictionary={}
	for plan in plans: by_name[plan.name]=plan
	check(by_name.size()==4,"four batch plans for the queued brake work: "+str(by_name.keys()))
	if by_name.size()==4:
		var long: Dictionary=by_name["Release order"]
		var split: Dictionary=by_name["Split longest batch"]
		var grouped: Dictionary=by_name["Group by family"]
		var due: Dictionary=by_name["Protect due dates"]
		check(long.late>0 and split.late<long.late and split.setup>long.setup,"two smaller batches free the due bracket at the cost of setup: %s vs %s" % [str(split),str(long)])
		check(grouped.setup<due.setup and due.late<=grouped.late,"grouping saves setup; due-date order protects the due order: %d/%d vs %d/%d" % [grouped.setup,grouped.late,due.setup,due.late])
		var row: Dictionary=split.rows[1]
		check(row.machine>0 and row.labour>0 and row.elapsed>row.machine,"machine, labour and elapsed minutes are separate: "+str(row))
	surface.show_plans("brake-1",station(game,"Press brake 1"))
	await settle(1)
	check(page(game).contains("Split longest batch") and page(game).contains("machine") and page(game).contains("labour") and page(game).contains("elapsed"),"the batch plan page shows each plan's times")
	check(press(game,"Use plan: Split longest batch") and surface.plan_choice.get("brake-1","")=="Split longest batch" and surface.machine("brake-1").get("batch_plan","")=="Split longest batch","choosing a plan records it on the machine")
	check(page(game).contains("Split longest batch (chosen)"),"the chosen plan is marked")
	# Outside processing: wire the controls, then send the zinc coat out and receive it after its lead time.
	surface.release("controls",2,500)
	check(run_op(surface,4,"wire").is_empty(),"the controls are wired")
	# #1268: the comparison before sending, from the same route times.
	var compared: Dictionary=Routes.compare_outsourcing(surface.op_record(surface.orders()[4],"coat").outside,2,game.model.s.minute,surface.orders()[4].due)
	check(compared.in_house.minutes==40 and compared.outside.minutes==510 and compared.outside.fee==2500 and compared.outside.freed_minutes==40 and compared.outside.finish==game.model.s.minute+510,"the comparison shows in-house minutes, outside return plus inspection, the fee and the machine minutes freed: "+str(compared))
	check(Routes.compare_outsourcing({"lead_minutes":480},1,100,200).outside.late and not Routes.compare_outsourcing({"lead_minutes":480,"in_house_cycle":10},1,100,200).in_house.late,"an outside return past the due time is late and a short in-house run is not")
	surface.show_timeline(4,-1)
	await settle(1)
	check(page(game).contains("IN HOUSE OR OUTSIDE · Zinc coat") and page(game).contains("Outside at Zinc Works: fee $25.00"),"the timeline shows in house against outside before sending")
	var coat: Dictionary=surface.reserve(4,"coat")
	check(coat.has("task") and coat.task.outside.status=="not sent","the zinc coat is reserved as outside work")
	var task_id: int=int(coat.task.id)
	surface.show_timeline(4,-1)
	await settle(1)
	var cash_before: float=game.model.s.cash
	check(press(game,"Send Zinc coat outside") and surface.task(task_id).outside.status=="sent","the timeline sends it outside")
	check(is_equal_approx(game.model.s.cash,cash_before-25.0) and Ledger.balance(game.model,"materials")>=2500 and game.model.s.ledger.refs.has("outside_fee|outside:%d" % task_id),"the fee posts once through the ledger at dispatch")
	check(surface.act(task_id,"send")!="" and is_equal_approx(game.model.s.cash,cash_before-25.0),"sending again does not charge a second time")
	var saved: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(game.model.s)))
	check(Save.check_state(saved) and saved.production_definition.tasks[task_id].outside.status=="sent" and int(saved.production_definition.tasks[task_id].outside.fee_cents)==2500,"save and load keep the work out with its fee")
	var due_back: int=int(surface.task(task_id).outside.return_due)
	check(due_back==game.model.s.minute+480 and page(game).contains("sent outside · due back at "+L.clock(due_back)),"its send status and 480m lead time are shown")
	check(surface.act(task_id,"receive").contains(L.clock(due_back)),"it cannot return before its lead time")
	# #1268: the same work back on its due minute is on time; due a minute earlier, it is late.
	for case in [[due_back,false],[due_back-1,true]]:
		var out: Dictionary=surface.task(task_id).duplicate(true)
		out.outside.due=case[0]
		check(surface.outside_text(out).contains("misses the due time")==case[1],"before it returns, only the late one misses its due time: "+surface.outside_text(out))
		check(Routes.receive_outside(out,due_back).is_empty() and out.outside.status=="returned","the work returns at %dm" % due_back)
		check(surface.outside_text(out)==("returned late at %s, due %s" % [L.clock(due_back),L.clock(due_back-1)] if case[1] else "returned from outside processing"),"an on-time and a late return read apart: "+surface.outside_text(out))
	game.model.s.minute=due_back
	check(surface.act(task_id,"receive").is_empty() and surface.orders()[4].status=="complete" and int(surface.definition().staging.controls)==2,"it returns, completes the controls and stages them")
	var returned_text: String=surface.outside_text(surface.task(task_id))
	check(returned_text.contains("returned late at %s, due 16:20" % L.clock(due_back))==(due_back>500) and (due_back<=500 or not returned_text.contains("returned from")),"a return after the due time says so: "+returned_text)
	proved.append("ACC-1268 outside fee at dispatch, comparison and late return; ACC-174 split vs long batch, grouping vs due dates, machine/labour/elapsed, chosen plan, Zinc Works send/return over 480m")

# #1258: the release preview names setup, first delivery, finish and scrap for one lot against a split.
func lot_preview(surface) -> void:
	var lines: Array[String]=surface.lot_lines("bracket",8,4)
	check(lines.size()==3 and lines[0].contains("1 lot(s) of up to 8") and lines[1].contains("2 lot(s) of up to 4") and lines[2].contains("The split gives up: setup +10m"),"the release preview compares one lot with lots of 4 and names what the split gives up: "+str(lines))
	check(surface.lot_lines("bracket",8,0).size()==2 and surface.lot_lines("tube",8,4).size()==1,"one lot shows no split line; a purchased item shows its error")
	proved.append("#1258 lot size preview")

# ---------------------------------------------------------------- ACC-175/177 merge and timeline (HF-06, MF-011, PX-066)

func merge_and_timeline(game, surface) -> void:
	var unit: Dictionary=surface.release("unit",2,600)
	var unit_id: int=int(unit.id)
	# Frames: WO 2 (2 pcs) still needs bend and check. Make it wait three different ways.
	var wo2: int=1
	var qc: int=station(game,"QC station")
	check(run_op(surface,wo2,"bend").is_empty(),"WO 2 bends")
	for name in ["Ren","Sam"]:
		for worker in game.model.s.workers:
			if worker.name==name: worker.job=0
	var operator_wait: Dictionary=surface.reserve(wo2,"check")
	check(operator_wait.get("wait","")=="operator" and operator_wait.reason.contains("qualified operator (inspection)"),"no free inspector: waiting for a qualified operator: "+str(operator_wait))
	for worker in game.model.s.workers: worker.job=-1
	game.model.s.stations[qc].output_buffer=1
	game.model.s.stations[qc].blocked_job=0
	var downstream: Dictionary=surface.reserve(wo2,"check")
	check(downstream.get("wait","")=="downstream" and downstream.reason.contains("qc out is full"),"a full QC output: waiting because the downstream buffer is full: "+str(downstream))
	var before_blocked: Dictionary=surface.definition().duplicate(true)
	game.model.s.stations[qc].output_buffer=2
	var blocked_output: Dictionary=surface.reserve(wo2,"check")
	check(blocked_output.get("wait","")=="downstream","blocked output remains a downstream wait even below nominal capacity")
	check(surface.definition()==before_blocked,"downstream refusal does not reserve resources or change production state")
	game.model.s.stations[qc].output_buffer=1
	game.model.s.stations[qc].erase("blocked_job")
	# The merge: frames staged (WO 1, 10 pcs) but no controls yet? Controls are staged (2); bolts are not.
	var material: Dictionary=surface.reserve(unit_id,"join")
	check(material.get("wait","")=="material" and material.reason.contains("bolts (0 of 8)"),"missing hardware blocks the join that issues it: "+str(material))
	# Use the controls elsewhere so the merge shortage names the component and its next operation.
	surface.definition().staging.controls=0
	surface.release("controls",2,700)
	var blocked: Dictionary=surface.reserve(unit_id,"join")
	check(blocked.get("wait","")=="components" and blocked.reason.contains("Controls 0 of 2 staged, next Wire panel"),"the merge is blocked naming the missing component and its next operation: "+str(blocked))
	check(surface.merge_text(surface.orders()[unit_id],"join").contains("Merge blocked · waiting for components: Controls 0 of 2 staged, next Wire panel"),"the work order shows the merge-blocked reason")
	check(int(surface.definition().staging.frame)==10,"frames are staged apart from controls")
	var controls_id: int=surface.orders().size()-1
	check(run_op(surface,controls_id,"wire").is_empty(),"the new controls are wired")
	var coat: Dictionary=surface.reserve(controls_id,"coat")
	surface.act(int(coat.task.id),"send")
	game.model.s.minute+=480
	surface.act(int(coat.task.id),"receive")
	surface.definition().staging.bolts=8
	check(surface.merge_text(surface.orders()[unit_id],"join").begins_with("Merge ready: Frame 10 staged, Controls 2 staged"),"the merge becomes ready when both are staged")
	var joined: String=run_op(surface,unit_id,"join")
	check(joined.is_empty() and int(surface.definition().staging.frame)==8 and int(surface.definition().staging.controls)==0 and int(surface.definition().staging.bolts)==0,"the merge consumes the staged quantities and the bolts: %s %s" % [joined,str(surface.definition().staging)])
	var finals: String=run_op(surface,unit_id,"final","pass")
	check(finals.is_empty() and int(surface.definition().staging.get("unit",0))==2,"the unit completes and is staged for dispatch: %s %s" % [finals,str(surface.definition().staging)])
	# HF-06 timeline: step through WO 2's receiving, production and waits.
	var check_task: Dictionary=surface.reserve(wo2,"check")
	surface.act(int(check_task.task.id),"start")
	var entries: Array=surface.timeline(wo2)
	var kinds: Array=entries.map(func(entry): return entry.kind)
	var phases: Array=entries.map(func(entry): return entry.phase)
	check("operator" in kinds and "downstream" in kinds and "working" in kinds and "issued" in kinds,"the timeline separates operator, downstream, issued and working: "+str(kinds))
	check("Receiving" in phases and "Production" in phases and "Dispatch" in phases,"it covers receiving, production and dispatch: "+str(phases))
	surface.show_timeline(wo2,-1)
	await settle(1)
	timeline_drawn(game,surface,wo2)
	var last: String=page(game)
	check(last.contains("Step %d of %d" % [entries.size(),entries.size()]) and last.contains("working since"),"the timeline opens on the latest step: working")
	var seen: Array=[]
	while press(game,"Previous step"):
		await settle(1)
		seen.append(page(game).split("\n")[page(game).split("\n").find("")+1])
	check(page(game).contains("Step 1 of %d · Release" % entries.size()),"Previous steps back to the release")
	check(seen.any(func(text): return text.contains("· operator")) and seen.any(func(text): return text.contains("· downstream")),"stepping shows the operator and downstream waits one at a time")
	check(press(game,"Next step") and page(game).contains("Step 2 of"),"Next steps forward")
	var unit_timeline: Array=surface.timeline(unit_id).map(func(entry): return entry.kind)
	check("material" in unit_timeline and "components" in unit_timeline and "staged" in unit_timeline,"the unit timeline shows material and component waits and the dispatch staging: "+str(unit_timeline))
	proved.append("ACC-175 order timeline with operator, downstream, material and component waits versus working, stepped back and forward")
	proved.append("ACC-177 frames and controls staged apart, the merge blocked by Controls with its next operation, then consuming staged quantities")

# ---------------------------------------------------------------- ACC-176 packing (HF-07)

func packing(surface) -> void:
	var definition: Dictionary=surface.definition()
	var frame: String=surface.packing_text(Items.find(definition.items,"frame").revisions[0])
	var bracket: String=surface.packing_text(Items.find(definition.items,"bracket").revisions[0])
	var controls: String=surface.packing_text(Items.find(definition.items,"controls").revisions[0])
	check(bracket.contains("Carton 50×40×30 cm: fits") and frame.contains("Carton 50×40×30 cm: does not fit") and frame.contains("Long skid 350×70×50 cm: fits"),"at the same 45 kg the bracket fits a carton and the frame needs a long skid: %s / %s" % [bracket,frame])
	check(controls.contains("Packed in Crate 100×160×250 cm") and controls.contains("Delivery van: fits inside but not through the 120×150 cm doorway"),"the crate fits the van but not its doorway: "+controls)
	check(frame.contains("Delivery van: fits inside and through the doorway"),"the skid passes the van door")
	proved.append("ACC-176 carton vs long skid at 45 kg and a crate that fits the van but not its doorway")

func spanish(game, surface) -> void:
	# Every literal routed through L.t/L.f in the 13B files has a Spanish entry, and the model's
	# reasons shown on the clipboard translate through patterns.
	var literal=RegEx.create_from_string("L\\.(?:t|f)\\(\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
	var total: int=0
	for path in ["game/ui/production_surface.gd","game/ui/status_vocabulary.gd","game/ui/floor_callouts.gd","game/ui/hud_panels.gd"]:
		var source: String=FileAccess.get_file_as_string("res://"+path)
		for found in literal.search_all(source):
			var text: String=found.get_string(1).replace("\\n","\n").replace("\\\"","\"")
			check(L.has_spanish(text),"%s: no Spanish for \"%s\"" % [path,text])
			total+=1
	for entry in Status.STATES.values()+Status.SEVERITY+[Status.SELECTED]: check(L.has_spanish(entry.word),"status word without Spanish: "+entry.word)
	for name in surface.PLANS: check(L.has_spanish(name),"plan name without Spanish: "+name)
	for reason in ["Small cutter: the 320×60×40 cm workpiece does not fit its 150×60×40 cm envelope.","Press brake 1 is unavailable (maintenance).",
		"Waiting for material: bolts (0 of 8).","Waiting for a qualified operator (inspection).","Waiting: downstream buffer qc out is full.","Waiting for Press brake 1.",
		"Press brake 1 has no frame-jig fixture.","Due back at minute 960.","No machine can run Cut: Small cutter: the 500×40×40 cm workpiece does not fit its 150×60×40 cm envelope."]:
		check(L.untranslated_parts(reason).is_empty(),"model reason without Spanish: %s %s" % [reason,str(L.untranslated_parts(reason))])
	L.select_locale("es")
	surface.open(station(game,"Small cutter"))
	check(page(game).contains("ARTÍCULOS Y REVISIONES") and page(game).contains("Rev. 2 frente a rev. 1") and L.dynamic("Small cutter: the 320×60×40 cm workpiece does not fit its 150×60×40 cm envelope.")=="Small cutter: la pieza de 320×60×40 cm no cabe en su envolvente de 150×60×40 cm.","the clipboard reads in Spanish: "+page(game).left(900))
	L.select_locale("en")
	game.report_panel.hide()
	proved.append("Spanish for %d routed 13B literals and the route model's reasons" % total)

# ---------------------------------------------------------------- ACC-178 status vocabulary and stable motion (PX-084, PX-085)

func status_vocabulary(game) -> void:
	var categories: Dictionary={}
	for key in Status.STATES:
		var entry: Dictionary=Status.STATES[key]
		categories[entry.category]=categories.get(entry.category,[])+[entry]
	check(categories.has("operation") and categories.has("hold") and categories.has("outage"),"operation, hold and outage states exist")
	for a in ["operation","hold","outage"]:
		for b in ["operation","hold","outage"]:
			if a>=b: continue
			for x in categories[a]:
				for y in categories[b]:
					check(x.glyph!=y.glyph and x.shape!=y.shape,"%s and %s differ by glyph and shape: %s/%s" % [x.word,y.word,x.glyph,y.glyph])
					check(absf(x.tone-y.tone)>=0.08,"%s and %s differ in greyscale tone" % [x.word,y.word])
	var operation_tones: Array=categories.operation.map(func(e): return e.tone)
	var outage_tones: Array=categories.outage.map(func(e): return e.tone)
	check(operation_tones.min()>categories.hold.map(func(e): return e.tone).max() and categories.hold.map(func(e): return e.tone).min()>outage_tones.max(),"greyscale bands: operation lightest, hold middle, outage darkest")
	for index in Status.SEVERITY.size()-1:
		check(Status.SEVERITY[index].tone-Status.SEVERITY[index+1].tone>=0.25 and Status.SEVERITY[index].glyph!=Status.SEVERITY[index+1].glyph,"severity steps differ by glyph and 0.25 luminance")
	check(Status.SELECTED.glyph not in Status.STATES.values().map(func(e): return e.glyph) and Status.SELECTED.glyph not in Status.SEVERITY.map(func(e): return e.glyph),"selection has its own glyph")
	var painter: String=FileAccess.get_file_as_string("res://game/render/floor_painter.gd")
	for activity in ["\"Working\":","\"Reserved\":","\"Interrupted\":","\"Blocked output\":","\"Offline\":"]:
		check(painter.contains(activity),"the floor marker draws a shape for "+activity)
	# Live board: one machine in maintenance (outage), one blocked (hold), one stopped (hold), one selected.
	var cutter: int=station(game,"Small cutter")
	var saw: int=station(game,"Long bar saw")
	var brake: int=station(game,"Press brake 1")
	game.model.s.stations[saw].broken=true
	game.model.s.stations[brake].blocked_job=0
	game.hud_panels.focus_station(cutter)
	await settle(1)
	game.hud_panels.show_machine_overview()
	await settle(1)
	var rows: Array=link_texts(game)
	check(rows.any(func(text): return text.begins_with("Selected · Available · Small cutter")),"the selected machine row: "+str(rows))
	check(rows.any(func(text): return text.begins_with("Repair needed · Long bar saw · !! Critical: Repair needed")),"an outage row with critical severity: "+str(rows))
	check(rows.any(func(text): return text.begins_with("Output blocked · Press brake 1 · ! Warning: Output blocked")),"a hold row with warning severity: "+str(rows))
	game.hud_panels.focus_station(saw)
	await settle(1)
	check(game.inspector.text.split("\n")[1].begins_with("Repair needed · !! Critical"),"the inspector leads with the word and severity: "+game.inspector.text)
	game.model.s.stations[saw].broken=false
	game.model.s.stations[brake].erase("blocked_job")
	game.report_panel.hide()
	proved.append("ACC-178 greyscale glyph, shape, word and tone for operation, hold, outage, selection and severity on the board and inspector")

func motion_list() -> void:
	# A fresh workshop shift with reduced motion: tick until batches are both carried and processed.
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	check(game.start_workplace_case(Scenario.template()).is_empty(),"the workshop scenario loads")
	if game.shell.is_open(): game.shell.enter_session()
	game.reduced_motion=true
	game.selected_station=-1
	var carrying: bool=false
	var processing: bool=false
	for tick in 200:
		game.model.tick()
		carrying=carrying or game.model.s.workers.any(func(worker): return worker.task=="Carrying" and int(worker.job)>=0)
		processing=game.model.s.workers.any(func(worker): return worker.task=="Processing" and int(worker.job)>=0)
		if carrying and processing and game.model.s.workers.any(func(worker): return worker.task=="Carrying" and int(worker.job)>=0): break
	game.refresh()
	await settle(1)
	var rows: Array[Dictionary]=Status.motion_rows(game.model)
	var live: Array=game.model.s.jobs.filter(func(job): return job.status not in ["Delivered","Scheduled","Consumed"])
	check(rows.size()==live.size() and not live.is_empty(),"every live batch has a stable row (%d of %d)" % [rows.size(),live.size()])
	check(rows.all(func(row): return not row.position.is_empty() and not row.state.is_empty() and not row.urgency.is_empty()),"each row names position, work state and urgency")
	var carried: Array=game.model.s.workers.filter(func(worker): return worker.task=="Carrying" and int(worker.job)>=0)
	for worker in carried:
		check(rows.any(func(row): return row.id==int(worker.job) and row.position.contains("Carried by "+str(worker.name))),"a carried batch reports who carries it and where")
	var working: Array=game.model.s.workers.filter(func(worker): return worker.task=="Processing" and int(worker.job)>=0)
	for worker in working:
		check(rows.any(func(row): return row.id==int(worker.job) and row.position.begins_with("At ") and row.state.begins_with("Processing")),"a batch on a machine reports the machine and work state")
	check(Status.motion_rows(game.model).map(func(row): return row.text)==rows.map(func(row): return row.text),"the list is stable while the clock is stopped")
	var late: Dictionary=game.model.s.jobs[0].duplicate()
	late.due=game.model.s.minute-5
	check(Status.urgency(late,game.model.s.minute).begins_with("!! Overdue by 5m"),"urgency names overdue work with the critical glyph")
	game.hud_panels.show_machine_overview()
	await settle(1)
	check(page(game).contains("BATCHES · position, work state and urgency") and page(game).contains(rows[0].text),"the machine board carries the stable batch list")
	check(carried.size()>0 and working.size()>0,"the sample includes carried and processing batches (%d, %d)" % [carried.size(),working.size()])
	game.queue_free()
	await settle()
	proved.append("ACC-178 %d live batches with stable position, work state and urgency under reduced motion (%d carried, %d on machines)" % [rows.size(),carried.size(),working.size()])

# ---------------------------------------------------------------- ACC-179 floor callouts (PX-028)

func largest_site() -> Dictionary:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.name="Largest site callouts"
	data.site={"width":Model.MAX_SITE_SIZE,"height":Model.MAX_SITE_SIZE,"receiving":[0,12]}
	var stations: Array=[]
	for row in 6:
		for column in 6:
			if stations.size()>=32: break
			stations.append({"kind":(row+column)%3,"x":2+column*4,"y":1+row*4})
	data.stations=stations
	for index in data.workers.size():
		data.workers[index].x=1+index
		data.workers[index].y=Model.MAX_SITE_SIZE-1
	return data

func callouts() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var error: String=game.start_workplace_case(JSON.stringify(largest_site()))
	check(error.is_empty(),"the largest-site scenario loads: "+error)
	if not error.is_empty(): return
	if game.shell.is_open(): game.shell.enter_session()
	check(game.model.site_width()==Model.MAX_SITE_SIZE and game.model.s.stations.size()==32,"24×24 site with 32 machines")
	for index in [3,9,14,20,27]: game.model.s.stations[index].stop_work=true
	for index in [5,22]: game.model.s.stations[index].broken=true
	var cases: int=0
	var selected_shown: int=0
	var alerts_shown: int=0
	var overflowed: int=0
	for zoom in [0.7,1.0,1.25,1.5]:
		game.zoom=zoom
		for index in game.model.s.stations.size():
			game.hud_panels.focus_station(index)
			game.report_panel.hide()
			await settle(1)
			game.floor_callouts.update()
			var result: Dictionary=game.floor_callouts.last
			var view: Rect2=game.get_viewport_rect()
			var controls: Array=game.floor_callouts.control_rects()
			var placed: Array=result.placed
			cases+=1
			var stations: Array=[]
			for other in game.model.s.stations.size(): stations.append(Status.station_rect(game.floor_callouts.station_point(other),zoom))
			for spot in placed:
				check(view.encloses(spot.rect),"zoom %.2f station %d: callout inside the view" % [zoom,index])
				check(not controls.any(func(rect): return rect.intersects(spot.rect)),"zoom %.2f station %d: callout off every HUD control" % [zoom,index])
				for other in stations.size():
					if other!=spot.station: check(not stations[other].intersects(spot.rect),"zoom %.2f: callout for %d off neighbouring machine %d" % [zoom,spot.station,other])
				for second in placed:
					if second!=spot: check(not second.rect.intersects(spot.rect),"zoom %.2f: callouts do not overlap" % zoom)
			if placed.any(func(spot): return spot.kind=="selected"):
				selected_shown+=1
				var label: Label=game.floor_callouts.labels[0]
				check(label.visible and label.get_theme_font_size("font_size")>=14 and label.text.contains("Selected"),"the selected callout is a visible 14 px label")
			else:
				check(game.hud.worker_card.visible and game.hud.worker_name.text==L.t(game.model.station_name(game.model.s.stations[index]))+Status.twin_number(game.model,index),"zoom %.2f station %d: with no free floor spot the selected machine stays legible in the inspector" % [zoom,index])
			alerts_shown+=placed.filter(func(spot): return spot.kind=="alert").size()
			overflowed+=result.overflow.size()
			if result.overflow.any(func(r): return r.kind=="alert") and result.has("overflow_chip"):
				check(not controls.any(func(rect): return rect.intersects(result.overflow_chip)),"the overflow chip covers no control")
	check(selected_shown>=cases/2,"the selected machine has a floor callout in most cases (%d of %d)" % [selected_shown,cases])
	check(alerts_shown>0,"urgent alerts get callouts")
	game.build_mode=true
	game.floor_callouts.update()
	check(game.floor_callouts.last.placed.is_empty() and not game.floor_callouts.labels[0].visible,"callouts step aside in build mode")
	game.build_mode=false
	proved.append("ACC-179 %d selections at the 24×24/32-machine site over zooms 0.7–1.5: %d selected callouts, %d alert callouts, %d deferred to the inspector or overflow, none over a control, neighbour or each other" % [cases,selected_shown,alerts_shown,overflowed])
	game.queue_free()
	await settle()

## PX-085: on the mature workshop every handling unit and every truck at the site has a still row that
## matches what its sprite shows: the task it is moving on, and where a truck stands.
func vehicle_list() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/mature-workshop.json")).is_empty(),"the mature workshop loads")
	if game.shell.is_open(): game.shell.enter_session()
	game.reduced_motion=true
	var fleet: Dictionary=game.model.s.fleet
	var moving: bool=false
	var truck_seen: bool=false
	for tick in 240:
		game.model.tick()
		moving=moving or fleet.units.any(func(unit): return int(unit.move)>=0)
		truck_seen=truck_seen or fleet.trucks.any(func(truck): return truck.phase in ["Yard","At door"])
		if fleet.units.any(func(unit): return int(unit.move)>=0) and fleet.trucks.any(func(truck): return truck.phase in ["Yard","At door"]): break
	var rows: Array[Dictionary]=Status.vehicle_rows(game.model)
	var units: Array=rows.filter(func(row): return row.kind=="unit")
	check(units.size()==fleet.units.size() and not units.is_empty(),"every handling unit has a row (%d of %d)" % [units.size(),fleet.units.size()])
	var busy: int=0
	for index in fleet.units.size():
		var unit: Dictionary=fleet.units[index]
		var text: String=units[index].text
		check(text.begins_with(unit.name+" · tile %d,%d" % [int(unit.cell[0]),int(unit.cell[1])]),"%s's row names its tile" % unit.name)
		if int(unit.move)<0: continue
		busy+=1
		check(text.contains("Heading to pick up at") or text.contains("Carrying to"),"a moving unit says where it is going: "+text)
	var present: Array=fleet.trucks.filter(func(truck): return truck.phase in ["Yard","At door"])
	check(rows.filter(func(row): return row.kind=="truck" and row.id>=0).size()==present.size(),"every truck in the yard or at a door has a row")
	game.hud_panels.show_machine_overview()
	await settle(1)
	check(page(game).contains("VEHICLES · position, task and driver") and page(game).contains(units[0].text),"the machine board carries the vehicle list")
	check(busy>0 and truck_seen,"the sample includes a moving unit and a truck on site (%d moving)" % busy)
	game.queue_free()
	await settle()
	proved.append("PX-085 %d handling units and %d trucks with still rows under reduced motion" % [units.size(),present.size()])

extends "res://tests/test_case.gd"
## #544: a public crisis (ACC-4400 to ACC-4408, ACC-5863): working through a records system outage by stopping or on paper, the
## catch-up afterwards, answers to questions from outside that are compared with the records, quiet hours and recovery.

const Model=preload("res://game/sim/simulation.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const Crisis=preload("res://game/sim/public_crisis.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const SiteMarket=preload("res://game/sim/site_market.gd")
const Recall=preload("res://game/sim/recall_notice.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	outage()
	switching()
	moved_away()
	other_docks()
	recalled_lot()
	late_customer()
	incident()
	night()
	silence()
	await screens()
	if failures.is_empty(): print("PASS: public crisis %d checks: records outage, paper slips, statements, quiet hours, recovery and saves." % checks)
	quit(1 if not failures.is_empty() else 0)

func reload(model):
	var other=Model.new()
	other.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(other.validate_state() and Save.check_state(other.s),"the save reloads: "+other.state_problem())
	return other

func ticks(model, minutes: int) -> void:
	for minute in minutes: model.tick()

## The functioning shop after an hour, with its materials bought.
func shop():
	var model=Model.new()
	model.start_business(1)
	for kind in Model.MATERIALS.size(): model.buy_material(kind)
	ticks(model,60)
	return model

func refused(model, damage: Callable, label: String) -> void:
	var bad=model.copy_model()
	damage.call(bad.s)
	check(not (bad.validate_state() and Save.check_state(bad.s)),label)

func outage() -> void:
	var stop=shop()
	var paper=stop.copy_model()
	Maintenance.disrupt(stop,"systems",60,60,"shift_work")
	Maintenance.disrupt(paper,"systems",60,60,"manual_fallback")
	var before: Array=[int(stop.s.released),int(stop.s.completed),float(stop.s.cash)]
	var halted: bool=true
	for minute in 59:
		stop.tick()
		paper.tick()
		halted=halted and int(stop.s.released)==before[0] and stop.s.jobs.all(func(job): return int(job.get("dispatched_at",0))<=60)
	check(halted,"stopping: no order starts and none ships while the system is down")
	check(stop.s.jobs.any(func(job): return job.status=="Ready to dispatch") and stop.reason(stop.s.jobs.filter(func(job): return job.status=="Ready to dispatch")[0]).contains("when the records system is back"),"a finished order says why it waits")
	var event: Dictionary=paper.s.continuity.events[0]
	check(int(paper.s.released)>before[0] and int(paper.s.completed)>before[1],"on paper orders start and ship")
	check(int(event.cost)>0 and not event.slips.is_empty() and event.slips.all(func(id): return int(paper.s.jobs[int(id)].get("started",-1))>60 or int(paper.s.jobs[int(id)].get("dispatched_at",-1))>60),"it costs money each minute and every start or shipment has a slip: %s" % str(event.slips))
	var half=reload(paper)
	check(half.s.continuity.events[0]==event,"the slips survive a save in the outage")
	ticks(half,10)
	var twin=paper.copy_model()
	ticks(twin,10)
	check(Save.normalize(JSON.parse_string(JSON.stringify(half.s)))==Save.normalize(JSON.parse_string(JSON.stringify(twin.s))),"and the reloaded shop plays on the same")
	for minute in 4:
		stop.tick()
		paper.tick()
	check(event.state=="ended" and stop.s.continuity.events[0].state=="ended","the system comes back")
	check(int(stop.s.jobs.filter(func(job): return int(job.get("dispatched_at",0))>60).size())>0,"then the stopped shop ships again")
	check(stop.on_time()<paper.on_time(),"stopping made a promise late that paper kept")

	# The catch-up: an order started on paper is finished, but does not ship before its slip is entered.
	var on_paper: Array=event.slips.filter(func(id): return int(paper.s.jobs[int(id)].get("started",-1))>60 and not paper.s.jobs[int(id)].has("dispatched_at"))
	check(not on_paper.is_empty() and Maintenance.recover(paper,1,Crisis.clerk(paper)).contains("paper slips"),"the outage cannot be closed before the slips are entered")
	for minute in 60:
		if paper.s.jobs[int(on_paper[0])].status=="Ready to dispatch": break
		paper.tick()
	ticks(paper,8)
	var waiting: Dictionary=paper.s.jobs[int(on_paper[0])]
	check(waiting.status=="Ready to dispatch" and paper.reason(waiting).contains("paper slip"),"it waits, finished, for its slip")
	var by: int=Crisis.clerk(paper)
	check(Crisis.enter_slips(paper,1,99).contains("on the floor") and not event.has("entry"),"someone has to be there")
	var worked: int=int(paper.s.workers[by].worked)
	check(Crisis.enter_slips(paper,1,by).contains("leaves the floor"),"one person enters them")
	check(int(event.entry.until)-int(paper.s.minute)==Crisis.SLIP_MINUTES*event.slips.size(),"for a time that grows with the slips")
	check(Crisis.enter_slips(paper,1,by).contains("no paper slips"),"once")
	ticks(paper,int(event.entry.until)-int(paper.s.minute)-1)
	check(int(paper.s.workers[by].worked)==worked and waiting.status=="Ready to dispatch","that person does no other work meanwhile and the order still waits")
	check(reload(paper).s.continuity.events[0]==event,"the half-done catch-up survives a save")
	ticks(paper,8)
	check(waiting.has("dispatched_at") and Crisis.caught_up(paper.s,event),"then it ships")
	paper.s.business.lead=0
	stop.s.business.lead=0
	check(Maintenance.recover(paper,1,0).contains("quantities intact") and Maintenance.recover(stop,1,0).contains("quantities intact"),"both shops close the outage with the records intact")
	check(Crisis.recovery(reload(paper)).filter(func(step): return str(step.text).begins_with("Records")).all(func(step): return step.done),"and it is recovered")
	refused(paper,func(s): s.continuity.events[0].slips.append(999),"a slip for no order is refused")
	refused(paper,func(s): s.continuity.events[0].entry.until+=1,"a wrong catch-up time is refused")
	refused(paper,func(s): s.continuity.events[0].erase("entry"),"a closed outage without its catch-up is refused")
	refused(paper,func(s): s.continuity.events[0].kind="transport","slips belong to a records outage")

## Someone who entered the slips and recorded the recovery can still be the one who goes to a second site.
func moved_away() -> void:
	var model=shop()
	Maintenance.disrupt(model,"systems",60,30,"manual_fallback")
	ticks(model,31)
	var event: Dictionary=model.s.continuity.events[0]
	var last: int=model.s.workers.size()-1
	event.entry={"by":last,"from":int(model.s.minute),"until":int(model.s.minute)+Crisis.SLIP_MINUTES*event.slips.size()}
	ticks(model,Crisis.SLIP_MINUTES*event.slips.size()+1)
	Maintenance.recover(model,int(event.id),0)
	check(event.state=="recovered","the recovery is recorded")
	event.recovered.by=last
	SiteMarket.take_last_worker(model.s)
	check(int(event.entry.by)==-1 and int(event.recovered.by)==-1,"their name leaves the outage records")
	reload(model)

func switching() -> void:
	var model=shop()
	check(Crisis.respond(model,1,"manual_fallback").contains("not open"),"there is nothing to change without an outage")
	Maintenance.disrupt(model,"systems",60,60,"shift_work")
	ticks(model,20)
	check(not model.s.continuity.events[0].has("slips"),"no slips while stopped")
	check(Crisis.respond(model,1,"manual_fallback").contains("paper") and Crisis.alerts(model)[0].issue=="Records system down","the player can change to paper in the middle")
	ticks(model,20)
	check(model.s.continuity.events[0].has("slips") and int(model.s.continuity.events[0].cost)<=Maintenance.FALLBACK_COST*20,"slips and cost start with the change")
	reload(model)
	var row: Dictionary=Maintenance.compare_responses(shop(),"systems",60,60,120)
	check(row.manual_fallback.on_time>row.shift_work.on_time and row.shift_work.cash>row.manual_fallback.cash,"on this floor paper keeps a promise and stopping keeps cash: %s" % str(row))

## A slip also holds an order on a floor without invoices and on one with booked carriers.
func other_docks() -> void:
	var training=Model.new()
	var carrier=Scenario.parse(FileAccess.get_file_as_string("res://Training/fabrication-shop.json")).model
	check(not training.s.has("finance") and carrier.s.has("shipping"),"one floor has no invoices, the other booked carriers")
	for model in [training,carrier]:
		Maintenance.disrupt(model,"systems",int(model.s.minute),20,"manual_fallback")
		var event: Dictionary=model.s.continuity.events[0]
		ticks(model,22)
		check(event.state=="ended" and event.has("slips"),"orders start on paper")
		var held: Callable=func(): return event.slips.filter(func(id): return model.s.jobs[int(id)].status=="Ready to dispatch")
		for minute in 200:
			if not held.call().is_empty(): break
			model.tick()
		check(not held.call().is_empty(),"one is finished")
		if held.call().is_empty(): continue
		var job: Dictionary=model.s.jobs[int(held.call()[0])]
		ticks(model,5)
		check(job.status=="Ready to dispatch" and not job.has("packing_ready_at") and not job.has("packed_at") and model.reason(job).contains("paper slip"),"it is neither packed nor sent before its slip is entered")
		check(Crisis.enter_slips(model,1,Crisis.clerk(model)).contains("leaves the floor"),"the slips are entered")
		for minute in 250:
			if job.status!="Ready to dispatch": break
			model.tick()
		check(job.status in ["In transit","Delivered"],"and then it goes: "+model.reason(job))
		reload(model)

## A lot held after three orders have shipped.
func recalled_lot() -> void:
	var model=Model.new()
	model.start_business(1)
	while model.s.completed<3 and not model.shift_ended(): model.tick()
	check(Crisis.topics(model).all(func(topic): return topic.kind=="late"),"nobody asks about a lot that is not recalled")
	var lot: int=int(model.s.jobs[0].material_lots[0].id)
	model.set_material_lot_hold(lot,true)
	check({"kind":"lot","ref":lot} in Crisis.topics(model),"a recall after shipping raises a question")
	var known: Dictionary=Crisis.facts(model,"lot",lot)
	check(known.out==Recall.totals(Recall.rows(model,"lot",lot)).out and known.checked==0,"the facts are the recall's own numbers")
	var other: Array=[model.s.cash,JSON.stringify(model.s.business)]
	check(Crisis.speak(model,"lot",lot,"claim").is_empty(),"the player can say every unit is back")
	check(other==[model.s.cash,JSON.stringify(model.s.business)],"saying it costs nothing and moves no standing")
	check(Crisis.alerts(model).is_empty() and Crisis.statements(model.s)[0].state=="open","nothing comes back at once")
	var honest=model.copy_model()
	var kept=model.copy_model()
	ticks(model,Crisis.CHECK_MINUTES)
	check(Crisis.statements(model.s)[0].state=="contradicted" and Crisis.alerts(model).size()==1 and Crisis.alerts(model)[0].issue=="Public statement is wrong","half an hour later the records contradict it")
	check(str(model.s.event_history).contains("The records contradict what was said"),"and the event log says so")
	check(not Crisis.speak(model,"lot",lot,"claim").is_empty() and not Crisis.speak(model,"lot",lot,"decline").is_empty(),"only the facts can follow")
	check(reload(model).s.public_crisis==model.s.public_crisis,"the statements survive a save")
	check(Crisis.speak(model,"lot",lot,"facts").is_empty() and Crisis.alerts(model).is_empty() and Crisis.statements(model.s)[0].state=="closed","the facts put it right")
	check(not Crisis.speak(model,"lot",lot,"facts").is_empty(),"nothing is said twice without news")
	model.record_lot_sample(lot,4,1,"One crack in four.")
	check(Crisis.has_question(model,{"kind":"lot","ref":lot}) and Crisis.speak(model,"lot",lot,"facts").is_empty(),"a failed check is news")
	check(Crisis.speak(honest,"lot",lot,"facts").is_empty() and Crisis.statements(honest.s)[0].state=="closed","a claim can be put right before anyone checks it")
	# The same claim is no trouble once the goods are really back.
	for row in Recall.rows(kept,"lot",lot):
		while kept.s.jobs[row.ref].status!="Delivered": kept.tick()
		kept.accept_customer_return(row.ref)
	ticks(kept,Crisis.CHECK_MINUTES)
	check(Crisis.statements(kept.s)[0].state=="held" and Crisis.alerts(kept).is_empty(),"taking every unit back makes the claim true")
	check(Crisis.recovery(kept).any(func(step): return str(step.text).contains("every shipped unit") and step.done),"and that step of the recovery is done")
	refused(model,func(s): s.public_crisis.statements[0].ref=99,"a statement about no lot is refused")
	refused(model,func(s): s.public_crisis.statements[0].state="held ","an unknown outcome is refused")
	refused(model,func(s): s.public_crisis.statements[0].facts.erase("out"),"a statement without its facts is refused")
	refused(model,func(s): s.public_crisis.statements[0].check_at+=5,"a moved check is refused")
	refused(model,func(s): s.public_crisis.erase("quiet_hours"),"a broken record is refused")

func late_customer() -> void:
	var model=Model.new()
	model.start_business(1)
	reload(model)
	check(not model.s.has("public_crisis") and Crisis.recovery(model).is_empty(),"a save without any of this loads")
	while Crisis.late_order(model)<0 and not model.shift_ended(): model.tick()
	var late: int=Crisis.late_order(model)
	check(late>=0 and int(model.s.minute)-int(model.s.jobs[late].due)==Crisis.LATE_NEWS and Crisis.facts(model,"late",late)=={"delivered":false,"late":Crisis.LATE_NEWS},"half an hour past its promise an order is news")
	check(Crisis.speak(model,"late",late,"unknown").is_empty(),"the player can say what is not known and promise an update")
	check(Crisis.answer_issue(model,"late",late,"unknown")!="" and Crisis.answer_issue(model,"late",late,"facts")=="","the update can be given early")
	var early=model.copy_model()
	Crisis.speak(early,"late",late,"facts")
	for shift in 2:
		for minute in Crisis.UPDATE_MINUTES:
			model.tick()
			early.tick()
		if model.shift_ended():
			model.next_business_shift()
			early.next_business_shift()
	check(Crisis.statements(model.s)[0].state=="due" and Crisis.alerts(model)[0].issue=="Public update due","a promised update that is not given falls due")
	check(Crisis.statements(early.s)[0].state=="closed" and Crisis.alerts(early).is_empty(),"one that was given does not")
	check(Crisis.answer_issue(model,"late",late,"decline").contains("update you promised") and Crisis.speak(model,"late",late,"facts").is_empty() and Crisis.alerts(model).is_empty(),"giving it clears the alert")
	reload(model)

func incident() -> void:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.safety_incidents=[{"station":0,"minute":5,"hazard":"Guard fault","control_minutes":10}]
	var model=Scenario.parse(JSON.stringify(data)).model
	ticks(model,4)
	check(Crisis.topics(model).is_empty(),"nobody asks about an incident that has not happened")
	ticks(model,1)
	check(Crisis.topics(model)==[{"kind":"incident","ref":0}] and not Crisis.facts(model,"incident",0).controlled,"an incident raises a question")
	Crisis.speak(model,"incident",0,"decline")
	check(Crisis.statements(model.s)[0].state=="said" and Crisis.answer_issue(model,"incident",0,"claim")=="","declining is recorded and the player may still speak later")
	Crisis.speak(model,"incident",0,"claim")
	var controlled=model.copy_model()
	ticks(controlled,10)
	controlled.close_safety_incident(0,"Guard refitted and tested.")
	ticks(controlled,20)
	ticks(model,30)
	check(Crisis.statements(model.s)[1].state=="contradicted" and Crisis.alerts(model)[0].category=="Safety","saying the machine is safe comes back when nobody has checked it")
	check(Crisis.statements(controlled.s)[1].state=="held","and stands when the controls were checked")
	check(range(model.s.workers.size()).all(func(i): return Talk.state_for(model,i).voice==Talk.state_for(controlled,i).voice-Crisis.UNTRUE_VOICE),"ACC-4723: the crew speak up less after a false word about safety, and not after a true one")
	reload(model)

## ACC-4722: a broken promise of quiet nights shuts the gate at night; time alone does not open it, the facts do.
func landlord(model) -> void:
	check(Crisis.gate_shut(model.s) and not Crisis.quiet_hours(model.s) and Crisis.dispatch_issue(model.s,{"id":-1}).contains("06:00"),"the landlord shuts the gate, whatever the owner's own rule is")
	var broken: int=Crisis.night_loads(model.s)
	var silent=reload(model)
	silent.s.minute=int(silent.s.minute)+3*1440
	check(Crisis.gate_shut(silent.s),"three days of silence do not open it")
	check(Crisis.recovery(model).any(func(step): return step.text=="The gate is open at night again" and not step.done),"it is a step still to do")
	check(Crisis.speak(model,"night",0,"facts").is_empty() and Crisis.gate_shut(model.s),"after the facts it stays shut for the rest of that night")
	var opens: int=int(model.s.public_crisis.gate)
	check(opens>int(model.s.minute) and opens-int(model.s.minute)<=1440 and not Crisis.quiet(opens) and Crisis.quiet(opens-1),"until six in the morning: %d" % opens)
	check(reload(model).s.public_crisis==model.s.public_crisis,"the gate survives a save")
	refused(model,func(state): state.public_crisis.gate=-2,"a gate that never was is refused")
	ticks(model,opens-int(model.s.minute))
	check(not Crisis.gate_shut(model.s) and Crisis.night_loads(model.s)==broken,"no load left meanwhile, and in the morning it is open")
	check(Crisis.recovery(model).any(func(step): return step.text=="The gate is open at night again" and step.done),"and the step is done")

## Loads really leave during an unattended night; the owner's rule stops them, a promise alone does not.
func night() -> void:
	var model=Model.new()
	model.start_business(1)
	set_cash(model,60000)
	for index in [0,1]:
		model.s.workers[index].role="fabrication"
		model.s.workers[index].skills=[0,1,2]
	Delegation.appoint(model,"floor",0,1,500)
	for worker in model.s.workers: worker.erase("weekly_availability")
	for kind in Model.MATERIALS.size():
		for lot in 3: model.buy_material(kind)
	model.s.cap=2
	ticks(model,100)
	model.s.release_paused=true # the later orders are left for the night
	ticks(model,Model.SHIFT_LENGTH-100)
	var started: String=model.start_night()
	check(started.is_empty() and Crisis.topics(model).all(func(topic): return topic.kind!="night"),"the floor runs overnight and no neighbour asks yet: "+started)
	check(not Crisis.quiet(839) and Crisis.quiet(840) and Crisis.quiet(1319) and not Crisis.quiet(1320),"quiet hours are 22:00 to 06:00")
	ticks(model,839-int(model.s.minute))
	model.s.release_paused=false

	var ruled=model.copy_model()
	var warned=model.copy_model()
	check(Crisis.give_notice(warned).is_empty() and Crisis.told(warned.s,Crisis.next_morning(840)),"at 21:59 the neighbours can still hear about tonight")
	check(not Crisis.give_notice(warned).is_empty(),"once is enough")
	ticks(warned,250)
	check(warned.s.jobs.any(func(job): return Crisis.quiet(int(job.get("dispatched_at",0)))) and Crisis.night_loads(warned.s)==0 and Crisis.silent_nights(warned.s)==0,"a load leaves in that night and nobody has to ask")
	reload(warned)
	for minute in 200:
		if Crisis.night_loads(model.s)>0: break
		model.tick()
	check(Crisis.night_loads(model.s)==1 and {"kind":"night","ref":0} in Crisis.topics(model),"a load leaves in the night and a neighbour asks")
	check(Crisis.silent_nights(model.s)==1,"it is a night nobody told them about")
	reload(model)
	check(Crisis.speak(model,"night",0,"claim").is_empty() and Crisis.silent_nights(model.s)==0,"the player can promise quiet nights")
	check(Crisis.notice_issue(model.s).contains("promised"),"a promise leaves no room for notice")
	model.tick()
	check(Crisis.statements(model.s)[0].state=="open","the promise stands while it is kept")
	for minute in 400:
		if Crisis.night_loads(model.s)>1: break
		model.tick()
	model.tick()
	check(Crisis.statements(model.s)[0].state=="contradicted" and Crisis.alerts(model)[0].category=="Delivery","the next load at night breaks it")
	reload(model)
	landlord(model)
	Crisis.set_quiet_hours(ruled,true)
	ticks(ruled,300)
	var ready: Array=ruled.s.jobs.filter(func(job): return job.status=="Ready to dispatch")
	check(Crisis.night_loads(ruled.s)==0 and not ready.is_empty() and ruled.reason(ready[0]).contains("06:00"),"with the rule set nothing leaves and a finished order says why")
	reload(ruled)
	ticks(ruled,1330-int(ruled.s.minute))
	check(ruled.s.jobs.any(func(job): return int(job.get("dispatched_at",0))>=1320),"in the morning the loads leave")
	check(ruled.s.jobs[int(ready[0].id)].get("dispatched_at",0)>=1320,"so quiet nights cost delivery time")

## One load of the floor's own dispatch leaves at 22:10 of the given night.
func leave(model, night: int) -> void:
	model.s.minute=850+night*1440
	var job: Dictionary=model.new_order(model.s.jobs.size(),0)
	var door: Vector2i=model.dispatch_cell()
	job.merge({"status":"Ready to dispatch","cell":[door.x,door.y]},true)
	model.s.jobs.append(job)
	check(model.dispatch_order(job)>=0 and Crisis.valid_state(model.s),"the load of night %d leaves" % night)

## Neighbours who hear nothing go to the landlord after the third night; a word, or notice, keeps the gate open.
func silence() -> void:
	var start=shop()
	var silent=start.copy_model()
	leave(silent,0)
	leave(silent,0)
	check(Crisis.silent_nights(silent.s)==1 and Crisis.alerts(silent).is_empty(),"two loads in one night are one night")
	leave(silent,2)
	check(Crisis.alerts(silent).map(func(row): return row.issue)==["Neighbours not told"] and not Crisis.gate_shut(silent.s),"after two nights the inbox warns")
	var spoken=silent.copy_model()
	leave(silent,3)
	check(Crisis.gate_shut(silent.s) and Crisis.silent_nights(silent.s)==0 and Crisis.valid_state(silent.s),"after the third the gate is shut")
	check(Crisis.speak(silent,"night",0,"facts").is_empty() and int(silent.s.public_crisis.gate)==Crisis.next_morning(850+3*1440),"the facts open it from the next morning")
	check(Crisis.speak(spoken,"night",0,"decline").is_empty() and Crisis.silent_nights(spoken.s)==2,"no comment is no word")
	check(Crisis.speak(spoken,"night",0,"facts").is_empty() and Crisis.alerts(spoken).is_empty(),"the facts are")
	leave(spoken,3)
	check(not Crisis.gate_shut(spoken.s) and Crisis.silent_nights(spoken.s)==1,"and the count starts again")

	var warned=start.copy_model()
	for night in 5:
		warned.s.minute=300+night*1440
		check(Crisis.give_notice(warned).is_empty()==(night<2),"two notices in a week, night %d" % night)
		if night<2: leave(warned,night)
	check(Crisis.night_loads(warned.s)==0 and not Crisis.topics(warned).any(func(topic): return topic.kind=="night"),"nobody asks about nights they knew of")
	warned.s.minute=300+7*1440
	check(Crisis.notice_issue(warned.s).is_empty(),"a week later there is room again")
	Crisis.set_quiet_hours(warned,true)
	check(not Crisis.notice_issue(warned.s).is_empty(),"no notice is needed while loads stay in")
	for damage in [func(record): record.nights=[],func(record): record.nights=[1321],func(record): record.notice=[1320,1320],func(record): record.notice=[1320+90*1440],func(record): record.nights=[1320,2760,4200]]:
		var bad: Dictionary=warned.s.duplicate(true)
		damage.call(bad.public_crisis)
		check(not Crisis.valid_state(bad),"a damaged record of nights is refused: "+str(bad.public_crisis))

func page(game) -> String:
	return game.report_text.text

func press(game, prefix: String) -> void:
	for button in game.report_links.get_children():
		if button is Button and not button.is_queued_for_deletion() and button.text.begins_with(prefix):
			button.pressed.emit()
			return
	check(false,"link '%s' is offered: %s" % [prefix,str(game.report_links.get_children().filter(func(b): return b is Button and not b.is_queued_for_deletion()).map(func(b): return b.text))])

func screens() -> void:
	L.install()
	L.select_locale("en")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 3: await process_frame
	game.shell.close_menu()
	game.model=shop()
	game.ghost=game.model.copy_model()
	game.refresh()
	game.shell.settings.set_value("gameplay","trainer_controls",true) # G-192: a draft is for trainers
	game.operations_desk.open_desk()
	press(game,"Public crisis")
	game.shell.settings.set_value("gameplay","trainer_controls",false)
	check(page(game).contains("Draft: nobody") and page(game).contains("No serious event"),"the safety and quality desk opens it, marked as a draft")
	press(game,"Records system outage")
	press(game,"Compare the answers")
	check(page(game).contains("Work on paper: ") and page(game).contains("Stop starting and shipping: ") and not game.model.s.has("continuity"),"copies are compared and the real floor is left alone")
	press(game,"Records system goes down now for")
	press(game,"Outage 1: start working on paper")
	check(game.model.s.continuity.events[0].response=="manual_fallback","the answer is changed from the page")
	game.model.tick()
	game.refresh()
	check(game.alert_inbox.inbox.any(func(entry): return entry.issue=="Records system down"),"the outage is in the alert inbox")
	while game.model.s.continuity.events[0].state!="ended": game.model.tick()
	game.refresh()
	var row: Array=game.alert_inbox.inbox.filter(func(entry): return entry.issue=="Paper slips to enter")
	check(row.size()==1,"so are the slips")
	game.alert_inbox.jump(row[0])
	check(page(game).contains("Orders on paper slips"),"and the alert leads to them")
	game.operations_desk.show_continuity()
	press(game,"Disruption 1: enter the paper slips")
	press(game,game.model.s.workers[Crisis.clerk(game.model)].name+" enters the slips")
	check(game.model.s.continuity.events[0].has("entry") and page(game).contains("is entering the slips until"),"one press sends someone to enter them")
	var lot: int=int(game.model.s.jobs[0].material_lots[0].id)
	game.model.set_material_lot_hold(lot,true)
	game.inspect_material_lot(lot,-1,-1)
	press(game,"A journalist asks about this lot")
	check(page(game).contains("WHAT THEY DO NOT SHOW") and page(game).contains("We do not yet know which of the units"),"the lot page leads to the question, with known and unknown apart")
	press(game,"Give a firm assurance")
	check(Crisis.statements(game.model.s).size()==1 and page(game).contains("waiting to be checked"),"the answer is kept with its words")
	ticks(game.model,Crisis.CHECK_MINUTES)
	game.refresh()
	row=game.alert_inbox.inbox.filter(func(entry): return entry.issue=="Public statement is wrong")
	check(row.size()==1,"the contradiction reaches the inbox")
	game.alert_inbox.jump(row[0])
	check(page(game).contains("the records say otherwise") and page(game).contains("The records now: Lot"),"and shows what the records say")
	game.operations_desk.crisis.show_questions()
	press(game,"Tell the neighbours about loads in the coming night")
	check(Crisis.told(game.model.s,Crisis.coming_night(int(game.model.s.minute))) and page(game).contains("The neighbours know that loads may leave"),"notice is given from the questions page")
	Crisis.section(game.model).nights=[1320,2760]
	game.model.s.minute=2800
	game.refresh()
	row=game.alert_inbox.inbox.filter(func(entry): return entry.issue=="Neighbours not told")
	check(row.size()==1,"two silent nights reach the inbox")
	game.alert_inbox.jump(row[0])
	check(page(game).contains("nobody told the neighbours about: 2"),"and lead to the neighbours: "+page(game))
	game.operations_desk.crisis.show_questions()
	press(game,"Keep loads in from 22:00 to 06:00")
	check(Crisis.quiet_hours(game.model.s),"the quiet-hours rule is on the questions page")
	# Every line of these pages, the log and the reasons in Spanish.
	L.select_locale("es")
	var crisis=game.operations_desk.crisis
	for screen in [crisis.open,crisis.show_records,crisis.show_questions,func(): crisis.show_topic("lot",lot)]:
		screen.call()
		check(page(game).get_slice("\n",0).ends_with("borrador, sin revisar"),"the first line marks the draft")
		for word in ["Draft","Records","records","journalist","slip","Lot ","Say ","units","on hold","minutes"]: check(not page(game).contains(word),"%s in Spanish: %s" % [word,page(game)])
		for button in game.report_links.get_children():
			if button is Button and not button.is_queued_for_deletion(): check(L.raw(button.text) in ["",button.text],"link in Spanish: "+button.text)
	var mine: Array=game.model.s.event_history.filter(func(event): return ["in public","paper slip","Records system down","quiet","Loads "].any(func(word): return event.text.contains(word))).map(func(event): return str(event.text))
	check(mine.size()>=5,"the log holds what was done: "+str(mine))
	for text in mine+["Asked in public about late order 04: said what is not known and promised an update by minute 90.","The public update promised about safety incident: Guard fault at Cutting is due.","Asked in public about loads leaving at night: declined to answer.",
		"The neighbours know that loads may leave in the coming night.","Loads left on two nights and nobody told the neighbours. After a third night they go to the landlord.","The neighbours went to the landlord, because nobody told them about the loads at night. The gate is shut from 22:00 to 06:00.",
		"The neighbours were promised quiet nights. The landlord now shuts the gate from 22:00 to 06:00.","The crew know that nobody had checked the machine. They will speak up less readily."]:
		var shown: String=L.dynamic(text)
		check(shown!=text and not ["public ","order","incident:","loads","slip","lot "].any(func(word): return shown.contains(word)),"log line in Spanish: "+shown)
	for text in ["Passed inspection. Loads wait until 06:00.","Passed inspection. It ships when the records system is back.","Passed inspection. It ships once its paper slip is in the records."]: check(L.dynamic(text)!=text,"reason in Spanish")
	L.select_locale("en")
	game.queue_free()
	for i in 3: await process_frame

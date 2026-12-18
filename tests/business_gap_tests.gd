extends "res://tests/test_case.gd"
## ACC-1460..1466: the missing parts of #21 #31 #34 #36 #136 #144 #146, in the real game where a player reaches them.
const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Inventory=preload("res://game/sim/inventory_policy.gd")
const Routes=preload("res://game/sim/route_model.gd")
const CashOutlook=preload("res://game/sim/cash_outlook.gd")
const Suppliers=preload("res://game/sim/supplier_performance.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")

var game

func settle() -> void:
	for frame in 3: await process_frame

func link(text: String) -> Button:
	for child in game.report_links.get_children():
		if child is Button and child.text.begins_with(text) and not child.is_queued_for_deletion(): return child
	return null

func press(text: String) -> bool:
	var found: Button=link(text)
	check(found!=null,"the page offers '%s'" % text)
	if found==null: return false
	found.pressed.emit()
	await settle()
	return true

func confirm(title: String) -> void:
	for child in game.get_children():
		if child is ConfirmationDialog and child.title==title and not child.is_queued_for_deletion():
			child.confirmed.emit()
			await settle()
			return
	check(false,"a dialog titled "+title)

## #21: release revision 2, issue its kit, stock the finished units, ship them and invoice the order from the screen.
func revisioned_order() -> void:
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/revisioned-parts.json")).is_empty(),"Revisioned Parts starts")
	var model=game.model
	var definition: Dictionary=model.s[Routes.KEY]
	game.production_surface.set_default("module",2)
	var order: Dictionary=game.production_surface.release("module",4)
	check(not order.has("error") and int(order.revision)==2,"revision 2 released: "+str(order.get("error","")))
	var book: Dictionary=model.s[Inventory.KEY]
	for line in [["drive@1",12],["harness@1",4]]:
		var reservation: Dictionary=Inventory.reserve(book,"WO 1",line[0],line[1],0).reservation
		for lot in book.lots.filter(func(entry): return int(entry.reservation)==int(reservation.id)): lot.zone="lineside"
		game.inventory_surface.show_ledger()
		await press("Issue reservation %d to WO 1" % (int(reservation.id)+1))
		check(reservation.status=="issued","the kit is issued: "+game.status.text)
	for step in ["assemble","test"]: check(Routes.complete_operation(definition,order,step).is_empty(),step+" completes")
	game.inventory_surface.show_ledger()
	await press("Stock the output of WO 1")
	var made: Array=book.lots.filter(func(entry): return entry.origin=="produced")
	check(made.size()==1 and made[0].item=="module@2" and int(made[0].quantity)==4,"four revision-2 modules are stocked: "+game.status.text)
	check(link("Stock the output of WO 1")==null,"an order is stocked once")
	var job: Dictionary=model.s.jobs[0]
	var receivables: int=int(model.s.finance.receivables)
	for shipment in [["SHIP-1",1],["SHIP-2",3]]:
		game.inventory_surface.show_ledger()
		await press("Ship Lot %d" % (int(made[0].id)+1))
		for child in game.get_children():
			if child is ConfirmationDialog and not child.is_queued_for_deletion():
				for field in child.find_children("*","SpinBox",true,false): field.value=shipment[1]
		await confirm("Ship Lot %d" % (int(made[0].id)+1))
		await press("Invoice shipment %s" % shipment[0])
		for child in game.get_children():
			if child is ConfirmationDialog and not child.is_queued_for_deletion():
				check(int(child.find_children("*","SpinBox",true,false)[0].value)==4,"the order size defaults to all four units, not this shipment")
		await confirm("Invoice %s" % shipment[0])
	check(job.status=="Delivered" and job.shipments.map(func(row): return int(row.units))==[1,3],"two shipments invoice the whole order: "+str(job.get("shipments",[])))
	check(int(model.s.finance.receivables)-receivables==int(job.price) and model.validate_state(),"receivables rise by exactly the order price: %d, %d, %d, %s" % [receivables,int(model.s.finance.receivables),int(job.price),str(model.state_problem())])

## #31: an unrelated extra purchase does not move a later order's lateness draw.
func supplier_draws() -> void:
	var arrivals: Array=[]
	for extra in [false,true]:
		var model=Model.new()
		model.start_business(1)
		model.s.cash=100000
		check(Suppliers.configure(model,{Model.SUPPLIERS[0].name:{"late_percent":50,"late_minutes":30},Model.SUPPLIERS[1].name:{"late_percent":50,"late_minutes":30}}).is_empty(),"profiles set")
		if extra: model.buy_material(1,1)
		var minutes: Array=[]
		for n in 8:
			var refused: String=model.buy_material(0,0)
			check(refused.contains("Arrival"),"order placed: "+refused)
			minutes.append(int(model.s.supply.purchases[-1].expected_arrival))
		arrivals.append(minutes)
	check(arrivals[0]==arrivals[1] and arrivals[0].min()!=arrivals[0].max(),"same draws with and without the extra order: "+str(arrivals))

## #34: Hard campaign, cash still positive, and the forecast names where the money is from the journal.
func shortage_cause() -> void:
	game.next_difficulty=2
	game.launch_business(1,false)
	var model=game.model
	var job: Dictionary=model.s.jobs[0]
	job.price=1900 # above the $1,280 of declared opening stock, so invoices stay the largest
	job.payment_term=100000
	model.deliver_order(job)
	model.spend(float(model.s.cash)-5.0)
	var forecast: Dictionary=CashOutlook.forecast(model)
	check(model.s.cash>0 and not forecast.shortage.is_empty(),"cash is positive and a shortage is forecast")
	check(forecast.get("tied",{}).get("receivables")==Ledger.balance(model,"receivables")/100 and forecast.tied.largest=="receivables","the journal names unpaid invoices: "+str(forecast.get("tied")))
	game.finance_surface.show_cash()
	check(game.report_text.text.contains("owed to you $1,900") and game.report_text.text.contains("Largest cause outside cash: unpaid invoices."),game.report_text.text)

## #36: from the map, both promises are stated and kept in the results, and a replay still shows the earlier run.
func rush_showcase() -> void:
	game.shell.open_campaign()
	game.shell.select_campaign_site(3)
	var brief: String=game.shell.menu_box.get_node("Brief").text
	check(brief.contains("minute 190") and brief.contains("minute 217"),"the map brief states both commitments: "+brief)
	var results: Array=[]
	for run in 2:
		if run==0: game.shell.launch_campaign_selection()
		else: game.report_replay.pressed.emit()
		await settle()
		check(game.model.s.minute==0 and [int(game.model.s.jobs[0].due),int(game.model.s.jobs[4].due)]==[190,217],"the floor holds the same two promises")
		game.material_buttons[1].pressed.emit()
		game.set_speed(60)
		for frame in 700:
			if game.session_ended(): break
			if not game.running: game.play_button.pressed.emit()
			game._process(game.SECONDS_PER_TICK/60.0)
			await process_frame
		results.append([int(game.model.s.jobs[0].finished),int(game.model.s.jobs[4].finished)])
		var text: String=game.report_text.text
		check(text.contains("due minute 190") and text.contains("due minute 217"),"the results state both commitments: "+text.left(200))
		check(text.contains("Your earlier run: control module")==(run==1),"only a replay shows an earlier run: "+text.left(300))
	# One batch, receiving to dispatch: its material lot has a receipt, and the order records the issue and the delivery.
	var job: Dictionary=game.model.s.jobs[0]
	var trace: String="\n".join(job.get("trace",[]))
	check(not job.get("material_lots",[]).is_empty() and trace.contains("issued from inventory") and int(job.finished)>=0,"the rush batch traces from stock to delivery: "+trace)
	check(game.shell.campaign_progress.get_value("rush_order","previous",[])==results[0],"the first run is kept")

## #136: a purchase, the issue to an order and its cost of sales each name their record.
func named_entries() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.cash=100000
	model.buy_material(0,0)
	var job: Dictionary=model.s.jobs[0]
	model.book_cost(job,500,"raw_inventory","wip","issue")
	model.book_cost(job,500,"raw_inventory","wip","issue")
	model.deliver_order(job)
	var entries: Array=model.s.ledger.entries
	check(entries.any(func(e): return e.kind=="buy" and e.ref.begins_with("po:0:")),"the purchase names its purchase order")
	for kind in ["issue","sell"]:
		check(entries.any(func(e): return e.kind==kind and e.ref.begins_with("order:0:")),kind+" names its order")
	check(Ledger.valid_journal(model.s),"refs stay unique")
	var surface=game.finance_surface.get_script().new(game)
	var kept=game.model
	game.model=model
	check(surface.source({"kind":"buy","ref":"po:0:3"})=="Purchase order 1" and surface.source({"kind":"issue","ref":"order:0:4"}).begins_with("Order 01"),"the drill-down names them")
	game.model=kept

## #144 and #146: the instructor gets a certificate link only for a learner who passes, and can open one track.
func courses() -> void:
	var record=LearnerRecord.new()
	record.set_display_name("Pat")
	record.data.attempts=[]
	record.save_record()
	game.report_dialogs.show_cohort_view()
	check(link("Certificate for Pat")==null,"no certificate without a pass")
	var id: String=record.record_run("Regional Supply Relay",100,"2026-12-10T09:00:00")
	record.data.attempts[0].merge({"process_score":80,"rubric_version":1},true)
	record.save_record()
	check(not id.is_empty(),"the run is recorded")
	game.report_dialogs.show_cohort_view()
	await press("Certificate for Pat: Mba")
	check(game.report_text.text.contains("passed the Mba level") and game.report_text.text.contains("not an accreditation"),game.report_text.text)
	check(link("Certificate for Pat: Frontline")==null,"only the level passed")
	game.report_dialogs.show_curriculum()
	await press("Show Manager track")
	var text: String=game.report_text.text
	check(text.contains("The late kit") and not text.contains("Parts at the Bench") and not text.contains("late-kit.json"),"one track, by case name: "+text)

func run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.set_process(false)
	await revisioned_order()
	supplier_draws()
	shortage_cause()
	named_entries()
	await courses()
	await rush_showcase()
	if failures.is_empty(): print("PASS: business gap %d checks: ACC-1460 ACC-1461 ACC-1462 ACC-1463 ACC-1464 ACC-1465 ACC-1466 " % checks)
	else:
		for f in failures: printerr(f)
	quit(0 if failures.is_empty() else 1)

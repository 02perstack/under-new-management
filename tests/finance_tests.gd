extends SceneTree

const Reports=preload("res://game/ui/report_dialogs.gd")
const Model = preload("res://game/sim/simulation.gd")
const SaveValidation = preload("res://game/sim/save_validation.gd")
const Scenario = preload("res://game/sim/scenario_io.gd")
const Ledger = preload("res://game/sim/inventory_policy.gd")
const CashOutlook = preload("res://game/sim/cash_outlook.gd")
var failures=0

func expect(condition: bool, message: String) -> void:
	if not condition:
		failures+=1
		printerr(message)

func _initialize():
	var model=Model.new()
	model.start_business(1)
	model.s.cap=1
	var order: Dictionary=model.s.jobs[0]
	while order.status!="Ready to dispatch" and not model.shift_ended():
		model.tick()
	expect(Reports.order_settlement(order).is_empty(),"Inspection is not a receipt.")
	expect(order.status=="Ready to dispatch","Inspection should move the first order to dispatch.")
	expect(model.s.completed==0 and model.s.finance.receivables==0,"Inspection must not invoice or complete delivery.")
	model.tick()
	expect(order.status=="In transit" and order.dispatched_at>order.inspected_at,"Dispatch must follow inspection.")
	var cash_before_delivery: float=model.s.cash
	var carried: int=0
	for minute in range(Model.TRANSIT_TIME):
		carried+=model.carrying_charge(model.s.minute)
		model.tick()
	expect(Reports.order_settlement(order).contains("Invoice"),"Show payment terms after delivery.")
	expect(order.status=="Delivered" and order.finished==order.delivery_due,"Delivery must occur on the scheduled minute.")
	expect(model.s.finance.receivables==order.price and model.s.cash==cash_before_delivery-2*Model.TRANSIT_TIME-carried,"Delivery invoices without collecting cash.")
	for minute in range(Model.PAYMENT_TERM):
		model.tick()
	expect(Reports.order_settlement(order).contains("Customer paid"),"Show confirmed collection.")
	expect(order.paid_at==order.payment_due and model.s.finance.collected==order.price,"Cash must be collected on the due date.")
	expect(model.validate_state(),"The cash and receivables ledger must reconcile.")

	var rollover=Model.new()
	rollover.start_business(1)
	rollover.toggle_release_pause()
	rollover.s.minute=Model.SHIFT_LENGTH-2
	var late_dispatch: Dictionary=rollover.s.jobs[0]
	late_dispatch.status="Ready to dispatch"
	rollover.tick()
	rollover.tick()
	expect(late_dispatch.status=="In transit","The closing fixture must still be in transit.")
	rollover.next_business_shift()
	while rollover.s.minute<late_dispatch.delivery_due+Model.PAYMENT_TERM:
		rollover.tick()
	expect(rollover.s.completed==1 and rollover.s.finance.collected==late_dispatch.price,"Delivery and payment must finish in the new shift.")
	expect(rollover.validate_state(),"The ledger must reconcile after shift rollover.")
	var returns=Model.new()
	returns.start_business(1)
	returns.toggle_release_pause()
	var unpaid: Dictionary=returns.s.jobs[0]
	returns.deliver_order(unpaid)
	var cash: float=returns.s.cash
	expect(returns.accept_customer_return(0).begins_with("Return accepted"),"Unpaid return can be recorded.")
	expect(returns.s.finance.receivables==0 and returns.s.cash==cash,"Unpaid return cancels the receivable.")
	var paid: Dictionary=returns.s.jobs[1]
	returns.deliver_order(paid)
	returns.s.minute=paid.payment_due
	returns.advance_logistics()
	expect(returns.s.finance.collected==paid.price and not unpaid.has("paid_at"),"Returned invoice never collects.")
	cash=returns.s.cash
	returns.accept_customer_return(1)
	expect(Reports.order_settlement(paid)=="Payment refunded" and Reports.order_settlement(unpaid)=="Invoice cancelled","Distinguish refunds and cancelled invoices.")
	expect(returns.s.cash==cash-paid.price and returns.validate_state(),"Paid return refunds once and reconciles.")
	expect(not returns.accept_customer_return(1).begins_with("Return accepted"),"Repeat return cannot refund twice.")
	var source=FileAccess.get_file_as_string("res://Training/revised-eta.json")
	var site=Scenario.parse(source).model
	site.toggle_release_pause()
	var shipment: Dictionary=site.s.jobs[0]
	shipment.status="Ready to dispatch"
	site.tick()
	expect(shipment.has("dispatch_route") and site.cell_vec(shipment.dispatch_route.back())==site.dispatch_cell(),"In-house transfer keeps the route for the floor view.")
	expect(shipment.delivery_due==shipment.dispatched_at+shipment.dispatch_route.size()-1+Model.TRANSIT_TIME,"The saved route uses the same schedule as logistics.")
	expect(SaveValidation.check_state(JSON.parse_string(JSON.stringify(site.s))),"A shipment in transit survives the save format.")
	check_cash_outlook()
	check_planned_service()
	check_split_shipments()
	check_split_forecast()
	check_late_campaign_payment()
	print("Finance and fulfilment: %d failures." % failures)
	if failures==0: print("PASS: finance and fulfilment — inspection before dispatch, delivery on the scheduled minute, invoicing without early cash, collection on the due date, cross-shift delivery and payment, unpaid and paid customer returns without double refunds, in-house dispatch routes in saves, cash outlook forecasts and planned machine service; ledger reconciles throughout.")
	quit(1 if failures else 0)

func check_cash_outlook() -> void:
	var model=Model.new()
	expect(model.cash_outlook().is_empty(),"An untracked shift has no invoice forecast.")
	model.start_business(1)
	model.toggle_release_pause()
	model.s.business.bridge_due=Model.BRIDGE_AMOUNT
	model.s.minute=Model.SHIFT_LENGTH-4
	# Four workers default to $0.50/min. Give Mara an explicit $1 rate so
	# this fixture independently expects $2.50/min, including the override.
	model.s.workers[0].wage=1.0
	var first: Dictionary=model.s.jobs[0]
	first.payment_term=2
	var next_shift: Dictionary=model.s.jobs[1]
	var returned: Dictionary=model.s.jobs[2]
	model.deliver_order(first)
	model.deliver_order(next_shift)
	model.deliver_order(returned)
	model.accept_customer_return(returned.id)
	var before: Dictionary=model.s.duplicate(true)
	var forecast: Dictionary=model.cash_outlook()
	expect(forecast.wage_per_minute==2.5,"The forecast includes explicit wages and legacy default wages.")
	expect(model.s==before and forecast.payroll==10.0,"The forecast leaves state intact and uses existing wages.")
	expect(forecast.collections==first.price and forecast.after_shift==next_shift.price and forecast.events.size()==2,"Only unsettled, unreturned invoices are forecast.")
	var carried_to_low: int=0
	for minute in range(model.s.minute,first.payment_due): carried_to_low+=model.carrying_charge(minute)
	expect(carried_to_low>0,"The fixture's machines accrue carrying cost.")
	expect(forecast.low==model.s.cash-5.0-carried_to_low and forecast.low_minute==first.payment_due,"Cash low point includes wages and machine carrying cost that clear before same-minute collections.")
	while not model.shift_ended(): model.tick()
	expect(is_equal_approx(model.s.cash,forecast.close),"Known movements match simulated closing cash.")
	model.next_business_shift()
	expect(is_equal_approx(model.s.cash,forecast.after_bridge),"Projected bridge repayment uses the same reserve as rollover.")

func check_planned_service() -> void:
	var model=Model.new()
	model.start_business(1)
	model.toggle_release_pause()
	var station: Dictionary=model.s.stations[0]
	var cash: float=model.s.cash
	var next_minute: int=model.s.minute+1
	station.wear=70
	station.stop_work=true
	expect(model.schedule_station_service(0,next_minute).contains("planned"),"An idle window can be planned without spending.")
	expect(model.s.cash==cash and station.planned_service==next_minute,"Reserve the planned time without booking cash.")
	var serialized: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	expect(SaveValidation.check_state(serialized),"A valid service plan survives serialization.")
	serialized.stations[0].planned_service=Model.SHIFT_LENGTH
	expect(not SaveValidation.check_state(serialized),"Reject a saved start after the service window.")
	model.tick()
	expect(station.has("planned_service") and station.get("service_left",0)==0,"A stop-work hold defers scheduled maintenance.")
	station.stop_work=false
	model.tick()
	expect(not station.has("planned_service") and station.service_left==Model.SERVICE_TIME and model.s.finance.shift.upkeep==Model.SERVICE_COST,"The service starts and charges once when safe.")
	for minute in Model.SERVICE_TIME: model.tick()
	expect(station.wear==0 and station.service_left==0,"Scheduled service restores the machine after its full downtime.")
	model.schedule_station_service(0,model.s.minute+2)
	expect(model.cancel_station_service(0).contains("cancelled") and not station.has("planned_service"),"Cancellation clears pending service.")
	model.s.minute=Model.SHIFT_LENGTH-Model.SERVICE_TIME-1
	station.stop_work=true
	model.schedule_station_service(0,model.s.minute+1)
	model.tick()
	model.tick()
	expect(not station.has("planned_service") and model.s.finance.shift.upkeep==Model.SERVICE_COST,"An unsafe window expires without additional cost.")


## Gives the model an inventory ledger whose finished lots ship as the named shipments: {shipment: [item, units]}.
func ship_through_ledger(model, shipments: Dictionary) -> void:
	expect(Ledger.configure(model,{"items":{"part@1":{"unit":"ea"},"guard@1":{"unit":"ea"},"guard@2":{"unit":"ea"}},
		"zones":[{"id":"FG","kind":"finished","capacity":100,"cell":[2,0]}],"opening":[]}).is_empty(),"The ledger configures.")
	var ledger: Dictionary=model.s[Ledger.KEY]
	for id in shipments:
		var wo: int=ledger.lots.size()
		Ledger.new_lot(ledger,{"item":"part@1","quantity":1,"state":"wip","zone":"","work_order":wo})
		Ledger.sources(ledger,"part@1").opening+=1
		var made: Dictionary=Ledger.complete(ledger,wo,shipments[id][0],shipments[id][1],0,"r1","FG").get("lot",{})
		expect(Ledger.ship(ledger,int(made.id),shipments[id][1],id,0).has("lot"),"Ledger ships %s." % id)

## WIM-BOM-REF-001: each delivered shipment invoices its share of the order price; collections follow per shipment.
func check_split_shipments() -> void:
	var model=Model.new()
	model.start_business(1)
	model.toggle_release_pause()
	ship_through_ledger(model,{"A1":["guard@1",1],"A2":["guard@1",3],"B1":["guard@2",2],"B2":["guard@2",4],"X1":["guard@2",1]})
	var a: Dictionary=model.s.jobs[0]
	var b: Dictionary=model.s.jobs[1]
	a.price=400
	b.price=720
	a.payment_term=30
	b.payment_term=30
	var plan: Array=[[30,"A1",a,1,4,"guard@1"],[60,"A2",a,3,4,"guard@1"],[80,"B1",b,2,6,"guard@2"],[100,"B2",b,4,6,"guard@2"]]
	var expected: Dictionary={30:[100,0],60:[300,100],80:[540,100],90:[240,400],100:[720,400],110:[480,640],130:[0,1120]}
	var base: int=model.s.minute
	var cash: float=model.s.cash
	for minute in range(0,131):
		model.s.minute=base+minute
		for step in plan:
			if step[0]==minute: expect(model.invoice_shipment(int(step[2].id),step[1],step[3],step[4],step[5]).is_empty(),"Shipment %s invoices." % step[1])
		if minute==30: expect(a.status!="Delivered","A part shipment leaves the order open.")
		model.advance_logistics()
		if minute==60:
			var text:=Reports.order_settlement(a)
			expect(text.contains(Model.dollars(100)) and text.contains(Model.dollars(300)),"Separate received and due shipments.")
		if expected.has(minute):
			expect(model.s.finance.receivables==expected[minute][0] and model.s.finance.collected==expected[minute][1],"At %d AR/receipts should be %s, got %d/%d." % [minute,str(expected[minute]),model.s.finance.receivables,model.s.finance.collected])
			expect(model.validate_state(),"Split invoices reconcile at %d: %s" % [minute,model.state_problem()])
		if minute==60:
			expect(a.status=="Delivered" and model.s.completed==1,"The last shipment delivers the order once.")
			var saved: Dictionary=Model.migrate_state(JSON.parse_string(JSON.stringify(model.s)))
			expect(SaveValidation.check_state(saved) and saved.jobs[0].shipments.size()==2,"Open shipment receivables survive a save.")
	expect(b.status=="Delivered" and model.s.completed==2,"Both orders are delivered.")
	expect(model.s.cash==cash+1120 and a.shipments.map(func(x): return x.amount)==[100,300],"Collections total the contract value.")
	var c: Dictionary=model.s.jobs[2]
	c.price=90
	var before: String=JSON.stringify(model.s)
	for refused in [[0,"A1",1,4,"guard@1"],[2,"A1",1,4,"guard@1"],[2,"Z9",1,3,"guard@2"],[2,"X1",1,3,"guard@1"],[2,"X1",2,3,"guard@2"],[2,"X1",0,3,"guard@2"],[99,"X1",1,1,"guard@2"]]:
		expect(not model.invoice_shipment(refused[0],refused[1],refused[2],refused[3],refused[4]).is_empty() and JSON.stringify(model.s)==before,"Refused shipment %s changes nothing." % str(refused))
	expect(model.invoice_shipment(2,"X1",1,3,"guard@2").is_empty() and model.invoice_shipment(2,"B2",1,3,"guard@2").begins_with("Shipment B2"),"A ledger shipment is invoiced only up to its shipped units.")
	var rest=Model.new()
	rest.start_business(1)
	ship_through_ledger(rest,{"final":["guard@1",1]})
	var d: Dictionary=rest.s.jobs[0]
	d.price=100
	expect(rest.invoice_shipment(0,"final",1,3,"guard@1").is_empty(),"A shipment may be called final.")
	rest.deliver_order(d)
	expect(d.shipments.map(func(x): return x.amount)==[33,67] and d.shipments[1].id=="final-1" and rest.s.finance.receivables==100 and rest.s.completed==1 and not d.has("payment_due") and rest.validate_state(),"Whole delivery of a split order bills only the remainder under a new id: "+str(d.shipments))

## Audit C: the cash forecast counts a split order's shipment invoices raised this shift, as finance_summary does.
func check_split_forecast() -> void:
	var model=Model.new()
	model.start_business(1)
	model.toggle_release_pause()
	ship_through_ledger(model,{"S1":["guard@1",1],"S2":["guard@1",1]})
	var order: Dictionary=model.s.jobs[0]
	order.price=1000
	var earned_open: int=model.s.earned
	model.tick()
	expect(model.invoice_shipment(0,"S1",1,2,"guard@1").is_empty(),"The first shipment invoices.")
	model.tick()
	expect(model.invoice_shipment(0,"S2",1,2,"guard@1").is_empty() and order.status=="Delivered","The second shipment invoices and delivers.")
	var forecast: Dictionary=CashOutlook.forecast(model)
	expect(model.shift_finances().invoiced-earned_open==1000,"finance_summary counts the order's $1000.")
	expect(forecast.earned==1000 and forecast.invoices.size()==2,"The forecast counts both shipment invoices: %s" % str(forecast.get("invoices",[])))

## PF-130 (owner rule): a campaign invoice raised after its due minute bills 70% of its price. Each invoice keeps the
## percent it was raised at, a repeated delivery bills nothing, and the late amounts reconcile and survive a save.
func check_late_campaign_payment() -> void:
	var whole=Model.new()
	whole.start_business(1)
	var order: Dictionary=whole.s.jobs[0]
	order.price=1000
	whole.s.minute=order.due+1
	whole.deliver_order(order)
	whole.deliver_order(order)
	expect(order.price==700 and whole.s.finance.receivables==700 and whole.s.earned==700 and whole.s.completed==1,"A late campaign order invoices 70%% once: %s" % str([order.price,whole.s.finance.receivables]))
	expect(whole.validate_state(),"The late invoice reconciles: %s" % whole.state_problem())
	var saved: Dictionary=Model.migrate_state(JSON.parse_string(JSON.stringify(whole.s)))
	expect(SaveValidation.check_state(saved) and saved.jobs[0].price==700 and saved.finance.receivables==700,"The late invoice survives a save.")
	var cash: float=whole.s.cash
	whole.s.minute=order.payment_due
	whole.advance_logistics()
	expect(order.has("paid_at") and whole.s.finance.collected==700 and whole.s.cash==cash+700 and whole.validate_state(),"Collection of a late invoice is 70%.")

	var split=Model.new()
	split.start_business(1)
	split.toggle_release_pause()
	ship_through_ledger(split,{"P1":["guard@1",1],"P2":["guard@1",1]})
	var part: Dictionary=split.s.jobs[0]
	part.price=1000
	split.s.minute=part.due
	expect(split.invoice_shipment(0,"P1",1,2,"guard@1").is_empty(),"An on-time part shipment invoices.")
	split.s.minute=part.due+1
	expect(split.invoice_shipment(0,"P2",1,2,"guard@1").is_empty() and part.status=="Delivered","A late part shipment invoices and delivers.")
	expect(part.shipments.map(func(x): return x.amount)==[500,350] and part.price==850 and split.s.earned==850 and split.s.finance.receivables==850 and split.validate_state(),"Each shipment bills at its own invoice date and the order totals what was billed.")
	split.deliver_order(part)
	expect(part.price==850 and split.s.finance.receivables==850 and split.s.completed==1,"A duplicate delivery bills nothing more.")

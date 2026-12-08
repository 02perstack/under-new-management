extends "res://tests/test_case.gd"
## #168/#169 slice 1: material bought for the legacy supply path is carried raw_inventory -> wip -> finished_goods
## -> cost_of_sales, valued at the cost paid. Every purchased cent is in exactly one of those accounts.
const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/ledger.gd")

func run() -> void:
	Model.check_every_minute=true
	var model=Model.new()
	model.start_business(1)
	for kind in model.MATERIALS.size():
		model.s.supply.stock[kind]=0
		model.s.supply.received[kind]=0
	var bought: int=0
	var seen: Dictionary={}
	for minute in 900:
		if minute%20==0 and model.s.cash>600:
			var kind: int=(minute/20)%model.MATERIALS.size()
			var before: int=model.s.supply.spend
			model.buy_material(kind,0)
			bought+=(model.s.supply.spend-before)*100
		model.tick()
		for job in model.s.jobs:
			if job.status=="Delivered": seen[job.id]=true
	var raw: int=Ledger.balance(model,"raw_inventory")
	var wip: int=Ledger.balance(model,"wip")
	var finished: int=Ledger.balance(model,"finished_goods")
	var sold: int=Ledger.balance(model,"cost_of_sales")
	check(bought>0 and wip+finished+sold>0 and sold>0,"the run bought material and carried cost through to cost of sales")
	# #168: direct labour is posted to wip per order (kind "labor") and travels with the order's cost.
	var labour: int=0
	for entry in model.s.ledger.entries:
		if entry.kind=="labor": labour+=int(entry.lines[0].debit_cents)
	check(labour>0,"direct labour reached work in progress")
	check(raw+wip+finished+sold==bought+labour,"every purchased and labour cent is in one inventory account: %d+%d+%d+%d vs %d+%d" % [raw,wip,finished,sold,bought,labour])
	var open_cost: int=0
	var held_cost: int=0
	for job in model.s.jobs:
		open_cost+=int(job.get("cost_cents",0))-int(job.get("fg_cents",0))
		held_cost+=int(job.get("fg_cents",0))-int(job.get("cogs_cents",0))
	check(wip==open_cost and finished==held_cost,"wip and finished goods equal what the orders carry: %d/%d vs %d/%d" % [wip,finished,open_cost,held_cost])
	check(raw>=0 and wip>=0 and finished>=0 and sold>=0,"no inventory account is negative")
	check(model.state_problem()=="","the state is valid: "+model.state_problem())
	check(Ledger.reconciles(model.s),"the books reconcile to cash and receivables")
	var lot_value: int=0
	for lot in model.s.supply.lots: lot_value+=int(lot.get("value_cents",0))
	var in_transit: int=0
	for delivery in model.s.supply.incoming: in_transit+=int(delivery.get("cost",0))*100
	check(raw==lot_value+in_transit,"raw_inventory equals unissued lot value plus paid orders in transit: %d vs %d+%d" % [raw,lot_value,in_transit])
	branches()
	if failures.is_empty(): print("PASS: bought material flows raw_inventory, wip, finished_goods and cost_of_sales with every cent accounted for.")
	quit(1 if not failures.is_empty() else 0)

func books(model) -> Array:
	return ["raw_inventory","wip","finished_goods","cost_of_sales","materials"].map(func(a): return Ledger.balance(model,a))

## #169 slice 3: the branches of the legacy path - short delivery, discarded batch, delivery boundary, customer return.
func branches() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.supply.incoming.clear()
	var before: int=Ledger.balance(model,"raw_inventory")
	model.buy_material(0,0)
	var delivery: Dictionary=model.s.supply.incoming[0]
	delivery.expected_units=delivery.units
	delivery.units-=3
	var paid: int=int(delivery.cost)*100
	model.s.minute=delivery.arrival
	model.receive_material()
	var lot: Dictionary=model.s.supply.lots[-1]
	check(model.s.supply.incoming.is_empty() and int(lot.value_cents)+Ledger.balance(model,"materials")==paid,"a short delivery's lot plus the written-off unreceived value is the amount paid")
	check(Ledger.balance(model,"materials")>0 and Ledger.balance(model,"raw_inventory")-before==int(lot.value_cents),"the unreceived value left raw_inventory; the lot holds the rest")
	# A discarded batch writes off what the order carried.
	var job: Dictionary=model.s.jobs[0]
	var raw_before: int=Ledger.balance(model,"raw_inventory")
	model.book_cost(job,700,"raw_inventory","wip","issue")
	model.write_off_order_cost(job)
	check(Ledger.balance(model,"wip")==0 and int(job.cost_cents)==0 and Ledger.balance(model,"raw_inventory")==raw_before-700,"a discarded batch writes its wip off, not back to stock")
	# Delivery recognises cost of sales once (add_shipment_invoice delivers only on the final shipment); a return adds no inventory posting.
	model.book_cost(job,900,"raw_inventory","wip","issue")
	model.deliver_order(job)
	var sold: int=Ledger.balance(model,"cost_of_sales")
	check(sold==900 and Ledger.balance(model,"finished_goods")==0,"cost of sales posts once at the delivery boundary")
	job.payment_due=model.s.minute+10
	var snapshot: Array=books(model)
	check(model.accept_customer_return(0).begins_with("Return accepted") and books(model)==snapshot,"a return writes goods off with no second inventory posting (cost stays expensed)")
	check(Ledger.reconciles(model.s),"the books reconcile after the branches")

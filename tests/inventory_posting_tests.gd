extends "res://tests/test_case.gd"
## #168/#169 slice 1: material bought for the legacy supply path is carried raw_inventory -> wip -> finished_goods
## -> cost_of_sales, valued at the cost paid. Every purchased cent is in exactly one of those accounts.
const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Items=preload("res://game/sim/item_inventory.gd")

func run() -> void:
	Model.check_every_minute=true
	var model=Model.new()
	model.start_business(1)
	for kind in model.MATERIALS.size():
		model.s.supply.stock[kind]=0
		model.s.supply.received[kind]=0
	model.s.supply.opening_cents=[0,0,0] # this run starts with no stock at all
	Ledger.open(model.s)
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
	sku_path()
	custody_checks()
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

## #169 slice 4: the SKU item path stores its cost on the item record and posts the same raw -> wip move.
func sku_path() -> void:
	var model=Model.new()
	model.start_business(1)
	check(Items.configure(model,{"BOLT@1":{"stock":0,"price":10}})=="","configured")
	var raw: int=Ledger.balance(model,"raw_inventory")
	check(Items.receive(model,"BOLT@1",3)!="" and Ledger.balance(model,"raw_inventory")-raw==3000 and model.s.item_inventory["BOLT@1"].value_cents==3000,"receiving parts posts the cost paid to raw_inventory and the record")
	var record: Dictionary={"stock":3,"value_cents":10000}
	var taken: Array=[]
	for i in 3:
		taken.append(Items.take_value(record,1))
		record.stock-=1
	check(taken==[3334,3333,3333] and record.value_cents==0,"10000 cents over 3 units issue 3334, 3333, 3333: %s" % str(taken))
	check(Items.owned_units({"lots":[{"remaining":2},{"remaining":0},{"remaining":1}]})==3,"a lot record counts its lots' units")
	check(Ledger.reconciles(model.s) and model.state_problem()=="","the books reconcile: "+model.state_problem())

## #170: the books-balance check recomputes the three inventory accounts from the custody records and names a mismatch.
func custody_checks() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.jobs[0].cost_cents=900
	model.s.jobs[0].fg_cents=0
	check(model.state_problem().contains("wip account holds 0"),"an order carrying cost its wip account lacks is caught: "+model.state_problem())
	model.spend_to(9,"wip")
	check(model.state_problem()=="","a posting that matches the order agrees: "+model.state_problem())
	Ledger.move(model,1.0,"raw_inventory","equity","tamper")
	check(model.state_problem().contains("raw_inventory"),"stock with no lot or load behind it is caught: "+model.state_problem())
	Ledger.move(model,-1.0,"raw_inventory","equity","tamper-undo")
	model.s.jobs[0].fg_cents=900
	Ledger.move(model,9.0,"finished_goods","wip","finish-1")
	check(model.state_problem()=="","a correctly posted finish agrees: "+model.state_problem())
	# A delivery whose cost-of-sales posting was dropped leaves finished goods overstated.
	model.s.jobs[0].cogs_cents=900
	check(model.state_problem().contains("finished_goods"),"a missing cost-of-sales posting at delivery is caught: "+model.state_problem())
	# Old saves: lots and orders with no cost fields, and no inventory balances, still load clean.
	var old=Model.new()
	old.start_business(1)
	old.ensure_material_lots()
	Ledger.open(old.s)
	for lot in old.s.supply.lots: lot.erase("value_cents")
	for job in old.s.jobs:
		for key in ["cost_cents","fg_cents","cogs_cents","labor_micro"]: job.erase(key)
	check(old.copy_model().state_problem()=="" and Ledger.valid_snapshot(old.s),"an old save without cost fields has valid, agreeing books: "+old.state_problem())

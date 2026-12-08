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
	if failures.is_empty(): print("PASS: bought material flows raw_inventory, wip, finished_goods and cost_of_sales with every cent accounted for.")
	quit(1 if not failures.is_empty() else 0)

extends "res://tests/test_case.gd"

## Demand split between firms (#164, ACC-962) and computer-run rivals (#165, ACC-963).
const Market=preload("res://game/sim/market.gd")
const Rivals=preload("res://game/sim/market_rivals.gd")
const Model=preload("res://game/sim/simulation.gd")
const MarketPanel=preload("res://game/ui/market_panel.gd")
## Shifts the default market must survive. Crews used to leave from shift 12; MARKET_LONG_STEPS=596 runs
## the whole quarter.
const LONG_STEPS=40

func run() -> void:
	Model.check_every_minute=true
	allocation()
	orders()
	rivals()
	Model.check_every_minute=false
	solvency()
	if failures.is_empty(): print("PASS: market demand %d checks: ACC-962 ACC-963 ACC-3691 " % checks)
	quit(0 if failures.is_empty() else 1)

func allocation() -> void:
	check(Market.share(101,[1.0,1.0,1.0])==[34,34,33],"101 over three equal weights is 34, 34, 33.")
	for weights in [[0.7,1.9,3.1,0.2],[1.0,0.0,5.0],[NAN,-2.0,INF,1.0]]:
		for total in [0,1,7,24,101]:
			var shares: Array=Market.share(total,weights)
			check(shares.reduce(func(a,b): return a+b)==total,"Shares of %d over %s add up." % [total,str(weights)])
	check(Market.share(7,[NAN,-2.0,INF,1.0])==[0,0,0,7],"Invalid weights get nothing.")
	check(Market.share(7,[0.0,-1.0])==[0,0] and Market.share(7,[])==[],"No positive weight allocates nothing.")
	var base: float=Market.attraction(900,0.8,0.8)
	check(Market.attraction(850,0.8,0.8)>base,"A lower price raises attraction.")
	check(Market.attraction(900,0.9,0.8)>base,"A higher first-pass yield raises attraction.")
	check(Market.attraction(900,0.8,0.9)>base,"A better on-time rate raises attraction.")
	check(Market.attraction(0,1,1)==0.0 and Market.attraction(-5,1,1)==0.0,"A price of nothing or less has no pull.")
	var model=Model.new()
	model.start_business(1)
	check(Market.on_time_rate(model)==Market.UNKNOWN_RATE,"No eligible order yet counts as the declared rate.")
	lateness()
	check(Market.first_pass_yield({"model":model,"checks":0,"passes":0})==Market.UNKNOWN_RATE,"No inspection yet counts as the declared rate.")
	check(Market.first_pass_yield({"model":model,"checks":4,"passes":3})==0.75,"Yield counts inspections of closed shifts.")

func orders() -> void:
	var market=Market.new()
	for origin in [1,1,1]: market.add_firm(origin)
	check(market.demand==3*Market.ORDERS_PER_FIRM and market.firms[0].model.s.jobs.is_empty(),"A firm opens with no campaign orders.")
	check(market.submit(0,0,{"price":700,"quality_spend":0,"capacity_change":[],"material_orders":[]})=="","The price cut is accepted.")
	market.advance(1)
	var rows: Array=market.report.firms
	check(rows[0].orders>rows[1].orders and market.report.unmet==0,"The cheaper firm is allocated more.")
	for i in 3:
		var jobs: Array=market.firms[i].model.s.jobs
		check(jobs.size()==rows[i].orders and jobs.all(func(job): return job.price==roundi(market.firms[i].price*Market.MARKETS[job.market].percent/100.0)),"Each allocated order is in the firm's book at its market's price (firm %d)." % i)
		check(rows[i].sales==0,"An order is not a sale before delivery (firm %d)." % i)
	var due: Array=market.firms[0].model.s.jobs.map(func(job): return int(job.due)+int(Market.MARKETS[job.market].sooner))
	check(due==range(due.size()).map(func(slot): return Market.FIRST_DUE+slot*Market.DUE_EVERY) and Market.MARKETS[1].sooner==20,"Orders fall due one every 45 minutes, urgent ones 20 minutes sooner: "+str(due))
	market.demand=0
	market.advance(Model.SHIFT_LENGTH)
	for i in 3:
		check(market.firms[i].model.s.business.shift==2 and market.firms[i].model.s.jobs.size()==rows[i].orders,
			"A shift transition with no demand creates no order and keeps the earlier ones (firm %d)." % i)
	var shut=Market.new()
	shut.add_firm(1)
	set_cash(shut.firms[0].model,-100000)
	shut.advance(Model.SHIFT_LENGTH+1)
	shut.advance(1)
	check(shut.report.unmet==shut.demand and shut.report.firms[0].orders==0,"Demand no firm can take is recorded as unmet.")
	var plain=Market.new()
	plain.add_firm(1)
	var firm=plain.firms[0].model
	check(not firm.crew_lives_on(),"A firm of a market runs without the stories of the crew.")
	var turnaround=Market.new()
	turnaround.add_firm(2)
	check(turnaround.firms[0].model.s.jobs.size()==8,"A turnaround keeps the orders it had already committed to.")

## The market the screen opens, with the student keeping the price and ordering the suggested material.
func solvency() -> void:
	var market=MarketPanel.opening()
	var steps: int=OS.get_environment("MARKET_LONG_STEPS").to_int()
	if steps<=0: steps=LONG_STEPS
	for step in steps:
		var orders: Array=[]
		for lot in Rivals.lots_needed(market.firms[0].model): orders.append({"material":0,"supplier":0})
		market.submit(0,step,{"price":Market.LIST_PRICE,"quality_spend":0,"capacity_change":[],"material_orders":orders})
		var stopped: Array=market.advance(Model.SHIFT_LENGTH)
		var gone: bool=market.firms.any(func(firm): return firm.model.s.workers.any(func(worker): return worker.has("departed")))
		if (step+1)%50==0 or step+1==steps: print("MARKET_LONG ",step+1," cash ",market.report.firms.map(func(row): return int(row.cash))," open ",market.report.firms.map(func(row): return row.open))
		if gone or stopped.any(func(reason): return not reason.is_empty()):
			check(false,"The default market keeps every crew and firm: shift %d, %s, someone left: %s." % [step+1,str(stopped),str(gone)])
			return
	check(true,"The default market keeps every crew and firm for %d shifts." % steps)
	# Under rules 2 nobody was ever on time, so delivery could not tell the firms apart.
	var rates: Array=market.firms.map(func(firm): return Market.on_time_rate(firm.model))
	check(rates.max()>=0.3 and rates.max()-rates.min()>=0.2,"On-time delivery tells the firms apart: "+str(rates))

func league():
	var market=Market.new()
	for policy in Rivals.POLICIES: market.add_firm(1,1,policy)
	return market

func rivals() -> void:
	var first=league()
	var second=league()
	var totals: Array=[0.0,0.0,0.0]
	for step in 10:
		first.advance(Model.SHIFT_LENGTH)
		second.advance(Model.SHIFT_LENGTH)
		check(JSON.stringify(first.report)==JSON.stringify(second.report),"The same step gives the same outcome (step %d)." % step)
		for i in 3: totals[i]+=first.firms[i].price
	for i in 3:
		check(first.firms[i].decisions.size()==10 and JSON.stringify(first.firms[i].decisions)==JSON.stringify(second.firms[i].decisions),"Both runs decide alike (firm %d)." % i)
	check(totals[0]<totals[2] and totals[2]<totals[1],"Each policy leads to a different average price: %s." % str(totals))
	var policy: String=first.firms[0].policy
	var before: Dictionary=Rivals.decide(policy,first.firms[0].model,first.report,0)
	set_stock(first.firms[1].model,0,500)
	check(Rivals.decide(policy,first.firms[0].model,first.report,0)==before,"Another firm's private stock does not change the decision.")
	var poor=league()
	set_cash(poor.firms[0].model,10)
	set_stock(poor.firms[0].model,0,0)
	check(not Rivals.decide(policy,poor.firms[0].model,poor.report,0).material_orders.is_empty(),"The rival wants material it cannot pay for.")
	Rivals.play(poor,0)
	check(poor.firms[0].decisions[0].material_orders.is_empty() and poor.firms[0].model.s.cash==10 and poor.firms[0].model.s.supply.incoming.is_empty(),
		"A refused purchase leaves a price-only decision and no free stock or cash.")

## T-010: customers forgive after three weeks, but an order they still wait for counts, and a late firm wins fewer orders.
func lateness() -> void:
	var market=Market.new()
	for firm in 2: market.add_firm(1)
	var late=market.firms[0].model
	late.s.minute=Market.MEMORY+500
	var job=func(status: String, finished: int): return {"status":status,"due":100,"finished":finished}
	late.s.jobs=[job.call("Delivered",300)]
	check(Market.on_time_rate(late)==0.0 and Market.recent_rate(late)==Market.UNKNOWN_RATE,"A late delivery from long ago is forgotten.")
	late.s.jobs=[job.call("Waiting",0)]
	check(Market.recent_rate(late)==0.0,"An order the customer still waits for is not forgotten.")
	var fresh=Market.new()
	for firm in 2: fresh.add_firm(1)
	fresh.firms[0].model.s.jobs=[{"status":"Delivered","due":-5,"finished":0,"payment_due":0,"paid_at":0}]
	fresh.advance(0)
	var rows: Array=fresh.report.firms
	check(rows[0].orders*2<rows[1].orders and fresh.report.unmet>0 and rows[0].orders+rows[1].orders+fresh.report.unmet==fresh.report.demand,"A late firm wins far fewer orders and some go to no firm (%d, %d, %d)." % [rows[0].orders,rows[1].orders,fresh.report.unmet])

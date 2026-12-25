extends "res://tests/test_case.gd"

## Headless multi-firm market (#161, ACC-930) and validated firm decisions per step (#163, ACC-931).
## A minute reads only the orders that can still change (ACC-1276).
const Market=preload("res://game/sim/market.gd")
const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")

func three_firms():
	var market=Market.new()
	for origin in [0,1,2]: market.add_firm(origin)
	return market

## Everything a decision may touch: the whole state (stock, cash, reservations, history) and the market record.
func snapshot(market, index: int) -> String:
	var firm: Dictionary=market.firms[index]
	return JSON.stringify([firm.model.s,firm.price,firm.decisions])

func decision(changes: Dictionary={}) -> Dictionary:
	return {"price":900,"quality_spend":0,"capacity_change":[],"material_orders":[]}.merged(changes,true)

func refused(market, index: int, input, reason: String, label: String, at_step: int=-1) -> void:
	var before: String=snapshot(market,index)
	var message: String=market.submit(index,market.step if at_step<0 else at_step,input)
	check(message.contains(reason),"%s is refused with its reason (got '%s')." % [label,message])
	check(snapshot(market,index)==before,label+" changes nothing.")

func run() -> void:
	Model.check_every_minute=true
	advancement()
	isolation()
	decisions()
	history()
	Model.check_every_minute=false
	if failures.is_empty(): print("PASS: market %d checks: ACC-930 ACC-931 ACC-1276 " % checks)
	quit(0 if failures.is_empty() else 1)

func advancement() -> void:
	var market=three_firms()
	check(market.firms[2].opening==24 and market.firms[0].opening==0,"Each firm's opening minute is recorded after setup.")
	var span: int=Model.SHIFT_LENGTH*2+30
	check(market.advance(span)==["","",""],"Every firm runs the whole span.")
	for firm in market.firms:
		check(firm.model.s.minute-firm.opening==span,"A firm advances by exactly the requested minutes across shift boundaries.")
		check(firm.model.s.business.shift==3 and not firm.model.shift_ended(),"The firm is in its third shift.")
	var replay=three_firms()
	replay.advance(span)
	for i in 3:
		check(snapshot(market,i)==snapshot(replay,i),"Two runs give identical state and event order (firm %d)." % i)
	var boundary=three_firms()
	boundary.advance(Model.SHIFT_LENGTH-boundary.firms[0].model.s.minute)
	check(boundary.firms[0].model.s.business.shift==2,"A step that ends on a shift boundary leaves the next shift open.")
	var broke=three_firms()
	set_cash(broke.firms[1].model,-100000)
	var stopped: Array=broke.advance(Model.SHIFT_LENGTH+10)
	check(stopped[0]=="" and stopped[2]=="" and not stopped[1].is_empty(),"A firm that cannot continue says why; the others run on.")

func isolation() -> void:
	var market=three_firms()
	var control=three_firms()
	var model=market.firms[1].model
	check(model.place(0,Vector2i(5,5)).begins_with("Layout updated"),"The layout command applies to one firm.")
	set_cash(model,float(model.s.cash)-500)
	check(snapshot(market,1)!=snapshot(control,1),"The changed firm differs.")
	market.advance(60)
	control.advance(60)
	for i in [0,2]:
		check(snapshot(market,i)==snapshot(control,i),"Changing one firm leaves firm %d unchanged." % i)

func decisions() -> void:
	var market=three_firms()
	var model=market.firms[1].model
	var cash: float=model.s.cash
	var stations: int=model.s.stations.size()
	var valid: Dictionary=decision({"price":950,"quality_spend":Model.FIXTURE_COST,"capacity_change":[{"action":"buy","kind":0,"cell":[5,5]}],
		"material_orders":[{"material":0,"supplier":0}]})
	check(market.submit(1,0,valid)=="","A valid decision is accepted.")
	check(market.firms[1].price==950 and model.s.stations.size()==stations+1 and model.s.supply.incoming.size()==1,"It sets price, buys the machine and orders material.")
	check(model.s.stations.any(func(station): return station.get("fixture",false)),"Quality spend installs a fit fixture.")
	check(model.s.cash==cash-Model.PRICES[0]-Model.FIXTURE_COST-model.material_quote(0,0),"The model charges each command.")
	check(market.firms[1].decisions[0]==valid,"The accepted decision is recorded with its step before advancing.")
	var applied: String=snapshot(market,1)
	check(market.submit(1,0,valid.duplicate(true))=="" and snapshot(market,1)==applied,"A retried decision does not repeat purchases.")
	refused(market,1,decision(),"already decided","A second, different decision for the step")
	market.advance(1)
	applied=snapshot(market,1)
	check(market.submit(1,0,valid)=="" and snapshot(market,1)==applied,"A retry after advancing does not repeat purchases.")

	check(market.submit(7,1,decision()).contains("firm"),"An unknown firm is refused.")
	refused(market,0,decision(),"not open","A late decision",5)
	refused(market,0,[],"exactly","A non-dictionary")
	refused(market,0,{"price":900},"exactly","A missing field")
	refused(market,0,decision({"extra":1}),"exactly","An unknown field")
	for price in [0,-1,10.5,"900",Market.MAX_PRICE+1]:
		refused(market,0,decision({"price":price}),"Price","Price %s" % str(price))
	refused(market,0,decision({"quality_spend":1}),"multiple","A partial fixture")
	refused(market,0,decision({"quality_spend":Model.FIXTURE_COST}),"fit fixture","A fixture with no Assembly station")
	refused(market,0,decision({"capacity_change":{}}),"list","A capacity change that is not a list")
	refused(market,0,decision({"capacity_change":[{"action":"paint"}]}),"capacity change","An unknown action")
	refused(market,0,decision({"material_orders":0}),"list","Material orders that are not a list")
	refused(market,2,decision({"material_orders":[{"material":9,"supplier":0}]}),"material and supplier","A valid price with an invalid material order")
	refused(market,2,decision({"capacity_change":[{"action":"upgrade","station":99}]}),"Select a machine","The model's own refusal for a missing station")
	# A late refusal must undo the whole decision: the first lot is affordable, the second is not.
	set_cash(market.firms[2].model,market.firms[2].model.material_quote(0,0)+1)
	refused(market,2,decision({"material_orders":[{"material":0,"supplier":0},{"material":0,"supplier":0}]}),"Insufficient cash","A second lot the firm cannot pay for")

func history() -> void:
	var model=Model.new()
	var done: Dictionary={"status":"Delivered","payment_due":1,"paid_at":1}
	var unpaid: Dictionary={"status":"Delivered","payment_due":1}
	var invoiced: Dictionary={"status":"Delivered","shipments":[{"payment_due":1}]}
	var parked: Dictionary={"status":"Delivered","output_slot":[0,0]}
	for open in [unpaid,invoiced,parked,{"status":"Backlog"}]:
		model.s.jobs=[done,done.duplicate(),open,done.duplicate()]
		check(model.live_jobs()==[open,done],"Settled orders at the front are skipped; one that can still change is not (%s)." % open)
	model.s.jobs=[done]
	check(model.live_jobs().is_empty(),"A new order list is read from its start.")
	model.s.jobs.append({"status":"Backlog"})
	check(model.live_jobs().size()==1,"An order added later is read.")
	# G-174: a closed shift leaves its totals, not every entry and diary line, so a year stays small and quick.
	var market=three_firms()
	for shift in 3: market.advance(Model.SHIFT_LENGTH)
	var sold: int=0
	for firm in market.firms:
		var s: Dictionary=firm.model.s
		var settled: Array=s.jobs.filter(func(job): return OrderStatus.is_settled(job))
		sold+=settled.size()
		check(settled.all(func(job): return not job.has("trace")),"Settled orders keep no diary.")
		check(s.ledger.entries.size()==1 and Ledger.valid_journal(s) and firm.model.state_problem().is_empty(),"The closed books are one opening entry that still adds up.")
		var balances: Dictionary=s.ledger.accounts.duplicate()
		Ledger.close(s)
		check(s.ledger.accounts==balances,"Closing the books changes no balance.")
	check(sold>0,"The firms sold something (%d orders)." % sold)

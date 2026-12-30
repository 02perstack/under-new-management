extends RefCounted
const Ledger=preload("res://game/sim/ledger.gd")
const LatePayers=preload("res://game/sim/late_payers.gd")

static func project(model) -> Dictionary:
	if not model.s.has("finance"): return {}
	var state: Dictionary=model.s
	var start: int=state.minute
	var end: int=maxi(start,model.shift_limit())
	if model.shift_ended(): end=start
	var wage: float=model.wage_per_minute()
	var opening: float=state.cash
	var cash: float=opening
	var low: float=opening
	var low_minute: int=start
	var collections: int=0
	var payroll: float=0.0
	var carrying: int=0
	var after_shift: int=0
	var invoice_dates: Dictionary={}
	for order in state.jobs:
		if order.status!="Delivered" or not order.has("payment_due") or order.has("paid_at") or order.has("returned_at"): continue
		for receipt in LatePayers.receipts(order,start):
			var due: int=maxi(start+1,receipt[0])
			invoice_dates[due]=int(invoice_dates.get(due,0))+int(receipt[1])
	for order in state.jobs:
		for shipment in order.get("shipments",[]):
			if shipment.has("paid_at"): continue
			var due: int=maxi(start+1,int(shipment.payment_due))
			invoice_dates[due]=int(invoice_dates.get(due,0))+int(shipment.amount)
	var dates: Array=invoice_dates.keys()
	dates.sort()
	var events: Array[Dictionary]=[]
	for due in dates:
		events.append({"minute":due,"amount":invoice_dates[due]})
		if due>end: after_shift+=invoice_dates[due]
	for minute in range(start+1,end+1):
		# Wages clear before booked invoices in the live simulation.
		var minute_wage: float=model.wage_per_minute(minute-1)
		payroll+=minute_wage
		var carry: int=model.carrying_charge(minute-1)
		carrying+=carry
		cash-=minute_wage+carry
		if cash<low:
			low=cash
			low_minute=minute
		var collected: int=invoice_dates.get(minute,0)
		cash+=collected
		collections+=collected
	var bridge_due: float=state.get("business",{}).get("bridge_due",0)
	var bridge_payment: float=minf(bridge_due,maxf(0.0,cash-model.BRIDGE_RESERVE))
	return {"opening":opening,"wage_per_minute":wage,"payroll":payroll,"collections":collections,
		"after_shift":after_shift,"low":low,"low_minute":low_minute,"close":cash,"bridge_due":bridge_due,
		"bridge_payment":bridge_payment,"carrying":carrying,"after_bridge":cash-bridge_payment,"events":events,"start":start,"end":end,
		# ACC-073: placed site items carry like machines, and this shift's site purchases, moves and
		# refunds (net) are shown beside the projection; they are already out of opening cash.
		"site_carrying":model.site_item_carrying_cost() if end>start else 0,
		"site_items":int(state.finance.get("shift",{}).get("site_items",0))}

## Mirrors every refusal in simulation.gd request_bridge_funding, so the offer is never refused when taken.
static func bridge_offered(model) -> bool:
	var business: Dictionary=model.s.get("business",{})
	return model.s.has("finance") and model.is_business() and business.has("difficulty") and not model.is_sandbox() 		and int(business.difficulty)!=2 and not business.get("bridge_used",false) and model.s.cash<model.BRIDGE_RESERVE

## ACC-221 (PX-059). Separates revenue earned this shift (invoices raised on delivery,
## paid or not) from cash receipts (collections already in and those scheduled) and from upcoming
## payments (payroll, machine carrying, planned machine service, the bridge repayment at close).
## A shortage names the minute the balance first goes below zero, its cause (the outflows up to
## that minute and the receipt that lands too late) and the actions available now. Read-only.
static func forecast(model) -> Dictionary:
	var base: Dictionary=project(model)
	if base.is_empty(): return {}
	var state: Dictionary=model.s
	var start: int=int(base.start)
	var end: int=int(base.end)
	var shift_open: int=model.shift_start()
	var earned: int=0
	var invoices: Array=[]
	for order in state.jobs:
		# A split order (no payment_due) is invoiced per shipment.
		for shipment in order.get("shipments",[]):
			if order.has("returned_at") or int(shipment.invoiced_at)<=shift_open: continue
			earned+=int(shipment.amount)
			invoices.append({"order":int(order.id),"amount":int(shipment.amount),"invoiced_at":int(shipment.invoiced_at),"paid":shipment.has("paid_at"),"shipment":shipment.id})
		if order.status!="Delivered" or not order.has("payment_due") or order.has("returned_at") or int(order.finished)<=shift_open: continue
		earned+=int(order.price)
		invoices.append({"order":int(order.id),"amount":int(order.price),"invoiced_at":int(order.finished),"paid":order.has("paid_at")})
	var shift: Dictionary=state.finance.get("shift",{})
	var received: int=int(state.finance.collected)-int(shift.get("collected_open",state.finance.collected))
	var services: Dictionary={}
	for station in state.stations:
		var planned: int=int(station.get("planned_service",-1))
		if planned>start and planned<=end: services[planned]=services.get(planned,[])+[model.station_name(station)]
	var collections: Dictionary={}
	for event in base.events: collections[int(event.minute)]=int(event.amount)
	var cash: float=float(base.opening)
	var payroll: float=0.0
	var carrying: int=0
	var service_cost: int=0
	var shortage: Dictionary={}
	var low: float=cash
	for minute in range(start+1,end+1):
		var wage: float=model.wage_per_minute(minute-1)
		var carry: int=model.carrying_charge(minute-1)
		payroll+=wage
		carrying+=carry
		cash-=wage+carry
		if services.has(minute):
			var cost: int=model.SERVICE_COST*services[minute].size()
			service_cost+=cost
			cash-=cost
		low=minf(low,cash)
		if cash<0.0 and shortage.is_empty():
			shortage={"minute":minute,"balance":cash,"payroll":payroll,"carrying":carrying,"service":service_cost}
		cash+=collections.get(minute,0)
	var payments: Array=[{"kind":"payroll","amount":payroll},{"kind":"carrying","amount":carrying}]
	for at in services: payments.append({"kind":"service","minute":at,"amount":model.SERVICE_COST*services[at].size(),"stations":services[at]})
	var bridge_payment: float=minf(float(base.bridge_due),maxf(0.0,cash-model.BRIDGE_RESERVE))
	if bridge_payment>0.0: payments.append({"kind":"bridge","minute":end,"amount":bridge_payment})
	var result: Dictionary={"start":start,"end":end,"opening":base.opening,"earned":earned,"invoices":invoices,
		"received":received,"scheduled_receipts":base.events.duplicate(true),"receivable":int(state.finance.receivables),
		"payments":payments,"close":cash,"low":low,"after_bridge":cash-bridge_payment,"shortage":{}}
	if shortage.is_empty(): return result
	# #34: what the journal says is tied up elsewhere while the cash runs short.
	if state.has(Ledger.KEY):
		var held: Dictionary={"receivables":Ledger.balance(model,"receivables")/100,
			"stock":(Ledger.balance(model,"raw_inventory")+Ledger.balance(model,"finished_goods"))/100,
			"wip":Ledger.balance(model,"wip")/100,"payables":-Ledger.balance(model,"payables")/100}
		var largest: String=""
		for key in held:
			if held[key]>int(held.get(largest,0)): largest=key
		result.tied=held.merged({"largest":largest})
	var short_at: int=int(shortage.minute)
	var causes: Array=[["payroll",float(shortage.payroll)],["machine carrying",float(shortage.carrying)],["planned service",float(shortage.service)]]
	causes.sort_custom(func(a,b): return a[1]>b[1])
	var next_receipt: Dictionary={}
	for event in base.events:
		if int(event.minute)>=short_at:
			next_receipt=event
			break
	var cause: String="%s of $%d by minute %d" % [causes[0][0],roundi(causes[0][1]),short_at]
	if float(shortage.service)>0.0 and causes[0][0]!="planned service": cause+=" plus $%d planned service" % roundi(float(shortage.service))
	cause+=("; the next receipt ($%d) arrives at minute %d" % [int(next_receipt.amount),int(next_receipt.minute)]) if not next_receipt.is_empty() else "; no receipt is due before close"
	var actions: Array=[]
	if bridge_offered(model):
		actions.append({"kind":"bridge","text":"Request the one-time $%d bridge before minute %d." % [model.BRIDGE_AMOUNT,short_at],"covers":model.BRIDGE_AMOUNT+float(shortage.balance)>=0.0})
	for at in services:
		if at<=short_at:
			var after: int=int(next_receipt.minute)+1 if not next_receipt.is_empty() else end+1
			actions.append({"kind":"defer_service","text":"Move the planned service on %s after minute %d." % [", ".join(services[at]),after-1],"covers":float(shortage.balance)+model.SERVICE_COST*services[at].size()>=0.0})
	if not next_receipt.is_empty():
		actions.append({"kind":"hold_purchases","text":"Hold material purchases until the minute %d receipt." % int(next_receipt.minute),"covers":false})
	actions.append({"kind":"terms","text":"Offer early-payment terms on the next orders to bring receipts forward.","covers":false})
	result.shortage={"minute":short_at,"shortfall":-float(shortage.balance),"cause":cause,"text":"Cash shortage at minute %d: %s." % [short_at,cause],"actions":actions}
	return result

## ACC-1545 (AUD-09): unpaid invoices by minutes since invoicing; the buckets add up to the receivable.
## Age shows cash tied up, not lateness: late customers have a page of their own (#1732).
static func ageing(model) -> Array:
	var rows: Array=[{"label":"under 60m","amount":0,"count":0},{"label":"60–219m","amount":0,"count":0},{"label":"a shift or more","amount":0,"count":0}]
	var unpaid: Array=[]
	for job in model.s.jobs:
		if job.has("payment_due") and not job.has("paid_at") and not job.has("returned_at"): unpaid.append([int(job.finished),LatePayers.owed(job)])
		for shipment in job.get("shipments",[]):
			if not shipment.has("paid_at"): unpaid.append([int(shipment.invoiced_at),int(shipment.amount)])
	for invoice in unpaid:
		var age: int=int(model.s.minute)-invoice[0]
		var row: Dictionary=rows[0 if age<60 else (1 if age<model.SHIFT_LENGTH else 2)]
		row.amount+=invoice[1]
		row.count+=1
	return rows

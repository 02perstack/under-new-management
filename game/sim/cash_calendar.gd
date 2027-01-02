extends RefCounted
## #1738: money in and out for the next six weeks, day by day. A week is five working days and a day is one shift, so the
## calendar has 30 days; day 0 is the rest of today. Known money has a date (invoices, wages, tax, repayments); orders on
## the book are paid after they are made, at the pace of the last shifts; new orders are a guess and can be left out.
## Reads the model and changes nothing.
## Limit: one average for new orders, no late customers among them; widen when the forecast knows each customer's record.
const LatePayers=preload("res://game/sim/late_payers.gd")
const Financing=preload("res://game/sim/financing.gd")
const Insurance=preload("res://game/sim/insurance.gd")
const SmallPurchases=preload("res://game/sim/small_purchases.gd")
const PayPlan=preload("res://game/sim/pay_plan.gd")
const WageTax=preload("res://game/sim/wage_tax.gd")
const QuoteModel=preload("res://game/sim/quote_model.gd")
const WEEK=5
const WEEKS=6
const DAYS=WEEK*WEEKS
const SAMPLE=10  ## minutes between two looks at the roster

## Which day a minute falls on, 0 for the rest of today.
static func day_of(model, minute: int) -> int:
	return maxi(0,ceili(float(minute-int(model.shift_limit()))/model.SHIFT_LENGTH))

## Orders finished in a day: the average of the last shifts, or what the inherited line makes before there is a record.
static func pace(model) -> float:
	var past: Array=model.s.business.get("history",[])
	if past.is_empty(): return float(model.PROMISED_A_SHIFT[int(model.s.business.get("difficulty",1))])
	return maxf(1.0,past.reduce(func(sum,row): return sum+int(row.shipped),0)/float(past.size()))

## Every payment expected: {"id","day","kind","amount"}, money out negative; "order" is the order it belongs to.
static func payments(model, agreed_only: bool=false) -> Array:
	var rows: Array=[]
	var now: int=int(model.s.minute)
	var close: int=int(model.shift_limit())
	var today: Dictionary=model.cash_outlook()
	var wages: Array=[float(today.payroll)]
	var carrying: int=model.carrying_cost()
	var next_level: int=int(PayPlan.book(model).get("next",{}).get("percent",PayPlan.percent(model)))
	for day in range(1,DAYS):
		var wage: float=0.0
		for minute in range(0,model.SHIFT_LENGTH,SAMPLE): wage+=model.wage_per_minute(close+(day-1)*model.SHIFT_LENGTH+minute)*SAMPLE
		wages.append(wage*next_level/PayPlan.percent(model))
	var team: Array=PayPlan.expected(model,DAYS)
	for day in range(1,DAYS): if team[day]>0: rows.append({"id":"team:%d" % day,"day":day,"kind":"team","amount":-team[day]})
	for day in DAYS:
		rows.append({"id":"wages:%d" % day,"day":day,"kind":"wages","amount":-roundi(wages[day])})
		rows.append({"id":"carrying:%d" % day,"day":day,"kind":"carrying","amount":-(int(today.carrying) if day==0 else carrying)})
	var tax: Dictionary=WageTax.book(model)
	if not tax.is_empty():
		var due: int=int(tax.next)-int(model.s.business.shift)
		var before: float=float(model.shift_finances().get("labor",0.0))
		var counted: int=0
		while due<DAYS:
			for index in range(counted,due): before+=float(wages[index])+team[index+1]
			counted=due
			var first: bool=due==int(tax.next)-int(model.s.business.shift)
			rows.append({"id":"tax:%d" % (int(model.s.business.shift)+due),"day":due,"kind":"tax","amount":-(WageTax.amount(model,before) if first else roundi(before*WageTax.PERCENT/100.0))})
			before=0.0
			due+=WageTax.PERIOD-(WageTax.DELAY if first and tax.delayed else 0)
	var premium: int=Insurance.book(model).get("covers",[]).reduce(func(sum,kind): return sum+int(Insurance.KINDS[kind].premium),0)
	if premium>0: for day in range(1,DAYS): rows.append({"id":"insurance:%d" % day,"day":day,"kind":"insurance","amount":-premium})
	for day in range(1,DAYS):
		var purchases: Array=SmallPurchases.expected(model,day)
		rows.append({"id":"purchases:%d" % day,"day":day,"kind":"purchases","amount":-purchases[0]})
		rows.append({"id":"purchases_back:%d" % day,"day":day,"kind":"purchases_back","amount":purchases[1]})
	var debt: Dictionary=Financing.book(model)
	var interest: int=int(debt.loan)*Financing.LOAN_PERCENT/100+int(debt.line)*Financing.LINE_PERCENT/100
	if interest>0: for day in range(1,DAYS): rows.append({"id":"interest:%d" % day,"day":day,"kind":"interest","amount":-interest})
	invoices(model,now,rows)
	orders(model,now,close,agreed_only,rows)
	return rows.filter(func(row): return row.day<DAYS and row.amount!=0)

static func invoices(model, now: int, rows: Array) -> void:
	for job in model.live_jobs():
		if job.has("payment_due") and not job.has("paid_at") and not job.has("returned_at") and job.status=="Delivered":
			for receipt in LatePayers.receipts(job,now):
				rows.append({"id":"order:%d:%d" % [int(job.id),int(receipt[0])],"day":day_of(model,int(receipt[0])),"kind":"invoice","amount":int(receipt[1]),"order":int(job.id)})
		for shipment in job.get("shipments",[]):
			if not shipment.has("paid_at"): rows.append({"id":"order:%d:%d" % [int(job.id),int(shipment.payment_due)],"day":day_of(model,int(shipment.payment_due)),"kind":"invoice","amount":int(shipment.amount),"order":int(job.id)})

static func orders(model, now: int, close: int, agreed_only: bool, rows: Array) -> void:
	var a_day: float=pace(model)
	var have: Array=[0,0,0]
	for kind in have.size(): have[kind]=model.usable_stock(kind)
	for delivery in model.s.supply.incoming: have[int(delivery.kind)]+=int(delivery.units)
	var open: Array=model.live_jobs().filter(func(job): return not job.has("component_for") and not model.OrderStatus.is_finished(job))
	open.sort_custom(func(a,b): return int(a.due)<int(b.due) if int(a.due)!=int(b.due) else int(a.id)<int(b.id))
	var material: Array=[]
	material.resize(DAYS)
	material.fill(0)
	var price_sum: int=0
	var bill_sum: int=0
	var made: Array=material.duplicate()
	for index in open.size():
		var job: Dictionary=open[index]
		price_sum+=int(job.price)
		bill_sum+=QuoteModel.bill_cost(model,job)
		var day: int=int(index/a_day)
		if day>=DAYS: continue
		made[day]+=1
		if model.OrderStatus.is_unreleased(job):
			var bill: Array=model.order_bill(job)
			for kind in have.size():
				material[day]+=maxi(0,int(bill[kind])-have[kind])*int(model.MATERIAL_PRICES[kind])
				have[kind]=maxi(0,have[kind]-int(bill[kind]))
		var ready: int=(now+close)/2 if day==0 else close+(day-1)*model.SHIFT_LENGTH+model.SHIFT_LENGTH/2
		var paid: int=maxi(ready,int(job.due))+int(job.get("payment_term",model.PAYMENT_TERM))
		var left: int=int(job.price)*model.payment_percent(job,ready)/100-job.get("shipments",[]).reduce(func(sum,shipment): return sum+int(shipment.amount),0)
		rows.append({"id":"order:%d" % int(job.id),"day":day_of(model,paid),"kind":"order","amount":maxi(0,left),"order":int(job.id)})
	for day in DAYS:
		if material[day]>0: rows.append({"id":"material:%d" % day,"day":day,"kind":"material","amount":-material[day]})
	if agreed_only or open.is_empty(): return
	for day in range(1,DAYS):
		var more: float=maxf(0.0,a_day-made[day])
		rows.append({"id":"new_material:%d" % day,"day":day,"kind":"new_material","amount":-roundi(more*bill_sum/open.size())})
		rows.append({"id":"new:%d" % day,"day":day+1,"kind":"new","amount":roundi(more*price_sum/open.size())})

## The calendar itself. `delayed` names one payment by its id; it comes `weeks` later. "bad" is the first day that ends
## below zero, -1 for none.
static func plan(model, agreed_only: bool=false, delayed: String="", weeks: int=0) -> Dictionary:
	if not model.s.has("finance") or not model.is_business(): return {}
	var rows: Array=payments(model,agreed_only)
	var days: Array=[]
	for day in DAYS: days.append({"in":0,"out":0,"close":0.0})
	for row in rows:
		if row.id==delayed: row.day+=weeks*WEEK
		if row.day<DAYS: days[row.day]["in" if row.amount>0 else "out"]+=absi(row.amount)
	var cash: float=float(model.s.cash)
	var bridge: float=float(model.s.business.get("bridge_due",0))
	var bad: int=-1
	var low: int=0
	for day in DAYS:
		cash+=days[day]["in"]-days[day].out
		# The bridge is repaid from what is left above the reserve when a shift closes.
		var back: float=minf(bridge,maxf(0.0,cash-model.BRIDGE_RESERVE))
		if back>=1.0:
			bridge-=back
			cash-=back
			days[day].out+=roundi(back)
			rows.append({"id":"bridge:%d" % day,"day":day,"kind":"bridge","amount":-roundi(back)})
		days[day].close=cash
		if cash<days[low].close: low=day
		if bad<0 and cash<0.0: bad=day
	return {"rows":rows,"days":days,"bad":bad,"low":low,"wages":-rows.reduce(func(sum,row): return sum+(row.amount if row.kind=="wages" and row.day==1 else 0),0)}

## The payments an owner can think of moving: everything with one date of its own, the largest first. Wages are not
## among them: people are paid on the day.
static func movable(rows: Array) -> Array:
	var out: Array=rows.filter(func(row): return row.kind in ["invoice","order","tax","material"])
	out.sort_custom(func(a,b): return absi(a.amount)>absi(b.amount) if absi(a.amount)!=absi(b.amount) else a.id<b.id)
	return out

## One week added up: what comes in, what goes out by kind, and the cash at its end.
static func week(calendar: Dictionary, index: int) -> Dictionary:
	var out: Dictionary={"in":0,"out":0,"close":calendar.days[(index+1)*WEEK-1].close,"kinds":{}}
	for row in calendar.rows:
		if row.day/WEEK!=index: continue
		out["in" if row.amount>0 else "out"]+=absi(row.amount)
		out.kinds[row.kind]=int(out.kinds.get(row.kind,0))+int(row.amount)
	return out

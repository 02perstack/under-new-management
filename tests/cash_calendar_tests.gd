extends "res://tests/test_case.gd"
## ACC-6131 (#1738): six weeks of money in and out, the first bad day by name, one payment that comes later, and the wage
## tax that can be switched on. The calendar is held against the game's own books: what it says for today and for the
## tax day is what the ledger then shows.
const Model=preload("res://game/sim/simulation.gd")
const Calendar=preload("res://game/sim/cash_calendar.gd")
const WageTax=preload("res://game/sim/wage_tax.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

func run() -> void:
	horizon()
	today()
	bad_day()
	delay()
	tax()
	if failures.is_empty(): print("PASS: cash calendar %d checks: six weeks, the first bad day, one delayed payment and a wage tax." % checks)
	quit(1 if not failures.is_empty() else 0)

func shop():
	var model=Model.new()
	model.start_business(1,1,false)
	return model

func total(rows: Array, kind: String) -> int:
	return rows.reduce(func(sum,row): return sum+(int(row.amount) if row.kind==kind else 0),0)

func horizon() -> void:
	var model=shop()
	var before: String=JSON.stringify(model.s)
	var all: Dictionary=Calendar.plan(model)
	check(JSON.stringify(model.s)==before,"looking changes nothing")
	check(all.days.size()==30 and all.rows.all(func(row): return row.day>=0 and row.day<30),"six weeks of five days")
	check(range(30).all(func(day): return all.rows.any(func(row): return row.kind=="wages" and row.day==day and row.amount<0)),"wages every day")
	check(total(all.rows,"wages")==-roundi(30*220*model.wage_per_minute()),"at the wages of the crew: %d" % total(all.rows,"wages"))
	var orders: Array=all.rows.filter(func(row): return row.kind=="order")
	check(orders.size()==model.open_orders() and orders.all(func(row): return row.amount==int(model.s.jobs[row.order].price) or row.amount==int(model.s.jobs[row.order].price)*70/100),"every open order is paid once, in full or late")
	var agreed: Dictionary=Calendar.plan(model,true)
	check(total(all.rows,"new")>0 and total(agreed.rows,"new")==0 and total(agreed.rows,"new_material")==0,"new orders are a guess that can be left out")
	check(total(all.rows,"material")<0 or model.usable_stock(0)>0,"material is bought or in stock")
	var sum: float=float(model.s.cash)+all.rows.reduce(func(sum,row): return sum+int(row.amount),0)
	check(absf(sum-all.days[29].close)<1.0,"the days add up to the last balance")
	var weeks: Array=range(6).map(func(index): return Calendar.week(all,index))
	check(weeks.reduce(func(so_far,week): return so_far+week["in"]-week.out,0)==roundi(all.days[29].close-float(model.s.cash)) and weeks[5].close==all.days[29].close,"and so do the weeks")
	check(Calendar.plan(Model.new()).is_empty(),"a workshop without books has no calendar")

## The first row is what the running game then does.
func today() -> void:
	var model=shop()
	var job: Dictionary=model.s.jobs[0]
	model.deliver_order(job)
	var due: int=int(job.payment_due)
	var rows: Array=Calendar.payments(model,true)
	check(rows.any(func(row): return row.kind=="invoice" and row.day==0 and row.amount==int(job.price) and row.order==0),"an invoice has its day and its order")
	var wages: int=-rows.filter(func(row): return row.kind=="wages" and row.day==0)[0].amount
	var carrying: int=-rows.filter(func(row): return row.id=="carrying:0")[0].amount if rows.any(func(row): return row.id=="carrying:0") else 0
	var outlook: Dictionary=model.cash_outlook()
	check(wages==roundi(outlook.payroll) and carrying==int(outlook.carrying) and due<=int(outlook.end),"today is the shift's own forecast")
	check(Calendar.day_of(model,model.shift_limit())==0 and Calendar.day_of(model,model.shift_limit()+1)==1 and Calendar.day_of(model,model.shift_limit()+221)==2,"a day is one shift")

func bad_day() -> void:
	var model=shop()
	set_cash(model,100000)
	check(Calendar.plan(model,true).bad==-1,"a rich firm has no bad day")
	set_cash(model,0)
	model.s.jobs.clear()
	var calendar: Dictionary=Calendar.plan(model,true)
	check(calendar.bad==0 and calendar.low==29,"with no money and no orders the first bad day is today")
	set_cash(model,ceili(calendar.wages*3.5+3*model.carrying_cost()+model.carrying_cost()*0.5)+1)
	calendar=Calendar.plan(model,true)
	check(calendar.bad==3,"money for three and a half days of wages lasts three days: %d" % calendar.bad)

func delay() -> void:
	var model=shop()
	var plain: Dictionary=Calendar.plan(model,true)
	var row: Dictionary=Calendar.movable(plain.rows)[0]
	check(Calendar.movable(plain.rows).all(func(item): return item.kind!="wages"),"wages cannot be put off")
	var later: Dictionary=Calendar.plan(model,true,row.id,2)
	check(is_equal_approx(later.days[row.day].close,plain.days[row.day].close-row.amount) and is_equal_approx(later.days[row.day+10].close,plain.days[row.day+10].close),"money that comes two weeks later is missing for two weeks: %s" % str(row))
	# Enough money with the payment, too little without it: the delay names a bad day of its own.
	var need: float=float(model.s.cash)-later.days[later.low].close
	set_cash(model,int(need)-10)
	check(Calendar.plan(model,true,row.id,2).bad>=0,"the delay makes a bad day")

func tax() -> void:
	var model=shop()
	check(WageTax.book(model).is_empty() and total(Calendar.plan(model).rows,"tax")==0,"no wage tax unless the owner wants it")
	check(WageTax.start(model)=="Wage tax is on. The first payment is due in shift 11.","it can be switched on")
	check(WageTax.start(model)!="Wage tax is on. The first payment is due in shift 11.","once")
	var rows: Array=Calendar.payments(model,true).filter(func(item): return item.kind=="tax")
	check(rows.map(func(item): return item.day)==[10,20] and absi(rows[0].amount+roundi(10*220*model.wage_per_minute()*0.2))<=1,"both payments are in the calendar: %s" % str(rows))
	for shift in 9:
		model.s.business.shift+=1
		WageTax.next_shift(model,1000.0)
	var cash: float=model.s.cash
	check(int(model.s.business.shift)==10 and WageTax.amount(model)==1800,"a fifth of the wages is set aside")
	check(WageTax.delay(model)=="The wage tax is now due in shift 16 and costs $90 more.","one week more costs five percent")
	check(WageTax.delay(model)=="This payment cannot be moved.","once for each payment")
	rows=Calendar.payments(model,true).filter(func(item): return item.kind=="tax")
	check(rows.map(func(item): return item.day)==[6,11,21],"the calendar moves the payment, and the next one keeps its date: %s" % str(rows.map(func(item): return item.day)))
	for shift in 5:
		model.s.business.shift+=1
		WageTax.next_shift(model,0.0)
	check(is_equal_approx(model.s.cash,cash),"nothing is paid before the date")
	var wages: int=Ledger.balance(model,"wages")
	model.s.business.shift+=1
	WageTax.next_shift(model,0.0)
	check(is_equal_approx(model.s.cash,cash-1890) and Ledger.balance(model,"wages")==wages+189000,"on the day the tax leaves the till through the ledger")
	check(int(WageTax.book(model).next)==21 and WageTax.amount(model)==0,"and the next one starts from nothing")
	check(Ledger.valid_journal(model.s) and Ledger.reconciles(model.s),"the books agree")
	# The real change of shift hands over the wages of the closed shift.
	var real=shop()
	WageTax.start(real)
	while not real.shift_ended(): real.tick()
	var labor: float=float(real.shift_finances().labor)
	real.next_business_shift()
	check(labor>0 and is_equal_approx(float(WageTax.book(real).wages),labor) and real.state_problem()=="","the shift's wages are set aside: %s %s" % [str(labor),real.state_problem()])
	var state: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(real.s)))
	check(SaveValidation.problem(state)=="","a save with the tax loads: "+SaveValidation.problem(state))
	state.business.wage_tax.next="soon"
	check(not WageTax.valid_state(state),"a broken tax record is refused")

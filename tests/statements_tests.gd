extends "res://tests/test_case.gd"
## #168-#172: cumulative wage rounding, closing-balance limit, migration of an accrual-era save, and the weekly
## statements (two-week fixture, accrual cutoff, depreciation, unavailable periods, read-only).
const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Statements=preload("res://game/sim/statements.gd")

func lines(pairs: Array) -> Array:
	return pairs.map(func(p): return {"account":p[0],"debit_cents":maxi(p[1],0),"credit_cents":maxi(-p[1],0)})

func post(model, minute: int, kind: String, pairs: Array) -> void:
	check(Ledger.post(model,lines(pairs),{"minute":minute,"kind":kind,"ref":kind})=="","%s posts" % kind)

func blank():
	var model=Model.new()
	model.s.cash=0.0
	model.s.finance={"opening_cash":0.0,"receivables":0,"collected":0,"expenses":0,"recovery_funding":0,"next_dispatch":0}
	model.s[Ledger.KEY]=Ledger.empty()
	return model

func run() -> void:
	wages()
	limit()
	weeks()
	cutoff()
	unfinished_labour()
	depreciation()
	migration()
	if failures.is_empty(): print("PASS: %d accrual finance checks: wage rounding, balance limit, migration, weekly statements." % checks)
	else: print("FAIL: %d of %d checks: %s" % [failures.size(),checks,"; ".join(failures)])
	quit(1 if not failures.is_empty() else 0)

## #168: one worker at $20/hour: 33, 67, 100 cents cumulative, 2000 at minute 60, and a save at minute 1 resumes identically.
func wages() -> void:
	var model=blank()
	var seen: Array=[]
	var resumed=null
	for minute in 60:
		model.s.minute=minute
		Ledger.move(model,20.0/60.0,"wages","cash","spend")
		seen.append(Ledger.whole_cents(int(model.s.ledger.pending.wages)))
		if minute==0: resumed=Model.new(); resumed.s=JSON.parse_string(JSON.stringify(model.s))
	check(seen.slice(0,3)==[33,67,100] and seen[59]==2000,"cumulative half-up wages are 33, 67, 100 ... 2000: %s" % str(seen.slice(0,3)+[seen[59]]))
	for minute in range(1,60):
		resumed.s.minute=minute
		Ledger.move(resumed,20.0/60.0,"wages","cash","spend")
	check(str(JSON.parse_string(JSON.stringify(resumed.s.ledger)))==str(JSON.parse_string(JSON.stringify(model.s.ledger))),"a save at minute one resumes to the same journal")
	model.s.minute=Ledger.ACCRUAL_MINUTES
	Ledger.move(model,0.0,"wages","cash","spend")
	check(Ledger.balance(model,"wages")==2000 and Ledger.reconciles(model.s),"the flush posts 2000 cents and the books reconcile")

## #170: a posting that would take a balance past the supported range is refused whole.
func limit() -> void:
	var model=blank()
	post(model,0,"opening",[["cash",Ledger.MAX_CENTS],["equity",-Ledger.MAX_CENTS]])
	var before: String=JSON.stringify(model.s)
	var reason: String=Ledger.post(model,lines([["cash",1],["equity",-1]]),{"minute":1,"kind":"capital","ref":"one-more"})
	check(reason.contains("exceed") and JSON.stringify(model.s)==before,"one cent past the limit is refused and changes nothing: "+reason)
	check(Ledger.post(model,lines([["cash",1],["cash",1],["equity",-2]]),{"minute":1,"kind":"capital","ref":"two-lines"}).contains("exceed"),"several lines on one account are summed")

## #172: the two-week fixture: credit delivery in week one, collection in week two, one transaction at the boundary.
func weeks() -> void:
	var model=blank()
	var week: int=Ledger.WEEK_MINUTES
	model.s.minute=2*week
	post(model,0,"opening",[["cash",100000],["equity",-100000]])
	post(model,100,"deliver",[["receivables",30000],["revenue",-30000]])
	post(model,week-1,"boundary",[["cash",500],["revenue",-500]])
	post(model,week+10,"collect",[["cash",30000],["receivables",-30000]])
	model.s.finance.receivables=0
	var before: String=JSON.stringify(model.s)
	var one: Dictionary=Statements.week(model.s,0)
	var two: Dictionary=Statements.week(model.s,1)
	check(JSON.stringify(model.s)==before,"reading statements changes nothing")
	check(one.income.profit==30500 and one.cash_flow.operating==500 and one.cash_flow.closing==100500 and one.balance.assets.receivables==30000,"week one: profit 30500, operating cash 500, receivables 30000: %s" % str(one))
	check(two.income.profit==0 and two.cash_flow.operating==30000 and two.cash_flow.closing==130500 and two.balance.assets.receivables==0 and two.balance.equity.retained==30500 and two.balance.equity.contributed==100000,"week two: no profit, collection is operating cash, equity unchanged: %s" % str(two))
	check(one.agrees and two.agrees,"each week's three statements agree")
	check(not Statements.week(model.s,5).available and Statements.week(model.s,0).available,"a future week is unavailable")

## #172: spending accrued from minute 9900 to 10119 at one dollar a minute: week one owns 180 dollars, week two 40, before and after the flush.
func cutoff() -> void:
	var model=blank()
	model.s.cash=1000.0
	post(model,0,"opening",[["cash",100000],["equity",-100000]])
	for minute in range(9900,10120):
		model.s.minute=minute
		Ledger.move(model,1.0,"wages","cash","spend")
		if minute==10079: check(Statements.week(model.s,0).income.expenses.wages==18000,"before the boundary week one holds 180 dollars of pending wages")
	var after_pending: int=Statements.week(model.s,0).income.expenses.wages
	model.s.minute=10120
	Ledger.move(model,0.0,"wages","cash","spend")
	check(Statements.week(model.s,0).income.expenses.wages==18000 and after_pending==18000,"week one stays 180 dollars after the flush: %d" % Statements.week(model.s,0).income.expenses.wages)
	check(Statements.week(model.s,1).income.expenses.wages==4000,"week two owns 40 dollars: %d" % Statements.week(model.s,1).income.expenses.wages)
	check(Statements.week(model.s,0).agrees and Statements.week(model.s,1).agrees and Ledger.reconciles(model.s),"cash and statements agree across the cutoff")
	var saved=Model.new()
	saved.s=JSON.parse_string(JSON.stringify(model.s))
	check(JSON.stringify(Statements.week(saved.s,1))==JSON.stringify(Statements.week(model.s,1)),"a saved and reloaded journal gives the same statements")

## #1538: labour on an order that is still unfinished when the week closes stays in that week, also when the order is read later.
func unfinished_labour() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.workers=[]
	var job: Dictionary=model.s.jobs[0]
	model.s.minute=9000
	for minute in 60: model.book_direct_labor(job,{"wage":0.4})
	model.s.minute=Ledger.WEEK_MINUTES-1
	model.pay_crew()
	var closed: String=JSON.stringify(Statements.week(model.s,0))
	model.s.minute=Ledger.WEEK_MINUTES+100
	model.book_finished_goods(job)
	var later: Dictionary=Statements.week(model.s,0)
	check(int(job.cost_cents)==2400 and later.balance.assets.wip==2400 and JSON.stringify(later)==closed,"week one keeps its 24 dollars of work in progress: %s" % str(later.balance.assets))

## Owner decision on #101: straight-line depreciation, 1/104 of cost per full week after purchase, no salvage value.
func depreciation() -> void:
	var model=blank()
	post(model,0,"opening",[["cash",1040000],["equity",-1040000]])
	post(model,50,"buy",[["equipment",1040000],["cash",-1040000]])
	model.s.minute=3*Ledger.WEEK_MINUTES
	var bought: Dictionary=Statements.week(model.s,0)
	var third: Dictionary=Statements.week(model.s,2)
	check(bought.income.depreciation==0 and bought.balance.assets.equipment==1040000 and bought.cash_flow.investing==-1040000,"the purchase week has no depreciation and is investing cash")
	check(third.income.depreciation==10000 and third.balance.assets.equipment==1020000 and third.balance.accumulated_depreciation==20000 and third.income.profit==-10000,"two weeks later: 10000 a week, 20000 accumulated, equipment 1020000")
	check(third.agrees,"depreciation keeps the balance sheet in balance")

## #171: a save whose journal predates inventory accounts keeps every entry and gets one migration entry, once.
func migration() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.supply.opening_cents=[0,0,0]
	Ledger.open(model.s)
	model.ensure_material_lots()
	model.s.supply.lots[0].value_cents=800
	var entries: int=model.s.ledger.entries.size()
	var first: String=JSON.stringify(model.s.ledger.entries)
	Ledger.migrate(model.s)
	var once: String=JSON.stringify(model.s)
	check(model.s.ledger.entries.size()==entries+1 and model.s.ledger.entries[-1].kind=="migration" and Ledger.balance(model,"raw_inventory")==800,"the known stock is carried into one migration entry")
	check(JSON.stringify(model.s.ledger.entries.slice(0,entries))==first,"history is kept")
	check(model.state_problem()=="","the migrated books agree: "+model.state_problem())
	Ledger.migrate(model.s)
	Model.migrate_state(model.s)
	check(JSON.stringify(model.s)==once,"migrating again changes nothing")
	var old=Model.new()
	old.start_business(1)
	old.s.erase("ledger")
	Model.migrate_state(old.s)
	check(old.s.ledger.entries.size()==1 and Statements.week(old.s,0).available,"a save with no journal opens one")
	old.s.minute=3*Ledger.WEEK_MINUTES
	old.s.ledger.entries[0].minute=2*Ledger.WEEK_MINUTES
	check(not Statements.week(old.s,0).available and Statements.week(old.s,2).available,"periods before the journal opened are marked unavailable")

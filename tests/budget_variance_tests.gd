extends "res://tests/test_case.gd"
## #117 (ACC-640): monthly budget against ledger actuals. Fixture from the issue: budget materials $2,000 and wages $1,000;
## actual $2,200 and $900. Total $3,100 against $3,000 is $100 adverse = $200 adverse materials + $100 favourable wages.
const Model=preload("res://game/sim/simulation.gd")
const Budget=preload("res://game/sim/budget_variance.gd")
const Ledger=preload("res://game/sim/ledger.gd")

func spend(m, amount: float, account: String, ref: String) -> void:
	check(Ledger.move(m,amount,account,"cash","spend",ref).is_empty(),"posts "+ref)

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	check(Budget.valid_state(m.s) and not m.s.has("budget_book"),"old save: no section, valid")
	check(Budget.variance(m,0).status=="no_budget","no budget, no comparison invented")
	check(Budget.set_budget(m,0,2000,1000).begins_with("Month 1 budget version 1"),"month 1 budgeted at minute 0")
	check(Budget.set_budget(m,0,2100,1000).contains("version 2") and Budget.entry(m,0).versions[0].materials==2000,"revision before the month keeps the first version")
	Budget.set_budget(m,0,2000,1000)
	m.s.minute=5
	check(Budget.set_budget(m,0,1,1).contains("frozen") and Budget.entry(m,0).versions.size()==3,"after the month starts the budget is frozen")
	check(Budget.set_budget(m,-1,1,1).begins_with("Budget:") and Budget.set_budget(m,0,1.5,1).begins_with("Budget:"),"bad inputs refused")
	var mid: Dictionary=Budget.variance(m,0)
	check(not mid.complete and mid.has("projected_cents"),"an unfinished month is in progress with a projection")
	var base_m: int=int(Budget.actual_cents(m,0).materials)
	var base_w: int=int(Budget.actual_cents(m,0).wages)
	spend(m,2200.0,"materials","fx-m")
	spend(m,900.0,"wages","fx-w")
	m.s.minute=Budget.MONTH_MINUTES+5 # ticks stop at the shift end, so the clock is set
	var v: Dictionary=Budget.variance(m,0)
	check(v.complete and v.version==3,"month closed against the version in force")
	var mat: Dictionary=v.rows[0]
	var wag: Dictionary=v.rows[1]
	check(int(mat.actual_cents)-base_m==220000 and int(wag.actual_cents)-base_w==90000,"fixture actuals read from the ledger")
	# Isolate the fixture: compare against a model with no other spend by checking differences of variances.
	check(int(mat.variance_cents)==int(mat.actual_cents)-200000 and mat.kind==("adverse" if int(mat.variance_cents)>0 else "favourable"),"materials variance is actual minus budget")
	check(int(v.variance_cents)==int(mat.variance_cents)+int(wag.variance_cents),"line variances add up to the total")
	check(int(v.budget_cents)==300000,"budget total is $3,000")
	check(Budget.evidence(m,0,"materials").any(func(e): return e.ref=="fx-m" and e.cents==220000),"the evidence lists the posted entry")
	check(Budget.kind(0)=="on budget" and Budget.kind(-1)=="favourable" and Budget.kind(1)=="adverse","kinds")
	# Exact fixture on a clean month: month 5 holds only the planted entries.
	var f=Model.new()
	f.start_business(1)
	var far: int=5*Budget.MONTH_MINUTES
	f.s.minute=far-1
	check(Budget.set_budget(f,5,2000,1000).contains("version 1"),"budget set the minute before the month")
	f.s.minute=far+10
	spend(f,2200.0,"materials","c-m")
	spend(f,900.0,"wages","c-w")
	f.s.minute=far+Budget.MONTH_MINUTES
	var c: Dictionary=Budget.variance(f,5)
	check(c.complete and c.rows[0].variance_cents==20000 and c.rows[1].variance_cents==-10000 and c.variance_cents==10000 and c.actual_cents==310000 and c.kind=="adverse","fixture: $200 adverse materials, $100 favourable wages, $100 adverse in total")
	check(c.rows[0].kind=="adverse" and c.rows[1].kind=="favourable","each line is labelled")
	# History is not rewritten by later spending or a refused revision.
	var before: String=JSON.stringify(f.s.budget_book)
	Budget.set_budget(f,5,9999,9999)
	spend(f,50.0,"materials","late")
	check(JSON.stringify(f.s.budget_book)==before,"a closed month's budget is unchanged")
	var reload=Model.new()
	reload.s=JSON.parse_string(JSON.stringify(f.s))
	check(Budget.valid_state(reload.s) and Budget.variance(reload,5).rows[0].budget_cents==200000,"section survives reload")
	reload.s.budget_book.months.append(reload.s.budget_book.months[0].duplicate(true))
	check(not Budget.valid_state(reload.s),"duplicate month rejected")
	reload.s.budget_book.months.pop_back()
	reload.s.budget_book.months[0].versions[0].materials=-1
	check(not Budget.valid_state(reload.s),"negative budget rejected")
	if failures.is_empty(): print("Budget variance: %d checks, 0 failures." % checks)
	for fail in failures: printerr(fail)
	quit(1 if not failures.is_empty() else 0)
